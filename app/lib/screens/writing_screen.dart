import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../models/content.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'app_shell.dart';
import 'exercise_screen.dart';
import 'lesson_screen.dart';
import 'model_answers_screen.dart';
import 'vocabulary_screen.dart';

enum WritingPart { lessons, exercises }

/// Writing section: learn how to write at a higher band through lessons,
/// exercises and vocabulary memorisation. No essays are submitted.
///
/// With [part] it lists only the lessons or only the exercises.
class WritingScreen extends StatefulWidget {
  const WritingScreen({super.key, this.task = 'All', this.part});

  final String task;
  final WritingPart? part;

  @override
  State<WritingScreen> createState() => _WritingScreenState();
}

class _WritingScreenState extends State<WritingScreen> {
  late String _task = widget.task;

  bool _matches(String task) =>
      _task == 'All' || task == _task || task == 'Both';

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    return ListenableBuilder(
      listenable: scope.progress,
      builder: (context, _) {
        final progress = scope.progress;
        final lessons = {for (final s in Stage.values) s: <Lesson>[]};
        for (final l in scope.content.lessons) {
          if (widget.part != WritingPart.exercises && _matches(l.task)) {
            lessons[Stage.fromNumber(l.stage)]!.add(l);
          }
        }
        final exercises = {for (final s in Stage.values) s: <Exercise>[]};
        for (final x in scope.content.exercises) {
          if (widget.part != WritingPart.lessons && _matches(x.task)) {
            exercises[Stage.fromNumber(x.stage)]!.add(x);
          }
        }
        final allLessons = [for (final ls in lessons.values) ...ls];
        final exerciseCount =
            exercises.values.fold(0, (n, xs) => n + xs.length);
        final theme = Theme.of(context);

        return SectionPage(
          title: switch (widget.part) {
            null => 'Writing',
            WritingPart.lessons => 'Writing lessons',
            WritingPart.exercises => 'Writing exercises',
          },
          subtitle: 'Task 1 & Task 2 · learn the language of Band 6 to 9',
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
            if (widget.part == null) ...[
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
            AppCard(
              onTap: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) =>
                      ModelAnswersScreen(task: _task == 'Task 2' ? 2 : 1))),
              child: Row(
                children: [
                  IconBubble(
                    icon: Icons.auto_stories_rounded,
                    color: Accents.lilac.$1,
                    background: Accents.lilac.$2,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Model answers', style: theme.textTheme.titleMedium),
                        Text(
                            '200 Band 9 answers to read: 100 for Task 1 and '
                            '100 for Task 2',
                            style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant)),
                      ],
                    ),
                  ),
                  const Icon(Icons.arrow_forward_rounded),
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
            SectionTitle('Lessons & exercises',
                subtitle:
                    '${progress.lessonsDoneCount(allLessons.map((l) => l.id))} / '
                    '${allLessons.length} lessons learned · '
                    '${plural(exerciseCount, 'exercise set')} · instant feedback'),
            ],
            if (allLessons.isEmpty && exerciseCount == 0)
              const Text('No lessons or exercises for this filter yet.'),
            for (final stage in Stage.values)
              if (lessons[stage]!.isNotEmpty || exercises[stage]!.isNotEmpty)
                ..._levelSection(context, stage, lessons[stage]!,
                    exercises[stage]!),
          ],
        );
      },
    );
  }

  List<Widget> _levelSection(BuildContext context, Stage stage,
      List<Lesson> lessons, List<Exercise> exercises) {
    final progress = AppScope.of(context).progress;
    final learned = progress.lessonsDoneCount(lessons.map((l) => l.id));
    return [
      SectionTitle(
        stage.long,
        subtitle: [
          if (lessons.isNotEmpty)
            '$learned / ${plural(lessons.length, 'lesson')} learned',
          if (exercises.isNotEmpty) plural(exercises.length, 'exercise set'),
        ].join(' · '),
      ),
      if (lessons.isNotEmpty) const _SubLabel('Lessons', Icons.menu_book_rounded),
      for (final l in lessons)
        _RowCard(
          icon: progress.lessonDone(l.id)
              ? Icons.check_rounded
              : Icons.menu_book_rounded,
          accent: progress.lessonDone(l.id) ? Accents.green : Accents.lilac,
          title: l.title,
          subtitle: l.summary,
          tag: l.task,
          onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => LessonScreen(lesson: l))),
        ),
      if (exercises.isNotEmpty)
        const _SubLabel('Exercises', Icons.task_alt_rounded),
      for (final x in exercises)
        _exerciseCard(context, x, progress.exerciseBest(x.id)),
    ];
  }

  Widget _exerciseCard(BuildContext context, Exercise x, int? best) =>
      _RowCard(
        icon: best != null ? Icons.check_rounded : Icons.task_alt_rounded,
        accent: best != null ? Accents.green : Accents.orange,
        title: x.title,
        subtitle: '${x.items.length} items'
            '${best != null ? ' · best $best/${x.items.length}' : ''}',
        tag: x.task,
        progress: best == null || x.items.isEmpty ? null : best / x.items.length,
        onTap: () => openExercise(context, x),
      );
}

/// Small uppercase label between the lesson and exercise lists of a level.
class _SubLabel extends StatelessWidget {
  const _SubLabel(this.text, this.icon);

  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.colorScheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 4, left: 4),
      child: Row(
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 6),
          Text(
            text.toUpperCase(),
            style: theme.textTheme.labelMedium?.copyWith(
              letterSpacing: 1.1,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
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

Future<void> openExercise(BuildContext context, Exercise x) {
  final progress = AppScope.of(context).progress;
  return Navigator.of(context).push<void>(MaterialPageRoute(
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
Future<void> openMistakeNotebook(BuildContext context) async {
  final scope = AppScope.of(context);
  final resolved = [
    for (final key in scope.progress.mistakeKeys) ?scope.content.mistake(key),
  ];
  if (resolved.isEmpty) return;
  await Navigator.of(context).push<void>(MaterialPageRoute(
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
