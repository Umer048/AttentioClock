
import 'dart:io';

import 'native_alarm_controller.dart';

class AudioService {
  static final AudioService instance = AudioService._();

  AudioService._();

  // The alarm volume is locked at maximum by the native alarm service
  // (AlarmAudioService) while an alarm rings, so nothing is needed here.

  Future<void> play(String soundId, [String? customPath]) async {
    if (customPath != null && customPath.isNotEmpty) {
      if (!await File(customPath).exists()) {
        customPath = null;
      }
    }

    await NativeAlarmController.instance.startAlarm(
      soundId: soundId,
      customSoundPath: customPath,
    );
  }

  Future<void> lockVolume() async {
    // Handled natively. Kept so existing calls keep working.
  }

  Future<void> muteAudio() async {
    await NativeAlarmController.instance.muteAlarm();
  }

  Future<void> resumeVolume() async {
    await NativeAlarmController.instance.resumeAlarm();
  }

  Future<void> stop() async {
    await NativeAlarmController.instance.stopAlarm();
  }
}
