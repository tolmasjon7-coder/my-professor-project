import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:english_with_me/data/content_repository.dart';
import 'package:english_with_me/data/course.dart';
import 'package:english_with_me/data/progress_store.dart';
import 'package:english_with_me/data/quiz_generator.dart';
import 'package:english_with_me/main.dart';
import 'package:english_with_me/screens/home_screen.dart';
import 'package:english_with_me/screens/app_shell.dart';
import 'package:english_with_me/screens/exercise_screen.dart';
import 'package:english_with_me/screens/day_screen.dart';
import 'package:english_with_me/screens/flashcards_screen.dart';
import 'package:english_with_me/screens/full_test_screen.dart';
import 'package:english_with_me/screens/lesson_screen.dart';
import 'package:english_with_me/screens/reading_list_screen.dart';
import 'package:english_with_me/screens/reading_practice_screen.dart';
import 'package:english_with_me/screens/vocabulary_screen.dart';
import 'package:english_with_me/widgets/common.dart';
import 'package:english_with_me/widgets/fx.dart';
import 'package:english_with_me/zoom.dart';
import 'package:flutter/gestures.dart';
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
      tests: _folder('tests'),
      readingSkills: _folder('reading_skills'),
      grammar: _folder('grammar'),
    );

void main() {
  group('content', () {
    final content = _content();

    test('grammar units load with their practice sets', () {
      expect(content.grammar.length, greaterThanOrEqualTo(30));
      for (final s in Stage.values) {
        expect(content.grammar.where((u) => u.stage == s.number), isNotEmpty);
      }
      final ids = <String>{};
      for (final u in content.grammar) {
        expect(ids.add(u.id), isTrue, reason: u.id);
        expect(u.lesson.sections, isNotEmpty, reason: u.id);
        expect(u.exercises, hasLength(greaterThanOrEqualTo(1)), reason: u.id);
        expect(content.lessonById(u.id), same(u.lesson));
        for (final x in u.exercises) {
          expect(ids.add(x.id), isTrue, reason: x.id);
          expect(content.exerciseById(x.id), same(x));
          expect(x.task, 'Grammar');
        }
      }
    });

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

  test('the day changes at local midnight', () {
    expect(ProgressStore.dayNumber(DateTime(2020)), 0);
    final d = ProgressStore.dayNumber(DateTime(2026, 7, 1, 0, 1));
    expect(ProgressStore.dayNumber(DateTime(2026, 6, 30, 23, 59)), d - 1);
    expect(ProgressStore.dayNumber(DateTime(2026, 7, 1, 23, 59)), d);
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
      expect(
          QuizGenerator.blankOut(
              'wither', 'Without rain, the crops began to wither.'),
          'Without rain, the crops began to ______.');
      expect(
          QuizGenerator.blankOut(
              'yearn', 'After years in exile, many yearn to return.'),
          'After years in exile, many ______ to return.');
    });

    test('no question about any word has two right answers or none', () {
      final content = _content();
      final byName = {
        for (final w in content.allWords) w.word.toLowerCase(): w
      };
      final generator = QuizGenerator(content.allWords, random: Random(7));
      final words = [...content.allWords]..shuffle(Random(7));
      // Each round of five covers the five kinds of question.
      for (final q in generator.build(words.take(400).toList(), count: 400)) {
        final item = q.item;
        if (!item.isChoice) continue;
        expect(item.options.where((o) => o == item.answer), hasLength(1),
            reason: item.prompt);
        if (item.prompt.startsWith('Which meaning')) continue;
        for (final o in item.options.where((o) => o != item.answer)) {
          expect(QuizGenerator.tooClose(q.word, byName[o.toLowerCase()]!),
              isFalse, reason: '${item.prompt} / $o');
        }
      }
      final many = content.allWords.where((w) => w.senses.length > 3).toList();
      expect(many, isNotEmpty);
      for (var i = 0; i < 20; i++) {
        for (final q in generator.build(many, count: many.length)) {
          if (q.item.isChoice) {
            expect(q.item.options, contains(q.item.answer));
          }
        }
      }
    });

    test('every quiz item has a valid answer', () {
      final content = _content();
      final pool = content.wordsFor(Stage.s1);
      final quiz = QuizGenerator(pool, random: Random(1)).build(pool, count: 40);
      expect(quiz, isNotEmpty);
      for (final q in quiz) {
        if (q.item.prompt.startsWith('Which meaning')) {
          expect(q.item.options, contains(q.item.answer));
          continue;
        }
        expect(q.item.isCorrect(q.word.word), isTrue);
        if (q.item.isChoice) {
          expect(q.item.options.toSet().length, q.item.options.length);
          expect(q.item.options, contains(q.word.word));
        }
      }
    });

    test('words with several meanings get a meaning-in-context question', () {
      final w = Word(
        word: 'address',
        pos: 'verb',
        stage: 1,
        definition: 'to deal with a problem',
        uz: 'hal qilmoq',
        collocations: ['address the issue', 'address concerns', 'fail to address'],
        example: 'Governments must address the housing shortage.',
        synonyms: ['tackle'],
        topicId: 't',
        senses: const [
          WordSense(
              definition: 'to make a formal speech to a group',
              examples: ['The minister addressed the conference.']),
        ],
      );
      final quiz = QuizGenerator([w], random: Random(2)).build([w, w, w]);
      final meaning =
          quiz.where((q) => q.item.prompt.startsWith('Which meaning'));
      expect(meaning, isNotEmpty);
      for (final q in meaning) {
        expect(q.item.options, contains(q.item.answer));
        expect(
            ['to deal with a problem', 'to make a formal speech to a group'],
            contains(q.item.answer));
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

    test('XP, daily goal and levels', () async {
      final store = await ProgressStore.load();
      final w = Word.fromJson(_wordJson('mitigate'), 'environment');
      await store.recordQuizAnswer(w, correct: true); // +10
      await store.grade(w, ReviewGrade.again); // +2
      await store.markLessonDone('l1'); // +30
      await store.markLessonDone('l1'); // already done: no XP
      await store.saveReadingScore('p1', 4, 5); // 4 × 5 + 20
      expect(store.xpToday, 10 + 2 + 30 + 40);
      expect(store.totalXp, store.xpToday);
      expect(store.recentXp().last, store.xpToday);
      expect(store.dailyGoal, 50);
      await store.setDailyGoal(100);
      expect(store.dailyGoal, 100);
      expect(ProgressStore.levelFor(0), (level: 1, into: 0, need: 100));
      expect(ProgressStore.levelFor(150), (level: 2, into: 50, need: 200));
      expect(ProgressStore.levelFor(300).level, 3);
    });

    test('graded reviews set intervals', () async {
      final store = await ProgressStore.load();
      final w = Word.fromJson(_wordJson('mitigate'), 'environment');
      expect(store.statusOf(w), 'New word');
      expect(store.daysAfter(w, ReviewGrade.again), 0);
      expect(store.daysAfter(w, ReviewGrade.good), 1);
      expect(store.daysAfter(w, ReviewGrade.easy), 3);
      await store.grade(w, ReviewGrade.easy);
      expect(store.boxOf(w), 1);
      expect(store.daysAfter(w, ReviewGrade.hard), 1);
      expect(store.daysAfter(w, ReviewGrade.good), 7);
      expect(store.daysAfter(w, ReviewGrade.easy), 16);
      await store.grade(w, ReviewGrade.easy);
      expect(store.boxOf(w), 3);
      expect(store.statusOf(w), startsWith('Mastered'));
      await store.grade(w, ReviewGrade.hard);
      expect(store.boxOf(w), 3);
      await store.grade(w, ReviewGrade.again);
      expect(store.boxOf(w), 0);
      expect(store.isDue(w), isTrue);
    });

    test('mistake notebook and starred words', () async {
      final store = await ProgressStore.load();
      await store.recordExerciseAnswer('x1', 2, correct: false);
      await store.recordExerciseAnswer('x1', 3, correct: false);
      expect(store.mistakeKeys, {'x1#2', 'x1#3'});
      await store.recordExerciseAnswer('x1', 2, correct: true);
      expect(store.mistakeKeys, {'x1#3'});
      expect(store.xpToday, 10);
      final w = Word.fromJson(_wordJson('mitigate'), 'environment');
      await store.toggleStar(w);
      expect(store.isStarred(w), isTrue);
      await store.toggleStar(w);
      expect(store.isStarred(w), isFalse);
    });

    test('mistake keys resolve to exercise items', () {
      final content = _content();
      final x = content.exercises.first;
      final found = content.mistake(ProgressStore.mistakeKey(x.id, 0));
      expect(found?.$1.id, x.id);
      expect(found?.$2, 0);
      expect(content.mistake('missing#1'), isNull);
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

  group('course', () {
    final content = _content();
    final course = content.course;

    test('84 days with a checkpoint on day 7 and a gate on day 14 of each block',
        () {
      expect(course.days, hasLength(Course.totalDays));
      expect(course.gates, hasLength(6));
      for (final d in course.days) {
        final inBlock = (d.number - 1) % 14 + 1;
        expect(d.kind,
            inBlock == 14 ? DayKind.gate : inBlock == 7 ? DayKind.checkpoint : DayKind.study,
            reason: 'day ${d.number}');
        expect(d.steps, isNotEmpty, reason: 'day ${d.number}');
      }
      expect([for (final g in course.gates) g.band],
          [6.5, 7.0, 7.5, 8.0, 8.5, 9.0]);
      expect([for (final g in course.gates) g.readingMin],
          [27, 30, 33, 35, 37, 39]);
    });

    test('every lesson, exercise set and passage is used exactly once', () {
      List<String> ids(StepKind k) => [
            for (final d in course.days)
              for (final s in d.steps)
                if (s.kind == k) s.id!,
          ];
      expect(ids(StepKind.lesson)..sort(),
          [for (final l in content.lessons) l.id]..sort());
      expect(ids(StepKind.exercise)..sort(),
          [for (final x in [...content.exercises, ...content.readingSkills]) x.id]
            ..sort());
      expect(ids(StepKind.passage)..sort(),
          [for (final p in content.passages) p.id]..sort());
    });

    test('difficulty rises through the course', () {
      for (final d in course.days) {
        final stage = d.block ~/ 2 + 1;
        for (final s in d.steps) {
          if (s.kind == StepKind.passage) {
            expect(content.passageById(s.id!)!.stage, stage);
          }
          if (s.kind == StepKind.lesson) {
            expect(content.lessonById(s.id!)!.stage, stage);
          }
        }
        for (final w in d.newWords) {
          expect(w.stage, stage);
        }
      }
      final keys = [for (final w in course.courseWords) w.key];
      expect(keys.toSet(), hasLength(keys.length));
      expect(
          keys,
          hasLength(content.allWords
              .where((w) => !w.topicId.startsWith('adv-'))
              .length),
          reason: 'every word except the advanced track is in the course');
      final targets = [for (final g in course.gates) g.wordsMin];
      for (var i = 1; i < targets.length; i++) {
        expect(targets[i], greaterThan(targets[i - 1]));
      }
    });

    test('Reading drills are in the course and study days stay manageable',
        () {
      expect(content.readingSkills, hasLength(18));
      var longest = 0;
      for (final d in course.days) {
        if (d.kind != DayKind.study) continue;
        final minutes = d.steps.fold<int>(0, (a, s) => a + s.minutes);
        if (minutes > longest) longest = minutes;
      }
      expect(longest, lessThanOrEqualTo(75));
      // Reading drills don't count towards the Writing gate.
      for (var b = 0; b < course.gates.length; b++) {
        expect(course.exercisesOfBlock(b).where((id) => id.startsWith('rs-')),
            isEmpty);
      }
    });

    test('full tests have 3 passages and 40 questions', () {
      expect(content.tests.length, greaterThanOrEqualTo(8));
      for (final t in content.tests) {
        expect(t.passages, hasLength(3), reason: t.id);
        expect(t.questionCount, 40, reason: t.id);
      }
    });

    test('days unlock in order and a gate needs two good tests', () async {
      SharedPreferences.setMockInitialValues({});
      final p = await ProgressStore.load();
      expect(course.currentDay(p).number, 1);
      expect(course.dayUnlocked(course.day(2), p), isFalse);

      // Finish the whole first block apart from the tests.
      Future<void> finishStudy(CourseDay d) async {
        for (final s in d.steps) {
          switch (s.kind) {
            case StepKind.words:
              for (final w in s.words) {
                for (var i = 0; i < 4; i++) {
                  await p.grade(w, ReviewGrade.good);
                }
              }
            case StepKind.lesson:
              await p.markLessonDone(s.id!);
            case StepKind.exercise:
              final x = content.exerciseById(s.id!)!;
              await p.saveExerciseScore(x.id, x.items.length, x.items.length);
            case StepKind.passage:
              await p.saveReadingScore(s.id!, 10, 13);
            case StepKind.review || StepKind.mistakes:
              await p.setCourseFlag(Course.flagKey(d.number, s.kind));
            case StepKind.test:
              break;
          }
        }
      }

      for (final d in course.daysOfBlock(0)) {
        await finishStudy(d);
      }
      expect(course.currentDay(p).number, 7);
      final first = course.nextTest(content, 0, p)!;
      expect(first.id, content.tests[0].id);
      await p.saveTestAttempt(first.id, 0, 25, 40); // below 27
      expect(course.currentDay(p).number, 14);
      final second = course.nextTest(content, 0, p)!;
      expect(second.id, content.tests[1].id);
      await p.saveTestAttempt(second.id, 0, 30, 40);

      var status = course.gateStatus(course.gates[0], p);
      expect(status.conditions[0].met, isFalse); // 25 and 30: not two in a row
      expect(status.conditions[1].met, isTrue);
      expect(status.conditions[2].met, isTrue);
      expect(await course.refreshGates(p), isEmpty);
      expect(course.dayUnlocked(course.day(15), p), isFalse);

      // A retake uses a test no later block needs.
      final retake = course.nextTest(content, 0, p)!;
      // With no spare test left it reuses the one taken longest ago, never
      // a test that a later block still needs.
      expect(retake.id, content.tests.length > 12
          ? content.tests[12].id
          : content.tests[0].id);
      await p.saveTestAttempt(retake.id, 0, 28, 40);
      status = course.gateStatus(course.gates[0], p);
      expect(status.allMet, isTrue);
      final newly = await course.refreshGates(p);
      expect([for (final g in newly) g.index], [0]);
      expect(p.gatePassed(0), isTrue);
      expect(course.currentBand(p), 6.5);
      expect(course.currentDay(p).number, 15);
      expect(course.dayUnlocked(course.day(15), p), isTrue);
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
    // The home page opens the course; the bar appears inside the sections.
    expect(find.byType(HomeScreen), findsOneWidget);
    await tester.tap(find.text('Course'));
    await tester.pumpAndSettle();
    expect(find.text('Band 6 → 9 course'), findsOneWidget);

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

    // The course tab opens today's plan.
    await tester.tap(find.byIcon(AppTab.course.icon));
    await tester.pumpAndSettle();
    expect(find.text('Band 6 → 9 course'), findsOneWidget);
    await tester.tap(find.textContaining('Start day 1'));
    await tester.pumpAndSettle();
    expect(find.byType(DayScreen), findsOneWidget);
    expect(find.text("Today's plan"), findsOneWidget);
    await tester.tap(find.byType(BackButton).last);
    await tester.pumpAndSettle();

    // The band chip in a page header leads back to the course.
    await tester.tap(find.byIcon(AppTab.words.icon));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(StageChip).first);
    await tester.pumpAndSettle();
    expect(find.text('Band 6 → 9 course'), findsOneWidget);
    expect(progress.testAttempts, isEmpty);
  });

  testWidgets('home: phone cards open each section and back returns',
      (tester) async {
    for (final width in [340.0, 393.0]) {
      await startApp(tester, Size(width, 852));
      for (final t in AppTab.values.skip(1)) {
        final card = find.descendant(
            of: find.byType(HomeScreen), matching: find.text(t.label));
        await tester.ensureVisible(card);
        await tester.pumpAndSettle();
        await tester.tap(card);
        await tester.pumpAndSettle();
        expect(find.byType(HomeScreen), findsNothing, reason: t.label);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.byType(HomeScreen), findsOneWidget, reason: t.label);
      }
    }
  });

  testWidgets('home: every link of the columns opens its own page',
      (tester) async {
    const pages = {
      'Exam skills': 'Exam skills',
      'Band 6–7': 'Band 6–7 level',
      'Band 7–8': 'Band 7–8 level',
      'Band 8–9': 'Band 8–9 level',
      'Full Reading test': 'Day 7',
      'Strategy tips': 'Reading strategy',
      'Model answers': 'Model answers',
      'Task 1 lessons': 'Writing lessons',
      'Task 2 lessons': 'Writing lessons',
      'Exercises': 'Writing exercises',
      'Advice': 'Task 2 advice',
      'Tenses': 'Tenses and time',
      'Articles and nouns': 'Nouns, articles and quantity',
      'Sentence structure': 'Sentence structure',
      'Linking': 'Linking and cohesion',
      'Punctuation': 'Punctuation',
      'Mixed quiz': 'Mixed quiz',
      'Topics': 'Word topics',
      'Look up a word': 'Search a word or phrase',
      'Collocations': 'Search a word or phrase',
      'Thesaurus': 'Search a word or phrase',
      'Pronunciation packs': 'Pronunciation packs',
      'CEFR levels': 'CEFR levels',
      'Daily goal': 'Daily goal',
      'This week': 'XP this week',
      'Band gates': 'Band gates',
      'Why I lose marks': 'Why you lose marks',
    };
    await startApp(tester, const Size(1366, 900));
    for (final e in pages.entries) {
      await tester.tap(find.text(e.key).last);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.textContaining(e.value), findsWidgets, reason: e.key);
      expect(
          tester
              .state<NavigatorState>(find.byType(Navigator).first)
              .canPop(),
          isTrue,
          reason: e.key);
      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await tester.pumpAndSettle();
      expect(find.byType(HomeScreen), findsOneWidget, reason: e.key);
    }
    // Lists that are still empty say so instead of opening.
    for (final (link, text) in [
      ('Mistake notebook', 'Your mistake notebook is empty.'),
      ('Starred words', 'No starred words yet.'),
      ('My words', 'Words you miss'),
    ]) {
      await tester.tap(find.text(link));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.textContaining(text), findsOneWidget, reason: link);
    }
    // One level only, and every grammar link has units.
    for (final c in GrammarCategory.values) {
      expect(_content().grammar.where((u) => u.category == c), isNotEmpty);
    }
  });

  testWidgets('home: fits every window size and zoom', (tester) async {
    for (final size in const [
      Size(700, 900), Size(900, 700), Size(1080, 700), Size(1280, 640),
      Size(1920, 1000),
    ]) {
      await startApp(tester, size);
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(tester.takeException(), isNull, reason: '$size');
    }
    for (final size in const [Size(393, 852), Size(1366, 720)]) {
      await startApp(tester, size,
          zoom: ZoomController(null, ZoomController.max));
      expect(tester.takeException(), isNull, reason: 'zoomed $size');
    }
  });

  testWidgets('desktop: sidebar and home tiles switch sections',
      (tester) async {
    await startApp(tester, const Size(1366, 900));
    expect(find.text('MENU'), findsNothing); // home shows everything itself
    await tester.tap(find.text('Course'));
    await tester.pumpAndSettle();
    expect(find.text('MENU'), findsOneWidget);

    expect(find.text('Band 6 → 9 course'), findsOneWidget);
    await tester.tap(find.text('Words').first);
    await tester.pumpAndSettle();
    expect(find.text('Words & collocations for Academic writing'),
        findsOneWidget);

    await tester.tap(find.text('Progress').first);
    await tester.pumpAndSettle();
    expect(find.text('XP this week'), findsOneWidget);

    await tester.tap(find.text('Writing').first);
    await tester.pumpAndSettle();
    expect(find.text('Memorise writing vocabulary'), findsOneWidget);
    await tester.tap(find.text('Memorise writing vocabulary'));
    await tester.pumpAndSettle();
    expect(find.text('Words & collocations for Academic writing'),
        findsOneWidget);
  });

  testWidgets('full test: start, answer, finish and see the band',
      (tester) async {
    final progress = await startApp(tester, const Size(1366, 900));
    final content = _content();
    final test = content.tests.first;
    final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
    nav.push(MaterialPageRoute(
        builder: (_) =>
            FullTestScreen(test: test, block: 0, purpose: 'Checkpoint')));
    await tester.pumpAndSettle();
    expect(find.text('Exam rules'), findsOneWidget);
    await tester.tap(find.text('Start the test'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Passage 1 of 3'), findsOneWidget);
    expect(find.textContaining('Questions 1–'), findsWidgets);
    await tester.ensureVisible(find.text('Next: Passage 2'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next: Passage 2'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Passage 2 of 3'), findsOneWidget);
    // Question numbers continue from passage 1.
    final p1 = test.passages.first.questions.length;
    expect(find.textContaining('Questions ${p1 + 1}–'), findsWidgets);
    await tester.ensureVisible(find.text('Next: Passage 3'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next: Passage 3'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.ensureVisible(find.text('Finish test'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Finish test'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Finish test').last);
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('Review your answers'), findsOneWidget);
    expect(progress.testAttempts, hasLength(1));
    expect(progress.testAttempts.first.testId, test.id);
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

    // Ctrl + mouse wheel: one step per notch, only while Ctrl is held.
    const up = PointerScrollEvent(scrollDelta: Offset(0, -120));
    const down = PointerScrollEvent(scrollDelta: Offset(0, 120));
    expect(AppBinding.takesScroll(up), isFalse);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    expect(AppBinding.takesScroll(up), isTrue);
    AppBinding.onCtrlScroll!(up);
    await tester.pumpAndSettle();
    expect(zoom.value, closeTo(1.1, 0.001));
    AppBinding.onCtrlScroll!(down);
    AppBinding.onCtrlScroll!(down);
    await tester.pumpAndSettle();
    expect(zoom.value, closeTo(0.9, 0.001));
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  });

  testWidgets('phone at maximum zoom: every page still fits',
      (tester) async {
    final zoom = ZoomController(null, ZoomController.max);
    await startApp(tester, const Size(393, 851), zoom: zoom);
    final mq = MediaQuery.of(tester.element(find.byType(AppShell)));
    expect(mq.size.width, greaterThanOrEqualTo(AppZoom.minLayoutWidth - 0.01));
    expect(mq.textScaler.scale(10), greaterThan(10));
    await tester.tap(find.text('Course'));
    await tester.pumpAndSettle();
    for (final t in [...AppTab.values.skip(2), AppTab.course]) {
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

  for (final z in [1.0, ZoomController.max]) {
    testWidgets('inner screens work on a phone at ${(z * 100).round()}% zoom',
        (tester) async {
      await startApp(tester, const Size(393, 851),
          zoom: ZoomController(null, z));
      final content = _content();
      final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
      Future<void> open(Widget screen) async {
        nav.push(MaterialPageRoute(builder: (_) => screen));
        await tester.pumpAndSettle();
      }

      // Scrolls the current page until [f] is built, then taps it.
      Future<void> tapScrolled(Finder f) async {
        if (f.evaluate().isEmpty) {
          await tester.scrollUntilVisible(f, 250,
              scrollable: find.byType(Scrollable).hitTestable().first);
        }
        await tester.ensureVisible(f.last);
        await tester.pumpAndSettle();
        await tester.tap(f.last);
      }

      Future<void> close() async {
        nav.pop();
        await tester.pumpAndSettle();
      }

      // Lesson: mark as learned.
      final lesson = content.lessonsFor(Stage.s1).first;
      await open(LessonScreen(lesson: lesson));
      expect(find.textContaining('Mark as learned'), findsWidgets);
      await tester.tap(find.textContaining('Mark as learned').last);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      await close();

      // Exercise: answer every item, then see the results.
      final x = content.exercisesFor(Stage.s1).first;
      await open(ExerciseScreen(
          title: x.title, instructions: x.instructions, items: x.items));
      for (var i = 0; i < x.items.length; i++) {
        final item = x.items[i];
        if (item.isChoice) {
          await tapScrolled(find.text(item.options.first));
        } else {
          await tester.enterText(find.byType(TextField).last, item.answer);
          await tapScrolled(find.text('Check'));
        }
        await tester.pumpAndSettle();
        await tapScrolled(
            find.text(i == x.items.length - 1 ? 'Finish' : 'Continue'));
        await tester.pump(const Duration(seconds: 3));
        await tester.pumpAndSettle();
      }
      expect(find.byType(ResultHeader), findsOneWidget);
      await close();

      // Vocabulary quiz: the feedback compares every option.
      final quizWords = content.wordsFor(Stage.s1).take(6).toList();
      final quiz = QuizGenerator(content.wordsFor(Stage.s1))
          .build(quizWords, count: 6)
          .map((q) => q.item)
          .where((i) => i.isChoice && !i.prompt.startsWith('Which meaning'))
          .toList();
      await open(ExerciseScreen(
          title: 'Quiz', instructions: '', items: quiz.take(1).toList()));
      await tapScrolled(find.text(quiz.first.options.first));
      await tester.pumpAndSettle();
      expect(find.text('Compare the options'), findsOneWidget);
      expect(find.text('Fits here'), findsOneWidget);
      await close();

      // Flashcards: reveal and grade each card.
      final words = content.wordsFor(Stage.s1).take(2).toList();
      await open(FlashcardsScreen(words: words));
      for (var i = 0; i < words.length; i++) {
        await tapScrolled(find.text('Show answer'));
        await tester.pumpAndSettle();
        await tapScrolled(find.text('Good'));
        await tester.pumpAndSettle();
      }
      await tester.pump(const Duration(seconds: 3));
      expect(find.textContaining('Review complete'), findsWidgets);
      await close();

      // Word and topic pages.
      await open(WordDetailScreen(word: words.first));
      await close();
      await open(TopicWordsScreen(topic: content.topics.first));
      await close();

      // Reading: answer one question and check.
      final passage = content.passagesFor(Stage.s1).first;
      await open(ReadingPracticeScreen(passage: passage));
      await tester.tap(find.text('Questions'));
      await tester.pumpAndSettle();
      final checkButton = find.textContaining('Check answers');
      await tester.scrollUntilVisible(checkButton, 400,
          scrollable: find.byType(Scrollable).hitTestable().last);
      final gap = find.byType(TextField);
      if (gap.evaluate().isNotEmpty) {
        await tester.enterText(gap.first, 'answer');
        await tester.pumpAndSettle();
      }
      await tester.tap(checkButton);
      await tester.pumpAndSettle();
      if (find.text('Check anyway').evaluate().isNotEmpty) {
        await tester.tap(find.text('Check anyway'));
      }
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(find.textContaining('Estimated band'), findsWidgets);
      await close();
    });
  }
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
