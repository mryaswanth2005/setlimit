import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';
import 'package:reel_tracker/models/app_limit.dart';
import 'package:reel_tracker/providers/app_state_provider.dart';
import 'package:reel_tracker/services/method_channel_service.dart';
import 'set_app_limit_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  @override
  void initState() {
    super.initState();
    // No timer or redirects needed, handled reactively top-level.
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppStateProvider>();
    final savedLimits = provider.savedLimits;

    debugPrint(
      'HomeScreen limits: ${savedLimits.map((l) => '${l.appNames}: ${l.currentScrollUsed}/${l.scrollLimit}').join(' | ')}',
    );

    return Scaffold(
      backgroundColor: Colors.white,
      endDrawer: Drawer(
        backgroundColor: Colors.white,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.horizontal(left: Radius.circular(20)),
        ),
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 24.0, vertical: 32.0),
                child: Text(
                  'Set Limit',
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF263A96),
                    letterSpacing: 1,
                  ),
                ),
              ),
              const Divider(color: Colors.black12, height: 1),
              const SizedBox(height: 16),
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 24.0),
                leading: const Icon(
                  Icons.note_alt_outlined,
                  color: Color(0xFF263A96),
                  size: 28,
                ),
                title: const Text(
                  'Notes',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                  ),
                ),
                onTap: () {
                  Navigator.pop(context); // Close drawer
                },
              ),
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 24.0),
                leading: const Icon(
                  Icons.check_box_outlined,
                  color: Color(0xFF263A96),
                  size: 28,
                ),
                title: const Text(
                  'To-Do',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                  ),
                ),
                onTap: () {
                  Navigator.pop(context); // Close drawer
                },
              ),
            ],
          ),
        ),
      ),
      appBar: AppBar(
        title: const Text(
          'Set Limit',
          style: TextStyle(
            letterSpacing: 1,
            color: Color(0xFF263A96),
            fontWeight: FontWeight.bold,
            fontSize: 24,
          ),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        automaticallyImplyLeading: false,
        actions: [
          // ─── Lives Indicator ───────────────────────
          _LivesIndicator(livesRemaining: provider.livesRemaining),
          const SizedBox(width: 8),
          Builder(
            builder: (context) => Padding(
              padding: const EdgeInsets.only(right: 16.0),
              child: GestureDetector(
                onTap: () {
                  //Scaffold.of(context).openEndDrawer();
                },
                child: Image.asset('assets/menu.png', width: 24, height: 24),
              ),
            ),
          ),
        ],
      ),
      body: provider.isLoading
          ? const SizedBox.shrink()
          : Column(
              children: [
                Expanded(
                  child: savedLimits.isEmpty
                      ? _buildEmptyState(context)
                      : _buildLimitsList(context, savedLimits),
                ),

                // Set App Limit Button
                Padding(
                  padding: EdgeInsets.only(
                    left: MediaQuery.of(context).size.width * 0.06,
                    right: MediaQuery.of(context).size.width * 0.06,
                    bottom: 30.0,
                    top: 20.0,
                  ),
                  child: SizedBox(
                    width: double.infinity,
                    height: 56,
                    child: ElevatedButton(
                      onPressed: () {
                        showModalBottomSheet(
                          context: context,
                          isScrollControlled: true,
                          shape: const RoundedRectangleBorder(
                            borderRadius: BorderRadius.only(
                              topLeft: Radius.circular(20),
                              topRight: Radius.circular(20),
                            ),
                          ),
                          builder: (context) => const SetAppLimitScreen(),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF3B4CC9),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        elevation: 2,
                      ),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.add, color: Colors.white),
                          SizedBox(width: 8),
                          Text(
                            'Set App Limit',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final screenHeight = MediaQuery.of(context).size.height;
            final screenWidth = MediaQuery.of(context).size.width;
            final imageSize = (screenHeight * 0.28).clamp(120.0, 280.0);
            final spacing = (screenHeight * 0.03).clamp(20.0, 50.0);
            final titleFontSize = (screenWidth * 0.06).clamp(18.0, 28.0);
            final subtitleFontSize = (screenWidth * 0.035).clamp(12.0, 16.0);

            return Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                SizedBox(
                  width: imageSize,
                  height: imageSize,
                  child: SvgPicture.asset(
                    'assets/home.svg',
                    fit: BoxFit.contain,
                  ),
                ),
                SizedBox(height: spacing),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: screenWidth * 0.1),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Text(
                        'Welcome to SetLimit',
                        style: TextStyle(
                          fontSize: titleFontSize,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFF263A96),
                        ),
                        textAlign: TextAlign.center,
                      ),
                      SizedBox(height: spacing * 0.3),
                      Text(
                        'Set daily app limits and manage your screen time wisely',
                        style: TextStyle(
                          fontSize: subtitleFontSize,
                          color: Colors.grey[600],
                          height: 1.5,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildLimitsList(BuildContext context, List<AppLimit> limits) {
    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      itemCount: limits.length,
      itemBuilder: (context, index) {
        return _AppLimitCard(
          limit: limits[index],
          onDelete: () {
            final limit = limits[index];
            if (limit.isLocked) {
              final remaining = limit.lockEndTime!.difference(DateTime.now());
              final h = remaining.inHours;
              final m = remaining.inMinutes.remainder(60);
              final timeStr = h > 0 ? '${h}h ${m}m' : '${m}m';
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    'Cannot delete while locked. Wait $timeStr to unlock.',
                  ),
                  backgroundColor: Colors.orange,
                  duration: const Duration(seconds: 3),
                ),
              );
              return;
            }
            context.read<AppStateProvider>().removeAppLimit(limits[index].id);
          },
        );
      },
    );
  }
}

// ─────────────────────────────────────────────────────────────
//  Lives Indicator Widget
// ─────────────────────────────────────────────────────────────

class _LivesIndicator extends StatelessWidget {
  final int livesRemaining;

  const _LivesIndicator({required this.livesRemaining});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => _showLivesInfo(context),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: livesRemaining > 0
              ? const Color(0xFFFFF0F0)
              : Colors.grey[100],
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: livesRemaining > 0
                ? Colors.red[200]!
                : Colors.grey[300]!,
            width: 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ...List.generate(3, (i) {
              final alive = i < livesRemaining;
              return Padding(
                padding: const EdgeInsets.only(right: 2),
                child: Icon(
                  alive ? Icons.favorite : Icons.favorite_border,
                  size: 16,
                  color: alive ? Colors.red[400] : Colors.grey[400],
                ),
              );
            }),
            const SizedBox(width: 4),
            Text(
              '$livesRemaining',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: livesRemaining > 0 ? Colors.red[400] : Colors.grey[400],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showLivesInfo(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.favorite, color: Colors.red, size: 22),
            SizedBox(width: 8),
            Text('Daily Lives', style: TextStyle(fontSize: 18)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'You get 3 lives per day.',
              style: TextStyle(fontWeight: FontWeight.bold, color: Colors.black87),
            ),
            const SizedBox(height: 8),
            Text(
              'When an app is locked, tap "Use Life 🔓" to immediately unlock it — spending 1 life.',
              style: TextStyle(color: Colors.black54, height: 1.5),
            ),
            const SizedBox(height: 8),
            Text(
              'Once all lives are used, locked apps stay locked until the timer expires.',
              style: TextStyle(color: Colors.black54, height: 1.5),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF0F0),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  ...List.generate(3, (i) => Icon(
                    i < livesRemaining ? Icons.favorite : Icons.favorite_border,
                    color: i < livesRemaining ? Colors.red[400] : Colors.grey[300],
                    size: 20,
                  )),
                  const SizedBox(width: 8),
                  Text(
                    '$livesRemaining of 3 lives left today',
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Got it', style: TextStyle(color: Color(0xFF263A96))),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
//  App Limit Card
// ─────────────────────────────────────────────────────────────

/// Card widget to display a saved app limit with live countdown
class _AppLimitCard extends StatefulWidget {
  final AppLimit limit;
  final VoidCallback onDelete;

  const _AppLimitCard({required this.limit, required this.onDelete});

  @override
  State<_AppLimitCard> createState() => _AppLimitCardState();
}

class _AppLimitCardState extends State<_AppLimitCard> {
  Timer? _countdownTimer;
  bool _isUnlocking = false;

  @override
  void initState() {
    super.initState();
    _startCountdownIfNeeded();
  }

  @override
  void didUpdateWidget(covariant _AppLimitCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Restart timer if lock state changed
    if (widget.limit.isLocked != oldWidget.limit.isLocked ||
        widget.limit.lockEndTime != oldWidget.limit.lockEndTime) {
      _countdownTimer?.cancel();
      _startCountdownIfNeeded();
    }
  }

  void _startCountdownIfNeeded() {
    if (widget.limit.isLocked && widget.limit.lockEndTime != null) {
      _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) {
          final remaining = widget.limit.lockEndTime!.difference(
            DateTime.now(),
          );
          if (remaining.isNegative) {
            _countdownTimer?.cancel();
          }
          setState(() {}); // Trigger rebuild to update countdown text
        }
      });
    }
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    super.dispose();
  }

  /// Format remaining lock time with hours, minutes and seconds
  String _formatLockCountdown(DateTime lockEndTime) {
    final remaining = lockEndTime.difference(DateTime.now());
    if (remaining.isNegative) return 'Unlocking...';
    final hours = remaining.inHours;
    final minutes = remaining.inMinutes.remainder(60);
    final seconds = remaining.inSeconds.remainder(60);
    if (hours > 0) return '${hours}h ${minutes}m ${seconds}s';
    if (minutes > 0) return '${minutes}m ${seconds}s';
    return '${seconds}s';
  }

  /// Format time left display: e.g. "48s left" for <3min, else "4m left" for >=3min
  String _formatTimeUsed(int usedSeconds, int totalMinutes) {
    final totalSeconds = totalMinutes * 60;
    final remainingSeconds = (totalSeconds - usedSeconds).clamp(
      0,
      totalSeconds,
    );

    debugPrint(
      '_formatTimeUsed: usedSeconds=$usedSeconds, totalMinutes=$totalMinutes, remainingSeconds=$remainingSeconds',
    );

    if (remainingSeconds == 0) {
      return '0s left';
    }

    String fmt(int mins) {
      if (mins == 0) return '0';
      final h = mins ~/ 60;
      final m = mins % 60;
      if (h > 0 && m > 0) return '${h}hr ${m}m';
      if (h > 0) return '${h}hr';
      return '${m}m';
    }

    if (totalMinutes < 3) {
      String leftStr;
      final h = remainingSeconds ~/ 3600;
      final m = (remainingSeconds % 3600) ~/ 60;
      final s = remainingSeconds % 60;

      if (h > 0) {
        leftStr = '${h}hr ${m}m ${s}s';
      } else if (m > 0) {
        leftStr = '${m}m ${s}s';
      } else {
        leftStr = '${s}s';
      }

      return '$leftStr left';
    } else {
      final m = remainingSeconds ~/ 60;
      if (m <= 0) {
        return '${remainingSeconds}s left'; // Fallback to seconds if under 1 min left
      }
      return '${fmt(m)} left';
    }
  }

  /// Handle "Use Life" button tap
  Future<void> _handleUseLife(BuildContext context) async {
    if (_isUnlocking) return;

    final provider = context.read<AppStateProvider>();
    // Capture both before any async gap
    final messenger = ScaffoldMessenger.of(context);

    if (!provider.hasLivesLeft) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('No lives left today! App stays locked until timer expires.'),
          backgroundColor: Colors.red,
          duration: Duration(seconds: 3),
        ),
      );
      return;
    }

    // Confirm dialog
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.favorite, color: Colors.red, size: 22),
            SizedBox(width: 8),
            Text('Use a Life?', style: TextStyle(fontSize: 18)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Use 1 life to unlock "${widget.limit.appNames}" right now?',
              style: const TextStyle(color: Colors.black87, height: 1.5),
            ),
            const SizedBox(height: 12),
            Consumer<AppStateProvider>(
              builder: (_, p, ignored) => Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF0F0),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    ...List.generate(3, (i) => Icon(
                      i < p.livesRemaining ? Icons.favorite : Icons.favorite_border,
                      color: i < p.livesRemaining ? Colors.red[400] : Colors.grey[300],
                      size: 18,
                    )),
                    const SizedBox(width: 8),
                    Text(
                      '${p.livesRemaining} → ${p.livesRemaining - 1} lives remaining',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF263A96),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: const Text(
              'Use Life 🔓',
              style: TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() => _isUnlocking = true);

    final success = await provider.useLifeToUnlock(widget.limit);
    // Capture lives count after unlock so we don't need context post-await
    final livesLeft = provider.livesRemaining;
    final appName = widget.limit.appNames;

    if (mounted) {
      setState(() => _isUnlocking = false);
      if (success) {
        messenger.showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.lock_open, color: Colors.white),
                const SizedBox(width: 8),
                Text('$appName unlocked! $livesLeft lives left.'),
              ],
            ),
            backgroundColor: Colors.green[700],
            duration: const Duration(seconds: 3),
          ),
        );
      } else {
        messenger.showSnackBar(
          const SnackBar(
            content: Text('Failed to unlock. No lives remaining.'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final limit = widget.limit;
    final provider = context.watch<AppStateProvider>();
    final bool showTimeProgress =
        limit.totalTimeLimitMinutes > 0 ||
        (limit.scrollLimit == 0 && limit.totalTimeLimitMinutes == 0);
    final bool showTimeBadge =
        limit.totalTimeLimitMinutes > 0 ||
        (limit.scrollLimit == 0 && limit.totalTimeLimitMinutes == 0);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey[200]!, width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withValues(alpha: 0.1),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header: App icons + delete button
            Row(
              children: [
                // App icons row
                Expanded(
                  child: Row(
                    children: [
                      // Show up to 3 app icons
                      ...limit.apps.take(3).map((app) {
                        return Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: _SmallAppIcon(
                            packageName: app['packageName'] ?? '',
                          ),
                        );
                      }),
                      if (limit.apps.length > 3)
                        Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: Colors.grey[200],
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Center(
                            child: Text(
                              '+${limit.apps.length - 3}',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF263A96),
                              ),
                            ),
                          ),
                        ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          limit.appNames,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: Colors.black87,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                // Delete button - disabled when app is locked
                GestureDetector(
                  onTap: limit.isLocked ? null : widget.onDelete,
                  child: Opacity(
                    opacity: limit.isLocked ? 0.4 : 1.0,
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: limit.isLocked
                            ? Colors.grey[200]
                            : Colors.red[50],
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(
                        limit.isLocked ? Icons.lock : Icons.delete_outline,
                        size: 18,
                        color: limit.isLocked
                            ? Colors.grey[400]
                            : Colors.red[400],
                      ),
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),
            const Divider(height: 1),
            const SizedBox(height: 12),

            // ─── Lock status indicator with live countdown ───
            if (limit.isLocked) ...[
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: Colors.red[50],
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.red[200]!, width: 1),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Lock header row
                    Row(
                      children: [
                        Icon(Icons.lock, size: 16, color: Colors.red[400]),
                        const SizedBox(width: 6),
                        Text(
                          'Locked',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: Colors.red[400],
                          ),
                        ),
                        const Spacer(),
                        if (limit.lockEndTime != null) ...[
                          Icon(Icons.timer, size: 14, color: Colors.red[300]),
                          const SizedBox(width: 4),
                          Text(
                            _formatLockCountdown(limit.lockEndTime!),
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.red[400],
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ],
                    ),

                    const SizedBox(height: 8),

                    // ─── Use Life Button ──────────────────────
                    SizedBox(
                      width: double.infinity,
                      child: provider.hasLivesLeft
                          ? ElevatedButton.icon(
                              onPressed: _isUnlocking
                                  ? null
                                  : () => _handleUseLife(context),
                              icon: _isUnlocking
                                  ? const SizedBox(
                                      width: 14,
                                      height: 14,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Icon(
                                      Icons.favorite,
                                      size: 16,
                                      color: Colors.white,
                                    ),
                              label: Text(
                                _isUnlocking
                                    ? 'Unlocking...'
                                    : 'Use Life to Unlock  (${provider.livesRemaining} left)',
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.red[400],
                                padding: const EdgeInsets.symmetric(
                                  vertical: 8,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                elevation: 0,
                              ),
                            )
                          : Container(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              decoration: BoxDecoration(
                                color: Colors.grey[200],
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.favorite_border,
                                    size: 16,
                                    color: Colors.grey[500],
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    'No lives left — wait for timer to expire',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.grey[600],
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
            ],

            // Progress bars for usage
            if (showTimeProgress) ...[
              _UsageProgressBar(
                label: 'Time',
                current: limit.currentTimeUsedMinutes,
                total: limit.totalTimeLimitMinutes,
                progress: limit.timeProgress,
                displayText: _formatTimeUsed(
                  limit.currentTimeUsedSeconds,
                  limit.totalTimeLimitMinutes,
                ),
                color: limit.timeProgress >= 1.0
                    ? Colors.red
                    : const Color(0xFF263A96),
              ),
              const SizedBox(height: 8),
            ],
            if (limit.scrollLimit > 0) ...[
              _UsageProgressBar(
                label: 'Scrolls',
                current: limit.currentScrollUsed,
                total: limit.scrollLimit,
                progress: limit.scrollProgress,
                displayText:
                    '${limit.currentScrollUsed} / ${limit.scrollLimit}',
                color: limit.scrollProgress >= 1.0
                    ? Colors.red
                    : const Color(0xFF263A96),
              ),
              const SizedBox(height: 8),
            ],

            // Limit details row
            Row(
              children: [
                // Lock time
                _LimitBadge(
                  icon: Icons.lock_clock,
                  label: 'Lock',
                  value: limit.lockTime,
                ),
                // Time limit - show for explicit time or non-scrollable zero-limit
                if (showTimeBadge) ...[
                  const SizedBox(width: 10),
                  _LimitBadge(
                    icon: Icons.timer,
                    label: 'Time',
                    value: limit.timeLimitFormatted,
                  ),
                ],
                // Scroll limit - only show if non-zero scroll limit
                if (limit.scrollLimit > 0) ...[
                  const SizedBox(width: 10),
                  _LimitBadge(
                    icon: Icons.swipe_vertical,
                    label: 'Scrolls',
                    value: '${limit.scrollLimit}',
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
//  Progress Bar
// ─────────────────────────────────────────────────────────────

/// Progress bar widget showing usage remaining
class _UsageProgressBar extends StatelessWidget {
  final String label;
  final int current;
  final int total;
  final double progress;
  final String displayText;
  final Color color;

  const _UsageProgressBar({
    required this.label,
    required this.current,
    required this.total,
    required this.progress,
    required this.displayText,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: Colors.black54,
              ),
            ),
            Text(
              displayText,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: color,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: 6,
            backgroundColor: Colors.grey[200],
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────
//  Limit Badge
// ─────────────────────────────────────────────────────────────

class _LimitBadge extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _LimitBadge({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFFF0F2FF),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: const Color(0xFF263A96)),
          const SizedBox(width: 4),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 9,
                  color: Colors.grey[500],
                  fontWeight: FontWeight.w500,
                ),
              ),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF263A96),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
//  Small App Icon
// ─────────────────────────────────────────────────────────────

/// Small icon widget for displaying app icons in limit cards
class _SmallAppIcon extends StatefulWidget {
  final String packageName;

  const _SmallAppIcon({required this.packageName});

  @override
  State<_SmallAppIcon> createState() => _SmallAppIconState();
}

class _SmallAppIconState extends State<_SmallAppIcon> {
  Uint8List? _iconBytes;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _loadIcon();
  }

  Future<void> _loadIcon() async {
    try {
      final result = await MethodChannelService().getAppIcon(
        widget.packageName,
      );
      if (mounted && result != null) {
        setState(() {
          if (result is Uint8List) {
            _iconBytes = result;
          } else if (result is List) {
            _iconBytes = Uint8List.fromList(result.cast<int>());
          }
          _loaded = true;
        });
      } else if (mounted) {
        setState(() => _loaded = true);
      }
    } catch (e) {
      if (mounted) setState(() => _loaded = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded || _iconBytes == null) {
      return Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: Colors.grey[100],
          borderRadius: BorderRadius.circular(8),
        ),
        child: const Icon(Icons.android, size: 18, color: Color(0xFF263A96)),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Image.memory(
        _iconBytes!,
        width: 32,
        height: 32,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) {
          return Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: Colors.grey[100],
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(
              Icons.android,
              size: 18,
              color: Color(0xFF263A96),
            ),
          );
        },
      ),
    );
  }
}
