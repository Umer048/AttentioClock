
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import '../main.dart';

class SoundSelectionScreen extends StatefulWidget {
  final String currentSound;
  final String? currentCustomPath;
  final String? currentCustomName;

  const SoundSelectionScreen({
    super.key,
    required this.currentSound,
    this.currentCustomPath,
    this.currentCustomName,
  });

  @override
  State<SoundSelectionScreen> createState() =>
      _SoundSelectionScreenState();
}

class _SoundSelectionScreenState extends State<SoundSelectionScreen> {
  late String selectedId;

  String? customPath;
  String? customName;

  final AudioPlayer player = AudioPlayer();

  bool _isUploading = false;

  final Map<String, String> sounds = {
    'gentle_chimes': 'Gentle chimes',
    'morning_birds': 'Morning birds',
    'classic_buzzer': 'Classic buzzer',
    'loud_siren': 'Loud siren',
  };

  @override
  void initState() {
    super.initState();

    selectedId = widget.currentSound;
    customPath = widget.currentCustomPath;
    customName = widget.currentCustomName;
  }

  // ------------------------------------------
  // PLAY SOUND
  // ------------------------------------------

  Future<void> _play(String id, [String? path]) async {
    try {
      await player.stop();

      if (id == 'custom' && path != null) {
        await player.play(DeviceFileSource(path));
      } else {
        await player.play(
          AssetSource('sounds/$id.wav'),
        );
      }
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not play sound: $e'),
        ),
      );
    }
  }

  // ------------------------------------------
  // UPLOAD CUSTOM SOUND
  // ------------------------------------------

  Future<void> _uploadSound() async {
    if (_isUploading) return;

    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.audio,
      );

      if (result == null || result.files.single.path == null) {
        return;
      }

      if (!mounted) return;

      setState(() {
        _isUploading = true;
      });

      final pickedPath = result.files.single.path!;
      final pickedName = result.files.single.name;

      final directory = await getApplicationDocumentsDirectory();

      final destination =
          '${directory.path}/${DateTime.now().millisecondsSinceEpoch}_$pickedName';

      await File(pickedPath).copy(destination);

      if (!mounted) return;

      setState(() {
        customPath = destination;
        customName = pickedName;
        selectedId = 'custom';
      });

      await _play('custom', destination);
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not upload sound: $e'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isUploading = false;
        });
      }
    }
  }

  // ------------------------------------------
  // SELECT SOUND
  // ------------------------------------------

  void _selectSound(String id) {
    setState(() {
      selectedId = id;
    });

    _play(id);
  }

  void _selectCustomSound() {
    if (customPath == null) return;

    setState(() {
      selectedId = 'custom';
    });

    _play('custom', customPath);
  }

  // ------------------------------------------
  // DISPOSE
  // ------------------------------------------

  @override
  void dispose() {
    player.dispose();
    super.dispose();
  }

  // ------------------------------------------
  // BUILD UI
  // ------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,

      appBar: AppBar(
        title: const Text('Alarm Sound'),
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.textWhite,
        elevation: 0,
      ),

      body: ListView(
        padding: const EdgeInsets.all(20),

        children: [
          // PRESET TONES

          const Text(
            'Preset tones',
            style: TextStyle(
              color: AppColors.textMuted,
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),

          const SizedBox(height: 10),

          ...sounds.entries.map((entry) {
            final isSelected = selectedId == entry.key;

            return GestureDetector(
              onTap: () => _selectSound(entry.key),

              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),

                margin: const EdgeInsets.only(bottom: 12),

                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 18,
                ),

                decoration: BoxDecoration(
                  color: isSelected
                      ? AppColors.primary
                      : AppColors.surface,

                  borderRadius: BorderRadius.circular(16),

                  border: Border.all(
                    color: isSelected
                        ? AppColors.primary
                        : AppColors.textMuted.withValues(alpha: 0.3),
                  ),
                ),

                child: Row(
                  children: [
                    Icon(
                      Icons.music_note,
                      color: isSelected
                          ? Colors.white
                          : AppColors.textMuted,
                    ),

                    const SizedBox(width: 12),

                    Expanded(
                      child: Text(
                        entry.value,
                        style: TextStyle(
                          color: isSelected
                              ? Colors.white
                              : AppColors.textMuted,
                          fontWeight: isSelected
                              ? FontWeight.bold
                              : FontWeight.normal,
                        ),
                      ),
                    ),

                    Icon(
                      isSelected
                          ? Icons.check_circle
                          : Icons.play_arrow,
                      color: isSelected
                          ? Colors.white
                          : AppColors.textMuted,
                    ),
                  ],
                ),
              ),
            );
          }),

          const SizedBox(height: 30),

          // CUSTOM SOUND SECTION

          const Text(
            'Your own sound',
            style: TextStyle(
              color: AppColors.textMuted,
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),

          const SizedBox(height: 10),

          if (customPath != null)
            GestureDetector(
              onTap: _selectCustomSound,

              child: Container(
                margin: const EdgeInsets.only(bottom: 12),

                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 18,
                ),

                decoration: BoxDecoration(
                  color: selectedId == 'custom'
                      ? AppColors.primary
                      : AppColors.surface,

                  borderRadius: BorderRadius.circular(16),

                  border: Border.all(
                    color: selectedId == 'custom'
                        ? AppColors.primary
                        : AppColors.textMuted.withValues(alpha: 0.3),
                  ),
                ),

                child: Row(
                  children: [
                    Icon(
                      Icons.music_note,
                      color: selectedId == 'custom'
                          ? Colors.white
                          : AppColors.textMuted,
                    ),

                    const SizedBox(width: 12),

                    Expanded(
                      child: Text(
                        customName ?? 'Custom sound',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,

                        style: TextStyle(
                          color: selectedId == 'custom'
                              ? Colors.white
                              : AppColors.textMuted,
                          fontWeight: selectedId == 'custom'
                              ? FontWeight.bold
                              : FontWeight.normal,
                        ),
                      ),
                    ),

                    Icon(
                      selectedId == 'custom'
                          ? Icons.check_circle
                          : Icons.play_arrow,
                      color: selectedId == 'custom'
                          ? Colors.white
                          : AppColors.textMuted,
                    ),
                  ],
                ),
              ),
            ),

          // UPLOAD BUTTON

          OutlinedButton.icon(
            onPressed: _isUploading ? null : _uploadSound,

            icon: _isUploading
                ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppColors.textWhite,
              ),
            )
                : const Icon(
              Icons.upload_file,
              color: AppColors.textWhite,
            ),

            label: Text(
              _isUploading
                  ? 'Uploading...'
                  : 'Upload from device',
              style: const TextStyle(
                color: AppColors.textWhite,
              ),
            ),

            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(
                vertical: 18,
              ),

              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),

              side: BorderSide(
                color: AppColors.primary.withValues(alpha: 0.5),
              ),
            ),
          ),

          const SizedBox(height: 40),

          // SELECT SOUND BUTTON

          SizedBox(
            height: 60,

            child: ElevatedButton(
              onPressed: () {
                Navigator.pop(
                  context,
                  {
                    'id': selectedId,
                    'path': customPath ?? '',
                    'name': customName ?? '',
                  },
                );
              },

              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,

                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),

              child: const Text(
                'SELECT SOUND',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
