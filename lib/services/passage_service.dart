
import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/passage.dart';

class PassageService {
  static const int minimumQuestions = 3;

  static const List<String> domains = [
    'Islamic',
    'Motivation',
    'Sports',
  ];

  Future<Passage> getNextPassage(String domain) async {
    if (domain.toLowerCase() == 'more') {
      return _getNextFromAllDomains();
    }

    try {
      return await _getPassageFromDomain(domain);
    } catch (e) {
      if (domain.toLowerCase() != 'islamic') {
        try {
          return await _getPassageFromDomain('Islamic');
        } catch (fallbackError) {
          throw Exception(
            'No valid passage with at least 3 questions found. '
                'Domain error: $e. Islamic fallback error: $fallbackError',
          );
        }
      }

      rethrow;
    }
  }

  Future<List<Passage>> _loadEligiblePassages(String domain) async {
    final path =
        'assets/data/${domain.toLowerCase()}/passages.json';

    final jsonString = await rootBundle.loadString(path);
    final jsonList = jsonDecode(jsonString) as List;

    final passages = jsonList
        .map((json) => Passage.fromJson(json))
        .where((passage) =>
    passage.questions.length >= minimumQuestions)
        .toList();

    if (passages.isEmpty) {
      throw Exception(
        'No passages with at least $minimumQuestions questions in $path',
      );
    }

    return passages;
  }

  Future<Passage> _getPassageFromDomain(String domain) async {
    final passages = await _loadEligiblePassages(domain);
    final prefs = await SharedPreferences.getInstance();

    final key = 'passage_seen_indices_$domain';
    final storedSeen = prefs.getStringList(key) ?? [];

    final eligibleIndices =
    List.generate(passages.length, (index) => index);

    final seen = storedSeen
        .where((value) =>
        eligibleIndices.contains(int.tryParse(value)))
        .toSet();

    if (seen.length >= passages.length) {
      seen.clear();
    }

    final available = eligibleIndices
        .where((index) => !seen.contains(index.toString()))
        .toList();

    final selectedIndex =
    available[Random().nextInt(available.length)];

    seen.add(selectedIndex.toString());

    await prefs.setStringList(
      key,
      seen.map((value) => value.toString()).toList(),
    );

    return passages[selectedIndex];
  }

  Future<Passage> _getNextFromAllDomains() async {
    final prefs = await SharedPreferences.getInstance();

    final Map<String, List<Passage>> passagePools = {};
    final Map<String, List<int>> availableIndices = {};

    for (final domain in domains) {
      try {
        final passages = await _loadEligiblePassages(domain);
        passagePools[domain] = passages;

        final key = 'passage_seen_indices_$domain';
        final storedSeen = prefs.getStringList(key) ?? [];

        final seen = storedSeen
            .map((value) => int.tryParse(value))
            .whereType<int>()
            .where((index) => index >= 0 && index < passages.length)
            .toSet();

        availableIndices[domain] = List.generate(
          passages.length,
              (index) => index,
        ).where((index) => !seen.contains(index)).toList();
      } catch (_) {
        // Skip a category if its asset cannot be loaded.
      }
    }

    if (passagePools.isEmpty) {
      throw Exception(
        'No valid passages found in Islamic, Motivation or Sports.',
      );
    }

    var totalAvailable = availableIndices.values
        .fold<int>(0, (total, indices) => total + indices.length);

    if (totalAvailable == 0) {
      for (final domain in passagePools.keys) {
        availableIndices[domain] =
            List.generate(passagePools[domain]!.length, (i) => i);
      }
    }

    final choices = <MapEntry<String, int>>[];

    for (final entry in availableIndices.entries) {
      for (final index in entry.value) {
        choices.add(MapEntry(entry.key, index));
      }
    }

    if (choices.isEmpty) {
      throw Exception('No unused eligible passages available.');
    }

    final selected = choices[Random().nextInt(choices.length)];
    final domain = selected.key;
    final selectedIndex = selected.value;

    final key = 'passage_seen_indices_$domain';
    final storedSeen = prefs.getStringList(key) ?? [];

    final seen = storedSeen
        .map((value) => int.tryParse(value))
        .whereType<int>()
        .where((index) =>
    index >= 0 &&
        index < passagePools[domain]!.length)
        .toSet();

    if (totalAvailable == 0) {
      seen.clear();
    }

    seen.add(selectedIndex);

    await prefs.setStringList(
      key,
      seen.map((index) => index.toString()).toList(),
    );

    return passagePools[domain]![selectedIndex];
  }
}
