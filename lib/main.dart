import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:reel_tracker/providers/app_state_provider.dart';
import 'package:reel_tracker/screens/home_screen.dart';
import 'package:reel_tracker/screens/splash_screen.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:reel_tracker/screens/lock_screen_wrapper.dart';
import 'package:reel_tracker/screens/permissionpage.dart';
import 'package:reel_tracker/screens/onboarding_screen01.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: Color(0xFF0A0E27),
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  runApp(const MyApp());
}

/// Build text theme with fallback fonts when google_fonts fails
TextTheme _buildTextTheme() {
  try {
    return GoogleFonts.interTextTheme(ThemeData.dark().textTheme);
  } catch (e) {
    debugPrint('Failed to load Google Fonts, using system fonts: $e');
    return ThemeData.dark().textTheme;
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => AppStateProvider()..initialize(),
      child: Consumer<AppStateProvider>(
        builder: (context, provider, child) {
          return MaterialApp(
            title: 'Set Limits',
            debugShowCheckedModeBanner: false,
            theme: ThemeData(
              useMaterial3: true,
              brightness: Brightness.dark,
              scaffoldBackgroundColor: const Color(0xFF0A0E27),
              colorScheme: ColorScheme.fromSeed(
                seedColor: Colors.purpleAccent,
                brightness: Brightness.dark,
                surface: const Color(0xFF0A0E27),
              ),
              textTheme: _buildTextTheme(),
            ),
            home: provider.isLoading
                ? const SplashScreen()
                : (provider.hasAllPermissions
                      ? const HomeScreen()
                      : (!provider.isOnboardingCompleteStatus
                            ? const OnboardingScreen()
                            : const Permissionpage())),
            routes: {
              '/home': (context) => const HomeScreen(),
              '/lock_screen': (context) => const LockScreenWrapper(),
            },
          );
        },
      ),
    );
  }
}
