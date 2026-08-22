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
    private val perAppLastItemCount = mutableMapOf<String, Int>() // For ViewPager2 itemCount tracking
    private val perAppLastToIndex = mutableMapOf<String, Int>()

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
    private val SCROLL_IGNORE_ON_FOCUS_MS = 1500L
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
                    if (!isSystemOrLauncher(pkg)) {
                        val timeSpentMillis = System.currentTimeMillis() - appStartTimeMillis
                        if (timeSpentMillis > 0) {
                            updateDynamicLimits(pkg, 0, timeSpentMillis)
                        }
                    }
                    // Reset start time so idle time is not counted
                    appStartTimeMillis = 0L

                    // Hide the lock screen overlay when the phone screen turns off.
                    // This prevents the app lock overlay from showing on the system lock screen.
                    val hideLockIntent = Intent(context ?: this@ReelAccessibilityService, OverlayService::class.java).apply {
                        action = "HIDE_LOCK_SCREEN"
                    }
                    startService(hideLockIntent)

                    // Also hide the counter bubble when screen is off
                    val hideBubbleIntent = Intent(context ?: this@ReelAccessibilityService, OverlayService::class.java).apply {
                        action = "HIDE_COUNTER_BUBBLE"
                    }
                    startService(hideBubbleIntent)
                }
                Intent.ACTION_SCREEN_ON -> {
                    // Screen is on but device may still be locked (keyguard shown).
                    // We do NOT restart the timer here — wait for ACTION_USER_PRESENT (actual unlock).
                    Log.d(TAG, "Screen ON - waiting for user to unlock device")
                }
                Intent.ACTION_USER_PRESENT -> {
                    // User has fully unlocked the device. Safe to resume tracking now.
                    Log.d(TAG, "User PRESENT (device unlocked) - restarting timer for $currentForegroundApp")
                    isScreenOn = true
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

        // Register screen on/off/unlock receiver to track active usage only.
        // NOTE: ACTION_USER_PRESENT and ACTION_SCREEN_ON/OFF are protected system broadcasts,
        // so we register without RECEIVER_NOT_EXPORTED (not needed for system broadcasts).
        val screenFilter = IntentFilter().apply {
            addAction(Intent.ACTION_SCREEN_OFF)
            addAction(Intent.ACTION_SCREEN_ON)
            addAction(Intent.ACTION_USER_PRESENT)  // Fired when user unlocks the phone
        }
        // System-protected broadcasts do not require exported flag.
        registerReceiver(screenStateReceiver, screenFilter)

        val info = AccessibilityServiceInfo().apply {
            eventTypes = AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED or
                        AccessibilityEvent.TYPE_VIEW_SCROLLED or
                        AccessibilityEvent.TYPE_VIEW_SELECTED or
                        AccessibilityEvent.TYPE_WINDOW_CONTENT_CHANGED
            feedbackType = AccessibilityServiceInfo.FEEDBACK_GENERIC
            flags = AccessibilityServiceInfo.FLAG_REPORT_VIEW_IDS or
                   AccessibilityServiceInfo.FLAG_RETRIEVE_INTERACTIVE_WINDOWS or
                   AccessibilityServiceInfo.FLAG_INCLUDE_NOT_IMPORTANT_VIEWS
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
                    if (!isSystemOrLauncher(oldForeground)) {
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
                if (!isSystemOrLauncher(pkg) && isScreenOn) {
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
                    if (!isSystemOrLauncher(currentForegroundApp)) {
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
                    
                    if (!isSystemOrLauncher(packageName)) {
                        updateDynamicLimits(packageName, 0, 0)
                        
                        // Show counter bubble for this app if it has a limit
                        val intent = Intent(this, OverlayService::class.java).apply {
                            action = "SHOW_COUNTER_BUBBLE"
                            putExtra("appType", packageName)
                        }
                        startService(intent)
                    } else if (isSystemOrLauncher(packageName)) {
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
        if (isSystemOrLauncher(packageName)) return

        val lowerPkg = packageName.lowercase()
        val isYoutubeApp = lowerPkg.contains("youtube")
        val isSnapchatApp = lowerPkg.contains("snapchat")
        val isTikTokApp = lowerPkg.contains("tiktok") || lowerPkg.contains("musically") || lowerPkg.contains("trill")
        val isInstagramApp = lowerPkg.contains("instagram")

        val currentTime = System.currentTimeMillis()

        // 1. Time Tracking
        if (appStartTimeMillis > 0 && isScreenOn && packageName == currentForegroundApp) {
            val timeDelta = currentTime - appStartTimeMillis
            if (timeDelta >= 1000) {
                updateDynamicLimits(packageName, 0, timeDelta)
                appStartTimeMillis = currentTime
            }
        }

        // 2. Identify Shorts apps
        val isShortsApp = isYoutubeApp || isSnapchatApp || isTikTokApp || isInstagramApp

        // 3. Allowed Event Types
        val eventType = event.eventType
        val isScrollOrSelect = eventType == AccessibilityEvent.TYPE_VIEW_SCROLLED ||
            eventType == AccessibilityEvent.TYPE_VIEW_SELECTED
        val isYoutubeContentChanged = isYoutubeApp && eventType == AccessibilityEvent.TYPE_WINDOW_CONTENT_CHANGED

        // Some YouTube Shorts builds emit content-change events instead of view-scrolled.
        // We allow them, but only with strict gating later.
        if (!isScrollOrSelect && !isYoutubeContentChanged) return

        // 4. Focus Settle
        val focusTime = perAppFocusTime[packageName] ?: 0L
        if (currentTime - focusTime < SCROLL_IGNORE_ON_FOCUS_MS) return

        // 5. Broad Filters
        val source = event.source
        val cls = event.className?.toString() ?: ""
        val sourceCls = source?.className?.toString() ?: ""
        val isScrollableView = (source?.isScrollable == true) ||
            SCROLLABLE_VIEW_CLASSES.any { it.equals(cls, ignoreCase = true) || it.equals(sourceCls, ignoreCase = true) }
        
        if (!isShortsApp && source != null) {
             try {
                val resourceId = source.viewIdResourceName ?: ""
                if (resourceId.isNotEmpty() &&
                    IGNORED_RESOURCE_KEYWORDS.any { resourceId.contains(it, ignoreCase = true) }) {
                    return
                }

                val bounds = android.graphics.Rect()
                source.getBoundsInScreen(bounds)
                val screenH = resources.displayMetrics.heightPixels
                val viewH   = bounds.height()
                // Ignore tiny UI widgets (e.g. comment/search rows), but do NOT ignore real scroll containers.
                if (!isScrollableView && viewH > 0 && viewH < screenH * 0.20) return
            } finally { }
        } else if (isShortsApp && source != null) {
             try {
                val resourceId = source.viewIdResourceName ?: ""
                val lowerResId = resourceId.lowercase()
                // For YouTube Shorts, avoid over-filtering: many internal IDs are not stable.
                // Still ignore obvious search widgets.
                if (resourceId.isNotEmpty()) {
                    if (isYoutubeApp) {
                        if (lowerResId.contains("search")) return
                    } else {
                        // ONLY block search/direct/message for non-YouTube Shorts apps.
                        if (lowerResId.contains("search") || lowerResId.contains("direct") || lowerResId.contains("message")) return
                    }
                }
                
                val bounds = android.graphics.Rect()
                source.getBoundsInScreen(bounds)
                val screenH = resources.displayMetrics.heightPixels
                val viewH   = bounds.height()
                // Ignore tiny overlays, but keep real scroll containers.
                if (!isScrollableView && viewH > 0 && viewH < screenH * 0.10) return
            } finally { }
        }

        // Ignore known non-content widgets, but keep YouTube shorts if it reports as HorizontalScrollView.
        val ignoredClass = IGNORED_VIEW_CLASSES.firstOrNull { cls.contains(it, ignoreCase = true) }
        if (ignoredClass != null) {
            val isHorizontalScrollView = ignoredClass.equals("android.widget.HorizontalScrollView", ignoreCase = true)
            if (!(isYoutubeApp && isHorizontalScrollView)) return
        }

        // If this is a YouTube content-change event, ensure it is *very likely* a swipe/page change.
        if (isYoutubeContentChanged) {
            // Must look like a scroll container.
            if (!isScrollableView) return
            // Content change types must be non-trivial (avoid noisy events).
            val changeTypes = event.contentChangeTypes
            if (changeTypes == 0) return
        }

        // 6. Index Tracking for Shorts Apps
        // ViewPager2 and RecyclerView-based feeds change their fromIndex when the visible item changes.
        val fromIndex = event.fromIndex
        val toIndex = event.toIndex
        val lastFromIndex = perAppLastFromIndex[packageName] ?: -1
        val lastToIndex = perAppLastToIndex[packageName] ?: -1

        if (isShortsApp) {
            val hasIndex = fromIndex != -1 || toIndex != -1
            if (hasIndex) {
                val currentIndex = if (toIndex != -1) toIndex else fromIndex
                val lastIndex = if (lastToIndex != -1) lastToIndex else lastFromIndex
                if (currentIndex == lastIndex && eventType != AccessibilityEvent.TYPE_WINDOW_CONTENT_CHANGED) {
                    // No item change, ignore jitter within the same reel.
                    return
                }
                perAppLastFromIndex[packageName] = fromIndex
                perAppLastToIndex[packageName] = toIndex
                Log.d(TAG, "Index changed for $packageName: $lastIndex -> $currentIndex")
            } else {
                // Fallback: use scroll delta when index is not reported
                val deltaX = getScrollDeltaX(event)
                val deltaY = getScrollDeltaY(event)
                if (kotlin.math.abs(deltaX) < MIN_SCROLL_DISTANCE && kotlin.math.abs(deltaY) < MIN_SCROLL_DISTANCE) {
                    return
                }
            }
        }

        // 7. Debounce
        val lastTime = perAppLastScrollTime[packageName] ?: 0L
        // Use a shorter debounce for shorts apps since index tracking provides better filtering.
        val debounceMs = if (isYoutubeContentChanged) 1200L 
                        else if (isShortsApp) 450L 
                        else SCROLL_DEBOUNCE_MS
                        
        if (currentTime - lastTime < debounceMs) return

        // 8. Commit
        perAppLastScrollTime[packageName] = currentTime
        Log.d(TAG, "SCROLL_COUNTED pkg=$packageName type=${AccessibilityEvent.eventTypeToString(eventType)} fromIndex=$fromIndex")
        updateDynamicLimits(packageName, 1, 0)
    }

    private fun getScrollDeltaX(event: AccessibilityEvent): Int {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) event.scrollDeltaX else 0
    }

    private fun getScrollDeltaY(event: AccessibilityEvent): Int {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) event.scrollDeltaY else 0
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
                                prefs.edit().putLong("flutter.INSTAGRAM_COUNT", curScroll.toLong()).apply()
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
                                prefs.edit().putLong("flutter.YOUTUBE_COUNT", curScroll.toLong()).apply()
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

        val currentCount = prefs.getLong(countKey, 0L).toInt()
        val limit = prefs.getLong(limitKey, 50L).toInt()

        val newCount = currentCount + 1

        prefs.edit().putLong(countKey, newCount.toLong()).apply()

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
        prefs.edit().putLong(countKey, 0L).apply()

        Log.d(TAG, "Counter reset for $appType")

        val intent = Intent(this, OverlayService::class.java).apply {
            action = "HIDE_OVERLAY"
        }
        startService(intent)
    }

    override fun onInterrupt() {
        Log.d(TAG, "Accessibility Service Interrupted")
        val packageName = currentForegroundApp
        if (!isSystemOrLauncher(packageName)) {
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
            if (!isSystemOrLauncher(packageName)) {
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

    private fun isSystemOrLauncher(pkg: String?): Boolean {
        if (pkg == null) return false
        if (pkg == "com.setlimit.app" || pkg == "com.android.systemui") return true
        if (pkg.contains("launcher", ignoreCase = true)) return true
        if (pkg == "com.mi.android.globallauncher") return true
        return false
    }

}