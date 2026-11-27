import 'dart:convert';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

class NotificationService {
  static final NotificationService instance = NotificationService._();

  NotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
  FlutterLocalNotificationsPlugin();

  bool _initialized = false;

  static const String _channelId = 'attentio_alarm_channel_v3';
  static const String _channelName = 'Attentio Alarms';

  // FIX: this method was outside the class, so `_plugin` was not accessible.
  AndroidFlutterLocalNotificationsPlugin? getAndroidPlugin() {
    return _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
  }

  Future<void> openNotificationSettings() async {
    await init();
    // app_settings package home_screen mein directly use ho raha hai
  }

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

    final android = getAndroidPlugin();
    if (android == null) return false;

    final notificationGranted = await android.requestNotificationsPermission();

    var exactGranted = await android.canScheduleExactNotifications();
    if (exactGranted != true) {
      await android.requestExactAlarmsPermission();
      exactGranted = await android.canScheduleExactNotifications();
    }

    // Full Screen Intent Permission (Android 14+)
    await android.requestFullScreenIntentPermission();

    return (notificationGranted ?? false) && (exactGranted == true);
  }

  Future<bool> canScheduleExactAlarms() async {
    await init();

    final android = getAndroidPlugin();
    if (android == null) return false;

    final notificationsEnabled = await android.areNotificationsEnabled();
    final exactAllowed = await android.canScheduleExactNotifications();

    return notificationsEnabled == true && exactAllowed == true;
  }

  int _notificationId(int alarmId, int suffix) =>
      alarmId + (suffix + 1) * 100000000;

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

    if (!await canScheduleExactAlarms()) {
      throw StateError(
        'Android notification or exact-alarm permission is not enabled.',
      );
    }

    await cancel(id);

    final payload = jsonEncode({
      'id': id,
      'domain': domain,
      'soundId': soundId,
      'label': label,
      'customSoundPath': customSoundPath,
      'repeatDays': repeatDays,
    });

    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        _channelName,
        channelDescription: 'AttentioClock learning alarm notifications',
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

    final now = tz.TZDateTime.now(tz.local);

    final validDays = repeatDays
        .where((day) => day >= 0 && day <= 6)
        .toSet()
        .toList()
      ..sort();

    if (validDays.isEmpty) {
      var scheduledDate = tz.TZDateTime(
        tz.local,
        now.year,
        now.month,
        now.day,
        hour,
        minute,
      );

      if (!scheduledDate.isAfter(now)) {
        scheduledDate = scheduledDate.add(const Duration(days: 1));
      }

      await _plugin.zonedSchedule(
        _notificationId(id, 7),
        'AttentioClock',
        label.isEmpty ? 'Time to learn!' : label,
        scheduledDate,
        details,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        // Remove the next line if you use flutter_local_notifications 19+
        uiLocalNotificationDateInterpretation:
        UILocalNotificationDateInterpretation.absoluteTime,
        payload: payload,
      );

      return;
    }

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
        _notificationId(id, dayIndex),
        'AttentioClock',
        label.isEmpty ? 'Time to learn!' : label,
        nextOccurrence,
        details,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        // Remove the next line if you use flutter_local_notifications 19+
        uiLocalNotificationDateInterpretation:
        UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
        payload: payload,
      );
    }
  }

  Future<void> cancel(int id) async {
    await init();
    await _plugin.cancel(id);
    for (var suffix = 0; suffix <= 7; suffix++) {
      await _plugin.cancel(_notificationId(id, suffix));
    }
  }
}