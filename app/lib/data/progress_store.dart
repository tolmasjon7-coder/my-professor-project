import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/content.dart';
import 'mistake_reasons.dart';
import 'size_test.dart';

/// How well a flashcard was recalled.
enum ReviewGrade {
  again('Again'),
  hard('Hard'),
  good('Good'),
  easy('Easy');

  const ReviewGrade(this.label);
  final String label;
}

/// One full Reading test taken in the course.
class TestAttempt {
  const TestAttempt({
    required this.testId,
    required this.block,
    required this.score,
    required this.total,
    required this.day,
  });

  factory TestAttempt.fromJson(Map<String, dynamic> j) => TestAttempt(
        testId: j['test'] as String,
        block: j['block'] as int,
        score: j['score'] as int,
        total: j['total'] as int,
        day: j['day'] as int,
      );

  final String testId;

  /// Course block (0–5) the test counted for.
  final int block;
  final int score;
  final int total;

  /// [ProgressStore.today] when the test was taken.
  final int day;

  /// Score scaled to the 40-question test.
  int get outOf40 => total == 0 ? 0 : (score * 40 / total).round();

  double get band => academicReadingBand(outOf40);

  Map<String, dynamic> toJson() =>
      {'test': testId, 'block': block, 'score': score, 'total': total, 'day': day};
}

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
    _xp = _decodeMap(_prefs.getString('xp'));
    _mistakes = (_prefs.getStringList('mistakes') ?? const []).toSet();
    _starred = (_prefs.getStringList('starred') ?? const []).toSet();
    _courseFlags = (_prefs.getStringList('courseFlags') ?? const []).toSet();
    _gatesPassed = {
      for (final g in _prefs.getStringList('gatesPassed') ?? const <String>[])
        int.parse(g),
    };
    _reasons = _decodeMap(_prefs.getString('mistakeReasons'));
    final myRaw = _prefs.getString('myWords');
    _myWords = myRaw == null
        ? []
        : [
            for (final m in jsonDecode(myRaw) as List)
              Map<String, dynamic>.from(m as Map)
          ];
    final sizeRaw = _prefs.getString('sizeTests');
    _sizeTests = sizeRaw == null
        ? []
        : [
            for (final r in jsonDecode(sizeRaw) as List)
              SizeTestResult.fromJson(r as Map<String, dynamic>),
          ];
    final raw = _prefs.getString('testAttempts');
    _testAttempts = raw == null
        ? []
        : [
            for (final a in jsonDecode(raw) as List)
              TestAttempt.fromJson(Map<String, dynamic>.from(a as Map)),
          ];
  }

  /// Days until the next review for each box.
  static const intervals = [1, 3, 7, 16, 35, 70];
  static const maxBox = 5;

  final SharedPreferences _prefs;
  late Stage _stage;
  late Map<String, dynamic> _srs;
  late Map<String, dynamic> _reading;
  late Map<String, dynamic> _exercises;
  late Set<String> _lessonsDone;
  late Map<String, dynamic> _activity;
  late Map<String, dynamic> _xp;
  late Set<String> _mistakes;
  late Set<String> _starred;
  late Set<String> _courseFlags;
  late Set<int> _gatesPassed;
  late List<TestAttempt> _testAttempts;

  // XP rewards.
  static const xpCorrect = 10;
  static const xpReviewKnown = 5;
  static const xpReviewAgain = 2;
  static const xpReadingCorrect = 5;
  static const xpPassageBonus = 20;
  static const xpLesson = 30;
  static const xpTestBonus = 50;
  static const xpGate = 200;
  static const xpSizeTest = 50;

  static Future<ProgressStore> load() async =>
      ProgressStore._(await SharedPreferences.getInstance());

  static Map<String, dynamic> _decodeMap(String? raw) =>
      raw == null ? {} : Map<String, dynamic>.from(jsonDecode(raw) as Map);

  static int today() => dayNumber(DateTime.now());

  /// Days since 1 January 2020 on the learner's calendar. Counted in UTC so
  /// that a change to summer time does not move midnight.
  static int dayNumber(DateTime local) =>
      DateTime.utc(local.year, local.month, local.day)
          .difference(DateTime.utc(2020))
          .inDays;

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

  /// Flashcard review with a simple yes/no answer.
  Future<void> review(Word w, {required bool known}) =>
      grade(w, known ? ReviewGrade.good : ReviewGrade.again);

  /// The box a word moves to for each grade.
  int boxAfter(Word w, ReviewGrade g) {
    final current = boxOf(w);
    return switch (g) {
      ReviewGrade.again => 0,
      ReviewGrade.hard => current < 0 ? 0 : current,
      ReviewGrade.good => (current + 1).clamp(0, maxBox),
      ReviewGrade.easy => (current + 2).clamp(0, maxBox),
    };
  }

  /// Days until the next review for each grade (shown on the buttons).
  int daysAfter(Word w, ReviewGrade g) => switch (g) {
        ReviewGrade.again => 0,
        ReviewGrade.hard => (intervals[boxAfter(w, g)] ~/ 2).clamp(1, 99),
        _ => intervals[boxAfter(w, g)],
      };

  /// Flashcard review graded Again / Hard / Good / Easy.
  Future<void> grade(Word w, ReviewGrade g, {bool awardXp = true}) async {
    _srs[w.key] = {'box': boxAfter(w, g), 'due': today() + daysAfter(w, g)};
    await _prefs.setString('srs', jsonEncode(_srs));
    if (awardXp) {
      await _addXp(g == ReviewGrade.again ? xpReviewAgain : xpReviewKnown);
    }
    await _markActive();
    notifyListeners();
  }

  /// Human-readable spaced-repetition status of a word.
  String statusOf(Word w) {
    final entry = _srs[w.key];
    if (entry == null) return 'New word';
    final box = entry['box'] as int;
    final days = (entry['due'] as int) - today();
    final level = box >= 3 ? 'Mastered' : 'Learning';
    if (days <= 0) return '$level · due today';
    return '$level · next review in ${days == 1 ? '1 day' : '$days days'}';
  }

  // ---- Starred words --------------------------------------------------------

  bool isStarred(Word w) => _starred.contains(w.key);

  Set<String> get starredKeys => Set.unmodifiable(_starred);

  Future<void> toggleStar(Word w) async {
    if (!_starred.remove(w.key)) _starred.add(w.key);
    await _prefs.setStringList('starred', _starred.toList());
    notifyListeners();
  }

  // ---- XP, levels and daily goal --------------------------------------------

  int xpOn(int day) => (_xp['$day'] as int?) ?? 0;
  int get xpToday => xpOn(today());
  int get totalXp => _prefs.getInt('totalXp') ?? 0;

  /// XP for the last [days] days, oldest first, ending today.
  List<int> recentXp([int days = 7]) {
    final t = today();
    return [for (var d = t - days + 1; d <= t; d++) xpOn(d)];
  }

  static const goalOptions = [30, 50, 100, 150];
  int get dailyGoal => _prefs.getInt('dailyGoal') ?? 50;

  Future<void> setDailyGoal(int goal) async {
    await _prefs.setInt('dailyGoal', goal);
    notifyListeners();
  }

  /// Level n needs n × 100 XP to complete: 100, 200, 300 ...
  static ({int level, int into, int need}) levelFor(int xp) {
    var level = 1;
    var rest = xp;
    while (rest >= level * 100) {
      rest -= level * 100;
      level++;
    }
    return (level: level, into: rest, need: level * 100);
  }

  ({int level, int into, int need}) get level => levelFor(totalXp);

  Future<void> _addXp(int n) async {
    if (n <= 0) return;
    final t = today();
    _xp['$t'] = xpOn(t) + n;
    _xp.removeWhere((k, _) => (int.tryParse(k) ?? 0) < t - 60);
    await _prefs.setString('xp', jsonEncode(_xp));
    await _prefs.setInt('totalXp', totalXp + n);
  }

  // ---- Mistake notebook (Writing exercises) --------------------------------

  static String mistakeKey(String exerciseId, int index) =>
      '$exerciseId#$index';

  Set<String> get mistakeKeys => Set.unmodifiable(_mistakes);

  /// Records one answer in a Writing exercise: gives XP for a right answer
  /// and keeps wrong answers in the mistake notebook until answered right.
  Future<void> recordExerciseAnswer(String exerciseId, int index,
      {required bool correct}) async {
    final key = mistakeKey(exerciseId, index);
    final changed = correct ? _mistakes.remove(key) : _mistakes.add(key);
    if (changed) await _prefs.setStringList('mistakes', _mistakes.toList());
    if (correct) await _addXp(xpCorrect);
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
    await _addXp(score * xpReadingCorrect + xpPassageBonus);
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
    await _addXp(xpLesson);
    await _markActive();
    notifyListeners();
  }

  int? exerciseBest(String id) => _exercises[id]?['best'] as int?;

  int? exerciseTotal(String id) => _exercises[id]?['total'] as int?;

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
    if (correct) {
      await _prefs.setInt('quizCorrect', quizCorrect + 1);
      await _addXp(xpCorrect);
    }
    if (!correct || isDue(w)) {
      await grade(w, correct ? ReviewGrade.good : ReviewGrade.again,
          awardXp: false);
    } else {
      await _markActive();
      notifyListeners();
    }
  }

  // ---- Course: tests, gates and day steps -----------------------------------

  List<TestAttempt> get testAttempts => List.unmodifiable(_testAttempts);

  List<TestAttempt> testAttemptsInBlock(int block) =>
      [for (final a in _testAttempts) if (a.block == block) a];

  Future<void> saveTestAttempt(
      String testId, int block, int score, int total) async {
    _testAttempts.add(TestAttempt(
        testId: testId, block: block, score: score, total: total, day: today()));
    await _prefs.setString(
        'testAttempts', jsonEncode([for (final a in _testAttempts) a.toJson()]));
    await _addXp(score * xpReadingCorrect + xpTestBonus);
    await _markActive();
    notifyListeners();
  }

  bool gatePassed(int block) => _gatesPassed.contains(block);

  Future<void> passGate(int block) async {
    if (!_gatesPassed.add(block)) return;
    await _prefs.setStringList(
        'gatesPassed', [for (final g in _gatesPassed) '$g']);
    await _addXp(xpGate);
    notifyListeners();
  }

  // ---- Reading mistake analysis ---------------------------------------------

  /// `passageId#question` → `reason|question type label`.
  late Map<String, dynamic> _reasons;

  MistakeReason? mistakeReason(String questionKey) {
    final v = _reasons[questionKey] as String?;
    if (v == null) return null;
    final name = v.split('|').first;
    for (final r in MistakeReason.values) {
      if (r.name == name) return r;
    }
    return null;
  }

  Future<void> setMistakeReason(
      String questionKey, MistakeReason reason, String questionType) async {
    _reasons[questionKey] = '${reason.name}|$questionType';
    await _prefs.setString('mistakeReasons', jsonEncode(_reasons));
    notifyListeners();
  }

  /// How often each reason was chosen, most frequent first.
  List<(MistakeReason, int)> mistakeReasonCounts() {
    final counts = <MistakeReason, int>{};
    for (final key in _reasons.keys) {
      final r = mistakeReason(key);
      if (r != null) counts[r] = (counts[r] ?? 0) + 1;
    }
    return [for (final e in counts.entries) (e.key, e.value)]
      ..sort((a, b) => b.$2.compareTo(a.$2));
  }

  /// Question types with the most tagged mistakes, most frequent first.
  List<(String, int)> mistakeTypeCounts() {
    final counts = <String, int>{};
    for (final v in _reasons.values) {
      final parts = (v as String).split('|');
      if (parts.length > 1) counts[parts[1]] = (counts[parts[1]] ?? 0) + 1;
    }
    return [for (final e in counts.entries) (e.key, e.value)]
      ..sort((a, b) => b.$2.compareTo(a.$2));
  }

  // ---- Words saved from the size test --------------------------------------

  static const myWordsTopic = 'my-words';
  late List<Map<String, dynamic>> _myWords;

  bool hasMyWord(String word) =>
      _myWords.any((m) => m['word'] == word);

  /// Saves words (with their meaning and test sentence) to study with
  /// flashcards. Returns how many were new.
  Future<int> addMyWords(
      Iterable<({String word, String pos, String meaning, String sentence})>
          words) async {
    var added = 0;
    for (final w in words) {
      if (hasMyWord(w.word)) continue;
      _myWords.add({
        'word': w.word,
        'pos': w.pos,
        'meaning': w.meaning,
        'sentence': w.sentence,
      });
      added++;
    }
    if (added > 0) {
      await _prefs.setString('myWords', jsonEncode(_myWords));
      notifyListeners();
    }
    return added;
  }

  Future<void> removeMyWord(String word) async {
    _myWords.removeWhere((m) => m['word'] == word);
    await _prefs.setString('myWords', jsonEncode(_myWords));
    notifyListeners();
  }

  /// The saved words as study cards, oldest first.
  List<Word> get myWords => [
        for (final m in _myWords)
          Word(
            word: m['word'] as String,
            pos: m['pos'] as String,
            stage: 3,
            definition: m['meaning'] as String,
            uz: '',
            collocations: const [],
            example: m['sentence'] as String,
            synonyms: const [],
            topicId: myWordsTopic,
          ),
      ];

  // ---- Vocabulary size test -------------------------------------------------

  late List<SizeTestResult> _sizeTests;

  /// Finished vocabulary size tests, oldest first.
  List<SizeTestResult> get sizeTests => List.unmodifiable(_sizeTests);

  SizeTestResult? get lastSizeTest =>
      _sizeTests.isEmpty ? null : _sizeTests.last;

  Future<void> saveSizeTest(SizeTestResult result) async {
    _sizeTests.add(result);
    await _prefs.setString(
        'sizeTests', jsonEncode([for (final r in _sizeTests) r.toJson()]));
    await _addXp(xpSizeTest);
    await _markActive();
    notifyListeners();
  }

  bool hasCourseFlag(String key) => _courseFlags.contains(key);

  Future<void> setCourseFlag(String key) async {
    if (!_courseFlags.add(key)) return;
    await _prefs.setStringList('courseFlags', _courseFlags.toList());
    notifyListeners();
  }
}
