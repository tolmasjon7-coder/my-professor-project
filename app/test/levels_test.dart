import 'dart:convert';
import 'dart:io';

import 'package:english_with_me/data/cefr_levels.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final levels = CefrLevels.fromText(
    list: File('assets/dictionary/cefr_list.tsv').readAsStringSync(),
    frequency: File('assets/dictionary/levels.txt').readAsStringSync(),
  );

  test('Windows line ends do not get into levels or sources', () {
    final l = CefrLevels.fromText(
      list: 'skill\tnoun\tA1\tCEFR-J\r\n',
      frequency: 'expertise\tB2\r\n',
    );
    expect(l.ofWord('skill'), (level: 'A1', source: 'CEFR-J'));
    expect(l.ofWord('expertise'), (level: 'B2', source: 'estimate'));
  });

  test('listed words take the level and source of the CEFR lists', () {
    final abandon = levels.ofWord('Abandon')!;
    expect(abandon.source, 'CEFR-J');
    expect(CefrLevels.order, contains(abandon.level));
    expect(levels.ofWord('timid')!.source, 'Octanove');
    // Inflected forms are found through their base form.
    expect(levels.ofWord('abandoning')!.source, 'CEFR-J');
    expect(levels.ofWord('qwertyzz'), (level: 'C2', source: 'estimate'));
  });

  test('a phrase takes the level of its hardest word', () {
    final p = levels.ofPhrase('abandon the plan')!;
    expect(p.source, 'derived');
    expect(p.level,
        CefrLevels.harder(levels.ofWord('abandon')!.level, levels.ofWord('plan')!.level));
    expect(levels.ofPhrase('abandon the qwertyzz')!.source, 'estimate');
    expect(levels.ofPhrase('of the'), isNull);
  });

  test('every vocabulary entry has a level and a known source', () {
    for (final f in Directory('assets/content/vocabulary').listSync()) {
      final text = File(f.path).readAsStringSync();
      expect(RegExp(r'"levelSource": "(CEFR-J|Octanove|derived|estimate)"')
              .allMatches(text)
              .length,
          RegExp(r'"level": "').allMatches(text).length,
          reason: f.path);
    }
  });

  test('a phrase is not as easy as its words', () {
    final l = CefrLevels.fromText(
      list: File('assets/dictionary/cefr_list.tsv').readAsStringSync(),
      frequency: File('assets/dictionary/levels.txt').readAsStringSync(),
      judged: File('assets/dictionary/estimates.tsv').readAsStringSync(),
    );
    expect(l.ofWord('put off'), (level: 'B1', source: 'estimate'));
    expect(l.ofWord('break down'), (level: 'B1', source: 'estimate'));
    expect(l.ofWord('go in for'), (level: 'B1', source: 'estimate'));
    // A pattern is never easier than the entry it belongs to.
    expect(l.ofPhrase('bottom out in (a year)', atLeast: 'C2')!.level, 'C2');
    expect(l.ofWord('dress code')!.level, 'B2');
    expect(l.ofWord('according to'), (level: 'B1', source: 'CEFR-J'));
    expect(l.ofWord('red house'), (level: 'A1', source: 'derived'));
  });

  test('model answers show the same estimates as the Dictionary', () {
    final judged = {
      for (final x in File('assets/dictionary/estimates.tsv').readAsLinesSync())
        x.split('\t').first: x.split('\t').last,
    };
    expect(judged['white elephant'] ?? 'C2', 'C2');
    expect(judged['go on'], 'B1');
    for (final n in [1, 2]) {
      final d = jsonDecode(File('assets/model_answers/task$n.json')
          .readAsStringSync()) as Map<String, dynamic>;
      for (final a in d['answers'] as List) {
        for (final w in a['words'] as List) {
          final j = judged[(w['word'] as String).toLowerCase()];
          if (j != null && w['rareSense'] != true) {
            expect(w['level'], j, reason: w['word'] as String);
          }
        }
      }
    }
  });
}
