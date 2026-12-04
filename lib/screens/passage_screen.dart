
import 'dart:async';

import 'package:flutter/material.dart';

import '../models/passage.dart';
import '../services/audio_service.dart';
import 'quiz_screen.dart';
import '../main.dart';

class PassageScreen extends StatefulWidget {
  final int alarmId;
  final Passage passage;
  final String domain;
  final String soundId;
  final String label;
  final String? customSoundPath;
  final String? occurrenceKey;

  const PassageScreen({
    super.key,
    required this.alarmId,
    required this.passage,
    required this.domain,
    required this.soundId,
    required this.label,
    this.customSoundPath,
    this.occurrenceKey,
  });

  @override
  State<PassageScreen> createState() => _PassageScreenState();
}

class _PassageScreenState extends State<PassageScreen>
    with WidgetsBindingObserver {
  int _secondsRemaining = 120;
  Timer? _timer;
  bool _isNavigating = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _muteAndStartTimer();
  }

  Future<void> _muteAndStartTimer() async {
    try {
      await AudioService.instance.muteAudio();
    } catch (e) {
      debugPrint('Audio mute error: $e');
    }

    if (mounted && !_isNavigating) {
      _startTimer();
    }
  }

  void _startTimer() {
    _timer?.cancel();

    _timer = Timer.periodic(
      const Duration(seconds: 1),
          (timer) {
        if (!mounted || _isNavigating) {
          timer.cancel();
          return;
        }

        if (_secondsRemaining > 0) {
          setState(() {
            _secondsRemaining--;
          });
        } else {
          timer.cancel();
          _returnToRingingScreen();
        }
      },
    );
  }

  Future<void> _returnToRingingScreen() async {
    if (_isNavigating) return;

    _isNavigating = true;
    _timer?.cancel();

    try {
      await AudioService.instance.resumeVolume();
    } catch (e) {
      debugPrint('Audio resume error: $e');
    }

    if (!mounted) return;

    // RingingScreen remains underneath PassageScreen.
    Navigator.pop(context);
  }

  Future<void> _continueToQuiz() async {
    if (_isNavigating) return;

    _isNavigating = true;
    _timer?.cancel();

    // Do NOT resume alarm audio here.
    // Quiz must remain silent.

    if (!mounted) return;

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => QuizScreen(
          alarmId: widget.alarmId,
          passage: widget.passage,
          domain: widget.domain,
          soundId: widget.soundId,
          customSoundPath: widget.customSoundPath,
          label: widget.label,
          occurrenceKey: widget.occurrenceKey,
        ),
      ),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  // If the user leaves the app (Home, recent apps, screen off) the alarm
  // rings again at once. When they come back it is muted again.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_isNavigating) return;

    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      AudioService.instance.resumeVolume().catchError((_) {});
    } else if (state == AppLifecycleState.resumed) {
      AudioService.instance.muteAudio().catchError((_) {});
    }
  }

  // The back button / back gesture is blocked while the alarm is active.
  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: _buildScaffold(context),
    );
  }

  Widget _buildScaffold(BuildContext context) {
    final minutes =
    (_secondsRemaining ~/ 60).toString().padLeft(2, '0');

    final seconds =
    (_secondsRemaining % 60).toString().padLeft(2, '0');

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: Text(
          '$minutes:$seconds',
          style: TextStyle(
            color: _secondsRemaining <= 10
                ? Colors.red
                : AppColors.primary,
            fontWeight: FontWeight.bold,
            fontSize: 20,
          ),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            children: [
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
                  '${widget.domain.toUpperCase()} READING',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.5,
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Expanded(
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(30),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(
                      color: AppColors.primary.withValues(alpha: 0.3),
                    ),
                  ),
                  child: SingleChildScrollView(
                    child: Text(
                      widget.passage.body,
                      style: const TextStyle(
                        fontSize: 20,
                        height: 1.8,
                        color: AppColors.textWhite,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 60,
                child: ElevatedButton(
                  onPressed:
                  _isNavigating ? null : _continueToQuiz,
                  child: const Text('CONTINUE TO QUIZ'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
