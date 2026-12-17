import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../models/content.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'app_shell.dart';
import 'exercise_screen.dart';
import 'lesson_screen.dart';
import 'vocabulary_screen.dart';

/// Writing section: learn how to write at a higher band through lessons,
/// exercises and vocabulary memorisation. No essays are submitted.
class WritingScreen extends StatefulWidget {
  const WritingScreen({super.key});

  @override
  State<WritingScreen> createState() => _WritingScreenState();
}

class _WritingScreenState extends State<WritingScreen> {
  String _task = 'All';

  bool _matches(String task) =>
      _task == 'All' || task == _task || task == 'Both';

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    return ListenableBuilder(
      listenable: scope.progress,
      builder: (context, _) {
        final progress = scope.progress;
        final stage = progress.stage;
        final lessons =
            scope.content.lessonsFor(stage).where((l) => _matches(l.task)).toList();
        final exercises = scope.content
            .exercisesFor(stage)
            .where((x) => _matches(x.task))
            .toList();
        final theme = Theme.of(context);

        return SectionPage(
          title: 'Writing',
          subtitle: 'Task 1 & Task 2 · learn the language of Band '
              '${stage == Stage.s3 ? '9' : '${stage.number + 6}+'}',
          children: [
            SegmentedButton<String>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: 'All', label: Text('All')),
                ButtonSegment(value: 'Task 1', label: Text('Task 1')),
                ButtonSegment(value: 'Task 2', label: Text('Task 2')),
              ],
              selected: {_task},
              onSelectionChanged: (s) => setState(() => _task = s.first),
            ),
            const SizedBox(height: 10),
            AppCard(
              gradient: AppColors.heroGradient,
              onTap: () => goToTab(
                  context, AppTab.words, () => const VocabularyScreen()),
              child: Row(
                children: [
                  const IconBubble(
                    icon: Icons.psychology_alt_rounded,
                    background: Colors.white,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Memorise writing vocabulary',
                            style: theme.textTheme.titleMedium
                                ?.copyWith(color: AppColors.ink)),
                        Text(
                            'Quizzes and spaced repetition for words & '
                            'collocations',
                            style: theme.textTheme.bodySmall
                                ?.copyWith(color: AppColors.inkSoft)),
                      ],
                    ),
                  ),
                  const Icon(Icons.arrow_forward_rounded, color: AppColors.ink),
                ],
              ),
            ),
            if (progress.mistakeKeys.isNotEmpty)
              AppCard(
                onTap: () => openMistakeNotebook(context),
                child: Row(
                  children: [
                    const IconBubble(
                      icon: Icons.assignment_late_rounded,
                      color: AppColors.error,
                      background: AppColors.errorSoft,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Mistake notebook',
                              style: theme.textTheme.titleMedium),
                          Text(
                              'Practise the ${plural(progress.mistakeKeys.length, 'item')} '
                              'you got wrong. Right answers leave the notebook.',
                              style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant)),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.error,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text('${progress.mistakeKeys.length}',
                          style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700)),
                    ),
                  ],
                ),
              ),
            SectionTitle('Lessons',
                subtitle:
                    '${progress.lessonsDoneCount(lessons.map((l) => l.id))} / ${lessons.length} learned'),
            if (lessons.isEmpty) const Text('No lessons for this filter yet.'),
            for (final l in lessons)
              _RowCard(
                icon: progress.lessonDone(l.id)
                    ? Icons.check_rounded
                    : Icons.menu_book_rounded,
                accent: progress.lessonDone(l.id)
                    ? Accents.green
                    : Accents.lilac,
                title: l.title,
                subtitle: l.summary,
                tag: l.task,
                onTap: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => LessonScreen(lesson: l))),
              ),
            SectionTitle('Exercises',
                subtitle: '${plural(exercises.length, 'set')} · instant feedback'),
            if (exercises.isEmpty)
              const Text('No exercises for this filter yet.'),
            for (final x in exercises)
              _RowCard(
                icon: progress.exerciseBest(x.id) != null
                    ? Icons.check_rounded
                    : Icons.task_alt_rounded,
                accent: progress.exerciseBest(x.id) != null
                    ? Accents.green
                    : Accents.orange,
                title: x.title,
                subtitle: '${x.items.length} items'
                    '${progress.exerciseBest(x.id) != null ? ' · best ${progress.exerciseBest(x.id)}/${x.items.length}' : ''}',
                tag: x.task,
                progress: progress.exerciseBest(x.id) == null || x.items.isEmpty
                    ? null
                    : progress.exerciseBest(x.id)! / x.items.length,
                onTap: () => openExercise(context, x),
              ),
          ],
        );
      },
    );
  }
}

class _RowCard extends StatelessWidget {
  const _RowCard({
    required this.icon,
    required this.accent,
    required this.title,
    required this.subtitle,
    required this.tag,
    required this.onTap,
    this.progress,
  });

  final double? progress;
  final IconData icon;
  final (Color, Color) accent;
  final String title;
  final String subtitle;
  final String tag;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          IconBubble(icon: icon, color: accent.$1, background: accent.$2),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.titleMedium),
                const SizedBox(height: 2),
                Text(subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant)),
                if (progress != null) ...[
                  const SizedBox(height: 8),
                  LinearProgressIndicator(
                    value: progress,
                    minHeight: 5,
                    color: progress! >= 0.8
                        ? AppColors.success
                        : AppColors.accent,
                    backgroundColor: progress! >= 0.8
                        ? AppColors.successSoft
                        : AppColors.accentSoft,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 10),
          Tag(tag),
        ],
      ),
    );
  }
}

void openExercise(BuildContext context, Exercise x) {
  final progress = AppScope.of(context).progress;
  Navigator.of(context).push(MaterialPageRoute(
    builder: (_) => ExerciseScreen(
      title: x.title,
      instructions: x.instructions,
      items: x.items,
      onAnswered: (i, correct) =>
          progress.recordExerciseAnswer(x.id, i, correct: correct),
      onFinished: (score, total) =>
          progress.saveExerciseScore(x.id, score, total),
    ),
  ));
}

/// Opens every item from the mistake notebook as one practice set.
void openMistakeNotebook(BuildContext context) {
  final scope = AppScope.of(context);
  final resolved = [
    for (final key in scope.progress.mistakeKeys) ?scope.content.mistake(key),
  ];
  if (resolved.isEmpty) return;
  Navigator.of(context).push(MaterialPageRoute(
    builder: (_) => ExerciseScreen(
      title: 'Mistake notebook',
      instructions: 'These are items you answered wrongly before. Get them '
          'right to clear them from the notebook.',
      items: [for (final (x, i) in resolved) x.items[i]],
      onAnswered: (n, correct) => scope.progress.recordExerciseAnswer(
          resolved[n].$1.id, resolved[n].$2,
          correct: correct),
    ),
  ));
}
