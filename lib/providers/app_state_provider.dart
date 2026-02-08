import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:reel_tracker/models/app_counter.dart';
import 'package:reel_tracker/models/app_settings.dart';
import 'package:reel_tracker/models/daily_usage.dart';
import 'package:reel_tracker/services/method_channel_service.dart';
import 'package:reel_tracker/services/storage_service.dart';
import 'package:reel_tracker/services/usage_history_service.dart';
import 'package:reel_tracker/services/rewarded_ad_service.dart';

/// Provider for managing app state
class AppStateProvider extends ChangeNotifier {
  final StorageService _storageService = StorageService();
  final MethodChannelService _channelService = MethodChannelService();

  AppCounter _instagramCounter = AppCounter(
    appType: 'instagram',
    currentCount: 0,
    dailyLimit: 0,
    isLocked: false,
  );

  AppCounter _youtubeCounter = AppCounter(
    appType: 'youtube',
    currentCount: 0,
    dailyLimit: 0,
    isLocked: false,
  );

  AppSettings _settings = AppSettings.defaultSettings();

  bool _isAccessibilityEnabled = false;
  bool _hasOverlayPermission = false;
  bool _isLoading = false;

  // Getters
  AppCounter get instagramCounter => _instagramCounter;
  AppCounter get youtubeCounter => _youtubeCounter;
  AppSettings get settings => _settings;
  bool get isAccessibilityEnabled => _isAccessibilityEnabled;
  bool get hasOverlayPermission => _hasOverlayPermission;
  bool get isLoading => _isLoading;
  bool get hasAllPermissions =>
      _isAccessibilityEnabled && _hasOverlayPermission;

  /// Initialize the provider
  Future<void> initialize() async {
    _isLoading = true;
    notifyListeners();

    // Initialize Services
    await UsageHistoryService.initialize();

    // Set up method channel listeners
    MethodChannelService.onCounterUpdated = _handleCounterUpdate;
    MethodChannelService.onLimitReached = _handleLimitReached;
    MethodChannelService.onMidnightReset = _handleMidnightReset;
    MethodChannelService.initialize();

    // Process any pending history from native side (e.g. from midnight reset)
    await _processPendingHistory();

    // Load data from storage
    await _loadData();

    // Check permissions
    await checkPermissions();

    _isLoading = false;
    notifyListeners();
  }

  /// Process pending history saved by native code during midnight reset
  Future<void> _processPendingHistory() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final pendingDate = prefs.getString('flutter.HISTORY_PENDING_DATE');

      if (pendingDate != null) {
        final instagramCount =
            prefs.getInt('flutter.HISTORY_PENDING_INSTAGRAM') ?? 0;
        final youtubeCount =
            prefs.getInt('flutter.HISTORY_PENDING_YOUTUBE') ?? 0;
        final instagramLimit =
            prefs.getInt('flutter.HISTORY_PENDING_INSTAGRAM_LIMIT') ?? 0;
        final youtubeLimit =
            prefs.getInt('flutter.HISTORY_PENDING_YOUTUBE_LIMIT') ?? 0;
        final adUnlockUsed =
            prefs.getBool('flutter.HISTORY_PENDING_AD_UNLOCK') ?? false;

        // Save to Hive
        await UsageHistoryService().saveTodayUsage(
          DailyUsage(
            date: pendingDate,
            instagramCount: instagramCount,
            youtubeCount: youtubeCount,
            instagramLimit: instagramLimit,
            youtubeLimit: youtubeLimit,
            adUnlockUsed: adUnlockUsed,
            adExtraReels: adUnlockUsed ? 5 : 0, // Assume 5 if used
          ),
        );

        // Clear pending keys
        await prefs.remove('flutter.HISTORY_PENDING_DATE');
        await prefs.remove('flutter.HISTORY_PENDING_INSTAGRAM');
        await prefs.remove('flutter.HISTORY_PENDING_YOUTUBE');
        await prefs.remove('flutter.HISTORY_PENDING_INSTAGRAM_LIMIT');
        await prefs.remove('flutter.HISTORY_PENDING_YOUTUBE_LIMIT');
        await prefs.remove('flutter.HISTORY_PENDING_AD_UNLOCK');

        debugPrint('Processed pending history for $pendingDate');
      }
    } catch (e) {
      debugPrint('Error processing pending history: $e');
    }
  }

  /// Load data from local storage
  Future<void> _loadData() async {
    try {
      // Load settings
      _settings = await _storageService.loadSettings();

      // Load Instagram counter
      final instagramCount = await _storageService.getCounter('instagram');
      final instagramLimit = await _storageService.getLimit('instagram');
      _instagramCounter = AppCounter(
        appType: 'instagram',
        currentCount: instagramCount,
        dailyLimit: instagramLimit,
        isLocked: instagramCount >= instagramLimit,
      );

      // Load YouTube counter
      final youtubeCount = await _storageService.getCounter('youtube');
      final youtubeLimit = await _storageService.getLimit('youtube');
      _youtubeCounter = AppCounter(
        appType: 'youtube',
        currentCount: youtubeCount,
        dailyLimit: youtubeLimit,
        isLocked: youtubeCount >= youtubeLimit,
      );

      notifyListeners();
    } catch (e) {
      debugPrint('Error loading data: $e');
    }
  }

  /// Refresh counters from storage (call when app resumes)
  Future<void> refreshCounters() async {
    try {
      // Reload counters from SharedPreferences
      final instagramCount = await _storageService.getCounter('instagram');
      final youtubeCount = await _storageService.getCounter('youtube');

      _instagramCounter = _instagramCounter.copyWith(
        currentCount: instagramCount,
        isLocked: instagramCount >= _instagramCounter.dailyLimit,
      );

      _youtubeCounter = _youtubeCounter.copyWith(
        currentCount: youtubeCount,
        isLocked: youtubeCount >= _youtubeCounter.dailyLimit,
      );

      debugPrint(
        'Counters refreshed: Instagram=$instagramCount, YouTube=$youtubeCount',
      );
      notifyListeners();
    } catch (e) {
      debugPrint('Error refreshing counters: $e');
    }
  }

  /// Handle counter update from native side
  void _handleCounterUpdate(String appType, int count) {
    if (appType == 'instagram') {
      _instagramCounter = _instagramCounter.copyWith(
        currentCount: count,
        isLocked: count >= _instagramCounter.dailyLimit,
      );
    } else if (appType == 'youtube') {
      _youtubeCounter = _youtubeCounter.copyWith(
        currentCount: count,
        isLocked: count >= _youtubeCounter.dailyLimit,
      );
    }
    _storageService.saveCounter(appType, count);
    notifyListeners();
  }

  /// Handle limit reached event
  void _handleLimitReached(String appType) {
    if (appType == 'instagram') {
      _instagramCounter = _instagramCounter.copyWith(isLocked: true);
    } else if (appType == 'youtube') {
      _youtubeCounter = _youtubeCounter.copyWith(isLocked: true);
    }
    notifyListeners();
  }

  /// Handle midnight reset
  void _handleMidnightReset() async {
    // Process the history that Native side just saved as pending
    await _processPendingHistory();
    await resetAllCounters();
  }

  /// Set daily limit for an app
  Future<void> setLimit(String appType, int limit) async {
    try {
      await _storageService.saveLimit(appType, limit);
      await _channelService.setLimit(appType, limit);

      if (appType == 'instagram') {
        _instagramCounter = _instagramCounter.copyWith(
          dailyLimit: limit,
          isLocked: _instagramCounter.currentCount >= limit,
        );
        _settings = _settings.copyWith(instagramLimit: limit);
      } else if (appType == 'youtube') {
        _youtubeCounter = _youtubeCounter.copyWith(
          dailyLimit: limit,
          isLocked: _youtubeCounter.currentCount >= limit,
        );
        _settings = _settings.copyWith(youtubeLimit: limit);
      }

      await _storageService.saveSettings(_settings);
      notifyListeners();
    } catch (e) {
      debugPrint('Error setting limit: $e');
    }
  }

  /// Reset counter for a specific app
  Future<void> resetCounter(String appType) async {
    try {
      await _storageService.saveCounter(appType, 0);
      await _channelService.resetCounter(appType);

      if (appType == 'instagram') {
        _instagramCounter = _instagramCounter.copyWith(
          currentCount: 0,
          isLocked: false,
        );
      } else if (appType == 'youtube') {
        _youtubeCounter = _youtubeCounter.copyWith(
          currentCount: 0,
          isLocked: false,
        );
      }

      notifyListeners();
    } catch (e) {
      debugPrint('Error resetting counter: $e');
    }
  }

  /// Reset all counters
  Future<void> resetAllCounters() async {
    try {
      await _storageService.resetAllCounters();
      await _channelService.resetCounter('instagram');
      await _channelService.resetCounter('youtube');

      _instagramCounter = _instagramCounter.copyWith(
        currentCount: 0,
        isLocked: false,
      );
      _youtubeCounter = _youtubeCounter.copyWith(
        currentCount: 0,
        isLocked: false,
      );

      notifyListeners();
    } catch (e) {
      debugPrint('Error resetting all counters: $e');
    }
  }

  /// Check permission status
  Future<void> checkPermissions() async {
    try {
      _isAccessibilityEnabled = await _channelService
          .isAccessibilityServiceEnabled();
      _hasOverlayPermission = await _channelService.hasOverlayPermission();
      notifyListeners();
    } catch (e) {
      debugPrint('Error checking permissions: $e');
    }
  }

  /// Request all permissions
  Future<bool> requestPermissions() async {
    try {
      final granted = await _channelService.requestPermissions();
      await checkPermissions();
      return granted;
    } catch (e) {
      debugPrint('Error requesting permissions: $e');
      return false;
    }
  }

  /// Open accessibility settings
  Future<void> openAccessibilitySettings() async {
    await _channelService.openAccessibilitySettings();
  }

  /// Open overlay settings
  Future<void> openOverlaySettings() async {
    await _channelService.openOverlaySettings();
  }

  /// Toggle overlay enabled
  Future<void> toggleOverlay(bool enabled) async {
    _settings = _settings.copyWith(overlayEnabled: enabled);
    await _storageService.saveSettings(_settings);

    if (enabled) {
      await _channelService.startOverlay();
    } else {
      await _channelService.stopOverlay();
    }

    notifyListeners();
  }

  /// Handle ad limit extension
  Future<void> handleAdLimitExtension() async {
    try {
      final adService = RewardedAdService();
      await adService.markAdUnlockUsed();
      await adService.setAdExtraReels(5); // Grant 5 extra reels

      // Refresh to update UI and native status
      await _loadData();

      // Notify native side to re-check lock status immediately
      // (Though setting the pref should be enough if native checks often,
      // but strictly native checks on scroll or on reset.
      // We might want to send a signal, but native service reads prefs on next scroll anyway.
      // To be safe, we can reset counter? No, we extended limit.)

      notifyListeners();
    } catch (e) {
      debugPrint('Error handling ad limit extension: $e');
    }
  }

  /// Check if onboarding has been completed
  Future<bool> isOnboardingComplete() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool('onboarding_complete') ?? false;
    } catch (e) {
      debugPrint('Error checking onboarding status: $e');
      return false;
    }
  }

  /// Mark onboarding as complete
  Future<void> markOnboardingComplete() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('onboarding_complete', true);
    } catch (e) {
      debugPrint('Error marking onboarding as complete: $e');
    }
  }

  /// Refresh data from native side
  Future<void> refresh() async {
    await _loadData();
    await checkPermissions();
  }
}
