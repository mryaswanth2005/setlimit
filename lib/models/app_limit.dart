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
  final bool isLocked;
  final DateTime? lockEndTime;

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
    this.isLocked = false,
    this.lockEndTime,
  }) : createdAt = createdAt ?? DateTime.now();

  /// Total time limit in minutes
  int get totalTimeLimitMinutes => timeLimitHours * 60 + timeLimitMinutes;

  /// Progress for scroll limit (0.0 to 1.0)
  double get scrollProgress {
    if (scrollLimit <= 0) return 0.0;
    return (currentScrollUsed / scrollLimit).clamp(0.0, 1.0);
  }

  /// Progress for time limit (0.0 to 1.0)
  double get timeProgress {
    if (totalTimeLimitMinutes <= 0) return 0.0;
    return (currentTimeUsedMinutes / totalTimeLimitMinutes).clamp(0.0, 1.0);
  }

  /// Remaining scroll count
  int get remainingScrolls =>
      (scrollLimit - currentScrollUsed).clamp(0, scrollLimit);

  /// Remaining time in minutes
  int get remainingTimeMinutes =>
      (totalTimeLimitMinutes - currentTimeUsedMinutes).clamp(
        0,
        totalTimeLimitMinutes,
      );

  /// Whether the limit has been reached
  bool get isLimitReached {
    if (hasScrollableApp && currentScrollUsed >= scrollLimit) return true;
    if (totalTimeLimitMinutes > 0 &&
        currentTimeUsedMinutes >= totalTimeLimitMinutes) {
      return true;
    }
    return false;
  }

  /// Create a copy with updated fields
  AppLimit copyWith({
    int? currentScrollUsed,
    int? currentTimeUsedMinutes,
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
      isLocked: isLocked ?? this.isLocked,
      lockEndTime: lockEndTime ?? this.lockEndTime,
    );
  }

  /// Get display-friendly app names
  String get appNames => apps.map((a) => a['name'] ?? '').join(', ');

  /// Get time limit as formatted string
  String get timeLimitFormatted {
    if (timeLimitHours > 0 && timeLimitMinutes > 0) {
      return '${timeLimitHours}h ${timeLimitMinutes}m';
    } else if (timeLimitHours > 0) {
      return '${timeLimitHours}h';
    } else {
      return '${timeLimitMinutes}m';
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
      'isLocked': isLocked,
      'lockEndTime': lockEndTime?.toIso8601String(),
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
      hasScrollableApp: json['hasScrollableApp'] as bool,
      createdAt: DateTime.parse(json['createdAt'] as String),
      currentScrollUsed: json['currentScrollUsed'] as int? ?? 0,
      currentTimeUsedMinutes: json['currentTimeUsedMinutes'] as int? ?? 0,
      isLocked: json['isLocked'] as bool? ?? false,
      lockEndTime: json['lockEndTime'] != null
          ? DateTime.parse(json['lockEndTime'] as String)
          : null,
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
