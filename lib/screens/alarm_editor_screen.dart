import 'package:flutter/material.dart';
import '../models/alarm_model.dart';
import '../services/alarm_storage_service.dart';
import '../services/notification_service.dart';
import 'sound_selection_screen.dart';
import '../main.dart';

class AlarmEditorScreen extends StatefulWidget {
  final AlarmModel? existingAlarm;
  const AlarmEditorScreen({super.key, this.existingAlarm});
  @override
  State<AlarmEditorScreen> createState() => _AlarmEditorScreenState();
}

class _AlarmEditorScreenState extends State<AlarmEditorScreen> {
  TimeOfDay time = const TimeOfDay(hour: 6, minute: 30);
  String domain = 'Islamic';
  String label = 'Morning Reflection';
  String soundId = 'gentle_chimes';
  String? customSoundPath, customSoundName;
  List<int> repeatDays = [];
  bool _isSaving = false;

  final storage = AlarmStorageService();

  @override
  void initState() {
    super.initState();
    if (widget.existingAlarm != null) {
      time = widget.existingAlarm!.time;
      domain = widget.existingAlarm!.domain;
      label = widget.existingAlarm!.label;
      soundId = widget.existingAlarm!.soundId;
      customSoundPath = widget.existingAlarm!.customSoundPath;
      customSoundName = widget.existingAlarm!.customSoundName;
      repeatDays = List.from(widget.existingAlarm!.repeatDays);
    }
  }

  Future<void> _save() async {
    if (_isSaving) return;
    setState(() => _isSaving = true);

    final hasPermission = await NotificationService.instance.requestPermissions();
    if (!hasPermission) {
      if (mounted) {
        setState(() => _isSaving = false);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please enable Notification and Alarm permissions in settings.')));
      }
      return;
    }

    try {
      final alarms = await storage.loadAlarms();
      final newAlarm = AlarmModel(
        id: widget.existingAlarm?.id ?? DateTime.now().millisecondsSinceEpoch % 100000,
        time: time, label: label, repeatDays: repeatDays,
        domain: domain, soundId: soundId, customSoundPath: customSoundPath, customSoundName: customSoundName,
      );
      if (widget.existingAlarm != null) {
        int index = alarms.indexWhere((e) => e['id'] == newAlarm.id);
        if (index != -1) alarms[index] = newAlarm.toMap();
      } else {
        alarms.add(newAlarm.toMap());
      }
      await storage.saveAlarms(alarms);
      await NotificationService.instance.schedule(
        id: newAlarm.id, hour: time.hour, minute: time.minute, domain: domain,
        soundId: soundId, label: label, customSoundPath: customSoundPath, repeatDays: repeatDays,
      );
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() => _isSaving = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error saving alarm: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.existingAlarm == null ? "New Alarm" : "Edit Alarm")),
      body: SafeArea(
        child: Column(
          children: [
            // SCROLLABLE CONTENT
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text("Set time", style: TextStyle(color: AppColors.textMuted, fontWeight: FontWeight.bold, fontSize: 16)),
                    const SizedBox(height: 10),
                    GestureDetector(
                      onTap: () async {
                        final t = await showTimePicker(context: context, initialTime: time);
                        if (t != null) setState(() => time = t);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 20),
                        decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(20), border: Border.all(color: AppColors.primary.withValues(alpha: 0.3))),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(time.hourOfPeriod == 0 ? '12' : time.hourOfPeriod.toString().padLeft(2, '0'), style: const TextStyle(fontSize: 42, fontWeight: FontWeight.bold, color: AppColors.textWhite)),
                            const Padding(padding: EdgeInsets.symmetric(horizontal: 10), child: Text(":", style: TextStyle(fontSize: 42, fontWeight: FontWeight.bold, color: AppColors.textWhite))),
                            Text(time.minute.toString().padLeft(2, '0'), style: const TextStyle(fontSize: 42, fontWeight: FontWeight.bold, color: AppColors.textWhite)),
                            const SizedBox(width: 20),
                            Column(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                                  decoration: BoxDecoration(color: time.period == DayPeriod.am ? AppColors.primary : Colors.transparent, borderRadius: BorderRadius.circular(6)),
                                  child: Text("AM", style: TextStyle(fontWeight: FontWeight.bold, color: time.period == DayPeriod.am ? Colors.white : Colors.grey)),
                                ),
                                const SizedBox(height: 4),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                                  decoration: BoxDecoration(color: time.period == DayPeriod.pm ? AppColors.primary : Colors.transparent, borderRadius: BorderRadius.circular(6)),
                                  child: Text("PM", style: TextStyle(fontWeight: FontWeight.bold, color: time.period == DayPeriod.pm ? Colors.white : Colors.grey)),
                                ),
                              ],
                            )
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 30),
                    const Text("Domain", style: TextStyle(color: AppColors.textMuted, fontWeight: FontWeight.bold, fontSize: 16)),
                    const SizedBox(height: 10),
                    GridView.count(
                      crossAxisCount: 2, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
                      crossAxisSpacing: 12, mainAxisSpacing: 12, childAspectRatio: 2.5,
                      children: [
                        _domainBtn('Islamic', Icons.nightlight_round),
                        _domainBtn('Motivation', Icons.bolt),
                        _domainBtn('Sports', Icons.sports_basketball),
                        _domainBtn('More', Icons.more_horiz),
                      ],
                    ),
                    const SizedBox(height: 30),
                    const Text("Repeat", style: TextStyle(color: AppColors.textMuted, fontWeight: FontWeight.bold, fontSize: 16)),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: List.generate(7, (i) {
                        final days = ['M','T','W','T','F','S','S'];
                        final isSel = repeatDays.contains(i);
                        return GestureDetector(
                          onTap: () => setState(() { isSel ? repeatDays.remove(i) : repeatDays.add(i); }),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            width: 40, height: 40,
                            decoration: BoxDecoration(
                              color: isSel ? AppColors.primary : AppColors.surface,
                              shape: BoxShape.circle,
                              border: Border.all(color: isSel ? AppColors.primary : AppColors.textMuted.withValues(alpha: 0.3)),
                            ),
                            alignment: Alignment.center,
                            child: Text(days[i], style: TextStyle(color: isSel ? Colors.white : AppColors.textMuted, fontWeight: FontWeight.bold)),
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 30),
                    const Text("Sound", style: TextStyle(color: AppColors.textMuted, fontWeight: FontWeight.bold, fontSize: 16)),
                    const SizedBox(height: 10),
                    ListTile(
                      tileColor: AppColors.surface,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: AppColors.primary.withValues(alpha: 0.3))),
                      leading: const Icon(Icons.music_note, color: AppColors.textWhite),
                      title: Text(customSoundName ?? soundId.replaceAll('_', ' ').toUpperCase(), style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.textWhite)),
                      trailing: const Icon(Icons.chevron_right, color: AppColors.textMuted),
                      onTap: () async {
                        final result = await Navigator.push<Map<String, String>>(
                          context, MaterialPageRoute(builder: (_) => SoundSelectionScreen(currentSound: soundId, currentCustomPath: customSoundPath, currentCustomName: customSoundName)),
                        );
                        if (result != null) {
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
            // FIXED SAVE BUTTON (Keyboard ke saath adjust hoga)
            Padding(
              padding: EdgeInsets.only(
                left: 24, right: 24,
                bottom: MediaQuery.of(context).viewInsets.bottom + 16,
                top: 8,
              ),
              child: SizedBox(
                width: double.infinity,
                height: 55,
                child: ElevatedButton(
                  onPressed: _isSaving ? null : _save,
                  child: _isSaving
                      ? const CircularProgressIndicator(color: Colors.white)
                      : const Text("SAVE ALARM"),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _domainBtn(String title, IconData icon) {
    final isSel = domain == title;
    return GestureDetector(
      onTap: () => setState(() => domain = title),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        decoration: BoxDecoration(
          color: isSel ? AppColors.primary : AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: isSel ? AppColors.primary : AppColors.textMuted.withValues(alpha: 0.3)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: isSel ? Colors.white : AppColors.textMuted, size: 20),
            const SizedBox(width: 8),
            Text(title, style: TextStyle(color: isSel ? Colors.white : AppColors.textMuted, fontWeight: isSel ? FontWeight.bold : FontWeight.normal)),
          ],
        ),
      ),
    );
  }
}