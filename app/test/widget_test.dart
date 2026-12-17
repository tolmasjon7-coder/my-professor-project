import 'dart:convert';
import 'dart:io';

import 'package:english_with_me/data/content_repository.dart';
import 'package:english_with_me/data/progress_store.dart';
import 'package:english_with_me/main.dart';
import 'package:english_with_me/models/content.dart';
import 'package:english_with_me/screens/writing_practice_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> _json(String name) => jsonDecode(
    File('assets/content/$name.json').readAsStringSync()) as Map<String, dynamic>;

void main() {
  group('content files', () {
    test('every stage has words, passages and prompts', () {
      final topics = (_json('vocabulary')['topics'] as List)
          .map((t) => Topic.fromJson(t as Map<String, dynamic>))
          .toList();
      final passages = (_json('reading')['passages'] as List)
          .map((p) => Passage.fromJson(p as Map<String, dynamic>))
          .toList();
      final writing = WritingContent.fromJson(_json('writing'));

      for (final s in Stage.values) {
        expect(topics.expand((t) => t.wordsFor(s)), isNotEmpty);
        expect(passages.where((p) => p.stage == s.number), isNotEmpty);
        expect(writing.prompts.where((p) => p.stage == s.number), isNotEmpty);
        expect(writing.stageTips[s.number], isNotEmpty);
        for (final c in writing.criteria) {
          expect(c.checks[s.number], isNotEmpty, reason: c.name);
        }
      }
    });

    test('every reading answer is one of its options', () {
      final passages = (_json('reading')['passages'] as List)
          .map((p) => Passage.fromJson(p as Map<String, dynamic>));
      for (final p in passages) {
        for (final q in p.questions) {
          if (q.type != QuestionType.gap) {
            expect(q.options, contains(q.answer), reason: q.prompt);
          }
          expect(q.isCorrect(q.answer), isTrue, reason: q.prompt);
        }
      }
    });
  });

  test('word counter', () {
    expect(countWords("It's a well-known fact, isn't it?"), 6);
    expect(countWords('   '), 0);
  });

  group('spaced repetition', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('known words move up a box, forgotten words reset', () async {
      final store = await ProgressStore.load();
      final w = Word.fromJson({
        'word': 'mitigate',
        'pos': 'verb',
        'stage': 2,
        'definition': 'd',
        'uz': 'u',
        'collocations': <String>[],
        'example': 'e',
        'synonyms': <String>[],
      }, 'environment');

      expect(store.isNew(w), isTrue);
      expect(store.isDue(w), isTrue);
      await store.review(w, known: true);
      await store.review(w, known: true);
      expect(store.boxOf(w), 1);
      expect(store.isDue(w), isFalse);
      await store.review(w, known: false);
      expect(store.boxOf(w), 0);
      expect(store.streak, 1);
    });
  });

  testWidgets('home screen opens every module', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final content = await tester.runAsync(ContentRepository.load);
    final progress = await tester.runAsync(ProgressStore.load);
    await tester.pumpWidget(
        EnglishWithMeApp(content: content!, progress: progress!));
    await tester.pumpAndSettle();

    expect(find.text('English with me'), findsOneWidget);
    for (final title in [
      'Reading',
      'Writing',
      'Vocabulary & Collocations',
      'Progress',
    ]) {
      await tester.tap(find.text(title));
      await tester.pumpAndSettle();
      expect(find.byType(BackButton), findsOneWidget, reason: title);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
    }

    // Switching stage updates the content.
    await tester.tap(find.text('8 → 9'));
    await tester.pumpAndSettle();
    expect(progress.stage, Stage.s3);
  });
}
