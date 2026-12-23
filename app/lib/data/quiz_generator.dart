import 'dart:math';

import '../models/content.dart';
import 'word_forms.dart';

/// A quiz question generated from a vocabulary word.
class QuizItem {
  QuizItem(this.word, this.item);

  final Word word;
  final ExerciseItem item;
}

/// Builds varied memorisation drills from vocabulary entries:
/// meaning → word, collocation gap, example-sentence gap and
/// spelling (typed).
class QuizGenerator {
  QuizGenerator(this.pool, {Random? random}) : _rnd = random ?? Random();

  /// Words used for distractors (normally the whole stage).
  final List<Word> pool;
  final Random _rnd;

  static const blank = '______';

  /// The word plus its British/American spelling variants (-ise/-ize,
  /// -yse/-yze, -elled/-eled…), so either spelling counts.
  static List<String> spellings(String word) {
    final out = {word};
    for (final (a, b) in const [
      ('ize', 'ise'), ('ization', 'isation'), ('yze', 'yse'),
      ('emorrh', 'aemorrh'), ('eled', 'elled'), ('eling', 'elling'),
    ]) {
      for (final v in List.of(out)) {
        if (v.contains(a)) out.add(v.replaceAll(a, b));
        if (v.contains(b)) out.add(v.replaceAll(b, a));
      }
    }
    return out.toList();
  }

  /// Replaces every form of the word in [text] with a blank. Returns null if
  /// the word cannot be found. With [exact], related words do not count
  /// ("persistent" for persist).
  static String? blankOut(String word, String text,
      {String? forms, bool exact = false}) {
    final find = WordForms(word, forms: forms);
    if (exact && !find.exact(text)) return null;
    final hits = find.allIn(text);
    if (hits.isEmpty) return null;
    var out = text;
    for (final m in hits.reversed) {
      out = out.replaceRange(m.start, m.end, blank);
    }
    return out;
  }

  /// Whether [a] and [b] are too close in meaning to be options of the same
  /// question: both could be right.
  static bool tooClose(Word a, Word b) {
    final wa = a.word.toLowerCase(), wb = b.word.toLowerCase();
    if (wa == wb) return true;
    final sa = {for (final s in a.synonyms) s.toLowerCase()};
    final sb = {for (final s in b.synonyms) s.toLowerCase()};
    return sa.contains(wb) ||
        sb.contains(wa) ||
        sa.intersection(sb).isNotEmpty ||
        a.definition.toLowerCase() == b.definition.toLowerCase();
  }

  /// Four options: [target] plus three distractors of the same part of
  /// speech where possible. With [sameTopic], distractors come from the
  /// target's own topic first, so the feedback compares related words.
  List<String> _options(Word target, {bool sameTopic = false}) {
    final others = pool.where((w) => !tooClose(target, w)).toList()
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

  /// The definition as a clue, without giving the word away.
  static String _clue(Word w) =>
      blankOut(w.word, w.definition, forms: w.forms, exact: true) ??
      w.definition;

  QuizItem _make(Word w, int kind) {
    final explanation = '${w.word} (${w.pos}): ${w.definition}.'
        '${w.collocations.isEmpty ? '' : '\nCollocations: ${w.collocations.join(' · ')}'}';
    switch (kind) {
      case 0:
        final gap = blankOut(w.word, w.example, forms: w.forms);
        if (gap != null) {
          return QuizItem(
            w,
            ExerciseItem(
              prompt: 'Complete the sentence (the form may change):\n$gap\n'
                  'Meaning: “${_clue(w)}”',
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
            .map((c) => blankOut(w.word, c, forms: w.forms, exact: true))
            .whereType<String>()
            .toList();
        if (col.isNotEmpty) {
          return QuizItem(
            w,
            ExerciseItem(
              prompt: 'Which word completes this collocation?\n'
                  '${col[_rnd.nextInt(col.length)]}\n'
                  'Meaning: “${_clue(w)}”',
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
            prompt: 'Which word means:\n“${_clue(w)}”?',
            options: _options(w, sameTopic: true),
            answer: w.word,
            accept: [w.word],
            explanation: explanation,
          ),
        );
      case 3:
        final hints = [
          for (final s in w.synonyms)
            if (blankOut(w.word, s, forms: w.forms) == null) s,
        ];
        return QuizItem(
          w,
          ExerciseItem(
            prompt: hints.isEmpty
                ? 'Which word means:\n“${_clue(w)}”?'
                : 'Which word is closest in meaning to “${hints.join('” / “')}”?',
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
            prompt: 'Type the word (${w.pos}):\n“${_clue(w)}”\n'
                'First letter: ${w.word[0]} · '
                '${w.word.contains(' ') ? '${w.word.split(' ').length} words' : '${w.word.length} letters'}',
            options: const [],
            answer: w.word,
            accept: spellings(w.word),
            explanation: explanation,
          ),
        );
    }
  }

  /// "Which meaning is used here?" for a word with several meanings: an
  /// example of one meaning, with the word's meanings as options.
  QuizItem? _meaningInContext(Word w) {
    if (w.senses.isEmpty) return null;
    final meanings = <(String, String)>[
      (w.definition, w.example),
      for (final s in w.senses)
        if (s.examples.isNotEmpty) (s.definition, s.examples.first),
    ];
    if (meanings.length < 2) return null;
    final pick = meanings[_rnd.nextInt(meanings.length)];
    // The right meaning first, so that a word with five or more meanings
    // never loses it.
    final rest = [for (final m in meanings) if (m.$1 != pick.$1) m.$1]
      ..shuffle(_rnd);
    final options = {pick.$1, ...rest}.take(4).toList();
    // With only two meanings, add one from another word to make three.
    if (options.length < 3) {
      final other = (pool.where((o) => o.word != w.word && o.pos == w.pos)
              .toList()
            ..shuffle(_rnd))
          .firstOrNull;
      if (other != null) options.add(other.definition);
    }
    options.shuffle(_rnd);
    return QuizItem(
      w,
      ExerciseItem(
        prompt: 'Which meaning of “${w.word}” is used here?\n“${pick.$2}”',
        options: options,
        answer: pick.$1,
        accept: [pick.$1],
        explanation: '“${w.word}” has ${meanings.length} meanings:\n'
            '${[for (var i = 0; i < meanings.length; i++) '${i + 1}. ${meanings[i].$1}'].join('\n')}',
      ),
    );
  }

  /// Builds a quiz of up to [count] items from [words], mixing all drill
  /// types. Words listed first in [words] (e.g. words due for review) are
  /// preferred.
  List<QuizItem> build(List<Word> words, {int count = 12}) {
    final selected = words.take(count).toList();
    return [
      for (var i = 0; i < selected.length; i++)
        // Words with several meanings get a meaning-in-context question in
        // place of a definition drill.
        (i % 5 == 2 || i % 5 == 3 ? _meaningInContext(selected[i]) : null) ??
            _make(selected[i], i % 5),
    ]..shuffle(_rnd);
  }
}
