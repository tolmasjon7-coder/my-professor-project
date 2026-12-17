import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:english_with_me/data/size_test.dart';
import 'package:flutter_test/flutter_test.dart';

SizeTestBank _bank() => SizeTestBank.fromJson(
    jsonDecode(File('assets/vocab_test/size_test.json').readAsStringSync())
        as Map<String, dynamic>);

void main() {
  test('the bundled test has 12 bands of valid items', () {
    final bank = _bank();
    expect(bank.bandNumbers, List.generate(12, (i) => i + 1));
    final words = <String>{};
    for (final b in bank.bandNumbers) {
      expect(bank.bands[b]!.length,
          greaterThanOrEqualTo(SizeTestBank.questionsFor(b)));
      for (final it in bank.bands[b]!) {
        expect(words.add(it.word), isTrue, reason: 'duplicate ${it.word}');
        final options = {it.answer, ...it.distractors};
        expect(options.length, 4, reason: it.word);
      }
    }
    expect(bank.questionCount, 110);
  });

  test('a test asks each band in order with shuffled options', () {
    final bank = _bank();
    final qs = bank.build(Random(1));
    expect(qs.length, bank.questionCount);
    for (var i = 1; i < qs.length; i++) {
      expect(qs[i].item.band, greaterThanOrEqualTo(qs[i - 1].item.band));
    }
    for (final q in qs) {
      expect(q.options, contains(q.item.answer));
      expect(q.options.length, 4);
    }
  });

  test('knowing everything estimates 12,000 families', () {
    final scorer = SizeTestScorer(_bank().build(Random(2)));
    while (!scorer.done) {
      scorer.answer(scorer.current.item.answer);
    }
    final r = scorer.result(0);
    expect(r.estimate, 12000);
    expect(r.frontierBand, isNull);
    expect(scorer.missed, isEmpty);
  });

  test('the test stops after two bands at chance level', () {
    final scorer = SizeTestScorer(_bank().build(Random(3)));
    while (!scorer.done) {
      final band = scorer.current.item.band;
      scorer.answer(band <= 5 ? scorer.current.item.answer : null);
    }
    final r = scorer.result(0);
    expect(scorer.stoppedEarly, isTrue);
    expect(r.asked.keys.toList()..sort(), [1, 2, 3, 4, 5, 6, 7]);
    expect(r.estimate, 5000);
    expect(r.frontierBand, 6);
  });

  test('results survive a save and load', () {
    const r = SizeTestResult(
        day: 7, correct: {1: 5, 3: 6}, asked: {1: 5, 3: 10}, stoppedEarly: true);
    final back = SizeTestResult.fromJson(
        jsonDecode(jsonEncode(r.toJson())) as Map<String, dynamic>);
    expect(back.estimate, r.estimate);
    expect(back.estimate, 1600);
    expect(back.stoppedEarly, isTrue);
    expect(back.day, 7);
  });
}
