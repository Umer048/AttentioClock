<div align="center">

<img src="docs/images/banner.png" alt="AttentioClock: wake up with a clear mind" width="100%">

<br><br>

[![Flutter](https://img.shields.io/badge/Flutter-Dart-D61C34?style=for-the-badge&logo=flutter&logoColor=white&labelColor=0D0709)](https://flutter.dev)
[![Kotlin](https://img.shields.io/badge/Kotlin-Alarm%20Engine-8F1829?style=for-the-badge&logo=kotlin&logoColor=white&labelColor=0D0709)](https://kotlinlang.org)
[![Android](https://img.shields.io/badge/Platform-Android-C9A66B?style=for-the-badge&logo=android&logoColor=white&labelColor=0D0709)](#-getting-started)
[![Offline](https://img.shields.io/badge/Works-Offline-D61C34?style=for-the-badge&labelColor=0D0709)](#-features)
[![University](https://img.shields.io/badge/University%20of%20Chakwal-CS%20Project-8F1829?style=for-the-badge&labelColor=0D0709)](#-author)

### The alarm that doesn't stop until your mind is awake. ⏰📖🧠

[**⬇️ Download the APK**](https://github.com/Umer048/AttentioClock/releases/latest) &nbsp;•&nbsp; [**📸 Screenshots**](#-screenshots) &nbsp;•&nbsp; [**🚀 Run it yourself**](#-getting-started)

</div>

---

## ✨ What is AttentioClock?

Most of us have switched off an alarm half-asleep and woken up an hour late. A normal alarm needs one tap to stop, so it is easy to beat.

**AttentioClock** is an Android alarm app with one rule:

> **You cannot stop the alarm until you read a short passage and answer 3 quiz questions correctly.**

Reading and thinking wake the mind up. A wrong answer or a timeout loads a **brand new passage** and restarts the quiz, so guessing does not work. 😈

---

## 🎬 How it works

<div align="center">
<img src="docs/images/flow_strip.png" alt="AttentioClock flow: set the alarm, it rings, read the passage, answer 3 questions, alarm stops" width="100%">
</div>

1. **Set the alarm.** Choose the time, the category (Islamic, Motivation, Sports or More), the repeat days and the sound.
2. **It rings.** At the exact minute, even with the phone locked, the screen turns on and the ringing screen opens.
3. **Read the passage.** The sound is muted for up to 2 minutes while you read.
4. **Answer 3 questions.** Four options each and 60 seconds per question. Green means correct, red means wrong.
5. **Alarm stops.** Only after all 3 answers are correct.

---

## 📸 Screenshots

<div align="center">
<table>
  <tr>
    <td align="center"><img src="docs/images/welcome.png" width="190"><br><sub><b>Welcome</b></sub></td>
    <td align="center"><img src="docs/images/home_empty.png" width="190"><br><sub><b>Home</b></sub></td>
    <td align="center"><img src="docs/images/create.png" width="190"><br><sub><b>Create alarm</b></sub></td>
    <td align="center"><img src="docs/images/timepicker.png" width="190"><br><sub><b>Time picker</b></sub></td>
  </tr>
  <tr>
    <td align="center"><img src="docs/images/sound.png" width="190"><br><sub><b>Alarm sound</b></sub></td>
    <td align="center"><img src="docs/images/home_alarm.png" width="190"><br><sub><b>Alarm list</b></sub></td>
    <td align="center"><img src="docs/images/permissions.png" width="190"><br><sub><b>Permissions</b></sub></td>
    <td align="center"><img src="docs/images/delete.png" width="190"><br><sub><b>Delete alarm</b></sub></td>
  </tr>
  <tr>
    <td align="center"><img src="docs/images/ringing.png" width="190"><br><sub><b>Alarm ringing</b></sub></td>
    <td align="center"><img src="docs/images/passage.png" width="190"><br><sub><b>Read the passage</b></sub></td>
    <td align="center"><img src="docs/images/q1.png" width="190"><br><sub><b>Quiz question</b></sub></td>
    <td align="center"><img src="docs/images/q1_wrong.png" width="190"><br><sub><b>Wrong answer: new passage</b></sub></td>
  </tr>
  <tr>
    <td align="center"><img src="docs/images/q1_ok.png" width="190"><br><sub><b>Correct answer</b></sub></td>
    <td align="center"><img src="docs/images/dismissed.png" width="190"><br><sub><b>Alarm dismissed</b></sub></td>
    <td></td>
    <td></td>
  </tr>
</table>
</div>

> Screenshots were captured on an Android emulator during development.

---

## 🔥 Features

| | |
|---|---|
| ⏰ **Smart alarms** | One-time and repeating alarms (Mon to Sun), with an ON/OFF switch and safe delete |
| 📖 **Wake-up challenge** | Read a passage (2 minute timer), then answer 3 questions (60 seconds each) |
| 🎯 **Three categories** | Islamic, Motivation, Sports, or **More** to mix all three |
| 🔁 **No guessing** | A wrong answer or a timeout loads a completely new passage and restarts the quiz |
| 🔒 **Rings when locked** | Turns the screen on and opens the ringing screen directly over the lock screen |
| 🔊 **Volume lock** | The alarm volume is set to maximum and the volume buttons are ignored on the alarm screens |
| 🚫 **Anti-skip design** | No stop button, back button disabled, and leaving the app makes the alarm ring again |
| 🎵 **Your sound** | 4 built-in tones with preview, or upload your own sound file |
| 🔄 **Restart-proof** | Alarms are restored after the phone restarts |
| ✈️ **Fully offline** | No internet, no login, no server. Everything is stored in the app |
| 🛡️ **Permission centre** | Shows the permission status and an ALARM TIPS guide for phone settings |

---

## 📚 Content library

All passages are stored inside the app as JSON, so nothing is downloaded.

| Category | Passages | Questions | Questions per passage |
|---|:---:|:---:|:---:|
| 🌙 Islamic | 65 | 195 | 3 |
| ⚡ Motivation | 70 | 210 | 3 |
| 🏀 Sports | 70 | 210 | 3 |
| **Total** | **205** | **615** | |

- Every question has **4 options**, an **explanation** and a **reference**.
- The correct answer is spread evenly across the four positions, and it is **not** simply the longest option.
- Passages are chosen from a **shuffled, saved queue** tracked by ID, so no passage repeats until all passages of a category have been shown.

---

## 🧠 How the alarm works under the hood

A Flutter screen cannot ring an alarm when the app is closed, so AttentioClock has a **native Kotlin alarm engine** next to the Flutter UI.

```mermaid
flowchart LR
    A([⏰ Set alarm]) --> B[Android AlarmManager]
    B --> C[AlarmReceiver]
    C --> D[Foreground service plays sound]
    C --> E[Screen turns on, ringing screen opens]
    E --> F[📖 Read passage]
    F --> G{🧠 3 correct answers?}
    G -- yes --> H([✅ Alarm stops])
    G -- "no / timeout" --> I[🔁 New passage]
    I --> G

    classDef red fill:#D61C34,stroke:#8F1829,color:#fff;
    classDef dark fill:#1E1215,stroke:#8F1829,color:#fff;
    class A,H red;
    class B,C,D,E,F,G,I dark;
```

<div align="center">
<img src="docs/images/architecture.png" alt="AttentioClock architecture: Flutter UI, Flutter services, MethodChannel bridge, native Android layer" width="85%">
</div>

| Part | What it does |
|---|---|
| `AlarmScheduler` | Registers exact alarm clocks with Android and works out the next ring time |
| `AlarmReceiver` | Runs at alarm time: saves the ringing alarm, starts the sound, shows the screen |
| `AlarmAudioService` | Foreground service that plays the alarm, locks the volume and recovers if the app is swiped away |
| `AlarmBootReceiver` | Restores all alarms after a phone restart |
| `MainActivity` | Bridge to Flutter and lock-screen display settings |

---

## 🛠️ Tech stack

| Area | Technology |
|---|---|
| UI and logic | **Flutter** (Dart) |
| Alarm engine | **Kotlin** (AlarmManager, BroadcastReceiver, foreground service) |
| Storage | `shared_preferences` and JSON assets |
| Sound | `audioplayers`, Android `MediaPlayer` |
| Packages | `file_picker`, `flutter_local_notifications`, `flutter_timezone`, `app_settings`, `flutter_volume_controller` |
| Tools | Android Studio, Flutter SDK, Gradle |

---

## 🗂️ Project structure

```text
AttentioClock/
├── lib/
│   ├── main.dart
│   ├── models/            alarm and passage models
│   ├── screens/           welcome, home, alarm editor, sound selection,
│   │                      ringing, passage, quiz, dismissed
│   └── services/          alarm manager, storage, audio, native controller,
│                          notifications, passages
├── assets/data/           islamic / motivation / sports  (passages.json)
├── android/app/src/main/
│   ├── kotlin/com/muqaddas/attentio_clock/
│   │   ├── MainActivity.kt
│   │   ├── AlarmScheduler.kt
│   │   ├── AlarmReceiver.kt
│   │   ├── AlarmAudioService.kt
│   │   ├── AlarmBootReceiver.kt
│   │   └── AlarmDiag.kt
│   ├── res/raw/           built-in alarm tones
│   └── AndroidManifest.xml
└── docs/images/           README images
```

---

## 🚀 Getting started

### Install the app (easiest)
1. Download the APK from the [**Releases**](https://github.com/Umer048/AttentioClock/releases/latest) page and open it on your Android phone.
2. Allow **Install unknown apps** if the phone asks.
3. Open AttentioClock and allow every permission it asks for.
4. Set the app's battery option to **Unrestricted**, and turn on **Autostart** if your phone has it.

### Run it from source
**You need:** [Flutter SDK](https://docs.flutter.dev/get-started/install), Android Studio, and an Android phone or emulator.

```bash
git clone https://github.com/Umer048/AttentioClock.git
cd AttentioClock
flutter pub get
flutter run
```

### Build a release APK
```bash
flutter build apk --release
```
The APK is created at `build/app/outputs/flutter-apk/app-release.apk`.

> **Tip:** when you change Kotlin files, run the app again fully. Hot reload does not apply native changes.

---

## 🔐 Permissions and phone settings

| Permission | Why it is needed |
|---|---|
| Notifications | Show the alarm notification |
| Alarms and reminders | Ring at the exact minute |
| Full-screen notifications | Open the ringing screen over the lock screen |
| Display over other apps | Open the ringing screen when the phone is locked |
| Foreground service (media playback) | Keep the alarm sound playing |
| Wake lock | Turn the screen on when the alarm rings |
| Vibrate | Vibration support |
| Boot completed | Restore alarms after a restart |

Some phone brands stop background apps to save battery, which can stop an alarm. For the most reliable alarm:

- Set AttentioClock's battery option to **Unrestricted**.
- Turn **Autostart** on, if your phone has it.
- Allow **Show on lock screen** and **pop-up windows from the background**, if your phone shows them.
- Do **not** swipe the app away from recent apps, and do not force stop it.
- Open the app once after restarting the phone.

The in-app **ALARM TIPS** button explains these settings too.

---

## 🧪 Testing

AttentioClock was tested on an **Android emulator** and on a **real Xiaomi phone running Android 16**. On the real phone, consecutive alarms rang on time with the phone locked and opened the ringing screen directly, after the app's battery option was set to **Unrestricted**.

---

## ⚠️ Known limitations

- Android only. There is no iOS version.
- On some phones the alarm may not ring on time unless battery restrictions are removed and Autostart is allowed.
- If the app is force-stopped or cleared by a cleaner app, the alarm will not ring.
- If Do Not Disturb or silent mode is set to block alarms, the phone can block the sound.
- No app can block the Home button. If the user leaves the app, the alarm keeps ringing.
- On some phones, swiping the app away from recent apps closes it completely and the alarm may stop.
- Passages and questions are in English only.

---

## 🗺️ Future Enhancements

- [ ] iOS version
- [ ] More categories and your own passages
- [ ] Urdu and other languages
- [ ] Wake-up streaks and statistics
- [ ] Difficulty levels and custom timers
- [ ] Cloud backup of alarms
- [ ] Light theme and accessibility improvements

---

## 🤝 Feedback

Found a bug or have an idea? Please [open an issue](https://github.com/Umer048/AttentioClock/issues). Tell me your phone model and Android version if an alarm did not ring. It helps a lot.

---

## 👩‍💻 Author

**Muqaddas Fatima**
Department of Computer Science, **University of Chakwal**
Instructor: Sir Nastalique Tariq

<div align="center">

<br>

**⭐ If AttentioClock helped you wake up, give this repo a star! ⭐**

<sub>Wake up with a clear mind.</sub>

</div>
