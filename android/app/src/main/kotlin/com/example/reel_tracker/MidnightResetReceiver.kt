package com.example.reel_tracker

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.util.Log
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Locale
import java.util.Date
import android.os.Build

class MidnightResetReceiver : BroadcastReceiver() {
    
    private val TAG = "MidnightResetReceiver"
    
    override fun onReceive(context: Context?, intent: Intent?) {
        if (context == null) return
        
        Log.d(TAG, "Midnight reset triggered")
        
        val prefs = context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        
        // 1. Save current stats for history (Flutter will process this on next launch)
        val instagramCount = prefs.getLong("flutter.INSTAGRAM_COUNT", 0L)
        val youtubeCount = prefs.getLong("flutter.YOUTUBE_COUNT", 0L)
        val instagramLimit = prefs.getLong("flutter.INSTAGRAM_LIMIT", 0L)
        val youtubeLimit = prefs.getLong("flutter.YOUTUBE_LIMIT", 0L)
        val adUnlockUsed = prefs.getBoolean("flutter.AD_UNLOCK_USED_TODAY", false)
        
        // Save pending history with Yesterday's date
        val calendar = Calendar.getInstance()
        calendar.add(Calendar.DAY_OF_YEAR, -1)
        val dateFormat = SimpleDateFormat("yyyy-MM-dd", Locale.getDefault())
        val yesterdayDate = dateFormat.format(calendar.time)
        
        prefs.edit().apply {
            // Save history for Flutter to pick up
            putString("flutter.HISTORY_PENDING_DATE", yesterdayDate)
            putLong("flutter.HISTORY_PENDING_INSTAGRAM", instagramCount)
            putLong("flutter.HISTORY_PENDING_YOUTUBE", youtubeCount)
            putLong("flutter.HISTORY_PENDING_INSTAGRAM_LIMIT", instagramLimit)
            putLong("flutter.HISTORY_PENDING_YOUTUBE_LIMIT", youtubeLimit)
            putBoolean("flutter.HISTORY_PENDING_AD_UNLOCK", adUnlockUsed)
            
            // Reset counters
            putLong("flutter.INSTAGRAM_COUNT", 0L)
            putLong("flutter.YOUTUBE_COUNT", 0L)
            
            // Reset Ad Unlock status
            putLong("flutter.AD_EXTRA_REELS", 0L)
            putBoolean("flutter.AD_UNLOCK_USED_TODAY", false)
            
            putString("flutter.LAST_RESET_DATE", SimpleDateFormat("yyyy-MM-dd", Locale.getDefault()).format(Date()))
            apply()
        }
        
        // Notify Flutter if running
        try {
            MainActivity.methodChannelInstance?.invokeMethod("onMidnightReset", null)
        } catch (e: Exception) {
            Log.e(TAG, "Error notifying Flutter: ${e.message}")
        }
        
        // Hide any lock screens
        val overlayIntent = Intent(context, OverlayService::class.java)
        overlayIntent.action = "HIDE_LOCK_SCREEN"
        
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            context.startForegroundService(overlayIntent)
        } else {
            context.startService(overlayIntent)
        }
        
        Log.d(TAG, "Counters reset to 0")
    }
}
