import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:reel_tracker/models/app_limit.dart';
import 'package:reel_tracker/providers/app_state_provider.dart';
import 'package:reel_tracker/screens/lock_screen_overlay.dart';

class LockScreenWrapper extends StatelessWidget {
  const LockScreenWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<AppStateProvider>(
      builder: (context, provider, child) {
        // Determine which app is locked and find its limit
        String appName = "App";
        AppLimit? matchedLimit;

        // Check saved limits for locked apps
        for (final limit in provider.savedLimits) {
          if (limit.isLocked) {
            appName = limit.appNames;
            matchedLimit = limit;
            break;
          }
        }

        // Fallback to legacy counters
        if (matchedLimit == null) {
          if (provider.instagramCounter.isLocked) {
            appName = "Instagram";
          } else if (provider.youtubeCounter.isLocked) {
            appName = "YouTube";
          }
        }

        return LockScreenOverlay(
          appName: appName,
          appLimit: matchedLimit,
        );
      },
    );
  }
}
