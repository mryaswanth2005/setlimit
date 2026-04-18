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

  // ===== Performance Optimizations: Static/Const Decorations =====
  static const _primaryColor = Color(0xFF263A96);
  static const _accentColor = Color(0xFFE84C4F);
  static const _borderGrey = Color(0xFFD0D0D0);
  static const _textStyle13 = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w500,
    color: _primaryColor,
  );
  static const _textStyle13Bold = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.bold,
    color: Colors.black,
  );
  static const _textStyle10 = TextStyle(
    fontSize: 10,
    fontWeight: FontWeight.w500,
    color: _primaryColor,
  );
  static const _colonStyle = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.bold,
    color: Colors.black,
  );
  static const _buttonTextStyle = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.bold,
  );
  static const _resetButtonBorder = BorderSide(color: _accentColor, width: 2);

  static final _arrowButtonDecoration = BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.circular(4),
    border: Border.all(color: _borderGrey, width: 1),
  );

  static final _sectionContainerDecoration = BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.circular(8),
    border: Border.all(color: _borderGrey, width: 1),
  );

  static final _containerBoxShadow = [
    BoxShadow(
      color: Colors.black.withValues(alpha: 0.05),
      blurRadius: 8,
      spreadRadius: 2,
      offset: const Offset(0, -2),
    ),
  ];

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
    // Return true for all apps so users can set scroll limits for any application.
    // The accessibility service will detect scrolls if the app supports them.
    return selectedApps.isNotEmpty;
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
    final appSelected = selectedApps.isNotEmpty;

    return SingleChildScrollView(
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(20),
            topRight: Radius.circular(20),
          ),
          boxShadow: _containerBoxShadow,
        ),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Choose App Section
              RepaintBoundary(
                child: ElevatedButton(
                  onPressed: _openAppSelector,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: appSelected ? _primaryColor : Colors.white,
                    foregroundColor: appSelected ? Colors.white : _primaryColor,
                    side: BorderSide(
                      color: appSelected ? _primaryColor : _borderGrey,
                      width: 1,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    padding: const EdgeInsets.symmetric(
                      vertical: 12,
                      horizontal: 16,
                    ),
                    elevation: 0,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Expanded(
                        child: Text(
                          'Choose the App for Set Limit',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      Icon(
                        appSelected
                            ? Icons.check_box
                            : Icons.check_box_outline_blank,
                        size: 18,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Set Lock Time
              _buildSectionContainer(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Set Lock Time', style: _textStyle13),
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
                        Text(lockTimes[lockTimeIndex], style: _textStyle13Bold),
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
                      const Text('Set Time Limit', style: _textStyle13),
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
                            child: Text(':', style: _colonStyle),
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
                                  child: Text(':', style: _colonStyle),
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
                                        timeLimitMinutes =
                                            (timeLimitMinutes - 10).clamp(
                                              0,
                                              59,
                                            );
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
                                      timeLimitMinutes = (timeLimitMinutes + 10)
                                          .clamp(0, 59);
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
                          const Text('Time Limit', style: _textStyle13),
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
                                child: Text(':', style: _colonStyle),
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
                                      timeLimitMinutes = (timeLimitMinutes - 10)
                                          .clamp(0, 59);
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
                                    timeLimitMinutes = (timeLimitMinutes + 10)
                                        .clamp(0, 59);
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
                        side: _resetButtonBorder,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      child: const Text(
                        'Reset',
                        style: TextStyle(
                          color: _accentColor,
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
                        backgroundColor: _accentColor,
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
      decoration: _sectionContainerDecoration,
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
        Text(value.toString(), style: _textStyle13Bold),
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
        decoration: _arrowButtonDecoration,
        child: Icon(icon, size: 16, color: _primaryColor),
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
            color: _primaryColor,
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
        Text(label, style: _textStyle10),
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
