import 'package:hive_flutter/hive_flutter.dart';
import 'package:reel_tracker/models/daily_usage.dart';
import 'package:intl/intl.dart';

/// Service for managing daily usage history using Hive
class UsageHistoryService {
  static const String _boxName = 'usage_history';
  static Box<DailyUsage>? _box;

  /// Initialize Hive and open the usage history box
  static Future<void> initialize() async {
    await Hive.initFlutter();

    // Register adapter if not already registered
    if (!Hive.isAdapterRegistered(0)) {
      Hive.registerAdapter(DailyUsageAdapter());
    }

    _box = await Hive.openBox<DailyUsage>(_boxName);
  }

  /// Get today's date in format 'yyyy-MM-dd'
  static String _getTodayKey() {
    return DateFormat('yyyy-MM-dd').format(DateTime.now());
  }

  /// Get today's usage record
  Future<DailyUsage?> getTodayUsage() async {
    final today = _getTodayKey();
    return _box?.get(today);
  }

  /// Create or update today's usage record
  Future<void> saveTodayUsage(DailyUsage usage) async {
    final today = _getTodayKey();
    await _box?.put(today, usage);
  }

  /// Get usage for a specific date
  Future<DailyUsage?> getUsageForDate(DateTime date) async {
    final key = DateFormat('yyyy-MM-dd').format(date);
    return _box?.get(key);
  }

  /// Get usage history for the last N days
  Future<List<DailyUsage>> getLastNDays(int days) async {
    final List<DailyUsage> history = [];
    final now = DateTime.now();

    for (int i = 0; i < days; i++) {
      final date = now.subtract(Duration(days: i));
      final key = DateFormat('yyyy-MM-dd').format(date);
      final usage = _box?.get(key);

      if (usage != null) {
        history.add(usage);
      } else {
        // Create empty record for days without data
        history.add(
          DailyUsage(
            date: key,
            instagramCount: 0,
            youtubeCount: 0,
            instagramLimit: 0,
            youtubeLimit: 0,
          ),
        );
      }
    }

    return history.reversed.toList(); // Oldest to newest
  }

  /// Get all usage records
  Future<List<DailyUsage>> getAllUsage() async {
    return _box?.values.toList() ?? [];
  }

  /// Calculate current streak (consecutive days within limit)
  Future<int> calculateStreak() async {
    final allUsage = await getAllUsage();
    if (allUsage.isEmpty) return 0;

    // Sort by date (newest first)
    allUsage.sort((a, b) => b.date.compareTo(a.date));

    int streak = 0;
    for (var usage in allUsage) {
      if (usage.isSuccessDay) {
        streak++;
      } else {
        break; // Streak broken
      }
    }

    return streak;
  }

  /// Get total reels consumed across all days
  Future<int> getTotalReelsAllTime() async {
    final allUsage = await getAllUsage();
    return allUsage.fold<int>(0, (sum, usage) => sum + usage.totalReels);
  }

  /// Get average daily usage
  Future<double> getAverageDailyUsage() async {
    final allUsage = await getAllUsage();
    if (allUsage.isEmpty) return 0.0;

    final totalReels = allUsage.fold<int>(
      0,
      (sum, usage) => sum + usage.totalReels,
    );
    return totalReels / allUsage.length;
  }

  /// Count success days (within limit)
  Future<int> getSuccessDaysCount() async {
    final allUsage = await getAllUsage();
    return allUsage.where((usage) => usage.isSuccessDay).length;
  }

  /// Delete old records (keep last 90 days)
  Future<void> cleanOldRecords({int keepDays = 90}) async {
    final cutoffDate = DateTime.now().subtract(Duration(days: keepDays));
    final cutoffKey = DateFormat('yyyy-MM-dd').format(cutoffDate);

    final keysToDelete = _box?.keys
        .where((key) => key.toString().compareTo(cutoffKey) < 0)
        .toList();

    if (keysToDelete != null) {
      for (var key in keysToDelete) {
        await _box?.delete(key);
      }
    }
  }

  /// Clear all history
  Future<void> clearAllHistory() async {
    await _box?.clear();
  }

  /// Export data as JSON for backup
  Future<List<Map<String, dynamic>>> exportData() async {
    final allUsage = await getAllUsage();
    return allUsage.map((usage) {
      return {
        'date': usage.date,
        'instagramCount': usage.instagramCount,
        'youtubeCount': usage.youtubeCount,
        'instagramLimit': usage.instagramLimit,
        'youtubeLimit': usage.youtubeLimit,
        'instagramLocked': usage.instagramLocked,
        'youtubeLocked': usage.youtubeLocked,
        'lifeUnlockUsed': usage.lifeUnlockUsed,
        'livesUsedCount': usage.livesUsedCount,
      };
    }).toList();
  }
}
