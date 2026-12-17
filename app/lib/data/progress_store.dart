import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/content.dart';

/// Keeps all learner progress on the device (works offline).
///
/// Vocabulary uses a Leitner-style spaced-repetition system: a word moves up
/// one box when the learner knows it and back to box 0 when they forget it.
/// Each box has a longer review interval.
class ProgressStore extends ChangeNotifier {
  ProgressStore._(this._prefs) {
    _stage = Stage.fromNumber(_prefs.getInt('stage') ?? 1);
    _srs = _decodeMap(_prefs.getString('srs'));
    _reading = _decodeMap(_prefs.getString('reading'));
    _exercises = _decodeMap(_prefs.getString('exercises'));
    _lessonsDone = (_prefs.getStringList('lessonsDone') ?? const []).toSet();
    _activity = _decodeMap(_prefs.getString('activity'));
  }

  static const intervals = [0, 1, 3, 7, 16, 35];
  static const maxBox = 5;

  final SharedPreferences _prefs;
  late Stage _stage;
  late Map<String, dynamic> _srs;
  late Map<String, dynamic> _reading;
  late Map<String, dynamic> _exercises;
  late Set<String> _lessonsDone;
  late Map<String, dynamic> _activity;

  static Future<ProgressStore> load() async =>
      ProgressStore._(await SharedPreferences.getInstance());

  static Map<String, dynamic> _decodeMap(String? raw) =>
      raw == null ? {} : Map<String, dynamic>.from(jsonDecode(raw) as Map);

  static int today() =>
      DateTime.now().difference(DateTime(2020)).inDays;

  // ---- Stage --------------------------------------------------------------

  Stage get stage => _stage;

  Future<void> setStage(Stage s) async {
    _stage = s;
    await _prefs.setInt('stage', s.number);
    notifyListeners();
  }

  // ---- Activity streak ----------------------------------------------------

  int get streak {
    final last = _prefs.getInt('lastActiveDay');
    if (last == null) return 0;
    if (today() - last > 1) return 0;
    return _prefs.getInt('streak') ?? 0;
  }

  /// Number of practice actions (answers, reviews, lessons) on day [day].
  int activityOn(int day) => (_activity['$day'] as int?) ?? 0;

  /// Activity for the last [days] days, oldest first, ending today.
  List<int> recentActivity([int days = 7]) {
    final t = today();
    return [for (var d = t - days + 1; d <= t; d++) activityOn(d)];
  }

  Future<void> _markActive() async {
    final t = today();
    _activity['$t'] = activityOn(t) + 1;
    _activity.removeWhere((k, _) => (int.tryParse(k) ?? 0) < t - 60);
    await _prefs.setString('activity', jsonEncode(_activity));
    final last = _prefs.getInt('lastActiveDay');
    if (last == t) return;
    final current = (last != null && t - last == 1)
        ? (_prefs.getInt('streak') ?? 0) + 1
        : 1;
    await _prefs.setInt('streak', current);
    await _prefs.setInt('lastActiveDay', t);
  }

  // ---- Vocabulary (spaced repetition) -------------------------------------

  int boxOf(Word w) => (_srs[w.key]?['box'] as int?) ?? -1;

  bool isNew(Word w) => !_srs.containsKey(w.key);

  bool isDue(Word w) {
    final entry = _srs[w.key];
    if (entry == null) return true;
    return (entry['due'] as int) <= today();
  }

  /// Words that are due today: new words first, then by lowest box.
  List<Word> dueWords(List<Word> words) {
    final due = words.where(isDue).toList()
      ..sort((a, b) => boxOf(a).compareTo(boxOf(b)));
    return due;
  }

  int masteredCount(List<Word> words) =>
      words.where((w) => boxOf(w) >= 3).length;

  Future<void> review(Word w, {required bool known}) async {
    final current = boxOf(w);
    final box = known ? (current + 1).clamp(0, maxBox) : 0;
    _srs[w.key] = {'box': box, 'due': today() + intervals[box]};
    await _prefs.setString('srs', jsonEncode(_srs));
    await _markActive();
    notifyListeners();
  }

  // ---- Reading ------------------------------------------------------------

  int? bestScore(String passageId) =>
      _reading[passageId]?['best'] as int?;

  Future<void> saveReadingScore(String passageId, int score, int total) async {
    final prev = bestScore(passageId) ?? -1;
    if (score > prev) {
      _reading[passageId] = {'best': score, 'total': total};
      await _prefs.setString('reading', jsonEncode(_reading));
    }
    await _markActive();
    notifyListeners();
  }

  // ---- Writing lessons and exercises -------------------------------------

  bool lessonDone(String id) => _lessonsDone.contains(id);

  int lessonsDoneCount(Iterable<String> ids) =>
      ids.where(_lessonsDone.contains).length;

  Future<void> markLessonDone(String id) async {
    if (!_lessonsDone.add(id)) return;
    await _prefs.setStringList('lessonsDone', _lessonsDone.toList());
    await _markActive();
    notifyListeners();
  }

  int? exerciseBest(String id) => _exercises[id]?['best'] as int?;

  Future<void> saveExerciseScore(String id, int score, int total) async {
    final prev = exerciseBest(id) ?? -1;
    if (score > prev) {
      _exercises[id] = {'best': score, 'total': total};
      await _prefs.setString('exercises', jsonEncode(_exercises));
    }
    await _markActive();
    notifyListeners();
  }

  // ---- Vocabulary quizzes -------------------------------------------------

  int get quizAnswered => _prefs.getInt('quizAnswered') ?? 0;
  int get quizCorrect => _prefs.getInt('quizCorrect') ?? 0;

  /// Records a quiz answer. A wrong answer sends the word back to box 0;
  /// a right answer on a due word counts as a successful review.
  Future<void> recordQuizAnswer(Word w, {required bool correct}) async {
    await _prefs.setInt('quizAnswered', quizAnswered + 1);
    if (correct) await _prefs.setInt('quizCorrect', quizCorrect + 1);
    if (!correct || isDue(w)) {
      await review(w, known: correct);
    } else {
      await _markActive();
      notifyListeners();
    }
  }
}
