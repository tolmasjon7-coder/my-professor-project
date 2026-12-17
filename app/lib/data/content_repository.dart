import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import '../models/content.dart';

/// Loads all learning content from the bundled JSON files once.
class ContentRepository {
  ContentRepository._(this.topics, this.passages, this.writing);

  final List<Topic> topics;
  final List<Passage> passages;
  final WritingContent writing;

  static Future<ContentRepository> load() async {
    final vocab = jsonDecode(
        await rootBundle.loadString('assets/content/vocabulary.json'));
    final reading =
        jsonDecode(await rootBundle.loadString('assets/content/reading.json'));
    final writing =
        jsonDecode(await rootBundle.loadString('assets/content/writing.json'));
    return ContentRepository._(
      (vocab['topics'] as List)
          .map((t) => Topic.fromJson(t as Map<String, dynamic>))
          .toList(),
      (reading['passages'] as List)
          .map((p) => Passage.fromJson(p as Map<String, dynamic>))
          .toList(),
      WritingContent.fromJson(writing as Map<String, dynamic>),
    );
  }

  List<Word> wordsFor(Stage stage) =>
      [for (final t in topics) ...t.wordsFor(stage)];

  List<Passage> passagesFor(Stage stage) =>
      passages.where((p) => p.stage == stage.number).toList();

  List<WritingPrompt> promptsFor(Stage stage) =>
      writing.prompts.where((p) => p.stage == stage.number).toList();
}
