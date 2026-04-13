import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:reel_tracker/models/app_limit.dart';
import 'package:reel_tracker/providers/app_state_provider.dart';
import 'package:reel_tracker/screens/app_selector_screen.dart';

class SetAppLimitScreen extends StatefulWidget {
  const SetAppLimitScreen({super.key});

  @override
  State<SetAppLimitScreen> createState() => _SetAppLimitScreenState();
}

class _SetAppLimitScreenState extends State<SetAppLimitScreen> {
  List<Map<String, String>> selectedApps = [];
  int lockTimeIndex = 1;
  int scrollLimitCount = 20;
  int timeLimitHours = 0;
  int timeLimitMinutes = 0;

  // when scrollable app is selected the user can toggle between
  // editing the scroll limit or the time limit. this flag tracks which
  // one the arrow controls are currently manipulating.
  bool editingScrollLimit = true;

  // Debounce timer to prevent multiple rapid taps
  DateTime _lastTapTime = DateTime(2000);

  // Package names of apps that support scrolling (reels/shorts)
  final Set<String> scrollableAppPackages = {
    'com.instagram.android',
    'com.zhiliaoapp.musically', // TikTok
    'com.ss.android.ugc.trill', // TikTok alternate
    'com.google.android.youtube',
    'com.snapchat.android',
    'com.facebook.katana',
    'com.facebook.orca', // Messenger
    'com.twitter.android',
    'com.linkedin.android',
    'com.pinterest',
    'com.reddit.frontpage',
  };

  final List<String> lockTimes = [
    '15min',
    '30min',
    '1hour',
    '2hours',
    '5hours',
  ];

  bool _hasScrollableAppSelected() {
    for (final app in selectedApps) {
      final packageName = app['packageName'] ?? '';
      if (scrollableAppPackages.contains(packageName)) {
        return true;
      }
    }
    return false;
  }

  Future<void> _openAppSelector() async {
    final limitedPackages = context
        .read<AppStateProvider>()
        .limitedPackageNames;
    final result = await Navigator.push<List<Map<String, String>>>(
      context,
      MaterialPageRoute(
        builder: (context) => AppSelectorScreen(
          alreadySelected: selectedApps,
          scrollableAppPackages: scrollableAppPackages,
          alreadyLimitedPackages: limitedPackages,
        ),
      ),
    );

    if (result != null && mounted) {
      setState(() {
        selectedApps = result;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasScrollableApp = _hasScrollableAppSelected();

    return SingleChildScrollView(
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(20),
            topRight: Radius.circular(20),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 8,
              spreadRadius: 2,
              offset: const Offset(0, -2),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Choose App Section
              _buildSectionContainer(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Choose the App for Set Limit',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF263A96),
                      ),
                    ),
                    GestureDetector(
                      onTap: _openAppSelector,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: selectedApps.isNotEmpty
                              ? const Color(0xFF263A96)
                              : Colors.white,
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(
                            color: selectedApps.isNotEmpty
                                ? const Color(0xFF263A96)
                                : Colors.grey[300] ?? Colors.grey,
                            width: 1,
                          ),
                        ),
                        child: Icon(
                          selectedApps.isNotEmpty
                              ? Icons.check_box
                              : Icons.check_box_outline_blank,
                          color: selectedApps.isNotEmpty
                              ? Colors.white
                              : const Color(0xFF263A96),
                          size: 16,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // Set Lock Time
              _buildSectionContainer(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Set Lock Time',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF263A96),
                      ),
                    ),
                    Row(
                      children: [
                        _buildArrowButton(
                          icon: Icons.arrow_left,
                          onTap: () {
                            setState(() {
                              if (lockTimeIndex > 0) lockTimeIndex--;
                            });
                          },
                        ),
                        const SizedBox(width: 8),
                        Text(
                          lockTimes[lockTimeIndex],
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: Colors.black,
                          ),
                        ),
                        const SizedBox(width: 8),
                        _buildArrowButton(
                          icon: Icons.arrow_right,
                          onTap: () {
                            setState(() {
                              if (lockTimeIndex < lockTimes.length - 1) {
                                lockTimeIndex++;
                              }
                            });
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // Scroll/Time Limit section
              _buildSectionContainer(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // header text is only shown when there are *no* scrollable apps
                    // selected. when a scrollable app is present the horizontal
                    // selector itself already displays the current mode, so the
                    // extra header creates a duplicate "Time Limit" label.
                    if (!hasScrollableApp) ...[
                      const Text(
                        'Set Time Limit',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: Color(0xFF263A96),
                        ),
                      ),
                      const SizedBox(height: 12),
                      // For non-scrollable apps, no scroll picker is displayed.
                    ],

                    // picker row: show selector only for scrollable apps.
                    if (hasScrollableApp) ...<Widget>[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          _buildHorizontalSelector(
                            label: editingScrollLimit
                                ? 'Scroll Limit'
                                : 'Time Limit',
                            onLeft: _toggleLimitType,
                            onRight: _toggleLimitType,
                          ),
                          const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 8),
                            child: Text(
                              ':',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: Colors.black,
                              ),
                            ),
                          ),
                          if (editingScrollLimit)
                            _buildHorizontalValuePicker(
                              value: scrollLimitCount,
                              onDecrement: () {
                                final now = DateTime.now();
                                if (now
                                        .difference(_lastTapTime)
                                        .inMilliseconds <
                                    200) {
                                  return;
                                }
                                _lastTapTime = now;
                                setState(() {
                                  if (scrollLimitCount > 10) {
                                    scrollLimitCount -= 10;
                                  } else {
                                    scrollLimitCount = 10;
                                  }
                                });
                              },
                              onIncrement: () {
                                final now = DateTime.now();
                                if (now
                                        .difference(_lastTapTime)
                                        .inMilliseconds <
                                    200) {
                                  return;
                                }
                                _lastTapTime = now;
                                setState(() {
                                  scrollLimitCount += 10;
                                });
                              },
                            )
                          else
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _buildLabeledValuePicker(
                                  label: 'hrs',
                                  value: timeLimitHours,
                                  onDecrement: () {
                                    final now = DateTime.now();
                                    if (now
                                            .difference(_lastTapTime)
                                            .inMilliseconds <
                                        200) {
                                      return;
                                    }
                                    _lastTapTime = now;
                                    setState(() {
                                      if (timeLimitHours > 0) timeLimitHours--;
                                    });
                                  },
                                  onIncrement: () {
                                    final now = DateTime.now();
                                    if (now
                                            .difference(_lastTapTime)
                                            .inMilliseconds <
                                        200) {
                                      return;
                                    }
                                    _lastTapTime = now;
                                    setState(() {
                                      if (timeLimitHours < 23) timeLimitHours++;
                                    });
                                  },
                                ),
                                const Padding(
                                  padding: EdgeInsets.symmetric(horizontal: 6),
                                  child: Text(
                                    ':',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.black,
                                    ),
                                  ),
                                ),
                                _buildLabeledValuePicker(
                                  label: 'min',
                                  value: timeLimitMinutes,
                                  onDecrement: () {
                                    final now = DateTime.now();
                                    if (now
                                            .difference(_lastTapTime)
                                            .inMilliseconds <
                                        200) {
                                      return;
                                    }
                                    _lastTapTime = now;
                                    setState(() {
                                      if (timeLimitMinutes > 0) {
                                        timeLimitMinutes--;
                                      }
                                    });
                                  },
                                  onIncrement: () {
                                    final now = DateTime.now();
                                    if (now
                                            .difference(_lastTapTime)
                                            .inMilliseconds <
                                        200) {
                                      return;
                                    }
                                    _lastTapTime = now;
                                    setState(() {
                                      if (timeLimitMinutes < 59) {
                                        timeLimitMinutes++;
                                      }
                                    });
                                  },
                                ),
                              ],
                            ),
                        ],
                      ),
                    ] else ...[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Time Limit',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: Color(0xFF263A96),
                            ),
                          ),
                          Row(
                            children: [
                              _buildLabeledValuePicker(
                                label: 'hrs',
                                value: timeLimitHours,
                                onDecrement: () {
                                  final now = DateTime.now();
                                  if (now
                                          .difference(_lastTapTime)
                                          .inMilliseconds <
                                      200) {
                                    return;
                                  }
                                  _lastTapTime = now;
                                  setState(() {
                                    if (timeLimitHours > 0) timeLimitHours--;
                                  });
                                },
                                onIncrement: () {
                                  final now = DateTime.now();
                                  if (now
                                          .difference(_lastTapTime)
                                          .inMilliseconds <
                                      200) {
                                    return;
                                  }
                                  _lastTapTime = now;
                                  setState(() {
                                    if (timeLimitHours < 23) timeLimitHours++;
                                  });
                                },
                              ),
                              const Padding(
                                padding: EdgeInsets.symmetric(horizontal: 6),
                                child: Text(
                                  ':',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.black,
                                  ),
                                ),
                              ),
                              _buildLabeledValuePicker(
                                label: 'min',
                                value: timeLimitMinutes,
                                onDecrement: () {
                                  final now = DateTime.now();
                                  if (now
                                          .difference(_lastTapTime)
                                          .inMilliseconds <
                                      200) {
                                    return;
                                  }
                                  _lastTapTime = now;
                                  setState(() {
                                    if (timeLimitMinutes > 0) {
                                      timeLimitMinutes--;
                                    }
                                  });
                                },
                                onIncrement: () {
                                  final now = DateTime.now();
                                  if (now
                                          .difference(_lastTapTime)
                                          .inMilliseconds <
                                      200) {
                                    return;
                                  }
                                  _lastTapTime = now;
                                  setState(() {
                                    if (timeLimitMinutes < 59) {
                                      timeLimitMinutes++;
                                    }
                                  });
                                },
                              ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // Reset and Set Buttons
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        setState(() {
                          scrollLimitCount = 20;
                          timeLimitHours = 0;
                          timeLimitMinutes = 0;
                          lockTimeIndex = 1;
                          selectedApps.clear();
                          editingScrollLimit = true;
                        });
                      },
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(
                          color: Color(0xFFE84C4F),
                          width: 2,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      child: const Text(
                        'Reset',
                        style: TextStyle(
                          color: Color(0xFFE84C4F),
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: _saveLimits,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFE84C4F),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      child: const Text(
                        'Set',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionContainer({required Widget child}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey[300] ?? Colors.grey, width: 1),
      ),
      child: child,
    );
  }

  /// A number picker with horizontal arrows around the numeric value.
  Widget _buildHorizontalValuePicker({
    required int value,
    required VoidCallback onIncrement,
    required VoidCallback onDecrement,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildArrowButton(icon: Icons.arrow_left, onTap: onDecrement),
        const SizedBox(width: 4),
        Text(
          value.toString(),
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.bold,
            color: Colors.black,
          ),
        ),
        const SizedBox(width: 4),
        _buildArrowButton(icon: Icons.arrow_right, onTap: onIncrement),
      ],
    );
  }

  Widget _buildArrowButton({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: Colors.grey[300] ?? Colors.grey, width: 1),
        ),
        child: Icon(icon, size: 16, color: const Color(0xFF263A96)),
      ),
    );
  }

  /// Horizontal selector that wraps a label with arrows for toggling.
  Widget _buildHorizontalSelector({
    required String label,
    required VoidCallback onLeft,
    required VoidCallback onRight,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildArrowButton(icon: Icons.arrow_left, onTap: onLeft),
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.bold,
            color: Color(0xFF263A96),
          ),
        ),
        const SizedBox(width: 4),
        _buildArrowButton(icon: Icons.arrow_right, onTap: onRight),
      ],
    );
  }

  void _toggleLimitType() {
    setState(() {
      editingScrollLimit = !editingScrollLimit;
    });
  }

  /// Horizontal picker with top label (e.g. "hrs" or "min").
  Widget _buildLabeledValuePicker({
    required String label,
    required int value,
    required VoidCallback onIncrement,
    required VoidCallback onDecrement,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w500,
            color: Color(0xFF263A96),
          ),
        ),
        const SizedBox(height: 4),
        _buildHorizontalValuePicker(
          value: value,
          onIncrement: onIncrement,
          onDecrement: onDecrement,
        ),
      ],
    );
  }

  void _saveLimits() {
    if (selectedApps.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select at least one app'),
          duration: Duration(seconds: 2),
        ),
      );
      return;
    }

    final hasScrollable = _hasScrollableAppSelected();

    // Validate time limit for non-scrollable apps OR when editing time limit
    if (!hasScrollable || !editingScrollLimit) {
      if (timeLimitHours == 0 && timeLimitMinutes == 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Please set a time limit greater than 0'),
            backgroundColor: Colors.red,
            duration: Duration(seconds: 2),
          ),
        );
        return;
      }
    }

    // Check if any selected app already has a limit
    final provider = context.read<AppStateProvider>();
    for (final app in selectedApps) {
      final packageName = app['packageName'] ?? '';
      if (provider.isAppAlreadyLimited(packageName)) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${app['name'] ?? 'App'} already has a limit set!'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 2),
          ),
        );
        return;
      }
    }

    final effectiveScrollLimit = hasScrollable
        ? (editingScrollLimit ? scrollLimitCount : 0)
        : 0;

    final effectiveHours = (!hasScrollable || !editingScrollLimit)
        ? timeLimitHours
        : 0;
    final effectiveMinutes = (!hasScrollable || !editingScrollLimit)
        ? timeLimitMinutes
        : 0;

    // Create AppLimit and save to provider
    final appLimit = AppLimit(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      apps: selectedApps,
      lockTime: lockTimes[lockTimeIndex],
      scrollLimit: effectiveScrollLimit,
      timeLimitHours: effectiveHours,
      timeLimitMinutes: effectiveMinutes,
      hasScrollableApp: hasScrollable,
    );

    provider.addAppLimit(appLimit).then((success) {
      if (!mounted) return;
      if (success) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('App limit saved successfully!'),
            duration: Duration(seconds: 1),
          ),
        );
        Navigator.pop(context);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('This app already has a limit set!'),
            backgroundColor: Colors.red,
            duration: Duration(seconds: 2),
          ),
        );
      }
    });
  }
}
