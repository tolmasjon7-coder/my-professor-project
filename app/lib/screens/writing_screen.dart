import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../models/content.dart';
import '../widgets/common.dart';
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

        return Scaffold(
          appBar: AppBar(title: Text('Writing · ${stage.short}')),
          body: PageBody(
            children: [
              Text(
                'Learn how ${stage == Stage.s3 ? 'Band 9' : 'Band ${stage.number + 6}+'} writers structure ideas, choose '
                'vocabulary and collocations, and build sentences.',
                style: theme.textTheme.bodyLarge,
              ),
              Text(
                'Yuqori band uchun qanday yozishni darslar va mashqlar orqali o\'rganing.',
                style: theme.textTheme.bodyMedium
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
              const SizedBox(height: 12),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'All', label: Text('All')),
                  ButtonSegment(value: 'Task 1', label: Text('Task 1')),
                  ButtonSegment(value: 'Task 2', label: Text('Task 2')),
                ],
                selected: {_task},
                onSelectionChanged: (s) => setState(() => _task = s.first),
              ),
              const SizedBox(height: 8),
              Card(
                color: theme.colorScheme.tertiaryContainer,
                child: ListTile(
                  leading: const Icon(Icons.psychology_alt),
                  title: const Text('Memorise writing vocabulary'),
                  subtitle: const Text(
                      'Quizzes and spaced repetition for words & collocations'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => const VocabularyScreen())),
                ),
              ),
              SectionTitle('Lessons',
                  subtitle:
                      '${progress.lessonsDoneCount(lessons.map((l) => l.id))} / ${lessons.length} completed'),
              if (lessons.isEmpty) const Text('No lessons for this filter yet.'),
              for (final l in lessons)
                Card(
                  child: ListTile(
                    leading: Icon(
                      progress.lessonDone(l.id)
                          ? Icons.check_circle
                          : Icons.menu_book_outlined,
                      color: progress.lessonDone(l.id) ? Colors.green : null,
                    ),
                    title: Text(l.title),
                    subtitle: Text('${l.task} · ${l.titleUz}'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => LessonScreen(lesson: l))),
                  ),
                ),
              SectionTitle('Exercises',
                  subtitle: '${exercises.length} sets · instant feedback'),
              if (exercises.isEmpty)
                const Text('No exercises for this filter yet.'),
              for (final x in exercises)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.task_alt),
                    title: Text(x.title),
                    subtitle: Text(
                        '${x.task} · ${x.items.length} items'
                        '${progress.exerciseBest(x.id) != null ? ' · best ${progress.exerciseBest(x.id)}/${x.items.length}' : ''}'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => openExercise(context, x),
                  ),
                ),
              const SizedBox(height: 24),
            ],
          ),
        );
      },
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
      onFinished: (score, total) =>
          progress.saveExerciseScore(x.id, score, total),
    ),
  ));
}
