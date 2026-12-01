
import 'package:flutter/services.dart';

class NativeAlarmController {
  NativeAlarmController._();

  static final NativeAlarmController instance =
  NativeAlarmController._();

  static const MethodChannel _channel =
  MethodChannel('com.muqaddas.attentio_clock/alarm');

  Future<void> scheduleAlarm({
    required int id,
    required int hour,
    required int minute,
    required List<int> repeatDays,
    required String soundId,
    String? customSoundPath,
  }) async {
    // Flutter: Monday = 0 ... Sunday = 6
    // Android: Sunday = 1 ... Saturday = 7
    final List<int> nativeRepeatDays = repeatDays
        .map((day) => day == 6 ? 1 : day + 2)
        .toList();

    await _channel.invokeMethod('scheduleAlarm', {
      'alarmId': id,
      'hour': hour,
      'minute': minute,
      'repeatDays': nativeRepeatDays,
      'soundId': soundId,
      'customSoundPath': customSoundPath,
    });
  }

  Future<void> cancelAlarm(int id) async {
    await _channel.invokeMethod('cancelAlarm', {
      'alarmId': id,
    });
  }

  Future<void> cancelAllAlarms() async {
    await _channel.invokeMethod('cancelAllAlarms');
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
