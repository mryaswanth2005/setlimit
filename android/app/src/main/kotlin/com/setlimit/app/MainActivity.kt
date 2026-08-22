package com.setlimit.app

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.ApplicationInfo
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.drawable.BitmapDrawable
import android.graphics.drawable.Drawable
import android.net.Uri
import android.os.Build
import android.provider.Settings
import android.util.Log
import androidx.annotation.NonNull
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.util.Calendar
import com.google.android.gms.ads.AdRequest
import com.google.android.gms.ads.LoadAdError
import com.google.android.gms.ads.rewarded.RewardedAd
import com.google.android.gms.ads.rewarded.RewardedAdLoadCallback

class MainActivity: FlutterActivity() {
    private val CHANNEL = "com.setlimit.app/main"
    private lateinit var methodChannel: MethodChannel
    private var rewardedAd: RewardedAd? = null
    private val TAG = "MainActivity"
    private var isShowingAd = false
    
    companion object {
        var methodChannelInstance: MethodChannel? = null
    }

    override fun onCreate(savedInstanceState: android.os.Bundle?) {
        // Check if we're showing an ad before calling super
        isShowingAd = intent?.getBooleanExtra("showRewardedAd", false) ?: false
        if (isShowingAd) {
            // Set a black background for the ad
            window.decorView.setBackgroundColor(android.graphics.Color.BLACK)
        }
        super.onCreate(savedInstanceState)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        checkIntentForLockScreen()
    }

    override fun onResume() {
        super.onResume()
        checkIntentForLockScreen()
    }

    private fun checkIntentForLockScreen() {
        val showRewardedAd = intent?.getBooleanExtra("showRewardedAd", false) ?: false
        if (showRewardedAd) {
            val adUnitId = intent?.getStringExtra("adUnitId") ?: "ca-app-pub-7909975883490602/1335387727"
            displayRewardedAd(adUnitId)
            intent?.removeExtra("showRewardedAd")
            intent?.removeExtra("adUnitId")
            return
        }
        
        val showLockScreen = intent?.getBooleanExtra("showLockScreen", false) ?: false
        if (showLockScreen) {
            methodChannelInstance?.invokeMethod("openLockScreen", "")
            intent?.removeExtra("showLockScreen")
            return
        }
        
        val goToSetLimit = intent?.getBooleanExtra("goToSetLimit", false) ?: false
        if (goToSetLimit) {
            methodChannelInstance?.invokeMethod("goToSetLimit", null)
            intent?.removeExtra("goToSetLimit")
            return
        }
        
        val openLockScreenFor = intent?.getStringExtra("openLockScreenFor")
        if (openLockScreenFor != null) {
            methodChannelInstance?.invokeMethod("openLockScreen", openLockScreenFor)
            intent?.removeExtra("openLockScreenFor")
        }
    }
    
    private fun displayRewardedAd(adUnitId: String) {
        Log.d(TAG, "Loading rewarded ad...")
        val adRequest = AdRequest.Builder().build()
        val lockedPkg = intent?.getStringExtra("lockedAppPackage")
        
        RewardedAd.load(this, adUnitId, adRequest, object : RewardedAdLoadCallback() {
            override fun onAdFailedToLoad(adError: LoadAdError) {
                Log.e(TAG, "Failed to load rewarded ad: ${adError.message}")
                rewardedAd = null
                runOnUiThread {
                    android.widget.Toast.makeText(this@MainActivity, "Ad failed to load", android.widget.Toast.LENGTH_SHORT).show()
                }
                // Ad failed — re-show the lock screen so the app stays locked
                val resetIntent = Intent(this@MainActivity, OverlayService::class.java)
                resetIntent.action = "SHOW_LOCK_SCREEN"
                resetIntent.putExtra("appType", lockedPkg ?: "")
                startService(resetIntent)
                finish()
            }

            override fun onAdLoaded(ad: RewardedAd) {
                Log.d(TAG, "Rewarded ad loaded successfully")
                rewardedAd = ad
                
                rewardedAd?.fullScreenContentCallback = object : com.google.android.gms.ads.FullScreenContentCallback() {
                    override fun onAdShowedFullScreenContent() {
                        // Lock overlay is already hidden before this Activity was launched.
                        Log.d(TAG, "Ad shown full screen")
                    }

                    override fun onAdDismissedFullScreenContent() {
                        Log.d(TAG, "Ad dismissed")
                        rewardedAd = null
                        // Send signal to overlay service to unlock and clear lock state
                        val intent = Intent(this@MainActivity, OverlayService::class.java)
                        intent.action = "UNLOCK_AFTER_AD"
                        startService(intent)
                        finish()
                    }

                    override fun onAdFailedToShowFullScreenContent(adError: com.google.android.gms.ads.AdError) {
                        Log.e(TAG, "Ad failed to show: ${adError.message}")
                        rewardedAd = null
                        // Ad failed to show — re-lock the app
                        val resetIntent = Intent(this@MainActivity, OverlayService::class.java)
                        resetIntent.action = "SHOW_LOCK_SCREEN"
                        resetIntent.putExtra("appType", lockedPkg ?: "")
                        startService(resetIntent)
                        finish()
                    }

                    override fun onAdClicked() {
                        Log.d(TAG, "Ad clicked")
                    }

                    override fun onAdImpression() {
                        Log.d(TAG, "Ad impression")
                    }
                }
                
                rewardedAd?.show(this@MainActivity) { rewardItem ->
                    Log.d(TAG, "User earned reward")
                }
            }
        })
    }

    override fun configureFlutterEngine(@NonNull flutterEngine: FlutterEngine) {
        // Don't initialize Flutter if we're only showing an ad
        if (isShowingAd) {
            Log.d(TAG, "Skipping Flutter initialization for ad display")
            return
        }
        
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

                "saveAppLimits" -> {
                    val json = call.argument<String>("json")
                    if (json != null) {
                        val prefs = getSharedPreferences("FlutterSharedPreferences", Context.MODE_MULTI_PROCESS)
                        val success = prefs.edit().putString("flutter.saved_app_limits", json).commit()
                        result.success(success)
                    } else {
                        result.error("INVALID_ARGS", "Missing json", null)
                    }
                }
                
                "openAccessibilitySettings" -> {
                    openAccessibilitySettings()
                    result.success(null)
                }
                
                "openOverlaySettings" -> {
                    openOverlaySettings()
                    result.success(null)
                }
                
                "getInstalledApps" -> {
                    try {
                        val apps = getInstalledApps()
                        Log.d("SetTimeApp", "Returning ${apps.size} apps to Flutter")
                        result.success(apps)
                    } catch (e: Exception) {
                        Log.e("SetTimeApp", "Error in getInstalledApps: ${e.message}")
                        e.printStackTrace()
                        result.success(emptyList<Map<String, Any?>>())
                    }
                }

                "getAppIcon" -> {
                    val pkgName = call.argument<String>("packageName")
                    if (pkgName != null) {
                        try {
                            val iconBytes = getAppIconBytes(pkgName)
                            result.success(iconBytes)
                        } catch (e: Exception) {
                            result.success(null)
                        }
                    } else {
                        result.success(null)
                    }
                }
                
                else -> result.notImplemented()
            }
        }
        
        // Schedule midnight reset
        scheduleMidnightReset()
    }
    
    private fun getCounter(appType: String): Int {
        val prefs = getSharedPreferences("FlutterSharedPreferences", Context.MODE_MULTI_PROCESS)
        val key = if (appType == "instagram") "flutter.INSTAGRAM_COUNT" else "flutter.YOUTUBE_COUNT"
        return prefs.getLong(key, 0L).toInt() // Flutter ints are Longs in prefs
    }
    
    private fun setLimit(appType: String, limit: Int) {
        val prefs = getSharedPreferences("FlutterSharedPreferences", Context.MODE_MULTI_PROCESS)
        val key = if (appType == "instagram") "flutter.INSTAGRAM_LIMIT" else "flutter.YOUTUBE_LIMIT"
        prefs.edit().putLong(key, limit.toLong()).apply()
    }
    
    private fun resetCounter(appType: String) {
        val prefs = getSharedPreferences("FlutterSharedPreferences", Context.MODE_MULTI_PROCESS)
        val key = if (appType == "instagram") "flutter.INSTAGRAM_COUNT" else "flutter.YOUTUBE_COUNT"
        prefs.edit().putLong(key, 0L).apply()
        
        // Notify accessibility service to update lock status
        val intent = Intent("com.setlimit.app.COUNTER_RESET")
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
        val expectedComponentName = "com.setlimit.app/com.setlimit.app.ReelAccessibilityService"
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
        val prefs = getSharedPreferences("FlutterSharedPreferences", Context.MODE_MULTI_PROCESS)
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
    
    private fun getInstalledApps(): List<Map<String, String>> {
        val pm = packageManager
        val apps = mutableListOf<Map<String, String>>()
        
        Log.d("SetTimeApp", "Starting getInstalledApps...")
        
        // Get ALL launchable apps (apps that appear in the launcher)
        val launchIntent = Intent(Intent.ACTION_MAIN, null)
        launchIntent.addCategory(Intent.CATEGORY_LAUNCHER)
        
        val resolveInfoList = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            pm.queryIntentActivities(launchIntent, PackageManager.ResolveInfoFlags.of(0))
        } else {
            @Suppress("DEPRECATION")
            pm.queryIntentActivities(launchIntent, 0)
        }
        
        Log.d("SetTimeApp", "Found ${resolveInfoList.size} launchable apps")
        
        val addedPackages = mutableSetOf<String>()
        
        for (resolveInfo in resolveInfoList) {
            val packageName = resolveInfo.activityInfo.packageName
            
            // Skip duplicates
            if (addedPackages.contains(packageName)) continue
            
            // Skip our own app
            if (packageName == applicationContext.packageName) continue
            
            try {
                val appInfo = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    pm.getApplicationInfo(packageName, PackageManager.ApplicationInfoFlags.of(0))
                } else {
                    @Suppress("DEPRECATION")
                    pm.getApplicationInfo(packageName, 0)
                }
                
                val appName = pm.getApplicationLabel(appInfo).toString()
                
                apps.add(mapOf(
                    "name" to appName,
                    "packageName" to packageName
                ))
                
                addedPackages.add(packageName)
            } catch (e: Exception) {
                Log.e("SetTimeApp", "Failed to load app $packageName: ${e.message}")
            }
        }
        
        Log.d("SetTimeApp", "Processed ${apps.size} apps")
        
        // Sort alphabetically by name
        return apps.sortedBy { it["name"]?.lowercase() }
    }
    
    private fun getAppIconBytes(packageName: String): ByteArray? {
        return try {
            val pm = packageManager
            val appInfo = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                pm.getApplicationInfo(packageName, PackageManager.ApplicationInfoFlags.of(0))
            } else {
                @Suppress("DEPRECATION")
                pm.getApplicationInfo(packageName, 0)
            }
            val drawable = pm.getApplicationIcon(appInfo)
            drawableToBytes(drawable)
        } catch (e: Exception) {
            Log.e("SetTimeApp", "Failed to get icon for $packageName: ${e.message}")
            null
        }
    }
    
    private fun drawableToBytes(drawable: Drawable): ByteArray? {
        return try {
            val targetSize = 48 // Scale all icons to 48x48 for performance
            
            val originalBitmap = if (drawable is BitmapDrawable && drawable.bitmap != null) {
                drawable.bitmap
            } else {
                val width = if (drawable.intrinsicWidth > 0) drawable.intrinsicWidth else targetSize
                val height = if (drawable.intrinsicHeight > 0) drawable.intrinsicHeight else targetSize
                val bmp = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
                val canvas = Canvas(bmp)
                drawable.setBounds(0, 0, canvas.width, canvas.height)
                drawable.draw(canvas)
                bmp
            }
            
            // Scale down to target size for smaller transfer
            val scaledBitmap = Bitmap.createScaledBitmap(originalBitmap, targetSize, targetSize, true)
            
            val stream = ByteArrayOutputStream()
            scaledBitmap.compress(Bitmap.CompressFormat.PNG, 80, stream)
            val bytes = stream.toByteArray()
            stream.close()
            
            // Recycle if we created a new bitmap
            if (scaledBitmap != originalBitmap) {
                scaledBitmap.recycle()
            }
            
            bytes
        } catch (e: Exception) {
            null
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
