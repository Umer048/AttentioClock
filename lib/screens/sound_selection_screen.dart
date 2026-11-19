import 'dart:io';
import 'package:audioplayers/audioplayers.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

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
  void dispose() {
    player.dispose();
    super.dispose();
  }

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
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not upload sound: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Alarm sound", style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.black),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text("Preset tones", style: TextStyle(color: Colors.grey, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          ...sounds.entries.map((e) {
            final isSel = selectedId == e.key;
            return GestureDetector(
              onTap: () {
                setState(() => selectedId = e.key);
                _play(e.key);
              },
              child: Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                decoration: BoxDecoration(
                  color: isSel ? const Color(0xFFDBEAFE) : Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: isSel ? Colors.blue.shade300 : Colors.grey.shade300),
                ),
                child: Row(
                  children: [
                    Icon(Icons.music_note, color: isSel ? Colors.blue : Colors.black54),
                    const SizedBox(width: 12),
                    Expanded(child: Text(e.value, style: TextStyle(fontWeight: isSel ? FontWeight.bold : FontWeight.normal))),
                    Icon(isSel ? Icons.check : Icons.play_arrow, color: isSel ? Colors.blue : Colors.black54),
                  ],
                ),
              ),
            );
          }),

          const SizedBox(height: 30),
          const Text("Your own sound", style: TextStyle(color: Colors.grey, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),

          if (customPath != null)
            GestureDetector(
              onTap: () {
                setState(() => selectedId = 'custom');
                _play('custom', customPath);
              },
              child: Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                decoration: BoxDecoration(
                  color: selectedId == 'custom' ? const Color(0xFFDBEAFE) : Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: selectedId == 'custom' ? Colors.blue.shade300 : Colors.grey.shade300),
                ),
                child: Row(
                  children: [
                    Icon(Icons.music_note, color: selectedId == 'custom' ? Colors.blue : Colors.black54),
                    const SizedBox(width: 12),
                    Expanded(child: Text(customName ?? 'Custom sound', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: selectedId == 'custom' ? FontWeight.bold : FontWeight.normal))),
                    Icon(selectedId == 'custom' ? Icons.check : Icons.play_arrow, color: selectedId == 'custom' ? Colors.blue : Colors.black54),
                  ],
                ),
              ),
            ),

          OutlinedButton.icon(
            onPressed: _uploadSound,
            icon: const Icon(Icons.upload_file),
            label: const Text("Upload from device"),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),

          const SizedBox(height: 40),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, {
              'id': selectedId,
              'path': customPath ?? '',
              'name': customName ?? ''
            }),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.black,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: const Text("Select Sound", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          )
        ],
      ),
    );
  }
}