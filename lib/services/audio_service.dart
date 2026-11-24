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

  // Volume buttons ko monitor karne ke liye listener
  void _initVolumeListener() {
    if (_hasListener) return;
    _hasListener = true;

    FlutterVolumeController.addListener((volume) async {
      // Agar alarm ring ho raha hai aur user volume kam karne ki koshish kare
      if (_isVolumeLocked && volume < 1.0) {
        // Foran volume wapas 100% par set kar do
        await FlutterVolumeController.setVolume(1.0);
      }
    });
  }

  Future<void> play(String soundId, [String? customPath]) async {
    _initVolumeListener(); // Listener start karein
    await FlutterVolumeController.setVolume(1.0); // System volume full karein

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

  // ALARM BAJTE WAQT VOLUME LOCK KARNE KE LIYE
  Future<void> lockVolume() async {
    _isVolumeLocked = true;
    await FlutterVolumeController.setVolume(1.0);
  }

  // QUIZ KE DORAN VOLUME UNLOCK KARNE KE LIYE
  Future<void> unlockVolume() async {
    _isVolumeLocked = false;
    await lowerVolume(); // Quiz ke liye automatically volume 30% par le aayein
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
    _isVolumeLocked = false; // Alarm band hone par lock hata dein
  }
}