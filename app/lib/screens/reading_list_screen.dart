import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../widgets/common.dart';
import 'reading_practice_screen.dart';

class ReadingListScreen extends StatelessWidget {
  const ReadingListScreen({super.key});

  static const _tips = {
    1: [
      'Spend about 20 minutes on each passage: 3–4 minutes skimming, the rest on the questions.',
      'TRUE / FALSE / NOT GIVEN: FALSE means the passage says the opposite; NOT GIVEN means it says nothing about it.',
      'Matching headings: read the first and last sentences of each paragraph and look for its MAIN idea, not a detail.',
      'Answers almost always use paraphrases, not the same words as the passage.',
    ],
    2: [
      'YES / NO / NOT GIVEN tests the writer\'s opinions, not facts. Look for evaluative words (convincing, flawed, regrettably).',
      'Watch hedging (may, appears, remains a subject of debate) – it often decides between TRUE and NOT GIVEN.',
      'Summary completion: decide the word class needed (noun, adjective, verb) before searching.',
      'Never use your background knowledge: only the passage counts.',
    ],
    3: [
      'Distractors repeat passage words but change the meaning – match ideas, not words.',
      'In "writer\'s purpose / attitude" questions, reject options that are too extreme or only partly true.',
      'Separate NO (the writer disagrees) from NOT GIVEN (the writer does not say) with total precision.',
      'Aim to finish all 40 questions in 55 minutes to leave time for checking spelling.',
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
        final theme = Theme.of(context);
        return Scaffold(
          appBar: AppBar(title: Text('Reading · ${stage.short}')),
          body: PageBody(
            children: [
              const SectionTitle('Strategy for this stage',
                  subtitle: 'IELTS Academic Reading · 60 min · 40 questions'),
              Bullets(_tips[stage.number]!, icon: Icons.lightbulb_outline),
              SectionTitle('Passages',
                  subtitle: '${passages.length} passage${passages.length == 1 ? '' : 's'} · about 20 minutes each'),
              for (final p in passages)
                Card(
                  child: InkWell(
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => ReadingPracticeScreen(passage: p),
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(p.title,
                                    style: theme.textTheme.titleMedium),
                              ),
                              if (scope.progress.bestScore(p.id) != null)
                                Text(
                                  '${scope.progress.bestScore(p.id)}/${p.questions.length}',
                                  style: theme.textTheme.titleMedium?.copyWith(
                                      color: theme.colorScheme.primary),
                                ),
                              const Icon(Icons.chevron_right),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${p.topic} · ${p.wordCount} words · '
                            '${p.questions.length} questions',
                            style: theme.textTheme.bodySmall,
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [for (final l in p.groupLabels) Tag(l)],
                          ),
                        ],
                      ),
                    ),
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
