import 'dart:math';

import '../models/content.dart';

/// A quiz question generated from a vocabulary word.
class QuizItem {
  QuizItem(this.word, this.item);

  final Word word;
  final ExerciseItem item;
}

/// Builds varied memorisation drills from vocabulary entries:
/// meaning → word, Uzbek → word, collocation gap, example-sentence gap and
/// spelling (typed).
class QuizGenerator {
  QuizGenerator(this.pool, {Random? random}) : _rnd = random ?? Random();

  /// Words used for distractors (normally the whole stage).
  final List<Word> pool;
  final Random _rnd;

  static const blank = '______';

  /// Replaces the word (or an inflected form of it) in [text] with a blank.
  /// Returns null if the word cannot be found.
  static String? blankOut(String word, String text) {
    final parts = word.toLowerCase().split(RegExp(r'\s+'));
    final stems = parts.map((p) {
      if (p.length > 5) return p.substring(0, p.length - 2);
      if (p.length > 3) return p.substring(0, p.length - 1);
      return p;
    }).toList();
    final pattern = RegExp(
      r'\b' + stems.map(RegExp.escape).join(r"[\w'-]*\W+") + r"[\w'-]*",
      caseSensitive: false,
    );
    final m = pattern.firstMatch(text);
    if (m == null) return null;
    return text.replaceRange(m.start, m.end, blank);
  }

  /// Four options: [target] plus three distractors of the same part of
  /// speech where possible. With [sameTopic], distractors come from the
  /// target's own topic first, so the feedback compares close words. Only
  /// used where a definition singles out the answer; in gap questions a
  /// related word might also fit.
  List<String> _options(Word target, {bool sameTopic = false}) {
    final others = pool
        .where((w) =>
            w.word.toLowerCase() != target.word.toLowerCase() &&
            !target.synonyms
                .any((s) => s.toLowerCase() == w.word.toLowerCase()))
        .toList()
      ..shuffle(_rnd);
    int rank(Word w) =>
        (w.pos == target.pos ? 0 : 2) +
        (sameTopic && w.topicId == target.topicId ? 0 : 1);
    others.sort((a, b) => rank(a).compareTo(rank(b)));
    final options = <String>{target.word};
    for (final w in others) {
      if (options.length == 4) break;
      options.add(w.word);
    }
    return options.toList()..shuffle(_rnd);
  }

  QuizItem _make(Word w, int kind) {
    final explanation =
        '${w.word} (${w.pos}): ${w.definition}.\n'
        'Collocations: ${w.collocations.join(' · ')}';
    switch (kind) {
      case 0:
        final gap = blankOut(w.word, w.example);
        if (gap != null) {
          return QuizItem(
            w,
            ExerciseItem(
              prompt: 'Complete the sentence (the form may change):\n$gap',
              options: _options(w),
              answer: w.word,
              accept: [w.word],
              explanation: '“${w.example}”\n$explanation',
            ),
          );
        }
        return _make(w, 2);
      case 1:
        final col = w.collocations
            .map((c) => blankOut(w.word, c))
            .whereType<String>()
            .toList();
        if (col.isNotEmpty) {
          return QuizItem(
            w,
            ExerciseItem(
              prompt: 'Which word completes this collocation?\n'
                  '${col[_rnd.nextInt(col.length)]}',
              options: _options(w),
              answer: w.word,
              accept: [w.word],
              explanation: explanation,
            ),
          );
        }
        return _make(w, 2);
      case 2:
        return QuizItem(
          w,
          ExerciseItem(
            prompt: 'Which word means:\n“${w.definition}”?',
            options: _options(w, sameTopic: true),
            answer: w.word,
            accept: [w.word],
            explanation: explanation,
          ),
        );
      case 3:
        return QuizItem(
          w,
          ExerciseItem(
            prompt: w.synonyms.isEmpty
                ? 'Which word means:\n“${w.definition}”?'
                : 'Which word is closest in meaning to “${w.synonyms.join('” / “')}”?',
            options: _options(w, sameTopic: true),
            answer: w.word,
            accept: [w.word],
            explanation: explanation,
          ),
        );
      default:
        return QuizItem(
          w,
          ExerciseItem(
            prompt: 'Type the word (${w.pos}):\n“${w.definition}”\n'
                'First letter: ${w.word[0]} · '
                '${w.word.contains(' ') ? '${w.word.split(' ').length} words' : '${w.word.length} letters'}',
            options: const [],
            answer: w.word,
            accept: [w.word],
            explanation: explanation,
          ),
        );
    }
  }

  /// Builds a quiz of up to [count] items from [words], mixing all drill
  /// types. Words listed first in [words] (e.g. words due for review) are
  /// preferred.
  List<QuizItem> build(List<Word> words, {int count = 12}) {
    final selected = words.take(count).toList();
    return [
      for (var i = 0; i < selected.length; i++) _make(selected[i], i % 5),
    ]..shuffle(_rnd);
  }
}
