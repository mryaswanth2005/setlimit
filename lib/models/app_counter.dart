/// Represents the tracking data for a specific app (Instagram or YouTube)
class AppCounter {
  final String appType; // 'instagram' or 'youtube'
  final int currentCount;
  final int dailyLimit;
  final bool isLocked;

  AppCounter({
    required this.appType,
    required this.currentCount,
    required this.dailyLimit,
    required this.isLocked,
  });

  /// Check if the current count has reached or exceeded the daily limit
  bool get hasReachedLimit => currentCount >= dailyLimit;

  /// Get progress as a percentage (0.0 to 1.0)
  double get progress {
    if (dailyLimit == 0) return 0.0;
    return (currentCount / dailyLimit).clamp(0.0, 1.0);
  }

  /// Get remaining scrolls before limit
  int get remaining {
    final rem = dailyLimit - currentCount;
    return rem > 0 ? rem : 0;
  }

  /// Create a copy with updated values
  AppCounter copyWith({
    String? appType,
    int? currentCount,
    int? dailyLimit,
    bool? isLocked,
  }) {
    return AppCounter(
      appType: appType ?? this.appType,
      currentCount: currentCount ?? this.currentCount,
      dailyLimit: dailyLimit ?? this.dailyLimit,
      isLocked: isLocked ?? this.isLocked,
    );
  }

  /// Create from JSON
  factory AppCounter.fromJson(Map<String, dynamic> json) {
    return AppCounter(
      appType: json['appType'] as String,
      currentCount: json['currentCount'] as int,
      dailyLimit: json['dailyLimit'] as int,
      isLocked: json['isLocked'] as bool,
    );
  }

  /// Convert to JSON
  Map<String, dynamic> toJson() {
    return {
      'appType': appType,
      'currentCount': currentCount,
      'dailyLimit': dailyLimit,
      'isLocked': isLocked,
    };
  }

  @override
  String toString() {
    return 'AppCounter(appType: $appType, currentCount: $currentCount, dailyLimit: $dailyLimit, isLocked: $isLocked)';
  }
}
