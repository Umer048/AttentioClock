
import 'package:flutter/material.dart';

import '../models/alarm_model.dart';
import '../services/alarm_storage_service.dart';
import '../services/notification_service.dart';
import 'sound_selection_screen.dart';
import '../main.dart';

class AlarmEditorScreen extends StatefulWidget {
  final AlarmModel? existingAlarm;

  const AlarmEditorScreen({
    super.key,
    this.existingAlarm,
  });

  @override
  State<AlarmEditorScreen> createState() => _AlarmEditorScreenState();
}

class _AlarmEditorScreenState extends State<AlarmEditorScreen> {
  TimeOfDay time = const TimeOfDay(hour: 6, minute: 30);

  String domain = 'Islamic';
  String label = 'Morning Reflection';
  String soundId = 'gentle_chimes';

  String? customSoundPath;
  String? customSoundName;

  List<int> repeatDays = [];

  bool _isSaving = false;

  final AlarmStorageService storage = AlarmStorageService();

  @override
  void initState() {
    super.initState();

    final alarm = widget.existingAlarm;

    if (alarm != null) {
      time = alarm.time;
      domain = alarm.domain;
      label = alarm.label;
      soundId = alarm.soundId;
      customSoundPath = alarm.customSoundPath;
      customSoundName = alarm.customSoundName;
      repeatDays = List<int>.from(alarm.repeatDays);
    }
  }

  int _generateUniqueAlarmId(List<Map<String, dynamic>> alarms) {
    final usedIds = alarms
        .map((alarm) => alarm['id'])
        .whereType<num>()
        .map((id) => id.toInt())
        .toSet();

    var candidate = DateTime.now().millisecondsSinceEpoch % 100000;

    if (candidate <= 0) candidate = 1;

    while (usedIds.contains(candidate)) {
      candidate++;

      if (candidate > 99999) {
        candidate = 1;
      }
    }

    return candidate;
  }

  Future<void> _restorePreviousState(
      List<Map<String, dynamic>> previousAlarms,
      int alarmId,
      ) async {
    // Restore previously saved alarm data.
    await storage.saveAlarms(previousAlarms);

    final previousAlarm = previousAlarms.cast<Map<String, dynamic>?>().firstWhere(
          (alarm) => alarm?['id'] == alarmId,
      orElse: () => null,
    );

    if (previousAlarm == null) {
      // This was a newly created alarm.
      await NotificationService.instance.cancel(alarmId);
      return;
    }

    final oldAlarm = AlarmModel.fromMap(previousAlarm);

    if (oldAlarm.enabled) {
      // Restore the previous native schedule.
      await NotificationService.instance.schedule(
        id: oldAlarm.id,
        hour: oldAlarm.time.hour,
        minute: oldAlarm.time.minute,
        domain: oldAlarm.domain,
        soundId: oldAlarm.soundId,
        label: oldAlarm.label,
        customSoundPath: oldAlarm.customSoundPath,
        repeatDays: List<int>.from(oldAlarm.repeatDays),
      );
    } else {
      await NotificationService.instance.cancel(oldAlarm.id);
    }
  }

  Future<void> _save() async {
    if (_isSaving) return;

    setState(() {
      _isSaving = true;
    });

    List<Map<String, dynamic>>? previousAlarms;
    int? alarmId;
    bool storageWasUpdated = false;

    try {
      final loadedAlarms = await storage.loadAlarms();

      // Keep an untouched copy for rollback.
      previousAlarms = loadedAlarms
          .map((alarm) => Map<String, dynamic>.from(alarm))
          .toList();

      alarmId = widget.existingAlarm?.id ??
          _generateUniqueAlarmId(loadedAlarms);

      // Editing preserves the existing enabled/disabled state.
      // New alarms are enabled by default.
      final bool isEnabled =
          widget.existingAlarm?.enabled ?? true;

      final newAlarm = AlarmModel(
        id: alarmId,
        time: time,
        label: label.trim(),
        repeatDays: List<int>.from(repeatDays),
        enabled: isEnabled,
        domain: domain,
        soundId: soundId,
        customSoundPath: customSoundPath,
        customSoundName: customSoundName,
      );

      final updatedAlarms = loadedAlarms
          .map((alarm) => Map<String, dynamic>.from(alarm))
          .toList();

      final index = updatedAlarms.indexWhere(
            (alarm) => alarm['id'] == alarmId,
      );

      if (index != -1) {
        updatedAlarms[index] = newAlarm.toMap();
      } else {
        updatedAlarms.add(newAlarm.toMap());
      }

      // Save the new data first so the receiver can read it.
      await storage.saveAlarms(updatedAlarms);
      storageWasUpdated = true;

      // Native Android is the actual alarm scheduler.
      if (newAlarm.enabled) {
        await NotificationService.instance.schedule(
          id: alarmId,
          hour: time.hour,
          minute: time.minute,
          domain: domain,
          soundId: soundId,
          label: label.trim(),
          customSoundPath: customSoundPath,
          repeatDays: List<int>.from(repeatDays),
        );
      } else {
        await NotificationService.instance.cancel(alarmId);
      }

      if (!mounted) return;

      Navigator.pop(context);
    } catch (error) {
      // If anything fails after storage was updated,
      // restore the previous data and previous schedule.
      if (storageWasUpdated &&
          previousAlarms != null &&
          alarmId != null) {
        try {
          await _restorePreviousState(previousAlarms, alarmId);
        } catch (rollbackError) {
          debugPrint('Alarm rollback failed: $rollbackError');
        }
      }

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error saving alarm: $error'),
          duration: const Duration(seconds: 5),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.existingAlarm == null ? 'New Alarm' : 'Edit Alarm',
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Set time',
                      style: TextStyle(
                        color: AppColors.textMuted,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 10),

                    GestureDetector(
                      onTap: () async {
                        final selectedTime = await showTimePicker(
                          context: context,
                          initialTime: time,
                        );

                        if (selectedTime != null && mounted) {
                          setState(() {
                            time = selectedTime;
                          });
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          vertical: 20,
                          horizontal: 20,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: AppColors.primary.withValues(alpha: 0.3),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              time.hourOfPeriod == 0
                                  ? '12'
                                  : time.hourOfPeriod
                                  .toString()
                                  .padLeft(2, '0'),
                              style: const TextStyle(
                                fontSize: 42,
                                fontWeight: FontWeight.bold,
                                color: AppColors.textWhite,
                              ),
                            ),
                            const Padding(
                              padding: EdgeInsets.symmetric(horizontal: 10),
                              child: Text(
                                ':',
                                style: TextStyle(
                                  fontSize: 42,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.textWhite,
                                ),
                              ),
                            ),
                            Text(
                              time.minute.toString().padLeft(2, '0'),
                              style: const TextStyle(
                                fontSize: 42,
                                fontWeight: FontWeight.bold,
                                color: AppColors.textWhite,
                              ),
                            ),
                            const SizedBox(width: 20),
                            Column(
                              children: [
                                _periodChip(
                                  'AM',
                                  time.period == DayPeriod.am,
                                ),
                                const SizedBox(height: 4),
                                _periodChip(
                                  'PM',
                                  time.period == DayPeriod.pm,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 30),

                    const Text(
                      'Domain',
                      style: TextStyle(
                        color: AppColors.textMuted,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 10),

                    GridView.count(
                      crossAxisCount: 2,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                      childAspectRatio: 2.5,
                      children: [
                        _domainBtn('Islamic', Icons.nightlight_round),
                        _domainBtn('Motivation', Icons.bolt),
                        _domainBtn('Sports', Icons.sports_basketball),
                        _domainBtn('More', Icons.more_horiz),
                      ],
                    ),

                    const SizedBox(height: 30),

                    const Text(
                      'Repeat',
                      style: TextStyle(
                        color: AppColors.textMuted,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 10),

                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: List.generate(7, (i) {
                        const days = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

                        final isSelected = repeatDays.contains(i);

                        return GestureDetector(
                          onTap: () {
                            setState(() {
                              if (isSelected) {
                                repeatDays.remove(i);
                              } else {
                                repeatDays.add(i);
                              }
                            });
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? AppColors.primary
                                  : AppColors.surface,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: isSelected
                                    ? AppColors.primary
                                    : AppColors.textMuted.withValues(
                                  alpha: 0.3,
                                ),
                              ),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              days[i],
                              style: TextStyle(
                                color: isSelected
                                    ? Colors.white
                                    : AppColors.textMuted,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        );
                      }),
                    ),

                    const SizedBox(height: 30),

                    const Text(
                      'Sound',
                      style: TextStyle(
                        color: AppColors.textMuted,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 10),

                    ListTile(
                      tileColor: AppColors.surface,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: BorderSide(
                          color: AppColors.primary.withValues(alpha: 0.3),
                        ),
                      ),
                      leading: const Icon(
                        Icons.music_note,
                        color: AppColors.textWhite,
                      ),
                      title: Text(
                        customSoundName ??
                            soundId.replaceAll('_', ' ').toUpperCase(),
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: AppColors.textWhite,
                        ),
                      ),
                      trailing: const Icon(
                        Icons.chevron_right,
                        color: AppColors.textMuted,
                      ),
                      onTap: () async {
                        final result =
                        await Navigator.push<Map<String, String>>(
                          context,
                          MaterialPageRoute(
                            builder: (_) => SoundSelectionScreen(
                              currentSound: soundId,
                              currentCustomPath: customSoundPath,
                              currentCustomName: customSoundName,
                            ),
                          ),
                        );

                        if (result != null && mounted) {
                          setState(() {
                            soundId = result['id']!;
                            customSoundPath = result['path'];
                            customSoundName = result['name'];
                          });
                        }
                      },
                    ),
                  ],
                ),
              ),
            ),

            Padding(
              padding: EdgeInsets.only(
                left: 24,
                right: 24,
                bottom: MediaQuery.of(context).viewInsets.bottom + 16,
                top: 8,
              ),
              child: SizedBox(
                width: double.infinity,
                height: 55,
                child: ElevatedButton(
                  onPressed: _isSaving ? null : _save,
                  child: _isSaving
                      ? const CircularProgressIndicator(
                    color: Colors.white,
                  )
                      : const Text('SAVE ALARM'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _periodChip(String text, bool selected) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 4,
      ),
      decoration: BoxDecoration(
        color: selected ? AppColors.primary : Colors.transparent,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontWeight: FontWeight.bold,
          color: selected ? Colors.white : Colors.grey,
        ),
      ),
    );
  }

  Widget _domainBtn(String title, IconData icon) {
    final isSelected = domain == title;

    return GestureDetector(
      onTap: () {
        setState(() {
          domain = title;
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primary : AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected
                ? AppColors.primary
                : AppColors.textMuted.withValues(alpha: 0.3),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              color: isSelected ? Colors.white : AppColors.textMuted,
              size: 20,
            ),
            const SizedBox(width: 8),
            Text(
              title,
              style: TextStyle(
                color: isSelected ? Colors.white : AppColors.textMuted,
                fontWeight:
                isSelected ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
