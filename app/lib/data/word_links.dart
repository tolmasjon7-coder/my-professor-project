import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'content_repository.dart';
import 'open_dictionary.dart';

/// Finds the entry that a word in running text belongs to, so that it can be
/// tapped: "earned" → earn, "leaves" → leaf, "scholarship's" → scholarship.
class WordLinks {
  WordLinks(this._content, this._dictionary, this._forms);

  /// Built by tool/dictionary/build_forms.py: form, tab, entry.
  static const formsAsset = 'assets/dictionary/forms.txt.gz';

  final ContentRepository _content;
  final OpenDictionary _dictionary;
  final Map<String, String> _forms;

  /// Null until [ensureLoaded] has finished; text is plain until then.
  static final ready = ValueNotifier<WordLinks?>(null);
  static bool _loading = false;

  /// Loads the general dictionary and the table of forms once.
  static Future<void> ensureLoaded(ContentRepository content,
      [AssetBundle? bundle]) async {
    if (_loading || ready.value != null) return;
    _loading = true;
    try {
      final b = bundle ?? rootBundle;
      final gz = (await b.load(formsAsset)).buffer.asUint8List();
      ready.value = WordLinks(
          content, await OpenDictionary.instance(), parseForms(gz));
    } finally {
      _loading = false;
    }
  }

  static Map<String, String> parseForms(Uint8List gz) => {
        for (final line in const LineSplitter()
            .convert(utf8.decode(const GZipDecoder().decodeBytes(gz))))
          if (line.split('\t') case [final form, final entry]) form: entry,
      };

  /// Dictionary shorthand, not words to look up.
  static const _shorthand = {'sb', 'sth', 'e.g', 'eg', "one's"};

  static final _word =
      RegExp(r"[\p{L}\p{M}]+(?:[-'’][\p{L}\p{M}]+)*", unicode: true);

  static final _abbreviation = RegExp(r'^(?!(?:OR|AN|IN)$)[A-Z]{2,6}$');

  /// The headword to open for a word or phrase, or null when there is none.
  String? entryFor(String text) {
    // An abbreviation is not the common word: AIDS, LED, US, WHO.
    final caps = text.trim().replaceFirst(RegExp("['’]s\$"), '');
    if (_abbreviation.hasMatch(caps) && _headword(caps) == caps) {
      return caps;
    }
    var t = text.trim().toLowerCase().replaceAll('’', "'");
    if (t.endsWith("'s")) t = t.substring(0, t.length - 2);
    if (t.endsWith("'")) t = t.substring(0, t.length - 1);
    if (_shorthand.contains(t)) return null;
    // The article and the pronoun, not "Option A" or "Figure i".
    if (t.length < 2) {
      return text == 'a' || text == 'I' ? _headword(text) : null;
    }
    final own = _content.lookupWord(t);
    if (own != null) return own.word;
    final base = _forms[t];
    if (base != null) {
      final hit = _content.lookupWord(base)?.word ?? _headword(base);
      if (hit != null) return hit;
    }
    final plain = t.replaceAllMapped(
        RegExp('[àâäáçéèêëíîïñóôöúûü]'), (m) => _plain[m.group(0)]!);
    return _headword(t) ??
        _regular(t) ??
        (plain == t ? null : entryFor(plain));
  }

  /// The general dictionary writes café as "cafe".
  static const _plain = {
    'à': 'a', 'â': 'a', 'ä': 'a', 'á': 'a', 'ç': 'c', 'é': 'e', 'è': 'e',
    'ê': 'e', 'ë': 'e', 'í': 'i', 'î': 'i', 'ï': 'i', 'ñ': 'n', 'ó': 'o',
    'ô': 'o', 'ö': 'o', 'ú': 'u', 'û': 'u', 'ü': 'u',
  };

  /// The general dictionary's entry for a headword.
  OpenEntry? general(String headword) => _dictionary.lookup(headword);

  String? _headword(String t) =>
      _dictionary.contains(t) ? _dictionary.headword(t) : null;

  /// Regular endings, for words that are not in the table of forms.
  String? _regular(String t) {
    for (final (ending, rest) in const [
      ('ies', 'y'), ('es', 'e'), ('es', ''), ('s', ''), ('ied', 'y'),
      ('ed', 'e'), ('ed', ''), ('ing', 'e'), ('ing', ''),
    ]) {
      if (!t.endsWith(ending) || t.length - ending.length < 3) continue;
      final b = t.substring(0, t.length - ending.length) + rest;
      final hit = _content.lookupWord(b)?.word ?? _headword(b);
      if (hit != null) return hit;
    }
    return null;
  }

  /// Cuts [text] into pieces; a piece with an entry can be tapped. A
  /// hyphenated word without an entry of its own is cut at its hyphens
  /// ("low-income" → low, income).
  List<({String text, String? entry})> split(String text) {
    final out = <({String text, String? entry})>[];
    var at = 0;
    void add(int start, int end, String? entry) {
      if (end <= start) return;
      final piece = text.substring(start, end);
      if (entry == null && out.isNotEmpty && out.last.entry == null) {
        out.last = (text: out.last.text + piece, entry: null);
      } else {
        out.add((text: piece, entry: entry));
      }
    }

    for (final m in _word.allMatches(text)) {
      add(at, m.start, null);
      final w = m.group(0)!;
      final entry = entryFor(w);
      if (entry == null && w.contains('-')) {
        var from = m.start;
        for (final part in w.split('-')) {
          add(from, from + part.length, entryFor(part));
          from += part.length;
          if (from < m.end) add(from, from + 1, null);
          from++;
        }
      } else {
        add(m.start, m.end, entry);
      }
      at = m.end;
    }
    add(at, text.length, null);
    return out;
  }
}
