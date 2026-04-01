import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:reel_tracker/providers/app_state_provider.dart';
import 'package:reel_tracker/screens/permissionpage.dart';
import 'onboarding_screen02.dart';

class OnboardingScreen extends StatelessWidget {
  const OnboardingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final shortestSide = size.shortestSide;

    // Responsive values
    final titleFontSize = shortestSide * 0.075;
    final descFontSize = shortestSide * 0.05;
    final buttonFontSize = shortestSide * 0.045;
    final indicatorSize = shortestSide * 0.02;
    final horizontalPadding = size.width * 0.05;

    return Scaffold(
      backgroundColor: const Color(0xff263A96),
      body: Stack(
        children: [
          // Background SVG
          Positioned(
            bottom: size.height * 0.3,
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
                          'assets/onboadingsc1.svg',
                          width: size.width * 0.70,
                          fit: BoxFit.contain,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              // Bottom card
              Expanded(
                flex: 35,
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
                            "Set Your Limits",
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
                              horizontal: horizontalPadding,
                            ),
                            child: Text(
                              "Take control of your scrolling by setting daily time and scroll limits for your favorite apps.",
                              style: GoogleFonts.roboto(
                                color: const Color(0xff9586A8),
                                fontSize: descFontSize,
                                fontWeight: FontWeight.w500,
                                height: 1.4,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ),
                          const Spacer(),
                          // Page indicators
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              _buildIndicator(indicatorSize, true),
                              SizedBox(width: indicatorSize),
                              _buildIndicator(indicatorSize, false),
                              SizedBox(width: indicatorSize),
                              _buildIndicator(indicatorSize, false),
                            ],
                          ),
                          SizedBox(height: size.height * 0.025),
                          // Navigation buttons
                          Padding(
                            padding: EdgeInsets.only(
                              bottom: size.height * 0.02,
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                TextButton(
                                  onPressed: () async {
                                    await context
                                        .read<AppStateProvider>()
                                        .markOnboardingComplete();
                                    if (context.mounted) {
                                      Navigator.pushAndRemoveUntil(
                                        context,
                                        MaterialPageRoute(
                                          builder: (context) =>
                                              const Permissionpage(),
                                        ),
                                        (route) => false,
                                      );
                                    }
                                  },
                                  style: TextButton.styleFrom(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: horizontalPadding,
                                      vertical: size.height * 0.015,
                                    ),
                                  ),
                                  child: Text(
                                    "Skip",
                                    style: GoogleFonts.roboto(
                                      color: const Color(0xff9586A8),
                                      fontSize: buttonFontSize,
                                    ),
                                  ),
                                ),
                                TextButton(
                                  onPressed: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (context) =>
                                            OnboardingScreen02(),
                                      ),
                                    );
                                  },
                                  style: TextButton.styleFrom(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: horizontalPadding,
                                      vertical: size.height * 0.015,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        "Next",
                                        style: GoogleFonts.roboto(
                                          color: const Color(0xff263A96),
                                          fontSize: buttonFontSize,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      SizedBox(width: shortestSide * 0.01),
                                      Icon(
                                        Icons.arrow_forward,
                                        color: const Color(0xff263A96),
                                        size: buttonFontSize * 1.1,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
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

  Widget _buildIndicator(double size, bool isActive) {
    return Container(
      width: isActive ? size * 2 : size,
      height: size,
      decoration: BoxDecoration(
        color: isActive ? const Color(0xff263A96) : const Color(0xffC4E0F9),
        borderRadius: BorderRadius.circular(size / 2),
      ),
    );
  }
}
