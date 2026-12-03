
import 'package:flutter/services.dart';

class NativeAlarmController {
  NativeAlarmController._();

  static final NativeAlarmController instance =
  NativeAlarmController._();

  static const MethodChannel _channel =
  MethodChannel('com.muqaddas.attentio_clock/alarm');

  Future<bool> scheduleAlarm({
    required int id,
    required int hour,
    required int minute,
    required List<int> repeatDays,
    required String soundId,
    String? customSoundPath,
  }) async {
    if (id < 0 || id > 99999) {
      throw ArgumentError('Invalid alarm ID: $id');
    }

    if (hour < 0 || hour > 23) {
      throw ArgumentError('Invalid alarm hour: $hour');
    }

    if (minute < 0 || minute > 59) {
      throw ArgumentError('Invalid alarm minute: $minute');
    }

    if (repeatDays.any((day) => day < 0 || day > 6)) {
      throw ArgumentError('Repeat days must be between 0 and 6.');
    }

    // Flutter: Monday = 0 ... Sunday = 6
    // Native: Monday = 1 ... Sunday = 7
    final nativeRepeatDays = repeatDays
        .toSet()
        .map((day) => day + 1)
        .toList();

    final bool? scheduled =
    await _channel.invokeMethod<bool>('scheduleAlarm', {
      'alarmId': id,
      'hour': hour,
      'minute': minute,
      'repeatDays': nativeRepeatDays,
      'soundId': soundId,
      'customSoundPath': customSoundPath,
    });

    if (scheduled != true) {
      throw StateError(
        'Android could not schedule alarm $id. '
            'Check exact alarm permission.',
      );
    }

    return true;
  }

  Future<void> cancelAlarm(int id) async {
    await _channel.invokeMethod('cancelAlarm', {
      'alarmId': id,
    });
  }

  Future<void> cancelAllAlarms() async {
    await _channel.invokeMethod('cancelAllAlarms');
  }

  Future<bool> canScheduleExactAlarms() async {
    return await _channel.invokeMethod<bool>(
      'canScheduleExactAlarms',
    ) ??
        false;
  }

  Future<void> requestExactAlarmPermission() async {
    await _channel.invokeMethod('requestExactAlarmPermission');
  }

  Future<String> getDiagnostics() async {
    return await _channel.invokeMethod<String>('getDiagnostics') ??
        'No information available.';
  }

  Future<void> openBatterySettings() async {
    await _channel.invokeMethod('openBatterySettings');
  }

  Future<bool> canDrawOverlays() async {
    return await _channel.invokeMethod<bool>('canDrawOverlays') ?? false;
  }

  Future<void> requestOverlayPermission() async {
    await _channel.invokeMethod('requestOverlayPermission');
  }

  Future<bool> canUseFullScreenIntent() async {
    return await _channel.invokeMethod<bool>(
      'canUseFullScreenIntent',
    ) ??
        false;
  }

  Future<void> requestFullScreenIntentPermission() async {
    await _channel.invokeMethod(
      'requestFullScreenIntentPermission',
    );
  }

  Future<bool> canPostNotifications() async {
    return await _channel.invokeMethod<bool>(
      'canPostNotifications',
    ) ??
        false;
  }

  Future<void> openNotificationSettings() async {
    await _channel.invokeMethod('openNotificationSettings');
  }

  Future<void> startAlarm({
    required String soundId,
    String? customSoundPath,
  }) async {
    await _channel.invokeMethod('startAlarm', {
      'soundId': soundId,
      'customSoundPath': customSoundPath,
    });
  }

  Future<void> muteAlarm() async {
    await _channel.invokeMethod('muteAlarm');
  }

  Future<void> resumeAlarm() async {
    await _channel.invokeMethod('resumeAlarm');
  }

  Future<void> stopAlarm() async {
    await _channel.invokeMethod('stopAlarm');
  }
}
