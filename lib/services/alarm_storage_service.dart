
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class AlarmStorageService {
  // Existing key: do not change, so previously saved alarms remain safe.
  static const String _key = 'attentio_alarms_v2';

  // Separate key for completed alarm occurrences.
  static const String _dismissedKey =
      'attentio_dismissed_occurrences_v1';

  Future<void> saveAlarms(List<Map<String, dynamic>> alarms) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(alarms);

    final saved = await prefs.setString(_key, encoded);

    if (!saved || prefs.getString(_key) != encoded) {
      throw StateError(
        'The alarm list could not be written to local storage.',
      );
    }
  }

  Future<List<Map<String, dynamic>>> loadAlarms() async {
    final prefs = await SharedPreferences.getInstance();
    final data = prefs.getString(_key);

    if (data == null || data.isEmpty) {
      return <Map<String, dynamic>>[];
    }

    final decoded = jsonDecode(data);

    if (decoded is! List) {
      throw const FormatException(
        'Saved alarm data is not a list.',
      );
    }

    return decoded
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  // Record that one specific occurrence of an alarm was dismissed.
  Future<void> markAlarmDismissed({
    required int alarmId,
    required String occurrenceKey,
  }) async {
    if (alarmId < 0 || occurrenceKey.trim().isEmpty) {
      throw ArgumentError('Invalid alarm ID or occurrence key.');
    }

    final prefs = await SharedPreferences.getInstance();
    final records = _loadDismissalRecords(prefs);

    final recordKey = '$alarmId:$occurrenceKey';

    records[recordKey] = DateTime.now().millisecondsSinceEpoch;

    // Keep storage bounded.
    if (records.length > 500) {
      final entries = records.entries.toList()
        ..sort((a, b) => a.value.compareTo(b.value));

      final removeCount = records.length - 500;

      for (final entry in entries.take(removeCount)) {
        records.remove(entry.key);
      }
    }

    await _saveDismissalRecords(prefs, records);
  }

  // Check whether this exact occurrence has already been dismissed.
  Future<bool> isAlarmDismissed({
    required int alarmId,
    required String occurrenceKey,
  }) async {
    if (alarmId < 0 || occurrenceKey.trim().isEmpty) {
      return false;
    }

    final prefs = await SharedPreferences.getInstance();
    final records = _loadDismissalRecords(prefs);

    return records.containsKey('$alarmId:$occurrenceKey');
  }

  // Clear dismissal records for one alarm, for example when it is deleted.
  Future<void> clearAlarmDismissals(int alarmId) async {
    if (alarmId < 0) return;

    final prefs = await SharedPreferences.getInstance();
    final records = _loadDismissalRecords(prefs);

    records.removeWhere(
          (key, value) => key.startsWith('$alarmId:'),
    );

    await _saveDismissalRecords(prefs, records);
  }

  // Clear all dismissal records.
  Future<void> clearAllDismissals() async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.remove(_dismissedKey);
  }

  Map<String, int> _loadDismissalRecords(
      SharedPreferences prefs,
      ) {
    final data = prefs.getString(_dismissedKey);

    if (data == null || data.isEmpty) {
      return <String, int>{};
    }

    try {
      final decoded = jsonDecode(data);

      if (decoded is! Map) {
        return <String, int>{};
      }

      return decoded.map<String, int>((key, value) {
        return MapEntry(
          key.toString(),
          value is int ? value : 0,
        );
      });
    } catch (_) {
      return <String, int>{};
    }
  }

  Future<void> _saveDismissalRecords(
      SharedPreferences prefs,
      Map<String, int> records,
      ) async {
    final encoded = jsonEncode(records);
    final saved = await prefs.setString(_dismissedKey, encoded);

    if (!saved || prefs.getString(_dismissedKey) != encoded) {
      throw StateError(
        'Alarm dismissal records could not be saved.',
      );
    }
  }
}
