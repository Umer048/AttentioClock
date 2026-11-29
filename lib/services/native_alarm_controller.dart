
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
    // Kotlin:  Monday = 1 ... Sunday = 7
    final nativeRepeatDays = repeatDays
        .map((day) => day + 1)
        .toList();

    await _channel.invokeMethod<bool>('scheduleAlarm', {
      'id': id,
      'hour': hour,
      'minute': minute,
      'repeatDays': nativeRepeatDays,
      'soundId': soundId,
      'customSoundPath': customSoundPath,
    });
  }

  Future<void> cancelAlarm(int id) async {
    await _channel.invokeMethod<bool>('cancelAlarm', {
      'id': id,
    });
  }

  Future<void> startAlarm({
    required String soundId,
    String? customSoundPath,
  }) async {
    await _channel.invokeMethod<bool>('startAlarm', {
      'soundId': soundId,
      'customSoundPath': customSoundPath,
    });
  }

  Future<void> muteAlarm() async {
    await _channel.invokeMethod<bool>('muteAlarm');
  }

  Future<void> resumeAlarm() async {
    await _channel.invokeMethod<bool>('resumeAlarm');
  }
  Future<void> cancelAllAlarms() async {
    await _channel.invokeMethod<bool>('cancelAllAlarms');
  }
  Future<void> stopAlarm() async {
    await _channel.invokeMethod<bool>('stopAlarm');
  }
}
