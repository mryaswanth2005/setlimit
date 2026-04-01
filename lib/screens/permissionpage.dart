import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:reel_tracker/providers/app_state_provider.dart';
import '../services/method_channel_service.dart';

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
  bool _returningFromSettings = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkPermissions(autoNavigate: false);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _returningFromSettings) {
      _returningFromSettings = false;
      // Delay to ensure the OS settings screen fully closes and the permission
      // is registered before we query it (accessibility can take a moment)
      Future.delayed(const Duration(milliseconds: 800), () {
        if (mounted) {
          _checkPermissions(autoNavigate: true);
        }
      });
    }
  }

  Future<void> _checkPermissions({bool autoNavigate = false}) async {
    final provider = context.read<AppStateProvider>();
    await provider.checkPermissions();
    if (!mounted) return;

    setState(() {
      _accessibilityEnabled = provider.isAccessibilityEnabled;
      _overlayEnabled = provider.hasOverlayPermission;
    });

    // Only auto-navigate when explicitly returning from settings
    if (autoNavigate && _accessibilityEnabled && _overlayEnabled && mounted) {
      await provider.markOnboardingComplete();
      if (mounted) {
        Navigator.pushNamedAndRemoveUntil(context, '/home', (route) => false);
      }
    }
  }

  Future<void> _showAccessibilityDisclosure() async {
    final bool? result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text("Accessibility Service Required"),
          content: const Text(
            "To count reels and shorts accurately, Set Limit needs the Accessibility Service permission "
            "to detect scroll actions inside supported apps like Instagram and YouTube.\n\n"
            "By clicking 'Accept', you agree to grant this permission so we can track and limit your short-form video consumption.\n"
            "We do not collect or share any of your personal or sensitive data.",
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text("Decline"),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text("Accept"),
            ),
          ],
        );
      },
    );

    if (result == true) {
      _returningFromSettings = true;
      _methodChannelService.openAccessibilitySettings();
    }
  }

  Future<void> _onGetStarted() async {
    // Re-read from provider to get the freshest state
    final provider = context.read<AppStateProvider>();
    await provider.checkPermissions();
    if (!mounted) return;
    final canProceed =
        provider.isAccessibilityEnabled && provider.hasOverlayPermission;
    if (canProceed) {
      await provider.markOnboardingComplete();
      if (mounted) {
        Navigator.pushNamedAndRemoveUntil(context, '/home', (route) => false);
      }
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
                              if (_accessibilityEnabled)
                                const Icon(
                                  Icons.check_circle,
                                  color: Colors.green,
                                  size: 30,
                                )
                              else
                                ElevatedButton(
                                  onPressed: _showAccessibilityDisclosure,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xff263A96),
                                    foregroundColor: Colors.white,
                                  ),
                                  child: Text(
                                    "Grant",
                                    style: GoogleFonts.roboto(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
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
                              if (_overlayEnabled)
                                const Icon(
                                  Icons.check_circle,
                                  color: Colors.green,
                                  size: 30,
                                )
                              else
                                ElevatedButton(
                                  onPressed: () {
                                    _returningFromSettings = true;
                                    _methodChannelService.openOverlaySettings();
                                  },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xff263A96),
                                    foregroundColor: Colors.white,
                                  ),
                                  child: Text(
                                    "Grant",
                                    style: GoogleFonts.roboto(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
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
