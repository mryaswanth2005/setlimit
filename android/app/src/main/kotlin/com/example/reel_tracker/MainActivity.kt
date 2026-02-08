package com.example.reel_tracker

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.annotation.NonNull
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.Calendar

class MainActivity: FlutterActivity() {
    private val CHANNEL = "com.example.reel_tracker/main"
    private lateinit var methodChannel: MethodChannel
    
    companion object {
        var methodChannelInstance: MethodChannel? = null
    }

    override fun configureFlutterEngine(@NonNull flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        
        methodChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
        methodChannelInstance = methodChannel
        
        methodChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "getCounter" -> {
                    val appType = call.argument<String>("appType")
                    val count = getCounter(appType ?: "instagram")
                    result.success(count)
                }
                
                "setLimit" -> {
                    val appType = call.argument<String>("appType")
                    val limit = call.argument<Int>("limit")
                    if (appType != null && limit != null) {
                        setLimit(appType, limit)
                        result.success(null)
                    } else {
                        result.error("INVALID_ARGS", "Missing arguments", null)
                    }
                }
                
                "resetCounter" -> {
                    val appType = call.argument<String>("appType")
                    resetCounter(appType ?: "instagram")
                    result.success(null)
                }
                
                "requestPermissions" -> {
                    val granted = checkAndRequestPermissions()
                    result.success(granted)
                }
                
                "isAccessibilityServiceEnabled" -> {
                    val enabled = isAccessibilityServiceEnabled()
                    result.success(enabled)
                }
                
                "hasOverlayPermission" -> {
                    val granted = hasOverlayPermission()
                    result.success(granted)
                }
                
                "startOverlay" -> {
                    startOverlayService()
                    result.success(null)
                }
                
                "stopOverlay" -> {
                    stopOverlayService()
                    result.success(null)
                }
                
                "getSettings" -> {
                    val settings = getSettings()
                    result.success(settings)
                }
                
                "openAccessibilitySettings" -> {
                    openAccessibilitySettings()
                    result.success(null)
                }
                
                "openOverlaySettings" -> {
                    openOverlaySettings()
                    result.success(null)
                }
                
                else -> result.notImplemented()
            }
        }
        
        // Schedule midnight reset
        scheduleMidnightReset()
    }
    
    private fun getCounter(appType: String): Int {
        val prefs = getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        val key = if (appType == "instagram") "flutter.INSTAGRAM_COUNT" else "flutter.YOUTUBE_COUNT"
        return prefs.getLong(key, 0L).toInt() // Flutter ints are Longs in prefs
    }
    
    private fun setLimit(appType: String, limit: Int) {
        val prefs = getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        val key = if (appType == "instagram") "flutter.INSTAGRAM_LIMIT" else "flutter.YOUTUBE_LIMIT"
        prefs.edit().putLong(key, limit.toLong()).apply()
    }
    
    private fun resetCounter(appType: String) {
        val prefs = getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        val key = if (appType == "instagram") "flutter.INSTAGRAM_COUNT" else "flutter.YOUTUBE_COUNT"
        prefs.edit().putLong(key, 0L).apply()
        
        // Notify accessibility service to update lock status
        val intent = Intent("com.example.reel_tracker.COUNTER_RESET")
        intent.putExtra("appType", appType)
        sendBroadcast(intent)
    }
    
    private fun checkAndRequestPermissions(): Boolean {
        if (!hasOverlayPermission()) {
            openOverlaySettings()
        }
        if (!isAccessibilityServiceEnabled()) {
            openAccessibilitySettings()
        }
        return hasOverlayPermission() && isAccessibilityServiceEnabled()
    }
    
    private fun isAccessibilityServiceEnabled(): Boolean {
        val expectedComponentName = "com.example.reel_tracker/com.example.reel_tracker.ReelAccessibilityService"
        val enabledServicesSetting = Settings.Secure.getString(
            contentResolver,
            Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES
        ) ?: return false
        
        return enabledServicesSetting.contains(expectedComponentName)
    }
    
    private fun hasOverlayPermission(): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            Settings.canDrawOverlays(this)
        } else {
            true
        }
    }
    
    private fun startOverlayService() {
        if (hasOverlayPermission()) {
            val intent = Intent(this, OverlayService::class.java)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                startForegroundService(intent)
            } else {
                startService(intent)
            }
        }
    }
    
    private fun stopOverlayService() {
        val intent = Intent(this, OverlayService::class.java)
        stopService(intent)
    }
    
    private fun getSettings(): Map<String, Any> {
        val prefs = getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        return mapOf(
            "instagramLimit" to prefs.getLong("flutter.INSTAGRAM_LIMIT", 0L).toInt(),
            "youtubeLimit" to prefs.getLong("flutter.YOUTUBE_LIMIT", 0L).toInt(),
            "overlayEnabled" to prefs.getBoolean("flutter.OVERLAY_ENABLED", true)
        )
    }
    
    private fun openAccessibilitySettings() {
        val intent = Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS)
        intent.flags = Intent.FLAG_ACTIVITY_NEW_TASK
        startActivity(intent)
    }
    
    private fun openOverlaySettings() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            val intent = Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION)
            intent.data = Uri.parse("package:$packageName")
            intent.flags = Intent.FLAG_ACTIVITY_NEW_TASK
            startActivity(intent)
        }
    }
    
    private fun scheduleMidnightReset() {
        val alarmManager = getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val intent = Intent(this, MidnightResetReceiver::class.java)
        val pendingIntent = PendingIntent.getBroadcast(
            this,
            0,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        
        // Set alarm for midnight
        val calendar = Calendar.getInstance().apply {
            timeInMillis = System.currentTimeMillis()
            set(Calendar.HOUR_OF_DAY, 0)
            set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 0)
            
            // If midnight has passed, schedule for next day
            if (timeInMillis <= System.currentTimeMillis()) {
                add(Calendar.DAY_OF_MONTH, 1)
            }
        }
        
        // Schedule repeating alarm
        alarmManager.setRepeating(
            AlarmManager.RTC_WAKEUP,
            calendar.timeInMillis,
            AlarmManager.INTERVAL_DAY,
            pendingIntent
        )
    }
}
