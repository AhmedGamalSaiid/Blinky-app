<div align="center">

<img src="screenshots/appicon.png" width="128" alt="Blinky app icon">

# Blinky

**A tiny macOS menu bar buddy that reminds you to rest your eyes.**

Every 20 minutes, look at something 20 feet (6 m) away for 20 seconds.
Blinky gets sleepier as your break gets closer, then gives you a calm break with a joke.

![macOS 14+](https://img.shields.io/badge/macOS-14%2B-blue) ![Swift](https://img.shields.io/badge/Swift-SwiftUI-orange) ![Privacy](https://img.shields.io/badge/no%20tracking-no%20network-green)

<a href="https://github.com/AhmedGamalSaiid/Blinky-app/releases/latest/download/Blinky.zip"><img src="https://img.shields.io/badge/Download-Blinky%20for%20Mac-blue?style=for-the-badge&logo=apple" alt="Download Blinky for Mac"></a>

<img src="screenshots/break.png" width="720" alt="Blinky break screen">

</div>

---

## 🆕 What's new in 1.7

- 🪑 **No more breaks at an empty desk**: if you've stepped away when a break is due, Blinky waits for you instead of starting it. Mouse jigglers no longer make it think you're there.
- 🕌 **No more missed prayer reminders**: a prayer card now waits until you're really at your Mac, even with a mouse jiggler running, and comes back if a break or a lock cuts it short.
- ⏳ **Time left until the next prayer**, next to its time in the menu.
- ⏱️ **Time away counts fairly**: a short lock or sleep no longer wipes the hour that leads to your stretch break.
- 🎧 **Calls and films aren't rest**: sitting through a long call or film without typing no longer resets your break countdown, so the next break still comes on time.
- 🌙 **Ramadan Isha** (Umm al-Qura): the later Isha now starts on the first night of Ramadan and ends on the eve of Eid, since the Islamic day begins at sunset.
- 🕌 **No late "It's time"**: if a call outlasts the adhan by more than 10 minutes, Blinky skips the card instead of announcing a prayer that started long ago.
- 🔔 **Prayer chime**: Blinky now asks for notification sound along with alerts. Allowed notifications before? Turn on sound for Blinky in System Settings › Notifications.
- 🕌 **Prayer cards** (since 1.6): Blinky puts on a prayer cap and brings beads and a mat, and waits until your call or film is over.

New here? See [how to install Blinky](#-install-on-your-mac).

## ✨ What it does

- 👁️ **Lives in your menu bar** and shows the minutes left until your next break.
- 😴 **Gets sleepier** as the break gets closer, so you see it coming.
- 🔔 **Warns you 10 seconds before** a break with a little peek under the menu bar.
- ⌨️ **Waits while you type**: if a break is due mid-sentence, it holds until you stop typing for 2 seconds (30 seconds at most).
- 🌫️ **Calm break screen** on every display: blurred background, countdown ring and a random joke.
- 🧘 **Stretch break** of 5 minutes, at the first break after an hour of screen time (every second break if yours are hourly).
- 🎬 **Never interrupts** full-screen video, slideshows or calls (Zoom, Teams, FaceTime, Webex, Slack).
- ⏸️ **Pauses by itself** when your Mac sleeps, the screen locks, the screen saver starts, someone else logs in, or you step away. Waking a Mac that's still locked doesn't count as coming back.
- 🪑 **Never starts a break at an empty desk**: if a break is due and you haven't touched the mouse or keyboard for 8 seconds, Blinky asks "Are you still here?" and waits. Your next touch starts the break. Mouse jigglers don't fool it; only apps that fake key presses can.
- 👋 **Asks "Are you still here?"** after 3 minutes without mouse or keyboard. Move the mouse or press a key to say yes; after 30 seconds without an answer Blinky pauses, then resumes by itself when you're back. Away for 5 minutes or more counts as rest, so the countdown starts over. Away for 3.5 to 5 minutes counts as your eye break if one was due within a minute; a stretch still comes later. When the Mac was asleep or locked, a break's length away is enough for an eye break. A call or full-screen film without input doesn't count.
- 🕌 **Prayer reminders** (optional, off by default): a notification when each prayer begins, a gentle check-in, and one last reminder before its time ends. Say "I prayed" once and Blinky stays quiet until the next one.
- 🌍 **English and Arabic**: follows your Mac's language (or set it per app in System Settings › General › Language & Region). Arabic is right-to-left and uses the thmanyah sans typeface.
- 🔒 **Private**: no account, no tracking, no internet. Everything stays on your Mac.

## 📸 Screenshots

| Menu bar | Heads-up before a break |
|:---:|:---:|
| <img src="screenshots/menubar.png" width="160"> | <img src="screenshots/warning.png" width="360"> |

| Stretch break | Break finished |
|:---:|:---:|
| <img src="screenshots/stretch.png" width="380"> | <img src="screenshots/done.png" width="380"> |

| Settings | Welcome screen |
|:---:|:---:|
| <img src="screenshots/settings.png" width="380"> | <img src="screenshots/onboarding1.png" width="380"> |

| "Are you still here?" |
|:---:|
| <img src="screenshots/question.png" width="380"> |

| Prayer reminders (optional) | Prayer card |
|:---:|:---:|
| <img src="screenshots/prayers.png" width="380"> | <img src="screenshots/prayer-card.png" width="320"> |

The menu bar icon slowly falls asleep as the break gets closer:

<img src="screenshots/menuicon-0.png" height="28"> <img src="screenshots/menuicon-1.png" height="28"> <img src="screenshots/menuicon-2.png" height="28"> <img src="screenshots/menuicon-3.png" height="28"> <img src="screenshots/menuicon-4.png" height="28">

---

## 💻 Install on your Mac

Works on **macOS 14 (Sonoma) or newer**, on Apple Silicon and Intel Macs.

### ⬇️ Download (easiest, no Xcode needed)

1. **[Download Blinky.zip](https://github.com/AhmedGamalSaiid/Blinky-app/releases/latest/download/Blinky.zip)** from the [latest release](https://github.com/AhmedGamalSaiid/Blinky-app/releases/latest).
2. Double-click the zip to unzip it, then drag **Blinky.app** into your **Applications** folder.
3. Open Blinky. The first time, macOS shows a warning because the app isn't notarized by Apple:
   - Click **Done** on the warning.
   - Open **System Settings › Privacy & Security**, scroll down, and click **Open Anyway** next to Blinky.
   - Click **Open** to confirm. You only do this once.

   Or run this once in Terminal instead:
   ```bash
   xattr -dr com.apple.quarantine /Applications/Blinky.app
   ```
4. Blinky's eye appears in your menu bar. Done! 🎉

### 🔨 Build it yourself

You need **Xcode 16 or newer**, free from the [Mac App Store](https://apps.apple.com/app/xcode/id497799835).
The Arabic font isn't in the repo (its license forbids it), so a self-built app shows Arabic in the system font; the download above includes it.

#### Option A: Xcode

1. Download the code: click the green **Code** button on this page, then **Download ZIP**, and unzip it.
   Or, if you use Git:
   ```bash
   git clone https://github.com/AhmedGamalSaiid/Blinky-app.git
   ```
2. Double-click **`Blinky.xcodeproj`** to open it in Xcode.
3. Press **▶ Run** (or `⌘ R`).
4. Blinky's eye appears in your menu bar. Done! 🎉

#### Option B: Terminal (install into Applications)

Open **Terminal**, then run these one by one:

```bash
git clone https://github.com/AhmedGamalSaiid/Blinky-app.git
```

```bash
cd Blinky-app
```

```bash
xcodebuild -project Blinky.xcodeproj -scheme Blinky -configuration Release -derivedDataPath build build
```

```bash
cp -R build/Build/Products/Release/Blinky.app /Applications/
```

```bash
open /Applications/Blinky.app
```

> **Tip:** If `xcodebuild` complains about "Command Line Tools", run this once and try again:
> ```bash
> sudo xcode-select -s /Applications/Xcode.app
> ```

### Start Blinky automatically

Open Blinky's **Settings** from the menu bar and turn on **Launch at login**.
This works best when the app is in your **Applications** folder.

---

## 🧭 How to use it

1. **Just work.** Blinky counts only your *active* screen time.
2. **When the break starts**, look out of a window or across the room for 20 seconds.
   The break closes by itself.
3. **Busy right now?** Click **Snooze 5 min**, or **Skip**, or press **Esc**.
4. **Click the eye in the menu bar** to see the time left and your streak, **Start break now**,
   **Pause** (30 minutes, 1 hour, or until resumed), or open **Settings**.

### Settings

- ⏱️ Change how often breaks happen and how long they last.
- 🔊 Chime at the start and end of a break.
- 🔔 Heads-up 10 seconds before, stretch breaks, daily streak: each can be turned off.
- 🎩 **Serious mode** turns off all the jokes.
- 🕌 Prayer reminders: calculation method, Asr method, and up to 30 minutes of adjustment per prayer.
- 🚀 Launch at login.

Blinky also follows your Mac's light/dark mode, accent color, **Reduce Motion** and **VoiceOver**.

### Prayer reminders

Turn on **Prayer reminders** in Settings, then choose **Use my location** or enter your coordinates yourself.

1. **When the prayer begins**: "It's time for Dhuhr."
2. **30 minutes later** (20 for Maghrib, 60 for Jumu'ah): "Have you prayed Dhuhr?"
3. **20 minutes before its time ends**: one last reminder, with the minutes left.

Answer **Yes, I prayed** at any point, or mark it from the menu (you can undo it there), and the rest are skipped.
Each one is a notification plus an illustrated card, with Blinky in a cap with prayer beads and a mat. The card stays for
30 seconds; click it to close it. It waits for a touch of the mouse or keyboard, so it never plays to an empty desk, and returns
if a break or a lock interrupts it. If you were away, you only get the one that still fits. During calls and full-screen
video it's a silent notification, and the card waits until you're done.

Times are calculated on your Mac with the method used in your region. Mosques can differ by a few minutes, so
adjust each prayer to match yours. Above about 48° latitude, Fajr and Isha are estimates for part of the year, and
near the poles Blinky says so instead of showing times it can't trust. Isha lasts until dawn, so its last
reminder comes about 20 minutes before Fajr. How the timings were chosen: [`docs/research/prayer-times.md`](docs/research/prayer-times.md).

---

## ❓ FAQ

**Does it collect any data?**
No. Blinky never connects to the internet. Your settings and streak are saved only on your Mac.

**Why would it ask for my location?**
Only for prayer reminders, and only when you press the button in Settings. Blinky asks macOS once for an approximate
location, rounds it to about 11 km, saves it on your Mac, and stops using location services. macOS itself may go online
to find where you are; to avoid that, enter your coordinates instead.

**Will it pop up during a meeting or a movie?**
No. During full-screen video, slideshows or calls it sends one quiet notification instead.

**How do I quit it?**
Click the eye in the menu bar and choose **Quit Blinky** (or press `⌘ Q`).

**How do I uninstall it?**
Quit Blinky and drag **Blinky.app** from **Applications** to the Trash.

---

## 🛠️ For developers

<details>
<summary>Tests, project layout, jokes and videos</summary>

### Run the tests

```bash
xcodebuild -project Blinky.xcodeproj -scheme Blinky -derivedDataPath build test
```

The tests cover the timer logic (warning, break, typing hold, idle question and pause, leaving at any point, stretch break, snooze), the streak,
and that every message stays one short line. They also cover the prayer reminders: which one is due, and the calculated times
against published timetables for Cairo, Makkah and London, including Ramadan's later Isha at Umm al-Qura.

### Edit the jokes

Everything Blinky says is in [`Blinky/Messages.swift`](Blinky/Messages.swift). Keep each line short and kind;
a test checks the length. Arabic translations live in [`Blinky/Localizable.xcstrings`](Blinky/Localizable.xcstrings);
a test fails if a joke has no Arabic version.

The Arabic font files go in `Blinky/Fonts/` (`thmanyahsans-Regular/Medium/Bold.otf`). Their license allows shipping
them inside the app but not redistributing the files, so they are git-ignored; without them Arabic falls back to the
system font.

### Project layout

| Path | What it is |
|---|---|
| `Blinky/BreakClock.swift` | Timer and streak logic (unit tested) |
| `Blinky/AppModel.swift` | The app's brain: tick, sleep/lock/idle, breaks, snooze, sounds |
| `Blinky/FocusGuard.swift` | Detects full-screen video, slideshows and calls, and your last real input |
| `Blinky/PrayerClock.swift` | Which prayer reminder is due (unit tested) |
| `Blinky/PrayerTimetable.swift` | Prayer times, calculated on the Mac (unit tested) |
| `Blinky/PrayerScene.swift` | The illustrated prayer cards: skies, mosque and what moves when |
| `Blinky/PrayerProps.swift` | Blinky's cap, prayer beads and mat |
| `Blinky/PrayerReminders.swift` | Prayer location and notifications |
| `Blinky/PrayerViews.swift` | Prayer part of Settings and the answer window |
| `docs/research/` | The evidence behind the breaks and the prayer timings |
| `Blinky/BlinkyView.swift` | The mascot (drawn in code) and the menu bar icon |
| `Blinky/Overlay.swift` | Break overlay and the heads-up bubble |
| `Blinky/SettingsView.swift` | Settings, onboarding, launch at login |
| `Blinky/Messages.swift` | Every line of text |
| `Blinky/Localizable.xcstrings` | Arabic translations |
| `Blinky/Typography.swift` | Arabic font, right-to-left and digits |
| `BlinkyTests/` | Unit tests |
| `video/` | Remotion project for the onboarding, "Are you still here?" and promo videos |
| `tools/` | App icon renderer and screenshot script |

### Dependency

[Adhan Swift](https://github.com/batoulapps/adhan-swift) 1.5.0 (MIT), pinned exactly, calculates the prayer times. Xcode downloads it
on the first build. Its licence ships inside the app.

### Videos (Remotion)

```bash
cd video && npm install && npm run render
```

### Screenshots and app icon

```bash
tools/screenshots.sh
```

`tools/render-icon.sh` redraws the app icon from the mascot's drawing code.

</details>

---

<div align="center">

Made with 💙 for tired eyes.

</div>
