import 'dart:convert';

import 'package:flutter/services.dart';

import '../models/content.dart';
import 'content_repository.dart';

/// A CEFR level and where it comes from.
typedef LevelInfo = ({String level, String source});

/// CEFR levels (A1–C2) for any word or phrase.
///
/// Levels come from two open, research-based CEFR word lists
/// (assets/dictionary/cefr_list.tsv; see CEFR_LISTS_LICENSE.txt):
/// * the CEFR-J Wordlist 1.5 (A1–B2), Tono Laboratory, Tokyo University of
///   Foreign Studies;
/// * the Octanove Vocabulary Profile C1/C2 1.0, Octanove Labs (CC BY-SA 4.0).
///
/// A phrase is as hard as its hardest listed word ("derived"). Words in
/// neither list get an "estimate": judged one by one
/// (assets/dictionary/estimates.tsv) or from word frequency
/// (assets/dictionary/levels.txt).
class CefrLevels {
  CefrLevels(this._list, this._frequency, this._entries,
      [this._judged = const {}]);

  static const listAsset = 'assets/dictionary/cefr_list.tsv';
  static const judgedAsset = 'assets/dictionary/estimates.tsv';
  static const frequencyAsset = 'assets/dictionary/levels.txt';
  static const licenceAsset = 'assets/dictionary/CEFR_LISTS_LICENSE.txt';
  static const order = ['A1', 'A2', 'B1', 'B2', 'C1', 'C2'];

  /// Set once at start-up; null in tests that do not load it.
  static CefrLevels? instance;

  static Future<CefrLevels> load(ContentRepository content,
      [AssetBundle? bundle]) async {
    final b = bundle ?? rootBundle;
    return instance = CefrLevels.fromText(
      list: await b.loadString(listAsset),
      frequency: await b.loadString(frequencyAsset),
      judged: await b.loadString(judgedAsset),
      words: content.allWords,
    );
  }

  factory CefrLevels.fromText({
    required String list,
    String frequency = '',
    String judged = '',
    Iterable<Word> words = const [],
  }) {
    // word → easiest level over its parts of speech.
    final byWord = <String, LevelInfo>{};
    for (final line in const LineSplitter().convert(list)) {
      final f = line.split('\t');
      if (f.length < 4) continue;
      final cur = byWord[f[0]];
      if (cur == null || rank(f[2]) < rank(cur.level)) {
        byWord[f[0]] = (level: f[2], source: f[3]);
      }
    }
    Map<String, String> table(String text) => {
          for (final line in const LineSplitter().convert(text))
            if (line.indexOf('\t') case final tab when tab > 0)
              line.substring(0, tab): line.substring(tab + 1),
        };
    final entries = <String, LevelInfo>{
      for (final w in words)
        if (w.level != null)
          w.word.toLowerCase(): (
            level: w.level!,
            source: w.levelSource ?? 'estimate'
          ),
    };
    return CefrLevels(byWord, table(frequency), entries, table(judged));
  }

  final Map<String, LevelInfo> _list;
  final Map<String, String> _frequency;
  final Map<String, LevelInfo> _entries;
  final Map<String, String> _judged;

  /// "break down", "put off with": a verb phrase that ends in one of these is
  /// rarely as easy as its words.
  static final _phrasal = RegExp(r"^[a-z'-]+( [a-z'-]+)? "
      r'(up|down|out|off|on|in|over|away|back|through|along|around|round|'
      r'about|across|apart|aside|by|for|with|to|into|upon|at|against|from|of|'
      r'after|under|together|forward|ahead|behind)$');

  /// Function words and placeholders that do not make a phrase harder.
  static const _ignore = {
    'a', 'an', 'the', 'of', 'to', 'in', 'on', 'at', 'for', 'by', 'with',
    'from', 'and', 'or', 'but', 'as', 'be', 'is', 'are', 'was', 'were',
    'been', 'being', 'it', 'its', 'this', 'that', 'these', 'those', 'than',
    'somebody', 'something', 'someone', 'sb', 'sth', "somebody's",
    "something's", "one's", 'one', 'your', 'his', 'her', 'their', 'our',
    'my', 'about', 'into', 'over', 'up', 'out', 'not', 'no', 'do', 'does',
    'did', 'have', 'has', 'had', 'can', 'will', 'would', 'should', 'may',
    'might', 'must', 'more', 'most', 'very', 'so', 'such',
  };

  static int rank(String level) => order.indexOf(level);

  static String harder(String a, String b) => rank(a) >= rank(b) ? a : b;

  /// True for levels taken from a word list (not derived or estimated).
  static bool listed(String source) =>
      source == 'CEFR-J' || source == 'Octanove';

  static String describe(LevelInfo info) => switch (info.source) {
        'CEFR-J' => 'CEFR ${info.level} · CEFR-J Wordlist',
        'Octanove' => 'CEFR ${info.level} · Octanove C1/C2 list',
        'derived' => 'CEFR ${info.level} · level of the hardest word',
        _ => 'CEFR ${info.level} · estimate (not in the CEFR word lists)',
      };

  /// Simple English inflections, to find "rose" → "rise" is not needed, but
  /// "effects" → "effect", "reduced" → "reduce", "studies" → "study".
  static Iterable<String> _lemmas(String t) sync* {
    yield t;
    for (final (suf, rep) in const [
      ('ies', 'y'), ('es', ''), ('s', ''), ('ied', 'y'), ('ed', ''),
      ('ed', 'e'), ('ing', ''), ('ing', 'e'), ('er', ''), ('est', ''),
      ('ly', ''),
    ]) {
      if (t.endsWith(suf) && t.length - suf.length >= 3) {
        yield t.substring(0, t.length - suf.length) + rep;
      }
    }
    if (t.length > 5 && (t.endsWith('ed') || t.endsWith('ing'))) {
      final stem = t.substring(0, t.length - (t.endsWith('ed') ? 2 : 3));
      if (stem.length > 2 && stem[stem.length - 1] == stem[stem.length - 2]) {
        yield stem.substring(0, stem.length - 1);
      }
    }
  }

  LevelInfo? _listed(String t) {
    for (final l in _lemmas(t)) {
      final hit = _list[l];
      if (hit != null) return hit;
    }
    return null;
  }

  /// The app's own entry for [t] or one of its base forms, else the lists.
  LevelInfo? _known(String t) {
    for (final l in _lemmas(t)) {
      final hit = _entries[l] ?? _list[l];
      if (hit != null) return hit;
    }
    return null;
  }

  /// The level of one word (or a phrase, via [ofPhrase]).
  LevelInfo? ofWord(String word) {
    final w = word.trim().toLowerCase();
    if (w.isEmpty) return null;
    final own = _entries[w];
    if (own != null) return own;
    final list = _list[w];
    if (list != null) return list;
    final judged = _judged[w];
    if (judged != null) return (level: judged, source: 'estimate');
    if (RegExp(r"[\s\-/]").hasMatch(w)) {
      final info = ofPhrase(w);
      return info != null && rank(info.level) < 2 && _phrasal.hasMatch(w)
          ? (level: 'B1', source: 'estimate')
          : info;
    }
    final lemma = _listed(w);
    if (lemma != null) return lemma;
    return (level: _frequency[w] ?? 'C2', source: 'estimate');
  }

  /// A phrase is as hard as its hardest word, and never below [atLeast]
  /// (e.g. the level of the entry a collocation belongs to). The result is
  /// "derived" when every word is in the lists, otherwise an "estimate".
  LevelInfo? ofPhrase(String phrase, {String? atLeast}) {
    final own = _entries[phrase.trim().toLowerCase()];
    if (own != null && atLeast == null) return own;
    String? level = atLeast ?? own?.level;
    var allListed = true;
    for (final m in RegExp(r"[A-Za-z][A-Za-z']*").allMatches(phrase)) {
      final t = m.group(0)!.toLowerCase();
      if (_ignore.contains(t)) continue;
      final hit = _known(t);
      final String l;
      if (hit != null && listed(hit.source)) {
        l = hit.level;
      } else {
        allListed = false;
        l = hit?.level ?? _frequency[t] ?? (t.length > 2 ? 'C2' : 'A1');
      }
      level = level == null ? l : harder(level, l);
    }
    if (level == null) return null;
    return (level: level, source: allListed ? 'derived' : 'estimate');
  }
}
