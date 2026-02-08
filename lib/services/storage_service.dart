import 'package:shared_preferences/shared_preferences.dart';
import 'package:reel_tracker/models/app_settings.dart';

/// Service for managing local storage using SharedPreferences
class StorageService {
  static const String _instagramCountKey = 'INSTAGRAM_COUNT';
  static const String _youtubeCountKey = 'YOUTUBE_COUNT';
  static const String _instagramLimitKey = 'INSTAGRAM_LIMIT';
  static const String _youtubeLimitKey = 'YOUTUBE_LIMIT';
  static const String _lastResetDateKey = 'LAST_RESET_DATE';
  static const String _overlayEnabledKey = 'OVERLAY_ENABLED';

  /// Save the counter value for a specific app
  Future<void> saveCounter(String appType, int count) async {
    final prefs = await SharedPreferences.getInstance();
    final key = appType == 'instagram' ? _instagramCountKey : _youtubeCountKey;
    await prefs.setInt(key, count);
  }

  /// Get the counter value for a specific app
  Future<int> getCounter(String appType) async {
    final prefs = await SharedPreferences.getInstance();
    final key = appType == 'instagram' ? _instagramCountKey : _youtubeCountKey;
    return prefs.getInt(key) ?? 0;
  }

  /// Save the daily limit for a specific app
  Future<void> saveLimit(String appType, int limit) async {
    final prefs = await SharedPreferences.getInstance();
    final key = appType == 'instagram' ? _instagramLimitKey : _youtubeLimitKey;
    await prefs.setInt(key, limit);
  }

  /// Get the daily limit for a specific app
  Future<int> getLimit(String appType) async {
    final prefs = await SharedPreferences.getInstance();
    final key = appType == 'instagram' ? _instagramLimitKey : _youtubeLimitKey;
    return prefs.getInt(key) ?? 0; // Default limit
  }

  /// Save complete settings
  Future<void> saveSettings(AppSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_instagramLimitKey, settings.instagramLimit);
    await prefs.setInt(_youtubeLimitKey, settings.youtubeLimit);
    await prefs.setBool(_overlayEnabledKey, settings.overlayEnabled);
    await prefs.setString(
      _lastResetDateKey,
      settings.lastResetDate.toIso8601String(),
    );
  }

  /// Load complete settings
  Future<AppSettings> loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    return AppSettings(
      instagramLimit: prefs.getInt(_instagramLimitKey) ?? 0,
      youtubeLimit: prefs.getInt(_youtubeLimitKey) ?? 0,
      overlayEnabled: prefs.getBool(_overlayEnabledKey) ?? true,
      lastResetDate: prefs.getString(_lastResetDateKey) != null
          ? DateTime.parse(prefs.getString(_lastResetDateKey)!)
          : DateTime.now(),
    );
  }

  /// Save last reset date
  Future<void> saveLastResetDate(DateTime date) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_lastResetDateKey, date.toIso8601String());
  }

  /// Get last reset date
  Future<DateTime> getLastResetDate() async {
    final prefs = await SharedPreferences.getInstance();
    final dateStr = prefs.getString(_lastResetDateKey);
    return dateStr != null ? DateTime.parse(dateStr) : DateTime.now();
  }

  /// Reset all counters to 0
  Future<void> resetAllCounters() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_instagramCountKey, 0);
    await prefs.setInt(_youtubeCountKey, 0);
    await saveLastResetDate(DateTime.now());
  }

  /// Clear all stored data
  Future<void> clearAll() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
  }
}
