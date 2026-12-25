import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../data/progress_store.dart';
import '../models/content.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'lesson_screen.dart';

/// Grammar section: English-only units on the structures that IELTS
/// examiners reward under Grammatical Range and Accuracy, each with practice.
///
/// With [category] it lists the units of that category only.
class GrammarScreen extends StatelessWidget {
  const GrammarScreen({super.key, this.category});

  final GrammarCategory? category;

  static IconData iconFor(GrammarCategory c) => switch (c) {
        GrammarCategory.tenses => Icons.schedule_rounded,
        GrammarCategory.nouns => Icons.category_rounded,
        GrammarCategory.verbs => Icons.swap_calls_rounded,
        GrammarCategory.sentences => Icons.account_tree_rounded,
        GrammarCategory.linking => Icons.link_rounded,
        GrammarCategory.comparison => Icons.bar_chart_rounded,
        GrammarCategory.modality => Icons.tune_rounded,
        GrammarCategory.emphasis => Icons.format_quote_rounded,
        GrammarCategory.punctuation => Icons.more_horiz_rounded,
      };

  static (Color, Color) accentFor(GrammarCategory c) => switch (c) {
        GrammarCategory.tenses => Accents.blue,
        GrammarCategory.nouns => Accents.green,
        GrammarCategory.verbs => Accents.orange,
        GrammarCategory.sentences => Accents.lilac,
        GrammarCategory.linking => Accents.navy,
        GrammarCategory.comparison => Accents.blue,
        GrammarCategory.modality => Accents.lilac,
        GrammarCategory.emphasis => Accents.orange,
        GrammarCategory.punctuation => Accents.navy,
      };

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    return ListenableBuilder(
      listenable: scope.progress,
      builder: (context, _) {
        final progress = scope.progress;
        final units = [
          for (final u in scope.content.grammar)
            if (category == null || u.category == category) u,
        ];
        final theme = Theme.of(context);
        final learned = units.where((u) => progress.lessonDone(u.id)).length;
        final sets = [for (final u in units) ...u.exercises];
        final setsDone =
            sets.where((x) => progress.exerciseBest(x.id) != null).length;
        GrammarUnit? next;
        for (final u in units) {
          if (!_unitDone(u, progress)) {
            next = u;
            break;
          }
        }

        return SectionPage(
          title: category?.title ?? 'Grammar',
          subtitle: 'Range and accuracy for IELTS Writing · explained in '
              'English',
          children: [
            if (category == null)
              AppCard(
              gradient: AppColors.heroGradient,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const IconBubble(
                        icon: Icons.architecture_rounded,
                        background: Colors.white,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Text(
                          'Grammatical Range and Accuracy is a quarter of '
                          'your Writing band',
                          style: theme.textTheme.titleMedium
                              ?.copyWith(color: AppColors.ink),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Band 7 needs a variety of complex structures and '
                    'frequent error-free sentences; Band 9 needs the full '
                    'range used naturally with only rare slips. Each unit '
                    'explains one area, shows it climbing from Band 6 to '
                    'Band 8–9, lists the mistakes examiners see most, and '
                    'ends with two practice sets.',
                    style: theme.textTheme.bodyMedium
                        ?.copyWith(color: AppColors.inkSoft),
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Tag('$learned / ${units.length} units learned',
                          color: AppColors.ink, background: Colors.white),
                      Tag('$setsDone / ${sets.length} practice sets',
                          color: AppColors.ink, background: Colors.white),
                    ],
                  ),
                  if (next != null) ...[
                    const SizedBox(height: 14),
                    FilledButton.icon(
                      onPressed: () => _open(context, next!),
                      icon: const Icon(Icons.play_arrow_rounded),
                      label: Text(
                        '${learned == 0 ? 'Start' : 'Continue'}: '
                        '${next.title}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (units.isEmpty)
              const Padding(
                padding: EdgeInsets.all(12),
                child: Text('Grammar units are not available yet.'),
              ),
            for (final stage in Stage.values) ...[
              if (units.any((u) => u.stage == stage.number)) ...[
                SectionTitle(
                  stage.long,
                  subtitle: '${_stageFocus(stage)} · '
                      '${units.where((u) => u.stage == stage.number && progress.lessonDone(u.id)).length}'
                      ' / ${units.where((u) => u.stage == stage.number).length} '
                      'learned',
                ),
                ResponsiveGrid(
                  minItemWidth: 300,
                  maxColumns: 3,
                  children: [
                    for (final u in units)
                      if (u.stage == stage.number)
                        _UnitCard(unit: u, progress: progress),
                  ],
                ),
              ],
            ],
          ],
        );
      },
    );
  }

  static bool _unitDone(GrammarUnit u, ProgressStore p) =>
      p.lessonDone(u.id) &&
      u.exercises.every((x) => p.exerciseBest(x.id) != null);

  static String _stageFocus(Stage s) => switch (s.number) {
        1 => 'Accuracy: the errors that keep essays at Band 6',
        2 => 'Range: complex structures for Band 7–8',
        _ => 'Precision and style for Band 8–9',
      };

  static void _open(BuildContext context, GrammarUnit u) =>
      Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => LessonScreen(lesson: u.lesson)));
}

class _UnitCard extends StatelessWidget {
  const _UnitCard({required this.unit, required this.progress});

  final GrammarUnit unit;
  final ProgressStore progress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final learned = progress.lessonDone(unit.id);
    final sets = unit.exercises;
    final scores = [
      for (final x in sets)
        if (progress.exerciseBest(x.id) case final b?) b / x.items.length,
    ];
    final accent = GrammarScreen.accentFor(unit.category);
    return AppCard(
      onTap: () => GrammarScreen._open(context, unit),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              IconBubble(
                icon: learned
                    ? Icons.check_rounded
                    : GrammarScreen.iconFor(unit.category),
                color: learned ? Accents.green.$1 : accent.$1,
                background: learned ? Accents.green.$2 : accent.$2,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(unit.title, style: theme.textTheme.titleSmall),
                    const SizedBox(height: 2),
                    Text(
                      '${unit.category.title} · ${unit.itemCount} questions',
                      style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            unit.lesson.summary,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: sets.isEmpty ? 0 : scores.length / sets.length,
                    minHeight: 6,
                    color: AppColors.success,
                    backgroundColor:
                        theme.colorScheme.surfaceContainerHighest,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                scores.isEmpty
                    ? '0 / ${sets.length} sets'
                    : '${scores.length} / ${sets.length} sets · '
                        '${(scores.reduce((a, b) => a + b) * 100 / scores.length).round()}%',
                style: theme.textTheme.labelSmall,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
