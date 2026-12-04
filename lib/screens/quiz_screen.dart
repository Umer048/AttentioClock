
import 'dart:async';

import 'package:flutter/material.dart';

import '../models/passage.dart';
import '../services/passage_service.dart';
import '../services/audio_service.dart';
import 'alarm_dismissed_screen.dart';
import 'alarm_ringing_screen.dart';
import '../main.dart';

class QuizScreen extends StatefulWidget {
  final int alarmId;
  final Passage passage;
  final String domain;
  final String soundId;
  final String label;
  final String? customSoundPath;
  final String? occurrenceKey;

  const QuizScreen({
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
  State<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends State<QuizScreen>
    with WidgetsBindingObserver {
  static const int _questionsPerPassage = 3;
  static const int _questionTimeLimit = 60;

  late Passage _activePassage;

  int _currentQuestionIndex = 0;
  int _wrongAttempts = 0;
  int _selectedAnswer = -1;
  int _secondsRemaining = _questionTimeLimit;

  bool _submitted = false;
  bool _isCorrect = false;
  bool _isLoadingNextPassage = false;
  bool _isFinishing = false;

  String? _loadingError;

  Timer? _timer;

  late final String _occurrenceKey;

  List<dynamic> get _questions =>
      _activePassage.questions.take(_questionsPerPassage).toList();

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addObserver(this);

    _activePassage = widget.passage;

    _occurrenceKey =
        widget.occurrenceKey ?? _createOccurrenceKey();

    _muteQuizAudio();

    if (_activePassage.questions.length >= _questionsPerPassage) {
      _startTimer();
    } else {
      _loadNewPassageAndRestart();
    }
  }

  String _createOccurrenceKey() {
    final now = DateTime.now();

    final year = now.year.toString().padLeft(4, '0');
    final month = now.month.toString().padLeft(2, '0');
    final day = now.day.toString().padLeft(2, '0');

    return '$year-$month-$day';
  }

  Future<void> _muteQuizAudio() async {
    try {
      await AudioService.instance.muteAudio();
    } catch (e) {
      debugPrint('Quiz audio mute error: $e');
    }
  }

  // TIMER

  void _startTimer() {
    _timer?.cancel();

    if (!mounted ||
        _isLoadingNextPassage ||
        _isFinishing ||
        _questions.length < _questionsPerPassage) {
      return;
    }

    setState(() {
      _secondsRemaining = _questionTimeLimit;
    });

    _timer = Timer.periodic(
      const Duration(seconds: 1),
          (timer) {
        if (!mounted || _isFinishing || _isLoadingNextPassage) {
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

  // CHECK ANSWER

  void _checkAnswer(int index) {
    if (_submitted ||
        _isLoadingNextPassage ||
        _isFinishing) {
      return;
    }

    final questions = _questions;

    if (_currentQuestionIndex >= questions.length) {
      return;
    }

    final question = questions[_currentQuestionIndex];

    if (index < 0 || index >= question.options.length) {
      return;
    }

    _timer?.cancel();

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

  // CORRECT ANSWER

  Future<void> _handleCorrectAnswer() async {
    if (_isFinishing || !mounted) return;

    _timer?.cancel();

    await Future.delayed(const Duration(milliseconds: 1000));

    if (!mounted || _isFinishing) return;

    // Three correct answers are required before dismissal.
    if (_currentQuestionIndex + 1 >= _questionsPerPassage) {
      await _finishQuiz();
      return;
    }

    // Move to the next question in the SAME passage.
    setState(() {
      _currentQuestionIndex++;
      _selectedAnswer = -1;
      _submitted = false;
      _isCorrect = false;
    });

    _startTimer();
  }

  // FINISH ONLY AFTER 3 CORRECT ANSWERS

  Future<void> _finishQuiz() async {
    if (_isFinishing || !mounted) return;

    _isFinishing = true;
    _timer?.cancel();

    try {
      await AudioService.instance.stop();
    } catch (e) {
      debugPrint('Alarm stop error: $e');
    }

    if (!mounted) return;

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => AlarmDismissedScreen(
          attempts: _wrongAttempts + _questionsPerPassage,
          alarmId: widget.alarmId,
          occurrenceKey: _occurrenceKey,
        ),
      ),
    );
  }

  // WRONG ANSWER: DISCARD THE ENTIRE PASSAGE

  Future<void> _handleWrongAnswer() async {
    _wrongAttempts++;

    await Future.delayed(const Duration(milliseconds: 1200));

    if (!mounted || _isFinishing) return;

    await _loadNewPassageAndRestart();
  }

  // LOAD A FRESH PASSAGE

  Future<void> _loadNewPassageAndRestart() async {
    if (_isLoadingNextPassage || _isFinishing || !mounted) {
      return;
    }

    _timer?.cancel();

    setState(() {
      _isLoadingNextPassage = true;
      _loadingError = null;
    });

    try {
      Passage? newPassage;

      // Only accept a passage containing at least 3 questions.
      for (int attempt = 0; attempt < 5; attempt++) {
        final candidate =
        await PassageService().getNextPassage(widget.domain);

        if (candidate.questions.length >= _questionsPerPassage) {
          newPassage = candidate;
          break;
        }
      }

      if (!mounted) return;

      if (newPassage == null) {
        throw Exception(
          'Could not find a passage containing 3 questions.',
        );
      }

      // Restore alarm volume for the next ringing/passage flow.
      await AudioService.instance.resumeVolume();

      if (!mounted) return;

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => AlarmRingingScreen(
            alarmId: widget.alarmId,
            domain: widget.domain,
            soundId: widget.soundId,
            customSoundPath: widget.customSoundPath,
            label: widget.label,
            occurrenceKey: _occurrenceKey,
            initialPassage: newPassage,
          ),
        ),
      );
    } catch (e) {
      debugPrint('New passage loading error: $e');

      if (!mounted) return;

      setState(() {
        _isLoadingNextPassage = false;
        _loadingError =
        'Could not load a passage with 3 questions. Please retry.';
      });
    }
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
    if (_isFinishing || _isLoadingNextPassage) return;

    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      AudioService.instance.resumeVolume().catchError((_) {});
    } else if (state == AppLifecycleState.resumed) {
      AudioService.instance.muteAudio().catchError((_) {});
    }
  }

  // BUILD UI

  // The back button / back gesture is blocked while the alarm is active.
  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: _buildScaffold(context),
    );
  }

  Widget _buildScaffold(BuildContext context) {
    final questions = _questions;

    if (questions.length < _questionsPerPassage) {
      return Scaffold(
        backgroundColor: AppColors.background,
        body: SafeArea(
          child: Center(
            child: _isLoadingNextPassage
                ? const CircularProgressIndicator()
                : Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'This passage needs 3 questions.',
                  style: TextStyle(color: Colors.white),
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: _loadNewPassageAndRestart,
                  child: const Text('Load New Passage'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final question = questions[_currentQuestionIndex];
    final totalQuestions = _questionsPerPassage;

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
                Color borderColor =
                AppColors.primary.withValues(alpha: 0.3);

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
                  child: const Text(
                    'Wrong answer! Loading a completely new passage...',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),

              // CORRECT ANSWER MESSAGE

              if (_submitted && _isCorrect)
                Center(
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Text(
                      _currentQuestionIndex + 1 ==
                          _questionsPerPassage
                          ? '3/3 correct! Alarm dismissed.'
                          : '${_currentQuestionIndex + 1}/3 correct! Next question...',
                      style: const TextStyle(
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

              if (_loadingError != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Column(
                    children: [
                      Text(
                        _loadingError!,
                        style: const TextStyle(color: Colors.redAccent),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 10),
                      ElevatedButton(
                        onPressed: _loadNewPassageAndRestart,
                        child: const Text('Try Again'),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
