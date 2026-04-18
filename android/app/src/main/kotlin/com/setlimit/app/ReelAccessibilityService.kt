package com.setlimit.app

import android.accessibilityservice.AccessibilityService
import android.accessibilityservice.AccessibilityServiceInfo
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.SharedPreferences
import android.os.Build
import android.util.Log
import android.view.accessibility.AccessibilityEvent
import android.view.accessibility.AccessibilityNodeInfo
import androidx.core.app.NotificationCompat
import org.json.JSONArray
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.TimeZone

class ReelAccessibilityService : AccessibilityService() {
    private val TAG = "ReelAccessibilityService"
    private lateinit var prefs: SharedPreferences
    private val mainHandler = android.os.Handler(android.os.Looper.getMainLooper())

    private fun getFlutterPrefs(): SharedPreferences {
        return getSharedPreferences(
            "FlutterSharedPreferences",
            Context.MODE_PRIVATE
        )
    }
    
    // Legacy counters
    private var lastScrollTime: Long = 0
    private val SCROLL_DEBOUNCE_MS = 700L  // 0.7 seconds: reduced debounce to avoid dropped fast swipes
    private val perAppLastScrollTime = mutableMapOf<String, Long>()
    private val perAppLastContentTime = mutableMapOf<String, Long>()

    // Track last scroll position to detect actual movement
    private var lastScrollY: Int = 0
    private val MIN_SCROLL_DISTANCE = 30
    private val SCROLL_COUNT_DEBOUNCE_MS = 500L
    private val perAppLastScrollX = mutableMapOf<String, Int>()
    private val perAppLastScrollY = mutableMapOf<String, Int>()
    private val perAppLastFromIndex = mutableMapOf<String, Int>()

    private fun isSocialApp(packageName: String): Boolean {
        val p = packageName.lowercase()
        return p.contains("instagram") || p.contains("youtube") || p.contains("tiktok") || 
               p.contains("musically") || p.contains("facebook") || p.contains("snapchat") || 
               p.contains("twitter") || p.contains("x.android") || p.contains("reddit") ||
               p.contains("linkedin") || p.contains("pinterest") || p.contains("netflix")
    }

    // Keywords in resource IDs that suggest the view is a chat, comment, or search area
    private val IGNORED_RESOURCE_KEYWORDS = setOf(
        "chat", "message", "direct", "comment", "reply", "input", "edit", "search", "composer", "thread", "messenger", "caption"
    )

    // Ignore scroll events fired immediately after an app gains focus (app startup / feed load)
    private val SCROLL_IGNORE_ON_FOCUS_MS = 300L
    private val perAppFocusTime = mutableMapOf<String, Long>()
    
    // Notification
    private val UNLOCK_CHANNEL_ID = "setlimit_unlock_notifications"
    private val UNLOCK_NOTIFICATION_ID = 2000

    // Known feed/content view class names that indicate actual content scrolling
    // These are the RecyclerView/ViewPager classes used by social media apps
    private val SCROLLABLE_VIEW_CLASSES = setOf(
        "androidx.recyclerview.widget.RecyclerView",
        "android.support.v7.widget.RecyclerView",
        "androidx.viewpager2.widget.ViewPager2",
        "android.support.v4.view.ViewPager",
        "androidx.viewpager.widget.ViewPager",
        "android.widget.ListView",
        "android.widget.ScrollView",
        "androidx.core.widget.NestedScrollView"
    )

    // View classes that should NOT be counted as content scrolls
    private val IGNORED_VIEW_CLASSES = setOf(
        "android.widget.EditText",
        "android.widget.AutoCompleteTextView",
        "android.widget.MultiAutoCompleteTextView",
        "android.widget.Spinner",
        "android.widget.NumberPicker",
        "android.widget.TimePicker",
        "android.widget.DatePicker",
        "android.widget.HorizontalScrollView",
        "android.widget.TabHost",
        "android.widget.TabWidget",
        "com.google.android.material.tabs.TabLayout"
    )

    // Dynamic Tracking
    private var currentForegroundApp: String? = null
    private var appStartTimeMillis: Long = 0L
    private var isScreenOn: Boolean = true  // Track screen state to avoid counting idle time
    private var timeTrackingTimer: java.util.Timer? = null

    // Screen off/on receiver: commit time when screen turns off, restart when screen turns on
    private val screenStateReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            when (intent?.action) {
                Intent.ACTION_SCREEN_OFF -> {
                    Log.d(TAG, "Screen OFF - committing time for $currentForegroundApp")
                    isScreenOn = false
                    // Commit any accumulated active time for the current foreground app
                    val pkg = currentForegroundApp
                    if (pkg != null && pkg != "com.setlimit.app" && pkg != "com.android.launcher" && pkg != "com.android.systemui") {
                        val timeSpentMillis = System.currentTimeMillis() - appStartTimeMillis
                        if (timeSpentMillis > 0) {
                            updateDynamicLimits(pkg, 0, timeSpentMillis)
                        }
                    }
                    // Reset start time so idle time is not counted
                    appStartTimeMillis = 0L
                }
                Intent.ACTION_SCREEN_ON -> {
                    Log.d(TAG, "Screen ON - restarting timer for $currentForegroundApp")
                    isScreenOn = true
                    // Restart the timer from now so sleep/rest time is not counted
                    appStartTimeMillis = System.currentTimeMillis()
                }
            }
        }
    }

    private val counterResetReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            if (intent?.action == "com.setlimit.app.COUNTER_RESET") {
                val appType = intent.getStringExtra("appType")
                if (appType != null) {
                    resetCounter(appType)
                }
            }
        }
    }

    override fun onServiceConnected() {
        super.onServiceConnected()
        Log.d(TAG, "Accessibility Service Connected")
        prefs = getFlutterPrefs()

        val filter = IntentFilter("com.setlimit.app.COUNTER_RESET")
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(counterResetReceiver, filter, RECEIVER_NOT_EXPORTED)
        } else {
            registerReceiver(counterResetReceiver, filter)
        }

        // Register screen on/off receiver to track active usage only
        val screenFilter = IntentFilter().apply {
            addAction(Intent.ACTION_SCREEN_OFF)
            addAction(Intent.ACTION_SCREEN_ON)
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(screenStateReceiver, screenFilter, RECEIVER_NOT_EXPORTED)
        } else {
            registerReceiver(screenStateReceiver, screenFilter)
        }

        val info = AccessibilityServiceInfo().apply {
            eventTypes = AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED or
                        AccessibilityEvent.TYPE_VIEW_SCROLLED or
                        AccessibilityEvent.TYPE_VIEW_SELECTED or
                        AccessibilityEvent.TYPE_WINDOW_CONTENT_CHANGED
            feedbackType = AccessibilityServiceInfo.FEEDBACK_GENERIC
            flags = AccessibilityServiceInfo.FLAG_REPORT_VIEW_IDS or
                   AccessibilityServiceInfo.FLAG_RETRIEVE_INTERACTIVE_WINDOWS
            notificationTimeout = 100
        }
        serviceInfo = info

        // Start periodic time tracking for foreground app usage (1s granularity)
        timeTrackingTimer = java.util.Timer()
        timeTrackingTimer?.scheduleAtFixedRate(object : java.util.TimerTask() {
            override fun run() {
                val rootPkg = rootInActiveWindow?.packageName?.toString()
                if (rootPkg != null && rootPkg != currentForegroundApp) {
                    val oldForeground = currentForegroundApp
                    if (oldForeground != null && oldForeground != "com.setlimit.app" && oldForeground != "com.android.launcher" && oldForeground != "com.android.systemui") {
                        if (isScreenOn && appStartTimeMillis > 0) {
                            val timeSpentMillis = System.currentTimeMillis() - appStartTimeMillis
                            if (timeSpentMillis > 0) {
                                updateDynamicLimits(oldForeground, 0, timeSpentMillis)
                            }
                        }
                    }
                    currentForegroundApp = rootPkg
                    appStartTimeMillis = if (isScreenOn) System.currentTimeMillis() else 0L
                    // Record focus time so startup scroll events are ignored
                    perAppFocusTime[rootPkg] = System.currentTimeMillis()
                }

                val pkg = currentForegroundApp
                if (pkg != null && pkg != "com.setlimit.app" && pkg != "com.android.launcher" && pkg != "com.android.systemui" && isScreenOn) {
                    val now = System.currentTimeMillis()
                    val timeSpent = now - appStartTimeMillis
                    appStartTimeMillis = now
                    if (timeSpent > 0) {
                        updateDynamicLimits(pkg, 0, timeSpent)
                    }
                }
                
                // Background check for expirations across ALL configured apps
                checkAllExpirations()
            }
        }, 1000, 1000)

        // Create notification channel for unlock alerts
        createUnlockNotificationChannel()
    }
    
    private fun createUnlockNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                UNLOCK_CHANNEL_ID,
                "App Unlock Notifications",
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                description = "Notifies when a locked app becomes available again"
                enableVibration(true)
            }
            val manager = getSystemService(NotificationManager::class.java)
            manager.createNotificationChannel(channel)
        }
    }
    
    private fun sendUnlockNotification(appName: String) {
        try {
            val intent = packageManager.getLaunchIntentForPackage("com.setlimit.app")
            val pendingIntent = if (intent != null) {
                intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
                PendingIntent.getActivity(
                    this, 0, intent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
            } else null
            
            val notification = NotificationCompat.Builder(this, UNLOCK_CHANNEL_ID)
                .setSmallIcon(android.R.drawable.ic_lock_idle_lock)
                .setContentTitle("\uD83D\uDD13 $appName Unlocked!")
                .setContentText("$appName is now available. Your lock period has ended.")
                .setPriority(NotificationCompat.PRIORITY_HIGH)
                .setAutoCancel(true)
                .also { if (pendingIntent != null) it.setContentIntent(pendingIntent) }
                .build()
            
            val manager = getSystemService(NotificationManager::class.java)
            manager.notify(UNLOCK_NOTIFICATION_ID + appName.hashCode(), notification)
            Log.d(TAG, "Sent unlock notification for $appName")
        } catch (e: Exception) {
            Log.e(TAG, "Error sending unlock notification: ${e.message}")
        }
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        if (event == null) return

        when (event.eventType) {
            AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED -> {
                val packageName = event.packageName?.toString() ?: return

                if (packageName != currentForegroundApp) {
                    if (currentForegroundApp != null && currentForegroundApp != "com.setlimit.app" && currentForegroundApp != "com.android.launcher" && currentForegroundApp != "com.android.systemui") {
                        if (isScreenOn && appStartTimeMillis > 0) {
                            val timeSpentMillis = System.currentTimeMillis() - appStartTimeMillis
                            if (timeSpentMillis > 0) {
                                updateDynamicLimits(currentForegroundApp!!, 0, timeSpentMillis)
                            }
                        }
                    }
                    currentForegroundApp = packageName
                    appStartTimeMillis = if (isScreenOn) System.currentTimeMillis() else 0L
                    // Record focus time so we can ignore startup scroll events
                    perAppFocusTime[packageName] = System.currentTimeMillis()
                    
                    if (packageName != "com.setlimit.app" && packageName != "com.android.launcher" && packageName != "com.android.systemui") {
                        updateDynamicLimits(packageName, 0, 0)
                        
                        // Show counter bubble for this app if it has a limit
                        val intent = Intent(this, OverlayService::class.java).apply {
                            action = "SHOW_COUNTER_BUBBLE"
                            putExtra("appType", packageName)
                        }
                        startService(intent)
                    } else if (packageName == "com.android.launcher" || packageName == "com.android.systemui") {
                        // User went to home screen or recents, stop enforcing lock overlay
                        val hideIntent = Intent(this, OverlayService::class.java).apply {
                            action = "HIDE_LOCK_SCREEN"
                        }
                        startService(hideIntent)
                        
                        // Also hide counter bubble
                        val hideBubbleIntent = Intent(this, OverlayService::class.java).apply {
                            action = "HIDE_COUNTER_BUBBLE"
                        }
                        startService(hideBubbleIntent)
                    }
                }

                // Check if this app is currently locked per saved limits.
                val lockedLimit = getLockedLimitForPackage(packageName)
                if (lockedLimit != null) {
                    showDynamicLockOverlay(lockedLimit, packageName)
                    Log.d(TAG, "Blocking locked app launch: $packageName")
                    return
                } else {
                    // Hide overlay only if switching to an unlocked app, not when overlay/launcher shows
                    val isSystemApp = packageName == "com.setlimit.app" || 
                                     packageName == "com.android.systemui" || 
                                     packageName.contains("launcher")
                    if (!isSystemApp) {
                        val intent = Intent(this, OverlayService::class.java).apply {
                            action = "HIDE_LOCK_SCREEN"
                        }
                        startService(intent)
                    }
                }
                Log.d(TAG, "Foreground app: $packageName")
            }

            AccessibilityEvent.TYPE_VIEW_SCROLLED,
            AccessibilityEvent.TYPE_VIEW_SELECTED,
            AccessibilityEvent.TYPE_WINDOW_CONTENT_CHANGED -> {
                handleScrollOrContentEvent(event)
            }
        }
    }

    private fun handleScrollOrContentEvent(event: AccessibilityEvent?) {
        if (event == null) return

        val packageName = event.packageName?.toString() ?: return
        if (packageName == "com.setlimit.app" || packageName == "com.android.launcher" || packageName == "com.android.systemui") return

        val currentTime = System.currentTimeMillis()

        // 1. Time Tracking: Always update time usage for the current foreground app
        if (appStartTimeMillis > 0 && isScreenOn && packageName == currentForegroundApp) {
            val timeDelta = currentTime - appStartTimeMillis
            if (timeDelta >= 1000) {
                updateDynamicLimits(packageName, 0, timeDelta)
                appStartTimeMillis = currentTime
            }
        }

        // 2. Only proceed for Scroll, View Selected, or Content Changed events
        val isScrollEvent = event.eventType == AccessibilityEvent.TYPE_VIEW_SCROLLED
        val isSelectEvent = event.eventType == AccessibilityEvent.TYPE_VIEW_SELECTED
        val isContentEvent = event.eventType == AccessibilityEvent.TYPE_WINDOW_CONTENT_CHANGED
        
        if (!isScrollEvent && !isSelectEvent && !isContentEvent) return

        // 3. Skip events fired immediately after focus (programmatic loads)
        val focusTime = perAppFocusTime[packageName] ?: 0L
        if (currentTime - focusTime < SCROLL_IGNORE_ON_FOCUS_MS) return

        // 4. Source-based Filtering: Ignore obvious Chat/Comment/Small UI blocks for ALL apps
        var isLargeView = false
        val source = event.source
        if (source != null) {
            try {
                val bounds = android.graphics.Rect()
                source.getBoundsInScreen(bounds)
                val screenHeight = resources.displayMetrics.heightPixels
                val viewHeight = bounds.height()
                
                // Definitions: Large = main content (>50%), Tiny = ignore-worthy (<30%)
                isLargeView = viewHeight >= screenHeight * 0.50

                // Ignore views with chat/message related resource IDs - but ONLY if they aren't the main large view
                val resourceId = source.viewIdResourceName ?: ""
                if (resourceId.isNotEmpty() && !isLargeView && IGNORED_RESOURCE_KEYWORDS.any { resourceId.contains(it, ignoreCase = true) }) {
                    return
                }

                // Threshold check: block small scrolling areas (inputs, chat bubbles, toolbars, etc)
                // EXCEPT for selection events in target apps which are likely page changes
                if (viewHeight < screenHeight * 0.30 && !isSelectEvent) {
                    Log.d(TAG, "Skipping small view: ${viewHeight}px height ($packageName)")
                    return
                }
            } finally {
                // Do not recycle source if we want to use it elsewhere, but for event source it's usually safe
                // source.recycle() 
            }
        } else if (isSelectEvent || isContentEvent) {
            // Events in target apps with NULL source (often custom pagers) are assumed to be main content
            isLargeView = true
        }

        val sourceClassName = event.className?.toString() ?: ""
        // Always ignore UI controls and input fields, especially for Content Changed events
        if (IGNORED_VIEW_CLASSES.any { sourceClassName.contains(it, ignoreCase = true) }) {
            return
        }
        
        // Typing detection: Content changes with text are usually typing, not scrolling content
        if (isContentEvent && event.text.isNotEmpty()) {
            return
        }

        // 5. Movement Detection
        val fromIndex = event.fromIndex
        val lastFromIndex = perAppLastFromIndex[packageName] ?: -1
        
        val scrollX = event.scrollX
        val scrollY = event.scrollY
        val lastX = perAppLastScrollX[packageName] ?: 0
        val lastY = perAppLastScrollY[packageName] ?: 0
        
        // Coordinates of -1 or 0 often indicate adapter-based views or special scroll containers
        val hasPixelData = scrollX != -1 && scrollY != -1 && (scrollX != 0 || scrollY != 0)
        val deltaX = Math.abs(scrollX - lastX)
        val deltaY = Math.abs(scrollY - lastY)
        
        val hasSignificantPixels = hasPixelData && (deltaX >= MIN_SCROLL_DISTANCE || deltaY >= MIN_SCROLL_DISTANCE)
        val hasItemChange = fromIndex != -1 && fromIndex != lastFromIndex
        
        // Count the scroll if it's vertical movement, a page selection, or a significant change in a large view
        val shouldCount = when {
            isSelectEvent -> true // Explicit page selection is almost always a new video/content
            isContentEvent && isLargeView -> true // Significant content change in large view (fallback)
            hasPixelData -> hasSignificantPixels && deltaY >= deltaX // Vertical pixel movement
            hasItemChange -> true // Item index change (adapter scroll)
            isScrollEvent && isLargeView -> true // Fallback for large views
            else -> false
        }

        if (!shouldCount) {
            if (isScrollEvent || isSelectEvent || (isContentEvent && isLargeView)) {
                Log.d(TAG, "Scroll skipped: isScroll=$isScrollEvent, isSelect=$isSelectEvent, isContent=$isContentEvent, isLarge=$isLargeView, hasPixels=$hasSignificantPixels, hasChange=$hasItemChange")
            }
            return
        }

        // 6. Tracker Updates and Debounce
        perAppLastFromIndex[packageName] = fromIndex
        if (hasPixelData) {
            perAppLastScrollX[packageName] = scrollX
            perAppLastScrollY[packageName] = scrollY
        }
        
        // Debounce: 1.5 seconds minimum between scrolls for Reels/Shorts to avoid double counting
        val debounceTime = if (isLargeView) 1500L else SCROLL_COUNT_DEBOUNCE_MS
        val lastScrollTimeRecord = perAppLastScrollTime[packageName] ?: 0L
        if (currentTime - lastScrollTimeRecord < debounceTime) return

        // Commit Scroll Count
        perAppLastScrollTime[packageName] = currentTime
        Log.d(TAG, "✓ Scroll MATCHED in $packageName (${AccessibilityEvent.eventTypeToString(event.eventType)})")
        updateDynamicLimits(packageName, 1, 0)
    }

    private fun checkAllExpirations() {
        synchronized(this) {
            try {
                val prefs = getFlutterPrefs()
                val jsonStr = prefs.getString("flutter.saved_app_limits", "[]") ?: "[]"
                if (jsonStr == "[]" || jsonStr.isEmpty()) return
                
                val array = org.json.JSONArray(jsonStr)
                var modified = false
                val now = java.util.Date()
                
                for (i in 0 until array.length()) {
                    val limitObj = array.getJSONObject(i)
                    val isLocked = limitObj.optBoolean("isLocked", false)
                    
                    if (isLocked) {
                        val lockEndTimeStr = limitObj.optString("lockEndTime", "")
                        if (lockEndTimeStr.isNotEmpty()) {
                            val lockEnd = parseIsoDate(lockEndTimeStr)
                            if (lockEnd != null && now.after(lockEnd)) {
                                limitObj.put("isLocked", false)
                                limitObj.remove("lockEndTime")
                                limitObj.put("currentScrollUsed", 0)
                                limitObj.put("currentTimeUsedMinutes", 0)
                                limitObj.put("currentTimeUsedSeconds", 0)
                                
                                val limitId = limitObj.optString("id", "")
                                if (limitId.isNotEmpty()) {
                                    prefs.edit().remove("flutter.LIMIT_MILLIS_$limitId").apply()
                                }
                                modified = true
                                
                                var unlockedAppName = "App"
                                try {
                                    val apps = limitObj.getJSONArray("apps")
                                    for (j in 0 until apps.length()) {
                                        val app = apps.getJSONObject(j)
                                        val name = app.optString("name", "")
                                        if (name.isNotEmpty()) {
                                            unlockedAppName = name
                                            break
                                        }
                                    }
                                } catch (_: Exception) {}
                                
                                sendUnlockNotification(unlockedAppName)
                                
                                val intent = Intent(this@ReelAccessibilityService, OverlayService::class.java).apply {
                                    action = "HIDE_LOCK_SCREEN"
                                }
                                startService(intent)
                            }
                        }
                    }
                }
                
                if (modified) {
                    prefs.edit().putString("flutter.saved_app_limits", array.toString()).apply()
                    mainHandler.post {
                        MainActivity.methodChannelInstance?.invokeMethod("onLimitsUpdated", null)
                    }
                }
            } catch (e: Exception) {
                e.printStackTrace()
            }
        }
    }

    private fun updateDynamicLimits(packageName: String, scrolls: Int, timeSpentMillis: Long) {
        synchronized(this) {
            // Never track or lock our own app
            if (packageName == "com.setlimit.app") return

        // Refresh preferences each call to make sure we read the latest value
        val prefs = getFlutterPrefs()

        val jsonStr = prefs.getString("flutter.saved_app_limits", "[]") ?: "[]"
        Log.d(TAG, "Loaded flutter.saved_app_limits: $jsonStr")
        if (jsonStr == "[]" || jsonStr.isEmpty()) {
            Log.d(TAG, "No saved limits found")
            return
        }
        Log.d(TAG, "updateDynamicLimits called: $packageName, scrolls=$scrolls, time=$timeSpentMillis")
        Log.d(TAG, "Current saved_app_limits: $jsonStr")

        try {
            val array = JSONArray(jsonStr)
            var modified = false
            val now = Date()
            var foundMatch = false
            val appsReachedLimit = mutableListOf<String>()

            for (i in 0 until array.length()) {
                val limitObj = array.getJSONObject(i)
                val apps = limitObj.getJSONArray("apps")
                var match = false
                for (j in 0 until apps.length()) {
                    val app = apps.getJSONObject(j)
                    val appPkg = app.optString("packageName")
                    if (appPkg == packageName) {
                        match = true
                        foundMatch = true
                        Log.d(TAG, "Found matching limit for $packageName")
                        break
                    }
                }
                if (!match) continue

                // Verify expiration 
                var isLocked = limitObj.optBoolean("isLocked", false)
                if (isLocked) {
                    val lockEndTimeStr = limitObj.optString("lockEndTime", "")
                    if (lockEndTimeStr.isNotEmpty()) {
                        val lockEnd = parseIsoDate(lockEndTimeStr)
                        if (lockEnd != null && now.after(lockEnd)) {
                            // Time passed, UNLOCK and reset
                            Log.d(TAG, "Lock time expired! Resetting counts and unlocking $packageName")
                            limitObj.put("isLocked", false)
                            limitObj.remove("lockEndTime")
                            limitObj.put("currentScrollUsed", 0)
                            limitObj.put("currentTimeUsedMinutes", 0)
                            limitObj.put("currentTimeUsedSeconds", 0)
                            val limitId = limitObj.optString("id", "")
                            if (limitId.isNotEmpty()) {
                                prefs.edit().remove("flutter.LIMIT_MILLIS_$limitId").apply()
                            }
                            isLocked = false
                            modified = true
                            
                            // Hide the lock screen overlay
                            val intent = Intent(this, OverlayService::class.java).apply {
                                action = "HIDE_LOCK_SCREEN"
                            }
                            startService(intent)
                            
                            val hideOverlayIntent = Intent(this, OverlayService::class.java).apply {
                                action = "HIDE_OVERLAY"
                            }
                            startService(hideOverlayIntent)
                            
                            // Send unlock notification
                            var unlockedAppName = packageName
                            try {
                                for (j2 in 0 until apps.length()) {
                                    val app2 = apps.getJSONObject(j2)
                                    val name = app2.optString("name", "")
                                    if (name.isNotEmpty()) {
                                        unlockedAppName = name
                                        break
                                    }
                                }
                            } catch (_: Exception) {}
                            sendUnlockNotification(unlockedAppName)
                            
                            Log.d(TAG, "App unlocked and reset complete for $packageName")
                        }
                    }
                }

                if (isLocked) {
                    // Is locked, block immediately
                    showDynamicLockOverlay(limitObj, packageName)
                    continue
                }

                // Pre-check for 0-minute non-scrollable or already exceeded limits.
                val hasScrollable = limitObj.optBoolean("hasScrollableApp", false)
                val scrollLimit = limitObj.optInt("scrollLimit", 0)
                val isScrollTrackingActive = scrollLimit > 0 // Permit tracking if any scroll limit is set
                val curScroll = limitObj.optInt("currentScrollUsed", 0)
                val hoursLimit = limitObj.optInt("timeLimitHours", 0)
                val minsLimit = limitObj.optInt("timeLimitMinutes", 0)
                val totalTimeLimit = (hoursLimit * 60) + minsLimit
                val curTime = limitObj.optInt("currentTimeUsedMinutes", 0)
                val isTimeLimitActive = totalTimeLimit > 0

                val alreadyLimitReached = (scrollLimit > 0 && curScroll >= scrollLimit) ||
                    (isTimeLimitActive && curTime >= totalTimeLimit)

                if (alreadyLimitReached) {
                    val lockTimeStr = limitObj.optString("lockTime", "30min")
                    val lockDurationMs = parseLockTimeMs(lockTimeStr)
                    val endLockDate = Date(System.currentTimeMillis() + lockDurationMs)

                    limitObj.put("isLocked", true)
                    limitObj.put("lockEndTime", formatIsoDate(endLockDate))
                    Log.d(TAG, "Dynamic limit already reached, locking $packageName until ${formatIsoDate(endLockDate)}")
                    showDynamicLockOverlay(limitObj, packageName)

                        mainHandler.post {
                            MainActivity.methodChannelInstance?.invokeMethod("onLimitReached", mapOf(
                                "appType" to packageName
                            ))
                        }

                    modified = true
                    continue
                }

                // Add time and scroll usage
                var changedUsage = false
                val limitId = limitObj.optString("id", "")

                if (timeSpentMillis > 0 && limitId.isNotEmpty()) {
                    val prevMillis = prefs.getLong("flutter.LIMIT_MILLIS_$limitId", 0L)
                    val totalMillis = prevMillis + timeSpentMillis
                    val addedMinutes = (totalMillis / 60000).toInt()
                    val remainderMillis = totalMillis % 60000
                    prefs.edit().putLong("flutter.LIMIT_MILLIS_$limitId", remainderMillis).apply()

                    val currentMins = limitObj.optInt("currentTimeUsedMinutes", 0)
                    if (addedMinutes > 0) {
                        limitObj.put("currentTimeUsedMinutes", currentMins + addedMinutes)
                    }
                    
                    // Save total seconds for precise real-time dashboard display
                    val totalSeconds = (currentMins + addedMinutes) * 60 + (remainderMillis / 1000).toInt()
                    limitObj.put("currentTimeUsedSeconds", totalSeconds)
                    changedUsage = true
                }

                if (scrolls > 0 && isScrollTrackingActive) {
                    val currentScrolls = limitObj.optInt("currentScrollUsed", 0)
                    limitObj.put("currentScrollUsed", currentScrolls + scrolls)
                    changedUsage = true
                    Log.d(TAG, "Scroll counted for $packageName: ${currentScrolls + scrolls}")
                } else if (scrolls > 0) {
                    Log.d(TAG, "Ignoring scroll for non-scroll-limited app ($packageName)")
                }

                if (changedUsage) {
                    modified = true
                    
                    val curScroll = limitObj.optInt("currentScrollUsed", 0)
                    val curTime = limitObj.optInt("currentTimeUsedMinutes", 0)
                    val scrollLimit = limitObj.optInt("scrollLimit", 0)
                    val hoursLimit = limitObj.optInt("timeLimitHours", 0)
                    val minsLimit = limitObj.optInt("timeLimitMinutes", 0)
                    val totalTimeLimit = (hoursLimit * 60) + minsLimit
                    val hasScrollable = limitObj.optBoolean("hasScrollableApp", false)

                    var limitReached = false
                    var limitType = ""
                    if (scrollLimit > 0 && curScroll >= scrollLimit) {
                        limitReached = true
                        limitType = "scroll"
                        Log.d(TAG, "Scroll limit reached: $curScroll >= $scrollLimit")
                    }
                    if (isTimeLimitActive && curTime >= totalTimeLimit) {
                        limitReached = true
                        limitType = if (limitType.isEmpty()) "time" else "both"
                        Log.d(TAG, "Time limit reached: $curTime >= $totalTimeLimit")
                    }

                    if (limitReached) {
                        val lockTimeStr = limitObj.optString("lockTime", "30min")
                        val lockDurationMs = parseLockTimeMs(lockTimeStr)
                        val endLockDate = Date(System.currentTimeMillis() + lockDurationMs)
                        
                        limitObj.put("isLocked", true)
                        limitObj.put("lockEndTime", formatIsoDate(endLockDate))
                        Log.d(TAG, "Dynamic $limitType limit reached, locking $packageName until ${formatIsoDate(endLockDate)}")
                        showDynamicLockOverlay(limitObj, packageName)
                        
                        // We will notify Flutter after commit
                        appsReachedLimit.add(packageName)
                    }
                }
            }

            if (!foundMatch) {
                Log.d(TAG, "No limit configuration found for $packageName")
            }

            if (modified) {
                val updatedJson = array.toString()
                prefs.edit().putString("flutter.saved_app_limits", updatedJson).apply()
                Log.d(TAG, "✓ Updated saved_app_limits in SharedPreferences (async)")
                
                // Legacy support for Instagram/YouTube counter keys (for Counter Bubble)
                val isInsta = packageName == "com.instagram.android"
                val isYoutube = packageName.contains("youtube", ignoreCase = true)
                
                if (isInsta) {
                    for (i in 0 until array.length()) {
                        val limitObj = array.getJSONObject(i)
                        val apps = limitObj.getJSONArray("apps")
                        for (j in 0 until apps.length()) {
                            if (apps.getJSONObject(j).optString("packageName") == packageName) {
                                val curScroll = limitObj.optInt("currentScrollUsed", 0)
                                prefs.edit().putInt("flutter.INSTAGRAM_COUNT", curScroll).apply()
                                break
                            }
                        }
                    }
                } else if (isYoutube) {
                    for (i in 0 until array.length()) {
                        val limitObj = array.getJSONObject(i)
                        val apps = limitObj.getJSONArray("apps")
                        for (j in 0 until apps.length()) {
                            if (apps.getJSONObject(j).optString("packageName") == packageName) {
                                val curScroll = limitObj.optInt("currentScrollUsed", 0)
                                prefs.edit().putInt("flutter.YOUTUBE_COUNT", curScroll).apply()
                                break
                            }
                        }
                    }
                }

                mainHandler.post {
                    MainActivity.methodChannelInstance?.invokeMethod("onLimitsUpdated", null)
                    
                    // Also notify about counter updates for legacy listeners in Flutter (Instagram/YouTube)
                    if (isInsta || isYoutube) {
                        val type = if (isInsta) "instagram" else "youtube"
                        // Find the count again to be safe
                        var finalCount = 0
                        for (i in 0 until array.length()) {
                            val limitObj = array.getJSONObject(i)
                            val apps = limitObj.getJSONArray("apps")
                            var match = false
                            for (j in 0 until apps.length()) {
                                if (apps.getJSONObject(j).optString("packageName") == packageName) {
                                    match = true; break
                                }
                            }
                            if (match) {
                                finalCount = limitObj.optInt("currentScrollUsed", 0)
                                break
                            }
                        }
                        MainActivity.methodChannelInstance?.invokeMethod("onCounterUpdated", mapOf(
                            "appType" to type,
                            "packageName" to packageName,
                            "count" to finalCount
                        ))
                    }

                    for (pkg in appsReachedLimit) {
                        MainActivity.methodChannelInstance?.invokeMethod("onLimitReached", mapOf(
                            "appType" to pkg
                        ))
                    }
                }
                
                // Trigger bubble refresh for the current app
                val bubbleIntent = Intent(this, OverlayService::class.java).apply {
                    action = "SHOW_COUNTER_BUBBLE"
                    putExtra("appType", packageName)
                }
                startService(bubbleIntent)
            }
        } catch (e: Exception) {
            Log.e(TAG, "Error parsing saved_app_limits: ${e.message}")
            e.printStackTrace()
        }
        }
    }

    private fun showDynamicLockOverlay(limitObj: JSONObject, packageName: String) {
        // Never show lock overlay for our own app
        if (packageName == "com.setlimit.app") return
        
        val intent = Intent(this, OverlayService::class.java).apply {
            action = "SHOW_LOCK_SCREEN"
            putExtra("appType", packageName)
        }
        startService(intent)
    }

    private fun parseIsoDate(isoString: String): Date? {
        try {
            val format = SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss", Locale.US)
            format.timeZone = java.util.TimeZone.getTimeZone("UTC")
            val cleanStr = if (isoString.contains(".")) isoString.substringBefore(".") else isoString
            val finalStr = if (cleanStr.endsWith("Z")) cleanStr.substringBefore("Z") else cleanStr
            return format.parse(finalStr)
        } catch (e: Exception) {
            return null
        }
    }

    private fun getLockedLimitForPackage(packageName: String): org.json.JSONObject? {
        try {
            val prefs = getFlutterPrefs()
            val jsonStr = prefs.getString("flutter.saved_app_limits", "[]") ?: "[]"
            if (jsonStr == "[]" || jsonStr.isEmpty()) return null
            val array = org.json.JSONArray(jsonStr)
            val now = Date()
            for (i in 0 until array.length()) {
                val limitObj = array.getJSONObject(i)
                val apps = limitObj.getJSONArray("apps")
                var match = false
                for (j in 0 until apps.length()) {
                    val app = apps.getJSONObject(j)
                    if (app.optString("packageName") == packageName) {
                        match = true
                        break
                    }
                }
                if (!match) continue

                if (limitObj.optBoolean("isLocked", false)) {
                    val lockEnd = limitObj.optString("lockEndTime", "")
                    if (lockEnd.isNotEmpty()) {
                        val endDate = parseIsoDate(lockEnd)
                        if (endDate != null && now.before(endDate)) {
                            return limitObj
                        }
                    } else {
                        return limitObj
                    }
                }
            }
        } catch (e: Exception) {
            Log.e(TAG, "Error checking lock for package $packageName: ${e.message}")
        }
        return null
    }
    
    private fun formatIsoDate(date: Date): String {
        val format = SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss.SSS'Z'", Locale.US)
        format.timeZone = java.util.TimeZone.getTimeZone("UTC")
        return format.format(date)
    }

    private fun parseLockTimeMs(lockTime: String): Long {
        return when (lockTime) {
            "15min" -> 15 * 60 * 1000L
            "30min" -> 30 * 60 * 1000L
            "1hour" -> 60 * 60 * 1000L
            "2hours" -> 2 * 60 * 60 * 1000L
            "5hours" -> 5 * 60 * 60 * 1000L
            else -> 30 * 60 * 1000L
        }
    }

    private fun isTargetApp(packageName: String?): Boolean {
        return packageName == "com.instagram.android" ||
               packageName == "com.google.android.youtube" ||
               packageName == "com.google.android.apps.youtube.music"
    }

    private fun incrementCounter(appType: String) {
        val (countKey, limitKey) = when (appType) {
            "instagram" -> "flutter.INSTAGRAM_COUNT" to "flutter.INSTAGRAM_LIMIT"
            "youtube" -> "flutter.YOUTUBE_COUNT" to "flutter.YOUTUBE_LIMIT"
            else -> return
        }

        val currentCount = prefs.getInt(countKey, 0)
        val limit = prefs.getInt(limitKey, 50)

        val newCount = currentCount + 1

        prefs.edit().putInt(countKey, newCount).apply()

        Log.d(TAG, "[$appType] Count: $newCount / $limit")

        MainActivity.methodChannelInstance?.invokeMethod("onCounterUpdated", mapOf(
            "appType" to appType,
            "count" to newCount
        ))

        if (newCount >= limit) {
            handleLimitReached(appType)
        }
    }

    private fun handleLimitReached(appType: String) {
        Log.d(TAG, "Limit reached for $appType")

        MainActivity.methodChannelInstance?.invokeMethod("onLimitReached", mapOf(
            "appType" to appType
        ))

        val intent = Intent(this, OverlayService::class.java).apply {
            action = "SHOW_LOCK_SCREEN"
            putExtra("appType", appType)
        }
        startService(intent)
    }

    private fun resetCounter(appType: String) {
        val countKey = when (appType) {
            "instagram" -> "flutter.INSTAGRAM_COUNT"
            "youtube" -> "flutter.YOUTUBE_COUNT"
            else -> return
        }
        prefs.edit().putInt(countKey, 0).apply()

        Log.d(TAG, "Counter reset for $appType")

        val intent = Intent(this, OverlayService::class.java).apply {
            action = "HIDE_OVERLAY"
        }
        startService(intent)
    }

    override fun onInterrupt() {
        Log.d(TAG, "Accessibility Service Interrupted")
        val packageName = currentForegroundApp
        if (packageName != null && packageName != "com.setlimit.app" && packageName != "com.android.launcher" && packageName != "com.android.systemui") {
            if (isScreenOn && appStartTimeMillis > 0) {
                val timeSpentMillis = System.currentTimeMillis() - appStartTimeMillis
                if (timeSpentMillis > 0) {
                    updateDynamicLimits(packageName, 0, timeSpentMillis)
                }
            }
            appStartTimeMillis = System.currentTimeMillis()
        }
    }

    override fun onDestroy() {
        super.onDestroy()
        try {
            unregisterReceiver(counterResetReceiver)
            unregisterReceiver(screenStateReceiver)
            val packageName = currentForegroundApp
            if (packageName != null && packageName != "com.setlimit.app" && packageName != "com.android.launcher" && packageName != "com.android.systemui") {
                if (isScreenOn && appStartTimeMillis > 0) {
                    val timeSpentMillis = System.currentTimeMillis() - appStartTimeMillis
                    if (timeSpentMillis > 0) {
                        updateDynamicLimits(packageName, 0, timeSpentMillis)
                    }
                }
                appStartTimeMillis = 0L
            }
        } catch (e: Exception) {
            Log.e(TAG, "Error unregistering receiver", e)
        }
        Log.d(TAG, "Accessibility Service Destroyed")
    }
}