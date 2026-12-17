import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../models/content.dart';
import '../widgets/common.dart';

class ProgressScreen extends StatelessWidget {
  const ProgressScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final progress = scope.progress;
    final content = scope.content;
    final theme = Theme.of(context);
    final prompts = {for (final p in content.writing.prompts) p.id: p};

    return Scaffold(
      appBar: AppBar(title: const Text('Progress')),
      body: PageBody(
        children: [
          Card(
            child: ListTile(
              leading: const Icon(Icons.local_fire_department),
              title: Text('${progress.streak}-day streak'),
              subtitle: const Text('Har kuni ozgina mashq qilish eng yaxshi natija beradi'),
            ),
          ),
          const SectionTitle('Vocabulary mastered'),
          for (final s in Stage.values)
            Builder(builder: (context) {
              final words = content.wordsFor(s);
              final mastered = progress.masteredCount(words);
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Stage ${s.short}: $mastered / ${words.length}'),
                    const SizedBox(height: 4),
                    LinearProgressIndicator(
                      value: words.isEmpty ? 0 : mastered / words.length,
                    ),
                  ],
                ),
              );
            }),
          const SectionTitle('Reading best scores'),
          for (final p in content.passages)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(p.title),
              subtitle: Text('Stage ${Stage.fromNumber(p.stage).short}'),
              trailing: Text(
                progress.bestScore(p.id) == null
                    ? '—'
                    : '${progress.bestScore(p.id)} / ${p.questions.length}',
                style: theme.textTheme.titleMedium,
              ),
            ),
          const SectionTitle('Essays written'),
          if (progress.drafts.isEmpty)
            const Text('No essays yet. Start one in the Writing section.'),
          for (final d in progress.drafts)
            Card(
              child: ListTile(
                title: Text(prompts[d.promptId]?.type ?? d.promptId),
                subtitle: Text(
                    '${d.words} words · ${d.minutes} min · '
                    '${d.savedAt.day.toString().padLeft(2, '0')}.'
                    '${d.savedAt.month.toString().padLeft(2, '0')}.${d.savedAt.year}'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => Scaffold(
                    appBar: AppBar(title: const Text('Your essay')),
                    body: PageBody(children: [
                      if (prompts[d.promptId] != null)
                        Text(prompts[d.promptId]!.prompt,
                            style: theme.textTheme.titleMedium),
                      const SizedBox(height: 12),
                      SelectableText(d.text,
                          style: theme.textTheme.bodyLarge
                              ?.copyWith(height: 1.5)),
                    ]),
                  ),
                )),
              ),
            ),
        ],
      ),
    );
  }
}
