import 'package:flutter/material.dart';
import '../models/passage.dart';
import '../services/passage_service.dart';
import '../services/audio_service.dart';
import 'quiz_screen.dart';
import '../main.dart';

class AlarmRingingScreen extends StatefulWidget {
  final int alarmId;
  final String domain;
  final String soundId;
  final String label;
  final String? customSoundPath;
  final Passage? initialPassage;

  const AlarmRingingScreen({super.key, required this.alarmId, required this.domain, required this.soundId, required this.label, this.customSoundPath, this.initialPassage});

  @override
  State<AlarmRingingScreen> createState() => _AlarmRingingScreenState();
}

class _AlarmRingingScreenState extends State<AlarmRingingScreen> {
  Passage? passage;
  bool isLoading = true;

  @override
  void initState() { super.initState(); _start(); }

  Future<void> _start() async {
    try {
      AudioService.instance.play(widget.soundId, widget.customSoundPath);
      AudioService.instance.lockVolume();

      if (widget.initialPassage != null) {
        setState(() { passage = widget.initialPassage; isLoading = false; });
      } else {
        final p = await PassageService().getNextPassage(widget.domain);
        if (mounted) setState(() { passage = p; isLoading = false; });
      }
    } catch (e) {
      if (mounted) setState(() => isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = TimeOfDay.now();
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            children: [
              const SizedBox(height: 30),
              const Icon(Icons.alarm, color: AppColors.primary, size: 40),
              const SizedBox(height: 10),
              Text(now.format(context), style: const TextStyle(fontSize: 64, fontWeight: FontWeight.w300, color: AppColors.textWhite, letterSpacing: -2)),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(30)),
                child: Text("${widget.domain.toUpperCase()} REFLECTION", style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, letterSpacing: 1.5)),
              ),
              const SizedBox(height: 30),
              Expanded(
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(30),
                  decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(30),
                      border: Border.all(color: AppColors.primary.withValues(alpha: 0.3))
                  ),
                  child: isLoading
                      ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
                      : SingleChildScrollView(
                      child: Text(passage?.body ?? "Oops! Passage could not be loaded.", style: const TextStyle(fontSize: 20, height: 1.8, color: AppColors.textWhite, fontWeight: FontWeight.w400))
                  ),
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity, height: 60,
                child: ElevatedButton(
                  onPressed: passage == null ? null : () {
                    Navigator.pushReplacement(context, MaterialPageRoute(
                        builder: (_) => QuizScreen(passage: passage!, domain: widget.domain, soundId: widget.soundId, customSoundPath: widget.customSoundPath, label: widget.label)
                    ));
                  },
                  child: const Text("CONTINUE TO QUIZ"),
                ),
              )
            ],
          ),
        ),
      ),
    );
  }
}