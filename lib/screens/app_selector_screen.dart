import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:reel_tracker/services/method_channel_service.dart';

/// Widget that lazily loads an app icon by package name
class _AppIconWidget extends StatefulWidget {
  final String packageName;

  const _AppIconWidget({required this.packageName});

  @override
  State<_AppIconWidget> createState() => _AppIconWidgetState();
}

class _AppIconWidgetState extends State<_AppIconWidget> {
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
    if (!_loaded) {
      return const SizedBox(
        width: 44,
        height: 44,
        child: Center(
          child: SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: Color(0xFF263A96),
            ),
          ),
        ),
      );
    }

    if (_iconBytes == null) {
      return const Icon(Icons.android, color: Color(0xFF263A96), size: 28);
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: Image.memory(
        _iconBytes!,
        width: 44,
        height: 44,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) {
          return const Icon(Icons.android, color: Color(0xFF263A96), size: 28);
        },
      ),
    );
  }
}

class AppSelectorScreen extends StatefulWidget {
  final List<Map<String, String>> alreadySelected;
  final Set<String> scrollableAppPackages;
  final Set<String> alreadyLimitedPackages;

  const AppSelectorScreen({
    super.key,
    required this.alreadySelected,
    required this.scrollableAppPackages,
    this.alreadyLimitedPackages = const {},
  });

  @override
  State<AppSelectorScreen> createState() => _AppSelectorScreenState();
}

class _AppSelectorScreenState extends State<AppSelectorScreen> {
  List<Map<String, dynamic>> installedApps = [];
  late List<Map<String, String>> selectedApps;
  bool isLoading = true;
  String searchQuery = '';
  String? errorMessage;

  @override
  void initState() {
    super.initState();
    selectedApps = List<Map<String, String>>.from(widget.alreadySelected);
    _loadInstalledApps();
  }

  bool _isSelected(String packageName) {
    return selectedApps.any((app) => app['packageName'] == packageName);
  }

  // Updated _toggleApp method to enforce single selection
  void _toggleApp(String appName, String packageName) {
    setState(() {
      if (_isSelected(packageName)) {
        selectedApps.removeWhere(
          (app) => app['packageName'] == packageName,
        ); // Deselect app
      } else {
        selectedApps.clear(); // Ensure only one app is selected at a time
        selectedApps.add({
          'name': appName,
          'packageName': packageName,
        }); // Select app
      }
    });
  }

  Future<void> _loadInstalledApps() async {
    setState(() {
      isLoading = true;
      errorMessage = null;
    });

    try {
      debugPrint('AppSelectorScreen: Calling getInstalledApps...');
      final apps = await MethodChannelService().getInstalledApps();
      debugPrint('AppSelectorScreen: Got ${apps.length} apps');

      if (mounted) {
        setState(() {
          installedApps = apps;
          isLoading = false;
          if (apps.isEmpty) {
            errorMessage =
                'No apps found. Make sure QUERY_ALL_PACKAGES permission is granted.';
          }
        });
      }
    } catch (e) {
      debugPrint('AppSelectorScreen: Error loading apps: $e');
      if (mounted) {
        setState(() {
          installedApps = [];
          isLoading = false;
          errorMessage = 'Failed to load apps: $e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Ensure the app list excludes already selected apps and already limited apps
    final filteredApps = searchQuery.isEmpty
        ? installedApps
              .where(
                (app) =>
                    !selectedApps.any(
                      (selected) =>
                          selected['packageName'] == app['packageName'],
                    ) &&
                    !widget.alreadyLimitedPackages.contains(app['packageName']),
              )
              .toList()
        : installedApps
              .where(
                (app) =>
                    (app['name'] ?? '').toString().toLowerCase().contains(
                      searchQuery.toLowerCase(),
                    ) &&
                    !selectedApps.any(
                      (selected) =>
                          selected['packageName'] == app['packageName'],
                    ) &&
                    !widget.alreadyLimitedPackages.contains(app['packageName']),
              )
              .toList();

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: const Color(0xFF263A96),
        foregroundColor: Colors.white,
        title: Text(
          'Select Apps (${installedApps.length})',
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context, widget.alreadySelected),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context, selectedApps);
            },
            child: const Text(
              'Done',
              style: TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          // Search bar
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              decoration: InputDecoration(
                hintText: 'Search apps...',
                prefixIcon: const Icon(Icons.search, size: 22),
                isDense: true,
                filled: true,
                fillColor: Colors.grey[100],
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
              onChanged: (value) {
                setState(() {
                  searchQuery = value;
                });
              },
            ),
          ),

          // Selected count
          if (selectedApps.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Row(
                children: [
                  Text(
                    '${selectedApps.length} app${selectedApps.length > 1 ? 's' : ''} selected',
                    style: const TextStyle(
                      fontSize: 13,
                      color: Color(0xFF263A96),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Spacer(),
                  GestureDetector(
                    onTap: () {
                      setState(() {
                        selectedApps.clear();
                      });
                    },
                    child: const Text(
                      'Clear all',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.red,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),

          const Divider(height: 1),

          // App list
          Expanded(
            child: isLoading
                ? const Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        CircularProgressIndicator(color: Color(0xFF263A96)),
                        SizedBox(height: 16),
                        Text(
                          'Loading installed apps...',
                          style: TextStyle(fontSize: 14, color: Colors.grey),
                        ),
                      ],
                    ),
                  )
                : errorMessage != null && filteredApps.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.error_outline,
                            size: 48,
                            color: Colors.grey,
                          ),
                          const SizedBox(height: 16),
                          Text(
                            errorMessage!,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 14,
                              color: Colors.grey,
                            ),
                          ),
                          const SizedBox(height: 16),
                          ElevatedButton.icon(
                            onPressed: _loadInstalledApps,
                            icon: const Icon(Icons.refresh),
                            label: const Text('Retry'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF263A96),
                              foregroundColor: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                : filteredApps.isEmpty
                ? Center(
                    child: Text(
                      searchQuery.isNotEmpty
                          ? 'No apps matching "$searchQuery"'
                          : 'No apps found',
                      style: const TextStyle(fontSize: 14, color: Colors.grey),
                    ),
                  )
                : ListView.separated(
                    itemCount: filteredApps.length,
                    separatorBuilder: (context, index) =>
                        const Divider(height: 1, indent: 68),
                    itemBuilder: (context, index) {
                      final app = filteredApps[index];
                      final appName = app['name'] ?? 'Unknown';
                      final packageName = app['packageName'] ?? '';
                      final isSelected = _isSelected(packageName);
                      final isScrollable = widget.scrollableAppPackages
                          .contains(packageName);

                      return ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 4,
                        ),
                        leading: Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: Colors.grey[100],
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: _AppIconWidget(packageName: packageName),
                        ),
                        title: Text(
                          appName,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w500,
                            color: isSelected
                                ? Colors.blue
                                : Colors
                                      .grey, // Blue if selected, grey otherwise
                          ),
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              packageName,
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.grey[500],
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            if (isScrollable)
                              const Text(
                                'Scrollable app',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Color(0xFF263A96),
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                          ],
                        ),
                        trailing: Checkbox(
                          value: isSelected,
                          activeColor: Colors.blue,
                          checkColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(4),
                          ),
                          onChanged: (value) {
                            if (value == true && !isSelected) {
                              _toggleApp(appName, packageName);
                            } else if (value == false && isSelected) {
                              _toggleApp(appName, packageName);
                            }
                          },
                        ),
                        onTap: () {
                          _toggleApp(appName, packageName);
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
