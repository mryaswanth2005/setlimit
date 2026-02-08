import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:reel_tracker/providers/app_state_provider.dart';
import 'package:table_calendar/table_calendar.dart';
import 'package:reel_tracker/services/usage_history_service.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  DateTime _focusedDay = DateTime.now();
  DateTime? _selectedDay;

  // Move these variables to the state class to persist their values across rebuilds
  List<String> platforms = ['Instagram', 'YouTube'];
  int currentIndex = 0;
  int scrollingLimit = 0; // Set default value to 0
  final TextEditingController _scrollingLimitController =
      TextEditingController(); // Initialize the controller immediately

  // Track changes per platform per day (max 2 per day)
  List<DateTime> instagramChanges = [];
  List<DateTime> youtubeChanges = [];

  static const String _instagramChangesKey = 'instagram_changes';
  static const String _youtubeChangesKey = 'youtube_changes';

  Future<void> _loadChanges() async {
    final prefs = await SharedPreferences.getInstance();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    // Load Instagram changes
    final instagramList = prefs.getStringList(_instagramChangesKey) ?? [];
    instagramChanges = instagramList
        .map((s) => DateTime.tryParse(s))
        .where((d) => d != null)
        .cast<DateTime>()
        .where((d) => DateTime(d.year, d.month, d.day).isAtSameMomentAs(today))
        .toList();

    // Load YouTube changes
    final youtubeList = prefs.getStringList(_youtubeChangesKey) ?? [];
    youtubeChanges = youtubeList
        .map((s) => DateTime.tryParse(s))
        .where((d) => d != null)
        .cast<DateTime>()
        .where((d) => DateTime(d.year, d.month, d.day).isAtSameMomentAs(today))
        .toList();

    setState(() {});
  }

  Future<void> _saveChanges() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      _instagramChangesKey,
      instagramChanges.map((d) => d.toIso8601String()).toList(),
    );
    await prefs.setStringList(
      _youtubeChangesKey,
      youtubeChanges.map((d) => d.toIso8601String()).toList(),
    );
  }

  bool _canMakeChange(List<DateTime> changes) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final todayChanges = changes.where((change) {
      final changeDate = DateTime(change.year, change.month, change.day);
      return changeDate.isAtSameMomentAs(today);
    }).toList();
    return todayChanges.length < 2;
  }

  void _recordChange(List<DateTime> changes) {
    changes.add(DateTime.now());
    _saveChanges();
  }

  /// Check if a day should show fire (user exceeded their limit)
  Future<bool> _shouldShowFire(DateTime date) async {
    final usageService = UsageHistoryService();
    final usage = await usageService.getUsageForDate(date);

    if (usage == null) return false;

    // Show fire if either Instagram or YouTube limit was exceeded (went over)
    final instagramExceeded =
        usage.instagramLimit > 0 && usage.instagramCount > usage.instagramLimit;
    final youtubeExceeded =
        usage.youtubeLimit > 0 && usage.youtubeCount > usage.youtubeLimit;

    return instagramExceeded || youtubeExceeded;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scrollingLimitController.text = scrollingLimit
        .toString(); // Set the default value
    // Load saved changes
    _loadChanges();
    // Initialize provider when screen loads
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<AppStateProvider>().initialize();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    // Refresh counts when app resumes from background
    if (state == AppLifecycleState.resumed) {
      context.read<AppStateProvider>().refreshCounters();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _scrollingLimitController
        .dispose(); // Dispose of the controller to free resources
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text(
          'Setlimit',
          style: TextStyle(
            letterSpacing: 3,
            color: Color(0xFF263A96),
            fontWeight: FontWeight.bold,
            fontSize: 24,
          ),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        automaticallyImplyLeading: false,
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            // Updated Calendar with streaks and custom decorations
            // Wrap the calendar in a container with border and shadow
            Container(
              margin: const EdgeInsets.all(16),
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.grey.withAlpha(51),
                    blurRadius: 10,
                    offset: const Offset(0, 5),
                  ),
                ],
                border: Border.all(color: Colors.grey.withAlpha(26), width: 1),
              ),
              child: TableCalendar(
                firstDay: DateTime.utc(2020, 1, 1),
                lastDay: DateTime.utc(2030, 12, 31),
                focusedDay: _focusedDay,
                selectedDayPredicate: (day) => isSameDay(_selectedDay, day),
                onDaySelected: (selectedDay, focusedDay) {
                  setState(() {
                    _selectedDay = selectedDay;
                    _focusedDay = focusedDay;
                  });
                },
                calendarStyle: CalendarStyle(
                  todayDecoration: BoxDecoration(
                    color: Colors.orange,
                    shape: BoxShape.circle,
                  ),
                  selectedDecoration: BoxDecoration(
                    color: Colors.red,
                    shape: BoxShape.circle,
                  ),
                  markerDecoration: BoxDecoration(
                    color: Colors.red,
                    shape: BoxShape.circle,
                  ),
                  defaultDecoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.grey, width: 0.3),
                  ),
                  weekendDecoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.grey, width: 0.3),
                  ),
                  defaultTextStyle: const TextStyle(
                    color: Colors.grey, // Changed number color to grey
                    fontWeight: FontWeight.bold,
                  ),
                  weekendTextStyle: const TextStyle(
                    color: Colors.grey, // Changed weekend number color to grey
                    fontWeight: FontWeight.bold,
                  ),
                ),
                headerStyle: const HeaderStyle(
                  formatButtonVisible: false,
                  titleCentered: true,
                  titleTextStyle: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF263A96),
                  ),
                  leftChevronIcon: Icon(
                    Icons.chevron_left,
                    color: Color(0xFF263A96),
                  ),
                  rightChevronIcon: Icon(
                    Icons.chevron_right,
                    color: Color(0xFF263A96),
                  ),
                ),
                calendarBuilders: CalendarBuilders(
                  markerBuilder: (context, date, events) {
                    return FutureBuilder<bool>(
                      future: _shouldShowFire(date),
                      builder: (context, snapshot) {
                        // Only show fire if the check returned true
                        if (snapshot.hasData && snapshot.data == true) {
                          return Container(
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFCE51),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            margin: const EdgeInsets.symmetric(horizontal: 4),
                            child: const Center(
                              child: Icon(
                                Icons.local_fire_department,
                                color: Colors.orange,
                              ),
                            ),
                          );
                        }
                        return SizedBox.shrink();
                      },
                    );
                  },
                ),
                daysOfWeekStyle: const DaysOfWeekStyle(
                  weekdayStyle: TextStyle(fontSize: 14, color: Colors.black),
                  weekendStyle: TextStyle(fontSize: 14, color: Colors.black),
                ),
                daysOfWeekHeight: 40, // Adds space under the days of the week
              ),
            ),

            const SizedBox(height: 20),

            // Instagram Card
            Consumer<AppStateProvider>(
              builder: (context, appState, _) {
                return _buildLimitCard(
                  'Instagram',
                  appState.instagramCounter.currentCount,
                  appState.instagramCounter.dailyLimit,
                  appState.instagramCounter.isLocked,
                );
              },
            ),

            const SizedBox(height: 20),

            // YouTube Card
            Consumer<AppStateProvider>(
              builder: (context, appState, _) {
                return _buildLimitCard(
                  'YouTube',
                  appState.youtubeCounter.currentCount,
                  appState.youtubeCounter.dailyLimit,
                  appState.youtubeCounter.isLocked,
                );
              },
            ),

            const SizedBox(height: 20),

            // Set Scrolling Limit
            _buildScrollingLimitSetter(),
          ],
        ),
      ),
    );
  }

  Widget _buildLimitCard(
    String platform,
    int currentCount,
    int limit,
    bool isLocked,
  ) {
    Color getProgressColor(double percentage) {
      if (percentage >= 0.8) {
        return Colors.red;
      } else if (percentage >= 0.6) {
        return Colors.orange;
      } else {
        return Colors.green;
      }
    }

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: 20,
      ), // Add margin to the left and right
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey.withAlpha(26), width: 1),
          boxShadow: [
            BoxShadow(
              color: Colors.grey.withAlpha(51),
              blurRadius: 10,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  platform,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: isLocked ? Colors.red : Colors.black,
                  ),
                ),
                Text(
                  isLocked ? 'Locked' : 'Active',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: isLocked ? Colors.red : Colors.green,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const Text(
              'today limit',
              style: TextStyle(fontSize: 14, color: Colors.grey),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Container(
                    height: 10,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade200,
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: FractionallySizedBox(
                      alignment: Alignment.centerLeft,
                      widthFactor: limit > 0
                          ? (currentCount / limit).clamp(0.0, 1.0)
                          : 0,
                      child: Container(
                        decoration: BoxDecoration(
                          color: getProgressColor(
                            limit > 0
                                ? (currentCount / limit).clamp(0.0, 1.0)
                                : 0,
                          ),
                          borderRadius: BorderRadius.circular(5),
                          border: Border.all(color: Colors.black, width: 1),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 80,
                  child: Text(
                    '$currentCount/$limit',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: Colors.black,
                    ),
                    textAlign: TextAlign.right,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildScrollingLimitSetter() {
    final List<DateTime> currentChanges = currentIndex == 0
        ? instagramChanges
        : youtubeChanges;
    final bool canMakeChange = _canMakeChange(currentChanges);
    final int changesLeft =
        2 -
        currentChanges.where((change) {
          final changeDate = DateTime(change.year, change.month, change.day);
          final today = DateTime.now();
          final todayDate = DateTime(today.year, today.month, today.day);
          return changeDate.isAtSameMomentAs(todayDate);
        }).length;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.withAlpha(26), width: 1),
              boxShadow: [
                BoxShadow(
                  color: Colors.grey.withAlpha(51),
                  blurRadius: 10,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Set Scrolling limit',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.black,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: canMakeChange
                            ? Colors.green.shade50
                            : Colors.red.shade50,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: canMakeChange ? Colors.green : Colors.red,
                          width: 1,
                        ),
                      ),
                      child: Text(
                        'Changes left: $changesLeft/2',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: canMakeChange ? Colors.green : Colors.red,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(
                                  Icons.arrow_left,
                                  color: Color(0xff09244B),
                                ),
                                onPressed: () {
                                  setState(() {
                                    currentIndex =
                                        (currentIndex - 1 + platforms.length) %
                                        platforms.length;
                                  });
                                },
                              ),
                              Flexible(
                                child: Text(
                                  platforms[currentIndex],
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.black38,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              IconButton(
                                icon: const Icon(
                                  Icons.arrow_right,
                                  color: Color(0xff09244B),
                                ),
                                onPressed: () {
                                  setState(() {
                                    currentIndex =
                                        (currentIndex + 1) % platforms.length;
                                  });
                                },
                              ),
                            ],
                          ),
                        ),
                        SizedBox(
                          width: 130,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              SizedBox(
                                width: 36,
                                child: IconButton(
                                  padding: const EdgeInsets.all(0),
                                  icon: const Icon(
                                    Icons.remove_circle_outline,
                                    color: Color(0xff09244B),
                                    size: 24,
                                  ),
                                  onPressed: () {
                                    setState(() {
                                      if (scrollingLimit > 0) {
                                        scrollingLimit--;
                                        _scrollingLimitController.text =
                                            scrollingLimit.toString();
                                      }
                                    });
                                  },
                                ),
                              ),
                              SizedBox(
                                width: 50,
                                child: TextField(
                                  textAlign: TextAlign.center,
                                  keyboardType: TextInputType.number,
                                  decoration: const InputDecoration(
                                    border: InputBorder.none,
                                    contentPadding: EdgeInsets.symmetric(
                                      vertical: 8,
                                    ),
                                  ),
                                  controller: _scrollingLimitController,
                                  onChanged: (value) {
                                    setState(() {
                                      int? parsed = int.tryParse(value);
                                      if (parsed != null) {
                                        scrollingLimit = parsed.clamp(0, 1440);
                                        _scrollingLimitController.text =
                                            scrollingLimit.toString();
                                      }
                                    });
                                  },
                                ),
                              ),
                              SizedBox(
                                width: 36,
                                child: IconButton(
                                  padding: const EdgeInsets.all(0),
                                  icon: const Icon(
                                    Icons.add_circle_outline,
                                    color: Color(0xff09244B),
                                    size: 24,
                                  ),
                                  onPressed: () {
                                    setState(() {
                                      if (scrollingLimit < 1440) {
                                        scrollingLimit++;
                                        _scrollingLimitController.text =
                                            scrollingLimit.toString();
                                      }
                                    });
                                  },
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    OutlinedButton(
                      onPressed: () {
                        // Reset only the input field value to 0
                        setState(() {
                          scrollingLimit = 0;
                          _scrollingLimitController.text = '0';
                        });
                      },
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: Colors.red, width: 2),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        padding: const EdgeInsets.symmetric(
                          vertical: 12,
                          horizontal: 44,
                        ),
                      ),
                      child: const Text(
                        'Reset',
                        style: TextStyle(
                          color: Colors.red,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    ElevatedButton(
                      onPressed: !canMakeChange
                          ? null
                          : () async {
                              if (_canMakeChange(currentChanges)) {
                                if (currentIndex == 0) {
                                  await context
                                      .read<AppStateProvider>()
                                      .setLimit('instagram', scrollingLimit);
                                  _recordChange(instagramChanges);
                                } else {
                                  await context
                                      .read<AppStateProvider>()
                                      .setLimit('youtube', scrollingLimit);
                                  _recordChange(youtubeChanges);
                                }
                                setState(() {});
                              }
                            },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.red,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        padding: const EdgeInsets.symmetric(
                          vertical: 12,
                          horizontal: 44,
                        ),
                      ),
                      child: const Text(
                        'Set',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
      ],
    );
  }
}
