import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';

/// Phrases with a word of two pronunciations must show the right one
/// (tool/dictionary/fix_phrase_ipa.py).
void main() {
  test('phrases use the right reading', () {
    final text = utf8.decode(const GZipDecoder()
        .decodeBytes(File('assets/dictionary/ipa.txt.gz').readAsBytesSync()));
    final ipa = {
      for (final l in const LineSplitter().convert(text))
        l.split('\t').first: l.split('\t'),
    };
    for (final (phrase, uk) in const [
      ('bass drum', 'beɪs'),
      ('lead poisoning', 'led'),
      ('live with', 'lɪv'),
      ('tear up', 'teə'),
      ('wind up', 'waɪnd'),
      ('take a bow', 'baʊ'),
      ('refuse heap', 'ˈrefjuːs'),
      ('Book of Job', 'dʒəʊb'),
    ]) {
      expect(ipa[phrase]![1], contains(uk), reason: phrase);
    }
  });
}
