
import 'package:flutter/material.dart';

import '../models/alarm_model.dart';
import '../services/alarm_storage_service.dart';
import '../services/notification_service.dart';
import '../services/native_alarm_controller.dart';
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

  bool _checkingPermissions = false;
  bool _exactAlarmAllowed = false;
  bool _fullScreenAllowed = false;
  bool _notificationsAllowed = false;
  bool _overlayAllowed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await storage.loadAlarms();

      if (!mounted) return;

      setState(() {
        alarms = data.map((e) => AlarmModel.fromMap(e)).toList();
      });
    } catch (e) {
      debugPrint('Could not load alarms: $e');

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not load alarms: $e')),
        );
      }
    }
  }

  List<Map<String, dynamic>> _alarmMaps(List<AlarmModel> list) {
    return list.map((alarm) => alarm.toMap()).toList();
  }

  Future<void> _restoreAlarmList(
      List<Map<String, dynamic>> previousData,
      ) async {
    await storage.saveAlarms(previousData);
  }

  Future<void> _restoreNativeAlarm(AlarmModel alarm) async {
    if (alarm.enabled) {
      await NotificationService.instance.schedule(
        id: alarm.id,
        hour: alarm.time.hour,
        minute: alarm.time.minute,
        domain: alarm.domain,
        soundId: alarm.soundId,
        label: alarm.label,
        customSoundPath: alarm.customSoundPath,
        repeatDays: List<int>.from(alarm.repeatDays),
      );
    } else {
      await NotificationService.instance.cancel(alarm.id);
    }
  }

  Future<void> _refreshPermissions() async {
    if (_checkingPermissions) return;

    setState(() => _checkingPermissions = true);

    try {
      final controller = NativeAlarmController.instance;

      final results = await Future.wait<bool>([
        controller.canScheduleExactAlarms(),
        controller.canUseFullScreenIntent(),
        controller.canPostNotifications(),
        controller.canDrawOverlays(),
      ]);

      if (!mounted) return;

      setState(() {
        _exactAlarmAllowed = results[0];
        _fullScreenAllowed = results[1];
        _notificationsAllowed = results[2];
        _overlayAllowed = results[3];
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Permission check failed: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _checkingPermissions = false);
      }
    }
  }

  Future<void> _showPermissionsDialog() async {
    await _refreshPermissions();

    if (!mounted) return;

    showDialog(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            Future<void> refreshDialog() async {
              await _refreshPermissions();

              if (mounted) {
                setDialogState(() {});
              }
            }

            return AlertDialog(
              backgroundColor: AppColors.surface,
              title: const Text(
                'Alarm Permissions',
                style: TextStyle(color: AppColors.textWhite),
              ),
              content: SizedBox(
                width: double.maxFinite,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _permissionRow(
                      'Notifications',
                      _notificationsAllowed,
                          () async {
                        await NativeAlarmController.instance
                            .openNotificationSettings();
                      },
                    ),
                    const Divider(color: Colors.white12),
                    _permissionRow(
                      'Alarms & Reminders',
                      _exactAlarmAllowed,
                          () async {
                        await NativeAlarmController.instance
                            .requestExactAlarmPermission();
                      },
                    ),
                    const Divider(color: Colors.white12),
                    _permissionRow(
                      'Full-Screen Notifications',
                      _fullScreenAllowed,
                          () async {
                        await NativeAlarmController.instance
                            .requestFullScreenIntentPermission();
                      },
                    ),
                    const Divider(color: Colors.white12),
                    _permissionRow(
                      'Display Over Other Apps (lock screen)',
                      _overlayAllowed,
                          () async {
                        await NativeAlarmController.instance
                            .requestOverlayPermission();
                      },
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'After changing a permission, return here and '
                          'refresh its status. Tap ALARM TIPS to see what '
                          'else to check so your alarm always rings.',
                      style: TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: _showAlarmTips,
                  child: const Text(
                    'ALARM TIPS',
                    style: TextStyle(color: AppColors.primary),
                  ),
                ),
                TextButton(
                  onPressed: refreshDialog,
                  child: const Text(
                    'REFRESH',
                    style: TextStyle(color: AppColors.primary),
                  ),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text(
                    'CLOSE',
                    style: TextStyle(color: AppColors.textMuted),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _tipRow(String title, String body) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: AppColors.textWhite,
              fontSize: 14,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            body,
            style: const TextStyle(
              color: AppColors.textMuted,
              fontSize: 12.5,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showAlarmTips() async {
    if (!mounted) return;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.surface,
          title: const Text(
            'Make sure your alarm rings',
            style: TextStyle(color: AppColors.textWhite),
          ),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _tipRow(
                    '1. Battery: Unrestricted',
                    'Open your phone\'s battery settings for AttentioClock '
                        'and choose "Unrestricted" or "No restrictions". '
                        'Tap BATTERY below to open the settings.',
                  ),
                  _tipRow(
                    '2. Autostart / background activity',
                    'If your phone has "Autostart", "Allow background '
                        'activity" or "Start in background", turn it ON for '
                        'AttentioClock.',
                  ),
                  _tipRow(
                    '3. Lock screen and pop-ups',
                    'In the app\'s permissions, allow "Show on lock screen" '
                        'and "Display pop-up windows while running in the '
                        'background" if your phone shows them.',
                  ),
                  _tipRow(
                    '4. Keep the app in recent apps',
                    'Do not swipe AttentioClock away from recent apps. If '
                        'your phone allows it, lock the app there so the '
                        'system does not close it.',
                  ),
                  _tipRow(
                    '5. Do not force stop',
                    'Never use "Force stop" or "Clear all" cleaners on '
                        'AttentioClock. They can cancel your alarms.',
                  ),
                  _tipRow(
                    '6. After restarting your phone',
                    'Open AttentioClock once after every restart.',
                  ),
                  const Text(
                    'Setting names differ between phone brands, so look for '
                        'the closest option in your phone\'s settings.',
                    style: TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 12,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () async {
                try {
                  await NativeAlarmController.instance.openBatterySettings();
                } catch (_) {}
              },
              child: const Text(
                'BATTERY',
                style: TextStyle(color: AppColors.primary),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text(
                'CLOSE',
                style: TextStyle(color: AppColors.textMuted),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _permissionRow(
      String title,
      bool allowed,
      VoidCallback onPressed,
      ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Icon(
            allowed
                ? Icons.check_circle
                : Icons.warning_amber_rounded,
            color: allowed ? Colors.green : Colors.orange,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                color: AppColors.textWhite,
                fontSize: 13,
              ),
            ),
          ),
          TextButton(
            onPressed: allowed ? null : onPressed,
            child: Text(
              allowed ? 'ON' : 'ENABLE',
              style: TextStyle(
                color: allowed ? Colors.green : AppColors.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _toggleAlarm(
      AlarmModel alarm,
      bool enabled,
      ) async {
    final previousEnabled = alarm.enabled;

    if (previousEnabled == enabled) return;

    // Keep an untouched copy for rollback.
    final previousData = _alarmMaps(alarms);

    setState(() {
      alarm.enabled = enabled;
    });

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
          repeatDays: List<int>.from(alarm.repeatDays),
        );
      } else {
        await NotificationService.instance.cancel(alarm.id);
      }

      // Persist only after the native operation succeeds.
      await storage.saveAlarms(_alarmMaps(alarms));
    } catch (e) {
      debugPrint('Alarm toggle failed: $e');

      // Restore the original enabled state and saved data.
      alarm.enabled = previousEnabled;

      try {
        await _restoreAlarmList(previousData);
        await _restoreNativeAlarm(alarm);
      } catch (rollbackError) {
        debugPrint('Alarm toggle rollback failed: $rollbackError');
      }

      if (!mounted) return;

      setState(() {});

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not update alarm: $e'),
          duration: const Duration(seconds: 5),
        ),
      );
    }
  }

  Future<void> _deleteAlarm(int index) async {
    if (index < 0 || index >= alarms.length) return;

    final alarm = alarms[index];

    // Preserve original data in case deletion fails.
    final previousData = _alarmMaps(alarms);

    try {
      await NotificationService.instance.cancel(alarm.id);

      final updatedAlarms = List<AlarmModel>.from(alarms)
        ..removeAt(index);

      await storage.saveAlarms(_alarmMaps(updatedAlarms));

      if (!mounted) return;

      setState(() {
        alarms = updatedAlarms;
      });
    } catch (e) {
      debugPrint('Alarm deletion failed: $e');

      try {
        await _restoreAlarmList(previousData);
        await _restoreNativeAlarm(alarm);
      } catch (rollbackError) {
        debugPrint('Alarm deletion rollback failed: $rollbackError');
      }

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not delete alarm: $e'),
          duration: const Duration(seconds: 5),
        ),
      );
    }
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

    if (mounted) {
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Center(
          child: Text(
            'ATTENTIOCLOCK',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              letterSpacing: 2,
            ),
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(
              Icons.settings,
              color: AppColors.textMuted,
            ),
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
              child: const Icon(
                Icons.alarm_add,
                size: 60,
                color: AppColors.textMuted,
              ),
            ),
            const SizedBox(height: 24),
            const Text(
              'No alarms yet',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 20,
                color: AppColors.textWhite,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Create an alarm and start building\na better routine.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.textMuted,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 40),
            SizedBox(
              width: 200,
              height: 50,
              child: ElevatedButton.icon(
                onPressed: () => _openEditor(),
                icon: const Icon(
                  Icons.add,
                  color: Colors.white,
                ),
                label: const Text(
                  'ADD ALARM',
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ),
          ],
        ),
      )
          : ListView.builder(
        padding: const EdgeInsets.all(20),
        itemCount: alarms.length,
        itemBuilder: (context, i) {
          final alarm = alarms[i];

          return GestureDetector(
            onTap: () => _openEditor(alarm: alarm),
            child: Container(
              margin: const EdgeInsets.only(bottom: 16),
              padding: const EdgeInsets.symmetric(
                horizontal: 20,
                vertical: 20,
              ),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: AppColors.primary.withValues(alpha: 0.3),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          alarm.formattedTime,
                          style: const TextStyle(
                            fontSize: 36,
                            fontWeight: FontWeight.w400,
                            color: AppColors.textWhite,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            const Icon(
                              Icons.book,
                              size: 14,
                              color: AppColors.textMuted,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                '${alarm.domain} • ${alarm.label}',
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
                        value: alarm.enabled,
                        activeThumbColor: Colors.white,
                        activeTrackColor: AppColors.primary,
                        inactiveThumbColor: Colors.grey,
                        inactiveTrackColor: AppColors.surface,
                        onChanged: (value) =>
                            _toggleAlarm(alarm, value),
                      ),
                      IconButton(
                        icon: const Icon(
                          Icons.delete_outline,
                          color: AppColors.primary,
                        ),
                        onPressed: () async {
                          final confirm = await showDialog<bool>(
                            context: context,
                            builder: (dialogContext) => AlertDialog(
                              backgroundColor: AppColors.surface,
                              title: const Text(
                                'Delete Alarm?',
                                style: TextStyle(
                                  color: AppColors.textWhite,
                                ),
                              ),
                              content: const Text(
                                'Are you sure you want to delete this alarm?',
                                style: TextStyle(
                                  color: AppColors.textMuted,
                                ),
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () =>
                                      Navigator.pop(dialogContext, false),
                                  child: const Text(
                                    'Cancel',
                                    style: TextStyle(
                                      color: AppColors.textMuted,
                                    ),
                                  ),
                                ),
                                TextButton(
                                  onPressed: () =>
                                      Navigator.pop(dialogContext, true),
                                  child: const Text(
                                    'Delete',
                                    style: TextStyle(
                                      color: AppColors.primary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );

                          if (confirm == true && mounted) {
                            await _deleteAlarm(i);
                          }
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
