/// Application settings model
class AppSettings {
  final int instagramLimit;
  final int youtubeLimit;
  final bool overlayEnabled;
  final DateTime lastResetDate;

  AppSettings({
    required this.instagramLimit,
    required this.youtubeLimit,
    required this.overlayEnabled,
    required this.lastResetDate,
  });

  /// Default settings
  factory AppSettings.defaultSettings() {
    return AppSettings(
      instagramLimit: 0,
      youtubeLimit: 0,
      overlayEnabled: true,
      lastResetDate: DateTime.now(),
    );
  }

  /// Create a copy with updated values
  AppSettings copyWith({
    int? instagramLimit,
    int? youtubeLimit,
    bool? overlayEnabled,
    DateTime? lastResetDate,
  }) {
    return AppSettings(
      instagramLimit: instagramLimit ?? this.instagramLimit,
      youtubeLimit: youtubeLimit ?? this.youtubeLimit,
      overlayEnabled: overlayEnabled ?? this.overlayEnabled,
      lastResetDate: lastResetDate ?? this.lastResetDate,
    );
  }

  /// Create from JSON
  factory AppSettings.fromJson(Map<String, dynamic> json) {
    return AppSettings(
      instagramLimit: json['instagramLimit'] as int,
      youtubeLimit: json['youtubeLimit'] as int,
      overlayEnabled: json['overlayEnabled'] as bool,
      lastResetDate: DateTime.parse(json['lastResetDate'] as String),
    );
  }

  /// Convert to JSON
  Map<String, dynamic> toJson() {
    return {
      'instagramLimit': instagramLimit,
      'youtubeLimit': youtubeLimit,
      'overlayEnabled': overlayEnabled,
      'lastResetDate': lastResetDate.toIso8601String(),
    };
  }

  @override
  String toString() {
    return 'AppSettings(instagramLimit: $instagramLimit, youtubeLimit: $youtubeLimit, overlayEnabled: $overlayEnabled, lastResetDate: $lastResetDate)';
  }
}
