import 'dart:convert';
import 'dart:io';

import 'package:english_with_me/app_scope.dart';
import 'package:english_with_me/data/content_repository.dart';
import 'package:english_with_me/data/model_answers.dart';
import 'package:english_with_me/data/progress_store.dart';
import 'package:english_with_me/data/word_links.dart';
import 'package:english_with_me/screens/model_answers_screen.dart';
import 'package:english_with_me/theme.dart';
import 'package:english_with_me/widgets/dictionary_look.dart';
import 'package:english_with_me/zoom.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Taps the link with exactly [text] in the page.
void tapLink(WidgetTester tester, String text) {
  TapGestureRecognizer? hit;
  for (final w in tester.widgetList<RichText>(find.byType(RichText))) {
    w.text.visitChildren((s) {
      if (s is TextSpan &&
          s.text == text &&
          s.recognizer is TapGestureRecognizer) {
        hit ??= s.recognizer! as TapGestureRecognizer;
      }
      return hit == null;
    });
  }
  expect(hit, isNotNull, reason: 'no link "$text"');
  hit!.onTap!();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ContentRepository content;
  late ProgressStore progress;
  final books = {
    for (final t in [1, 2])
      t: ModelAnswerBook.fromJson(jsonDecode(
              File('assets/model_answers/task$t.json').readAsStringSync())
          as Map<String, dynamic>),
  };

  setUpAll(() async {
    content = await ContentRepository.load();
    await WordLinks.ensureLoaded(content);
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    progress = await ProgressStore.load();
  });

  Widget app(Widget home) => AppScope(
        content: content,
        progress: progress,
        zoom: ZoomController(),
        child: MaterialApp(theme: buildTheme(Brightness.light), home: home),
      );

  test('every answer is complete', () {
    final ids = <String>{};
    for (final MapEntry(key: task, value: book) in books.entries) {
      expect(book.answers, hasLength(100));
      expect(book.advice, isNotEmpty);
      for (final a in book.answers) {
        expect(ids.add(a.id), isTrue);
        final text = a.paragraphs.join(' ');
        // The page pairs the bold parts with the key words in order.
        expect('**'.allMatches(text).length, a.words.length * 2, reason: a.id);
        expect(a.wordCount, greaterThanOrEqualTo(task == 1 ? 150 : 250));
        expect(a.figures.isNotEmpty, task == 1, reason: a.id);
        for (final f in a.figures) {
          if (f.image case final i?) {
            expect(File('assets/model_answers/$i').existsSync(), isTrue);
          } else {
            expect(f.table.map((r) => r.length).toSet(), hasLength(1));
          }
        }
        for (final w in a.words) {
          expect(w.meaning.length, greaterThan(10), reason: '${a.id} ${w.word}');
          expect(w.meaning, isNot(contains('[')));
        }
      }
    }
  });

  testWidgets('words open their entry, phrases without one a sheet',
      (tester) async {
    tester.view.physicalSize = const Size(393, 8000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final book = books[1]!;
    await tester.pumpWidget(
        app(ModelAnswerScreen(book: book, answer: book.answers.first)));
    await tester.pump();
    Finder page(String w) =>
        find.byWidgetPredicate((x) => x is DictHeadword && x.word == w);
    for (final (text, entry) in [
      ('households', 'household'), ('saturation', 'saturation'),
      ('overtook', 'overtake'), ('levelled off', 'level off'),
    ]) {
      tapLink(tester, text);
      await tester.pumpAndSettle();
      expect(page(entry), findsOneWidget, reason: text);
      await tester.pageBack();
      await tester.pumpAndSettle();
    }
    // A key phrase that no dictionary entry covers.
    final links = WordLinks.ready.value!;
    final (a, i) = [
      for (final a in book.answers)
        for (var i = 0; i < a.words.length; i++)
          if (links.entryFor(a.words[i].word) == null) (a, i),
    ].first;
    await tester.pumpWidget(app(ModelAnswerScreen(
        key: UniqueKey(), book: book, answer: a)));
    await tester.pump();
    tapLink(tester, a.paragraphs.join(' ').split('**')[i * 2 + 1]);
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsOneWidget);
  });

  testWidgets('reading is remembered', (tester) async {
    final book = books[2]!;
    await tester.pumpWidget(
        app(ModelAnswerScreen(book: book, answer: book.answers.first)));
    await tester.pump();
    await tester.tap(find.text('Mark as read'));
    await tester.pumpAndSettle();
    expect(progress.lessonDone(book.answers.first.progressId), isTrue);
    expect(find.text('Read'), findsOneWidget);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Task 2 · 2 of 100'), findsOneWidget);
  });
}
