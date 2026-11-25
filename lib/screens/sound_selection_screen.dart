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

  const SoundSelectionScreen({super.key, required this.currentSound, this.currentCustomPath, this.currentCustomName});

  @override
  State<SoundSelectionScreen> createState() => _SoundSelectionScreenState();
}

class _SoundSelectionScreenState extends State<SoundSelectionScreen> {
  late String selectedId;
  String? customPath;
  String? customName;
  final player = AudioPlayer();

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

  @override
  void dispose() { player.dispose(); super.dispose(); }

  void _play(String id, [String? path]) async {
    await player.stop();
    if (id == 'custom' && path != null) {
      await player.play(DeviceFileSource(path));
    } else {
      await player.play(AssetSource('sounds/$id.wav'));
    }
  }

  Future<void> _uploadSound() async {
    try {
      final result = await FilePicker.platform.pickFiles(type: FileType.audio);
      if (result != null && result.files.single.path != null) {
        final pickedPath = result.files.single.path!;
        final pickedName = result.files.single.name;

        final dir = await getApplicationDocumentsDirectory();
        final dest = '${dir.path}/${DateTime.now().millisecondsSinceEpoch}_$pickedName';
        await File(pickedPath).copy(dest);

        setState(() {
          customPath = dest;
          customName = pickedName;
          selectedId = 'custom';
        });
        _play('custom', dest);
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not upload sound: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Alarm Sound")),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text("Preset tones", style: TextStyle(color: AppColors.textMuted, fontWeight: FontWeight.bold, fontSize: 16)),
          const SizedBox(height: 10),
          ...sounds.entries.map((e) {
            final isSel = selectedId == e.key;
            return GestureDetector(
              onTap: () { setState(() => selectedId = e.key); _play(e.key); },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
                decoration: BoxDecoration(
                  color: isSel ? AppColors.primary : AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: isSel ? AppColors.primary : AppColors.textMuted.withValues(alpha: 0.3)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.music_note, color: isSel ? Colors.white : AppColors.textMuted),
                    const SizedBox(width: 12),
                    Expanded(child: Text(e.value, style: TextStyle(color: isSel ? Colors.white : AppColors.textMuted, fontWeight: isSel ? FontWeight.bold : FontWeight.normal))),
                    Icon(isSel ? Icons.check_circle : Icons.play_arrow, color: isSel ? Colors.white : AppColors.textMuted),
                  ],
                ),
              ),
            );
          }),
          const SizedBox(height: 30),
          const Text("Your own sound", style: TextStyle(color: AppColors.textMuted, fontWeight: FontWeight.bold, fontSize: 16)),
          const SizedBox(height: 10),
          if (customPath != null)
            GestureDetector(
              onTap: () { setState(() => selectedId = 'custom'); _play('custom', customPath); },
              child: Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
                decoration: BoxDecoration(
                  color: selectedId == 'custom' ? AppColors.primary : AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: selectedId == 'custom' ? AppColors.primary : AppColors.textMuted.withValues(alpha: 0.3)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.music_note, color: selectedId == 'custom' ? Colors.white : AppColors.textMuted),
                    const SizedBox(width: 12),
                    Expanded(child: Text(customName ?? 'Custom sound', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: selectedId == 'custom' ? Colors.white : AppColors.textMuted, fontWeight: selectedId == 'custom' ? FontWeight.bold : FontWeight.normal))),
                    Icon(selectedId == 'custom' ? Icons.check_circle : Icons.play_arrow, color: selectedId == 'custom' ? Colors.white : AppColors.textMuted),
                  ],
                ),
              ),
            ),
          OutlinedButton.icon(
            onPressed: _uploadSound,
            icon: const Icon(Icons.upload_file, color: AppColors.textWhite),
            label: const Text("Upload from device", style: TextStyle(color: AppColors.textWhite)),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 18),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              side: BorderSide(color: AppColors.primary.withValues(alpha: 0.5)),
            ),
          ),
          const SizedBox(height: 40),
          SizedBox(height: 60, child: ElevatedButton(onPressed: () => Navigator.pop(context, {'id': selectedId, 'path': customPath ?? '', 'name': customName ?? ''}), child: const Text("SELECT SOUND"))),
        ],
      ),
    );
  }
}