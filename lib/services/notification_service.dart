
import 'dart:convert';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import 'native_alarm_controller.dart';

class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
  FlutterLocalNotificationsPlugin();

  bool _initialized = false;

  static const String _channelId = 'attentio_alarm_channel_v6';
  static const String _channelName = 'AttentioClock alarms';

  // Alarm IDs are generated in the range 1–99999.
  // Weekday notification IDs use a separate range.
  int _weekdayNotificationId(int alarmId, int weekdayIndex) {
    if (alarmId < 0 || alarmId > 99999 ||
        weekdayIndex < 0 || weekdayIndex > 6) {
      throw ArgumentError('Invalid alarm or weekday ID.');
    }

    return 1000000 + (alarmId * 7) + weekdayIndex;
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

    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();

    if (android == null) return false;

    final notificationsGranted =
    await android.requestNotificationsPermission();

    var exactGranted = await android.canScheduleExactNotifications();

    if (exactGranted != true) {
      await android.requestExactAlarmsPermission();
      exactGranted = await android.canScheduleExactNotifications();
    }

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

    if (id < 0 || id > 99999) {
      throw ArgumentError('Invalid alarm ID: $id');
    }

    if (hour < 0 || hour > 23 || minute < 0 || minute > 59) {
      throw ArgumentError('Invalid alarm time: $hour:$minute');
    }

    if (!await canScheduleExactAlarms()) {
      throw StateError(
        'Notifications or exact-alarm permission is disabled. '
            'Enable them in Android Settings and try again.',
      );
    }

    final validDays = repeatDays
        .where((day) => day >= 0 && day <= 6)
        .toSet()
        .toList()
      ..sort();

    await cancel(id);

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
        playSound: false,
        enableVibration: true,
        visibility: NotificationVisibility.public,
        autoCancel: true,
        ongoing: false,
        showWhen: true,
      ),
    );

    final now = tz.TZDateTime.now(tz.local);

    try {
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
      } else {
        // AlarmModel: Monday=0 ... Sunday=6.
        // DateTime.weekday: Monday=1 ... Sunday=7.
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

            if (candidate.weekday == targetWeekday &&
                candidate.isAfter(now)) {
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

      // Schedule the native alarm that plays the looping WAV.
      await NativeAlarmController.instance.scheduleAlarm(
        id: id,
        hour: hour,
        minute: minute,
        repeatDays: validDays,
        soundId: soundId,
        customSoundPath: customSoundPath,
      );
    } catch (error) {
      await _cancelNotificationsOnly(id);

      try {
        await NativeAlarmController.instance.cancelAlarm(id);
      } catch (_) {
        // Preserve the original scheduling error.
      }

      rethrow;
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
        playSound: false,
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

  Future<void> _cancelNotificationsOnly(int id) async {
    await _plugin.cancel(id);

    for (var day = 0; day < 7; day++) {
      await _plugin.cancel(_weekdayNotificationId(id, day));
    }
  }

  Future<void> cancel(int id) async {
    await init();

    await _cancelNotificationsOnly(id);

    await NativeAlarmController.instance.cancelAlarm(id);
  }

  Future<void> cancelAll() async {
    await init();

    await _plugin.cancelAll();

    await NativeAlarmController.instance.cancelAllAlarms();
  }
}
