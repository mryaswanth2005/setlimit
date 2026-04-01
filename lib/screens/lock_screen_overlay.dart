import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:reel_tracker/models/app_limit.dart';

class LockScreenOverlay extends StatefulWidget {
  final String appName;
  final AppLimit? appLimit;

  const LockScreenOverlay({super.key, required this.appName, this.appLimit});

  @override
  State<LockScreenOverlay> createState() => _LockScreenOverlayState();
}

class _LockScreenOverlayState extends State<LockScreenOverlay>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    )..repeat(reverse: true);

    _scaleAnimation = Tween<double>(begin: 1.0, end: 1.1).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  String _getRemainingTimeText() {
    final lockEnd = widget.appLimit?.lockEndTime;
    if (lockEnd == null) {
      // Fallback to midnight
      final now = DateTime.now();
      final midnight = DateTime(now.year, now.month, now.day + 1);
      final duration = midnight.difference(now);
      final hours = duration.inHours;
      final minutes = duration.inMinutes.remainder(60);
      return '${hours}h ${minutes}m';
    }

    final now = DateTime.now();
    final remaining = lockEnd.difference(now);
    if (remaining.isNegative) return 'Unlocking...';
    final hours = remaining.inHours;
    final minutes = remaining.inMinutes.remainder(60);
    if (hours > 0) return '${hours}h ${minutes}m';
    return '${minutes}m';
  }

  String _getLockReasonText() {
    final limit = widget.appLimit;
    if (limit == null) {
      return 'You\'ve reached your daily limit.\nTime to do something else!';
    }

    final reasons = <String>[];
    if (limit.hasScrollableApp &&
        limit.scrollLimit > 0 &&
        limit.currentScrollUsed >= limit.scrollLimit) {
      reasons.add(
        'Scroll limit reached (${limit.currentScrollUsed}/${limit.scrollLimit})',
      );
    }

    final isTimeLimitActive =
        !limit.hasScrollableApp || limit.totalTimeLimitMinutes > 0;

    if (isTimeLimitActive &&
        limit.currentTimeUsedMinutes >= limit.totalTimeLimitMinutes) {
      reasons.add(
        'Time limit reached (${limit.currentTimeUsedMinutes}/${limit.totalTimeLimitMinutes} min)',
      );
    }
    if (reasons.isEmpty) {
      return 'Your usage limit has been reached.\nTake a healthy break!';
    }
    return '${reasons.join('\n')}\nTake a healthy break!';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black.withAlpha(242),
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(32.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Lock Icon Animation
                ScaleTransition(
                  scale: _scaleAnimation,
                  child: Container(
                    padding: const EdgeInsets.all(40),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [Colors.red.shade700, Colors.red.shade900],
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.red.withAlpha(128),
                          blurRadius: 40,
                          spreadRadius: 10,
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.lock,
                      size: 80,
                      color: Colors.white,
                    ),
                  ),
                ),

                const SizedBox(height: 40),

                // Title
                Text(
                  '🚫 Limit Reached',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),

                const SizedBox(height: 16),

                // App Name
                Text(
                  widget.appName,
                  style: GoogleFonts.inter(
                    fontSize: 18,
                    color: Colors.red.shade300,
                    fontWeight: FontWeight.w600,
                  ),
                ),

                const SizedBox(height: 32),

                // Take a break message
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.green.shade900.withAlpha(77),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: Colors.green.shade700.withAlpha(128),
                      width: 2,
                    ),
                  ),
                  child: Row(
                    children: [
                      const Text('🌱', style: TextStyle(fontSize: 32)),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Take a Break',
                              style: GoogleFonts.poppins(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Colors.greenAccent,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _getLockReasonText(),
                              style: GoogleFonts.inter(
                                fontSize: 13,
                                color: Colors.white70,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 32),

                // Countdown to unlock
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white.withAlpha(13),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    children: [
                      const Icon(
                        Icons.access_time,
                        color: Colors.white70,
                        size: 32,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Unlocks In',
                        style: GoogleFonts.inter(
                          fontSize: 14,
                          color: Colors.white60,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _getRemainingTimeText(),
                        style: GoogleFonts.poppins(
                          fontSize: 32,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 32),

                // Close button
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(
                    'Close',
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      color: Colors.white60,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
