package com.example.reel_tracker

import android.app.*
import android.content.Context
import android.content.Intent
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
    
    private val TAG = "OverlayService"
    private var windowManager: WindowManager? = null
    private var bubbleView: View? = null
    private var counterBubbleView: View? = null
    private var lockView: View? = null
    private val CHANNEL_ID = "reel_tracker_overlay"
    private val NOTIFICATION_ID = 1
    private var currentAppType: String = "instagram"
    private var counterBubbleParams: WindowManager.LayoutParams? = null
    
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
                showBubble()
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
    
    private fun updateCounterBubbleFromPrefs(appType: String) {
        val prefs = getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        val countKey = if (appType == "instagram") "flutter.INSTAGRAM_COUNT" else "flutter.YOUTUBE_COUNT"
        val limitKey = if (appType == "instagram") "flutter.INSTAGRAM_LIMIT" else "flutter.YOUTUBE_LIMIT"
        
        val count = prefs.getLong(countKey, 0L).toInt()
        val limit = prefs.getLong(limitKey, 0L).toInt()
        
        updateCounterBubble(appType, count, limit)
    }
    
    private fun updateCounterBubble(appType: String, count: Int, limit: Int) {
        val view = counterBubbleView
        if (view is TextView) {
            val emoji = if (appType == "instagram") "📸" else "🎬"
            view.text = "$emoji $count/$limit"
            
            // Create rounded background with appropriate color
            val drawable = android.graphics.drawable.GradientDrawable()
            drawable.shape = android.graphics.drawable.GradientDrawable.RECTANGLE
            drawable.cornerRadius = 50f
            drawable.setStroke(3, Color.WHITE)
            
            // Change background color based on progress
            val percentage = if (limit > 0) count.toFloat() / limit else 0f
            val bgColor = when {
                percentage >= 1.0f -> Color.parseColor("#D32F2F") // Red - at limit
                percentage >= 0.8f -> Color.parseColor("#FF9800") // Orange - near limit
                percentage >= 0.6f -> Color.parseColor("#FFC107") // Yellow - getting there
                else -> {
                    // Default app color
                    if (appType == "instagram") {
                        Color.parseColor("#E1306C") // Instagram pink
                    } else {
                        Color.parseColor("#FF0000") // YouTube red
                    }
                }
            }
            drawable.setColor(bgColor)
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
        if (lockView != null) return // Already showing
        
        lockView = createLockView(appType)
        
        val params = WindowManager.LayoutParams(
            WindowManager.LayoutParams.MATCH_PARENT,
            WindowManager.LayoutParams.MATCH_PARENT,
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
            } else {
                WindowManager.LayoutParams.TYPE_PHONE
            },
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                    WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL or
                    WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN,
            PixelFormat.TRANSLUCENT
        )
        
        params.gravity = Gravity.CENTER
        
        windowManager?.addView(lockView, params)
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
        val prefs = getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        val instagramCount = prefs.getLong("flutter.INSTAGRAM_COUNT", 0L).toInt()
        val youtubeCount = prefs.getLong("flutter.YOUTUBE_COUNT", 0L).toInt()
        val total = instagramCount + youtubeCount
        
        // Update text safely
        val view = bubbleView
        if (view is TextView) {
            view.text = total.toString()
            
            // Change color based on limit (simple heuristic for now)
            // Ideally we get limits too, but let's keep it simple
            if (total > 100) {
                 view.setBackgroundColor(Color.RED)
            } else if (total > 80) {
                 view.setBackgroundColor(Color.parseColor("#FF9800")) // Orange
            } else {
                 view.setBackgroundColor(Color.parseColor("#9C27B0")) // Purple
            }
        }
        
        // Update periodically
        bubbleView?.postDelayed({
            if (bubbleView != null) {
                updateBubbleCounter()
            }
        }, 1000)
    }
    
    private fun createLockView(appType: String): View {
        val textView = TextView(this)
        val appName = if (appType == "instagram") "Instagram" else "YouTube"
        textView.text = "🔒\n\nDaily Limit Reached!\n\n$appName is locked until midnight\n\n👇 Tap to Unlock Options"
        textView.textSize = 24f
        textView.setTextColor(Color.WHITE)
        textView.setBackgroundColor(Color.parseColor("#F5000000")) // Almost opaque black
        textView.gravity = Gravity.CENTER
        textView.setPadding(40, 40, 40, 40)
        
        // Make it block touches but clickable to open app
        textView.isClickable = true
        textView.isFocusable = true
        
        textView.setOnClickListener {
            // Launch Flutter app to show Ad Unlock screen
            val intent = packageManager.getLaunchIntentForPackage("com.example.reel_tracker")
            if (intent != null) {
                intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
                intent.putExtra("route", "/lock_screen")
                intent.putExtra("appType", appType)
                startActivity(intent)
                
                // Temporarily hide lock screen for 5 seconds to allow app to open
                // The app will verify limits and show its own lock screen
                hideLockScreen()
                
                // Re-enable after delay (handled by accessibility service technically, but good for safety)
                textView.postDelayed({
                    // rely on accessibility service to re-show if still locked
                }, 5000)
            }
        }
        
        return textView
    }
    
    private fun hideLockScreen() {
        lockView?.let {
            windowManager?.removeView(it)
            lockView = null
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
