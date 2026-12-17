import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../data/progress_store.dart';
import '../models/content.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/goal.dart';

class ProgressScreen extends StatelessWidget {
  const ProgressScreen({super.key});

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

        return SectionPage(
          title: 'Progress',
          subtitle: 'Your activity and results',
          children: [
            const DailyGoalCard(),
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
            const SectionTitle('Stages',
                subtitle: 'How far you are in each step'),
            ResponsiveGrid(
              minItemWidth: 320,
              maxColumns: 3,
              children: [
                for (final s in Stage.values)
                  _StageCard(
                    stage: s,
                    current: s == progress.stage,
                    progress: progress,
                  ),
              ],
            ),
            const SectionTitle('Reading scores'),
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
                          Text('Band ${Stage.fromNumber(p.stage).short}',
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

class _StageCard extends StatelessWidget {
  const _StageCard({
    required this.stage,
    required this.current,
    required this.progress,
  });

  final Stage stage;
  final bool current;
  final ProgressStore progress;

  @override
  Widget build(BuildContext context) {
    final content = AppScope.of(context).content;
    final theme = Theme.of(context);
    final words = content.wordsFor(stage);
    final passages = content.passagesFor(stage);
    final lessons = content.lessonsFor(stage);
    final exercises = content.exercisesFor(stage);
    return AppCard(
      border: current ? Border.all(color: AppColors.accent, width: 1.6) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('Band ${stage.short}',
                    style: theme.textTheme.titleLarge),
              ),
              if (current)
                const Tag('Current',
                    color: Colors.white, background: AppColors.accent),
            ],
          ),
          Text(stage.long,
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          const SizedBox(height: 8),
          LabeledBar(
              label: 'Words mastered',
              done: progress.masteredCount(words),
              total: words.length,
              color: Accents.blue.$1),
          LabeledBar(
              label: 'Reading passages',
              done: passages
                  .where((p) => progress.bestScore(p.id) != null)
                  .length,
              total: passages.length,
              color: AppColors.accent),
          LabeledBar(
              label: 'Writing lessons',
              done: progress.lessonsDoneCount(lessons.map((l) => l.id)),
              total: lessons.length,
              color: Accents.lilac.$1),
          LabeledBar(
              label: 'Writing exercise sets',
              done: exercises
                  .where((x) => progress.exerciseBest(x.id) != null)
                  .length,
              total: exercises.length,
              color: AppColors.success),
        ],
      ),
    );
  }
}
