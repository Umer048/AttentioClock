
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'native_alarm_controller.dart';

class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
  FlutterLocalNotificationsPlugin();

  static const String _channelId = 'attentio_alarm_channel_v6';
  static const String _channelName = 'AttentioClock Alarms';

  bool _initialized = false;

  Future<void> init({
    void Function(NotificationResponse)? onTap,
  }) async {
    if (_initialized) return;

    const androidSettings =
    AndroidInitializationSettings('@mipmap/ic_launcher');

    const darwinSettings = DarwinInitializationSettings();

    const initializationSettings = InitializationSettings(
      android: androidSettings,
      iOS: darwinSettings,
    );

    await _plugin.initialize(
      initializationSettings,
      onDidReceiveNotificationResponse: onTap,
    );

    _initialized = true;
  }

  Future<NotificationAppLaunchDetails?> getLaunchDetails() async {
    return _plugin.getNotificationAppLaunchDetails();
  }

  Future<bool> requestPermissions() async {
    try {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();

      if (android == null) return true;

      final controller = NativeAlarmController.instance;

      // Request Android notification permission if needed.
      await android.requestNotificationsPermission();

      final notificationsAllowed =
      await controller.canPostNotifications();

      if (!notificationsAllowed) {
        return false;
      }

      // Check exact alarm permission through native Android.
      final exactAlarmAllowed =
      await controller.canScheduleExactAlarms();

      if (!exactAlarmAllowed) {
        // Opens Android's Alarms & Reminders permission screen.
        await controller.requestExactAlarmPermission();

        // User must enable it and try saving the alarm again.
        return false;
      }

      return true;
    } catch (e) {
      print('Alarm permission request failed: $e');
      return false;
    }
  }

  Future<bool> canScheduleExactAlarms() async {
    try {
      return await NativeAlarmController.instance
          .canScheduleExactAlarms();
    } catch (e) {
      print('Exact alarm permission check failed: $e');
      return false;
    }
  }

  Future<bool> canUseFullScreenIntent() async {
    try {
      return await NativeAlarmController.instance
          .canUseFullScreenIntent();
    } on PlatformException catch (e) {
      print('Full-screen permission check failed: ${e.message}');
      return false;
    } catch (e) {
      print('Full-screen permission check failed: $e');
      return false;
    }
  }

  Future<void> requestFullScreenIntentPermission() async {
    try {
      final allowed = await canUseFullScreenIntent();

      if (!allowed) {
        await NativeAlarmController.instance
            .requestFullScreenIntentPermission();
      }
    } catch (e) {
      print('Could not request full-screen permission: $e');
    }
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
    if (id < 0 || id > 99999) {
      throw ArgumentError('Invalid alarm ID');
    }

    if (hour < 0 || hour > 23) {
      throw ArgumentError('Invalid alarm hour');
    }

    if (minute < 0 || minute > 59) {
      throw ArgumentError('Invalid alarm minute');
    }

    if (repeatDays.any((day) => day < 0 || day > 6)) {
      throw ArgumentError('Repeat days must be between 0 and 6.');
    }

    final validRepeatDays = repeatDays.toSet().toList();

    final hasPermissions = await requestPermissions();

    if (!hasPermissions) {
      throw Exception(
        'Please enable Notifications and Alarms & Reminders, '
            'return to AttentioClock, and save the alarm again.',
      );
    }

    if (!_initialized) {
      await init();
    }

    // Native Android is the only alarm scheduler.
    // Remove any old Flutter notifications for this alarm.
    await _cancelNotificationsOnly(id);

    await NativeAlarmController.instance.scheduleAlarm(
      id: id,
      hour: hour,
      minute: minute,
      repeatDays: validRepeatDays,
      soundId: soundId,
      customSoundPath: customSoundPath,
    );
  }

  // Retained for compatibility with existing callers.
  // Do not call this for alarms already handled by AlarmReceiver.
  Future<void> showFullScreenNotification({
    required int id,
    required String domain,
    required String soundId,
    required String label,
    String? customSoundPath,
  }) async {
    if (!_initialized) {
      await init();
    }

    final payload = jsonEncode({
      'id': id,
      'domain': domain,
      'soundId': soundId,
      'label': label,
      'customSoundPath': customSoundPath,
    });

    const androidDetails = AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription: 'AttentioClock alarm notifications',
      importance: Importance.max,
      priority: Priority.max,
      category: AndroidNotificationCategory.alarm,
      fullScreenIntent: true,
      playSound: false,
      ongoing: true,
      autoCancel: false,
    );

    const notificationDetails = NotificationDetails(
      android: androidDetails,
    );

    await _plugin.show(
      id,
      'AttentioClock',
      label.isEmpty ? 'Your alarm is ringing' : label,
      notificationDetails,
      payload: payload,
    );
  }

  Future<void> _cancelNotificationsOnly(int alarmId) async {
    await _plugin.cancel(alarmId);

    for (int weekday = 0; weekday < 7; weekday++) {
      final notificationId = 1000000 + (alarmId * 7) + weekday;
      await _plugin.cancel(notificationId);
    }
  }

  Future<void> cancel(int id) async {
    if (id < 0 || id > 99999) return;

    await _cancelNotificationsOnly(id);
    await NativeAlarmController.instance.cancelAlarm(id);
  }

  Future<void> cancelAll() async {
    await _plugin.cancelAll();
    await NativeAlarmController.instance.cancelAllAlarms();
  }
}
