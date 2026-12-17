import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart';

/// One question of the vocabulary size test: a word in a neutral sentence
/// and four short meanings, one of them right.
class SizeTestItem {
  const SizeTestItem({
    required this.band,
    required this.word,
    required this.pos,
    required this.sentence,
    required this.answer,
    required this.distractors,
  });

  factory SizeTestItem.fromJson(int band, Map<String, dynamic> j) =>
      SizeTestItem(
        band: band,
        word: j['word'] as String,
        pos: j['pos'] as String,
        sentence: j['sentence'] as String,
        answer: j['answer'] as String,
        distractors: (j['distractors'] as List).cast<String>(),
      );

  /// Frequency band: 1 = the 1,000 most frequent word families, 2 = the
  /// next 1,000, and so on.
  final int band;
  final String word;
  final String pos;
  final String sentence;
  final String answer;
  final List<String> distractors;
}

/// A question as asked: its options in a fixed random order.
class SizeTestQuestion {
  SizeTestQuestion(this.item, Random random)
      : options = [item.answer, ...item.distractors]..shuffle(random);

  final SizeTestItem item;
  final List<String> options;
}

/// All test items, grouped by frequency band.
class SizeTestBank {
  SizeTestBank(this.bands);

  factory SizeTestBank.fromJson(Map<String, dynamic> j) => SizeTestBank({
        for (final b in j['bands'] as List)
          (b as Map<String, dynamic>)['band'] as int: [
            for (final it in b['items'] as List)
              SizeTestItem.fromJson(
                  b['band'] as int, it as Map<String, dynamic>),
          ],
      });

  static Future<SizeTestBank> load([AssetBundle? bundle]) async {
    final raw = await (bundle ?? rootBundle)
        .loadString('assets/vocab_test/size_test.json');
    return SizeTestBank.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  /// Items in each band, keyed by band number.
  final Map<int, List<SizeTestItem>> bands;

  /// Each band stands for this many word families.
  static const familiesPerBand = 1000;

  List<int> get bandNumbers => bands.keys.toList()..sort();

  int get highestBand => bandNumbers.isEmpty ? 0 : bandNumbers.last;

  /// Questions asked per band. The first two bands are known by almost every
  /// B2 learner, so fewer questions are spent on them.
  static int questionsFor(int band) => band <= 2 ? 5 : 10;

  int get questionCount => [
        for (final b in bandNumbers) min(questionsFor(b), bands[b]!.length),
      ].fold(0, (a, b) => a + b);

  /// A fresh test: a random sample from every band, easiest band first.
  List<SizeTestQuestion> build([Random? random]) {
    final r = random ?? Random();
    return [
      for (final b in bandNumbers)
        for (final item in ([...bands[b]!]..shuffle(r))
            .take(questionsFor(b)))
          SizeTestQuestion(item, r),
    ];
  }
}

/// Word-family counts behind the coverage targets (Nation, 2006): knowing
/// about 4,000–5,000 families covers 95% of the words in written texts such
/// as newspapers and novels; 8,000–9,000 families cover 98%, the level at
/// which a text can be read with full comprehension and without a dictionary.
const familiesFor95 = 5000;
const familiesFor98 = 9000;

/// Result of one finished test.
class SizeTestResult {
  const SizeTestResult({
    required this.day,
    required this.correct,
    required this.asked,
    this.stoppedEarly = false,
  });

  factory SizeTestResult.fromJson(Map<String, dynamic> j) => SizeTestResult(
        day: j['day'] as int,
        correct: _intMap(j['correct']),
        asked: _intMap(j['asked']),
        stoppedEarly: j['early'] as bool? ?? false,
      );

  /// [ProgressStore.today] when the test was taken.
  final int day;

  /// Correct answers and questions asked, per band.
  final Map<int, int> correct;
  final Map<int, int> asked;

  /// True when the test ended before the last band because the learner
  /// knew almost none of the words in two bands in a row.
  final bool stoppedEarly;

  /// Share of the words in [band] the learner knows (0–1). Bands that were
  /// not reached count as unknown.
  double knownShare(int band) {
    final a = asked[band] ?? 0;
    return a == 0 ? 0 : (correct[band] ?? 0) / a;
  }

  /// Estimated number of word families known, rounded to the nearest 100.
  int get estimate {
    var total = 0.0;
    for (final b in asked.keys) {
      total += knownShare(b) * SizeTestBank.familiesPerBand;
    }
    return (total / 100).round() * 100;
  }

  /// The first band where the learner knows less than 80% of the words:
  /// the words to learn next come from here.
  int? get frontierBand {
    final bands = asked.keys.toList()..sort();
    for (final b in bands) {
      if (knownShare(b) < 0.8) return b;
    }
    return null;
  }

  Map<String, dynamic> toJson() => {
        'day': day,
        'correct': {for (final e in correct.entries) '${e.key}': e.value},
        'asked': {for (final e in asked.entries) '${e.key}': e.value},
        if (stoppedEarly) 'early': true,
      };

  static Map<int, int> _intMap(Object? raw) => {
        for (final e in (raw as Map<String, dynamic>? ?? const {}).entries)
          int.parse(e.key): e.value as int,
      };
}

/// Scores answers as they come in and decides when the test can stop.
class SizeTestScorer {
  SizeTestScorer(this.questions);

  final List<SizeTestQuestion> questions;
  final Map<int, int> correct = {};
  final Map<int, int> asked = {};
  final List<SizeTestQuestion> missed = [];
  int _index = 0;

  int get index => _index;
  bool get done => _index >= questions.length;
  SizeTestQuestion get current => questions[_index];

  /// Records an answer; [choice] is null for "I don't know".
  void answer(String? choice) {
    final q = current;
    final band = q.item.band;
    asked[band] = (asked[band] ?? 0) + 1;
    if (choice == q.item.answer) {
      correct[band] = (correct[band] ?? 0) + 1;
    } else {
      missed.add(q);
    }
    _index++;
    if (_index < questions.length &&
        questions[_index].item.band != band &&
        _twoWeakBandsInARow()) {
      _index = questions.length;
      stoppedEarly = true;
    }
  }

  bool stoppedEarly = false;

  /// Two finished bands in a row at or below 20% (about chance level):
  /// the later, rarer bands would only add guesses.
  bool _twoWeakBandsInARow() {
    final bands = asked.keys.toList()..sort();
    if (bands.length < 2) return false;
    bool weak(int b) => (correct[b] ?? 0) / asked[b]! <= 0.2;
    return weak(bands.last) && weak(bands[bands.length - 2]);
  }

  SizeTestResult result(int day) => SizeTestResult(
        day: day,
        correct: {for (final b in asked.keys) b: correct[b] ?? 0},
        asked: Map.of(asked),
        stoppedEarly: stoppedEarly,
      );
}
