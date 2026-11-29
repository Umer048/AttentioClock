import 'dart:convert';
import 'dart:math';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/passage.dart';

class PassageService {
  Future<Passage> getNextPassage(String domain) async {
    String actualDomain = domain;

    if (domain.toLowerCase() == 'more') {
      final domains = ['Islamic', 'Motivation', 'Sports'];
      actualDomain = domains[Random().nextInt(domains.length)];
    }

    final path = 'assets/data/${actualDomain.toLowerCase()}/passages.json';

    try {
      final jsonString = await rootBundle.loadString(path);
      final jsonList = jsonDecode(jsonString) as List;
      final passages = jsonList.map((j) => Passage.fromJson(j)).toList();

      if (passages.isEmpty) throw Exception("No passages found");

      final prefs = await SharedPreferences.getInstance();
      final key = 'passage_seen_indices_$actualDomain';

      List<String> seenIndices = prefs.getStringList(key) ?? [];

      if (seenIndices.length >= passages.length) {
        seenIndices.clear();
      }

      List<int> availableIndices = [];
      for (int i = 0; i < passages.length; i++) {
        if (!seenIndices.contains(i.toString())) {
          availableIndices.add(i);
        }
      }

      int selectedIndex =
          availableIndices[Random().nextInt(availableIndices.length)];
      seenIndices.add(selectedIndex.toString());
      await prefs.setStringList(key, seenIndices);

      return passages[selectedIndex];
    } catch (e) {
      const fallbackPath = 'assets/data/islamic/passages.json';

      final jsonString = await rootBundle.loadString(fallbackPath);
      final jsonList = jsonDecode(jsonString) as List;
      return Passage.fromJson(jsonList[0]);
    }
  }
}
