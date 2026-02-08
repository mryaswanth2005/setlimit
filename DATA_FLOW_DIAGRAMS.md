# Data Flow Diagrams

## 1. Scroll Detection & Counter Increment Flow

```
┌──────────────┐
│   User       │
│   Scrolls    │
│   in App     │
└──────┬───────┘
       │
       ▼
┌─────────────────────────────────────────────────┐
│         Android Accessibility Service            │
│                                                   │
│  1. Receives AccessibilityEvent                  │
│     - TYPE_VIEW_SCROLLED                         │
│     - packageName = "com.instagram.android"      │
│                                                   │
│  2. Checks if foreground app                     │
│     - currentForegroundApp == packageName? ✓     │
│                                                   │
│  3. Debounce check                               │
│     - currentTime - lastScrollTime > 300ms? ✓    │
│                                                   │
│  4. Increment counter                            │
│     - Load from SharedPreferences                │
│     - count = count + 1                          │
│     - Save to SharedPreferences                  │
│                                                   │
│  5. Check limit                                  │
│     - count >= limit?                            │
└─────────┬──────────────┬────────────────────────┘
          │              │
          ▼              ▼
   ┌──────────┐   ┌──────────────┐
   │  Notify  │   │ Show Lock    │
   │ Flutter  │   │ Overlay      │
   │  (MC)    │   │ (If limit)   │
   └────┬─────┘   └──────┬───────┘
        │                │
        ▼                ▼
┌───────────────┐ ┌────────────────┐
│ Flutter UI    │ │ OverlayService │
│ Updates       │ │ Full Screen    │
│ Counter       │ │ Lock           │
└───────────────┘ └────────────────┘
```

---

## 2. Permission Request Flow

```
┌─────────────────┐
│   User Taps     │
│ "Grant Perms"   │
│   in Settings   │
└────────┬────────┘
         │
         ▼
┌────────────────────────────────────────┐
│       Flutter UI (Settings Screen)      │
│                                         │
│  provider.requestPermissions()          │
└────────┬───────────────────────────────┘
         │
         ▼ (MethodChannel)
┌────────────────────────────────────────┐
│         MainActivity.kt                 │
│                                         │
│  checkAndRequestPermissions()           │
│    │                                    │
│    ├─► hasOverlayPermission()?         │
│    │     NO → openOverlaySettings()    │
│    │                                    │
│    └─► isAccessibilityEnabled()?       │
│          NO → openAccessibilitySettings()│
└────────┬───────────────────────────────┘
         │
         ▼
┌────────────────────────────────────────┐
│      Android System Settings            │
│                                         │
│  1. Overlay Permission Screen           │
│     - User toggles ON                   │
│                                         │
│  2. Accessibility Settings Screen       │
│     - User finds "Reel Tracker"         │
│     - Toggles service ON                │
│                                         │
└────────┬───────────────────────────────┘
         │
         ▼
┌────────────────────────────────────────┐
│         App Returns to Flutter          │
│                                         │
│  provider.checkPermissions()            │
│    → Updates UI (green checkmarks)      │
└─────────────────────────────────────────┘
```

---

## 3. Limit Reached → Lock Screen Flow

```
┌──────────────────────┐
│  User scrolls #50    │
│  (limit = 50)        │
└──────────┬───────────┘
           │
           ▼
┌──────────────────────────────────────────────┐
│    ReelAccessibilityService                   │
│                                               │
│  incrementCounter("instagram")                │
│    count = 50                                 │
│                                               │
│  IF count >= limit:                           │
│    handleLimitReached("instagram")            │
└──────────┬─────────────────┬──────────────────┘
           │                 │
           │                 │
           ▼                 ▼
    ┌──────────┐      ┌─────────────────────┐
    │  Notify  │      │  startService(      │
    │ Flutter  │      │   OverlayService,   │
    │          │      │   action="SHOW_LOCK"│
    │          │      │  )                  │
    └────┬─────┘      └──────┬──────────────┘
         │                   │
         ▼                   ▼
┌─────────────────┐  ┌────────────────────────────┐
│  Flutter UI     │  │    OverlayService.kt       │
│  - Shows "🔒"   │  │                            │
│  - isLocked=true│  │  showLockScreen()          │
│                 │  │    │                       │
│                 │  │    ├─► Create full-screen  │
│                 │  │    │    TextView            │
│                 │  │    │                       │
│                 │  │    ├─► Set TYPE_APP_OVERLAY│
│                 │  │    │                       │
│                 │  │    └─► windowManager.addView│
└─────────────────┘  └──────────┬─────────────────┘
                                │
                                ▼
                     ┌────────────────────────┐
                     │  User sees:            │
                     │                        │
                     │  🔒                    │
                     │  Daily Limit Reached!  │
                     │                        │
                     │  Instagram is locked   │
                     │  until midnight        │
                     │                        │
                     │  [Cannot dismiss]      │
                     └────────────────────────┘
```

---

## 4. Midnight Reset Flow

```
┌─────────────────────────────┐
│   12:00 AM (Midnight)       │
│   AlarmManager triggers     │
└──────────┬──────────────────┘
           │
           ▼
┌─────────────────────────────────────────────┐
│      MidnightResetReceiver.kt               │
│                                             │
│  onReceive(context, intent)                 │
│    │                                        │
│    ├─► Open SharedPreferences              │
│    │                                        │
│    ├─► Set INSTAGRAM_COUNT = 0             │
│    ├─► Set YOUTUBE_COUNT = 0               │
│    ├─► Set LAST_RESET_DATE = now()         │
│    │                                        │
│    ├─► Notify Flutter via MethodChannel    │
│    │     MethodChannel.invokeMethod(       │
│    │       "onMidnightReset"                │
│    │     )                                  │
│    │                                        │
│    └─► Hide all lock overlays              │
│          startService(OverlayService,       │
│            action="HIDE_LOCK_SCREEN")       │
└──────────┬─────────────┬────────────────────┘
           │             │
           ▼             ▼
    ┌──────────┐   ┌────────────────┐
    │ Flutter  │   │ OverlayService │
    │ Updates  │   │ Removes        │
    │ UI       │   │ Lock Views     │
    │ count→0  │   │                │
    └──────────┘   └────────────────┘
           │
           ▼
    ┌────────────────────────────┐
    │  User Can Use Apps Again   │
    │  Counters back to 0/50     │
    └────────────────────────────┘
```

---

## 5. Manual Reset Flow

```
┌─────────────────────────┐
│  User Taps Reset Button │
│  for Instagram          │
└──────────┬──────────────┘
           │
           ▼
┌──────────────────────────────────────┐
│   Flutter UI (Home Screen)           │
│                                      │
│  Confirm Dialog:                     │
│   "Reset Instagram counter?"         │
│     [Cancel]  [Reset]◄──────User taps│
└──────────┬───────────────────────────┘
           │
           ▼
┌──────────────────────────────────────┐
│   AppStateProvider                   │
│                                      │
│  resetCounter("instagram")           │
└──────────┬───────────────────────────┘
           │
           ▼ (MethodChannel)
┌──────────────────────────────────────┐
│   MainActivity.kt                    │
│                                      │
│  resetCounter("instagram")           │
│    │                                 │
│    ├─► prefs.setInt("INSTAGRAM_COUNT", 0)
│    │                                 │
│    └─► Broadcast("COUNTER_RESET")   │
│          extras: appType="instagram" │
└──────────┬─────────────┬─────────────┘
           │             │
           ▼             ▼
    ┌──────────┐   ┌────────────────────┐
    │ Flutter  │   │ Accessibility Svc  │
    │ Updates  │   │                    │
    │ UI→0/50  │   │ checkLockStatus()  │
    │          │   │   count < limit?✓  │
    │          │   │   → Hide lock      │
    └──────────┘   └────────────────────┘
```

---

## 6. State Synchronization (Flutter ↔ Native)

```
╔═══════════════════════╗     ╔═══════════════════════╗
║   Flutter Layer       ║     ║   Native Android      ║
║                       ║     ║                       ║
║  AppStateProvider     ║     ║  SharedPreferences    ║
║  ┌─────────────────┐  ║     ║  ┌─────────────────┐  ║
║  │ _instagramCounter│  ║     ║  │ INSTAGRAM_COUNT │  ║
║  │   count: 25      │◄─╫─────╫──│     25          │  ║
║  │   limit: 50      │  ║     ║  │                 │  ║
║  │   isLocked: false│  ║     ║  │ INSTAGRAM_LIMIT │  ║
║  └─────────────────┘  ║     ║  │     50          │  ║
║                       ║     ║  └─────────────────┘  ║
║  ┌─────────────────┐  ║     ║                       ║
║  │ _youtubeCounter  │  ║     ║  ┌─────────────────┐  ║
║  │   count: 12      │◄─╫─────╫──│ YOUTUBE_COUNT   │  ║
║  │   limit: 50      │  ║     ║  │     12          │  ║
║  │   isLocked: false│  ║     ║  │                 │  ║
║  └─────────────────┘  ║     ║  │ YOUTUBE_LIMIT   │  ║
║                       ║     ║  │     50          │  ║
╚═══════════════════════╝     ║  └─────────────────┘  ║
                              ║                       ║
         │                    ║         ▲             ║
         │                    ║         │             ║
         │ MethodChannel      ║         │             ║
         │ Events             ║    Updates from       ║
         │                    ║    AccessibilityService
         │                    ║                       ║
         ▼                    ║                       ║
┌───────────────────────┐     ╚═══════════════════════╝
│ MethodChannel Listener│
│                       │
│ onCounterUpdated()    │
│   → notifyListeners() │
│   → UI rebuilds       │
└───────────────────────┘
```

---

## 7. Complete App Lifecycle

```
App Start
   │
   ▼
┌────────────────────────────┐
│  main.dart                 │
│  - Initialize Provider     │
│  - Set system UI style     │
└──────────┬─────────────────┘
           │
           ▼
┌────────────────────────────┐
│  HomeScreen                │
│  - Call provider.initialize()
└──────────┬─────────────────┘
           │
           ▼
┌────────────────────────────────────┐
│  AppStateProvider.initialize()     │
│  1. Set up MethodChannel listeners │
│  2. Load data from storage         │
│  3. Check permissions              │
│  4. Update UI                      │
└──────────┬─────────────────────────┘
           │
           ▼
┌────────────────────────────────────┐
│  MainActivity                      │
│  - Create MethodChannel            │
│  - Schedule midnight reset         │
│  - Ready for events                │
└────────────────────────────────────┘

User Interaction Loop:
┌─────────────────────────────────────┐
│  ┌───────────────────────────────┐  │
│  │  User scrolls in Instagram    │  │
│  └────────┬──────────────────────┘  │
│           │                         │
│           ▼                         │
│  ┌───────────────────────────────┐  │
│  │  Accessibility Service        │  │
│  │  - Detects scroll             │  │
│  │  - Increments counter         │  │
│  │  - Saves to SharedPrefs       │  │
│  │  - Notifies Flutter           │  │
│  └────────┬──────────────────────┘  │
│           │                         │
│           ▼                         │
│  ┌───────────────────────────────┐  │
│  │  Flutter UI Updates           │  │
│  │  - Shows new count            │  │
│  │  - Updates progress bar       │  │
│  │  - Bubble updates             │  │
│  └────────┬──────────────────────┘  │
│           │                         │
│           └──────► Loop ◄───────────┤
└─────────────────────────────────────┘

Midnight:
┌────────────────────────────┐
│  AlarmManager triggers     │
│  MidnightResetReceiver     │
│  - Resets all counters     │
│  - Removes lock screens    │
│  - Notifies Flutter        │
└────────────────────────────┘
```

---

## 8. Error Handling Flow

```
┌─────────────────────────────────────┐
│  Error Occurs                       │
│  (e.g., Permission denied,          │
│   Service stopped, Storage error)   │
└──────────┬──────────────────────────┘
           │
           ▼
┌──────────────────────────────────────┐
│  Error Handling Strategy             │
│                                      │
│  Native (Kotlin):                    │
│  ┌────────────────────────────────┐  │
│  │ try {                          │  │
│  │   // Operation                 │  │
│  │ } catch (e: Exception) {       │  │
│  │   Log.e(TAG, "Error: $e")      │  │
│  │   // Graceful degradation      │  │
│  │ }                              │  │
│  └────────────────────────────────┘  │
│                                      │
│  Flutter (Dart):                     │
│  ┌────────────────────────────────┐  │
│  │ on PlatformException catch(e){ │  │
│  │   print('Error: ${e.message}');│  │
│  │   return defaultValue;         │  │
│  │ }                              │  │
│  └────────────────────────────────┘  │
└──────────┬───────────────────────────┘
           │
           ▼
┌──────────────────────────────────────┐
│  User Experience                     │
│  - No crashes                        │
│  - Graceful fallbacks                │
│  - Clear error messages (if needed)  │
└──────────────────────────────────────┘
```

---

## Key Design Principles

1. **Single Source of Truth**: SharedPreferences stores all counter data
2. **Event-Driven**: Accessibility events trigger updates
3. **Bi-directional Sync**: Flutter ↔ Native stay in sync via MethodChannel
4. **Fail-Safe**: Errors don't crash app, just log and continue
5. **Privacy-First**: No data leaves device, no network calls
6. **User Control**: User can always disable service or reset counters

---

*These diagrams illustrate the complete data flow through the Reel Tracker application.*
