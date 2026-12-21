import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:english_with_me/data/audio_availability.dart';
import 'package:english_with_me/data/audio_packs.dart';
import 'package:english_with_me/data/pronunciation_audio.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('only verified recordings are offered', () {
    final a = AudioAvailability.instance
      ..loadText('#words-uk\nmitigate\n#words-us\n'
          '#phrases-uk\n${AudioPacks.phraseId('hinder something')}\n'
          '#phrases-us\n');
    expect(a.hasWord('Mitigate', Accent.uk), isTrue);
    expect(a.hasWord('mitigate', Accent.us), isFalse);
    expect(a.hasPhrase('hinder something', Accent.uk), isTrue);
    expect(a.hasPhrase('hinder something', Accent.us), isFalse);
    expect(a.hasPhrase('some other text', Accent.uk), isFalse);
  });

  test('the bundled list covers the recordings', () {
    final text = utf8.decode(const GZipDecoder()
        .decodeBytes(File('assets/audio/available.txt.gz').readAsBytesSync()));
    final a = AudioAvailability.instance..loadText(text);
    expect(a.hasPhrase('hinder progress', Accent.uk), isTrue);
    expect(a.hasPhrase('hinder something', Accent.us), isTrue);
    expect(a.hasWord('matzo meal', Accent.uk), isTrue);
    expect(text.split('\n').length, greaterThan(350000));
  });
}
