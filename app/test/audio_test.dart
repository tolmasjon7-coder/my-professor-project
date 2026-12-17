import 'dart:convert';
import 'dart:io';

import 'package:english_with_me/data/pronunciation_audio.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('file names are stable and safe', () {
    expect(PronunciationAudio.fileNameFor('hinder'), 'hinder');
    expect(
      PronunciationAudio.fileNameFor('the 24-hour news cycle'),
      'the_24_hour_news_cycle',
    );
    expect(PronunciationAudio.fileNameFor("people's"), 'people_s');
  });

  test('every listed recording exists and almost every word has one', () {
    final index = jsonDecode(File('assets/audio/index.json').readAsStringSync())
        as Map<String, dynamic>;
    final words = <String>{};
    for (final file in Directory('assets/content/vocabulary')
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.json'))) {
      final data = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
      for (final topic in data['topics'] as List) {
        for (final w in (topic as Map<String, dynamic>)['words'] as List) {
          words.add(PronunciationAudio.fileNameFor(
              (w as Map<String, dynamic>)['word'] as String));
        }
      }
    }
    for (final accent in ['uk', 'us']) {
      final names = (index[accent] as List).cast<String>().toSet();
      for (final name in names) {
        expect(words, contains(name), reason: '$accent/$name has no word');
        final f = File('assets/audio/$accent/$name.mp3');
        expect(f.existsSync(), isTrue, reason: '${f.path} is missing');
        expect(f.lengthSync(), greaterThan(1000), reason: '${f.path} is empty');
      }
      expect(names.length / words.length, greaterThan(0.97),
          reason: 'too few $accent recordings');
    }
  });
}
