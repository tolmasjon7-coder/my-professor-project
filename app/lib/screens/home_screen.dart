import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../models/content.dart';
import '../widgets/common.dart';
import 'progress_screen.dart';
import 'reading_list_screen.dart';
import 'vocabulary_screen.dart';
import 'writing_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final progress = scope.progress;
    final content = scope.content;

    return ListenableBuilder(
      listenable: progress,
      builder: (context, _) {
        final stage = progress.stage;
        final words = content.wordsFor(stage);
        final due = progress.dueWords(words).length;
        final theme = Theme.of(context);

        return Scaffold(
          appBar: AppBar(
            title: const Text('English with me'),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Chip(
                  avatar: const Icon(Icons.local_fire_department, size: 18),
                  label: Text('${progress.streak}'),
                ),
              ),
            ],
          ),
          body: PageBody(
            children: [
              Text('IELTS Academic Reading & Writing',
                  style: theme.textTheme.headlineSmall),
              const SizedBox(height: 4),
              Text(
                'B2 darajadan Band 9 gacha bosqichma-bosqich.',
                style: theme.textTheme.bodyMedium
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
              const SectionTitle('Your stage',
                  subtitle: 'Hozirgi bandingizga mos bosqichni tanlang'),
              SegmentedButton<Stage>(
                segments: [
                  for (final s in Stage.values)
                    ButtonSegment(value: s, label: Text(s.short)),
                ],
                selected: {stage},
                onSelectionChanged: (sel) => progress.setStage(sel.first),
              ),
              const SizedBox(height: 4),
              Text(stage.long, style: theme.textTheme.bodySmall),
              const SectionTitle('Practise'),
              LayoutBuilder(builder: (context, c) {
                final cards = [
                  _ModuleCard(
                    icon: Icons.menu_book,
                    title: 'Reading',
                    subtitle:
                        '${_plural(content.passagesFor(stage).length, 'passage')} · all IELTS question types',
                    onTap: () => _open(context, const ReadingListScreen()),
                  ),
                  _ModuleCard(
                    icon: Icons.edit_note,
                    title: 'Writing',
                    subtitle:
                        '${_plural(content.lessonsFor(stage).length, 'lesson')} · '
                        '${_plural(content.exercisesFor(stage).length, 'exercise set')} · Task 1 & 2',
                    onTap: () => _open(context, const WritingScreen()),
                  ),
                  _ModuleCard(
                    icon: Icons.style,
                    title: 'Vocabulary & Collocations',
                    subtitle: '${_plural(words.length, 'word')} · $due due today',
                    onTap: () => _open(context, const VocabularyScreen()),
                  ),
                  _ModuleCard(
                    icon: Icons.insights,
                    title: 'Progress',
                    subtitle: 'Words mastered, scores, essays',
                    onTap: () => _open(context, const ProgressScreen()),
                  ),
                ];
                final columns = c.maxWidth > 700 ? 2 : 1;
                const gap = 8.0;
                final width = (c.maxWidth - gap * (columns - 1)) / columns;
                return Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  children: [
                    for (final card in cards)
                      SizedBox(width: width, child: card),
                  ],
                );
              }),
            ],
          ),
        );
      },
    );
  }

  void _open(BuildContext context, Widget screen) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
}

String _plural(int n, String noun) => '$n $noun${n == 1 ? '' : 's'}';

class _ModuleCard extends StatelessWidget {
  const _ModuleCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: scheme.primaryContainer,
                child: Icon(icon, color: scheme.onPrimaryContainer),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 2),
                    Text(subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }
}
