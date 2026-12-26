import 'dart:io';

import 'package:english_with_me/data/dictionary_apps.dart';
import 'package:english_with_me/data/open_dictionary.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final dict = OpenDictionary.fromGzip(
      File('assets/dictionary/wordnet.txt.gz').readAsBytesSync());

  test('the general dictionary is large and has meanings and synonyms', () {
    expect(dict.length, greaterThan(100000));
    final e = dict.lookup('Mitigate')!;
    expect(e.headword, 'mitigate');
    expect(e.senses.first.pos, 'verb');
    expect(e.synonyms, isNotEmpty);
    final good = dict.lookup('good')!;
    expect(good.senses.any((s) => s.antonyms.contains('bad')), isTrue);
    expect(dict.lookup('qwertyzz'), isNull);
  });

  test('the thesaurus entries of IELTS words are the corrected ones', () {
    final address = dict.lookup('address')!.senses.first;
    expect(address.synonyms, containsAll(['tackle', 'deal with']));
    expect(address.antonyms, contains('ignore'));
    final biotech = dict.lookup('biotechnology')!;
    expect([for (final s in biotech.senses) ...s.synonyms],
        isNot(contains('ergonomics')));
  });

  test('prefix search returns short matches first', () {
    final hits = dict.startingWith('sustain');
    expect(hits.first, 'sustain');
    expect(hits, contains('sustainable'));
    expect(hits.every((h) => h.toLowerCase().startsWith('sustain')), isTrue);
    expect(dict.startingWith(''), isEmpty);
  });

  test('dictionary apps have unique packages', () {
    final packages = {for (final a in DictionaryApp.all) a.package};
    expect(packages, hasLength(DictionaryApp.all.length));
    final manifest =
        File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    for (final p in packages) {
      expect(manifest, contains('<package android:name="$p" />'),
          reason: 'declare $p in <queries>');
    }
  });
}
