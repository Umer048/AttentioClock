import 'dart:io';
import 'package:audioplayers/audioplayers.dart';

class AudioService {
  static final AudioService instance = AudioService._();
  AudioService._();

  final AudioPlayer _player = AudioPlayer();
  bool _isPlaying = false;

  Future<void> play(String soundId, [String? customPath]) async {
    if (_isPlaying) {
      await resetVolume();
      return;
    }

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

  Future<void> lowerVolume() async {
    if (_isPlaying) await _player.setVolume(0.3);
  }

  Future<void> resetVolume() async {
    if (_isPlaying) await _player.setVolume(1.0);
  }

  Future<void> stop() async {
    if (!_isPlaying) return;
    await _player.stop();
    _isPlaying = false;
  }
}