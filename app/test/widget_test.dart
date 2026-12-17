import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:english_with_me/data/content_repository.dart';
import 'package:english_with_me/data/progress_store.dart';
import 'package:english_with_me/data/quiz_generator.dart';
import 'package:english_with_me/main.dart';
import 'package:english_with_me/models/content.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

List<Map<String, dynamic>> _folder(String name) {
  final files = Directory('assets/content/$name')
      .listSync()
      .whereType<File>()
      .where((f) => f.path.endsWith('.json'))
      .toList()
    ..sort((a, b) => a.path.compareTo(b.path));
  return [
    for (final f in files)
      jsonDecode(f.readAsStringSync()) as Map<String, dynamic>,
  ];
}

ContentRepository _content() => ContentRepository.fromJson(
      vocabulary: _folder('vocabulary'),
      reading: _folder('reading'),
      writing: _folder('writing'),
    );

void main() {
  group('content', () {
    final content = _content();

    test('every stage has words and passages', () {
      for (final s in Stage.values) {
        expect(content.wordsFor(s), isNotEmpty, reason: 'words ${s.short}');
        expect(content.passagesFor(s), isNotEmpty, reason: 'reading ${s.short}');
      }
    });

    test('reading answers are valid and gap answers are in the passage', () {
      for (final p in content.passages) {
        final text = p.paragraphs.join(' ').toLowerCase();
        for (final g in p.groups) {
          for (final q in g.questions) {
            expect(q.isCorrect(q.answer), isTrue, reason: '${p.id}: ${q.prompt}');
            if (g.type == GroupType.gap) {
              expect(text, contains(q.answer.toLowerCase()), reason: p.id);
            } else {
              expect(q.options, contains(q.answer), reason: '${p.id}: ${q.prompt}');
            }
          }
        }
      }
    });

    test('writing exercise answers are valid', () {
      for (final x in content.exercises) {
        for (final it in x.items) {
          expect(it.isCorrect(it.answer), isTrue, reason: '${x.id}: ${it.prompt}');
          if (it.isChoice) expect(it.options, contains(it.answer), reason: x.id);
        }
      }
    });

    test('ids are unique', () {
      final ids = [
        ...content.passages.map((p) => p.id),
        ...content.lessons.map((l) => l.id),
        ...content.exercises.map((x) => x.id),
      ];
      expect(ids.toSet().length, ids.length);
    });

    test('topics with the same id are merged', () {
      final repo = ContentRepository.fromJson(vocabulary: [
        {
          'topics': [
            {
              'id': 't', 'title': 'T', 'titleUz': 'T', 'category': 'task2',
              'words': [_wordJson('alpha')],
            },
          ],
        },
        {
          'topics': [
            {
              'id': 't', 'title': 'T', 'titleUz': 'T', 'category': 'task2',
              'words': [_wordJson('beta'), _wordJson('alpha')],
            },
          ],
        },
      ], reading: [], writing: []);
      expect(repo.topics.single.words.map((w) => w.word), ['alpha', 'beta']);
    });
  });

  group('quiz generator', () {
    test('blanks inflected forms and phrases', () {
      expect(QuizGenerator.blankOut('deplete',
              'Farming has severely depleted the soil.'),
          'Farming has severely ______ the soil.');
      expect(QuizGenerator.blankOut('rote learning',
              'Schools rely on rote learning methods.'),
          'Schools rely on ______ methods.');
      expect(QuizGenerator.blankOut('mitigate', 'Nothing here.'), isNull);
    });

    test('every quiz item has a valid answer', () {
      final content = _content();
      final pool = content.wordsFor(Stage.s1);
      final quiz = QuizGenerator(pool, random: Random(1)).build(pool, count: 40);
      expect(quiz, isNotEmpty);
      for (final q in quiz) {
        expect(q.item.isCorrect(q.word.word), isTrue);
        if (q.item.isChoice) {
          expect(q.item.options.toSet().length, q.item.options.length);
          expect(q.item.options, contains(q.word.word));
        }
      }
    });
  });

  group('progress', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('spaced repetition: known words move up, forgotten reset', () async {
      final store = await ProgressStore.load();
      final w = Word.fromJson(_wordJson('mitigate'), 'environment');
      expect(store.isNew(w), isTrue);
      await store.review(w, known: true);
      await store.review(w, known: true);
      expect(store.boxOf(w), 1);
      expect(store.isDue(w), isFalse);
      await store.recordQuizAnswer(w, correct: false);
      expect(store.boxOf(w), 0);
      expect(store.quizAnswered, 1);
      expect(store.streak, 1);
    });

    test('lessons and exercise scores are stored', () async {
      final store = await ProgressStore.load();
      await store.markLessonDone('l1');
      await store.saveExerciseScore('x1', 7, 10);
      await store.saveExerciseScore('x1', 5, 10);
      expect(store.lessonDone('l1'), isTrue);
      expect(store.exerciseBest('x1'), 7);
    });
  });

  test('academic reading band table', () {
    expect(academicReadingBand(40), 9.0);
    expect(academicReadingBand(30), 7.0);
    expect(academicReadingBand(23), 6.0);
    expect(academicReadingBand(5), 3.5);
  });

  testWidgets('app opens every section', (tester) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final progress = await tester.runAsync(ProgressStore.load);
    await tester.pumpWidget(
        EnglishWithMeApp(content: _content(), progress: progress!));
    await tester.pumpAndSettle();

    Future<void> openAndBack(Finder f) async {
      await tester.tap(f.first);
      await tester.pumpAndSettle();
      expect(find.byType(BackButton), findsWidgets);
      await tester.tap(find.byType(BackButton).last);
      await tester.pumpAndSettle();
    }

    for (final title in ['Reading', 'Writing', 'Vocabulary & Collocations', 'Progress']) {
      await openAndBack(find.text(title));
    }

    // Reading passage opens and can be marked.
    await tester.tap(find.text('Reading'));
    await tester.pumpAndSettle();
    final first = _content().passagesFor(Stage.s1).first;
    await tester.ensureVisible(find.text(first.title).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text(first.title).first);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.textContaining('Questions 1–'), findsOneWidget);

    await tester.tap(find.byType(BackButton).last);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(BackButton).last);
    await tester.pumpAndSettle();

    await tester.tap(find.text('8 → 9'));
    await tester.pumpAndSettle();
    expect(progress.stage, Stage.s3);
  });
}

Map<String, dynamic> _wordJson(String w) => {
      'word': w,
      'pos': 'verb',
      'stage': 1,
      'definition': 'd',
      'uz': 'u',
      'collocations': ['$w a', '$w b', '$w c'],
      'example': 'We $w it.',
      'synonyms': ['x'],
    };
