import 'dart:io';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_volume_controller/flutter_volume_controller.dart';

class AudioService {
  static final AudioService instance = AudioService._();
  AudioService._();

  final AudioPlayer _player = AudioPlayer();
  bool _isPlaying = false;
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
    await FlutterVolumeController.setVolume(1.0);
    if (_isPlaying) return;
    try {
      await _player.setReleaseMode(ReleaseMode.loop);
      if (customPath != null && customPath.isNotEmpty) {
        if (await File(customPath).exists()) {
          await _player.play(DeviceFileSource(customPath));
        } else {
          await _player.play(AssetSource('sounds/$soundId.wav'));
        }
      } else {
        await _player.play(AssetSource('sounds/$soundId.wav'));
      }
      _isPlaying = true;
    } catch (e) {
      await _player.play(AssetSource('sounds/gentle_chimes.wav'));
      _isPlaying = true;
    }
  }

  Future<void> lockVolume() async {
    _isVolumeLocked = true;
    await FlutterVolumeController.setVolume(1.0);
  }

  Future<void> muteAudio() async {
    _isVolumeLocked = false;
    if (_isPlaying) {
      await _player.setVolume(0.0);
      await FlutterVolumeController.setVolume(0.0);
    }
  }

  Future<void> resumeVolume() async {
    _isVolumeLocked = true;
    if (_isPlaying) {
      await _player.setVolume(1.0);
      await FlutterVolumeController.setVolume(1.0);
    }
  }

  Future<void> stop() async {
    if (!_isPlaying) return;
    await _player.stop();
    _isPlaying = false;
    _isVolumeLocked = false;
  }
}
