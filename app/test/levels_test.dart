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
}
