import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:reel_tracker/providers/app_state_provider.dart';
import 'package:reel_tracker/screens/lock_screen_overlay.dart';

class LockScreenWrapper extends StatelessWidget {
  const LockScreenWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<AppStateProvider>(
      builder: (context, provider, child) {
        // Determine which app is locked (or just show generic)
        String appName = "App";
        if (provider.instagramCounter.isLocked) {
          appName = "Instagram";
        } else if (provider.youtubeCounter.isLocked) {
          appName = "YouTube";
        }

        // Check if ad unlock is available (logic handled in provider/service usually)
        // For now, always true as per requirements "Once per day" is checked inside AdService/Overlay logic
        
        return LockScreenOverlay(
          appName: appName,
          adUnlockAvailable: true, 
          onAdWatched: () {
             provider.handleAdLimitExtension();
             Navigator.of(context).pop(); 
          },
        );
      },
    );
  }
}
