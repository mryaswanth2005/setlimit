import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Service for handling communication between Flutter and native Android
class MethodChannelService {
  static const MethodChannel _platform = MethodChannel(
    'com.example.reel_tracker/main',
  );

  /// Callback for counter updates from native side
  static Function(String appType, int count)? onCounterUpdated;

  /// Callback for limit reached events
  static Function(String appType)? onLimitReached;

  /// Callback for midnight reset
  static Function()? onMidnightReset;

  /// Initialize the method channel and set up listeners
  static void initialize() {
    _platform.setMethodCallHandler(_handleMethod);
  }

  /// Handle method calls from native Android
  static Future<dynamic> _handleMethod(MethodCall call) async {
    switch (call.method) {
      case 'onCounterUpdated':
        final String appType = call.arguments['appType'];
        final int count = call.arguments['count'];
        onCounterUpdated?.call(appType, count);
        break;

      case 'onLimitReached':
        final String appType = call.arguments['appType'];
        onLimitReached?.call(appType);
        break;

      case 'onMidnightReset':
        onMidnightReset?.call();
        break;

      default:
        throw MissingPluginException('Not implemented: ${call.method}');
    }
  }

  /// Get the current counter value for a specific app
  Future<int> getCounter(String appType) async {
    try {
      final int count = await _platform.invokeMethod('getCounter', {
        'appType': appType,
      });
      return count;
    } on PlatformException catch (e) {
      debugPrint('Error getting counter: ${e.message}');
      return 0;
    }
  }

  /// Set the daily limit for a specific app
  Future<void> setLimit(String appType, int limit) async {
    try {
      await _platform.invokeMethod('setLimit', {
        'appType': appType,
        'limit': limit,
      });
    } on PlatformException catch (e) {
      debugPrint('Error setting limit: ${e.message}');
    }
  }

  /// Reset the counter for a specific app
  Future<void> resetCounter(String appType) async {
    try {
      await _platform.invokeMethod('resetCounter', {'appType': appType});
    } on PlatformException catch (e) {
      debugPrint('Error resetting counter: ${e.message}');
    }
  }

  /// Request all required permissions (accessibility + overlay)
  Future<bool> requestPermissions() async {
    try {
      final bool granted = await _platform.invokeMethod('requestPermissions');
      return granted;
    } on PlatformException catch (e) {
      debugPrint('Error requesting permissions: ${e.message}');
      return false;
    }
  }

  /// Check if accessibility service is enabled
  Future<bool> isAccessibilityServiceEnabled() async {
    try {
      final bool enabled = await _platform.invokeMethod(
        'isAccessibilityServiceEnabled',
      );
      return enabled;
    } on PlatformException catch (e) {
      debugPrint('Error checking accessibility service: ${e.message}');
      return false;
    }
  }

  /// Check if overlay permission is granted
  Future<bool> hasOverlayPermission() async {
    try {
      final bool granted = await _platform.invokeMethod('hasOverlayPermission');
      return granted;
    } on PlatformException catch (e) {
      debugPrint('Error checking overlay permission: ${e.message}');
      return false;
    }
  }

  /// Start the floating bubble overlay
  Future<void> startOverlay() async {
    try {
      await _platform.invokeMethod('startOverlay');
    } on PlatformException catch (e) {
      debugPrint('Error starting overlay: ${e.message}');
    }
  }

  /// Stop the floating bubble overlay
  Future<void> stopOverlay() async {
    try {
      await _platform.invokeMethod('stopOverlay');
    } on PlatformException catch (e) {
      debugPrint('Error stopping overlay: ${e.message}');
    }
  }

  /// Get all settings from native side
  Future<Map<String, dynamic>> getSettings() async {
    try {
      final Map<dynamic, dynamic> settings = await _platform.invokeMethod(
        'getSettings',
      );
      return Map<String, dynamic>.from(settings);
    } on PlatformException catch (e) {
      debugPrint('Error getting settings: ${e.message}');
      return {};
    }
  }

  /// Open accessibility settings page
  Future<void> openAccessibilitySettings() async {
    try {
      await _platform.invokeMethod('openAccessibilitySettings');
    } on PlatformException catch (e) {
      debugPrint('Error opening accessibility settings: ${e.message}');
    }
  }

  /// Open overlay permission settings page
  Future<void> openOverlaySettings() async {
    try {
      await _platform.invokeMethod('openOverlaySettings');
    } on PlatformException catch (e) {
      debugPrint('Error opening overlay settings: ${e.message}');
    }
  }
}
