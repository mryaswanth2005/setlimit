import 'dart:convert';

/// Model representing a saved app limit configuration
class AppLimit {
  final String id;
  final List<Map<String, String>> apps;
  final String lockTime;
  final int scrollLimit;
  final int timeLimitHours;
  final int timeLimitMinutes;
  final bool hasScrollableApp;
  final DateTime createdAt;
  final int currentScrollUsed;
  final int currentTimeUsedMinutes;
  final int currentTimeUsedSeconds;
  final bool isLocked;
  final DateTime? lockEndTime;
  final DateTime? gracePeriodEndTime;
  final int? gracePeriodScrollEnd;

  AppLimit({
    required this.id,
    required this.apps,
    required this.lockTime,
    required this.scrollLimit,
    required this.timeLimitHours,
    required this.timeLimitMinutes,
    required this.hasScrollableApp,
    DateTime? createdAt,
    this.currentScrollUsed = 0,
    this.currentTimeUsedMinutes = 0,
    this.currentTimeUsedSeconds = 0,
    this.isLocked = false,
    this.lockEndTime,
    this.gracePeriodEndTime,
    this.gracePeriodScrollEnd,
  }) : createdAt = createdAt ?? DateTime.now();

  /// Total time limit in minutes
  int get totalTimeLimitMinutes => timeLimitHours * 60 + timeLimitMinutes;

  /// Whether this config includes an active time limit
  bool get isTimeLimitActive {
    return totalTimeLimitMinutes > 0;
  }

  /// Progress for scroll limit (0.0 to 1.0)
  double get scrollProgress {
    if (scrollLimit <= 0) return 0.0;
    return (currentScrollUsed / scrollLimit).clamp(0.0, 1.0);
  }

  /// Progress for time limit (0.0 to 1.0)
  double get timeProgress {
    if (!isTimeLimitActive) return 0.0;
    if (totalTimeLimitMinutes <= 0) return 1.0;
    return (currentTimeUsedSeconds / (totalTimeLimitMinutes * 60))
        .clamp(0.0, 1.0);
  }

  /// Remaining scroll count
  int get remainingScrolls =>
      (scrollLimit - currentScrollUsed).clamp(0, scrollLimit);

  /// Remaining time in minutes
  int get remainingTimeMinutes {
    if (!isTimeLimitActive) return 0;
    if (totalTimeLimitMinutes <= 0) return 0;
    return (totalTimeLimitMinutes - currentTimeUsedMinutes).clamp(
      0,
      totalTimeLimitMinutes,
    );
  }

  /// Whether the limit has been reached
  bool get isLimitReached {
    if (scrollLimit > 0 && currentScrollUsed >= scrollLimit) return true;
    if (isTimeLimitActive && currentTimeUsedMinutes >= totalTimeLimitMinutes) {
      return true;
    }
    return false;
  }

  /// Create a copy with updated fields
  AppLimit copyWith({
    int? currentScrollUsed,
    int? currentTimeUsedMinutes,
    int? currentTimeUsedSeconds,
    bool? isLocked,
    DateTime? lockEndTime,
  }) {
    return AppLimit(
      id: id,
      apps: apps,
      lockTime: lockTime,
      scrollLimit: scrollLimit,
      timeLimitHours: timeLimitHours,
      timeLimitMinutes: timeLimitMinutes,
      hasScrollableApp: hasScrollableApp,
      createdAt: createdAt,
      currentScrollUsed: currentScrollUsed ?? this.currentScrollUsed,
      currentTimeUsedMinutes:
          currentTimeUsedMinutes ?? this.currentTimeUsedMinutes,
      currentTimeUsedSeconds:
          currentTimeUsedSeconds ?? this.currentTimeUsedSeconds,
      isLocked: isLocked ?? this.isLocked,
      lockEndTime: lockEndTime ?? this.lockEndTime,
      gracePeriodEndTime: gracePeriodEndTime ?? this.gracePeriodEndTime,
      gracePeriodScrollEnd: gracePeriodScrollEnd ?? this.gracePeriodScrollEnd,
    );
  }

  /// Get display-friendly app names
  String get appNames => apps.map((a) => a['name'] ?? '').join(', ');

  /// Get time limit as formatted string
  String get timeLimitFormatted {
    if (timeLimitHours > 0 && timeLimitMinutes > 0) {
      return '${timeLimitHours}hr ${timeLimitMinutes}min';
    } else if (timeLimitHours > 0) {
      return '${timeLimitHours}hr';
    } else if (timeLimitMinutes > 0) {
      return '${timeLimitMinutes}min';
    } else {
      return '0 hr/0min';
    }
  }

  /// Convert to JSON map for storage
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'apps': apps,
      'lockTime': lockTime,
      'scrollLimit': scrollLimit,
      'timeLimitHours': timeLimitHours,
      'timeLimitMinutes': timeLimitMinutes,
      'hasScrollableApp': hasScrollableApp,
      'createdAt': createdAt.toIso8601String(),
      'currentScrollUsed': currentScrollUsed,
      'currentTimeUsedMinutes': currentTimeUsedMinutes,
      'currentTimeUsedSeconds': currentTimeUsedSeconds,
      'isLocked': isLocked,
      if (lockEndTime != null) 'lockEndTime': lockEndTime?.toIso8601String(),
      if (gracePeriodEndTime != null) 'gracePeriodEndTime': gracePeriodEndTime?.toIso8601String(),
      if (gracePeriodScrollEnd != null) 'gracePeriodScrollEnd': gracePeriodScrollEnd,
    };
  }

  /// Create from JSON map
  factory AppLimit.fromJson(Map<String, dynamic> json) {
    return AppLimit(
      id: json['id'] as String,
      apps: (json['apps'] as List<dynamic>)
          .map((a) => Map<String, String>.from(a as Map))
          .toList(),
      lockTime: json['lockTime'] as String,
      scrollLimit: json['scrollLimit'] as int,
      timeLimitHours: json['timeLimitHours'] as int,
      timeLimitMinutes: json['timeLimitMinutes'] as int,
      hasScrollableApp:
          (json['hasScrollableApp'] as bool?) ??
          (((json['scrollLimit'] as int?) ?? 0) > 0),
      createdAt: DateTime.parse(json['createdAt'] as String),
      currentScrollUsed: json['currentScrollUsed'] as int? ?? 0,
      currentTimeUsedMinutes: json['currentTimeUsedMinutes'] as int? ?? 0,
      currentTimeUsedSeconds: json['currentTimeUsedSeconds'] as int? ??
          ((json['currentTimeUsedMinutes'] as int? ?? 0) * 60),
      isLocked: json['isLocked'] as bool? ?? false,
      lockEndTime: (json['lockEndTime'] != null && json['lockEndTime'].toString().isNotEmpty)
          ? () {
              final str = json['lockEndTime'] as String;
              final parsed = DateTime.parse(str);
              if (!parsed.isUtc && !str.endsWith('Z')) {
                return DateTime.parse('${str}Z');
              }
              return parsed;
            }()
          : null,
      gracePeriodEndTime: (json['gracePeriodEndTime'] != null && json['gracePeriodEndTime'].toString().isNotEmpty)
          ? () {
              final str = json['gracePeriodEndTime'] as String;
              final parsed = DateTime.parse(str);
              if (!parsed.isUtc && !str.endsWith('Z')) {
                return DateTime.parse('${str}Z');
              }
              return parsed;
            }()
          : null,
      gracePeriodScrollEnd: json['gracePeriodScrollEnd'] as int?,
    );
  }

  /// Serialize a list of AppLimits to JSON string
  static String encodeList(List<AppLimit> limits) {
    return jsonEncode(limits.map((l) => l.toJson()).toList());
  }

  /// Deserialize a list of AppLimits from JSON string
  static List<AppLimit> decodeList(String jsonString) {
    final List<dynamic> list = jsonDecode(jsonString);
    return list
        .map((item) => AppLimit.fromJson(item as Map<String, dynamic>))
        .toList();
  }
}
