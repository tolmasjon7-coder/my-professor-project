import 'dart:io';

import 'package:english_with_me/app_scope.dart';
import 'package:english_with_me/data/content_repository.dart';
import 'package:english_with_me/data/open_dictionary.dart';
import 'package:english_with_me/data/progress_store.dart';
import 'package:english_with_me/data/word_links.dart';
import 'package:english_with_me/theme.dart';
import 'package:english_with_me/screens/dictionary_screen.dart';
import 'package:english_with_me/screens/vocabulary_screen.dart';
import 'package:english_with_me/widgets/dictionary_look.dart';
import 'package:english_with_me/zoom.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The recognizer of the link with exactly [text], and where it is.
(TapGestureRecognizer, Finder)? link(WidgetTester tester, String text) {
  final all = find.byWidgetPredicate((w) => w is RichText || w is EditableText);
  for (final e in all.evaluate()) {
    final w = e.widget;
    final span = w is RichText ? w.text : null;
    TapGestureRecognizer? hit;
    span?.visitChildren((s) {
      if (s is TextSpan &&
          s.text == text &&
          s.recognizer is TapGestureRecognizer) {
        hit = s.recognizer! as TapGestureRecognizer;
        return false;
      }
      return true;
    });
    if (hit != null) return (hit!, find.byWidget(w));
  }
  return null;
}

/// The word page showing [word].
Finder page(String word) =>
    find.byWidgetPredicate((w) => w is DictHeadword && w.word == word);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ContentRepository content;
  late WordLinks links;
  late OpenDictionary dict;

  setUpAll(() async {
    content = await ContentRepository.load();
    dict = OpenDictionary.fromGzip(
        File('assets/dictionary/wordnet.txt.gz').readAsBytesSync());
    links = WordLinks(
      content,
      dict,
      WordLinks.parseForms(
          File('assets/dictionary/forms.txt.gz').readAsBytesSync()),
    );
  });

  test('a form opens the entry of its word', () {
    const expected = {
      'scholarship': 'scholarship', 'Nations': 'nation', 'earned': 'earn',
      'studies': 'study', 'saw': 'see', 'leaves': 'leaf', 'lives': 'life',
      'children': 'child', 'left': 'leave', 'using': 'use', 'went': 'go',
      // Words in their own right keep their entry.
      'better': 'better', 'limited': 'limited', 'glasses': 'glasses',
      'wrestling': 'wrestling', 'data': 'data',
      "country's": 'country', 'country’s': 'country',
    };
    expect({for (final w in expected.keys) w: links.entryFor(w)?.toLowerCase()},
        expected);
    // The small words have a page too.
    for (final w in ['the', 'of', 'because', 'during', 'which', 'its', 'a']) {
      expect(links.entryFor(w)?.toLowerCase(), w);
    }
    for (final w in ['sth', 'x', 'qwertyzz']) {
      expect(links.entryFor(w), isNull, reason: w);
    }
  });

  test('a form does not open an unrelated name, verb or word', () {
    const expected = {
      'laws': 'law', 'windows': 'window', 'sessions': 'session',
      'relieves': 'relieve', 'aides': 'aide', 'leaves': 'leaf',
      'mistaken': 'mistaken', 'fleeting': 'fleeting', 'pressing': 'pressing',
      'james': 'James', 'AIDS': 'AIDS', 'LED': 'LED', 'led': 'lead',
      'US': 'US', "US's": 'US', 'WHO': 'WHO', 'SOS': 'SOS',
    };
    expect({for (final w in expected.keys) w: links.entryFor(w)}, expected);
    for (final w in ['us', 'who', 'it', 'am', 'me']) {
      expect(links.entryFor(w), w);
      expect(dict.lookup(w)!.headword, w);
      expect(dict.lookup(w.toUpperCase())!.headword, w.toUpperCase());
    }
    for (final w in ['NOT', 'AND', 'OR']) {
      expect(links.entryFor(w), w.toLowerCase());
    }
  });

  test('cutting a text loses nothing', () {
    const t = "Low-income families' children (aged 5–7) can't pay £10; café.";
    final p = links.split(t);
    expect(p.map((x) => x.text).join(), t);
    expect(p.where((x) => x.entry != null).map((x) => x.text),
        containsAll(['income', 'children', 'pay', 'café']));
  });

  test('nearly every word of the IELTS entries has a page', () {
    var linked = 0, missing = 0;
    for (final w in content.allWords) {
      for (final t in [w.definition, w.example, ...w.extraExamples]) {
        for (final m in RegExp(r"[A-Za-z]+").allMatches(t)) {
          final s = m.group(0)!;
          if (s.length < 2) continue;
          links.entryFor(s) == null ? missing++ : linked++;
        }
      }
    }
    expect(linked / (linked + missing), greaterThan(0.985));
  });

  testWidgets('a very long synonym fits on a phone screen', (tester) async {
    tester.view.physicalSize = const Size(360, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final progress = await ProgressStore.load();
    // Loaded outside the test clock; the page itself also asks for it.
    await tester.runAsync(() => OpenDictionary.instance());
    await tester.pumpWidget(AppScope(
      content: content,
      progress: progress,
      zoom: ZoomController(),
      child: MaterialApp(
        theme: buildTheme(Brightness.light),
        home: OpenEntryScreen(entry: dict.lookup('BOLD FMRI')!),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.textContaining('blood-oxygenation level'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a Dictionary page: white, sections fold, tidy quotes',
      (tester) async {
    tester.view.physicalSize = const Size(393, 6000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final progress = await ProgressStore.load();
    await tester.runAsync(() => OpenDictionary.instance());
    await tester.pumpWidget(AppScope(
      content: content,
      progress: progress,
      zoom: ZoomController(),
      child: MaterialApp(
        theme: buildTheme(Brightness.light),
        home: OpenEntryScreen(entry: dict.lookup('abstract')!),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 600));
    expect(Theme.of(tester.element(find.byType(Scaffold))).scaffoldBackgroundColor,
        Colors.white);
    expect(find.textContaining('abstract words like ‘truth’'), findsOneWidget);
    await tester.tap(find.text('adjective'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('abstract words like'), findsNothing);
  });

  testWidgets('tapping a word opens its page and back returns', (tester) async {
    tester.view.physicalSize = const Size(900, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final progress = await ProgressStore.load();
    WordLinks.ready.value = links;
    addTearDown(() => WordLinks.ready.value = null);
    await tester.runAsync(() => OpenDictionary.instance());
    final word = content.lookupWord('prowess')!;
    await tester.pumpWidget(AppScope(
      content: content,
      progress: progress,
      zoom: ZoomController(),
      child: MaterialApp(
        theme: buildTheme(Brightness.light),
        home: WordDetailScreen(word: word),
      ),
    ));
    await tester.pumpAndSettle();

    // The word itself is not a link; a synonym and an example word are.
    expect(link(tester, 'prowess'), isNull);
    expect(link(tester, 'expertise'), isNotNull);

    // A real tap at the place of the word.
    await tester.tapOnText(find.textRange.ofSubstring('scholarship'));
    await tester.pumpAndSettle();
    expect(page('scholarship'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(page('prowess'), findsOneWidget);

    // A word that only the general dictionary has.
    await tester.tapOnText(find.textRange.ofSubstring('showcase').first);
    await tester.pumpAndSettle();
    expect(find.byType(OpenEntryScreen), findsOneWidget);
    expect(page('showcase'), findsOneWidget);

    // Its definition is selectable text; its words open too.
    final sel = find.byType(SelectableText).first;
    final box = tester.getRect(sel);
    await tester.tapAt(box.topLeft + const Offset(70, 10)); // "an event …"
    await tester.pumpAndSettle();
    expect(page('event'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(page('prowess'), findsOneWidget);

    // The word under the mouse is highlighted.
    Color? background() {
      Color? c;
      for (final e in find.byType(RichText).evaluate()) {
        (e.widget as RichText).text.visitChildren((s) {
          if (s is TextSpan && s.text == 'expertise') {
            c ??= s.style?.backgroundColor;
          }
          return true;
        });
      }
      return c;
    }

    expect(background(), isNull);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    final rich = link(tester, 'expertise')!.$2;
    final para = tester.renderObject<RenderParagraph>(rich);
    final at = para.text.toPlainText().indexOf('expertise') + 3;
    final o = para.getOffsetForCaret(TextPosition(offset: at), Rect.zero);
    await mouse.moveTo(para.localToGlobal(o + const Offset(2, 8)));
    await tester.pumpAndSettle();
    expect(background(), isNotNull);
    await mouse.moveTo(Offset.zero);
    await tester.pumpAndSettle();
    expect(background(), isNull);
    await mouse.removePointer();
  });
}
