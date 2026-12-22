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

  test('a new edition drops the older word recordings only', () async {
    final dir = await Directory.systemTemp.createTemp('words');
    addTearDown(() => dir.delete(recursive: true));
    final word = await File('${dir.path}/uk/hitch.mp3').create(recursive: true);
    final phrase = await File('${dir.path}/${AudioPacks.phraseDir}/uk/1.mp3')
        .create(recursive: true);
    final installed = {'uk-h': 3, 'us-0': 1, 'uk-p0': 2};

    expect(await AudioPacks.dropWordsBefore(dir, 1, installed), isFalse);
    expect(word.existsSync(), isTrue);

    final a = AudioAvailability.instance
      ..loadText('#version 9\n#edition 2\n#words-uk\nhitch\n');
    expect(a.hasWord('hitch', Accent.uk), isTrue);
    expect(await AudioPacks.dropWordsBefore(dir, a.wordEdition, installed),
        isTrue);
    expect(word.existsSync(), isFalse);
    expect(phrase.existsSync(), isTrue);
    expect(installed, {'uk-p0': 2});

    // New recordings fetched afterwards stay.
    await word.create(recursive: true);
    expect(await AudioPacks.dropWordsBefore(dir, a.wordEdition, installed),
        isFalse);
    expect(word.existsSync(), isTrue);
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
