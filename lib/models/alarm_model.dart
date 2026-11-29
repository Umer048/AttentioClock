import 'package:flutter/material.dart';

class AlarmModel {
  final int id;
  TimeOfDay time;
  String label;
  List<int> repeatDays;
  bool enabled;
  String domain;
  String soundId;
  String? customSoundPath;
  String? customSoundName;

  AlarmModel({
    required this.id,
    required this.time,
    required this.label,
    required this.repeatDays,
    this.enabled = true,
    this.domain = 'Islamic',
    this.soundId = 'gentle_chimes',
    this.customSoundPath,
    this.customSoundName,
  });

  String get formattedTime {
    final hour = time.hourOfPeriod == 0 ? 12 : time.hourOfPeriod;
    final minute = time.minute.toString().padLeft(2, '0');
    final period = time.period == DayPeriod.am ? 'AM' : 'PM';
    return '$hour:$minute $period';
  }

  String get repeatDescription {
    if (repeatDays.isEmpty) return 'Once';
    if (repeatDays.length == 7) return 'Every day';

    const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final sortedDays = repeatDays.where((day) => day >= 0 && day < 7).toList()
      ..sort();
    return sortedDays.map((day) => days[day]).join(' · ');
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'hour': time.hour,
        'minute': time.minute,
        'label': label,
        'repeatDays': repeatDays,
        'enabled': enabled,
        'domain': domain,
        'soundId': soundId,
        'customSoundPath': customSoundPath,
        'customSoundName': customSoundName,
      };

  factory AlarmModel.fromMap(Map<String, dynamic> map) {
    final rawId = map['id'];
    final rawHour = map['hour'];
    final rawMinute = map['minute'];
    final id = rawId is num ? rawId.toInt() : int.parse('$rawId');
    final hour = rawHour is num ? rawHour.toInt() : int.parse('$rawHour');
    final minute =
        rawMinute is num ? rawMinute.toInt() : int.parse('$rawMinute');
    final rawDays = map['repeatDays'] as List? ?? const [];
    final repeatDays = rawDays
        .whereType<num>()
        .map((day) => day.toInt())
        .where((day) => day >= 0 && day < 7)
        .toSet()
        .toList()
      ..sort();

    const validDomains = {'Islamic', 'Motivation', 'Sports', 'More'};
    final savedDomain = map['domain'] as String?;

    return AlarmModel(
      id: id,
      time: TimeOfDay(
          hour: hour.clamp(0, 23).toInt(), minute: minute.clamp(0, 59).toInt()),
      label: map['label'] as String? ?? '',
      repeatDays: repeatDays,
      enabled: map['enabled'] as bool? ?? true,
      domain: validDomains.contains(savedDomain) ? savedDomain! : 'Islamic',
      soundId: map['soundId'] as String? ?? 'gentle_chimes',
      customSoundPath: map['customSoundPath'] as String?,
      customSoundName: map['customSoundName'] as String?,
    );
  }
}
