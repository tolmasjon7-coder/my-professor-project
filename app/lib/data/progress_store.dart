import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/content.dart';

/// A saved Writing attempt.
class Draft {
  Draft({
    required this.promptId,
    required this.text,
    required this.words,
    required this.savedAt,
    required this.minutes,
  });

  factory Draft.fromJson(Map<String, dynamic> j) => Draft(
        promptId: j['promptId'] as String,
        text: j['text'] as String,
        words: j['words'] as int,
        savedAt: DateTime.parse(j['savedAt'] as String),
        minutes: (j['minutes'] as int?) ?? 0,
      );

  final String promptId;
  final String text;
  final int words;
  final DateTime savedAt;
  final int minutes;

  Map<String, dynamic> toJson() => {
        'promptId': promptId,
        'text': text,
        'words': words,
        'savedAt': savedAt.toIso8601String(),
        'minutes': minutes,
      };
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
    final rawDrafts = _prefs.getString('drafts');
    _drafts = rawDrafts == null
        ? []
        : (jsonDecode(rawDrafts) as List)
            .map((d) => Draft.fromJson(d as Map<String, dynamic>))
            .toList();
  }

  static const intervals = [0, 1, 3, 7, 16, 35];
  static const maxBox = 5;

  final SharedPreferences _prefs;
  late Stage _stage;
  late Map<String, dynamic> _srs;
  late Map<String, dynamic> _reading;
  late List<Draft> _drafts;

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

  Future<void> _markActive() async {
    final t = today();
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

  // ---- Writing ------------------------------------------------------------

  List<Draft> get drafts => List.unmodifiable(_drafts);

  List<Draft> draftsFor(String promptId) =>
      _drafts.where((d) => d.promptId == promptId).toList();

  String? workInProgress(String promptId) =>
      _prefs.getString('wip_$promptId');

  Future<void> saveWorkInProgress(String promptId, String text) =>
      _prefs.setString('wip_$promptId', text);

  Future<void> saveDraft(Draft d) async {
    _drafts.insert(0, d);
    await _prefs.setString(
        'drafts', jsonEncode(_drafts.map((d) => d.toJson()).toList()));
    await _prefs.remove('wip_${d.promptId}');
    await _markActive();
    notifyListeners();
  }
}
