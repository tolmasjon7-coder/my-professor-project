import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../data/progress_store.dart';
import '../data/size_test.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/fx.dart';
import '../zoom.dart';

/// Opens the vocabulary size test.
Future<void> openSizeTest(BuildContext context) => Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const SizeTestScreen()),
    );

/// Shows a saved result without taking the test again.
Future<void> openSizeTestResult(BuildContext context, SizeTestResult result) =>
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => Scaffold(
        appBar: AppBar(
          title: const Text('Vocabulary size'),
          actions: const [ZoomButton(), SizedBox(width: 8)],
        ),
        body: PageBody(
          maxWidth: 760,
          children: [SizeTestResultView(result: result)],
        ),
      ),
    ));

String _thousands(int n) {
  final s = '$n';
  return s.length <= 3
      ? s
      : '${s.substring(0, s.length - 3)},${s.substring(s.length - 3)}';
}

String bandRange(int band) =>
    '${_thousands((band - 1) * 1000 + 1)}–${_thousands(band * 1000)}';

class SizeTestScreen extends StatefulWidget {
  const SizeTestScreen({super.key, this.random});

  /// For tests: makes the question order predictable.
  final Random? random;

  @override
  State<SizeTestScreen> createState() => _SizeTestScreenState();
}

class _SizeTestScreenState extends State<SizeTestScreen> {
  SizeTestBank? _bank;
  Object? _error;
  SizeTestScorer? _scorer;
  SizeTestResult? _result;

  @override
  void initState() {
    super.initState();
    SizeTestBank.load().then(
      (b) => mounted ? setState(() => _bank = b) : null,
      onError: (Object e) => mounted ? setState(() => _error = e) : null,
    );
  }

  void _start() => setState(() {
        _scorer = SizeTestScorer(_bank!.build(widget.random));
        _result = null;
      });

  Future<void> _answer(String? choice) async {
    final scorer = _scorer!;
    setState(() => scorer.answer(choice));
    if (scorer.done) {
      final progress = AppScope.of(context).progress;
      final result = scorer.result(ProgressStore.today());
      setState(() => _result = result);
      await progress.saveSizeTest(result);
    }
  }

  Future<void> _close() async {
    final scorer = _scorer;
    final midTest = scorer != null && !scorer.done && scorer.index > 0;
    if (!midTest) {
      Navigator.of(context).pop();
      return;
    }
    final quit = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Stop the test?'),
        content: const Text(
            'Your answers so far will not be saved. You can start again later.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Keep going'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Stop'),
          ),
        ],
      ),
    );
    if (quit == true && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final scorer = _scorer;
    final inTest = scorer != null && _result == null;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: 'Close',
            icon: const Icon(Icons.close_rounded),
            onPressed: _close,
          ),
          title: Text(inTest
              ? 'Question ${scorer.index + 1} of ${scorer.questions.length}'
              : 'Vocabulary size test'),
          actions: const [ZoomButton(), SizedBox(width: 8)],
          bottom: inTest
              ? PreferredSize(
                  preferredSize: const Size.fromHeight(4),
                  child: LinearProgressIndicator(
                    value: scorer.index / scorer.questions.length,
                    minHeight: 4,
                  ),
                )
              : null,
        ),
        body: _body(),
      ),
    );
  }

  Widget _body() {
    if (_error != null) {
      return const Center(child: Text('The test could not be loaded.'));
    }
    final bank = _bank;
    if (bank == null) return const Center(child: CircularProgressIndicator());
    final result = _result;
    if (result != null) {
      return PageBody(maxWidth: 760, children: [
        SizeTestResultView(
          result: result,
          missed: _scorer!.missed,
          xp: ProgressStore.xpSizeTest,
        ),
        const SizedBox(height: 12),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 10,
          runSpacing: 10,
          children: [
            FilledButton.icon(
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(Icons.check_rounded),
              label: const Text('Done'),
            ),
            OutlinedButton.icon(
              onPressed: _start,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Take it again'),
            ),
          ],
        ),
      ]);
    }
    final scorer = _scorer;
    if (scorer == null) return _Intro(bank: bank, onStart: _start);
    return _QuestionView(
      key: ValueKey(scorer.index),
      question: scorer.current,
      onAnswer: _answer,
    );
  }
}

class _Intro extends StatelessWidget {
  const _Intro({required this.bank, required this.onStart});

  final SizeTestBank bank;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final minutes = (bank.questionCount * 8 / 60).round();
    return PageBody(maxWidth: 760, children: [
      Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          gradient: AppColors.heroGradient,
          borderRadius: BorderRadius.circular(30),
          boxShadow: softShadow(context),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const IconBubble(
              icon: Icons.straighten_rounded,
              color: AppColors.ink,
              background: Colors.white70,
            ),
            const SizedBox(height: 14),
            Text('How many English words do you know?',
                style: theme.textTheme.headlineSmall
                    ?.copyWith(color: AppColors.ink)),
            const SizedBox(height: 8),
            Text(
              'This test estimates how many word families you know, from the '
              'most common words to rare academic ones. It takes about '
              '$minutes minutes.',
              style: theme.textTheme.bodyLarge
                  ?.copyWith(color: AppColors.inkSoft),
            ),
            const SizedBox(height: 14),
            Wrap(spacing: 8, runSpacing: 8, children: [
              Tag('${bank.questionCount} questions'),
              Tag('${bank.bandNumbers.length} frequency levels'),
              Tag('≈ $minutes min'),
            ]),
          ],
        ),
      ),
      AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('How it works', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            const Bullets([
              'Each question shows one word in a short sentence. Choose its '
                  'meaning.',
              'The words start very common and get rarer: every 10 questions '
                  'stand for the next 1,000 word families.',
              'Don\'t guess. If you don\'t know a word, tap "I don\'t know". '
                  'Guessing makes the estimate too high.',
              'If you know almost none of the words in two levels in a row, '
                  'the test ends early.',
            ]),
          ],
        ),
      ),
      AppCard(
        color: AppColors.cardSunken,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Why it matters for IELTS Reading',
                style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            Text(
              'To read a text with full understanding you need to know about '
              '98% of its words. For newspapers, magazines and academic '
              'texts like IELTS passages, that takes about 8,000–9,000 word '
              'families. 95% coverage, enough for the main ideas, takes about '
              '4,000–5,000 (Nation, 2006).',
              style: theme.textTheme.bodyMedium,
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      Center(
        child: FilledButton.icon(
          onPressed: onStart,
          icon: const Icon(Icons.play_arrow_rounded),
          label: const Text('Start the test'),
        ),
      ),
    ]);
  }
}

class _QuestionView extends StatelessWidget {
  const _QuestionView({
    super.key,
    required this.question,
    required this.onAnswer,
  });

  final SizeTestQuestion question;
  final ValueChanged<String?> onAnswer;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final item = question.item;
    return PageBody(maxWidth: 720, children: [
      const SizedBox(height: 8),
      AppCard(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Tag(item.pos),
            const SizedBox(height: 14),
            Text(item.word,
                style: theme.textTheme.displaySmall
                    ?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 10),
            _Sentence(sentence: item.sentence, word: item.word),
          ],
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 14, 4, 8),
        child: Text('What does “${item.word}” mean here?',
            style: theme.textTheme.titleSmall),
      ),
      for (final (i, option) in question.options.indexed)
        _OptionButton(
          letter: String.fromCharCode(65 + i),
          text: option,
          onTap: () => onAnswer(option),
        ),
      const SizedBox(height: 6),
      Center(
        child: TextButton.icon(
          onPressed: () => onAnswer(null),
          icon: const Icon(Icons.help_outline_rounded),
          label: const Text('I don\'t know'),
        ),
      ),
    ]);
  }
}

class _Sentence extends StatelessWidget {
  const _Sentence({required this.sentence, required this.word});

  final String sentence;
  final String word;

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context).textTheme.titleMedium?.copyWith(
          fontStyle: FontStyle.italic,
          fontWeight: FontWeight.w400,
        );
    final stem = word.length > 4 ? word.substring(0, word.length - 2) : word;
    final match = RegExp('\\b${RegExp.escape(stem)}\\w*', caseSensitive: false)
        .firstMatch(sentence);
    if (match == null) return Text(sentence, style: base);
    return Text.rich(TextSpan(style: base, children: [
      TextSpan(text: sentence.substring(0, match.start)),
      TextSpan(
        text: match.group(0),
        style: const TextStyle(
            fontWeight: FontWeight.w800, color: AppColors.accentInk),
      ),
      TextSpan(text: sentence.substring(match.end)),
    ]));
  }
}

class _OptionButton extends StatelessWidget {
  const _OptionButton({
    required this.letter,
    required this.text,
    required this.onTap,
  });

  final String letter;
  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      onTap: onTap,
      radius: 18,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      margin: const EdgeInsets.symmetric(vertical: 5),
      child: Row(children: [
        Container(
          width: 30,
          height: 30,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            color: AppColors.accentSoft,
            shape: BoxShape.circle,
          ),
          child: Text(letter,
              style: theme.textTheme.labelLarge?.copyWith(
                  color: AppColors.accentInk, fontWeight: FontWeight.w800)),
        ),
        const SizedBox(width: 14),
        Expanded(child: Text(text, style: theme.textTheme.bodyLarge)),
      ]),
    );
  }
}

/// The estimate, what it means for reading, and the per-level breakdown.
class SizeTestResultView extends StatelessWidget {
  const SizeTestResultView({
    super.key,
    required this.result,
    this.missed = const [],
    this.xp,
  });

  final SizeTestResult result;
  final List<SizeTestQuestion> missed;
  final int? xp;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final estimate = result.estimate;
    final gap = max(0, familiesFor98 - estimate);
    final frontier = result.frontierBand;
    final bands = result.asked.keys.toList()..sort();
    final String message;
    if (estimate >= familiesFor98) {
      message = 'You know enough words to read IELTS passages with full '
          'understanding. Keep them fresh and work on speed and question '
          'types.';
    } else if (estimate >= familiesFor95) {
      message = 'You can follow the main ideas of IELTS passages, but some '
          'words in every paragraph are still unknown. About '
          '${_thousands(gap)} more word families take you to the 98% needed '
          'for Band 8–9 reading.';
    } else {
      message = 'Unknown words will slow you down in IELTS passages. About '
          '${_thousands(max(0, familiesFor95 - estimate))} more word families '
          'take you to 95% coverage, and ${_thousands(gap)} to the 98% needed '
          'for Band 8–9.';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            gradient: AppColors.heroGradient,
            borderRadius: BorderRadius.circular(30),
            boxShadow: softShadow(context),
          ),
          child: Column(children: [
            ScoreRing(
              value: estimate / familiesFor98,
              size: 150,
              color: AppColors.ink,
              trackColor: Colors.white.withValues(alpha: 0.5),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text('≈ ${_thousands(estimate)}',
                    style: theme.textTheme.headlineMedium?.copyWith(
                        color: AppColors.ink, fontWeight: FontWeight.w800)),
                Text('word families',
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: AppColors.inkSoft)),
              ]),
            ),
            const SizedBox(height: 16),
            Text('Your vocabulary size',
                style: theme.textTheme.headlineSmall
                    ?.copyWith(color: AppColors.ink)),
            const SizedBox(height: 6),
            Text(message,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium
                    ?.copyWith(color: AppColors.inkSoft)),
            if (xp != null) ...[
              const SizedBox(height: 14),
              XpBadge(xp!),
            ],
          ]),
        ),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Reading coverage', style: theme.textTheme.titleMedium),
              const SizedBox(height: 14),
              _CoverageScale(estimate: estimate),
              if (frontier != null) ...[
                const SizedBox(height: 14),
                Text(
                  'Learn next: words from the ${bandRange(frontier)} level. '
                  'This is the first level where you know less than 80% of '
                  'the words.'
                  '${frontier >= 7 && frontier <= 10 ? ' The Words page has '
                      'a set of "Advanced words 7,000–10,000" for exactly '
                      'this level.' : ''}',
                  style: theme.textTheme.bodyMedium,
                ),
              ],
            ],
          ),
        ),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Known words by frequency level',
                  style: theme.textTheme.titleMedium),
              const SizedBox(height: 4),
              for (final b in bands)
                _BandBar(
                  label: 'Words ${bandRange(b)}',
                  share: result.knownShare(b),
                  detail: '${result.correct[b] ?? 0}/${result.asked[b]}',
                ),
              if (result.stoppedEarly)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    'The test ended early: the rarer levels were not asked and '
                    'count as unknown.',
                    style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant),
                  ),
                ),
            ],
          ),
        ),
        if (missed.isNotEmpty)
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Words you missed', style: theme.textTheme.titleMedium),
                const SizedBox(height: 4),
                Text('Their meanings, from the most common word up.',
                    style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant)),
                const SizedBox(height: 8),
                for (final q in missed)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Text.rich(TextSpan(children: [
                      TextSpan(
                          text: q.item.word,
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                      TextSpan(
                          text: '  ${q.item.pos} · ',
                          style: TextStyle(
                              color: theme.colorScheme.onSurfaceVariant)),
                      TextSpan(text: q.item.answer),
                    ])),
                  ),
                const SizedBox(height: 10),
                _AddMissedButton(missed: missed),
              ],
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 10, 6, 4),
          child: Text(
            'This is an estimate from a sample of words, so it can be off by '
            'a few hundred. It measures recognising a meaning, not using a '
            'word in writing. Take the test again in a month to see your '
            'growth.',
            style: theme.textTheme.bodySmall
                ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
        ),
      ],
    );
  }
}

/// Saves the missed words to the "From your size test" flashcard deck.
class _AddMissedButton extends StatelessWidget {
  const _AddMissedButton({required this.missed});

  final List<SizeTestQuestion> missed;

  @override
  Widget build(BuildContext context) {
    final progress = AppScope.of(context).progress;
    return ListenableBuilder(
      listenable: progress,
      builder: (context, _) {
        final left =
            missed.where((q) => !progress.hasMyWord(q.item.word)).length;
        if (left == 0) {
          return const Row(
            children: [
              Icon(Icons.check_circle_rounded,
                  color: AppColors.success, size: 20),
              SizedBox(width: 8),
              Expanded(
                child: Text('Added to "From your size test" on the Words '
                    'page. Review them with flashcards.'),
              ),
            ],
          );
        }
        return FilledButton.icon(
          onPressed: () async {
            final n = await progress.addMyWords([
              for (final q in missed)
                (
                  word: q.item.word,
                  pos: q.item.pos,
                  meaning: q.item.answer,
                  sentence: q.item.sentence,
                ),
            ]);
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                  content: Text('${plural(n, 'word')} added to your '
                      'flashcards')));
            }
          },
          icon: const Icon(Icons.library_add_rounded),
          label: Text('Add ${plural(left, 'word')} to my flashcards'),
        );
      },
    );
  }
}

class _BandBar extends StatelessWidget {
  const _BandBar({
    required this.label,
    required this.share,
    required this.detail,
  });

  final String label;
  final double share;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = share >= 0.8
        ? AppColors.success
        : share >= 0.5
            ? AppColors.accent
            : AppColors.error;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(child: Text(label, style: theme.textTheme.bodyMedium)),
            Text('${(share * 100).round()}%  ·  $detail',
                style: theme.textTheme.labelLarge
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          ]),
          const SizedBox(height: 6),
          LinearProgressIndicator(
            value: share,
            color: color,
            backgroundColor: color.withValues(alpha: 0.15),
          ),
        ],
      ),
    );
  }
}

/// A 0–12,000 scale with the learner's estimate and the 95% / 98% marks.
class _CoverageScale extends StatelessWidget {
  const _CoverageScale({required this.estimate});

  final int estimate;
  static const _max = 12000;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final small = theme.textTheme.labelSmall
        ?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    return LayoutBuilder(builder: (context, c) {
      final w = c.maxWidth;
      double x(int v) => w * min(v, _max) / _max;
      Widget mark(int v, String label) => Positioned(
            left: (x(v) - 50).clamp(0, w - 100),
            width: 100,
            top: 34,
            child: Text(label, textAlign: TextAlign.center, style: small),
          );
      return SizedBox(
        height: 70,
        child: Stack(clipBehavior: Clip.none, children: [
          Positioned(
            left: 0,
            right: 0,
            top: 14,
            height: 12,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: AppColors.line,
                borderRadius: BorderRadius.circular(6),
              ),
            ),
          ),
          Positioned(
            left: 0,
            top: 14,
            height: 12,
            width: x(estimate),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: AppColors.accent,
                borderRadius: BorderRadius.circular(6),
              ),
            ),
          ),
          for (final v in [familiesFor95, familiesFor98])
            Positioned(
              left: x(v) - 1,
              top: 8,
              width: 2,
              height: 24,
              child: const ColoredBox(color: AppColors.ink),
            ),
          mark(familiesFor95, '95% · ${_thousands(familiesFor95)}'),
          mark(familiesFor98, '98% · ${_thousands(familiesFor98)}'),
          Positioned(
            left: (x(estimate) - 40).clamp(0, w - 80),
            width: 80,
            top: -8,
            child: Text('You',
                textAlign: TextAlign.center,
                style: theme.textTheme.labelMedium?.copyWith(
                    color: AppColors.accentInk, fontWeight: FontWeight.w800)),
          ),
        ]),
      );
    });
  }
}

/// Entry card: invites the learner to take the test or shows the last result.
class SizeTestCard extends StatelessWidget {
  const SizeTestCard({super.key});

  @override
  Widget build(BuildContext context) {
    final progress = AppScope.of(context).progress;
    final theme = Theme.of(context);
    final last = progress.lastSizeTest;
    final tests = progress.sizeTests;
    final previous = tests.length > 1 ? tests[tests.length - 2] : null;
    final change = previous == null ? null : last!.estimate - previous.estimate;
    return AppCard(
      onTap: last == null
          ? () => openSizeTest(context)
          : () => openSizeTestResult(context, last),
      child: Row(children: [
        const IconBubble(
          icon: Icons.straighten_rounded,
          color: AppColors.ink,
          background: AppColors.lilac,
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Vocabulary size', style: theme.textTheme.titleMedium),
              const SizedBox(height: 2),
              Text(
                last == null
                    ? 'How many word families do you know? Band 9 reading '
                        'needs about 8,000–9,000. Take the 15-minute test.'
                    : '≈ ${_thousands(last.estimate)} word families'
                        '${change == null ? '' : ' (${change >= 0 ? '+' : '−'}${_thousands(change.abs())})'}'
                        ' · ${(min(1.0, last.estimate / familiesFor98) * 100).round()}% '
                        'of the ${_thousands(familiesFor98)} target',
                style: theme.textTheme.bodyMedium
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
              if (last != null) ...[
                const SizedBox(height: 8),
                LinearProgressIndicator(
                  value: min(1.0, last.estimate / familiesFor98),
                  color: AppColors.accent,
                  backgroundColor: AppColors.accent.withValues(alpha: 0.15),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: 12),
        last == null
            ? FilledButton(
                onPressed: () => openSizeTest(context),
                child: const Text('Start'),
              )
            : OutlinedButton(
                onPressed: () => openSizeTest(context),
                child: const Text('Retake'),
              ),
      ]),
    );
  }
}
