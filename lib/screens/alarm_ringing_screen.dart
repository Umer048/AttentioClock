
import 'package:flutter/material.dart';

import '../models/passage.dart';
import '../services/passage_service.dart';
import '../services/audio_service.dart';
import 'passage_screen.dart';
import '../main.dart';

class AlarmRingingScreen extends StatefulWidget {
  final int alarmId;
  final String domain;
  final String soundId;
  final String label;
  final String? customSoundPath;
  final Passage? initialPassage;

  const AlarmRingingScreen({
    super.key,
    required this.alarmId,
    required this.domain,
    required this.soundId,
    required this.label,
    this.customSoundPath,
    this.initialPassage,
  });

  @override
  State<AlarmRingingScreen> createState() =>
      _AlarmRingingScreenState();
}

class _AlarmRingingScreenState extends State<AlarmRingingScreen> {
  Passage? passage;
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    try {
      await AudioService.instance.play(
        widget.soundId,
        widget.customSoundPath,
      );

      await AudioService.instance.lockVolume();
    } catch (e) {
      debugPrint('Alarm audio error: $e');
    }

    try {
      if (widget.initialPassage != null) {
        passage = widget.initialPassage;
      } else {
        passage = await PassageService().getNextPassage(
          widget.domain,
        );
      }
    } catch (e) {
      debugPrint('Passage loading error: $e');
    }

    if (mounted) {
      setState(() {
        isLoading = false;
      });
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
              const Spacer(),
              const Icon(
                Icons.alarm,
                color: AppColors.primary,
                size: 80,
              ),
              const SizedBox(height: 20),
              Text(
                now.format(context),
                style: const TextStyle(
                  fontSize: 72,
                  fontWeight: FontWeight.w300,
                  color: AppColors.textWhite,
                  letterSpacing: -2,
                ),
              ),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(30),
                ),
                child: Text(
                  '${widget.domain.toUpperCase()} REFLECTION',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.5,
                  ),
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'ALARM RINGING',
                style: TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 14,
                  letterSpacing: 3,
                ),
              ),
              const Spacer(),
              SizedBox(
                width: double.infinity,
                height: 60,
                child: ElevatedButton(
                  onPressed: (isLoading || passage == null)
                      ? null
                      : () {
                    Navigator.pushReplacement(
                      context,
                      MaterialPageRoute(
                        builder: (_) => PassageScreen(
                          alarmId: widget.alarmId,
                          passage: passage!,
                          domain: widget.domain,
                          soundId: widget.soundId,
                          customSoundPath:
                          widget.customSoundPath,
                          label: widget.label,
                        ),
                      ),
                    );
                  },
                  child: isLoading
                      ? const CircularProgressIndicator(
                    color: Colors.white,
                  )
                      : const Text('CONTINUE TO PASSAGE'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
