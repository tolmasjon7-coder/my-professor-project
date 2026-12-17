import 'package:flutter/foundation.dart';

import '../models/content.dart';

/// Answers and time for one full Reading test that is in progress.
class TestSession extends ChangeNotifier {
  TestSession(this.test, {required this.block});

  final ReadingTest test;

  /// Course block (0–5) the test counts for.
  final int block;

  final Stopwatch stopwatch = Stopwatch();
  late final List<Map<int, String>> answers = [
    for (final _ in test.passages) <int, String>{},
  ];
  bool submitted = false;

  Duration get remaining => ReadingTest.timeLimit - stopwatch.elapsed;
  bool get timeUp => remaining <= Duration.zero;

  /// Number of the first question of passage [part] minus one.
  int offsetOf(int part) => test.passages
      .take(part)
      .fold(0, (n, p) => n + p.questions.length);

  int scoreOf(int part) {
    final qs = test.passages[part].questions;
    return [
      for (var i = 0; i < qs.length; i++)
        if (qs[i].isCorrect(answers[part][i])) 1,
    ].length;
  }

  int answeredOf(int part) =>
      answers[part].values.where((a) => a.trim().isNotEmpty).length;

  int get score =>
      [for (var i = 0; i < test.passages.length; i++) scoreOf(i)]
          .fold(0, (a, b) => a + b);

  int get answered =>
      [for (var i = 0; i < test.passages.length; i++) answeredOf(i)]
          .fold(0, (a, b) => a + b);

  int get total => test.questionCount;

  void start() {
    if (!stopwatch.isRunning && !submitted) stopwatch.start();
  }

  void submit() {
    if (submitted) return;
    submitted = true;
    stopwatch.stop();
    notifyListeners();
  }
}
