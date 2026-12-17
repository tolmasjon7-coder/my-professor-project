import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../data/course.dart';
import '../models/content.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/fx.dart';
import '../zoom.dart';
import 'course_screen.dart';
import 'full_test_screen.dart';
import 'lesson_screen.dart';
import 'reading_practice_screen.dart';
import 'vocabulary_screen.dart';
import 'writing_screen.dart';

/// One day of the course: its plan, step by step. On a gate day it also
/// shows the gate conditions and what to practise when one is not met.
class DayScreen extends StatefulWidget {
  const DayScreen({super.key, required this.dayNumber});

  final int dayNumber;

  @override
  State<DayScreen> createState() => _DayScreenState();
}

class _DayScreenState extends State<DayScreen> {
  int get _n => widget.dayNumber;

  Future<void> _afterStep() async {
    if (!mounted) return;
    final scope = AppScope.of(context);
    final newly = await scope.content.course.refreshGates(scope.progress);
    if (!mounted || newly.isEmpty) return;
    await showDialog<void>(
      context: context,
      builder: (dialog) => AlertDialog(
        icon: const Icon(Icons.emoji_events_rounded,
            color: AppColors.accent, size: 40),
        title: Text('${newly.last.label} reached!'),
        content: const Text(
            'You met every condition of the gate. The next two weeks of the '
            'course are now open.'),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(dialog).pop(),
            child: const Text('Great'),
          ),
        ],
      ),
    );
  }

  /// Course words due for review up to this day, weakest first.
  List<Word> _dueCourseWords({int limit = 60}) {
    final scope = AppScope.of(context);
    final words = scope.content.course.wordsIntroducedBy(_n);
    return scope.progress.dueWords(
        [for (final w in words) if (!scope.progress.isNew(w)) w]).take(limit).toList();
  }

  Future<void> _openStep(CourseDay day, CourseStep step) async {
    final scope = AppScope.of(context);
    final content = scope.content;
    final progress = scope.progress;
    final course = content.course;
    final messenger = ScaffoldMessenger.of(context);
    switch (step.kind) {
      case StepKind.words:
        final fresh = [for (final w in step.words) if (progress.isNew(w)) w];
        final due = _dueCourseWords(limit: 30)
            .where((w) => !step.words.contains(w))
            .toList();
        final cards = [...due, ...fresh];
        if (cards.isEmpty) {
          await openFlashcards(context, step.words);
        } else {
          await openFlashcards(context, cards);
        }
      case StepKind.lesson:
        final lesson = content.lessonById(step.id!);
        if (lesson == null) return;
        await Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => LessonScreen(lesson: lesson)));
      case StepKind.exercise:
        final x = content.exerciseById(step.id!);
        if (x == null) return;
        await openExercise(context, x);
      case StepKind.passage:
        final p = content.passageById(step.id!);
        if (p == null) return;
        await Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => ReadingPracticeScreen(passage: p)));
      case StepKind.test:
        await _openTest(day);
      case StepKind.review:
        final due = _dueCourseWords();
        if (due.isEmpty) {
          messenger.showSnackBar(const SnackBar(
              content: Text('Nothing is due today: all your words are on '
                  'schedule.')));
        } else {
          await openFlashcards(context, due);
        }
        await progress.setCourseFlag(Course.flagKey(day.number, step.kind));
      case StepKind.mistakes:
        if (progress.mistakeKeys.isEmpty) {
          messenger.showSnackBar(const SnackBar(
              content: Text('Your mistake notebook is empty. Well done!')));
        } else {
          await openMistakeNotebook(context);
        }
        await progress.setCourseFlag(Course.flagKey(day.number, step.kind));
    }
    await _afterStep();
    if (course.dayDone(day, progress) && mounted) setState(() {});
  }

  Future<void> _openTest(CourseDay day) async {
    final scope = AppScope.of(context);
    final course = scope.content.course;
    final test = course.nextTest(scope.content, day.block, scope.progress);
    if (test == null) return;
    final gate = course.gateOfBlock(day.block);
    final taken = scope.progress.testAttemptsInBlock(day.block).length;
    final seen = scope.progress.testAttempts.any((a) => a.testId == test.id);
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => FullTestScreen(
        test: test,
        block: day.block,
        purpose: taken == 0
            ? 'Checkpoint · ${gate.label} gate'
            : taken == 1
                ? 'Gate test · ${gate.label}'
                : 'Retake · ${gate.label} gate${seen ? ' · seen before' : ''}',
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final course = scope.content.course;
    final progress = scope.progress;
    return ListenableBuilder(
      listenable: progress,
      builder: (context, _) {
        final day = course.day(_n);
        final unlocked = course.dayUnlocked(day, progress);
        final done = course.stepsDone(day, progress);
        CourseStep? next;
        for (final s in day.steps) {
          if (!course.stepDone(day, s, progress)) {
            next = s;
            break;
          }
        }
        final gate = course.gateOfBlock(day.block);
        final isGateDay = day.kind == DayKind.gate;
        return Scaffold(
          appBar: AppBar(
            title: Text('Day ${day.number}'),
            actions: const [ZoomButton(), SizedBox(width: 8)],
          ),
          body: PageBody(
            maxWidth: 820,
            children: [
              _DayHero(day: day, done: done, gate: gate),
              if (!unlocked) ...[
                const SizedBox(height: 12),
                AppCard(
                  color: AppColors.cool,
                  child: Row(
                    children: [
                      const IconBubble(
                          icon: Icons.lock_outline_rounded,
                          color: AppColors.inkSoft,
                          background: Colors.white),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Text(
                            'This day opens when you finish the days before '
                            'it${day.block > 0 ? ' and pass the earlier gates' : ''}. '
                            'You can look at the plan already.',
                            style: Theme.of(context).textTheme.bodyMedium),
                      ),
                    ],
                  ),
                ),
              ],
              SectionTitle(
                  day.isTestDay ? 'Test day plan' : "Today's plan",
                  subtitle: 'About ${day.minutes} minutes · '
                      '${day.steps.length} steps'),
              for (var i = 0; i < day.steps.length; i++)
                _StepCard(
                  index: i + 1,
                  step: day.steps[i],
                  done: course.stepDone(day, day.steps[i], progress),
                  current: unlocked && identical(day.steps[i], next),
                  onTap: unlocked
                      ? () => _openStep(day, day.steps[i])
                      : null,
                ),
              if (day.kind != DayKind.study) ...[
                SectionTitle('${gate.label} gate',
                    subtitle: isGateDay
                        ? 'Meet all three conditions to move up'
                        : 'Your progress towards day ${gate.day}'),
                _GatePanel(
                  gate: gate,
                  showPractice: isGateDay && course.dayDone(day, progress),
                  onTest: unlocked ? () => _guard(() => _openTest(day)) : null,
                  onReview: () => _guard(() async {
                    final due = _dueCourseWords();
                    final words = due.isNotEmpty
                        ? due
                        : [
                            for (final w in course.wordsIntroducedBy(_n))
                              if (progress.boxOf(w) < 3) w,
                          ].take(40).toList();
                    if (words.isNotEmpty) await openFlashcards(context, words);
                  }),
                  onExercise: () => _guard(() async {
                    final x = _weakestExercise(day.block);
                    if (x != null) await openExercise(context, x);
                  }),
                ),
              ] else if (day.focus.isNotEmpty) ...[
                const SectionTitle('Focus of the day'),
                AppCard(
                  child: Text(day.focus,
                      style: Theme.of(context).textTheme.bodyMedium),
                ),
              ],
              const SizedBox(height: 12),
              if (unlocked && next != null)
                FilledButton.icon(
                  onPressed: () => _openStep(day, next!),
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: Text(done == 0
                      ? 'Start: ${_short(next)}'
                      : 'Continue: ${_short(next)}'),
                )
              else if (unlocked && _n < Course.totalDays &&
                  course.dayUnlocked(course.day(_n + 1), progress))
                FilledButton.icon(
                  onPressed: () => Navigator.of(context).pushReplacement(
                      MaterialPageRoute(
                          builder: (_) => DayScreen(dayNumber: _n + 1))),
                  icon: const Icon(Icons.arrow_forward_rounded),
                  label: Text('Go to day ${_n + 1}'),
                ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _guard(Future<void> Function() action) async {
    await action();
    await _afterStep();
  }

  Exercise? _weakestExercise(int block) {
    final scope = AppScope.of(context);
    Exercise? weakest;
    var worst = 2.0;
    for (final id in scope.content.course.exercisesOfBlock(block)) {
      final x = scope.content.exerciseById(id);
      if (x == null) continue;
      final best = scope.progress.exerciseBest(id);
      final ratio = best == null ? -1.0 : best / x.items.length;
      if (ratio < worst) {
        worst = ratio;
        weakest = x;
      }
    }
    return weakest;
  }

  static String _short(CourseStep s) => switch (s.kind) {
        StepKind.words => 'words',
        StepKind.lesson => 'lesson',
        StepKind.exercise => 'exercise',
        StepKind.passage => 'reading',
        StepKind.test => 'full test',
        StepKind.review => 'word review',
        StepKind.mistakes => 'mistake notebook',
      };
}

class _DayHero extends StatelessWidget {
  const _DayHero({required this.day, required this.done, required this.gate});

  final CourseDay day;
  final int done;
  final Gate gate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final range = day.kind == DayKind.gate
        ? 'Gate · ${gate.label}'
        : 'Band ${gate.fromBand.toStringAsFixed(1)} → '
            '${gate.band.toStringAsFixed(1)}';
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: AppColors.heroGradient,
        borderRadius: BorderRadius.circular(30),
        boxShadow: softShadow(context),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(spacing: 6, runSpacing: 6, children: [
            Tag('Week ${day.week}', background: Colors.white70),
            Tag(range, background: Colors.white70),
            if (day.kind == DayKind.checkpoint)
              const Tag('Checkpoint', background: Colors.white70),
          ]),
          const SizedBox(height: 14),
          Text(day.title,
              style:
                  theme.textTheme.headlineSmall?.copyWith(color: AppColors.ink)),
          if (day.isTestDay) ...[
            const SizedBox(height: 6),
            Text(day.focus,
                style:
                    theme.textTheme.bodyMedium?.copyWith(color: AppColors.inkSoft)),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: day.steps.isEmpty ? 0 : done / day.steps.length,
                    minHeight: 8,
                    color: AppColors.ink,
                    backgroundColor: Colors.white.withValues(alpha: 0.5),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text('$done of ${day.steps.length} done',
                  style:
                      theme.textTheme.labelLarge?.copyWith(color: AppColors.ink)),
            ],
          ),
        ],
      ),
    );
  }
}

class _StepCard extends StatelessWidget {
  const _StepCard({
    required this.index,
    required this.step,
    required this.done,
    required this.current,
    required this.onTap,
  });

  final int index;
  final CourseStep step;
  final bool done;
  final bool current;
  final VoidCallback? onTap;

  static (IconData, (Color, Color)) _look(StepKind k) => switch (k) {
        StepKind.words => (Icons.style_rounded, Accents.blue),
        StepKind.lesson => (Icons.school_rounded, Accents.lilac),
        StepKind.exercise => (Icons.task_alt_rounded, Accents.orange),
        StepKind.passage => (Icons.menu_book_rounded, Accents.green),
        StepKind.test => (Icons.timer_rounded, Accents.navy),
        StepKind.review => (Icons.replay_rounded, Accents.blue),
        StepKind.mistakes => (Icons.healing_rounded, Accents.orange),
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (icon, accent) = _look(step.kind);
    return AppCard(
      onTap: onTap,
      border: current ? Border.all(color: AppColors.accent, width: 1.6) : null,
      child: Row(
        children: [
          IconBubble(
            icon: done ? Icons.check_rounded : icon,
            color: done ? AppColors.success : accent.$1,
            background: done ? AppColors.successSoft : accent.$2,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('STEP $index · ${step.minutes} MIN',
                    style: theme.textTheme.labelSmall?.copyWith(
                        letterSpacing: 1,
                        color: theme.colorScheme.onSurfaceVariant)),
                Text(step.title, style: theme.textTheme.titleSmall),
                Text(step.subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (done)
            const Tag('Done',
                color: AppColors.success, background: AppColors.successSoft)
          else if (current)
            const Tag('Next', color: Colors.white, background: AppColors.accent),
        ],
      ),
    );
  }
}

class _GatePanel extends StatelessWidget {
  const _GatePanel({
    required this.gate,
    required this.showPractice,
    required this.onTest,
    required this.onReview,
    required this.onExercise,
  });

  final Gate gate;
  final bool showPractice;
  final VoidCallback? onTest;
  final VoidCallback onReview;
  final VoidCallback onExercise;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scope = AppScope.of(context);
    final status = scope.content.course.gateStatus(gate, scope.progress);
    final unmet = [for (final c in status.conditions) if (!c.met) c];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (status.passed)
          ConfettiBurst(
            play: true,
            child: AppCard(
              color: AppColors.successSoft,
              child: Row(
                children: [
                  const IconBubble(
                      icon: Icons.emoji_events_rounded,
                      color: AppColors.success,
                      background: Colors.white),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text('Gate passed: ${gate.label} reached.',
                        style: theme.textTheme.titleMedium),
                  ),
                ],
              ),
            ),
          ),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final c in status.conditions) GateConditionTile(condition: c),
            ],
          ),
        ),
        if (showPractice && !status.passed && unmet.isNotEmpty) ...[
          const SizedBox(height: 4),
          AppCard(
            color: AppColors.lilac,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Not yet: practise your weak points',
                    style: theme.textTheme.titleMedium),
                const SizedBox(height: 4),
                Text(
                    'The next part of the course opens as soon as every '
                    'condition is met. Work on the ones below, then come back.',
                    style: theme.textTheme.bodyMedium),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (!status.conditions[0].met)
                      FilledButton.icon(
                        onPressed: onTest,
                        icon: const Icon(Icons.timer_rounded),
                        label: const Text('Take another full test'),
                      ),
                    if (!status.conditions[1].met)
                      OutlinedButton.icon(
                        onPressed: onReview,
                        icon: const Icon(Icons.style_rounded),
                        label: const Text('Review words'),
                      ),
                    if (!status.conditions[2].met)
                      OutlinedButton.icon(
                        onPressed: onExercise,
                        icon: const Icon(Icons.task_alt_rounded),
                        label: const Text('Redo your weakest exercise set'),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
