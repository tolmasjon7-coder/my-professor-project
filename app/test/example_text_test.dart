import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:english_with_me/data/audio_availability.dart';
import 'package:english_with_me/data/audio_packs.dart';
import 'package:english_with_me/data/pronunciation_audio.dart';
import 'package:english_with_me/widgets/emphasis.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

List<String> bold(String text, String word) => [
      for (final s in headwordSpans(text, word).cast<TextSpan>())
        if (s.style?.fontWeight == FontWeight.w700) s.text!
    ];

void main() {
  test('only the headword of an example is bold', () {
    expect(bold('“She murmured softly.”', 'murmur'), ['murmured']);
    expect(bold('“He carried on, carrying a bag.”', 'carry on'),
        ['carried', 'on']);
    expect(bold('“She turned the offer down.”', 'turn down'),
        ['turned', 'down']);
    expect(bold('“The dogs stopped running.”', 'run'), ['running']);
    expect(bold('“Lack of funds was a hindrance.”', 'hinderance'), isEmpty);
    expect(bold('“An example”', 'a'), isEmpty);
    expect(
        headwordSpans('“She murmured softly.”', 'murmur')
            .map((s) => (s as TextSpan).text)
            .join(),
        '“She murmured softly.”');
  });

  test('recordings of the untidied examples are still found', () {
    final id = AudioPacks.phraseId('she grumbles when she feels overworked');
    final a = AudioAvailability.instance..loadText('#phrases-uk\n$id\n');
    expect(
        a.phraseIdOf('She grumbles when she feels overworked.', Accent.uk), id);
    expect(a.phraseIdOf('She grumbles a lot.', Accent.uk), isNull);
  });

  test('the dictionary keeps its recordings', () {
    String read(String f) => utf8.decode(
        const GZipDecoder().decodeBytes(File(f).readAsBytesSync()));
    final a = AudioAvailability.instance
      ..loadText(read('assets/audio/available.txt.gz'));
    var playable = 0;
    final seen = <String>{};
    for (final line
        in read('assets/dictionary/wordnet.txt.gz').split('\n')) {
      for (final sense in line.split('\t').skip(1)) {
        final f = sense.split('|');
        if (f.length != 5) continue;
        for (final e in f[2].split('~')) {
          if (e.isNotEmpty && seen.add(e) && a.hasPhrase(e, Accent.uk)) {
            playable++;
          }
        }
      }
    }
    expect(playable, greaterThan(38000));
  });
}
