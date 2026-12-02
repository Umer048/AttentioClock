import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/passage.dart';

/// Chooses the next passage.
///
/// No passage is repeated until every passage of that category has been
/// shown once. Progress is stored by passage ID (not list position), so
/// editing or adding passages in the JSON files never causes repeats.
class PassageService {
  static const int minimumQuestions = 3;

  static const List<String> domains = [
    'Islamic',
    'Motivation',
    'Sports',
  ];

  // Makes sure two screens can never pick a passage at the same moment.
  static Future<void> _lock = Future<void>.value();

  Future<Passage> getNextPassage(String domain) {
    final completer = Completer<Passage>();

    _lock = _lock.then((_) async {
      try {
        completer.complete(await _getNextPassageUnlocked(domain));
      } catch (error, stackTrace) {
        completer.completeError(error, stackTrace);
      }
    });

    return completer.future;
  }

  Future<Passage> _getNextPassageUnlocked(String domain) async {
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
    final path = 'assets/data/${domain.toLowerCase()}/passages.json';

    final jsonString = await rootBundle.loadString(path);
    final jsonList = jsonDecode(jsonString) as List;

    final passages = jsonList
        .map((json) => Passage.fromJson(json))
        .where((passage) => passage.questions.length >= minimumQuestions)
        .toList();

    if (passages.isEmpty) {
      throw Exception(
        'No passages with at least $minimumQuestions questions in $path',
      );
    }

    return passages;
  }

  // Stable key for one passage: its ID (or its position if it has no ID).
  String _passageKey(String domain, Passage passage, int index) {
    final id = passage.id.trim();
    return '${domain.toLowerCase()}|${id.isNotEmpty ? id : 'index_$index'}';
  }

  Future<Passage> _getPassageFromDomain(String domain) async {
    final passages = await _loadEligiblePassages(domain);

    final pool = <String, Passage>{};
    for (var i = 0; i < passages.length; i++) {
      pool.putIfAbsent(_passageKey(domain, passages[i], i), () => passages[i]);
    }

    return _pickFromPool('passage_queue_${domain.toLowerCase()}', pool);
  }

  Future<Passage> _getNextFromAllDomains() async {
    final pool = <String, Passage>{};

    for (final domain in domains) {
      try {
        final passages = await _loadEligiblePassages(domain);

        for (var i = 0; i < passages.length; i++) {
          pool.putIfAbsent(
            _passageKey(domain, passages[i], i),
            () => passages[i],
          );
        }
      } catch (_) {
        // Skip a category if its asset cannot be loaded.
      }
    }

    if (pool.isEmpty) {
      throw Exception(
        'No valid passages found in Islamic, Motivation or Sports.',
      );
    }

    return _pickFromPool('passage_queue_more', pool);
  }

  // Takes the next passage from a saved, shuffled queue.
  // When the queue is empty it is reshuffled, and the first passage of the
  // new round is never the same as the last passage of the previous round.
  Future<Passage> _pickFromPool(
      String queueKey,
      Map<String, Passage> pool,
      ) async {
    final prefs = await SharedPreferences.getInstance();

    try {
      await prefs.reload();
    } catch (_) {
      // Continue with the cached values.
    }

    final knownKey = '${queueKey}_known';
    final lastKey = '${queueKey}_last';
    final random = Random();

    // Keep only passages that still exist, with no duplicates.
    final remaining = (prefs.getStringList(queueKey) ?? <String>[])
        .where(pool.containsKey)
        .toSet()
        .toList();

    final known = (prefs.getStringList(knownKey) ?? <String>[]).toSet();

    // Passages added to the JSON later are mixed into the current round.
    if (known.isNotEmpty) {
      for (final key in pool.keys) {
        if (!known.contains(key)) {
          remaining.insert(random.nextInt(remaining.length + 1), key);
        }
      }
    }

    if (remaining.isEmpty) {
      remaining
        ..addAll(pool.keys)
        ..shuffle(random);

      final previous = prefs.getString(lastKey);

      if (remaining.length > 1 && remaining.first == previous) {
        final swapWith = 1 + random.nextInt(remaining.length - 1);
        final temp = remaining[0];
        remaining[0] = remaining[swapWith];
        remaining[swapWith] = temp;
      }
    }

    final pickedKey = remaining.removeAt(0);

    await prefs.setStringList(queueKey, remaining);
    await prefs.setStringList(knownKey, pool.keys.toList());
    await prefs.setString(lastKey, pickedKey);

    return pool[pickedKey]!;
  }
}
