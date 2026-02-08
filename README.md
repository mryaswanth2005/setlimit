# 📱 Reel Tracker - Digital Wellbeing App

An Android-only Flutter application that tracks and limits Instagram Reels and YouTube Shorts scrolling to help users manage their screen time.

![System Architecture](https://raw.githubusercontent.com/example/architecture.png)

## 🎯 Features

- **Real-time Scroll Tracking**: Detects every scroll in Instagram and YouTube using Accessibility Service
- **Separate Counters**: Maintains independent daily limits for Instagram and YouTube
- **Floating Bubble Overlay**: Always-on-top draggable bubble showing live count
- **App Locking**: Full-screen overlay blocks access when daily limit is reached
- **Automatic Reset**: Counters reset at midnight (12:00 AM)
- **Beautiful UI**: Modern, premium design with glassmorphism and smooth animations
- **Local Storage**: All data stays on your device (privacy-focused)

## 🏗️ Architecture

### System Components

```
┌─────────────────────────────────────────┐
│        Flutter Layer (Dart)              │
│  ┌─────────────────────────────────┐   │
│  │  Home  │ Settings │ Lock Screen │   │
│  └─────────────────────────────────┘   │
└────────────────┬────────────────────────┘
                 │
         MethodChannel Bridge
                 │
┌────────────────┴────────────────────────┐
│     Native Android Layer (Kotlin)        │
│  ┌─────────────────────────────────┐   │
│  │ Accessibility Service            │   │
│  │ - Detect Instagram/YouTube       │   │
│  │ - Capture Scroll Events          │   │
│  │ - Count Reels/Shorts             │   │
│  └─────────────────────────────────┘   │
│  ┌─────────────────────────────────┐   │
│  │ Overlay Service                  │   │
│  │ - Floating Bubble                │   │
│  │ - Lock Screen Overlay            │   │
│  │ - Draggable UI                   │   │
│  └─────────────────────────────────┘   │
│  ┌─────────────────────────────────┐   │
│  │ Storage Manager                  │   │
│  │ - SharedPreferences              │   │
│  │ - Counters & Settings            │   │
│  └─────────────────────────────────┘   │
└─────────────────────────────────────────┘
```

## 🚀 Getting Started

### Prerequisites

- Flutter SDK (3.10.7 or higher)
- Android Studio or VS Code
- Android device (Android 7.0+ / API 24+)
- Physical device recommended (Accessibility Service doesn't work well in emulators)

### Installation

1. **Clone the repository**
   ```bash
   git clone https://github.com/yourusername/reel-tracker.git
   cd reel-tracker
   ```

2. **Install dependencies**
   ```bash
   flutter pub get
   ```

3. **Run the app**
   ```bash
   flutter run
   ```

4. **Grant Permissions**
   - Open the app
   - Navigate to Settings
   - Grant **Accessibility Service** permission
   - Grant **Overlay Permission**

## 📋 How It Works

### 1. Scroll Detection

The app uses Android Accessibility Service to monitor scroll events:

```kotlin
AccessibilityEvent.TYPE_VIEW_SCROLLED
```

- Monitors `com.instagram.android` and `com.google.android.youtube`
- Each scroll is counted as one reel/short viewed
- Debouncing prevents over-counting (300ms threshold)

### 2. Counter Management

```
Instagram: 0 / 50 scrolls
YouTube:   0 / 50 scrolls
```

- Counters stored in SharedPreferences
- Updated in real-time via MethodChannel
- Flutter UI reflects changes immediately

### 3. Lock Mechanism

When limit is reached:
1. Accessibility Service detects limit
2. Triggers `OverlayService` to show lock screen
3. Full-screen overlay blocks interaction
4. User cannot access app until midnight

### 4. Midnight Reset

- `AlarmManager` triggers `MidnightResetReceiver` at 12:00 AM
- All counters reset to 0
- Lock screens removed
- Flutter notified of reset

## 📁 Project Structure

```
reel_tracker/
├── lib/
│   ├── main.dart                          # App entry point
│   ├── models/
│   │   ├── app_counter.dart               # Counter data model
│   │   └── app_settings.dart              # Settings data model
│   ├── providers/
│   │   └── app_state_provider.dart        # State management
│   ├── screens/
│   │   ├── home_screen.dart               # Main dashboard
│   │   └── settings_screen.dart           # Settings & permissions
│   └── services/
│       ├── method_channel_service.dart    # Flutter ↔ Native bridge
│       └── storage_service.dart           # Local storage wrapper
├── android/
│   └── app/
│       └── src/main/
│           ├── kotlin/com/example/reel_tracker/
│           │   ├── MainActivity.kt                   # MethodChannel handler
│           │   ├── ReelAccessibilityService.kt      # Scroll detection
│           │   ├── OverlayService.kt                # Bubble & lock UI
│           │   └── MidnightResetReceiver.kt         # Reset scheduler
│           ├── res/
│           │   ├── values/strings.xml
│           │   └── xml/accessibility_service_config.xml
│           └── AndroidManifest.xml
└── pubspec.yaml
```

## 🔧 MethodChannel Interface

### Flutter → Android

| Method | Arguments | Returns | Description |
|--------|-----------|---------|-------------|
| `getCounter` | `{appType: String}` | `int` | Get current count |
| `setLimit` | `{appType: String, limit: int}` | `void` | Set daily limit |
| `resetCounter` | `{appType: String}` | `void` | Reset to 0 |
| `requestPermissions` | - | `bool` | Request all permissions |
| `isAccessibilityServiceEnabled` | - | `bool` | Check accessibility status |
| `hasOverlayPermission` | - | `bool` | Check overlay permission |
| `startOverlay` | - | `void` | Show floating bubble |
| `stopOverlay` | - | `void` | Hide floating bubble |
| `openAccessibilitySettings` | - | `void` | Open settings page |
| `openOverlaySettings` | - | `void` | Open settings page |

### Android → Flutter

| Event | Payload | Description |
|-------|---------|-------------|
| `onCounterUpdated` | `{appType: String, count: int}` | Counter incremented |
| `onLimitReached` | `{appType: String}` | Limit reached |
| `onMidnightReset` | - | Counters reset |

## ⚙️ Configuration

### Default Settings

```dart
Instagram Limit: 50 scrolls/day
YouTube Limit: 50 scrolls/day
Overlay Enabled: true
Scroll Debounce: 300ms
```

### SharedPreferences Keys

```
INSTAGRAM_COUNT: int
YOUTUBE_COUNT: int
INSTAGRAM_LIMIT: int
YOUTUBE_LIMIT: int
LAST_RESET_DATE: String (ISO 8601)
OVERLAY_ENABLED: boolean
```

## ⚠️ Important Considerations

### Play Store Compliance

⚠️ **WARNING**: This app uses Accessibility Services for non-accessibility purposes. Google Play has strict policies:

- **Required**: Clear explanation of accessibility permission usage
- **Allowed**: Digital wellbeing and parental control use cases
- **Prohibited**: Ad-blocking, tracking, or malicious purposes
- **Recommendation**: Consider publishing as APK outside Play Store initially

### Privacy & Security

✅ **Privacy-First Design**:
- No data leaves your device
- No analytics or tracking
- No internet permission required
- Open source (recommended)

### Technical Limitations

1. **Scroll Detection Accuracy**
   - Cannot distinguish between Reels/Shorts and regular feed
   - Treats **any scroll** in Instagram/YouTube as a reel
   - For production, consider ML-based UI detection

2. **Permission Dependencies**
   - Requires user to manually enable Accessibility Service
   - Overlay permission required for lock screen
   - Service stops if user force-closes app

3. **Battery Usage**
   - Accessibility Service runs in background
   - Minimal battery impact (passive listening)
   - Foreground service notification required (Android 8+)

## 🐛 Edge Cases Handled

- ✅ User force-stops app → Service pauses (show notification reminder)
- ✅ User uninstalls Instagram/YouTube → No errors, graceful handling
- ✅ User changes device time → AlarmManager handles correctly
- ✅ Multiple rapid scrolls → Debouncing prevents over-counting
- ✅ Reverse scrolling → Counted (all scrolls tracked)
- ✅ Background scrolls → Ignored (only foreground app)

## 📖 Testing Guide

### Manual Testing

1. **Install and Setup**
   ```bash
   flutter build apk --debug
   flutter install
   ```

2. **Grant Permissions**
   - Open app → Settings
   - Enable Accessibility Service
   - Enable Overlay Permission

3. **Test Instagram Counter**
   - Open Instagram
   - Scroll through feed
   - Check bubble updates
   - Verify dashboard shows count

4. **Test Limit**
   - Set Instagram limit to 5
   - Scroll 5 times
   - Verify lock screen appears

5. **Test Reset**
   - Use manual reset button
   - OR wait for midnight
   - Verify counters return to 0

### Debugging

Enable logs:
```bash
adb logcat | findstr "ReelAccessibilityService"
```

## 🤝 Contributing

Contributions are welcome! Please:

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Test thoroughly
5. Submit a pull request

## 📄 License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

## 👨‍💻 Author

Created with ❤️ by [Your Name]

## 🙏 Acknowledgments

- Flutter team for excellent cross-platform framework
- Android Accessibility Service documentation
- Digital wellbeing community

---

**Note**: This app is for educational and personal use. Always respect user privacy and follow platform guidelines when using accessibility services.
