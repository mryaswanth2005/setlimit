import 'package:shared_preferences/shared_preferences.dart';
import 'package:reel_tracker/models/app_counter.dart';
import 'package:reel_tracker/models/app_limit.dart';
import 'package:reel_tracker/models/app_settings.dart';
import 'package:reel_tracker/models/daily_usage.dart';
import 'package:reel_tracker/services/method_channel_service.dart';
import 'package:reel_tracker/services/storage_service.dart';
import 'package:reel_tracker/services/usage_history_service.dart';

import 'package:flutter/widgets.dart';

// ─────────────────────────────────────────────
//  Lives constants
// ─────────────────────────────────────────────
const int kMaxDailyLives = 3;
const String _livesUsedKey = 'daily_lives_used';
const String _livesDateKey = 'daily_lives_date';

/// Provider for managing app state
class AppStateProvider extends ChangeNotifier with WidgetsBindingObserver {
  final StorageService _storageService = StorageService();
  final MethodChannelService _channelService = MethodChannelService();
  bool _backgroundServicesStarted = false;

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
  bool _isLoading = true; // Keep splash screen active while init runs
  bool _isOnboardingComplete = false;

  // ─── Lives system ───────────────────────────
  int _dailyLivesUsed = 0;
  String _livesDate = ''; // 'yyyy-MM-dd' of the day lives were last tracked

  // ─── Saved app limits ───────────────────────
  List<AppLimit> _savedLimits = [];
  static const String _savedLimitsKey = 'saved_app_limits';

  AppStateProvider({String? initialLimitsJson}) {
    if (initialLimitsJson != null && initialLimitsJson.isNotEmpty) {
      try {
        _savedLimits = AppLimit.decodeList(initialLimitsJson);
      } catch (e) {
        debugPrint('Error decoding initial limits: $e');
      }
    }
  }

  // ─── Getters ────────────────────────────────
  AppCounter get instagramCounter => _instagramCounter;
  AppCounter get youtubeCounter => _youtubeCounter;
  AppSettings get settings => _settings;
  bool get isAccessibilityEnabled => _isAccessibilityEnabled;
  bool get hasOverlayPermission => _hasOverlayPermission;
  bool get isLoading => _isLoading;
  bool get isOnboardingCompleteStatus => _isOnboardingComplete;
  bool get hasAllPermissions =>
      _isAccessibilityEnabled && _hasOverlayPermission;
  List<AppLimit> get savedLimits => _savedLimits;

  /// Number of lives remaining today (0–3)
  int get livesRemaining =>
      (kMaxDailyLives - _dailyLivesUsed).clamp(0, kMaxDailyLives);

  /// Whether the user has any lives left today
  bool get hasLivesLeft => livesRemaining > 0;

  // ─── Initialize ─────────────────────────────

  /// Initialize the provider
  Future<void> initialize() async {
    // Add lifecycle observer
    WidgetsBinding.instance.addObserver(this);

    final start = DateTime.now();

    try {
      // 1. Load limits from storage FIRST so UI renders immediately
      await _loadSavedLimits();
      await _loadData();
      // Check permissions early so routing is accurate after splash.
      await checkPermissions();
      _isOnboardingComplete = await isOnboardingComplete();
      // Load lives state
      await _loadLivesState();
    } catch (e) {
      debugPrint('Error during early initialization: $e');
    }

    _isLoading = false;
    notifyListeners();

    // 2. Defer slower initialization steps until after startup has settled.
    Future<void>.delayed(
      const Duration(seconds: 5),
      _startBackgroundInitialization,
    );
  }

  Future<void> _startBackgroundInitialization() async {
    if (_backgroundServicesStarted) {
      return;
    }
    _backgroundServicesStarted = true;

    try {
      // Initialize services and listeners after the first UI is visible.
      await UsageHistoryService.initialize();

      MethodChannelService.onCounterUpdated = _handleCounterUpdate;
      MethodChannelService.onLimitReached = _handleLimitReached;
      MethodChannelService.onMidnightReset = _handleMidnightReset;
      MethodChannelService.onLimitsUpdated = _handleLimitsUpdated;
      MethodChannelService.initialize();

      await _processPendingHistory();
      await checkAndUnlockApps();
    } catch (e) {
      debugPrint('Error during background initialization: $e');
    }
  }

  // ─── Lives System ───────────────────────────

  /// Load lives state from SharedPreferences; resets if a new day has started.
  Future<void> _loadLivesState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final today = _todayString();
      final savedDate = prefs.getString(_livesDateKey) ?? '';

      if (savedDate != today) {
        // New day — reset lives
        _dailyLivesUsed = 0;
        _livesDate = today;
        await prefs.setInt(_livesUsedKey, 0);
        await prefs.setString(_livesDateKey, today);
        debugPrint('Lives reset for new day: $today');
      } else {
        _dailyLivesUsed = prefs.getInt(_livesUsedKey) ?? 0;
        _livesDate = savedDate;
        debugPrint('Lives loaded: $_dailyLivesUsed used today');
      }
    } catch (e) {
      debugPrint('Error loading lives state: $e');
    }
  }

  /// Persist current lives state
  Future<void> _saveLivesState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_livesUsedKey, _dailyLivesUsed);
      await prefs.setString(_livesDateKey, _livesDate);
    } catch (e) {
      debugPrint('Error saving lives state: $e');
    }
  }

  /// Use one life to immediately unlock a locked app limit.
  /// Returns true if successful, false if no lives remain.
  Future<bool> useLifeToUnlock(AppLimit limit) async {
    // Check we have lives available
    if (!hasLivesLeft) {
      debugPrint('No lives remaining today');
      return false;
    }

    try {
      final index = _savedLimits.indexWhere((l) => l.id == limit.id);
      if (index == -1) {
        debugPrint('useLifeToUnlock: limit not found');
        return false;
      }

      // Consume one life
      _dailyLivesUsed++;
      _livesDate = _todayString();
      await _saveLivesState();
      debugPrint('Life used! Lives remaining: $livesRemaining');

      // Unlock the app limit (reset usage, clear lock)
      _savedLimits[index] = AppLimit(
        id: limit.id,
        apps: limit.apps,
        hasScrollableApp: limit.hasScrollableApp,
        scrollLimit: limit.scrollLimit,
        timeLimitHours: limit.timeLimitHours,
        timeLimitMinutes: limit.timeLimitMinutes,
        currentScrollUsed: 0,
        currentTimeUsedMinutes: 0,
        currentTimeUsedSeconds: 0,
        lockTime: limit.lockTime,
        isLocked: false,
        lockEndTime: null,
        createdAt: limit.createdAt,
      );

      await _persistSavedLimits();

      // Also reset legacy counters for Instagram/YouTube if applicable
      for (final app in limit.apps) {
        final pkg = app['packageName'];
        if (pkg == 'com.instagram.android') {
          await resetCounter('instagram');
        } else if (pkg == 'com.google.android.youtube') {
          await resetCounter('youtube');
        }
      }

      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('Error using life to unlock: $e');
      return false;
    }
  }

  /// Returns today's date as 'yyyy-MM-dd'
  String _todayString() {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }

  // ─── Pending History ────────────────────────

  /// Process pending history saved by native code during midnight reset
  Future<void> _processPendingHistory() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final pendingDate = prefs.getString('HISTORY_PENDING_DATE');

      if (pendingDate != null) {
        final instagramCount = prefs.getInt('HISTORY_PENDING_INSTAGRAM') ?? 0;
        final youtubeCount = prefs.getInt('HISTORY_PENDING_YOUTUBE') ?? 0;
        final instagramLimit =
            prefs.getInt('HISTORY_PENDING_INSTAGRAM_LIMIT') ?? 0;
        final youtubeLimit = prefs.getInt('HISTORY_PENDING_YOUTUBE_LIMIT') ?? 0;
        final livesUsedToday = _dailyLivesUsed;

        // Save to Hive
        await UsageHistoryService().saveTodayUsage(
          DailyUsage(
            date: pendingDate,
            instagramCount: instagramCount,
            youtubeCount: youtubeCount,
            instagramLimit: instagramLimit,
            youtubeLimit: youtubeLimit,
            lifeUnlockUsed: livesUsedToday > 0,
            livesUsedCount: livesUsedToday,
          ),
        );

        // Clear pending keys
        await prefs.remove('HISTORY_PENDING_DATE');
        await prefs.remove('HISTORY_PENDING_INSTAGRAM');
        await prefs.remove('HISTORY_PENDING_YOUTUBE');
        await prefs.remove('HISTORY_PENDING_INSTAGRAM_LIMIT');
        await prefs.remove('HISTORY_PENDING_YOUTUBE_LIMIT');

        debugPrint('Processed pending history for $pendingDate');
      }
    } catch (e) {
      debugPrint('Error processing pending history: $e');
    }
  }

  // ─── Data Loading ───────────────────────────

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
      // Reload SharedPreferences from disk first to pick up native-side changes
      final prefs = await SharedPreferences.getInstance();
      await prefs.reload();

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

      // Check if any locked apps should be unlocked
      await _loadSavedLimits();
      await checkAndUnlockApps();

      notifyListeners();
    } catch (e) {
      debugPrint('Error refreshing counters: $e');
    }
  }

  // ─── Method Channel Handlers ────────────────

  /// Handle counter updates from native side
  Future<void> _handleCounterUpdate(
    String appType,
    String? packageName,
    int count,
  ) async {
    debugPrint(
      'Native side counter update: [$appType ($packageName)] count=$count',
    );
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

    // Sync into the modern dynamic limit JSON
    await _syncSavedLimitByAppType(appType, packageName, count);

    // Save to persistent storage if needed (legacy keys)
    _storageService.saveCounter(appType, count);

    notifyListeners();
  }

  /// Sync counter value into the saved app limit (if configured for this app)
  Future<void> _syncSavedLimitByAppType(
    String appType,
    String? packageName,
    int count,
  ) async {
    // If we have a specific package name, try to find a direct match first
    int index = -1;
    if (packageName != null) {
      index = _savedLimits.indexWhere(
        (limit) => limit.apps.any((app) => app['packageName'] == packageName),
      );
    }

    // Fallback to legacy mapping if no direct match or no package name provided
    if (index == -1) {
      final legacyPackageName = appType == 'youtube'
          ? 'com.google.android.youtube'
          : (appType == 'instagram' ? 'com.instagram.android' : null);

      if (legacyPackageName != null) {
        index = _savedLimits.indexWhere(
          (limit) =>
              limit.apps.any((app) => app['packageName'] == legacyPackageName),
        );
      }
    }

    if (index == -1) return;

    final limit = _savedLimits[index];
    if (limit.scrollLimit <= 0) return;

    // Set to native counter value (not incremental) to keep in sync.
    if (limit.currentScrollUsed != count) {
      await updateLimitUsage(limit.id, scrollUsed: count);
    }
  }

  /// Handle limit reached event
  Future<void> _handleLimitReached(String appType) async {
    if (appType == 'instagram') {
      _instagramCounter = _instagramCounter.copyWith(isLocked: true);
    } else if (appType == 'youtube') {
      _youtubeCounter = _youtubeCounter.copyWith(isLocked: true);
    }

    debugPrint('Limit reached for $appType, refreshing saved limits...');
    await refreshLimitsFromStorage();

    notifyListeners();
  }

  /// Handle midnight reset
  Future<void> _handleMidnightReset() async {
    // Process the history that Native side just saved as pending
    await _processPendingHistory();
    await resetAllCounters();
    // Reset lives for the new day
    await _loadLivesState();
  }

  /// Handle limits updated event from native side (for non-Instagram/YouTube apps)
  Future<void> _handleLimitsUpdated() async {
    debugPrint('Limits updated from native side, refreshing...');
    await refreshLimitsFromStorage();
  }

  // ─── Limit Management ───────────────────────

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

  // ─── Permissions ────────────────────────────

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

  // ─── Onboarding ─────────────────────────────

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
      _isOnboardingComplete = true;
      notifyListeners();
    } catch (e) {
      debugPrint('Error marking onboarding as complete: $e');
    }
  }

  // ─── Refresh ────────────────────────────────

  /// Refresh data from native side
  Future<void> refresh() async {
    await _loadData();
    await _loadSavedLimits();
    await checkPermissions();
  }

  /// Refresh limits from storage (call periodically to update UI with scroll counts)
  Future<void> refreshLimitsFromStorage() async {
    try {
      // IMPORTANT: Reload SharedPreferences from disk to pick up native-side changes
      final prefs = await SharedPreferences.getInstance();
      await prefs.reload();

      final json = prefs.getString(_savedLimitsKey);
      if (json != null && json.isNotEmpty) {
        final newLimits = AppLimit.decodeList(json);
        _savedLimits = newLimits;
      }

      // Also refresh lives state (handles date rollover)
      await _loadLivesState();

      // Check if any locked apps should be unlocked (on latest data)
      await checkAndUnlockApps();

      notifyListeners();
    } catch (e) {
      debugPrint('Error refreshing limits from storage: $e');
    }
  }

  /// Load saved app limits from SharedPreferences
  Future<void> _loadSavedLimits() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final json = prefs.getString(_savedLimitsKey);
      debugPrint('Loading saved limits from SharedPreferences...');
      debugPrint('Raw JSON: $json');
      if (json != null && json.isNotEmpty) {
        _savedLimits = AppLimit.decodeList(json);
        debugPrint('Loaded ${_savedLimits.length} limits');
        for (final limit in _savedLimits) {
          debugPrint(
            '  - Limit for ${limit.appNames}: scroll=${limit.scrollLimit}, time=${limit.totalTimeLimitMinutes}min, hasScrollable=${limit.hasScrollableApp}',
          );
        }
      } else {
        debugPrint('No saved limits found');
        _savedLimits = [];
      }
      notifyListeners();
    } catch (e) {
      debugPrint('Error loading saved limits: $e');
      _savedLimits = [];
    }
  }

  // ─── App Limit Helpers ──────────────────────

  /// Check if an app package is already in any saved limit
  bool isAppAlreadyLimited(String packageName) {
    return _savedLimits.any(
      (limit) => limit.apps.any((app) => app['packageName'] == packageName),
    );
  }

  /// Get all package names that already have limits set
  Set<String> get limitedPackageNames {
    final packages = <String>{};
    for (final limit in _savedLimits) {
      for (final app in limit.apps) {
        final pkg = app['packageName'];
        if (pkg != null) packages.add(pkg);
      }
    }
    return packages;
  }

  /// Save a new app limit (returns false if app already has a limit)
  Future<bool> addAppLimit(AppLimit limit) async {
    try {
      // Check for duplicate apps
      for (final app in limit.apps) {
        final packageName = app['packageName'] ?? '';
        if (isAppAlreadyLimited(packageName)) {
          return false; // App already has a limit set
        }
      }
      _savedLimits.add(limit);
      await _persistSavedLimits();
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('Error adding app limit: $e');
      return false;
    }
  }

  /// Update usage for an app limit
  Future<void> updateLimitUsage(
    String limitId, {
    int? scrollUsed,
    int? timeUsedMinutes,
  }) async {
    try {
      final index = _savedLimits.indexWhere((l) => l.id == limitId);
      if (index == -1) return;

      final limit = _savedLimits[index];
      final updated = limit.copyWith(
        currentScrollUsed: scrollUsed ?? limit.currentScrollUsed,
        currentTimeUsedMinutes: timeUsedMinutes ?? limit.currentTimeUsedMinutes,
      );

      // Check if limit is reached and lock the app
      if (updated.isLimitReached && !updated.isLocked) {
        final lockDuration = _parseLockDuration(updated.lockTime);
        final lockEnd = DateTime.now().add(lockDuration);
        _savedLimits[index] = updated.copyWith(
          isLocked: true,
          lockEndTime: lockEnd,
        );
      } else {
        _savedLimits[index] = updated;
      }

      await _persistSavedLimits();
      notifyListeners();
    } catch (e) {
      debugPrint('Error updating limit usage: $e');
    }
  }

  /// Check and unlock apps whose lock time has expired
  Future<void> checkAndUnlockApps() async {
    bool changed = false;
    for (int i = 0; i < _savedLimits.length; i++) {
      final limit = _savedLimits[i];
      if (limit.isLocked && limit.lockEndTime != null) {
        final now = DateTime.now();
        final isAfter = now.isAfter(limit.lockEndTime!);

        debugPrint(
          'checkAndUnlockApps: [${limit.appNames}] isLocked=${limit.isLocked}, lockEndTime=${limit.lockEndTime}, now=$now, isAfter=$isAfter',
        );
        if (isAfter) {
          debugPrint('checkAndUnlockApps: Unlocking ${limit.appNames}');
          _savedLimits[i] = limit.copyWith(
            isLocked: false,
            currentScrollUsed: 0,
            currentTimeUsedMinutes: 0,
            currentTimeUsedSeconds: 0,
          );
          changed = true;
        }
      }
    }
    if (changed) {
      await _persistSavedLimits();
      notifyListeners();
    }
  }

  /// Parse lock duration string to Duration
  Duration _parseLockDuration(String lockTime) {
    switch (lockTime) {
      case '15min':
        return const Duration(minutes: 15);
      case '30min':
        return const Duration(minutes: 30);
      case '1hour':
        return const Duration(hours: 1);
      case '2hours':
        return const Duration(hours: 2);
      case '5hours':
        return const Duration(hours: 5);
      default:
        return const Duration(minutes: 30);
    }
  }

  /// Remove a saved app limit
  Future<void> removeAppLimit(String id) async {
    try {
      _savedLimits.removeWhere((l) => l.id == id);
      await _persistSavedLimits();
      notifyListeners();
    } catch (e) {
      debugPrint('Error removing app limit: $e');
    }
  }

  /// Persist saved limits to SharedPreferences
  Future<void> _persistSavedLimits() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = AppLimit.encodeList(_savedLimits);
      debugPrint(
        'Persisting ${_savedLimits.length} limits to SharedPreferences',
      );
      for (final limit in _savedLimits) {
        debugPrint(
          '  - ${limit.appNames}: scroll=${limit.scrollLimit}, time=${limit.totalTimeLimitMinutes}min',
        );
      }
      debugPrint('Encoded JSON: $encoded');
      await prefs.setString(_savedLimitsKey, encoded);

      // Additional sync with native code in case the accessibility service reads
      // immediately and needs the latest limits; using method channel ensures
      // native storage is consistent.
      await _channelService.saveAppLimits(encoded);

      debugPrint('Limits saved successfully');
    } catch (e) {
      debugPrint('Error persisting saved limits: $e');
    }
  }

  // ─── Lifecycle ──────────────────────────────

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      debugPrint('AppStateProvider: App resumed, checking permissions...');
      checkPermissions();
      refreshLimitsFromStorage();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}
