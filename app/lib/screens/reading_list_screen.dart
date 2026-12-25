import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../models/content.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'reading_practice_screen.dart';
import 'writing_screen.dart';

/// The sections of the Reading page that can be opened on their own.
enum ReadingPart {
  skills('Exam skills'),
  band67('Band 6–7', Stage.s1),
  band78('Band 7–8', Stage.s2),
  band89('Band 8–9', Stage.s3),
  tips('Strategy tips');

  const ReadingPart(this.title, [this.stage]);
  final String title;
  final Stage? stage;
}

/// All practice passages, grouped by level from Band 6–7 to Band 8–9.
///
/// With [part] it shows one section only (opened from the home page).
class ReadingListScreen extends StatelessWidget {
  const ReadingListScreen({super.key, this.part});

  final ReadingPart? part;

  /// Advice that holds for every passage.
  static const _generalTips = [
    'Spend about 20 minutes on each passage: 3–4 minutes skimming, the rest on the questions.',
    'Answers almost always use paraphrases, not the same words as the passage.',
    'Never use your background knowledge: only the passage counts.',
    'In a full test, aim to finish all 40 questions in 55 minutes to leave time for checking spelling.',
  ];

  /// What to focus on at each level.
  static const _levelTips = {
    Stage.s1: [
      'TRUE / FALSE / NOT GIVEN: FALSE means the passage says the opposite; NOT GIVEN means it says nothing about it.',
      'Matching headings: read the first and last sentences of each paragraph and look for its MAIN idea, not a detail.',
    ],
    Stage.s2: [
      'YES / NO / NOT GIVEN tests the writer\'s opinions, not facts. Look for evaluative words (convincing, flawed, regrettably).',
      'Watch hedging (may, appears, remains a subject of debate) – it often decides between TRUE and NOT GIVEN.',
      'Summary completion: decide the word class needed (noun, adjective, verb) before searching.',
    ],
    Stage.s3: [
      'Distractors repeat passage words but change the meaning – match ideas, not words.',
      'In "writer\'s purpose / attitude" questions, reject options that are too extreme or only partly true.',
      'Separate NO (the writer disagrees) from NOT GIVEN (the writer does not say) with total precision.',
    ],
  };

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    return ListenableBuilder(
      listenable: scope.progress,
      builder: (context, _) {
        final progress = scope.progress;
        final byLevel = {
          for (final s in Stage.values) s: <Passage>[],
        };
        for (final p in scope.content.passages) {
          byLevel[Stage.fromNumber(p.stage)]!.add(p);
        }
        final total = scope.content.passages.length;
        final done = scope.content.passages
            .where((p) => progress.bestScore(p.id) != null)
            .length;
        var index = 0;
        final numbers = {
          for (final ps in byLevel.values)
            for (final p in ps) p.id: ++index,
        };
        bool shows(ReadingPart p) => part == null || part == p;
        return SectionPage(
          title: part?.title ?? 'Reading',
          subtitle: 'IELTS Academic · 60 min · 40 questions',
          children: [
            if (shows(ReadingPart.tips))
              _TipsCard(
                title: 'Reading strategy',
                subtitle: '$done of ${plural(total, 'passage')} done · '
                    'from Band 6–7 to Band 8–9',
                tips: _generalTips,
              ),
            if (part == ReadingPart.tips)
              for (final s in Stage.values)
                _TipsCard(
                  title: 'Focus at Band ${s.short}',
                  tips: _levelTips[s]!,
                  compact: true,
                ),
            if (shows(ReadingPart.skills) &&
                scope.content.readingSkills.isNotEmpty) ...[
              SectionTitle(
                'Exam skills',
                subtitle: 'Short drills on paraphrase and True / False / '
                    'Not Given logic, the skills most marks depend on',
              ),
              ResponsiveGrid(
                minItemWidth: 300,
                maxColumns: 3,
                children: [
                  for (final x in scope.content.readingSkills)
                    _SkillCard(
                        exercise: x, best: progress.exerciseBest(x.id)),
                ],
              ),
            ],
            if (total == 0) const Text('No passages yet.'),
            for (final entry in byLevel.entries)
              if (entry.value.isNotEmpty &&
                  (part == null || part!.stage == entry.key)) ...[
                SectionTitle(
                  entry.key.long,
                  subtitle: '${plural(entry.value.length, 'passage')} · '
                      '${entry.value.where((p) => progress.bestScore(p.id) != null).length}'
                      ' done · about 20 minutes each',
                ),
                _TipsCard(
                  title: 'Focus at Band ${entry.key.short}',
                  tips: _levelTips[entry.key]!,
                  compact: true,
                ),
                for (final p in entry.value)
                  _PassageCard(passage: p, index: numbers[p.id]!),
              ],
          ],
        );
      },
    );
  }
}

class _TipsCard extends StatelessWidget {
  const _TipsCard({
    required this.title,
    required this.tips,
    this.subtitle,
    this.compact = false,
  });

  final String title;
  final String? subtitle;
  final List<String> tips;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      color: AppColors.lilac,
      padding: EdgeInsets.all(compact ? 14 : 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconBubble(
                icon: compact
                    ? Icons.center_focus_strong_rounded
                    : Icons.lightbulb_rounded,
                color: Accents.lilac.$1,
                background: Colors.white,
                size: compact ? 32 : 40,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: compact
                            ? theme.textTheme.titleSmall
                            : theme.textTheme.titleMedium),
                    if (subtitle != null)
                      Text(subtitle!,
                          style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant)),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: compact ? 6 : 10),
          Bullets(tips, icon: Icons.arrow_right_alt_rounded),
        ],
      ),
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


class _SkillCard extends StatelessWidget {
  const _SkillCard({required this.exercise, required this.best});

  final Exercise exercise;
  final int? best;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final x = exercise;
    final paraphrase = x.id.contains('para');
    final accent = best != null
        ? Accents.green
        : paraphrase
            ? Accents.blue
            : Accents.lilac;
    return AppCard(
      onTap: () => openExercise(context, x),
      child: Row(children: [
        IconBubble(
          icon: best != null
              ? Icons.check_rounded
              : paraphrase
                  ? Icons.swap_horiz_rounded
                  : Icons.rule_rounded,
          color: accent.$1,
          background: accent.$2,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(x.title, style: theme.textTheme.titleSmall),
              const SizedBox(height: 2),
              Text(
                'Band ${Stage.fromNumber(x.stage).short} · '
                '${x.items.length} items'
                '${best != null ? ' · best $best/${x.items.length}' : ''}',
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
              if (best != null && x.items.isNotEmpty) ...[
                const SizedBox(height: 6),
                LinearProgressIndicator(
                  value: best! / x.items.length,
                  color: accent.$1,
                  backgroundColor: accent.$1.withValues(alpha: 0.15),
                ),
              ],
            ],
          ),
        ),
      ]),
    );
  }
}
