import 'dart:convert';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

/// Schedules exact Android notifications that launch the alarm activity using
/// a full-screen intent. Android still controls whether full-screen launch is
/// permitted (especially on Android 14+ and by device manufacturers).
class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;
  static const String _channelId = 'attentio_alarm_channel_v6';
  static const String _channelName = 'AttentioClock alarms';

  /// A repeating alarm needs a different OS notification ID for each weekday.
  /// The original app alarm ID is kept in the payload and in local storage.
  int _weekdayNotificationId(int alarmId, int weekdayIndex) =>
      (alarmId * 8) + weekdayIndex + 1;

  Future<void> init({
    void Function(NotificationResponse)? onTap,
  }) async {
    if (_initialized) return;

    tz_data.initializeTimeZones();
    final timezoneInfo = await FlutterTimezone.getLocalTimezone();
    tz.setLocalLocation(tz.getLocation(timezoneInfo.identifier));

    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/launcher_icon'),
    );

    await _plugin.initialize(
      settings,
      onDidReceiveNotificationResponse: onTap,
    );
    _initialized = true;
  }

  Future<NotificationAppLaunchDetails?> getLaunchDetails() async {
    await init();
    return _plugin.getNotificationAppLaunchDetails();
  }

  Future<bool> requestPermissions() async {
    await init();
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (android == null) return false;

    final notificationsGranted = await android.requestNotificationsPermission();

    var exactGranted = await android.canScheduleExactNotifications();
    if (exactGranted != true) {
      await android.requestExactAlarmsPermission();
      exactGranted = await android.canScheduleExactNotifications();
    }

    // On Android versions that support this API, ask the user to allow
    // full-screen alarm notifications. The OS may still restrict this.
    await android.requestFullScreenIntentPermission();

    return (notificationsGranted ?? false) && exactGranted == true;
  }

  Future<bool> canScheduleExactAlarms() async {
    await init();
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (android == null) return false;

    final notificationsEnabled = await android.areNotificationsEnabled();
    final exactAllowed = await android.canScheduleExactNotifications();
    return notificationsEnabled == true && exactAllowed == true;
  }

  Future<void> schedule({
    required int id,
    required int hour,
    required int minute,
    required String domain,
    required String soundId,
    required String label,
    String? customSoundPath,
    List<int> repeatDays = const <int>[],
  }) async {
    await init();

    if (hour < 0 || hour > 23 || minute < 0 || minute > 59) {
      throw ArgumentError('Invalid alarm time: $hour:$minute');
    }

    if (!await canScheduleExactAlarms()) {
      throw StateError(
        'Notifications or exact-alarm permission is disabled. '
        'Enable them in Android Settings and try again.',
      );
    }

    await cancel(id);

    final validDays = repeatDays
        .where((day) => day >= 0 && day <= 6)
        .toSet()
        .toList()
      ..sort();

    final payload = jsonEncode({
      'id': id,
      'domain': domain,
      'soundId': soundId,
      'label': label,
      'customSoundPath': customSoundPath,
      'repeatDays': validDays,
    });

    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        _channelName,
        channelDescription:
            'Exact AttentioClock alarms and full-screen ringing screen',
        importance: Importance.max,
        priority: Priority.max,
        category: AndroidNotificationCategory.alarm,
        fullScreenIntent: true,
        playSound: true,
        enableVibration: true,
        visibility: NotificationVisibility.public,
        autoCancel: true,
        ongoing: false,
        showWhen: true,
      ),
    );

    final now = tz.TZDateTime.now(tz.local);

    if (validDays.isEmpty) {
      var next = tz.TZDateTime(
        tz.local,
        now.year,
        now.month,
        now.day,
        hour,
        minute,
      );
      if (!next.isAfter(now)) {
        next = next.add(const Duration(days: 1));
      }

      await _plugin.zonedSchedule(
        id,
        'AttentioClock',
        label.isEmpty ? 'Time to learn!' : label,
        next,
        details,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        payload: payload,
      );
      return;
    }

    // AlarmModel uses Monday=0 ... Sunday=6. DateTime.weekday uses
    // Monday=1 ... Sunday=7.
    for (final dayIndex in validDays) {
      final targetWeekday = dayIndex + 1;
      tz.TZDateTime? nextOccurrence;

      for (var offset = 0; offset <= 7; offset++) {
        final candidate = tz.TZDateTime(
          tz.local,
          now.year,
          now.month,
          now.day + offset,
          hour,
          minute,
        );
        if (candidate.weekday == targetWeekday && candidate.isAfter(now)) {
          nextOccurrence = candidate;
          break;
        }
      }

      if (nextOccurrence == null) continue;

      await _plugin.zonedSchedule(
        _weekdayNotificationId(id, dayIndex),
        'AttentioClock',
        label.isEmpty ? 'Time to learn!' : label,
        nextOccurrence,
        details,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
        payload: payload,
      );
    }
  }

  Future<void> showFullScreenNotification({
    required int id,
    required String domain,
    required String soundId,
    required String label,
    String? customSoundPath,
  }) async {
    await init();
    final payload = jsonEncode({
      'id': id,
      'domain': domain,
      'soundId': soundId,
      'label': label,
      'customSoundPath': customSoundPath,
    });

    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        _channelName,
        channelDescription: 'AttentioClock alarm ringing',
        importance: Importance.max,
        priority: Priority.max,
        category: AndroidNotificationCategory.alarm,
        fullScreenIntent: true,
        playSound: true,
        enableVibration: true,
        visibility: NotificationVisibility.public,
        autoCancel: true,
        ongoing: false,
      ),
    );

    await _plugin.show(
      id,
      'AttentioClock',
      label.isEmpty ? 'Time to learn!' : label,
      details,
      payload: payload,
    );
  }

  Future<void> cancel(int id) async {
    await init();
    await _plugin.cancel(id);
    // Cancel every weekday slot too; this is harmless for one-time alarms.
    for (var day = 0; day < 7; day++) {
      await _plugin.cancel(_weekdayNotificationId(id, day));
    }
  }

  Future<void> cancelAll() async {
    await init();
    await _plugin.cancelAll();
  }
}
