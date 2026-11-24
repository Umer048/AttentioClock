import 'package:flutter/material.dart';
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
    setState(() => alarms = data.map((e) => AlarmModel.fromMap(e)).toList());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("My Alarms", style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.gold)),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 20),
            child: CircleAvatar(
              backgroundColor: AppColors.gold,
              radius: 24,
              child: IconButton(
                icon: const Icon(Icons.add, color: AppColors.background),
                onPressed: () async {
                  await Navigator.push(context, MaterialPageRoute(builder: (_) => const AlarmEditorScreen()));
                  _load();
                },
              ),
            ),
          )
        ],
      ),
      body: alarms.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.alarm_off, size: 80, color: AppColors.gold.withValues(alpha: 0.2)),
                  const SizedBox(height: 20),
                  const Text("No alarms yet.", style: TextStyle(fontSize: 18, color: AppColors.gold, fontWeight: FontWeight.bold)),
                  const Text("Tap + to add your first alarm.", style: TextStyle(color: AppColors.goldLight)),
                ],
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(20),
              itemCount: alarms.length,
              itemBuilder: (context, i) {
                final a = alarms[i];
                return GestureDetector(
                  onTap: () async {
                    await Navigator.push(context, MaterialPageRoute(builder: (_) => AlarmEditorScreen(existingAlarm: a)));
                    _load();
                  },
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 16),
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
                    decoration: BoxDecoration(
                      color: AppColors.surface, // Dark Card
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppColors.gold.withValues(alpha: 0.3)),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(a.formattedTime, style: const TextStyle(fontSize: 36, fontWeight: FontWeight.w400, color: AppColors.gold)),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  const Icon(Icons.book, size: 14, color: AppColors.gold),
                                  const SizedBox(width: 6),
                                  Text("${a.domain} • ${a.label}", style: const TextStyle(color: AppColors.goldLight, fontSize: 14, fontWeight: FontWeight.w500)),
                                ],
                              ),
                            ],
                          ),
                        ),
                        Switch(
                          value: a.enabled, 
                          activeThumbColor: AppColors.gold,
                          activeTrackColor: AppColors.maroon,
                          inactiveThumbColor: Colors.grey,
                          inactiveTrackColor: AppColors.surface,
                          onChanged: (v) async {
                            setState(() => a.enabled = v);
                            await storage.saveAlarms(alarms.map((e) => e.toMap()).toList());
                            if (v) {
                              await NotificationService.instance.schedule(id: a.id, hour: a.time.hour, minute: a.time.minute, domain: a.domain, soundId: a.soundId, label: a.label, customSoundPath: a.customSoundPath);
                            } else {
                              await NotificationService.instance.cancel(a.id);
                            }
                          },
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