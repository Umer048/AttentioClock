# AttentioClock — repaired Flutter project

This folder contains your existing AttentioClock UI and passage data, with the alarm save/toggle flow connected to one scheduler.

## What was changed

- Removed the unused `android_alarm_manager_plus` callback path. It only printed a debug message and never started the ringing UI.
- Alarm creation/editing now schedules through `NotificationService`, the same scheduler used by the home-screen enable switch.
- Repeating alarms use a distinct Android notification ID for each weekday, so scheduling one day no longer overwrites another day.
- Cancelling/deleting an alarm cancels its one-time ID and all seven weekday IDs.
- Notification launch payloads are handled after the Flutter navigator is ready.
- Added Android full-screen alarm, exact-alarm, notification, wake-lock and reboot permissions.
- MainActivity is configured to show over the lock screen and turn the display on.
- Added the missing `assets/data/...` and `assets/sounds/` directories referenced by `pubspec.yaml`.
- Created a square, padded launcher/splash logo from the supplied clock-and-book artwork to avoid adaptive-icon cropping.
- Kept the existing AttentioClock screens, themes, passage JSON, and sound files.

## Open and run

1. Extract this project folder.
2. Open the project root (the folder containing `pubspec.yaml`) in Android Studio or VS Code.
3. Make sure Android Studio has a working Flutter SDK and Android SDK installed.
4. Run:

   ```bash
   flutter clean
   flutter pub get
   dart run flutter_launcher_icons
   flutter run
   ```

5. If Android Studio asks for the Flutter SDK path, set it in the IDE. Do not copy another computer's `android/local.properties`.

## Android permissions to enable on the test phone

On first save, the app requests notification permission, exact-alarm access, and full-screen-intent access where Android exposes those prompts.

If the phone does not show the prompts, open Android Settings → Apps → AttentioClock and check:

- Notifications: allowed
- Alarms & reminders / Schedule exact alarms: allowed
- Full-screen notifications: allowed (Android 14+ where available)
- Battery: allow background activity / unrestricted if the phone manufacturer offers that option

The names and availability of these settings vary by Android version and manufacturer. Some manufacturers (for example, aggressive battery managers) can delay background work unless the app is exempted.

## Important limitations

- Android decides whether a full-screen notification may launch over the lock screen. The manifest and notification request the capability; they cannot override a user's system setting, manufacturer restrictions, Do Not Disturb, or Android policy.
- Exact scheduling requires Android's exact-alarm permission. If it is revoked, alarms cannot be guaranteed exact until permission is restored.
- The Flutter audio/volume code runs when the ringing activity is started. Android does not let ordinary apps permanently lock the physical volume keys in every situation. The app requests maximum media volume while its ringing UI is active, but hardware keys, system policy, Bluetooth devices, and OEM restrictions may still affect audible volume.
- A notification can appear even when Android refuses to launch the full-screen activity. Test on the actual phone model and Android version.
- This project was inspected and patched from the supplied ZIP files, but it could not be compiled or run in this environment because the Flutter/Dart SDK is not installed here. Run the commands above and share the first build error if one appears.

## Test checklist

Use a real Android phone, not only an emulator:

1. Set an alarm 2–3 minutes ahead with the app open.
2. Repeat with the phone locked and screen off.
3. Repeat after pressing Home (app in background).
4. Test a repeating alarm on two selected weekdays.
5. Disable, re-enable, edit, and delete an alarm; verify old times no longer ring.
6. Reboot the phone and verify a repeating alarm remains scheduled.
7. Test the ringing sound and volume using the phone speaker and any connected Bluetooth device.
8. Verify the entire launcher icon is visible on the home screen and in the app drawer.
