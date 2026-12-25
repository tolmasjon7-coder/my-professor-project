import 'dart:convert';

import 'package:flutter/services.dart';

/// A key word of a model answer, explained in the sense used there.
class KeyWord {
  KeyWord.fromJson(Map<String, dynamic> j)
      : word = j['word'] as String,
        level = j['level'] as String,
        estimated = j['estimated'] as bool? ?? false,
        rareSense = j['rareSense'] as bool? ?? false,
        pos = j['pos'] as String,
        meaning = j['meaning'] as String,
        synonyms = (j['synonyms'] as List).cast<String>(),
        collocations = (j['collocations'] as List).cast<String>(),
        examples = (j['examples'] as List? ?? const []).cast<String>(),
        others = [
          for (final o in j['other'] as List? ?? const [])
            (
              pos: o['pos'] as String,
              meaning: o['meaning'] as String,
              example: o['example'] as String,
            ),
        ];

  final String word;
  final String level;

  /// The word is outside the levelled word lists; [level] is a guess.
  final bool estimated;
  /// The word lists only grade an easier meaning of the word (wear = have
  /// clothes on), so their level must not be shown for this one.
  final bool rareSense;
  final String pos;
  final String meaning;
  final List<String> synonyms;
  final List<String> collocations;

  /// Sentences that show the meaning the word has in the answer.
  final List<String> examples;

  /// Other common meanings of the word.
  final List<({String pos, String meaning, String example})> others;
}

/// A chart (picture) or a table that a Task 1 answer describes.
class Figure {
  Figure.fromJson(Map<String, dynamic> j)
      : image = j['image'] as String?,
        width = (j['width'] as num?)?.toDouble() ?? 1,
        height = (j['height'] as num?)?.toDouble() ?? 1,
        caption = j['caption'] as String?,
        table = [
          for (final r in j['table'] as List? ?? const [])
            (r as List).cast<String>(),
        ];

  final String? image;
  final double width;
  final double height;
  final String? caption;
  final List<List<String>> table;
}

/// A Band 9 model answer. In [paragraphs] and [task] **bold** marks the key
/// words and the question; the bold parts of the paragraphs correspond one
/// to one to [words].
class ModelAnswer {
  ModelAnswer.fromJson(Map<String, dynamic> j)
      : id = j['id'] as String,
        number = j['number'] as int,
        title = j['title'] as String,
        type = j['type'] as String,
        group = j['group'] as String,
        task = j['task'] as String,
        wordCount = j['wordCount'] as int,
        figures = [
          for (final f in j['figures'] as List) Figure.fromJson(f as Map<String, dynamic>),
        ],
        paragraphs = (j['paragraphs'] as List).cast<String>(),
        words = [
          for (final w in j['words'] as List) KeyWord.fromJson(w as Map<String, dynamic>),
        ];

  final String id;
  final int number;
  final String title;
  final String type;
  final String group;
  final String task;
  final int wordCount;
  final List<Figure> figures;
  final List<String> paragraphs;
  final List<KeyWord> words;

  /// The key under which "read" is stored with the finished lessons.
  String get progressId => 'answer:$id';

  bool matches(String query) {
    final q = query.trim().toLowerCase();
    return q.isEmpty ||
        title.toLowerCase().contains(q) ||
        task.toLowerCase().contains(q) ||
        words.any((w) => w.word.toLowerCase().contains(q)) ||
        '$number' == q;
  }
}

/// One part of the advice pages: text, bullet or table blocks.
class AdviceSection {
  AdviceSection.fromJson(Map<String, dynamic> j)
      : title = j['title'] as String,
        blocks = [
          for (final b in j['blocks'] as List)
            (
              text: (b as Map)['text'] as String?,
              bullet: b['bullet'] as String?,
              table: [
                for (final r in b['table'] as List? ?? const [])
                  (r as List).cast<String>(),
              ],
            ),
        ];

  final String title;
  final List<({String? text, String? bullet, List<List<String>> table})> blocks;
}

/// The 100 model answers and the advice for one Writing task.
class ModelAnswerBook {
  ModelAnswerBook.fromJson(Map<String, dynamic> j)
      : advice = [
          for (final s in j['advice'] as List) AdviceSection.fromJson(s as Map<String, dynamic>),
        ],
        answers = [
          for (final a in j['answers'] as List) ModelAnswer.fromJson(a as Map<String, dynamic>),
        ];

  final List<AdviceSection> advice;
  final List<ModelAnswer> answers;

  /// Question types in the order of the book.
  late final List<String> groups = {for (final a in answers) a.group}.toList();

  static final _books = <int, Future<ModelAnswerBook>>{};

  /// Loads the book for Task 1 or Task 2 once.
  static Future<ModelAnswerBook> load(int task) =>
      _books[task] ??= rootBundle
          .loadString('assets/model_answers/task$task.json', cache: false)
          .then((s) =>
              ModelAnswerBook.fromJson(jsonDecode(s) as Map<String, dynamic>));
}
