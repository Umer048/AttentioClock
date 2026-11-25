import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class AlarmStorageService {
  // Keep the existing key so alarms already saved by this app are retained.
  static const String _key = 'attentio_alarms_v2';

  Future<void> saveAlarms(List<Map<String, dynamic>> alarms) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(alarms);
    final saved = await prefs.setString(_key, encoded);

    if (!saved || prefs.getString(_key) != encoded) {
      throw StateError('The alarm list could not be written to local storage.');
    }
  }

  Future<List<Map<String, dynamic>>> loadAlarms() async {
    final prefs = await SharedPreferences.getInstance();
    final data = prefs.getString(_key);
    if (data == null || data.isEmpty) return <Map<String, dynamic>>[];

    final decoded = jsonDecode(data);
    if (decoded is! List) {
      throw const FormatException('Saved alarm data is not a list.');
    }

    return decoded
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }
}
