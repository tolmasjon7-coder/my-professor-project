import 'package:english_with_me/widgets/emphasis.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

List<String> boldParts(List<InlineSpan> spans) => [
      for (final s in spans.cast<TextSpan>())
        if (s.style?.fontWeight == FontWeight.w700) s.text!,
    ];

void main() {
  test('quoted language and labels are bold, apostrophes are not', () {
    final spans = emphasisSpans(
        'Superlatives: use "the" with \'the highest\'; it\'s the countries\' rule.',
        label: true);
    expect(boldParts(spans), ['Superlatives:', '"the"', "'the highest'"]);
    expect(spans.map((s) => (s as TextSpan).text).join(),
        'Superlatives: use "the" with \'the highest\'; it\'s the countries\' rule.');
  });

  test('highlight words are bold as whole words only', () {
    final spans =
        emphasisSpans('An hour and the theory of a thing.', words: {'a', 'an', 'the'});
    expect(boldParts(spans), ['An', 'the', 'a']);
  });

  test('in explanations, highlight words are bold only in examples', () {
    expect(
        boldParts(emphasisSpans('Is the noun countable (a student, two students)?',
            words: {'a', 'the'}, inExamples: false)),
        ['a']);
    expect(
        boldParts(emphasisSpans(
            'Superlatives and ordinals: the highest, the first year, the same.',
            words: {'the'}, label: true, inExamples: false)),
        ['Superlatives and ordinals:', 'the', 'the', 'the']);
    expect(
        boldParts(emphasisSpans('Learners often add an unnecessary article.',
            words: {'an'}, inExamples: false)),
        isEmpty);
  });

  test('long text before a colon is not treated as a label', () {
    final spans = emphasisSpans(
        'This sentence is much too long to be a label at all: rest.',
        label: true);
    expect(boldParts(spans), isEmpty);
  });

  test('**markup** is shown bold without the stars', () {
    final spans = emphasisSpans('Use **in contrast to** here.');
    expect(boldParts(spans), ['in contrast to']);
  });
}
