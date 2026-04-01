import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:reel_tracker/providers/app_state_provider.dart';
import 'package:reel_tracker/screens/permissionpage.dart';

class OnboardingScreen3 extends StatelessWidget {
  const OnboardingScreen3({super.key});

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final shortestSide = size.shortestSide;

    // Responsive values
    final titleFontSize = shortestSide * 0.075;
    final descFontSize = shortestSide * 0.048;
    final buttonFontSize = shortestSide * 0.045;
    final indicatorSize = shortestSide * 0.02;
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
                          'assets/OBJECTS (1).svg',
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
                            "Stay Balanced",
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
                              "Build healthier digital habits without completely disconnecting.",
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
                              _buildIndicator(indicatorSize, false),
                              SizedBox(width: indicatorSize),
                              _buildIndicator(indicatorSize, false),
                              SizedBox(width: indicatorSize),
                              _buildIndicator(indicatorSize, true),
                            ],
                          ),
                          SizedBox(height: size.height * 0.03),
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
                                onPressed: () async {
                                  await context
                                      .read<AppStateProvider>()
                                      .markOnboardingComplete();
                                  if (context.mounted) {
                                    Navigator.pushAndRemoveUntil(
                                      context,
                                      MaterialPageRoute(
                                        builder: (context) => const Permissionpage(),
                                      ),
                                      (route) => false,
                                    );
                                  }
                                },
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
