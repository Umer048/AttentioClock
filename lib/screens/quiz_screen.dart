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

  const QuizScreen({
    super.key,
    required this.passage,
    required this.domain,
    required this.soundId,
    required this.label,
    this.customSoundPath,
  });

  @override
  State<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends State<QuizScreen> {
  int _currentQuestionIndex = 0;
  int _wrongAttempts = 0;
  int _selectedAnswer = -1;

  bool _submitted = false;
  bool _isCorrect = false;
  bool _isLoadingNextPassage = false;

  int _secondsRemaining = 60;

  Timer? _timer;

  @override
  void initState() {
    super.initState();

    if (widget.passage.questions.isNotEmpty) {
      _startTimer();
    }
  }

  // --------------------------------------------------
  // TIMER
  // --------------------------------------------------

  void _startTimer() {
    _timer?.cancel();

    _secondsRemaining = 60;

    _timer = Timer.periodic(
      const Duration(seconds: 1),
      (timer) {
        if (!mounted) {
          timer.cancel();
          return;
        }

        if (_secondsRemaining <= 1) {
          timer.cancel();
          _loadNewPassageAndRestart();
        } else {
          setState(() {
            _secondsRemaining--;
          });
        }
      },
    );
  }

  // --------------------------------------------------
  // CHECK ANSWER
  // --------------------------------------------------

  void _checkAnswer(int index) {
    if (_submitted || _isLoadingNextPassage) return;

    if (index < 0 ||
        index >=
            widget.passage.questions[_currentQuestionIndex].options.length) {
      return;
    }

    _timer?.cancel();

    final question = widget.passage.questions[_currentQuestionIndex];
    final correct = index == question.correctIndex;

    setState(() {
      _selectedAnswer = index;
      _submitted = true;
      _isCorrect = correct;
    });

    if (correct) {
      _handleCorrectAnswer();
    } else {
      _handleWrongAnswer();
    }
  }

  // --------------------------------------------------
  // CORRECT ANSWER
  // --------------------------------------------------

  void _handleCorrectAnswer() {
    Future.delayed(const Duration(seconds: 1), () async {
      if (!mounted) return;

      await AudioService.instance.stop();

      if (!mounted) return;

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => AlarmDismissedScreen(
            attempts: _wrongAttempts + 1,
          ),
        ),
      );
    });
  }

  // --------------------------------------------------
  // WRONG ANSWER
  // --------------------------------------------------

  void _handleWrongAnswer() {
    _wrongAttempts++;

    Future.delayed(const Duration(seconds: 2), () {
      if (!mounted) return;

      if (_wrongAttempts >= 3 ||
          _currentQuestionIndex >= widget.passage.questions.length - 1) {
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

  // --------------------------------------------------
  // LOAD NEW PASSAGE AND RESTART ALARM
  // --------------------------------------------------

  Future<void> _loadNewPassageAndRestart() async {
    if (_isLoadingNextPassage || !mounted) return;

    _isLoadingNextPassage = true;
    _timer?.cancel();

    try {
      AudioService.instance.resumeVolume();

      final newPassage = await PassageService().getNextPassage(widget.domain);

      if (!mounted) return;

      if (newPassage.questions.isEmpty) {
        throw Exception('The new passage has no questions.');
      }

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => AlarmRingingScreen(
            alarmId: 0,
            domain: widget.domain,
            soundId: widget.soundId,
            customSoundPath: widget.customSoundPath,
            label: widget.label,
            initialPassage: newPassage,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      _isLoadingNextPassage = false;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Unable to load a new passage. Please try again.',
          ),
        ),
      );

      _startTimer();
    }
  }

  // --------------------------------------------------
  // DISPOSE
  // --------------------------------------------------

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  // --------------------------------------------------
  // BUILD UI
  // --------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final questions = widget.passage.questions;

    if (questions.isEmpty) {
      return const Scaffold(
        backgroundColor: AppColors.background,
        body: Center(
          child: Text(
            'No questions available for this passage.',
            style: TextStyle(color: Colors.white),
          ),
        ),
      );
    }

    final question = questions[_currentQuestionIndex];
    final totalQuestions = questions.length;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // QUESTION NUMBER AND TIMER

              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Question ${_currentQuestionIndex + 1} of $totalQuestions',
                    style: const TextStyle(
                      color: AppColors.textMuted,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: _secondsRemaining <= 10
                          ? Colors.red.shade900
                          : AppColors.surface,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: _secondsRemaining <= 10
                            ? Colors.red
                            : AppColors.primary.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Text(
                      '00:${_secondsRemaining.toString().padLeft(2, '0')}',
                      style: TextStyle(
                        color: _secondsRemaining <= 10
                            ? Colors.white
                            : AppColors.textWhite,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 30),

              // QUESTION

              Text(
                question.question,
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textWhite,
                ),
              ),

              const SizedBox(height: 30),

              // ANSWER OPTIONS

              ...List.generate(question.options.length, (i) {
                Color backgroundColor = AppColors.surface;
                Color borderColor = AppColors.primary.withValues(alpha: 0.3);

                IconData? icon;
                Color? iconColor;

                if (_submitted) {
                  if (i == question.correctIndex) {
                    backgroundColor = Colors.green.shade900;
                    borderColor = Colors.green;
                    icon = Icons.check_circle;
                    iconColor = Colors.green;
                  } else if (i == _selectedAnswer) {
                    backgroundColor = Colors.red.shade900;
                    borderColor = Colors.red;
                    icon = Icons.cancel;
                    iconColor = Colors.red;
                  }
                }

                return GestureDetector(
                  onTap: () => _checkAnswer(i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    margin: const EdgeInsets.only(bottom: 14),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 20,
                    ),
                    decoration: BoxDecoration(
                      color: backgroundColor,
                      border: Border.all(
                        color: borderColor,
                        width: 2,
                      ),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            question.options[i],
                            style: const TextStyle(
                              fontSize: 16,
                              color: AppColors.textWhite,
                            ),
                          ),
                        ),
                        if (icon != null)
                          Icon(
                            icon,
                            color: iconColor,
                            size: 24,
                          ),
                      ],
                    ),
                  ),
                );
              }),

              const Spacer(),

              // WRONG ANSWER MESSAGE

              if (_submitted && !_isCorrect)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.red.shade900,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    (_wrongAttempts >= 3 ||
                            _currentQuestionIndex >= totalQuestions - 1)
                        ? "3 attempts finished. Here's a new passage..."
                        : 'Not quite. Try the next question...',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),

              // CORRECT ANSWER MESSAGE

              if (_submitted && _isCorrect)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(16.0),
                    child: Text(
                      'Correct — turning off alarm...',
                      style: TextStyle(
                        color: Colors.green,
                        fontWeight: FontWeight.bold,
                        fontSize: 18,
                      ),
                    ),
                  ),
                ),

              // LOADING MESSAGE

              if (_isLoadingNextPassage)
                const Padding(
                  padding: EdgeInsets.all(12),
                  child: Center(
                    child: CircularProgressIndicator(),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
