import 'package:english_with_me/data/mistake_reasons.dart';
import 'package:english_with_me/data/progress_store.dart';
import 'package:english_with_me/data/quiz_generator.dart';
import 'package:english_with_me/models/content.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('rewrite items', () {
    final item = ExerciseItem.fromJson({
      'kind': 'rewrite',
      'prompt': 'Rewrite more academically: Lots of people think cars are bad.',
      'answer': 'A considerable proportion of the population regards cars '
          'as detrimental.',
      'mustUse': [
        ['a considerable proportion', 'a significant proportion'],
        ['detrimental', 'harmful'],
      ],
      'explanation': 'Precise quantifier + formal adjective.',
    });

    test('is a rewrite with no options', () {
      expect(item.isRewrite, isTrue);
      expect(item.options, isEmpty);
    });

    test('is correct only when every group is used', () {
      expect(
          item.isCorrect('A significant proportion of people find cars '
              'harmful.'),
          isTrue);
      expect(item.isCorrect('A significant proportion of people like cars.'),
          isFalse);
      expect(item.usedPhrases('Cars are DETRIMENTAL, says a considerable '
          'proportion of drivers.'), ['a considerable proportion', 'detrimental']);
    });

    test('matches whole words only', () {
      expect(item.usedPhrases('Unharmful things'), [null, null]);
    });
  });

  test('typed quiz answers accept both spellings', () {
    expect(QuizGenerator.spellings('normalize'), contains('normalise'));
    expect(QuizGenerator.spellings('hemorrhage'), contains('haemorrhage'));
    expect(QuizGenerator.spellings('analyse'), contains('analyze'));
  });

  group('progress', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('mistake reasons are counted and kept', () async {
      final p = await ProgressStore.load();
      await p.setMistakeReason('p1#0', MistakeReason.paraphrase, 'Headings');
      await p.setMistakeReason('p1#1', MistakeReason.paraphrase, 'T/F/NG');
      await p.setMistakeReason('p1#2', MistakeReason.falseNotGiven, 'T/F/NG');
      // Changing your mind replaces the earlier reason.
      await p.setMistakeReason('p1#0', MistakeReason.time, 'Headings');

      final again = await ProgressStore.load();
      expect(again.mistakeReason('p1#2'), MistakeReason.falseNotGiven);
      expect(again.mistakeReasonCounts().length, 3);
      expect(again.mistakeTypeCounts().first, ('T/F/NG', 2));
    });

    test('size-test words are saved once as study cards', () async {
      final p = await ProgressStore.load();
      final w = (
        word: 'squander',
        pos: 'verb',
        meaning: 'to waste money or a chance',
        sentence: 'He squandered his savings on gambling.',
      );
      expect(await p.addMyWords([w, w]), 1);
      expect(await p.addMyWords([w]), 0);
      final again = await ProgressStore.load();
      expect(again.myWords.single.word, 'squander');
      expect(again.myWords.single.key, 'my-words/squander');
    });
  });
}
