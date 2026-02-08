# 🚀 Quick Start Guide - Reel Tracker

This guide will get you up and running with Reel Tracker in under 5 minutes!

---

## ⚡ Prerequisites

- ✅ Android phone (Android 7.0+)
- ✅ USB cable
- ✅ 10 minutes of your time

---

## 📱 Step-by-Step Setup

### 1. Enable Developer Mode on Your Phone

1. Open **Settings** on your Android phone
2. Go to **About Phone**
3. Tap **Build Number** 7 times
4. You'll see "You are now a developer!"

### 2. Enable USB Debugging

1. Go back to **Settings**
2. Find **Developer Options** (usually under System)
3. Turn on **USB Debugging**

### 3. Connect Your Phone

```bash
# Connect phone via USB to your computer
# On your phone, tap "Allow USB Debugging" when prompted
```

### 4. Install Dependencies & Generate Code

```bash
cd c:\Users\yaswa\Desktop\settime
flutter pub get
dart run build_runner build --delete-conflicting-outputs
```

### 5. Verify Connection

```bash
flutter devices
```

You should see your phone listed!

### 6. Run the App

```bash
flutter run
```

🎉 The app will install and launch on your phone!

---

## 🔑 Grant Permissions

When the app opens:

### Step 1: Open Settings Screen

Tap the **⚙️ Settings** icon in the top-right corner

### Step 2: Grant Accessibility Permission

1. Tap the **"Accessibility Service"** card
2. You'll be taken to Android Settings
3. Find **"Reel Tracker"** in the list
4. Toggle it **ON**
5. Tap **Allow** on the warning dialog
6. Press **Back** to return to the app

### Step 3: Grant Overlay Permission

1. Tap the **"Overlay Permission"** card
2. You'll be taken to Android Settings
3. Find **"Reel Tracker"** in the list
4. Toggle **"Allow display over other apps"** to **ON**
5. Press **Back** to return to the app

### Step 4: Verify Permissions

Both permission cards should now show:
- ✅ **Granted** (green checkmark)

---

## 🎮 Using the App

### Set Your Daily Limits

1. In **Settings Screen**, you'll see two cards:
   - 📸 **Instagram Reels**
   - ▶️ **YouTube Shorts**

2. Tap **"Change"** button on each card

3. Use the slider to set your limit (5-200 scrolls/day)

4. Tap **"Save"**

**Recommended Starting Limits:**
- Instagram: **50 scrolls/day**
- YouTube: **50 scrolls/day**

### View Your Progress

1. Go back to **Home Screen** (tap back arrow)

2. You'll see two cards showing:
   ```
   Instagram
   [Progress bar]
   25 / 50
   Reels scrolled today
   ```

3. Each time you scroll in Instagram or YouTube, the count updates!

---

## 🧪 Test It Out!

### Quick Test (Recommended)

1. **Set a low limit** for testing:
   - Go to Settings
   - Set Instagram limit to **3**

2. **Open Instagram**:
   - Scroll down 3 times in your feed

3. **See the lock screen**:
   - After 3 scrolls, you should see:
     ```
     🔒
     Daily Limit Reached!
     Instagram is locked until midnight
     ```

4. **Reset the counter**:
   - Go back to Reel Tracker (use app switcher)
   - Tap the **🔄 Reset** button on Instagram card
   - Counter goes back to 0/3
   - Instagram is now accessible again!

5. **Set your real limit**:
   - Go to Settings
   - Set Instagram limit back to **50**

---

## 🎯 Daily Usage

### Morning (First Time Each Day)
- Counters are at **0/50** (Instagram) and **0/50** (YouTube)
- Apps are unlocked and ready to use

### Throughout the Day
- As you scroll Instagram/YouTube, counters increase
- Watch the **floating bubble** for live count (if enabled)
- Check the app to see your progress

### When Limit is Reached
- **Lock screen appears** blocking the app
- Message shows: "Locked until midnight"
- You can still use other apps normally
- Reel Tracker home screen shows 🔒 status

### At Midnight (12:00 AM)
- **All counters automatically reset to 0**
- Lock screens are removed
- Fresh start for the new day!

---

## 💡 Pro Tips

### 1. Enable Floating Bubble (Recommended)

The floating bubble shows your total scroll count in real-time!

```
Settings → Floating Bubble → Toggle ON
```

A purple circle with a number appears on your screen - you can drag it anywhere!

### 2. Check Your Progress Regularly

Pull down on the home screen to refresh and see updated counts.

### 3. Adjust Limits as Needed

Start with:
- Week 1: **50 scrolls/day** (baseline)
- Week 2: **40 scrolls/day** (reduce by 20%)
- Week 3: **30 scrolls/day** (reduce another 25%)
- Week 4: **20 scrolls/day** (your goal!)

### 4. Manual Reset (For Special Occasions)

If you need to reset for a special reason:
1. Go to Home Screen
2. Tap 🔄 Reset button
3. Confirm in dialog

---

## 🐛 Troubleshooting

### ❌ "Counts not updating"

**Fix:**
1. Check if Accessibility Service is still enabled:
   - Settings → Accessibility Service → Should show "Granted"
2. If not granted, enable it again
3. Restart the app

### ❌ "Lock screen not appearing"

**Fix:**
1. Check if Overlay Permission is granted:
   - Settings → Overlay Permission → Should show "Granted"
2. If not granted, enable it again

### ❌ "App not detecting scrolls"

**Fix:**
1. Make sure you're scrolling **inside Instagram or YouTube**
2. The app only counts scrolls in these two apps
3. Try force-closing Instagram/YouTube and reopening

### ❌ "Bubble not showing"

**Fix:**
1. Settings → Floating Bubble → Make sure it's **ON**
2. Check Overlay Permission is granted
3. Restart the app

### ❌ "Counters didn't reset at midnight"

**Fix:**
1. The reset happens automatically at 12:00 AM
2. If you changed your phone's time, it might affect the alarm
3. You can manually reset using the Reset All button

---

## 📊 Understanding the UI

### Home Screen

```
┌─────────────────────────────────────┐
│ 🔔 Permission Status (if needed)    │
│   ⚠️ Permissions Required           │
│   [ ] Accessibility Service         │
│   [ ] Overlay Permission            │
└─────────────────────────────────────┘

┌─────────────────────────────────────┐
│ 📸 Instagram                    🔄  │
│ [████████░░░░░░░░░░░] 25/50         │
│ Reels scrolled today                │
│ 25 scrolls remaining                │
└─────────────────────────────────────┘

┌─────────────────────────────────────┐
│ ▶️ YouTube                       🔄  │
│ [██████░░░░░░░░░░░ ] 15/50          │
│ Shorts scrolled today               │
│ 35 scrolls remaining                │
└─────────────────────────────────────┘

┌─────────────────────────────────────┐
│ Quick Actions                       │
│ [ Reset All ]  [ Settings ]         │
└─────────────────────────────────────┘
```

### Color Coding

- **Blue** = Active (below 80% of limit)
- **Orange** = Warning (80-99% of limit)
- **Red** = Locked (100% of limit reached)
- **Green** = Permission granted
- **Orange** = Permission needed

---

## 🎉 You're All Set!

Your Reel Tracker is now operational! Here's what happens next:

1. ✅ Counts scroll automatically
2. ✅ Shows progress in real-time
3. ✅ Blocks apps when limit reached
4. ✅ Resets every midnight
5. ✅ Helps you build better habits!

---

## 📚 Need More Help?

- **Full Documentation**: See README.md
- **Technical Details**: See TECHNICAL_DOCS.md
- **Data Flow**: See DATA_FLOW_DIAGRAMS.md
- **Implementation**: See IMPLEMENTATION_SUMMARY.md

---

## 🙋 Common Questions

**Q: Does this track what I'm viewing?**
A: No! It only counts how many times you scroll. No content is tracked.

**Q: Does this send data anywhere?**
A: No! Everything stays on your device. Zero network calls.

**Q: Can I track other apps?**
A: Currently only Instagram and YouTube. Future versions may add more.

**Q: What if I really need to use the app after hitting the limit?**
A: You can manually reset the counter using the Reset button. The app helps you build discipline, but you're always in control!

**Q: Does this drain my battery?**
A: Minimal impact (<1% per day). It passively listens for events.

---

**Ready to take control of your screen time? Let's go! 🚀**

---

*Built with ❤️ for digital wellbeing*
