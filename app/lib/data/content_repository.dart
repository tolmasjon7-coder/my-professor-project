import 'dart:convert';

import 'package:flutter/services.dart';

import '../models/content.dart';
import 'course.dart';

/// Loads all learning content from the bundled JSON files once.
///
/// Every `.json` file in `assets/content/vocabulary/`, `.../reading/` and
/// `.../writing/` is read, so new content is added just by adding a file.
class ContentRepository {
  ContentRepository({
    required this.topics,
    required this.passages,
    required this.lessons,
    required this.exercises,
    this.tests = const [],
    this.readingSkills = const [],
    this.grammar = const [],
  });

  final List<Topic> topics;
  final List<Passage> passages;
  final List<Lesson> lessons;
  final List<Exercise> exercises;
  final List<ReadingTest> tests;

  /// Exam-technique drills for Reading (paraphrase, True/False/Not Given).
  /// Not part of the day-by-day course.
  final List<Exercise> readingSkills;

  /// Grammar units, easiest first.
  final List<GrammarUnit> grammar;

  late final List<Exercise> grammarExercises = [
    for (final u in grammar) ...u.exercises,
  ];

  GrammarUnit? grammarUnitOf(String lessonId) {
    for (final u in grammar) {
      if (u.id == lessonId) return u;
    }
    return null;
  }

  /// The Band 6 → 9 day-by-day course built from this content.
  late final Course course = Course.build(this);

  static Future<ContentRepository> load([AssetBundle? bundle]) async {
    final b = bundle ?? rootBundle;
    final manifest = await AssetManifest.loadFromAssetBundle(b);
    final assets = manifest.listAssets().toList()..sort();

    Future<List<Map<String, dynamic>>> folder(String name) async => [
          for (final path in assets.where((a) =>
              a.startsWith('assets/content/$name/') && a.endsWith('.json')))
            jsonDecode(await b.loadString(path)) as Map<String, dynamic>,
        ];

    return ContentRepository.fromJson(
      vocabulary: await folder('vocabulary'),
      reading: await folder('reading'),
      writing: await folder('writing'),
      tests: await folder('tests'),
      readingSkills: await folder('reading_skills'),
      grammar: await folder('grammar'),
    );
  }

  factory ContentRepository.fromJson({
    required List<Map<String, dynamic>> vocabulary,
    required List<Map<String, dynamic>> reading,
    required List<Map<String, dynamic>> writing,
    List<Map<String, dynamic>> tests = const [],
    List<Map<String, dynamic>> readingSkills = const [],
    List<Map<String, dynamic>> grammar = const [],
  }) {
    final topics = <String, Topic>{};
    for (final file in vocabulary) {
      for (final t in (file['topics'] as List? ?? const [])) {
        final topic = Topic.fromJson(t as Map<String, dynamic>);
        final existing = topics[topic.id];
        if (existing == null) {
          topics[topic.id] = topic;
        } else {
          existing.absorb(topic);
        }
      }
    }
    final passages = [
      for (final file in reading)
        for (final p in (file['passages'] as List? ?? const []))
          Passage.fromJson(p as Map<String, dynamic>),
    ]..sort((a, b) => a.stage.compareTo(b.stage));
    final lessons = [
      for (final file in writing)
        for (final l in (file['lessons'] as List? ?? const []))
          Lesson.fromJson(l as Map<String, dynamic>),
    ];
    final exercises = [
      for (final file in writing)
        for (final x in (file['exercises'] as List? ?? const []))
          Exercise.fromJson(x as Map<String, dynamic>),
    ];
    final fullTests = [
      for (final file in tests)
        for (final t in (file['tests'] as List? ?? const []))
          ReadingTest.fromJson(t as Map<String, dynamic>),
    ]..sort((a, b) => a.id.compareTo(b.id));
    return ContentRepository(
      topics: topics.values.toList(),
      passages: passages,
      lessons: lessons,
      exercises: exercises,
      tests: fullTests,
      readingSkills: [
        for (final file in readingSkills)
          for (final x in (file['exercises'] as List? ?? const []))
            Exercise.fromJson(x as Map<String, dynamic>),
      ]..sort((a, b) => a.stage.compareTo(b.stage)),
      grammar: _byStageThenCategory([
        for (final file in grammar)
          for (final u in (file['units'] as List? ?? const []))
            GrammarUnit.fromJson(u as Map<String, dynamic>),
      ]),
    );
  }

  /// Stable order: stage, then category, then the order in the files.
  static List<GrammarUnit> _byStageThenCategory(List<GrammarUnit> units) {
    final order = {for (final (i, u) in units.indexed) u.id: i};
    return units
      ..sort((a, b) {
        final c = a.stage != b.stage
            ? a.stage.compareTo(b.stage)
            : a.category.index.compareTo(b.category.index);
        return c != 0 ? c : order[a.id]!.compareTo(order[b.id]!);
      });
  }

  List<Topic> topicsIn(TopicCategory c) =>
      topics.where((t) => t.category == c).toList();

  List<Word> get allWords => [for (final t in topics) ...t.words];

  List<Word> wordsFor(Stage stage) =>
      [for (final t in topics) ...t.wordsFor(stage)];

  List<Passage> passagesFor(Stage stage) =>
      passages.where((p) => p.stage == stage.number).toList();

  List<Lesson> lessonsFor(Stage stage) =>
      lessons.where((l) => l.stage == stage.number).toList();

  List<Exercise> exercisesFor(Stage stage) =>
      exercises.where((x) => x.stage == stage.number).toList();

  /// Finds the exercise item behind a mistake-notebook key.
  (Exercise, int)? mistake(String key) {
    final hash = key.lastIndexOf('#');
    if (hash < 0) return null;
    final id = key.substring(0, hash);
    final index = int.tryParse(key.substring(hash + 1));
    for (final x in [...exercises, ...readingSkills, ...grammarExercises]) {
      if (x.id == id && index != null && index < x.items.length) {
        return (x, index);
      }
    }
    return null;
  }

  Passage? passageById(String id) {
    for (final p in passages) {
      if (p.id == id) return p;
    }
    return null;
  }

  Lesson? lessonById(String id) {
    for (final l in lessons) {
      if (l.id == id) return l;
    }
    return grammarUnitOf(id)?.lesson;
  }

  Exercise? exerciseById(String id) {
    for (final x in [...exercises, ...readingSkills, ...grammarExercises]) {
      if (x.id == id) return x;
    }
    return null;
  }

  ReadingTest? testById(String id) {
    for (final t in tests) {
      if (t.id == id) return t;
    }
    return null;
  }

  late final Map<String, Word> _byText = {
    for (final w in allWords.reversed) w.word.toLowerCase().trim(): w,
  };

  /// Finds a dictionary entry by its headword (case-insensitive), e.g. to
  /// explain the options of an exercise.
  Word? lookupWord(String text) => _byText[text.toLowerCase().trim()];

  /// Finds a word by its key (`topicId/word`).
  Word? wordByKey(String key) {
    for (final w in allWords) {
      if (w.key == key) return w;
    }
    return null;
  }
}
