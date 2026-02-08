import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:reel_tracker/providers/app_state_provider.dart';
import '../services/method_channel_service.dart';
import 'home_screen.dart';

class Permissionpage extends StatefulWidget {
  const Permissionpage({super.key});

  @override
  State<Permissionpage> createState() => _PermissionpageState();
}

class _PermissionpageState extends State<Permissionpage>
    with WidgetsBindingObserver {
  final MethodChannelService _methodChannelService = MethodChannelService();
  bool _accessibilityEnabled = false;
  bool _overlayEnabled = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkPermissions();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // Add a small delay to ensure settings fully close before checking
      Future.delayed(const Duration(milliseconds: 500), () {
        if (mounted) {
          _checkPermissions();
        }
      });
    }
  }

  Future<void> _checkPermissions() async {
    final accessibilityEnabled = await _methodChannelService
        .isAccessibilityServiceEnabled();
    final overlayEnabled = await _methodChannelService.hasOverlayPermission();
    setState(() {
      _accessibilityEnabled = accessibilityEnabled;
      _overlayEnabled = overlayEnabled;
    });

    // Auto-navigate to home when both permissions are granted
    if (accessibilityEnabled && overlayEnabled && mounted) {
      context.read<AppStateProvider>().markOnboardingComplete();
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => const HomeScreen()),
      );
    }
  }

  void _onGetStarted() {
    if (_accessibilityEnabled && _overlayEnabled) {
      context.read<AppStateProvider>().markOnboardingComplete();
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => const HomeScreen()),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Please enable all permissions to continue',
            style: TextStyle(color: Colors.white),
          ),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final shortestSide = size.shortestSide;

    // Responsive values
    final titleFontSize = shortestSide * 0.075;
    final descFontSize = shortestSide * 0.048;
    final buttonFontSize = shortestSide * 0.045;
    final horizontalPadding = size.width * 0.05;

    return Scaffold(
      backgroundColor: const Color(0xff263A96),
      body: Stack(
        children: [
          // Background SVG
          Positioned(
            bottom: size.height * 0.4,
            left: size.width * 0.2,
            child: SvgPicture.asset(
              'assets/BG.svg',
              fit: BoxFit.contain,
              width: size.width * 1.9,
            ),
          ),
          // Main content
          Column(
            children: [
              // Illustration area
              Expanded(
                flex: 55,
                child: SafeArea(
                  bottom: false,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: horizontalPadding,
                        ),
                        child: SvgPicture.asset(
                          'assets/OBJECTS (2).svg',
                          width: size.width * 0.85,
                          fit: BoxFit.contain,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              // Bottom card
              Expanded(
                flex: 45,
                child: Container(
                  width: double.infinity,
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.only(
                      topLeft: Radius.circular(24),
                      topRight: Radius.circular(24),
                    ),
                  ),
                  child: SafeArea(
                    top: false,
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: horizontalPadding,
                      ),
                      child: Column(
                        children: [
                          SizedBox(height: size.height * 0.025),
                          // Title
                          Text(
                            "Why it’s needed",
                            style: GoogleFonts.roboto(
                              color: const Color(0xff2D0C57),
                              fontSize: titleFontSize,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          SizedBox(height: size.height * 0.015),
                          // Description
                          Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: horizontalPadding * 0.5,
                            ),
                            child: Text(
                              "To count reels and shorts, the app needs to detect scroll actions inside Instagram and YouTube.",
                              style: GoogleFonts.roboto(
                                color: const Color(0xff9586A8),
                                fontSize: descFontSize,
                                fontWeight: FontWeight.w500,
                                height: 1.4,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ),
                          SizedBox(height: size.height * 0.03),
                          // Accessibility permission toggle
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                "Accessibility Permission",
                                style: GoogleFonts.roboto(
                                  color: const Color(0xff2D0C57),
                                  fontSize: descFontSize,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              Switch(
                                value: _accessibilityEnabled,
                                onChanged: (bool value) {
                                  _methodChannelService
                                      .openAccessibilitySettings();
                                },
                                activeTrackColor: const Color(0xff263A96),
                              ),
                            ],
                          ),
                          // Overlay permission toggle
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                "Overlay Permission",
                                style: GoogleFonts.roboto(
                                  color: const Color(0xff2D0C57),
                                  fontSize: descFontSize,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              Switch(
                                value: _overlayEnabled,
                                onChanged: (bool value) {
                                  _methodChannelService.openOverlaySettings();
                                },
                                activeTrackColor: const Color(0xff263A96),
                              ),
                            ],
                          ),
                          const Spacer(),
                          // Page indicators

                          // Get Started button
                          Padding(
                            padding: EdgeInsets.only(
                              bottom: size.height * 0.025,
                              left: horizontalPadding,
                              right: horizontalPadding,
                            ),
                            child: SizedBox(
                              width: double.infinity,
                              height: size.height * 0.065,
                              child: ElevatedButton(
                                onPressed: _onGetStarted,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xff263A96),
                                  foregroundColor: Colors.white,
                                  elevation: 2,
                                  shadowColor: const Color(
                                    0xff263A96,
                                  ).withAlpha(102),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                child: Text(
                                  "GET STARTED",
                                  style: GoogleFonts.roboto(
                                    color: Colors.white,
                                    fontSize: buttonFontSize,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 1,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
