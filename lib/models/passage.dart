
class Passage {
  final String id;
  final String title;
  final String body;
  final List<PassageQuestion> questions;

  Passage({
    required this.id,
    required this.title,
    required this.body,
    required this.questions,
  });

  factory Passage.fromJson(Map<String, dynamic> json) {
    final rawQuestions = json['questions'];

    return Passage(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      body: json['body']?.toString() ?? '',
      questions: rawQuestions is List
          ? rawQuestions
          .whereType<Map>()
          .map((q) => PassageQuestion.fromJson(
        Map<String, dynamic>.from(q),
      ))
          .toList()
          : [],
    );
  }
}

class PassageQuestion {
  final String question;
  final List<String> options;
  final int correctIndex;
  final String explanation;
  final List<String> references;

  PassageQuestion({
    required this.question,
    required this.options,
    required this.correctIndex,
    required this.explanation,
    required this.references,
  });

  factory PassageQuestion.fromJson(Map<String, dynamic> json) {
    final rawOptions = json['options'];
    final options = rawOptions is List
        ? rawOptions
        .where((option) => option != null)
        .map((option) => option.toString())
        .toList()
        : <String>[];

    final rawIndex = json['correctIndex'];
    final parsedIndex = rawIndex is int
        ? rawIndex
        : int.tryParse(rawIndex?.toString() ?? '') ?? 0;

    final rawReferences = json['references'];

    return PassageQuestion(
      question: json['question']?.toString() ?? '',
      options: options,
      correctIndex: options.isEmpty
          ? 0
          : parsedIndex.clamp(0, options.length - 1),
      explanation: json['explanation']?.toString() ?? '',
      references: rawReferences is List
          ? rawReferences
          .where((reference) => reference != null)
          .map((reference) => reference.toString())
          .toList()
          : [],
    );
  }
}
