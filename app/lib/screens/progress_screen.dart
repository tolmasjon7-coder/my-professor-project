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

    Widget bar(String label, int done, int total) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('$label: $done / $total'),
              const SizedBox(height: 4),
              LinearProgressIndicator(value: total == 0 ? 0 : done / total),
            ],
          ),
        );

    final quizPct = progress.quizAnswered == 0
        ? null
        : (progress.quizCorrect * 100 / progress.quizAnswered).round();

    return Scaffold(
      appBar: AppBar(title: const Text('Progress')),
      body: PageBody(
        children: [
          Card(
            child: ListTile(
              leading: const Icon(Icons.local_fire_department),
              title: Text('${progress.streak}-day streak'),
              subtitle: const Text(
                  'Har kuni ozgina mashq qilish eng yaxshi natija beradi'),
            ),
          ),
          if (quizPct != null)
            Card(
              child: ListTile(
                leading: const Icon(Icons.quiz),
                title: Text('Vocabulary quizzes: $quizPct% correct'),
                subtitle: Text('${progress.quizAnswered} answers in total'),
              ),
            ),
          for (final s in Stage.values) ...[
            SectionTitle('Stage ${s.short}', subtitle: s.long),
            bar('Words mastered', progress.masteredCount(content.wordsFor(s)),
                content.wordsFor(s).length),
            bar(
                'Reading passages done',
                content.passagesFor(s)
                    .where((p) => progress.bestScore(p.id) != null)
                    .length,
                content.passagesFor(s).length),
            bar(
                'Writing lessons learned',
                progress.lessonsDoneCount(content.lessonsFor(s).map((l) => l.id)),
                content.lessonsFor(s).length),
            bar(
                'Writing exercise sets done',
                content.exercisesFor(s)
                    .where((x) => progress.exerciseBest(x.id) != null)
                    .length,
                content.exercisesFor(s).length),
          ],
          const SectionTitle('Reading scores'),
          for (final p in content.passages)
            if (progress.bestScore(p.id) != null)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(p.title),
                subtitle: Text('Stage ${Stage.fromNumber(p.stage).short}'),
                trailing: Text(
                  '${progress.bestScore(p.id)} / ${p.questions.length}',
                  style: theme.textTheme.titleMedium,
                ),
              ),
          if (content.passages.every((p) => progress.bestScore(p.id) == null))
            const Text('No passages completed yet.'),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}
