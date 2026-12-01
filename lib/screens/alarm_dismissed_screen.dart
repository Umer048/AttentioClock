
import 'package:flutter/material.dart';

import '../main.dart';
import '../services/alarm_storage_service.dart';

class AlarmDismissedScreen extends StatefulWidget {
  final int attempts;
  final int? alarmId;
  final String? occurrenceKey;

  const AlarmDismissedScreen({
    super.key,
    required this.attempts,
    this.alarmId,
    this.occurrenceKey,
  });

  @override
  State<AlarmDismissedScreen> createState() =>
      _AlarmDismissedScreenState();
}

class _AlarmDismissedScreenState
    extends State<AlarmDismissedScreen> {
  final AlarmStorageService _storage = AlarmStorageService();

  bool _isSaving = true;
  bool _saveFailed = false;

  @override
  void initState() {
    super.initState();
    _recordDismissal();
  }

  String _todayOccurrenceKey() {
    final now = DateTime.now();

    final year = now.year.toString().padLeft(4, '0');
    final month = now.month.toString().padLeft(2, '0');
    final day = now.day.toString().padLeft(2, '0');

    return '$year-$month-$day';
  }

  Future<void> _recordDismissal() async {
    if (mounted) {
      setState(() {
        _isSaving = true;
        _saveFailed = false;
      });
    }

    try {
      final id = widget.alarmId;

      if (id != null && id >= 0) {
        final key = widget.occurrenceKey?.trim().isNotEmpty == true
            ? widget.occurrenceKey!
            : _todayOccurrenceKey();

        await _storage.markAlarmDismissed(
          alarmId: id,
          occurrenceKey: key,
        );
      }

      if (!mounted) return;

      setState(() {
        _isSaving = false;
        _saveFailed = false;
      });
    } catch (e) {
      debugPrint('Alarm dismissal save error: $e');

      if (!mounted) return;

      setState(() {
        _isSaving = false;
        _saveFailed = true;
      });
    }
  }

  void _backToAlarms() {
    if (_isSaving || _saveFailed) return;

    Navigator.popUntil(
      context,
          (route) => route.isFirst,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            children: [
              const Spacer(),

              const Icon(
                Icons.check_circle_rounded,
                color: AppColors.primary,
                size: 90,
              ),

              const SizedBox(height: 28),

              const Text(
                'Alarm Dismissed',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.textWhite,
                  fontSize: 30,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 12),

              const Text(
                'Great job! You completed your reflection.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 16,
                ),
              ),

              const SizedBox(height: 36),

              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(
                  children: [
                    const Text(
                      'QUIZ ATTEMPTS',
                      style: TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 13,
                        letterSpacing: 2,
                      ),
                    ),

                    const SizedBox(height: 12),

                    Text(
                      '${widget.attempts}',
                      style: const TextStyle(
                        color: AppColors.primary,
                        fontSize: 42,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),

              const Spacer(),

              if (_saveFailed) ...[
                const Text(
                  'Could not save alarm dismissal. Please try again.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.redAccent,
                    fontSize: 14,
                  ),
                ),

                const SizedBox(height: 12),

                SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: OutlinedButton(
                    onPressed: _recordDismissal,
                    child: const Text('RETRY SAVE'),
                  ),
                ),

                const SizedBox(height: 12),
              ],

              SizedBox(
                width: double.infinity,
                height: 60,
                child: ElevatedButton(
                  onPressed: (_isSaving || _saveFailed)
                      ? null
                      : _backToAlarms,
                  child: _isSaving
                      ? const CircularProgressIndicator(
                    color: Colors.white,
                  )
                      : const Text('BACK TO ALARMS'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
