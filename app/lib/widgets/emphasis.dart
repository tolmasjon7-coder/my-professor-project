import 'package:material_ui/material_ui.dart';

/// Turns plain lesson text into spans with the important parts in bold:
///
/// * `**text**` written in the content;
/// * quoted language, e.g. "the number of" or 'rose sharply' (quotes kept);
/// * with [label], a short heading before a colon at the start
///   ("Superlatives and ordinals: …");
/// * any of [words] as whole words (e.g. a, an, the in the Articles unit):
///   everywhere in an example sentence, but in explanations ([inExamples]
///   false) only inside brackets or in a list of examples after a colon, so
///   ordinary prose stays plain.
List<InlineSpan> emphasisSpans(
  String text, {
  Set<String> words = const {},
  bool label = false,
  bool inExamples = true,
}) {
  final bold = <(int, int)>[];
  void add(int s, int e) {
    if (e > s) bold.add((s, e));
  }

  if (label) {
    final m = RegExp('^([^:"“‘\'(]{2,48}):\\s').firstMatch(text);
    if (m != null && m.group(1)!.trim().split(RegExp(r'\s+')).length <= 6) {
      add(0, m.end - 1);
    }
  }
  for (final m in RegExp(r'\*\*(.+?)\*\*').allMatches(text)) {
    add(m.start, m.end);
  }
  for (final m in RegExp(r'"[^"\n]{1,80}"|“[^”\n]{1,80}”|‘[^’\n]{1,80}’')
      .allMatches(text)) {
    add(m.start, m.end);
  }
  // Single quotes: an opening quote not preceded by a letter and a closing
  // quote not followed by one, so apostrophes (don't, countries') are left.
  for (final m in RegExp(r"(?<![A-Za-z0-9])'(?=\S)([^'\n]{1,60}?)(?<=\S)'(?![A-Za-z0-9])")
      .allMatches(text)) {
    add(m.start, m.end);
  }
  if (words.isNotEmpty) {
    // Where highlight words may be bold.
    final zones = <(int, int)>[];
    if (inExamples) {
      zones.add((0, text.length));
    } else {
      for (final m in RegExp(r'\([^()]*\)').allMatches(text)) {
        zones.add((m.start, m.end));
      }
      final colon = text.indexOf(': ');
      if (colon >= 0 &&
          ','.allMatches(text.substring(colon)).length >= 2) {
        zones.add((colon, text.length));
      }
    }
    final alts = words.map(RegExp.escape).join('|');
    for (final m in RegExp('\\b($alts)\\b', caseSensitive: false)
        .allMatches(text)) {
      if (zones.any((z) => m.start >= z.$1 && m.end <= z.$2)) {
        add(m.start, m.end);
      }
    }
  }
  if (bold.isEmpty) return [TextSpan(text: text)];

  // Merge overlapping ranges, then build the spans.
  bold.sort((a, b) => a.$1.compareTo(b.$1));
  final merged = <(int, int)>[];
  for (final r in bold) {
    if (merged.isNotEmpty && r.$1 <= merged.last.$2) {
      final last = merged.removeLast();
      merged.add((last.$1, r.$2 > last.$2 ? r.$2 : last.$2));
    } else {
      merged.add(r);
    }
  }
  const strong = TextStyle(fontWeight: FontWeight.w700);
  final spans = <InlineSpan>[];
  var at = 0;
  for (final (s, e) in merged) {
    if (s > at) spans.add(TextSpan(text: text.substring(at, s)));
    var chunk = text.substring(s, e);
    if (chunk.startsWith('**') && chunk.endsWith('**') && chunk.length > 4) {
      chunk = chunk.substring(2, chunk.length - 2);
    }
    spans.add(TextSpan(text: chunk, style: strong));
    at = e;
  }
  if (at < text.length) spans.add(TextSpan(text: text.substring(at)));
  return spans;
}

/// An example sentence with only [headword] in bold, in any regular form
/// (murmur: murmured; carry on: carried on).
List<InlineSpan> headwordSpans(String text, String headword) {
  final word = RegExp(r"[\p{L}\p{N}]+", unicode: true);
  final parts = [
    for (final m in word.allMatches(headword.toLowerCase())) m.group(0)!
  ];
  final tokens = word.allMatches(text).toList();
  final bold = <RegExpMatch>[];
  if (parts.length == 1) {
    bold.addAll(tokens.where((t) => _isFormOf(t.group(0)!, parts.single)));
  } else if (parts.isNotEmpty) {
    // The parts in order, close together: "turned the offer down".
    for (var from = 0; from < tokens.length; from++) {
      final found = <RegExpMatch>[];
      for (var k = from;
          k < tokens.length && found.length < parts.length;
          k++) {
        if (found.isEmpty && k > from) break;
        if (found.isNotEmpty && tokens[k].start - found.last.end > 30) break;
        if (_isFormOf(tokens[k].group(0)!, parts[found.length])) {
          found.add(tokens[k]);
        }
      }
      if (found.length == parts.length) {
        bold.addAll(found);
        break;
      }
    }
  }
  const strong = TextStyle(fontWeight: FontWeight.w700);
  final spans = <InlineSpan>[];
  var at = 0;
  for (final m in bold) {
    if (m.start > at) spans.add(TextSpan(text: text.substring(at, m.start)));
    spans.add(TextSpan(text: m.group(0), style: strong));
    at = m.end;
  }
  if (at < text.length) spans.add(TextSpan(text: text.substring(at)));
  return spans;
}

bool _isFormOf(String token, String word) {
  final t = token.toLowerCase();
  if (t == word) return true;
  if (word.length < 3) return false;
  const endings = ['s', 'es', 'ed', 'ing', 'er', 'est'];
  bool ends(String stem, [List<String> e = endings]) =>
      t.startsWith(stem) && e.contains(t.substring(stem.length));
  final last = word[word.length - 1];
  final cut = word.substring(0, word.length - 1);
  return ends(word) ||
      (last == 'e' && ends(cut, const ['ed', 'ing', 'er', 'est'])) ||
      (last == 'y' && ends(cut, const ['ies', 'ied', 'ier', 'iest'])) ||
      ends('$word$last', const ['ed', 'ing', 'er', 'est']);
}

/// [Text] with [emphasisSpans] applied.
class EmphasisText extends StatelessWidget {
  const EmphasisText(
    this.text, {
    super.key,
    this.style,
    this.words = const {},
    this.label = false,
    this.selectable = false,
    this.inExamples = true,
  });

  final String text;
  final TextStyle? style;
  final Set<String> words;
  final bool label;
  final bool selectable;
  final bool inExamples;

  @override
  Widget build(BuildContext context) {
    final span = TextSpan(
      style: style,
      children: emphasisSpans(text,
          words: words, label: label, inExamples: inExamples),
    );
    return selectable ? SelectableText.rich(span) : Text.rich(span);
  }
}
