import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../data/content_repository.dart';
import '../data/course.dart';
import '../data/progress_store.dart';
import '../models/content.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/goal.dart';
import 'size_test_screen.dart';
import 'writing_screen.dart';

/// The sections of the Progress page that can be opened on their own.
enum ProgressPart {
  goal('Daily goal'),
  week('This week'),
  gates('Band gates'),
  marks('Why you lose marks');

  const ProgressPart(this.title);
  final String title;
}

class ProgressScreen extends StatelessWidget {
  const ProgressScreen({super.key, this.part});

  final ProgressPart? part;

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final progress = scope.progress;
    final content = scope.content;

    return ListenableBuilder(
      listenable: progress,
      builder: (context, _) {
        final theme = Theme.of(context);
        final week = progress.recentXp();
        final quizPct = progress.quizAnswered == 0
            ? null
            : (progress.quizCorrect * 100 / progress.quizAnswered).round();
        final allWords = content.allWords;
        final scored =
            content.passages.where((p) => progress.bestScore(p.id) != null);

        if (part case final part?) {
          return SectionPage(title: part.title, children: [
            switch (part) {
              ProgressPart.goal => const DailyGoalCard(),
              ProgressPart.week =>
                _WeekCard(week: week, goal: progress.dailyGoal),
              ProgressPart.gates => ResponsiveGrid(
                  minItemWidth: 300,
                  maxColumns: 3,
                  children: [
                    for (final g in content.course.gates)
                      _GateCard(gate: g, progress: progress),
                  ],
                ),
              ProgressPart.marks =>
                _MistakeAnalysisCard(progress: progress, content: content),
            },
          ]);
        }
        return SectionPage(
          title: 'Progress',
          subtitle: 'Your activity and results',
          children: [
            const DailyGoalCard(),
            const SizeTestCard(),
            _WeekCard(week: week, goal: progress.dailyGoal),
            ResponsiveGrid(
              minItemWidth: 160,
              children: [
                _MiniStat(
                  icon: Icons.local_fire_department_rounded,
                  accent: Accents.orange,
                  value: '${progress.streak}',
                  label: 'day streak',
                ),
                _MiniStat(
                  icon: Icons.bolt_rounded,
                  accent: Accents.navy,
                  value: '${progress.totalXp}',
                  label: 'total XP',
                ),
                _MiniStat(
                  icon: Icons.quiz_rounded,
                  accent: Accents.blue,
                  value: quizPct == null ? '–' : '$quizPct%',
                  label: 'quiz accuracy',
                ),
                _MiniStat(
                  icon: Icons.star_rounded,
                  accent: Accents.lilac,
                  value: '${progress.masteredCount(allWords)}',
                  label: 'words learned',
                ),
                _MiniStat(
                  icon: Icons.task_alt_rounded,
                  accent: Accents.green,
                  value: '${scored.length}',
                  label: 'passages read',
                ),
              ],
            ),
            const SectionTitle('Band gates',
                subtitle: 'Two full tests in a row + words + Writing exercises'),
            ResponsiveGrid(
              minItemWidth: 300,
              maxColumns: 3,
              children: [
                for (final g in content.course.gates)
                  _GateCard(gate: g, progress: progress),
              ],
            ),
            const SectionTitle('Full Reading tests'),
            if (progress.testAttempts.isEmpty)
              AppCard(
                child: Row(
                  children: [
                    const IconBubble(icon: Icons.timer_rounded),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text('Your first full test is on day 7 of the '
                          'course. Scores out of 40 will appear here.',
                          style: theme.textTheme.bodyMedium),
                    ),
                  ],
                ),
              ),
            for (final a in progress.testAttempts.reversed)
              AppCard(
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(content.testById(a.testId)?.title ?? a.testId,
                              style: theme.textTheme.titleMedium),
                          Text(
                              'For the ${content.course.gateOfBlock(a.block).label} '
                              'gate · Reading band ≈ ${a.band.toStringAsFixed(1)}',
                              style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant)),
                        ],
                      ),
                    ),
                    Tag(
                      '${a.outOf40} / 40',
                      color: AppColors.success,
                      background: AppColors.successSoft,
                    ),
                  ],
                ),
              ),
            const SectionTitle('Why you lose marks',
                subtitle: 'From the reasons you chose for wrong answers'),
            _MistakeAnalysisCard(progress: progress, content: content),
            const SectionTitle('Practice passages'),
            if (scored.isEmpty)
              AppCard(
                child: Row(
                  children: [
                    const IconBubble(icon: Icons.menu_book_rounded),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text('No passages completed yet. Your scores '
                          'will appear here.',
                          style: theme.textTheme.bodyMedium),
                    ),
                  ],
                ),
              ),
            for (final p in scored)
              AppCard(
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(p.title, style: theme.textTheme.titleMedium),
                          Text(Stage.fromNumber(p.stage).long,
                              style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant)),
                        ],
                      ),
                    ),
                    Tag(
                      '${progress.bestScore(p.id)} / ${p.questions.length}',
                      color: AppColors.success,
                      background: AppColors.successSoft,
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

class _WeekCard extends StatelessWidget {
  const _WeekCard({required this.week, required this.goal});

  final List<int> week;
  final int goal;

  static const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final total = week.fold(0, (a, b) => a + b);
    final maxV = week.fold(0, (a, b) => a > b ? a : b);
    final now = DateTime.now();
    final goalDays = week.where((v) => v >= goal).length;

    return AppCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 2,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('XP this week',
                        style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant)),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text('$total',
                            style: theme.textTheme.displaySmall?.copyWith(
                                fontWeight: FontWeight.w800)),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text('XP earned',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Tag('Goal met $goalDays / 7 days',
                    color: AppColors.accentInk,
                    background: AppColors.accentSoft),
              ),
            ],
          ),
          const SizedBox(height: 20),
          SizedBox(
            height: 150,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < week.length; i++)
                  Expanded(
                    child: _Bar(
                      value: week[i],
                      fraction: maxV == 0 ? 0 : week[i] / maxV,
                      today: i == week.length - 1,
                      metGoal: week[i] >= goal,
                      label: _days[now
                              .subtract(Duration(days: week.length - 1 - i))
                              .weekday -
                          1],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({
    required this.value,
    required this.fraction,
    required this.today,
    required this.label,
    required this.metGoal,
  });

  final int value;
  final double fraction;
  final bool today;
  final bool metGoal;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 5),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          if (value > 0)
            Text('$value',
                style: theme.textTheme.labelSmall?.copyWith(
                    color: today
                        ? AppColors.accent
                        : theme.colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Flexible(
            child: FractionallySizedBox(
              heightFactor: 0.08 + 0.92 * fraction,
              child: Container(
                constraints: const BoxConstraints(maxWidth: 38),
                decoration: BoxDecoration(
                  color: today
                      ? AppColors.accent
                      : metGoal
                          ? const Color(0xFFFF9A5C)
                          : value > 0
                              ? const Color(0xFFFFC8A6)
                              : theme.colorScheme.outlineVariant,
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(label,
              style: theme.textTheme.labelSmall?.copyWith(
                  color: today
                      ? theme.colorScheme.onSurface
                      : theme.colorScheme.onSurfaceVariant,
                  fontWeight: today ? FontWeight.w700 : FontWeight.w500)),
        ],
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({
    required this.icon,
    required this.accent,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final (Color, Color) accent;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          IconBubble(
              icon: icon, color: accent.$1, background: accent.$2, size: 40),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(value,
                    style: theme.textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.w700)),
                Text(label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _GateCard extends StatelessWidget {
  const _GateCard({required this.gate, required this.progress});

  final Gate gate;
  final ProgressStore progress;

  @override
  Widget build(BuildContext context) {
    final course = AppScope.of(context).content.course;
    final theme = Theme.of(context);
    final status = course.gateStatus(gate, progress);
    final current = course.currentDay(progress).block == gate.index &&
        !status.passed;
    return AppCard(
      border: current ? Border.all(color: AppColors.accent, width: 1.6) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(gate.label, style: theme.textTheme.titleLarge),
              ),
              if (status.passed)
                const Tag('Passed',
                    color: AppColors.success, background: AppColors.successSoft)
              else if (current)
                const Tag('Current',
                    color: Colors.white, background: AppColors.accent),
            ],
          ),
          Text('Days ${gate.day - 13}–${gate.day}',
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          const SizedBox(height: 8),
          for (final c in status.conditions)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Icon(
                    c.met
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked,
                    size: 18,
                    color: c.met ? AppColors.success : theme.colorScheme.outline,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(c.title, style: theme.textTheme.bodyMedium),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _MistakeAnalysisCard extends StatelessWidget {
  const _MistakeAnalysisCard({required this.progress, required this.content});

  final ProgressStore progress;
  final ContentRepository content;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final reasons = progress.mistakeReasonCounts();
    if (reasons.isEmpty) {
      return AppCard(
        child: Row(
          children: [
            const IconBubble(icon: Icons.manage_search_rounded),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                  'After you check a Reading passage or test, tap a reason '
                  'under each wrong answer ("Didn\'t recognise the '
                  'paraphrase", "Mixed up False and Not Given"…). Your '
                  'pattern of mistakes will appear here.',
                  style: theme.textTheme.bodyMedium),
            ),
          ],
        ),
      );
    }
    final total = reasons.fold<int>(0, (a, b) => a + b.$2);
    final top = reasons.first.$1;
    final types = progress.mistakeTypeCounts().take(3).toList();
    final drill = top.drill == null || content.readingSkills.isEmpty
        ? null
        : content.readingSkills.firstWhere(
            (x) =>
                x.id.startsWith('rs-${top.drill}') &&
                (progress.exerciseBest(x.id) ?? 0) < 100,
            orElse: () => content.readingSkills.firstWhere(
                (x) => x.id.startsWith('rs-${top.drill}'),
                orElse: () => content.readingSkills.first),
          );

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$total tagged mistakes', style: theme.textTheme.titleMedium),
          const SizedBox(height: 12),
          for (final (r, n) in reasons)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                          child: Text(r.label,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                  fontWeight: r == top
                                      ? FontWeight.w700
                                      : FontWeight.w500))),
                      Text('$n', style: theme.textTheme.labelLarge),
                    ],
                  ),
                  const SizedBox(height: 4),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: n / total,
                      minHeight: 8,
                      color: r == top ? AppColors.accent : AppColors.inkSoft,
                      backgroundColor: theme.colorScheme.surfaceContainerHighest,
                    ),
                  ),
                ],
              ),
            ),
          if (types.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text('Most missed question types',
                style: theme.textTheme.labelLarge),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final (t, n) in types) Tag('$t · $n'),
              ],
            ),
          ],
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.accentSoft,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Focus next: ${top.label.toLowerCase()}',
                    style: theme.textTheme.titleSmall
                        ?.copyWith(color: AppColors.accentInk)),
                const SizedBox(height: 6),
                Text(top.advice,
                    style: theme.textTheme.bodyMedium
                        ?.copyWith(color: AppColors.accentInk)),
                if (drill != null) ...[
                  const SizedBox(height: 10),
                  FilledButton.icon(
                    onPressed: () => openExercise(context, drill),
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: Text('Practise: ${drill.title}'),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
