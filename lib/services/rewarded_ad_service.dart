import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/intl.dart';

/// Service for managing rewarded ad unlocks
class RewardedAdService {
  static const String _adUnitId =
      'ca-app-pub-3940256099942544/5224354917'; // Test Ad Unit ID
  static const String _adUnlockUsedKey = 'AD_UNLOCK_USED_TODAY';
  static const String _adUnlockDateKey = 'AD_UNLOCK_DATE';
  static const String _adExtraReelsKey = 'AD_EXTRA_REELS';

  RewardedAd? _rewardedAd;
  bool _isAdLoaded = false;
  bool _isAdLoading = false;

  /// Check if ad unlock has been used today
  Future<bool> hasUsedAdUnlockToday() async {
    final prefs = await SharedPreferences.getInstance();
    final lastUseDate = prefs.getString(_adUnlockDateKey);
    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());

    return lastUseDate == today;
  }

  /// Get remaining extra reels from ad unlock
  Future<int> getAdExtraReels() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_adExtraReelsKey) ?? 0;
  }

  /// Set extra reels from ad unlock
  Future<void> setAdExtraReels(int count) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_adExtraReelsKey, count);
  }

  /// Consume one extra reel (decrement counter)
  Future<void> decrementAdExtraReels() async {
    final current = await getAdExtraReels();
    if (current > 0) {
      await setAdExtraReels(current - 1);
    }
  }

  /// Mark ad unlock as used for today
  Future<void> markAdUnlockUsed() async {
    final prefs = await SharedPreferences.getInstance();
    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    await prefs.setString(_adUnlockDateKey, today);
    await prefs.setBool(_adUnlockUsedKey, true);
  }

  /// Reset ad unlock status (called at midnight)
  Future<void> resetAdUnlockStatus() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_adUnlockUsedKey, false);
    await prefs.setInt(_adExtraReelsKey, 0);
  }

  /// Load rewarded ad
  Future<void> loadRewardedAd() async {
    if (_isAdLoaded || _isAdLoading) {
      debugPrint('Ad already loaded or loading');
      return;
    }

    _isAdLoading = true;

    await RewardedAd.load(
      adUnitId: _adUnitId,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) {
          debugPrint('Rewarded ad loaded successfully');
          _rewardedAd = ad;
          _isAdLoaded = true;
          _isAdLoading = false;
        },
        onAdFailedToLoad: (error) {
          debugPrint('Failed to load rewarded ad: ${error.message}');
          _rewardedAd = null;
          _isAdLoaded = false;
          _isAdLoading = false;
        },
      ),
    );
  }

  /// Show rewarded ad and handle reward
  Future<bool> showRewardedAd({
    required Function() onAdWatched,
    required Function(String errorMessage) onAdFailed,
  }) async {
    if (!_isAdLoaded || _rewardedAd == null) {
      onAdFailed('Ad not ready. Please try again in a moment.');
      return false;
    }

    bool rewardEarned = false;

    _rewardedAd!.fullScreenContentCallback = FullScreenContentCallback(
      onAdShowedFullScreenContent: (ad) {
        debugPrint('Ad showed full screen content');
      },
      onAdDismissedFullScreenContent: (ad) {
        debugPrint('Ad dismissed');
        ad.dispose();
        _rewardedAd = null;
        _isAdLoaded = false;

        // Preload next ad
        loadRewardedAd();
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        debugPrint('Failed to show ad: ${error.message}');
        ad.dispose();
        _rewardedAd = null;
        _isAdLoaded = false;
        onAdFailed('Failed to show ad: ${error.message}');
      },
    );

    // Show the ad
    await _rewardedAd!.show(
      onUserEarnedReward: (ad, reward) async {
        debugPrint('User earned reward: ${reward.amount} ${reward.type}');
        rewardEarned = true;

        // Grant reward: +5 extra reels
        await setAdExtraReels(5);
        await markAdUnlockUsed();

        onAdWatched();
      },
    );

    return rewardEarned;
  }

  /// Check if ad is ready to show
  bool isAdReady() {
    return _isAdLoaded && _rewardedAd != null;
  }

  /// Dispose the ad
  void dispose() {
    _rewardedAd?.dispose();
    _rewardedAd = null;
    _isAdLoaded = false;
  }
}
