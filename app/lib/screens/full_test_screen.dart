import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../data/test_session.dart';
import '../models/content.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/fx.dart';
import '../zoom.dart';
import 'reading_practice_screen.dart';

/// A full Academic Reading test: 3 passages, 40 questions and one
/// 60-minute timer. Answers are marked only when the whole test is finished,
/// and the result counts towards the course block's band gate.
class FullTestScreen extends StatefulWidget {
  const FullTestScreen({
    super.key,
    required this.test,
    required this.block,
    required this.purpose,
  });

  final ReadingTest test;

  /// Course block (0–5) the result counts for.
  final int block;

  /// Shown on the intro, e.g. "Checkpoint test · Band 6.5 gate".
  final String purpose;

  @override
  State<FullTestScreen> createState() => _FullTestScreenState();
}

class _FullTestScreenState extends State<FullTestScreen> {
  late final TestSession _session = TestSession(widget.test, block: widget.block);
  Timer? _ticker;
  bool _saved = false;
  List<String> _newGates = const [];

  bool get _started => _session.stopwatch.elapsed > Duration.zero;
  bool get _running => _started && !_session.submitted;

  @override
  void initState() {
    super.initState();
    _session.addListener(_onSessionChanged);
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (_running && _session.timeUp) _session.submit();
      setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _session.removeListener(_onSessionChanged);
    super.dispose();
  }

  Future<void> _onSessionChanged() async {
    if (!_session.submitted || _saved) return;
    _saved = true;
    final scope = AppScope.of(context);
    await scope.progress.saveTestAttempt(
        widget.test.id, widget.block, _session.score, _session.total);
    final newly = await scope.content.course.refreshGates(scope.progress);
    if (mounted) {
      setState(() => _newGates = [for (final g in newly) g.label]);
    }
  }

  Future<void> _open(int part) async {
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ReadingPracticeScreen(
        passage: widget.test.passages[part],
        session: _session,
        part: part,
      ),
    ));
    if (mounted) setState(() {});
  }

  Future<void> _start() async {
    _session.start();
    setState(() {});
    await _open(0);
  }

  Future<bool> _confirmLeave() async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Leave the test?'),
        content: const Text(
            'The test is still running. If you leave now, your answers are '
            'lost and the test does not count.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(false),
            child: const Text('Stay'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialog).pop(true),
            child: const Text('Leave'),
          ),
        ],
      ),
    );
    return leave ?? false;
  }

  Future<void> _finish() async {
    final missing = _session.total - _session.answered;
    final go = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Finish the test?'),
        content: Text(missing > 0
            ? 'You have $missing unanswered question${missing == 1 ? '' : 's'}. '
                'You cannot change answers after finishing.'
            : 'You cannot change your answers after finishing.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(false),
            child: const Text('Keep working'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialog).pop(true),
            child: const Text('Finish test'),
          ),
        ],
      ),
    );
    if (go == true) _session.submit();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final remaining = _session.remaining;
    return PopScope(
      canPop: !_running,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final nav = Navigator.of(context);
        if (await _confirmLeave()) nav.pop();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.test.title),
          actions: [
            if (_running)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: remaining.inMinutes < 10
                      ? AppColors.errorSoft
                      : AppColors.accentSoft,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(formatDuration(remaining),
                    style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: remaining.inMinutes < 10
                            ? AppColors.error
                            : AppColors.accentInk)),
              ),
            const SizedBox(width: 6),
            const ZoomButton(),
            const SizedBox(width: 8),
          ],
        ),
        body: PageBody(
          maxWidth: 820,
          children: _session.submitted
              ? _results(context)
              : _started
                  ? _hub(context)
                  : _intro(context),
        ),
      ),
    );
  }

  List<Widget> _intro(BuildContext context) {
    final theme = Theme.of(context);
    return [
      Container(
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          gradient: AppColors.heroGradient,
          borderRadius: BorderRadius.circular(30),
          boxShadow: softShadow(context),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Tag(widget.purpose, background: Colors.white70),
            const SizedBox(height: 14),
            Text('Full Reading test',
                style: theme.textTheme.headlineSmall
                    ?.copyWith(color: AppColors.ink)),
            const SizedBox(height: 6),
            Text('Exactly like the real IELTS Academic Reading paper.',
                style: theme.textTheme.bodyMedium
                    ?.copyWith(color: AppColors.inkSoft)),
            const SizedBox(height: 16),
            const Wrap(spacing: 8, runSpacing: 8, children: [
              Tag('3 passages', background: Colors.white70),
              Tag('40 questions', background: Colors.white70),
              Tag('60 minutes', background: Colors.white70),
            ]),
          ],
        ),
      ),
      const SectionTitle('Exam rules'),
      AppCard(
        child: Bullets([
          'The timer starts when you press Start and cannot be paused.',
          'Move freely between the three passages; your answers are kept.',
          'At 60:00 the test finishes automatically, as in the real exam.',
          'Answers are marked only at the end. Your score out of 40 is '
              'converted to a band with the official IELTS Academic table.',
          'Leaving the test before finishing means it does not count.',
        ]),
      ),
      const SizedBox(height: 14),
      FilledButton.icon(
        onPressed: _start,
        icon: const Icon(Icons.play_arrow_rounded),
        label: const Text('Start the test'),
      ),
    ];
  }

  List<Widget> _hub(BuildContext context) {
    final theme = Theme.of(context);
    final passages = widget.test.passages;
    return [
      const SectionTitle('Your test',
          subtitle: 'Open a passage to answer its questions'),
      for (var i = 0; i < passages.length; i++)
        AppCard(
          onTap: () => _open(i),
          child: Row(
            children: [
              IconBubble(
                icon: Icons.menu_book_rounded,
                color: Accents.all[i % Accents.all.length].$1,
                background: Accents.all[i % Accents.all.length].$2,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                        'PASSAGE ${i + 1} · QUESTIONS '
                        '${_session.offsetOf(i) + 1}–'
                        '${_session.offsetOf(i) + passages[i].questions.length}',
                        style: theme.textTheme.labelSmall?.copyWith(
                            letterSpacing: 1,
                            color: theme.colorScheme.onSurfaceVariant)),
                    Text(passages[i].title, style: theme.textTheme.titleSmall),
                    const SizedBox(height: 6),
                    LinearProgressIndicator(
                      value: _session.answeredOf(i) / passages[i].questions.length,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Text('${_session.answeredOf(i)}/${passages[i].questions.length}',
                  style: theme.textTheme.titleSmall),
            ],
          ),
        ),
      const SizedBox(height: 14),
      FilledButton.icon(
        onPressed: _finish,
        icon: const Icon(Icons.flag_rounded),
        label: Text('Finish test (${_session.answered}/${_session.total} answered)'),
      ),
    ];
  }

  List<Widget> _results(BuildContext context) {
    final theme = Theme.of(context);
    final score = _session.score;
    final total = _session.total;
    final outOf40 = total == 0 ? 0 : (score * 40 / total).round();
    final band = academicReadingBand(outOf40);
    final scope = AppScope.of(context);
    final course = scope.content.course;
    final gate = course.gateOfBlock(widget.block);
    final status = course.gateStatus(gate, scope.progress);
    final reading = status.conditions.first;
    return [
      ConfettiBurst(
        play: outOf40 >= gate.readingMin,
        child: ResultHeader(
          correct: score,
          total: total,
          title: outOf40 >= gate.readingMin
              ? 'Target reached!'
              : resultTitle(score / (total == 0 ? 1 : total)),
          message: 'Reading band ≈ ${band.toStringAsFixed(1)}\n'
              'Target for the ${gate.label} gate: ${gate.readingMin}/40',
          xp: score * 5 + 50,
          extra: Tag(formatDuration(_session.stopwatch.elapsed),
              background: Colors.white70),
        ),
      ),
      if (_newGates.isNotEmpty) ...[
        const SizedBox(height: 12),
        AppCard(
          color: AppColors.successSoft,
          child: Row(
            children: [
              const IconBubble(
                  icon: Icons.emoji_events_rounded,
                  color: AppColors.success,
                  background: Colors.white),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                    'Gate passed: you are now at ${_newGates.last}! '
                    'The next part of the course is open.',
                    style: theme.textTheme.titleSmall),
              ),
            ],
          ),
        ),
      ],
      const SizedBox(height: 12),
      AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('By passage', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            for (var i = 0; i < widget.test.passages.length; i++)
              LabeledBar(
                label: 'Passage ${i + 1}: ${widget.test.passages[i].title}',
                done: _session.scoreOf(i),
                total: widget.test.passages[i].questions.length,
                color: AppColors.accent,
              ),
          ],
        ),
      ),
      AppCard(
        color: reading.met ? AppColors.successSoft : AppColors.lilac,
        child: Row(
          children: [
            IconBubble(
              icon: reading.met ? Icons.check_rounded : Icons.flag_rounded,
              color: reading.met ? AppColors.success : const Color(0xFF7B61C9),
              background: Colors.white,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(reading.title, style: theme.textTheme.titleSmall),
                  Text(reading.detail,
                      style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant)),
                ],
              ),
            ),
          ],
        ),
      ),
      const SectionTitle('Review your answers',
          subtitle: 'See the evidence and explanation for every question'),
      for (var i = 0; i < widget.test.passages.length; i++)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: OutlinedButton.icon(
            onPressed: () => _open(i),
            icon: const Icon(Icons.fact_check_rounded),
            label: Text('Passage ${i + 1} · ${_session.scoreOf(i)}/'
                '${widget.test.passages[i].questions.length}'),
          ),
        ),
      const SizedBox(height: 6),
      FilledButton.icon(
        onPressed: () => Navigator.of(context).pop(),
        icon: const Icon(Icons.check_rounded),
        label: const Text('Back to the course'),
      ),
    ];
  }
}
