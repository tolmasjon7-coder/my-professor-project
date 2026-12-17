import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../widgets/common.dart';
import 'reading_practice_screen.dart';

class ReadingListScreen extends StatelessWidget {
  const ReadingListScreen({super.key});

  static const _tips = {
    1: [
      'Read the questions first, then skim the passage for its general idea.',
      'True / False / Not Given: FALSE means the text says the opposite; NOT GIVEN means the text says nothing.',
      'Answers almost always use paraphrases, not the same words as the passage.',
    ],
    2: [
      'Watch for hedging words (may, appears, suggests, remains a subject of debate). They often decide the answer.',
      'Strong words in a statement (always, proved, only) are a warning sign.',
      'Never use your own background knowledge: only the passage counts.',
    ],
    3: [
      'Track the writer\'s attitude: words like naive, reasonable, ironically show their view.',
      'In multiple choice, reject options that are too extreme or only partly true.',
      'Aim to finish 40 questions in 55 minutes to leave time for checking.',
    ],
  };

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    return ListenableBuilder(
      listenable: scope.progress,
      builder: (context, _) {
        final stage = scope.progress.stage;
        final passages = scope.content.passagesFor(stage);
        return Scaffold(
          appBar: AppBar(title: Text('Reading · ${stage.short}')),
          body: PageBody(
            children: [
              const SectionTitle('Strategy for this stage'),
              Bullets(_tips[stage.number]!, icon: Icons.lightbulb_outline),
              const SectionTitle('Passages'),
              for (final p in passages)
                Card(
                  child: ListTile(
                    title: Text(p.title),
                    subtitle: Text(
                      '${p.skill}\n${p.questions.length} questions'
                      '${scope.progress.bestScore(p.id) != null ? ' · best ${scope.progress.bestScore(p.id)}/${p.questions.length}' : ''}',
                    ),
                    isThreeLine: true,
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => ReadingPracticeScreen(passage: p),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
