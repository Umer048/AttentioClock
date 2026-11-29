
import 'dart:io';

import 'package:flutter_volume_controller/flutter_volume_controller.dart';

import 'native_alarm_controller.dart';

class AudioService {
  static final AudioService instance = AudioService._();

  AudioService._();

  bool _isVolumeLocked = false;
  bool _hasListener = false;

  void _initVolumeListener() {
    if (_hasListener) return;

    _hasListener = true;

    FlutterVolumeController.addListener((volume) async {
      if (_isVolumeLocked && volume < 1.0) {
        await FlutterVolumeController.setVolume(1.0);
      }
    });
  }

  Future<void> play(String soundId, [String? customPath]) async {
    _initVolumeListener();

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
    _initVolumeListener();
    _isVolumeLocked = true;
    await FlutterVolumeController.setVolume(1.0);
  }

  Future<void> muteAudio() async {
    await NativeAlarmController.instance.muteAlarm();
  }

  Future<void> resumeVolume() async {
    await NativeAlarmController.instance.resumeAlarm();

    if (_isVolumeLocked) {
      await FlutterVolumeController.setVolume(1.0);
    }
  }

  Future<void> stop() async {
    _isVolumeLocked = false;
    await NativeAlarmController.instance.stopAlarm();
  }
}
