import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../models/content.dart';
import '../widgets/common.dart';
import 'writing_screen.dart';

class LessonScreen extends StatelessWidget {
  const LessonScreen({super.key, required this.lesson});

  final Lesson lesson;

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final theme = Theme.of(context);
    final related = scope.content
        .exercisesFor(Stage.fromNumber(lesson.stage))
        .where((x) => x.task == lesson.task || x.task == 'Both')
        .take(3)
        .toList();

    return Scaffold(
      appBar: AppBar(title: Text(lesson.title)),
      body: PageBody(
        children: [
          Wrap(spacing: 8, children: [
            Tag(lesson.task),
            Tag('Stage ${Stage.fromNumber(lesson.stage).short}'),
          ]),
          const SizedBox(height: 8),
          Text(lesson.titleUz,
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          const SizedBox(height: 8),
          Text(lesson.summary, style: theme.textTheme.titleMedium),
          for (final s in lesson.sections) _section(context, s),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: () async {
              await scope.progress.markLessonDone(lesson.id);
              if (context.mounted) Navigator.of(context).pop();
            },
            icon: const Icon(Icons.check),
            label: const Text('Mark as learned'),
          ),
          if (related.isNotEmpty) ...[
            const SectionTitle('Practise now'),
            for (final x in related)
              Card(
                child: ListTile(
                  leading: const Icon(Icons.task_alt),
                  title: Text(x.title),
                  subtitle: Text('${x.items.length} items'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => openExercise(context, x),
                ),
              ),
          ],
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _section(BuildContext context, LessonSection s) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionTitle(s.heading),
        if (s.text != null)
          SelectableText(s.text!,
              style: theme.textTheme.bodyLarge?.copyWith(height: 1.5)),
        if (s.uz != null) ...[
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.colorScheme.secondaryContainer.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text('🇺🇿 ${s.uz!}'),
          ),
        ],
        if (s.bullets.isNotEmpty) ...[
          const SizedBox(height: 8),
          Bullets(s.bullets, icon: Icons.arrow_right),
        ],
        for (final e in s.examples)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (e.label != null) ...[
                      Tag(e.label!),
                      const SizedBox(height: 6),
                    ],
                    SelectableText(e.text,
                        style: theme.textTheme.bodyLarge
                            ?.copyWith(fontStyle: FontStyle.italic, height: 1.4)),
                    if (e.note != null) ...[
                      const SizedBox(height: 6),
                      Text('→ ${e.note!}',
                          style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.primary)),
                    ],
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}
