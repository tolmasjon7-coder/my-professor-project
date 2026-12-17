import 'dart:convert';

import 'package:flutter/services.dart';

import '../models/content.dart';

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
  });

  final List<Topic> topics;
  final List<Passage> passages;
  final List<Lesson> lessons;
  final List<Exercise> exercises;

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
    );
  }

  factory ContentRepository.fromJson({
    required List<Map<String, dynamic>> vocabulary,
    required List<Map<String, dynamic>> reading,
    required List<Map<String, dynamic>> writing,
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
    return ContentRepository(
      topics: topics.values.toList(),
      passages: passages,
      lessons: lessons,
      exercises: exercises,
    );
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
    for (final x in exercises) {
      if (x.id == id && index != null && index < x.items.length) {
        return (x, index);
      }
    }
    return null;
  }

  /// Finds a word by its key (`topicId/word`).
  Word? wordByKey(String key) {
    for (final w in allWords) {
      if (w.key == key) return w;
    }
    return null;
  }
}
