import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:english_with_me/data/content_repository.dart';
import 'package:english_with_me/data/progress_store.dart';
import 'package:english_with_me/data/quiz_generator.dart';
import 'package:english_with_me/main.dart';
import 'package:english_with_me/screens/app_shell.dart';
import 'package:english_with_me/screens/reading_list_screen.dart';
import 'package:english_with_me/widgets/common.dart';
import 'package:english_with_me/zoom.dart';
import 'package:flutter/services.dart';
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

  Future<ProgressStore> startApp(WidgetTester tester, Size size,
      {ZoomController? zoom}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final progress = await tester.runAsync(ProgressStore.load);
    await tester.pumpWidget(EnglishWithMeApp(
        content: _content(), progress: progress!, zoom: zoom));
    await tester.pumpAndSettle();
    return progress;
  }

  testWidgets('phone: bottom bar opens every section', (tester) async {
    final progress = await startApp(tester, const Size(400, 860));
    expect(find.text('English with me'), findsOneWidget);

    final headers = {
      AppTab.reading: 'Reading',
      AppTab.writing: 'Writing',
      AppTab.words: 'Vocabulary',
      AppTab.progress: 'Progress',
    };
    for (final e in headers.entries) {
      await tester.tap(find.byIcon(e.key.icon));
      await tester.pumpAndSettle();
      expect(find.text(e.value), findsWidgets);
      expect(find.byType(BackButton), findsNothing);
    }

    // A reading passage opens with its questions.
    await tester.tap(find.byIcon(AppTab.reading.icon));
    await tester.pumpAndSettle();
    final first = _content().passagesFor(Stage.s1).first;
    await tester.scrollUntilVisible(find.text(first.title), 300,
        scrollable: find
            .descendant(
                of: find.byType(ReadingListScreen),
                matching: find.byType(Scrollable))
            .first);
    await tester.pumpAndSettle();
    await tester.tap(find.text(first.title));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Questions'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.textContaining('Questions 1–'), findsOneWidget);
    await tester.tap(find.byType(BackButton).last);
    await tester.pumpAndSettle();

    // The stage can be changed from the page header.
    await tester.tap(find.byIcon(AppTab.home.icon));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(StageChip).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Band 8 → 9'));
    await tester.pumpAndSettle();
    expect(progress.stage, Stage.s3);
  });

  testWidgets('desktop: sidebar and home tiles switch sections',
      (tester) async {
    await startApp(tester, const Size(1366, 900));
    expect(find.text('MENU'), findsOneWidget);

    await tester.tap(find.text('Vocabulary'));
    await tester.pumpAndSettle();
    expect(find.text('Words & collocations for Academic writing'),
        findsOneWidget);

    await tester.tap(find.text('Progress').first);
    await tester.pumpAndSettle();
    expect(find.text('This week'), findsOneWidget);

    await tester.tap(find.text('Writing').first);
    await tester.pumpAndSettle();
    expect(find.text('Memorise writing vocabulary'), findsOneWidget);
    await tester.tap(find.text('Memorise writing vocabulary'));
    await tester.pumpAndSettle();
    expect(find.text('Words & collocations for Academic writing'),
        findsOneWidget);
  });

  test('zoom steps and limits', () {
    final z = ZoomController();
    z.zoomIn();
    expect(z.value, 1.1);
    z.set(5);
    expect(z.value, ZoomController.max);
    z.zoomIn();
    expect(z.value, ZoomController.max);
    z.set(0.1);
    expect(z.value, ZoomController.min);
    z.reset();
    expect(z.percent, 100);
  });

  testWidgets('zoom button, panel and keyboard shortcuts', (tester) async {
    final zoom = ZoomController();
    await startApp(tester, const Size(1366, 900), zoom: zoom);
    double width() => MediaQuery.sizeOf(
        tester.element(find.byType(AppShell))).width;
    expect(width(), 1366);

    await tester.tap(find.byType(ZoomButton).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Zoom in').last);
    await tester.pumpAndSettle();
    expect(zoom.value, 1.1);
    expect(width(), closeTo(1366 / 1.1, 0.01));

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.equal);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
    expect(zoom.value, closeTo(1.2, 0.001));

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.digit0);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
    expect(zoom.value, 1);
  });

  testWidgets('phone at maximum zoom: every page still fits',
      (tester) async {
    final zoom = ZoomController(null, ZoomController.max);
    await startApp(tester, const Size(393, 851), zoom: zoom);
    final mq = MediaQuery.of(tester.element(find.byType(AppShell)));
    expect(mq.size.width, greaterThanOrEqualTo(AppZoom.minLayoutWidth - 0.01));
    expect(mq.textScaler.scale(10), greaterThan(10));
    for (final t in [...AppTab.values.skip(1), AppTab.home]) {
      await tester.tap(find.byIcon(t.icon).hitTestable().first);
      await tester.pumpAndSettle();
    }
    await tester.tap(find.byIcon(AppTab.reading.icon).hitTestable().first);
    await tester.pumpAndSettle();
    final first = _content().passagesFor(Stage.s1).first;
    await tester.scrollUntilVisible(find.text(first.title), 300,
        scrollable: find
            .descendant(
                of: find.byType(ReadingListScreen),
                matching: find.byType(Scrollable))
            .first);
    await tester.pumpAndSettle();
    await tester.tap(find.text(first.title));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Questions'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.textContaining('Questions 1–'), findsOneWidget);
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
