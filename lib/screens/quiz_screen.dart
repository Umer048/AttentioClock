import 'dart:async';
import 'package:flutter/material.dart';
import '../models/passage.dart';
import '../services/passage_service.dart';
import '../services/audio_service.dart';
import 'alarm_dismissed_screen.dart';
import 'alarm_ringing_screen.dart';
import '../main.dart';

class QuizScreen extends StatefulWidget {
  final Passage passage;
  final String domain;
  final String soundId;
  final String label;
  final String? customSoundPath;

  const QuizScreen({super.key, required this.passage, required this.domain, required this.soundId, required this.label, this.customSoundPath});

  @override
  State<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends State<QuizScreen> {
  int _currentQuestionIndex = 0;
  int _wrongAttempts = 0;
  int _selectedAnswer = -1;
  bool _submitted = false;
  bool _isCorrect = false;

  int _secondsRemaining = 60;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    AudioService.instance.unlockVolume();
    _startTimer();
  }

  void _startTimer() {
    _timer?.cancel();
    _secondsRemaining = 60;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      if (_secondsRemaining > 0) {
        setState(() => _secondsRemaining--);
      } else {
        _timer?.cancel();
        _loadNewPassageAndRestart();
      }
    });
  }

  void _checkAnswer(int index) {
    if (_submitted) return;
    _timer?.cancel();

    final q = widget.passage.questions[_currentQuestionIndex];
    final correct = (index == q.correctIndex);

    setState(() {
      _selectedAnswer = index;
      _submitted = true;
      _isCorrect = correct;
    });

    if (correct) {
      Future.delayed(const Duration(seconds: 1), () {
        AudioService.instance.stop();
        if (mounted) Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => AlarmDismissedScreen(attempts: _wrongAttempts + 1)));
      });
    } else {
      _wrongAttempts++;
      Future.delayed(const Duration(seconds: 2), () {
        if (!mounted) return;
        if (_wrongAttempts >= 3 || _currentQuestionIndex >= widget.passage.questions.length - 1) {
          _loadNewPassageAndRestart();
        } else {
          setState(() {
            _currentQuestionIndex++;
            _selectedAnswer = -1;
            _submitted = false;
            _isCorrect = false;
          });
          _startTimer();
        }
      });
    }
  }

  void _loadNewPassageAndRestart() async {
    AudioService.instance.resetVolume();
    final newP = await PassageService().getNextPassage(widget.domain);
    if (mounted) {
      Navigator.pushReplacement(context, MaterialPageRoute(
          builder: (_) => AlarmRingingScreen(alarmId: 0, domain: widget.domain, soundId: widget.soundId, customSoundPath: widget.customSoundPath, label: widget.label, initialPassage: newP)
      ));
    }
  }

  @override
  void dispose() { _timer?.cancel(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final q = widget.passage.questions[_currentQuestionIndex];
    final totalQ = widget.passage.questions.length;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text("Question ${_currentQuestionIndex + 1} of $totalQ", style: const TextStyle(color: AppColors.textMuted, fontWeight: FontWeight.bold)),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(color: _secondsRemaining <= 10 ? Colors.red.shade900 : AppColors.surface, borderRadius: BorderRadius.circular(20), border: Border.all(color: _secondsRemaining <= 10 ? Colors.red : AppColors.primary.withValues(alpha: 0.3))),
                    child: Text("00:$_secondsRemaining", style: TextStyle(color: _secondsRemaining <= 10 ? Colors.white : AppColors.textWhite, fontWeight: FontWeight.bold, fontSize: 16)),
                  )
                ],
              ),
              const SizedBox(height: 30),
              Text(q.question, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: AppColors.textWhite)),
              const SizedBox(height: 30),
              ...List.generate(q.options.length, (i) {
                Color bg = AppColors.surface;
                Color border = AppColors.primary.withValues(alpha: 0.3);
                IconData? icon;
                Color? iconColor;

                if (_submitted) {
                  if (i == q.correctIndex) { bg = Colors.green.shade900; border = Colors.green; icon = Icons.check_circle; iconColor = Colors.green; }
                  else if (i == _selectedAnswer) { bg = Colors.red.shade900; border = Colors.red; icon = Icons.cancel; iconColor = Colors.red; }
                } else if (_selectedAnswer == i) {
                  border = AppColors.primary;
                }

                return GestureDetector(
                  onTap: () => _checkAnswer(i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    margin: const EdgeInsets.only(bottom: 14),
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
                    decoration: BoxDecoration(color: bg, border: Border.all(color: border, width: 2), borderRadius: BorderRadius.circular(16)),
                    child: Row(
                      children: [
                        Expanded(child: Text(q.options[i], style: const TextStyle(fontSize: 16, color: AppColors.textWhite))),
                        if (icon != null) Icon(icon, color: iconColor, size: 24),
                      ],
                    ),
                  ),
                );
              }),
              const Spacer(),
              if (_submitted && !_isCorrect)
                Container(
                  width: double.infinity, padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: Colors.red.shade900, borderRadius: BorderRadius.circular(16)),
                  child: Text((_wrongAttempts >= 3 || _currentQuestionIndex >= totalQ - 1) ? "3 Attempts finished. Here's a new passage..." : "Not quite. Try the next question...", style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                ),
              if (_submitted && _isCorrect)
                const Center(child: Padding(padding: EdgeInsets.all(16.0), child: Text("Correct — turning off alarm...", style: TextStyle(color: Colors.green, fontWeight: FontWeight.bold, fontSize: 18)))),
            ],
          ),
        ),
      ),
    );
  }
}