import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../models/content.dart';
import '../theme.dart';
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
        final done =
            passages.where((p) => scope.progress.bestScore(p.id) != null).length;
        return SectionPage(
          title: 'Reading',
          subtitle: 'IELTS Academic · 60 min · 40 questions',
          children: [
            AppCard(
              color: AppColors.lilac,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const IconBubble(
                        icon: Icons.lightbulb_rounded,
                        color: Color(0xFF7B61C9),
                        background: Colors.white,
                        size: 40,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text('Strategy for Band ${stage.short}',
                            style: theme.textTheme.titleMedium),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Bullets(_tips[stage.number]!,
                      icon: Icons.arrow_right_alt_rounded),
                ],
              ),
            ),
            SectionTitle('Passages',
                subtitle: '$done of ${plural(passages.length, 'passage')} done'
                    ' · about 20 minutes each'),
            for (var i = 0; i < passages.length; i++)
              _PassageCard(passage: passages[i], index: i + 1),
          ],
        );
      },
    );
  }
}

class _PassageCard extends StatelessWidget {
  const _PassageCard({required this.passage, required this.index});

  final Passage passage;
  final int index;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final best = AppScope.of(context).progress.bestScore(passage.id);
    final p = passage;
    return AppCard(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => ReadingPracticeScreen(passage: p)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: best != null ? AppColors.successSoft : AppColors.accentSoft,
              borderRadius: BorderRadius.circular(15),
            ),
            child: best != null
                ? const Icon(Icons.check_rounded, color: AppColors.success)
                : Text('$index',
                    style: theme.textTheme.titleMedium
                        ?.copyWith(color: AppColors.accent)),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(p.title, style: theme.textTheme.titleMedium),
                    ),
                    if (best != null) ...[
                      const SizedBox(width: 8),
                      Tag('$best/${p.questions.length}',
                          color: AppColors.success,
                          background: AppColors.successSoft),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  '${p.topic} · ${p.wordCount} words · '
                  '${p.questions.length} questions',
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [for (final l in p.groupLabels) Tag(l)],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
