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
    
    // Legacy counters
    private var lastScrollTime: Long = 0
    private val SCROLL_DEBOUNCE_MS = 1200L  // 1.2 seconds - tuned for Reels/Shorts swipe cadence
    
    // Per-app scroll debounce tracking to avoid cross-app interference
    private val perAppLastScrollTime = mutableMapOf<String, Long>()
    
    // Track last scroll position to detect actual movement
    private var lastScrollY: Int = 0
    private val MIN_SCROLL_DISTANCE = 50
    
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
        prefs = getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)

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
                        AccessibilityEvent.TYPE_WINDOW_CONTENT_CHANGED
            feedbackType = AccessibilityServiceInfo.FEEDBACK_GENERIC
            flags = AccessibilityServiceInfo.FLAG_REPORT_VIEW_IDS or
                   AccessibilityServiceInfo.FLAG_RETRIEVE_INTERACTIVE_WINDOWS
            notificationTimeout = 100
        }
        serviceInfo = info
        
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
                    // Left previous app, commit time spent (only if screen is on and timer is valid)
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
                }

                // Initial process into the new package to check for locks immediately
                if (packageName != "com.setlimit.app" && packageName != "com.android.launcher" && packageName != "com.android.systemui") {
                    if (isScreenOn && appStartTimeMillis > 0) {
                        val timeSpentMillis = System.currentTimeMillis() - appStartTimeMillis
                        appStartTimeMillis = System.currentTimeMillis()
                        updateDynamicLimits(packageName, 0, timeSpentMillis)
                    } else {
                        // Screen just turned on or timer was reset — just check for locks, don't add time
                        appStartTimeMillis = System.currentTimeMillis()
                        updateDynamicLimits(packageName, 0, 0)
                    }
                }

                // Legacy Setup
                if (isTargetApp(packageName)) {
                    Log.d(TAG, "Foreground app: $packageName")
                }
            }

            AccessibilityEvent.TYPE_VIEW_SCROLLED -> {
                val packageName = event.packageName?.toString() ?: return
                
                // Filter out non-content scrolls (typing, keyboard, spinners, etc.)
                val sourceClassName = event.className?.toString() ?: ""
                
                // Skip if source is a known non-content view (text fields, pickers, etc.)
                if (IGNORED_VIEW_CLASSES.any { sourceClassName.contains(it, ignoreCase = true) }) {
                    Log.d(TAG, "Ignoring scroll from ignored view: $sourceClassName")
                    return
                }
                
                // Only count vertical scrolls (fromIndex/toIndex changing means vertical content)
                // Horizontal scrolls (tabs, carousels) should not count
                val fromIndex = event.fromIndex
                val toIndex = event.toIndex
                val itemCount = event.itemCount
                val scrollY = event.scrollY
                val scrollX = event.scrollX
                
                // Skip horizontal-only scrolls (scrollX changes but scrollY doesn't)
                if (scrollX > 0 && scrollY <= 0 && fromIndex < 0 && toIndex < 0) {
                    Log.d(TAG, "Ignoring horizontal scroll from: $sourceClassName")
                    return
                }
                
                // For content feeds, require meaningful vertical movement
                // itemCount > 0 usually indicates a list/grid with items (content feed)
                // fromIndex/toIndex >= 0 indicates item position changes (feed scrolling)
                val isContentFeedScroll = (itemCount > 0 && (fromIndex >= 0 || toIndex >= 0)) ||
                    SCROLLABLE_VIEW_CLASSES.any { sourceClassName.contains(it, ignoreCase = true) }
                
                if (!isContentFeedScroll) {
                    Log.d(TAG, "Ignoring non-feed scroll from: $sourceClassName (items=$itemCount, from=$fromIndex, to=$toIndex)")
                    return
                }
                
                val currentTime = System.currentTimeMillis()
                
                // Per-app debounce - each app has its own scroll timer
                // This prevents cross-app interference and correctly tracks per-app swiping
                val lastAppScroll = perAppLastScrollTime[packageName] ?: 0L
                val timeSinceLastScroll = currentTime - lastAppScroll
                
                if (timeSinceLastScroll < SCROLL_DEBOUNCE_MS) {
                    Log.d(TAG, "Ignoring scroll for $packageName (too soon): ${timeSinceLastScroll}ms since last")
                    return
                }
                
                // Log and count the scroll
                Log.d(TAG, "\u2713 COUNTING scroll for $packageName from $sourceClassName (${timeSinceLastScroll}ms since last)")
                perAppLastScrollTime[packageName] = currentTime
                lastScrollTime = currentTime
                
                updateDynamicLimits(packageName, 1, 0)

                // Legacy Usage Update
                if (isTargetApp(packageName)) {
                    val appType = when (packageName) {
                        "com.instagram.android" -> "instagram"
                        "com.google.android.youtube" -> "youtube"
                        else -> null
                    }
                    if (appType != null) {
                        incrementCounter(appType)
                    }
                }
            }

            AccessibilityEvent.TYPE_WINDOW_CONTENT_CHANGED -> {
                // DISABLED: This was counting too many events (buttons, comments, etc.)
                // We rely only on TYPE_VIEW_SCROLLED now for accuracy
            }
        }
    }

    private fun updateDynamicLimits(packageName: String, scrolls: Int, timeSpentMillis: Long) {
        // Never track or lock our own app
        if (packageName == "com.setlimit.app") return
        
        val jsonStr = prefs.getString("flutter.saved_app_limits", "[]") ?: "[]"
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

                // Add time and scroll usage
                var changedUsage = false
                val limitId = limitObj.optString("id", "")
                
                if (timeSpentMillis > 0 && limitId.isNotEmpty()) {
                    val prevMillis = prefs.getLong("flutter.LIMIT_MILLIS_$limitId", 0L)
                    val totalMillis = prevMillis + timeSpentMillis
                    val addedMinutes = (totalMillis / 60000).toInt()
                    val remainderMillis = totalMillis % 60000
                    prefs.edit().putLong("flutter.LIMIT_MILLIS_$limitId", remainderMillis).apply()

                    if (addedMinutes > 0) {
                        val currentMins = limitObj.optInt("currentTimeUsedMinutes", 0)
                        limitObj.put("currentTimeUsedMinutes", currentMins + addedMinutes)
                        changedUsage = true
                    }
                }

                if (scrolls > 0) {
                    val currentScrolls = limitObj.optInt("currentScrollUsed", 0)
                    limitObj.put("currentScrollUsed", currentScrolls + scrolls)
                    changedUsage = true
                    Log.d(TAG, "Scroll counted for $packageName: ${currentScrolls + scrolls}")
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
                    if (hasScrollable && scrollLimit > 0 && curScroll >= scrollLimit) {
                        limitReached = true
                        limitType = "scroll"
                        Log.d(TAG, "Scroll limit reached: $curScroll >= $scrollLimit")
                    }
                    if (totalTimeLimit > 0 && curTime >= totalTimeLimit) {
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
                    }
                }
            }

            if (!foundMatch) {
                Log.d(TAG, "No limit configuration found for $packageName")
            }

            if (modified) {
                val updatedJson = array.toString()
                // Use commit() instead of apply() for immediate, synchronous write
                // This ensures Flutter can read the updated values right away
                val success = prefs.edit().putString("flutter.saved_app_limits", updatedJson).commit()
                if (success) {
                    Log.d(TAG, "✓ Updated saved_app_limits in SharedPreferences (immediate)")
                } else {
                    Log.e(TAG, "✗ Failed to update saved_app_limits")
                }
            }
        } catch (e: Exception) {
            Log.e(TAG, "Error parsing saved_app_limits: ${e.message}")
            e.printStackTrace()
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
            val cleanStr = if (isoString.contains(".")) isoString.substringBefore(".") else isoString
            return format.parse(cleanStr)
        } catch (e: Exception) {
            return null
        }
    }
    
    private fun formatIsoDate(date: Date): String {
        val format = SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss.SSS", Locale.US)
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
               packageName == "com.google.android.youtube"
    }

    private fun incrementCounter(appType: String) {
        val (countKey, limitKey) = when (appType) {
            "instagram" -> "flutter.INSTAGRAM_COUNT" to "flutter.INSTAGRAM_LIMIT"
            "youtube" -> "flutter.YOUTUBE_COUNT" to "flutter.YOUTUBE_LIMIT"
            else -> return
        }

        val currentCount = prefs.getLong(countKey, 0L)
        val limit = prefs.getLong(limitKey, 50L)

        val newCount = currentCount + 1

        prefs.edit().putLong(countKey, newCount).apply()

        Log.d(TAG, "[$appType] Count: $newCount / $limit")

        MainActivity.methodChannelInstance?.invokeMethod("onCounterUpdated", mapOf(
            "appType" to appType,
            "count" to newCount.toInt()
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