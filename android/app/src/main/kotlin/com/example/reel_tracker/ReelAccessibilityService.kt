package com.example.reel_tracker

import android.accessibilityservice.AccessibilityService
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.os.Build
import android.view.accessibility.AccessibilityEvent
import android.util.Log

class ReelAccessibilityService : AccessibilityService() {
    
    private val TAG = "ReelAccessibilityService"
    private var currentForegroundApp: String? = null
    private var lastInstagramCountTime = 0L
    private var lastYoutubeCountTime = 0L
    private val INSTAGRAM_DEBOUNCE_MS = 2000 // Minimum 2 seconds between counting for Instagram
    private val YOUTUBE_DEBOUNCE_MS = 3000 // Minimum 3 seconds between counting for YouTube (Shorts has more scroll events)
    private var lastInstagramScrollIndex: Int = -1 // Track the last scrolled-to index for Instagram
    private var lastYoutubeScrollIndex: Int = -1 // Track the last scrolled-to index for YouTube
    
    private val counterResetReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            val appType = intent?.getStringExtra("appType") ?: return
            checkAndUpdateLockStatus(appType)
        }
    }
    
    override fun onServiceConnected() {
        super.onServiceConnected()
        Log.d(TAG, "Accessibility Service Connected")
        
        // Register broadcast receiver for counter resets
        val filter = IntentFilter("com.example.reel_tracker.COUNTER_RESET")
        registerReceiver(counterResetReceiver, filter, RECEIVER_NOT_EXPORTED)
    }
    
    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        if (event == null) return
        
        val packageName = event.packageName?.toString() ?: return
        
        when (event.eventType) {
            AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED -> {
                // Track foreground app
                if (isTargetApp(packageName)) {
                    currentForegroundApp = packageName
                    // Reset scroll index for the app being entered
                    if (packageName == "com.instagram.android") {
                        lastInstagramScrollIndex = -1
                        showCounterBubble("instagram")
                    } else if (packageName == "com.google.android.youtube") {
                        lastYoutubeScrollIndex = -1
                        showCounterBubble("youtube")
                    }
                    Log.d(TAG, "Foreground app: $packageName")
                } else if (currentForegroundApp != null && 
                           packageName != "com.example.reel_tracker") {
                    // User switched away from tracked app
                    currentForegroundApp = null
                    lastInstagramScrollIndex = -1
                    lastYoutubeScrollIndex = -1
                    hideCounterBubble()
                }
            }
            
            AccessibilityEvent.TYPE_VIEW_SCROLLED -> {
                // Only count scroll events - most reliable for reels/shorts
                if (isTargetApp(packageName) && packageName == currentForegroundApp) {
                    handleScrollEvent(packageName, event)
                }
            }
        }
    }
    
    private fun isTargetApp(packageName: String): Boolean {
        return packageName == "com.instagram.android" || 
               packageName == "com.google.android.youtube"
    }
    
    private fun handleScrollEvent(packageName: String, event: AccessibilityEvent) {
        val className = event.className?.toString() ?: ""
        val fromIndex = event.fromIndex
        val toIndex = event.toIndex
        val currentTime = System.currentTimeMillis()
        
        // Get app-specific tracking variables
        val isInstagram = packageName == "com.instagram.android"
        val lastCountTime = if (isInstagram) lastInstagramCountTime else lastYoutubeCountTime
        val lastScrollIndex = if (isInstagram) lastInstagramScrollIndex else lastYoutubeScrollIndex
        val debounceMs = if (isInstagram) INSTAGRAM_DEBOUNCE_MS else YOUTUBE_DEBOUNCE_MS
        
        val timeSinceLastCount = currentTime - lastCountTime
        
        // Check if this is a RecyclerView/ViewPager (used by Reels and Shorts)
        val isReelsContainer = className.contains("RecyclerView", ignoreCase = true) ||
                               className.contains("ViewPager", ignoreCase = true)
        
        // YouTube-specific: Avoid counting scroll events from suggestion lists or comments
        val isYoutubeMainPlayer = if (!isInstagram) {
            !className.contains("Comment", ignoreCase = true) &&
            !className.contains("suggestion", ignoreCase = true)
        } else true
        
        // CRITICAL FIX: Only count when:
        // 1. toIndex is valid (>=0)
        // 2. toIndex is GREATER than lastScrollIndex (moved to a new position we haven't counted)
        //    This ensures each Short/Reel is counted exactly once
        val isNewPosition = toIndex >= 0 && toIndex > lastScrollIndex
        
        val hasEnoughTimeElapsed = timeSinceLastCount >= debounceMs
        
        Log.d(TAG, "[$packageName] SCROLL: Class=$className, from=$fromIndex, to=$toIndex, " +
              "lastIndex=$lastScrollIndex, isNewPosition=$isNewPosition, " +
              "timeElapsed=$timeSinceLastCount ms, debounce=$debounceMs ms")
        
        // Only count if:
        // 1. Enough time has passed (debounce)
        // 2. It's a reels/shorts container
        // 3. It's a new position (haven't counted this index yet)
        // 4. For YouTube, it's not a secondary scroll area
        if (hasEnoughTimeElapsed && isReelsContainer && isNewPosition && isYoutubeMainPlayer) {
            // Update scroll index ONLY when we actually count
            // This prevents skipping counts when debounce blocks an event
            if (isInstagram) {
                lastInstagramScrollIndex = toIndex
                lastInstagramCountTime = currentTime
            } else {
                lastYoutubeScrollIndex = toIndex
                lastYoutubeCountTime = currentTime
            }
            
            val appType = if (isInstagram) "instagram" else "youtube"
            
            Log.d(TAG, ">>> COUNTING reel/short for $appType (index: $toIndex)")
            incrementCounter(appType)
        }
    }
    
    private fun incrementCounter(appType: String) {
        val prefs = getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        
        // Get current count and limit
        val countKey = if (appType == "instagram") "flutter.INSTAGRAM_COUNT" else "flutter.YOUTUBE_COUNT"
        val limitKey = if (appType == "instagram") "flutter.INSTAGRAM_LIMIT" else "flutter.YOUTUBE_LIMIT"
        
        val currentCount = prefs.getLong(countKey, 0L)
        val limit = prefs.getLong(limitKey, 0L)
        
        // Check for ad unlock extra reels (stored as int by Flutter, so likely Long here)
        val extraReels = prefs.getLong("flutter.AD_EXTRA_REELS", 0L)
        val effectiveLimit = limit + extraReels
        
        // Increment counter
        val newCount = currentCount + 1
        prefs.edit().putLong(countKey, newCount).apply()
        
        Log.d(TAG, "[$appType] Count: $newCount / $effectiveLimit (Limit: $limit + Extra: $extraReels)")
        
        // Update counter bubble
        updateCounterBubble(appType, newCount.toInt(), effectiveLimit.toInt())
        
        // Notify Flutter
        notifyFlutter("onCounterUpdated", mapOf(
            "appType" to appType,
            "count" to newCount.toInt()
        ))
        
        // Check if limit reached
        if (newCount >= effectiveLimit) {
            handleLimitReached(appType)
        }
    }
    
    private fun handleLimitReached(appType: String) {
        Log.d(TAG, "Limit reached for $appType")
        
        // Notify Flutter
        notifyFlutter("onLimitReached", mapOf("appType" to appType))
        
        // Show lock overlay
        showLockOverlay(appType)
        
        // Also bring our app to foreground to show the ad unlock screen
        // This ensures the user sees the "Watch Ad" option immediately
        val intent = packageManager.getLaunchIntentForPackage("com.example.reel_tracker")
        if (intent != null) {
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
            intent.putExtra("route", "/lock_screen") // Pass info to open lock screen
            intent.putExtra("appType", appType)
            startActivity(intent)
        }
    }
    
    private fun showLockOverlay(appType: String) {
        val intent = Intent(this, OverlayService::class.java)
        intent.action = "SHOW_LOCK_SCREEN"
        intent.putExtra("appType", appType)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            startForegroundService(intent)
        } else {
            startService(intent)
        }
    }
    
    private fun checkAndUpdateLockStatus(appType: String) {
        val prefs = getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        val countKey = if (appType == "instagram") "flutter.INSTAGRAM_COUNT" else "flutter.YOUTUBE_COUNT"
        val limitKey = if (appType == "instagram") "flutter.INSTAGRAM_LIMIT" else "flutter.YOUTUBE_LIMIT"
        
        val currentCount = prefs.getLong(countKey, 0L)
        val limit = prefs.getLong(limitKey, 0L)
        val extraReels = prefs.getLong("flutter.AD_EXTRA_REELS", 0L)
        val effectiveLimit = limit + extraReels
        
        // Reset tracking state to prevent immediate re-counting after reset
        if (currentCount == 0L) {
            if (appType == "instagram") {
                lastInstagramScrollIndex = -1
                lastInstagramCountTime = System.currentTimeMillis() // Add cooldown period
            } else {
                lastYoutubeScrollIndex = -1
                lastYoutubeCountTime = System.currentTimeMillis() // Add cooldown period
            }
            Log.d(TAG, "Counter reset for $appType - tracking state cleared")
        }
        
        // If counter was reset and we're below limit, hide lock screen
        if (currentCount < effectiveLimit) {
            val intent = Intent(this, OverlayService::class.java)
            intent.action = "HIDE_LOCK_SCREEN"
            intent.putExtra("appType", appType)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                startForegroundService(intent)
            } else {
                startService(intent)
            }
        }
    }
    
    private fun notifyFlutter(method: String, arguments: Map<String, Any>) {
        try {
            MainActivity.methodChannelInstance?.invokeMethod(method, arguments)
        } catch (e: Exception) {
            Log.e(TAG, "Error notifying Flutter: ${e.message}")
        }
    }
    
    private fun showCounterBubble(appType: String) {
        val intent = Intent(this, OverlayService::class.java)
        intent.action = "SHOW_COUNTER_BUBBLE"
        intent.putExtra("appType", appType)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            startForegroundService(intent)
        } else {
            startService(intent)
        }
    }
    
    private fun hideCounterBubble() {
        val intent = Intent(this, OverlayService::class.java)
        intent.action = "HIDE_COUNTER_BUBBLE"
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            startForegroundService(intent)
        } else {
            startService(intent)
        }
    }
    
    private fun updateCounterBubble(appType: String, count: Int, limit: Int) {
        val intent = Intent(this, OverlayService::class.java)
        intent.action = "UPDATE_COUNTER_BUBBLE"
        intent.putExtra("appType", appType)
        intent.putExtra("count", count)
        intent.putExtra("limit", limit)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            startForegroundService(intent)
        } else {
            startService(intent)
        }
    }
    
    override fun onInterrupt() {
        Log.d(TAG, "Accessibility Service Interrupted")
    }
    
    override fun onDestroy() {
        super.onDestroy()
        try {
            unregisterReceiver(counterResetReceiver)
        } catch (e: Exception) {
            Log.e(TAG, "Error unregistering receiver: ${e.message}")
        }
    }
}
