import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:reel_tracker/providers/app_state_provider.dart';
import 'package:google_fonts/google_fonts.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0E27),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Settings',
          style: GoogleFonts.poppins(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
      ),
      body: Consumer<AppStateProvider>(
        builder: (context, provider, child) {
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              // Daily Limits Section
              _buildSectionHeader('Daily Limits'),
              const SizedBox(height: 16),

              _buildLimitCard(
                context,
                provider,
                'Instagram Reels',
                'instagram',
                provider.instagramCounter.dailyLimit,
                const Color(0xFFE1306C),
                Icons.photo_library,
              ),

              const SizedBox(height: 16),

              _buildLimitCard(
                context,
                provider,
                'YouTube Shorts',
                'youtube',
                provider.youtubeCounter.dailyLimit,
                const Color(0xFFFF0000),
                Icons.play_circle_filled,
              ),

              const SizedBox(height: 32),

              // Overlay Settings
              _buildSectionHeader('Overlay Settings'),
              const SizedBox(height: 16),

              _buildOverlayToggle(context, provider),

              const SizedBox(height: 32),

              // Permissions Section
              _buildSectionHeader('Permissions'),
              const SizedBox(height: 16),

              _buildPermissionCard(
                context,
                'Accessibility Service',
                'Required to detect scroll events',
                provider.isAccessibilityEnabled,
                Icons.accessibility_new,
                () => provider.openAccessibilitySettings(),
              ),

              const SizedBox(height: 12),

              _buildPermissionCard(
                context,
                'Overlay Permission',
                'Required to show floating bubble and lock screen',
                provider.hasOverlayPermission,
                Icons.blur_on,
                () => provider.openOverlaySettings(),
              ),

              const SizedBox(height: 32),

              // About Section
              _buildSectionHeader('About'),
              const SizedBox(height: 16),

              _buildAboutCard(context),

              const SizedBox(height: 20),
            ],
          );
        },
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Text(
      title,
      style: GoogleFonts.poppins(
        fontSize: 18,
        fontWeight: FontWeight.bold,
        color: Colors.white,
      ),
    );
  }

  Widget _buildLimitCard(
    BuildContext context,
    AppStateProvider provider,
    String appName,
    String appType,
    int currentLimit,
    Color color,
    IconData icon,
  ) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            const Color(0xFF1A1F3A),
            const Color(0xFF1A1F3A).withAlpha(204),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withAlpha(128), width: 2),
        boxShadow: [
          BoxShadow(
            color: color.withAlpha(51),
            blurRadius: 15,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: color.withAlpha(51),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: color, size: 24),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  appName,
                  style: GoogleFonts.poppins(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 20),

          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Daily Limit',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        color: Colors.white60,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '$currentLimit scrolls',
                      style: GoogleFonts.poppins(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: color,
                      ),
                    ),
                  ],
                ),
              ),
              ElevatedButton(
                onPressed: () => _showLimitDialog(
                  context,
                  provider,
                  appName,
                  appType,
                  currentLimit,
                  color,
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: color,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Text(
                  'Change',
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _showLimitDialog(
    BuildContext context,
    AppStateProvider provider,
    String appName,
    String appType,
    int currentLimit,
    Color color,
  ) {
    int newLimit = currentLimit;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          backgroundColor: const Color(0xFF1A1F3A),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            'Set Daily Limit',
            style: GoogleFonts.poppins(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                appName,
                style: GoogleFonts.inter(
                  color: color,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 24),
              Text(
                '$newLimit',
                style: GoogleFonts.poppins(
                  fontSize: 48,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'scrolls per day',
                style: GoogleFonts.inter(fontSize: 14, color: Colors.white60),
              ),
              const SizedBox(height: 24),
              Slider(
                value: newLimit.toDouble(),
                min: 5,
                max: 200,
                divisions: 39,
                activeColor: color,
                inactiveColor: color.withAlpha(77),
                onChanged: (value) {
                  setState(() {
                    newLimit = value.toInt();
                  });
                },
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '5',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: Colors.white60,
                    ),
                  ),
                  Text(
                    '200',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: Colors.white60,
                    ),
                  ),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(
                'Cancel',
                style: GoogleFonts.inter(color: Colors.white60),
              ),
            ),
            ElevatedButton(
              onPressed: () {
                provider.setLimit(appType, newLimit);
                Navigator.pop(context);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: color,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text(
                'Save',
                style: GoogleFonts.inter(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOverlayToggle(BuildContext context, AppStateProvider provider) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            const Color(0xFF1A1F3A),
            const Color(0xFF1A1F3A).withAlpha(204),
          ],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.purpleAccent.withAlpha(128), width: 2),
      ),
      padding: const EdgeInsets.all(20),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.purpleAccent.withAlpha(51),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.bubble_chart,
              color: Colors.purpleAccent,
              size: 24,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Floating Bubble',
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
                Text(
                  'Show live count overlay',
                  style: GoogleFonts.inter(fontSize: 12, color: Colors.white60),
                ),
              ],
            ),
          ),
          Switch(
            value: provider.settings.overlayEnabled,
            onChanged: (value) => provider.toggleOverlay(value),
            activeTrackColor: Colors.purpleAccent,
          ),
        ],
      ),
    );
  }

  Widget _buildPermissionCard(
    BuildContext context,
    String title,
    String description,
    bool granted,
    IconData icon,
    VoidCallback onTap,
  ) {
    final color = granted ? Colors.green : Colors.orange;

    return InkWell(
      onTap: granted ? null : onTap,
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              const Color(0xFF1A1F3A),
              const Color(0xFF1A1F3A).withAlpha(204),
            ],
          ),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withAlpha(128), width: 2),
        ),
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: color.withAlpha(51),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: color, size: 24),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.poppins(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                  Text(
                    description,
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: Colors.white60,
                    ),
                  ),
                ],
              ),
            ),
            Column(
              children: [
                Icon(
                  granted ? Icons.check_circle : Icons.error_outline,
                  color: color,
                  size: 28,
                ),
                const SizedBox(height: 4),
                Text(
                  granted ? 'Granted' : 'Required',
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    color: color,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAboutCard(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Colors.blue.shade900.withAlpha(77),
            Colors.purple.shade900.withAlpha(77),
          ],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.blueAccent.withAlpha(128), width: 2),
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.info_outline,
                color: Colors.blueAccent,
                size: 24,
              ),
              const SizedBox(width: 12),
              Text(
                'How It Works',
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _buildAboutPoint('Tracks scrolls in Instagram and YouTube apps'),
          _buildAboutPoint('Each scroll counts as one reel/short viewed'),
          _buildAboutPoint('Blocks app access when limit is reached'),
          _buildAboutPoint('Automatically resets counters at midnight'),
          _buildAboutPoint('All data stays on your device'),
          const SizedBox(height: 16),
          Text(
            'Version 1.0.0',
            style: GoogleFonts.inter(fontSize: 12, color: Colors.white60),
          ),
        ],
      ),
    );
  }

  Widget _buildAboutPoint(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.check, color: Colors.greenAccent, size: 16),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: GoogleFonts.inter(fontSize: 13, color: Colors.white70),
            ),
          ),
        ],
      ),
    );
  }
}
