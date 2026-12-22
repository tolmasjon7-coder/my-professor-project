import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'pronunciation_audio.dart' show Accent;

/// One way a word is said, with what it is said that way for: a part of
/// speech ("verb") or a meaning ("the metal"); empty when it is the only one.
class IpaVariant {
  const IpaVariant(this.label, this.ipa);
  final String label;
  final String ipa;
}

/// British and American IPA for every general-dictionary headword
/// (assets/dictionary/ipa.txt.gz, built by tool/dictionary/build_ipa.py from
/// the misaki lexicons and eSpeak NG). Loaded once, in the background.
class DictionaryIpa extends ChangeNotifier {
  DictionaryIpa._();
  static final instance = DictionaryIpa._();

  static const asset = 'assets/dictionary/ipa.txt.gz';
  static const _parts = {'noun', 'verb', 'adjective', 'adverb'};

  Map<String, (String, String)> _byWord = const {};
  Future<void>? _loading;
  bool get loaded => _byWord.isNotEmpty;

  Future<void> load([AssetBundle? bundle]) => _loading ??= () async {
        final bytes =
            (await (bundle ?? rootBundle).load(asset)).buffer.asUint8List();
        _byWord = await compute(_parse, bytes);
        notifyListeners();
      }();

  @visibleForTesting
  void loadText(String text) {
    _byWord = _index(text);
    notifyListeners();
  }

  static Map<String, (String, String)> _parse(Uint8List gz) =>
      _index(utf8.decode(const GZipDecoder().decodeBytes(gz)));

  static Map<String, (String, String)> _index(String text) {
    final out = <String, (String, String)>{};
    for (final line in const LineSplitter().convert(text)) {
      final p = line.split('\t');
      if (p.length == 3) out[p[0]] = (p[1], p[2]);
    }
    // Any other spelling with capitals finds the word too, but "bed" and
    // "BEd" keep their own pronunciations.
    for (final MapEntry(:key, :value) in out.entries.toList()) {
      out.putIfAbsent(key.toLowerCase(), () => value);
    }
    return out;
  }

  /// The pronunciations of [word] in [accent]. A variant marked "other" in
  /// the data is labelled with the parts of speech of [partsOfSpeech] that no
  /// other variant names.
  List<IpaVariant> of(String word, Accent accent,
      {Iterable<String> partsOfSpeech = const []}) {
    final pair =
        _byWord[word.trim()] ?? _byWord[word.trim().toLowerCase()];
    if (pair == null) return const [];
    final field = accent == Accent.uk ? pair.$1 : pair.$2;
    if (field.isEmpty) return const [];
    if (!field.contains('=')) return [IpaVariant('', field)];
    final items = [
      for (final part in field.split(';'))
        if (part.indexOf('=') case final i when i > 0)
          (part.substring(0, i), part.substring(i + 1)),
    ];
    final named = items.map((e) => e.$1).toSet();
    final pos = partsOfSpeech.toSet();
    final out = <IpaVariant>[];
    for (final (label, ipa) in items) {
      if (label == 'other') {
        final rest = pos.where((p) => !named.contains(p)).toList();
        out.add(IpaVariant(rest.join(', '), ipa));
      } else if (_parts.contains(label) && pos.isNotEmpty && !pos.contains(label)) {
        continue; // e.g. a verb pronunciation for a word listed only as a noun
      } else {
        out.add(IpaVariant(label, ipa));
      }
    }
    // a single remaining pronunciation needs no label
    if (out.length == 1) return [IpaVariant('', out.first.ipa)];
    return out;
  }
}
