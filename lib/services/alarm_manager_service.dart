import 'package:flutter/foundation.dart';

import 'notification_service.dart';

/// Compatibility wrapper.
///
/// Alarm scheduling is handled by NotificationService.
/// This avoids running two separate alarm schedulers.
class AlarmManagerService {
  static final AlarmManagerService instance = AlarmManagerService._();

  AlarmManagerService._();

  bool _initialized = false;

  Future<void> init() async {
    if (_initialized) return;

    // NotificationService is responsible for initialization.
    _initialized = true;

    debugPrint('AlarmManagerService compatibility wrapper initialized.');
  }

  Future<void> scheduleAlarm({
    required int id,
    required DateTime time,
    required String domain,
    required String soundId,
    required String label,
    String? customSoundPath,
  }) async {
    await init();

    await NotificationService.instance.schedule(
      id: id,
      hour: time.hour,
      minute: time.minute,
      domain: domain,
      soundId: soundId,
      label: label,
      customSoundPath: customSoundPath,
      repeatDays: const [],
    );

    debugPrint('Alarm scheduled through NotificationService: $id');
  }

  Future<void> cancelAlarm(int id) async {
    await NotificationService.instance.cancel(id);

    debugPrint('Alarm cancelled: $id');
  }
}
