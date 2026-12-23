import '../models/content.dart';

/// Finds a headword, in any of its inflected forms, inside running text.
class WordForms {
  WordForms(String word, {String? forms}) {
    final all = listed(word, forms)
      ..sort((a, b) => b.length.compareTo(a.length));
    _strict = RegExp(all.map(_strictSource).join('|'),
        caseSensitive: false, unicode: true);
    _loose = RegExp(all.map(_looseSource).join('|'),
        caseSensitive: false, unicode: true);
  }

  static final _cache = <String, WordForms>{};
  static WordForms of(Word w) =>
      _cache.putIfAbsent(w.key, () => WordForms(w.word, forms: w.forms));

  late final RegExp _strict;
  late final RegExp _loose;

  /// Every place in [text] with a form of the word. Regular and listed forms
  /// are looked for first; only when there are none is anything with the same
  /// stem accepted ("rise" must not find "risk" next to "rises").
  List<RegExpMatch> allIn(String text) {
    final hits = _strict.allMatches(text).toList();
    return hits.isNotEmpty ? hits : _loose.allMatches(text).toList();
  }

  /// Whether a regular or listed form is in [text].
  bool exact(String text) => _strict.hasMatch(text);

  /// The headword and its listed forms, e.g. "fall", "fell", "fallen".
  static List<String> listed(String word, String? forms) => [
        word,
        for (final part in (forms ?? '').split(RegExp('[,;]')))
          if (part
                  .replaceFirst(RegExp(r'^[^:]*:'), '') // "plural: criteria"
                  .replaceAll(RegExp(r'\(.*?\)'), '')
                  .trim()
              case final f when f.isNotEmpty && f.split(' ').length <= 6)
            f,
      ];

  static List<String> _parts(String word) =>
      word.trim().split(RegExp(r'[\s-]+')).where((p) => p.isNotEmpty).toList();

  static const _start = r'(?<![\p{L}\p{N}])';
  static const _end = r'(?![\p{L}\p{N}])';

  static String _strictSource(String word) =>
      '$_start${_parts(word).map(_inflected).join(r'[\s-]+')}$_end';

  static String _inflected(String p) {
    final alternatives = <String>{};
    for (final v in {
      p,
      p.replaceAll(RegExp('(?<=.{2})is(?=(e|ation|ing|ed)\$)'), 'iz'),
      p.replaceAll(RegExp('(?<=.{2})iz(?=(e|ation|ing|ed)\$)'), 'is'),
    }) {
      final w = RegExp.escape(v);
      final cut = RegExp.escape(v.substring(0, v.length - 1));
      final last = v[v.length - 1].toLowerCase();
      alternatives.add('$w(?:s|es|ed|ing|er|est)?');
      if (last == 'e') alternatives.add('$cut(?:ed|ing|er|est)');
      if (last == 'y') alternatives.add('$cut(?:ies|ied|ier|iest)');
      if (v.length > 2 && RegExp('[bcdfghjklmnpqrstvz]').hasMatch(last)) {
        alternatives.add('$w${RegExp.escape(last)}(?:ed|ing|er|est)');
      }
    }
    return '(?:${alternatives.join('|')})';
  }

  static String _looseSource(String word) {
    String stem(String p) {
      if (p.length > 6) return p.substring(0, p.length - 2);
      if (p.length > 4 && (p.endsWith('e') || p.endsWith('y'))) {
        return p.substring(0, p.length - 1);
      }
      return p;
    }

    return _start +
        _parts(word)
            .map((p) => '${RegExp.escape(stem(p))}\\p{L}*')
            .join(r'[\s-]+');
  }
}
