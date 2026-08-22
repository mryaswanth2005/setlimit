package com.setlimit.app

import android.app.*
import android.app.KeyguardManager
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.graphics.PixelFormat
import android.graphics.Color
import android.os.Build
import android.os.IBinder
import android.util.Log
import android.view.Gravity
import android.view.LayoutInflater
import android.view.MotionEvent
import android.view.View
import android.view.WindowManager
import android.widget.TextView
import androidx.core.app.NotificationCompat

class OverlayService : Service() {
    
    private fun getFlutterPrefs(): SharedPreferences {
        return getSharedPreferences(
            "FlutterSharedPreferences",
            Context.MODE_MULTI_PROCESS
        )
    }

    private val TAG = "OverlayService"
    private var windowManager: WindowManager? = null
    private var bubbleView: View? = null
    private var counterBubbleView: View? = null
    private var lockView: View? = null
    private val CHANNEL_ID = "reel_tracker_overlay"
    private val NOTIFICATION_ID = 1
    private var currentAppType: String = "instagram"
    private var lockedAppPackage: String? = null  // Track which app is locked
    private var counterBubbleParams: WindowManager.LayoutParams? = null
    
    // Countdown Ticker variables
    private var countdownTextView: TextView? = null
    private var lockEndDate: java.util.Date? = null
    private val countdownHandler = android.os.Handler(android.os.Looper.getMainLooper())
    private val countdownRunnable = object : Runnable {
        override fun run() {
            updateCountdownText()
            countdownHandler.postDelayed(this, 1000)
        }
    }
    
    override fun onCreate() {
        super.onCreate()
        Log.d(TAG, "OverlayService onCreate")
        windowManager = getSystemService(Context.WINDOW_SERVICE) as WindowManager
        createNotificationChannel()
        startForeground(NOTIFICATION_ID, createNotification())
    }
    
    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        Log.d(TAG, "onStartCommand: action=${intent?.action}")
        when (intent?.action) {
            "SHOW_LOCK_SCREEN" -> {
                val appType = intent.getStringExtra("appType") ?: "instagram"
                showLockScreen(appType)
            }
            "HIDE_LOCK_SCREEN" -> {
                hideLockScreen()
            }
            "UNLOCK_AFTER_AD" -> {
                Log.d(TAG, "Unlocking after ad watched")
                hideLockScreen()
                // Clear the lock from saved limits
                if (!lockedAppPackage.isNullOrEmpty()) {
                    clearLockForApp(lockedAppPackage!!)
                    // Restore the locked app to foreground
                    restoreLockedApp()
                }
            }
            "RESET_AD_BUTTON" -> {
                // If ad failed to load, revert button
                lockView?.let { view ->
                    try {
                        val buttonContainer = (view as android.widget.LinearLayout).getChildAt(view.childCount - 1) as android.widget.LinearLayout
                        val button = buttonContainer.getChildAt(0) as TextView
                        if (button.text.toString().contains("Loading")) {
                            button.text = "Urgent to Unlock ⏰"
                            button.isEnabled = true
                        }
                    } catch (e: Exception) {
                        Log.e(TAG, "Failed to reset ad button: ${e.message}")
                    }
                }
            }
            "SHOW_COUNTER_BUBBLE" -> {
                val appType = intent.getStringExtra("appType") ?: "instagram"
                Log.d(TAG, "SHOW_COUNTER_BUBBLE for $appType")
                showCounterBubble(appType)
            }
            "HIDE_COUNTER_BUBBLE" -> {
                hideCounterBubble()
            }
            "UPDATE_COUNTER_BUBBLE" -> {
                val appType = intent.getStringExtra("appType") ?: currentAppType
                val count = intent.getIntExtra("count", 0)
                val limit = intent.getIntExtra("limit", 0)
                updateCounterBubble(appType, count, limit)
            }
            else -> {
                // Do NOT show the purple bubble on generic starts.
                // Counter bubble (showCounterBubble) is shown explicitly via SHOW_COUNTER_BUBBLE.
                Log.d(TAG, "onStartCommand: no specific action, ignoring")
            }
        }
        return START_STICKY
    }
    
    private fun showBubble() {
        if (bubbleView != null) return // Already showing
        
        // Create bubble view
        bubbleView = createBubbleView()
        
        val params = WindowManager.LayoutParams(
            WindowManager.LayoutParams.WRAP_CONTENT,
            WindowManager.LayoutParams.WRAP_CONTENT,
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
            } else {
                WindowManager.LayoutParams.TYPE_PHONE
            },
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE,
            PixelFormat.TRANSLUCENT
        )
        
        params.gravity = Gravity.TOP or Gravity.START
        params.x = 100
        params.y = 100
        
        windowManager?.addView(bubbleView, params)
        
        // Make bubble draggable
        makeDraggable(bubbleView!!, params)
        
        // Start updating counter
        updateBubbleCounter()
    }
    
    private fun makeDraggable(view: View, params: WindowManager.LayoutParams) {
        var initialX = 0
        var initialY = 0
        var initialTouchX = 0f
        var initialTouchY = 0f
        
        view.setOnTouchListener { _, event ->
            when (event.action) {
                MotionEvent.ACTION_DOWN -> {
                    initialX = params.x
                    initialY = params.y
                    initialTouchX = event.rawX
                    initialTouchY = event.rawY
                    true
                }
                MotionEvent.ACTION_MOVE -> {
                    params.x = initialX + (event.rawX - initialTouchX).toInt()
                    params.y = initialY + (event.rawY - initialTouchY).toInt()
                    windowManager?.updateViewLayout(view, params)
                    true
                }
                else -> false
            }
        }
    }
    
    private fun showCounterBubble(appType: String) {
        Log.d(TAG, "showCounterBubble called for $appType")
        currentAppType = appType
        
        if (counterBubbleView != null) {
            Log.d(TAG, "Counter bubble already exists, updating")
            // Just update the existing bubble
            updateCounterBubbleFromPrefs(appType)
            return
        }
        
        try {
            // Create counter bubble view
            val textView = TextView(this)
            textView.text = "0/0"
            textView.textSize = 16f
            textView.setTextColor(Color.WHITE)
            textView.gravity = Gravity.CENTER
            textView.setPadding(32, 20, 32, 20)
            
            // Create rounded background
            val drawable = android.graphics.drawable.GradientDrawable()
            drawable.shape = android.graphics.drawable.GradientDrawable.RECTANGLE
            drawable.cornerRadius = 50f
            
            // Set background color based on app
            if (appType == "instagram") {
                drawable.setColor(Color.parseColor("#E1306C")) // Instagram pink
            } else {
                drawable.setColor(Color.parseColor("#FF0000")) // YouTube red
            }
            
            // Add border for visibility
            drawable.setStroke(3, Color.WHITE)
            textView.background = drawable
            
            counterBubbleView = textView
            
            counterBubbleParams = WindowManager.LayoutParams(
                WindowManager.LayoutParams.WRAP_CONTENT,
                WindowManager.LayoutParams.WRAP_CONTENT,
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
                } else {
                    WindowManager.LayoutParams.TYPE_PHONE
                },
                WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE,
                PixelFormat.TRANSLUCENT
            )
            
            counterBubbleParams?.gravity = Gravity.TOP or Gravity.END
            counterBubbleParams?.x = 20
            counterBubbleParams?.y = 150
            
            Log.d(TAG, "Adding counter bubble view to window manager")
            windowManager?.addView(counterBubbleView, counterBubbleParams)
            Log.d(TAG, "Counter bubble view added successfully")
            
            // Make it draggable
            makeDraggable(counterBubbleView!!, counterBubbleParams!!)
            
            // Initial update from SharedPreferences
            updateCounterBubbleFromPrefs(appType)
        } catch (e: Exception) {
            Log.e(TAG, "Error showing counter bubble: ${e.message}", e)
        }
    }

    private fun updateCounterBubbleFromPrefs(packageName: String) {
        val prefs = getSharedPreferences("FlutterSharedPreferences", Context.MODE_MULTI_PROCESS)
        val jsonStr = prefs.getString("flutter.saved_app_limits", "[]") ?: "[]"
        
        try {
            val array = org.json.JSONArray(jsonStr)
            for (i in 0 until array.length()) {
                val limitObj = array.getJSONObject(i)
                val apps = limitObj.getJSONArray("apps")
                var match = false
                var appName = packageName
                for (j in 0 until apps.length()) {
                    val app = apps.getJSONObject(j)
                    if (app.optString("packageName") == packageName) {
                        match = true
                        appName = app.optString("name", packageName)
                        break
                    }
                }
                
                if (match) {
                    val count = limitObj.optInt("currentScrollUsed", 0)
                    val limit = limitObj.optInt("scrollLimit", 0)
                    
                    if (limit > 0) {
                        updateCounterBubble(packageName, count, limit, appName)
                    } else {
                        // If no scroll limit, maybe show time? No, usually bubble is for scrolls
                        updateCounterBubble(packageName, count, 0, appName)
                    }
                    return
                }
            }
        } catch (e: Exception) {
            Log.e(TAG, "Error updating bubble from JSON: ${e.message}")
        }
        
        // Hide if no limit found for this app
        hideCounterBubble()
    }
    
    private fun updateCounterBubble(packageName: String, count: Int, limit: Int, appName: String = "") {
        val view = counterBubbleView
        if (view is TextView) {
            val emoji = when {
                packageName.contains("instagram") -> "📸"
                packageName.contains("youtube") -> "🎬"
                packageName.contains("tiktok") -> "📱"
                packageName.contains("snapchat") -> "👻"
                else -> "📊"
            }
            
            if (limit > 0) {
                view.text = "$emoji $count/$limit"
            } else {
                view.text = "$emoji $count"
            }
            
            val percentage = if (limit > 0) count.toFloat() / limit else 0f
            
            // Create rounded background with appropriate color
            val drawable = android.graphics.drawable.GradientDrawable()
            drawable.shape = android.graphics.drawable.GradientDrawable.RECTANGLE
            drawable.cornerRadius = 50f
            drawable.setStroke(3, android.graphics.Color.WHITE)
            
            val color = when {
                percentage >= 1.0f -> android.graphics.Color.RED
                percentage >= 0.8f -> 0xFFE65100.toInt() // Dark Orange
                packageName.contains("instagram") -> 0xFFE1306C.toInt()
                packageName.contains("youtube") -> 0xFFFF0000.toInt()
                else -> 0xFF263A96.toInt()
            }
            drawable.setColor(color)
            view.background = drawable
        }
    }

    
    private fun hideCounterBubble() {
        counterBubbleView?.let {
            try {
                windowManager?.removeView(it)
            } catch (e: Exception) {
                // View may already be removed
            }
            counterBubbleView = null
            counterBubbleParams = null
        }
    }
    
    private fun showLockScreen(appType: String) {
        // Never show lock screen for our own app
        if (appType == "com.setlimit.app") return
        
        // Store the locked app package for later restoration
        lockedAppPackage = appType
        
        if (lockView != null) {
            Log.d(TAG, "Lock screen already showing, skipping recreation")
            return
        }
        
        lockView = createLockView(appType)
        
        val params = WindowManager.LayoutParams(
            WindowManager.LayoutParams.MATCH_PARENT,
            WindowManager.LayoutParams.MATCH_PARENT,
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
            } else {
                WindowManager.LayoutParams.TYPE_PHONE
            },
            // Allow home button and system keys while showing overlay
            WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN,
            PixelFormat.TRANSLUCENT
        )
        
        params.gravity = Gravity.CENTER
        
        windowManager?.addView(lockView, params)
        
        // Start countdown ticker
        countdownHandler.post(countdownRunnable)
    }
    
    private fun createBubbleView(): View {
        val view = View(this)
        view.layoutParams = WindowManager.LayoutParams(
            150,
            150
        )
        
        // Create a simple colored circle with text
        // In a real app, you would use a proper layout XML
        val textView = TextView(this)
        textView.text = "0"
        textView.textSize = 20f
        textView.setTextColor(Color.WHITE)
        textView.setBackgroundColor(Color.parseColor("#9C27B0"))
        textView.gravity = Gravity.CENTER
        textView.setPadding(20, 20, 20, 20)
        textView.layoutParams = WindowManager.LayoutParams(
            150,
            150
        )
        
        return textView
    }
    
    private fun updateBubbleCounter() {
        // Read SharedPreferences less frequently on background thread
        Thread {
            try {
                val prefs = getFlutterPrefs()
                val instagramCount = prefs.getLong("flutter.INSTAGRAM_COUNT", 0L).toInt()
                val youtubeCount = prefs.getLong("flutter.YOUTUBE_COUNT", 0L).toInt()
                val total = instagramCount + youtubeCount
                
                // Update UI on main thread
                bubbleView?.post {
                    if (bubbleView != null) {
                        val view = bubbleView
                        if (view is TextView) {
                            // Only update if value changed
                            if (view.text.toString() != total.toString()) {
                                view.text = total.toString()
                                
                                // Change color based on limit
                                val bgColor = when {
                                    total > 100 -> Color.RED
                                    total > 80 -> Color.parseColor("#FF9800")
                                    else -> Color.parseColor("#9C27B0")
                                }
                                view.setBackgroundColor(bgColor)
                            }
                        }
                    }
                }
            } catch (e: Exception) {
                Log.e(TAG, "Error updating bubble counter: ${e.message}")
            }
        }.start()
        
        // Update less frequently (every 5 seconds instead of 1)
        bubbleView?.postDelayed({
            if (bubbleView != null) {
                updateBubbleCounter()
            }
        }, 5000)
    }
    
    private fun createLockView(appType: String): View {
        // Determine app name and lock info from saved limits
        var appName = when (appType) {
            "instagram", "com.instagram.android" -> "Instagram"
            "youtube", "com.google.android.youtube" -> "YouTube"
            else -> appType
        }
        var lockRemainingText = ""
        var scrollInfo = ""
        var timeInfo = ""
        
        try {
            val prefs = getFlutterPrefs()
            val jsonStr = prefs.getString("flutter.saved_app_limits", "[]") ?: "[]"
            val array = org.json.JSONArray(jsonStr)
            for (i in 0 until array.length()) {
                val limitObj = array.getJSONObject(i)
                val apps = limitObj.getJSONArray("apps")
                var match = false
                for (j in 0 until apps.length()) {
                    val app = apps.getJSONObject(j)
                    val pkg = app.optString("packageName", "")
                    if (pkg == appType || pkg == "com.instagram.android" && appType == "instagram" || pkg == "com.google.android.youtube" && appType == "youtube") {
                        match = true
                        if (appName == appType) {
                            appName = app.optString("name", appType)
                        }
                        break
                    }
                }
                if (match) {
                    // Lock remaining time
                    val lockEndStr = limitObj.optString("lockEndTime", "")
                    if (lockEndStr.isNotEmpty()) {
                        try {
                            val format = java.text.SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss", java.util.Locale.US)
                            format.timeZone = java.util.TimeZone.getTimeZone("UTC") // FIX: Set UTC
                            val cleanStr = if (lockEndStr.contains(".")) lockEndStr.substringBefore(".") else lockEndStr
                            val finalStr = if (cleanStr.endsWith("Z")) cleanStr.substringBefore("Z") else cleanStr
                            val lockEnd = format.parse(finalStr)
                            if (lockEnd != null) {
                                lockEndDate = lockEnd // Store ref
                                val remainMs = lockEnd.time - System.currentTimeMillis()
                                if (remainMs > 0) {
                                    val totalSecs = (remainMs / 1000).toInt()
                                    val hours = totalSecs / 3600
                                    val mins = (totalSecs % 3600) / 60
                                    val secs = totalSecs % 60
                                    lockRemainingText = if (hours > 0) "${hours}h ${mins}m ${secs}s" else "${mins}m ${secs}s"
                                } else {
                                    lockRemainingText = "Unlocking soon..."
                                }
                            }
                        } catch (_: Exception) {}
                    }
                    // Scroll info
                    val hasScrollable = limitObj.optBoolean("hasScrollableApp", false)
                    val scrollLimit = limitObj.optInt("scrollLimit", 0)
                    val curScroll = limitObj.optInt("currentScrollUsed", 0)
                    if (hasScrollable && scrollLimit > 0) {
                        scrollInfo = "$curScroll / $scrollLimit scrolls used"
                    }
                    // Time info
                    val hoursLimit = limitObj.optInt("timeLimitHours", 0)
                    val minsLimit = limitObj.optInt("timeLimitMinutes", 0)
                    val totalTimeLimit = (hoursLimit * 60) + minsLimit
                    val curTime = limitObj.optInt("currentTimeUsedMinutes", 0)
                    if (totalTimeLimit > 0) {
                        timeInfo = "$curTime / $totalTimeLimit min used"
                    }
                    break
                }
            }
        } catch (_: Exception) {}

        // Build a proper layout
        val density = resources.displayMetrics.density
        fun dp(value: Int): Int = (value * density).toInt()

        // Root container
        val root = android.widget.LinearLayout(this)
        root.orientation = android.widget.LinearLayout.VERTICAL
        root.gravity = Gravity.CENTER
        root.setBackgroundColor(Color.parseColor("#F0000000"))
        root.setPadding(dp(32), dp(48), dp(32), dp(48))

        // Lock icon circle
        val iconContainer = android.widget.FrameLayout(this)
        val iconSize = dp(120)
        val iconParams = android.widget.LinearLayout.LayoutParams(iconSize, iconSize)
        iconParams.gravity = Gravity.CENTER
        iconContainer.layoutParams = iconParams

        val iconBg = android.graphics.drawable.GradientDrawable()
        iconBg.shape = android.graphics.drawable.GradientDrawable.OVAL
        iconBg.setColor(Color.parseColor("#D32F2F"))
        iconContainer.background = iconBg

        val lockIcon = TextView(this)
        lockIcon.text = "\uD83D\uDD12"
        lockIcon.textSize = 48f
        lockIcon.gravity = Gravity.CENTER
        val lockIconParams = android.widget.FrameLayout.LayoutParams(
            android.widget.FrameLayout.LayoutParams.MATCH_PARENT,
            android.widget.FrameLayout.LayoutParams.MATCH_PARENT
        )
        lockIcon.layoutParams = lockIconParams
        iconContainer.addView(lockIcon)
        root.addView(iconContainer)

        // Spacer
        root.addView(View(this).also {
            it.layoutParams = android.widget.LinearLayout.LayoutParams(
                android.widget.LinearLayout.LayoutParams.MATCH_PARENT, dp(28)
            )
        })

        // Title
        val title = TextView(this)
        title.text = "Limit Reached"
        title.textSize = 28f
        title.setTextColor(Color.WHITE)
        title.gravity = Gravity.CENTER
        title.setTypeface(null, android.graphics.Typeface.BOLD)
        root.addView(title)

        // Spacer
        root.addView(View(this).also {
            it.layoutParams = android.widget.LinearLayout.LayoutParams(
                android.widget.LinearLayout.LayoutParams.MATCH_PARENT, dp(8)
            )
        })

        // App name
        val appNameView = TextView(this)
        appNameView.text = appName
        appNameView.textSize = 18f
        appNameView.setTextColor(Color.parseColor("#EF9A9A"))
        appNameView.gravity = Gravity.CENTER
        appNameView.setTypeface(null, android.graphics.Typeface.BOLD)
        root.addView(appNameView)

        // Spacer
        root.addView(View(this).also {
            it.layoutParams = android.widget.LinearLayout.LayoutParams(
                android.widget.LinearLayout.LayoutParams.MATCH_PARENT, dp(24)
            )
        })

        // Info card container
        val cardContainer = android.widget.LinearLayout(this)
        cardContainer.orientation = android.widget.LinearLayout.VERTICAL
        cardContainer.setPadding(dp(20), dp(16), dp(20), dp(16))
        val cardBg = android.graphics.drawable.GradientDrawable()
        cardBg.setColor(Color.parseColor("#1AFFFFFF"))
        cardBg.cornerRadius = dp(16).toFloat()
        cardContainer.background = cardBg
        val cardParams = android.widget.LinearLayout.LayoutParams(
            android.widget.LinearLayout.LayoutParams.MATCH_PARENT,
            android.widget.LinearLayout.LayoutParams.WRAP_CONTENT
        )
        cardParams.setMargins(dp(8), 0, dp(8), 0)
        cardContainer.layoutParams = cardParams

        // Usage details
        if (scrollInfo.isNotEmpty()) {
            val scrollRow = createInfoRow("\uD83D\uDCDC", "Scrolls", scrollInfo, density)
            cardContainer.addView(scrollRow)
        }
        if (timeInfo.isNotEmpty()) {
            if (scrollInfo.isNotEmpty()) {
                // Divider
                val divider = View(this)
                divider.setBackgroundColor(Color.parseColor("#33FFFFFF"))
                divider.layoutParams = android.widget.LinearLayout.LayoutParams(
                    android.widget.LinearLayout.LayoutParams.MATCH_PARENT, dp(1)
                ).also { it.setMargins(0, dp(10), 0, dp(10)) }
                cardContainer.addView(divider)
            }
            val timeRow = createInfoRow("\u23F1", "Time", timeInfo, density)
            cardContainer.addView(timeRow)
        }

        if (scrollInfo.isNotEmpty() || timeInfo.isNotEmpty()) {
            root.addView(cardContainer)

            // Spacer
            root.addView(View(this).also {
                it.layoutParams = android.widget.LinearLayout.LayoutParams(
                    android.widget.LinearLayout.LayoutParams.MATCH_PARENT, dp(20)
                )
            })
        }

        // Countdown card
        if (lockRemainingText.isNotEmpty()) {
            val countdownCard = android.widget.LinearLayout(this)
            countdownCard.orientation = android.widget.LinearLayout.VERTICAL
            countdownCard.gravity = Gravity.CENTER
            countdownCard.setPadding(dp(20), dp(16), dp(20), dp(16))
            val countdownBg = android.graphics.drawable.GradientDrawable()
            countdownBg.setColor(Color.parseColor("#0DFFFFFF"))
            countdownBg.cornerRadius = dp(16).toFloat()
            countdownCard.background = countdownBg
            val countdownParams = android.widget.LinearLayout.LayoutParams(
                android.widget.LinearLayout.LayoutParams.MATCH_PARENT,
                android.widget.LinearLayout.LayoutParams.WRAP_CONTENT
            )
            countdownParams.setMargins(dp(8), 0, dp(8), 0)
            countdownCard.layoutParams = countdownParams

            val unlockLabel = TextView(this)
            unlockLabel.text = "Unlocks In"
            unlockLabel.textSize = 14f
            unlockLabel.setTextColor(Color.parseColor("#99FFFFFF"))
            unlockLabel.gravity = Gravity.CENTER
            countdownCard.addView(unlockLabel)

            // Spacer
            countdownCard.addView(View(this).also {
                it.layoutParams = android.widget.LinearLayout.LayoutParams(
                    android.widget.LinearLayout.LayoutParams.MATCH_PARENT, dp(6)
                )
            })

            val countdownText = TextView(this)
            countdownText.text = lockRemainingText
            countdownText.textSize = 32f
            countdownText.setTextColor(Color.WHITE)
            countdownText.gravity = Gravity.CENTER
            countdownText.setTypeface(null, android.graphics.Typeface.BOLD)
            countdownCard.addView(countdownText)
            
            countdownTextView = countdownText // Store ref

            root.addView(countdownCard)

            // Spacer
            root.addView(View(this).also {
                it.layoutParams = android.widget.LinearLayout.LayoutParams(
                    android.widget.LinearLayout.LayoutParams.MATCH_PARENT, dp(24)
                )
            })
        }

        // "Take a break" message
        val breakMsg = TextView(this)
        breakMsg.text = "\uD83C\uDF31 Take a break, do something else!"
        breakMsg.textSize = 15f
        breakMsg.setTextColor(Color.parseColor("#A5D6A7"))
        breakMsg.gravity = Gravity.CENTER
        root.addView(breakMsg)

        // Spacer
        root.addView(View(this).also {
            it.layoutParams = android.widget.LinearLayout.LayoutParams(
                android.widget.LinearLayout.LayoutParams.MATCH_PARENT, dp(32)
            )
        })

        // Button container for both buttons
        val buttonContainer = android.widget.LinearLayout(this)
        buttonContainer.orientation = android.widget.LinearLayout.VERTICAL
        buttonContainer.layoutParams = android.widget.LinearLayout.LayoutParams(
            android.widget.LinearLayout.LayoutParams.MATCH_PARENT,
            android.widget.LinearLayout.LayoutParams.WRAP_CONTENT
        )
        
        // "Urgent to Unlock" button
        val button = TextView(this)
        button.text = "Urgent to Unlock ⏰"
        button.textSize = 18f
        button.setTextColor(Color.WHITE)
        button.gravity = Gravity.CENTER
        button.setTypeface(null, android.graphics.Typeface.BOLD)
        button.setPadding(dp(32), dp(16), dp(32), dp(16))
        val btnBg = android.graphics.drawable.GradientDrawable()
        btnBg.setColor(Color.parseColor("#E53935")) // Red color for visibility
        btnBg.cornerRadius = dp(12).toFloat()
        button.background = btnBg
        val btnParams = android.widget.LinearLayout.LayoutParams(
            android.widget.LinearLayout.LayoutParams.MATCH_PARENT,
            android.widget.LinearLayout.LayoutParams.WRAP_CONTENT
        )
        btnParams.setMargins(dp(20), 0, dp(20), 0)
        button.layoutParams = btnParams
        button.isClickable = true
        button.isFocusable = true
        button.setOnClickListener {
            Log.d(TAG, "Watch Ad button clicked")
            button.text = "Loading Ad... ⏳"
            button.isEnabled = false
            showRewardedAd()
        }
        buttonContainer.addView(button)
        
        // Spacer between buttons
        buttonContainer.addView(View(this).also {
            it.layoutParams = android.widget.LinearLayout.LayoutParams(
                android.widget.LinearLayout.LayoutParams.MATCH_PARENT, dp(12)
            )
        })
        
        // "Wait to Unlock" button
        val setLimitButton = TextView(this)
        setLimitButton.text = "Wait to Unlock ⏱️"
        setLimitButton.textSize = 18f
        setLimitButton.setTextColor(Color.WHITE)
        setLimitButton.gravity = Gravity.CENTER
        setLimitButton.setTypeface(null, android.graphics.Typeface.BOLD)
        setLimitButton.setPadding(dp(32), dp(16), dp(32), dp(16))
        val setLimitBg = android.graphics.drawable.GradientDrawable()
        setLimitBg.setColor(Color.parseColor("#1976D2")) // Blue color
        setLimitBg.cornerRadius = dp(12).toFloat()
        setLimitButton.background = setLimitBg
        val setLimitParams = android.widget.LinearLayout.LayoutParams(
            android.widget.LinearLayout.LayoutParams.MATCH_PARENT,
            android.widget.LinearLayout.LayoutParams.WRAP_CONTENT
        )
        setLimitParams.setMargins(dp(20), 0, dp(20), 0)
        setLimitButton.layoutParams = setLimitParams
        setLimitButton.isClickable = true
        setLimitButton.isFocusable = true
        setLimitButton.setOnClickListener {
            Log.d(TAG, "Open App button clicked")
            hideLockScreen()
            val intent = Intent(this, MainActivity::class.java)
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            startActivity(intent)
        }
        buttonContainer.addView(setLimitButton)
        
        root.addView(buttonContainer)

        // Make the root clickable but don't navigate (prevents passing taps through)
        root.isClickable = false
        root.isFocusable = false

        return root
    }

    private fun createInfoRow(emoji: String, label: String, value: String, density: Float): View {
        fun dp(v: Int): Int = (v * density).toInt()
        val row = android.widget.LinearLayout(this)
        row.orientation = android.widget.LinearLayout.HORIZONTAL
        row.gravity = Gravity.CENTER_VERTICAL
        row.setPadding(0, dp(4), 0, dp(4))

        val emojiView = TextView(this)
        emojiView.text = emoji
        emojiView.textSize = 20f
        emojiView.setPadding(0, 0, dp(12), 0)
        row.addView(emojiView)

        val labelView = TextView(this)
        labelView.text = label
        labelView.textSize = 14f
        labelView.setTextColor(Color.parseColor("#B0FFFFFF"))
        labelView.setTypeface(null, android.graphics.Typeface.BOLD)
        val labelParams = android.widget.LinearLayout.LayoutParams(0, android.widget.LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
        labelView.layoutParams = labelParams
        row.addView(labelView)

        val valueView = TextView(this)
        valueView.text = value
        valueView.textSize = 14f
        valueView.setTextColor(Color.WHITE)
        row.addView(valueView)

        return row
    }
    
    private fun hideLockScreen() {
        lockView?.let {
            try {
                windowManager?.removeView(it)
            } catch (_: Exception) {}
            lockView = null
        }
        countdownHandler.removeCallbacks(countdownRunnable)
        countdownTextView = null
        lockEndDate = null
    }
    
    private fun restoreLockedApp() {
        if (lockedAppPackage.isNullOrEmpty()) return
        
        Log.d(TAG, "Restoring locked app: $lockedAppPackage")
        try {
            val launchIntent = packageManager?.getLaunchIntentForPackage(lockedAppPackage!!)
            if (launchIntent != null) {
                launchIntent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_REORDER_TO_FRONT)
                startActivity(launchIntent)
            } else {
                Log.w(TAG, "Could not find launch intent for package: $lockedAppPackage")
            }
        } catch (e: Exception) {
            Log.e(TAG, "Error restoring locked app: ${e.message}", e)
        }
    }
    
    private fun clearLockForApp(packageName: String) {
        Log.d(TAG, "Clearing lock for app: $packageName")
        // Run on background thread to avoid blocking main thread
        Thread {
            try {
                val prefs = getFlutterPrefs()
                val jsonStr = prefs.getString("flutter.saved_app_limits", "[]") ?: "[]"
                val array = org.json.JSONArray(jsonStr)
                
                var updated = false
                for (i in 0 until array.length()) {
                    val limitObj = array.getJSONObject(i)
                    val apps = limitObj.getJSONArray("apps")
                    
                    // Check if this limit matches the package
                    for (j in 0 until apps.length()) {
                        val app = apps.getJSONObject(j)
                        if (app.optString("packageName", "") == packageName) {
                            limitObj.put("isLocked", false)
                            limitObj.remove("lockEndTime")
                            limitObj.put("currentScrollUsed", 0)
                            limitObj.put("currentTimeUsedMinutes", 0)
                            limitObj.put("currentTimeUsedSeconds", 0)
                            
                            val limitId = limitObj.optString("id", "")
                            if (limitId.isNotEmpty()) {
                                prefs.edit().remove("flutter.LIMIT_MILLIS_$limitId").apply()
                            }
                            Log.d(TAG, "Cleared lock and successfully reset tracking counts for $packageName")
                            updated = true
                            break
                        }
                    }
                    if (updated) break
                }
                
                // Save updated limits back to SharedPreferences on background thread
                if (updated) {
                    prefs.edit().putString("flutter.saved_app_limits", array.toString()).commit()
                    Log.d(TAG, "Updated saved_app_limits in SharedPreferences")
                }
            } catch (e: Exception) {
                Log.e(TAG, "Error clearing lock: ${e.message}", e)
            }
        }.start()
    }
    
    private fun showRewardedAd() {
        Log.d(TAG, "Attempting to show rewarded ad...")

        // Do NOT attempt to show an ad if the device is currently locked (keyguard active).
        // Ads require user interaction and must NOT be triggered on the device lock screen.
        val keyguardManager = getSystemService(Context.KEYGUARD_SERVICE) as? KeyguardManager
        if (keyguardManager?.isKeyguardLocked == true) {
            Log.d(TAG, "Device is locked (keyguard active). Skipping ad display.")
            // Reset the button so user can try again once they unlock the phone
            lockView?.let { view ->
                try {
                    val buttonContainer = (view as android.widget.LinearLayout).getChildAt(view.childCount - 1) as android.widget.LinearLayout
                    val button = buttonContainer.getChildAt(0) as TextView
                    button.text = "Urgent to Unlock ⏰"
                    button.isEnabled = true
                } catch (e: Exception) {
                    Log.e(TAG, "Failed to reset ad button after keyguard check: ${e.message}")
                }
            }
            return
        }

        // IMPORTANT: The lock screen is a TYPE_APPLICATION_OVERLAY window that sits on top of
        // ALL activities including the ad Activity. We MUST hide it BEFORE launching the ad,
        // otherwise the overlay blocks the ad from being seen by the user.
        hideLockScreen()
        Log.d(TAG, "Lock overlay hidden before launching ad Activity")

        // Launch MainActivity to handle ad loading and display
        // (Ads must be loaded from Activity context, not Service context)
        val intent = Intent(this@OverlayService, MainActivity::class.java)
        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        intent.putExtra("showRewardedAd", true)
        intent.putExtra("lockedAppPackage", lockedAppPackage)
        intent.putExtra("adUnitId", "ca-app-pub-7909975883490602/1335387727")
        startActivity(intent)
    }
    
    private fun updateCountdownText() {
        val end = lockEndDate
        val view = countdownTextView
        if (end != null && view != null) {
            val remainMs = end.time - System.currentTimeMillis()
            if (remainMs > 0) {
                val totalSecs = (remainMs / 1000).toInt()
                val hours = totalSecs / 3600
                val mins = (totalSecs % 3600) / 60
                val secs = totalSecs % 60
                val text = if (hours > 0) "${hours}h ${mins}m ${secs}s" else "${mins}m ${secs}s"
                view.text = text
            } else {
                view.text = "Unlocking soon..."
                hideLockScreen()
                // Send intent to HIDE_OVERLAY if needed, or overlay is just lock view
            }
        }
    }
    
    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "Reel Tracker Overlay",
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "Shows floating bubble and lock screens"
            }
            
            val notificationManager = getSystemService(NotificationManager::class.java)
            notificationManager.createNotificationChannel(channel)
        }
    }
    
    private fun createNotification(): Notification {
        val intent = Intent(this, MainActivity::class.java)
        val pendingIntent = PendingIntent.getActivity(
            this,
            0,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        
        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle("Reel Tracker Active")
            .setContentText("Tracking your reel usage")
            .setSmallIcon(android.R.drawable.ic_menu_view)
            .setContentIntent(pendingIntent)
            .build()
    }
    
    override fun onDestroy() {
        super.onDestroy()
        bubbleView?.let { windowManager?.removeView(it) }
        counterBubbleView?.let { windowManager?.removeView(it) }
        lockView?.let { windowManager?.removeView(it) }
    }
    
    override fun onBind(intent: Intent?): IBinder? = null
}
