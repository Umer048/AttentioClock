import 'package:flutter/material.dart';
import 'package:app_settings/app_settings.dart';
import '../models/alarm_model.dart';
import '../services/alarm_storage_service.dart';
import '../services/notification_service.dart';
import 'alarm_editor_screen.dart';
import '../main.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final storage = AlarmStorageService();
  List<AlarmModel> alarms = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final data = await storage.loadAlarms();
    if (mounted) {
      setState(() => alarms = data.map((e) => AlarmModel.fromMap(e)).toList());
    }
  }

  Future<void> _toggleAlarm(AlarmModel alarm, bool enabled) async {
    final previous = alarm.enabled;
    setState(() => alarm.enabled = enabled);
    try {
      if (enabled) {
        await NotificationService.instance.schedule(
          id: alarm.id,
          hour: alarm.time.hour,
          minute: alarm.time.minute,
          domain: alarm.domain,
          soundId: alarm.soundId,
          label: alarm.label,
          customSoundPath: alarm.customSoundPath,
          repeatDays: alarm.repeatDays,
        );
      } else {
        await NotificationService.instance.cancel(alarm.id);
      }

      await storage.saveAlarms(alarms.map((item) => item.toMap()).toList());
    } catch (e) {
      if (mounted) {
        setState(() => alarm.enabled = previous);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not update alarm: $e')),
        );
      }
    }
  }

  Future<void> _deleteAlarm(int index) async {
    final a = alarms[index];
    await NotificationService.instance.cancel(a.id);

    if (mounted) {
      setState(() => alarms.removeAt(index));
    }
    await storage.saveAlarms(alarms.map((e) => e.toMap()).toList());
  }

  Future<void> _openEditor({AlarmModel? alarm}) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => alarm == null
            ? const AlarmEditorScreen()
            : AlarmEditorScreen(existingAlarm: alarm),
      ),
    );
    _load();
  }

  void _showPermissionsDialog() {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text("Permissions Required",
            style: TextStyle(color: AppColors.textWhite)),
        content: const Text(
          "To make alarm screen open automatically (without clicking notification), please enable:\n\n"
          "1. Display over other apps\n2. Full screen notifications\n3. Alarms & Reminders",
          style: TextStyle(color: AppColors.textMuted),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              AppSettings.openAppSettings(type: AppSettingsType.notification);
            },
            child: const Text("Open Settings",
                style: TextStyle(color: AppColors.primary)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Center(
          child: Text(
            "ATTENTIOCLOCK",
            style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 2),
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings, color: AppColors.textMuted),
            onPressed: _showPermissionsDialog,
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: CircleAvatar(
              backgroundColor: AppColors.primary,
              radius: 24,
              child: IconButton(
                icon: const Icon(Icons.add, color: Colors.white),
                onPressed: () => _openEditor(),
              ),
            ),
          ),
        ],
      ),
      body: alarms.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.surface),
                    ),
                    child: const Icon(Icons.alarm_add,
                        size: 60, color: AppColors.textMuted),
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    "No alarms yet",
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 20,
                      color: AppColors.textWhite,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    "Create an alarm and start building\na better routine.",
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.textMuted, fontSize: 14),
                  ),
                  const SizedBox(height: 40),
                  SizedBox(
                    width: 200,
                    height: 50,
                    child: ElevatedButton.icon(
                      onPressed: () => _openEditor(),
                      icon: const Icon(Icons.add, color: Colors.white),
                      label: const Text("ADD ALARM",
                          style: TextStyle(color: Colors.white)),
                    ),
                  ),
                ],
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(20),
              itemCount: alarms.length,
              itemBuilder: (context, i) {
                final a = alarms[i];
                return GestureDetector(
                  onTap: () => _openEditor(alarm: a),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 16),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 20, vertical: 20),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                          color: AppColors.primary.withValues(alpha: 0.3)),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                a.formattedTime,
                                style: const TextStyle(
                                  fontSize: 36,
                                  fontWeight: FontWeight.w400,
                                  color: AppColors.textWhite,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  const Icon(Icons.book,
                                      size: 14, color: AppColors.textMuted),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      "${a.domain} • ${a.label}",
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: AppColors.textMuted,
                                        fontSize: 14,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        Column(
                          children: [
                            Switch(
                              value: a.enabled,
                              activeThumbColor: Colors.white,
                              activeTrackColor: AppColors.primary,
                              inactiveThumbColor: Colors.grey,
                              inactiveTrackColor: AppColors.surface,
                              onChanged: (v) => _toggleAlarm(a, v),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline,
                                  color: AppColors.primary),
                              onPressed: () async {
                                final confirm = await showDialog<bool>(
                                  context: context,
                                  builder: (dialogContext) => AlertDialog(
                                    backgroundColor: AppColors.surface,
                                    title: const Text("Delete Alarm?",
                                        style: TextStyle(
                                            color: AppColors.textWhite)),
                                    content: const Text(
                                      "Are you sure you want to delete this alarm?",
                                      style:
                                          TextStyle(color: AppColors.textMuted),
                                    ),
                                    actions: [
                                      TextButton(
                                        onPressed: () =>
                                            Navigator.pop(dialogContext, false),
                                        child: const Text("Cancel",
                                            style: TextStyle(
                                                color: AppColors.textMuted)),
                                      ),
                                      TextButton(
                                        onPressed: () =>
                                            Navigator.pop(dialogContext, true),
                                        child: const Text("Delete",
                                            style: TextStyle(
                                                color: AppColors.primary)),
                                      ),
                                    ],
                                  ),
                                );
                                if (confirm == true) _deleteAlarm(i);
                              },
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}
