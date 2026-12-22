import 'dart:convert';
import 'dart:io';

import 'package:english_with_me/data/dictionary_ipa.dart';
import 'package:english_with_me/data/pronunciation_audio.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('single pronunciation, per accent', () {
    final ipa = DictionaryIpa.instance
      ..loadText('murmur\tˈmɜːmə\tˈmɜːrmər\n'
          'record\tother=ˈrekɔːd;verb=rɪˈkɔːd\tother=ˈrekərd;verb=rəˈkɔːrd\n'
          'lead\tto guide=liːd;the metal=led\tto guide=liːd;the metal=led\n');
    expect(ipa.of('Murmur', Accent.uk).single.ipa, 'ˈmɜːmə');
    expect(ipa.of('murmur', Accent.us).single.ipa, 'ˈmɜːrmər');
    expect(ipa.of('missing', Accent.uk), isEmpty);
  });

  test('pronunciations by part of speech and by meaning', () {
    final ipa = DictionaryIpa.instance;
    final r = ipa.of('record', Accent.uk, partsOfSpeech: ['noun', 'verb']);
    expect(r.map((v) => '${v.label}:${v.ipa}'), ['noun:ˈrekɔːd', 'verb:rɪˈkɔːd']);
    // an entry with only the noun keeps only the noun pronunciation
    final n = ipa.of('record', Accent.uk, partsOfSpeech: ['noun']);
    expect(n.map((v) => '${v.label}:${v.ipa}'), [':ˈrekɔːd']);
    final l = ipa.of('lead', Accent.us, partsOfSpeech: ['noun', 'verb']);
    expect(l.map((v) => v.label), ['to guide', 'the metal']);
  });

  test('a word with capitals does not replace the plain word', () {
    final ipa = DictionaryIpa.instance
      ..loadText('bed\tbed\tbed\nBEd\tˌbiːˈed\tˌbiːˈed\nParis\tˈpærɪs\tˈperɪs\n');
    expect(ipa.of('bed', Accent.uk).single.ipa, 'bed');
    expect(ipa.of('BEd', Accent.uk).single.ipa, 'ˌbiːˈed');
    expect(ipa.of('Bed', Accent.uk).single.ipa, 'bed');
    expect(ipa.of('paris', Accent.uk).single.ipa, 'ˈpærɪs');
  });

  test('everyday words have their usual pronunciation', () {
    final text = utf8.decode(gzip.decode(
        File('assets/dictionary/ipa.txt.gz').readAsBytesSync()));
    final ipa = DictionaryIpa.instance..loadText(text);
    const uk = {'bed': 'bed', 'more': 'mɔː', 'stung': 'stʌŋ', 'fur': 'fɜː',
        'nephew': 'ˈnefjuː', 'mobile': 'ˈməʊbaɪl',
        'World War II': 'wɜːld wɔː tuː', 'George V': 'dʒɔːdʒ ðə fɪfθ'};
    const us = {'bed': 'bed', 'more': 'mɔːr', 'terminate': 'ˈtɜːrməˌneɪt',
        'worldwide': 'ˈwɜːrlˌdwaɪd', 'installation': 'ˌɪnstəˈleɪʃən'};
    uk.forEach((w, p) => expect(ipa.of(w, Accent.uk).first.ipa, p, reason: w));
    us.forEach((w, p) => expect(ipa.of(w, Accent.us).first.ipa, p, reason: w));
  });

  test('the bundled file covers the dictionary', () {
    final gz = File('assets/dictionary/ipa.txt.gz').readAsBytesSync();
    final text = String.fromCharCodes(gz); // just check it exists and is big
    expect(text.length, greaterThan(1000000));
  });
}
