import 'package:hive/hive.dart';

part 'daily_usage.g.dart';

/// Represents usage data for a single day
@HiveType(typeId: 0)
class DailyUsage extends HiveObject {
  @HiveField(0)
  final String date; // Format: 'yyyy-MM-dd'

  @HiveField(1)
  final int instagramCount;

  @HiveField(2)
  final int youtubeCount;

  @HiveField(3)
  final int instagramLimit;

  @HiveField(4)
  final int youtubeLimit;

  @HiveField(5)
  final bool instagramLocked;

  @HiveField(6)
  final bool youtubeLocked;

  @HiveField(7)
  final bool adUnlockUsed;

  @HiveField(8)
  final int adExtraReels; // Extra reels granted by ad

  @HiveField(9)
  final DateTime? adUnlockTime;

  DailyUsage({
    required this.date,
    required this.instagramCount,
    required this.youtubeCount,
    required this.instagramLimit,
    required this.youtubeLimit,
    this.instagramLocked = false,
    this.youtubeLocked = false,
    this.adUnlockUsed = false,
    this.adExtraReels = 0,
    this.adUnlockTime,
  });

  /// Check if Instagram stayed within limit
  bool get instagramWithinLimit => instagramCount <= instagramLimit;

  /// Check if YouTube stayed within limit
  bool get youtubeWithinLimit => youtubeCount <= youtubeLimit;

  /// Check if both apps stayed within limits (success day)
  bool get isSuccessDay => instagramWithinLimit && youtubeWithinLimit;

  /// Total reels consumed today
  int get totalReels => instagramCount + youtubeCount;

  /// Total limit allowed
  int get totalLimit => instagramLimit + youtubeLimit;

  /// Create a copy with updated values
  DailyUsage copyWith({
    String? date,
    int? instagramCount,
    int? youtubeCount,
    int? instagramLimit,
    int? youtubeLimit,
    bool? instagramLocked,
    bool? youtubeLocked,
    bool? adUnlockUsed,
    int? adExtraReels,
    DateTime? adUnlockTime,
  }) {
    return DailyUsage(
      date: date ?? this.date,
      instagramCount: instagramCount ?? this.instagramCount,
      youtubeCount: youtubeCount ?? this.youtubeCount,
      instagramLimit: instagramLimit ?? this.instagramLimit,
      youtubeLimit: youtubeLimit ?? this.youtubeLimit,
      instagramLocked: instagramLocked ?? this.instagramLocked,
      youtubeLocked: youtubeLocked ?? this.youtubeLocked,
      adUnlockUsed: adUnlockUsed ?? this.adUnlockUsed,
      adExtraReels: adExtraReels ?? this.adExtraReels,
      adUnlockTime: adUnlockTime ?? this.adUnlockTime,
    );
  }

  @override
  String toString() {
    return 'DailyUsage(date: $date, instagram: $instagramCount/$instagramLimit, youtube: $youtubeCount/$youtubeLimit)';
  }
}
