import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// One meaning of a word in the open dictionary.
class OpenSense {
  const OpenSense({
    required this.pos,
    required this.definition,
    this.examples = const [],
    this.synonyms = const [],
    this.antonyms = const [],
  });

  final String pos;
  final String definition;
  final List<String> examples;
  final List<String> synonyms;
  final List<String> antonyms;
}

class OpenEntry {
  const OpenEntry(this.headword, this.senses);

  final String headword;
  final List<OpenSense> senses;

  /// All synonyms, most common meaning first, without repeats.
  List<String> get synonyms => {
        for (final s in senses) ...s.synonyms,
      }.toList();
}

/// A general English dictionary and thesaurus built from Princeton WordNet
/// 3.0 (free licence; see assets/dictionary/WORDNET_LICENSE.txt): about
/// 114,000 words and phrases with definitions, examples, synonyms and
/// antonyms. Loaded on first use.
class OpenDictionary {
  OpenDictionary._(this._lines, this._keys);

  static const asset = 'assets/dictionary/wordnet.txt.gz';
  static const licenceAsset = 'assets/dictionary/WORDNET_LICENSE.txt';
  static const sourceName = 'WordNet 3.0, Princeton University';

  /// lowercase headword → the rest of its line.
  final Map<String, String> _lines;

  /// Sorted lowercase headwords, for prefix search.
  final List<String> _keys;

  int get length => _keys.length;

  static Future<OpenDictionary>? _loading;

  /// Loads the dictionary once; later calls return the same instance.
  static Future<OpenDictionary> instance([AssetBundle? bundle]) =>
      _loading ??= _load(bundle ?? rootBundle);

  static Future<OpenDictionary> _load(AssetBundle bundle) async {
    final bytes = (await bundle.load(asset)).buffer.asUint8List();
    final (lines, keys) = await compute(_parse, bytes);
    return OpenDictionary._(lines, keys);
  }

  /// For tests: builds a dictionary from the compressed asset's bytes.
  factory OpenDictionary.fromGzip(Uint8List gz) {
    final (lines, keys) = _parse(gz);
    return OpenDictionary._(lines, keys);
  }

  /// For tests: builds a dictionary from the uncompressed text.
  factory OpenDictionary.fromText(String text) {
    final (lines, keys) = _index(text);
    return OpenDictionary._(lines, keys);
  }

  static (Map<String, String>, List<String>) _parse(Uint8List gz) =>
      _index(utf8.decode(const GZipDecoder().decodeBytes(gz)));

  static (Map<String, String>, List<String>) _index(String text) {
    final lines = <String, String>{};
    for (final line in const LineSplitter().convert(text)) {
      final tab = line.indexOf('\t');
      if (tab <= 0) continue;
      lines[line.substring(0, tab).toLowerCase()] = line;
    }
    final keys = lines.keys.toList()..sort();
    return (lines, keys);
  }

  OpenEntry? lookup(String word) {
    final line = _lines[word.trim().toLowerCase()];
    if (line == null) return null;
    final parts = line.split('\t');
    List<String> list(String s) =>
        s.isEmpty ? const [] : s.split('~').where((x) => x.isNotEmpty).toList();
    return OpenEntry(parts.first, [
      for (final p in parts.skip(1))
        if (p.split('|') case [final pos, final def, final ex, final syn, final ant])
          OpenSense(
            pos: pos,
            definition: def,
            examples: list(ex),
            synonyms: list(syn),
            antonyms: list(ant),
          ),
    ]);
  }

  bool contains(String word) => _lines.containsKey(word.trim().toLowerCase());

  /// [word] as the dictionary writes it (olympic games → Olympic Games).
  String? headword(String word) =>
      _lines[word.trim().toLowerCase()]?.split('\t').first;

  /// Headwords starting with [query] (case ignored), shortest first.
  List<String> startingWith(String query, {int limit = 40}) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return const [];
    var lo = 0, hi = _keys.length;
    while (lo < hi) {
      final mid = (lo + hi) >> 1;
      if (_keys[mid].compareTo(q) < 0) {
        lo = mid + 1;
      } else {
        hi = mid;
      }
    }
    final out = <String>[];
    for (var i = lo; i < _keys.length && _keys[i].startsWith(q); i++) {
      out.add(_keys[i]);
      if (out.length >= limit * 3) break;
    }
    out.sort((a, b) => a.length != b.length
        ? a.length.compareTo(b.length)
        : a.compareTo(b));
    return [
      for (final k in out.take(limit)) _lines[k]!.split('\t').first,
    ];
  }
}
