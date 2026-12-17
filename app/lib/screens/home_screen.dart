import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../models/content.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/goal.dart';
import 'app_shell.dart';
import 'lesson_screen.dart';
import 'progress_screen.dart';
import 'reading_list_screen.dart';
import 'reading_practice_screen.dart';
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
        final due = progress.dueWords(words);
        final passages = content.passagesFor(stage);
        final lessons = content.lessonsFor(stage);
        final exercises = content.exercisesFor(stage);
        final passagesDone =
            passages.where((p) => progress.bestScore(p.id) != null).toList();
        final lessonsDone =
            progress.lessonsDoneCount(lessons.map((l) => l.id));
        final exercisesDone =
            exercises.where((x) => progress.exerciseBest(x.id) != null).length;
        final mastered = progress.masteredCount(words);

        int? readingPct;
        if (passagesDone.isNotEmpty) {
          var got = 0, total = 0;
          for (final p in passagesDone) {
            got += progress.bestScore(p.id)!;
            total += p.questions.length;
          }
          readingPct = (got * 100 / total).round();
        }

        Passage? nextPassage;
        for (final p in passages) {
          if (progress.bestScore(p.id) == null) {
            nextPassage = p;
            break;
          }
        }
        Lesson? nextLesson;
        for (final l in lessons) {
          if (!progress.lessonDone(l.id)) {
            nextLesson = l;
            break;
          }
        }

        final hero = _HeroCard(
          stage: stage,
          streak: progress.streak,
          stats: [
            ('Words', '$mastered', 'mastered'),
            ('Reading', readingPct == null ? '–' : '$readingPct%', 'average'),
            ('Lessons', '$lessonsDone/${lessons.length}', 'learned'),
            ('Streak', '${progress.streak}', progress.streak == 1 ? 'day' : 'days'),
          ],
        );

        final today = Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _ActionPill(
              icon: Icons.style_rounded,
              label: due.isEmpty
                  ? 'No words due'
                  : '${plural(due.length, 'word')} to review',
              highlighted: due.isNotEmpty,
              onTap: due.isEmpty
                  ? null
                  : () => openFlashcards(context, due.take(20).toList()),
            ),
            if (nextPassage != null)
              _ActionPill(
                icon: Icons.menu_book_rounded,
                label: 'Read: ${nextPassage.title}',
                onTap: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) =>
                        ReadingPracticeScreen(passage: nextPassage!))),
              ),
            if (nextLesson != null)
              _ActionPill(
                icon: Icons.edit_note_rounded,
                label: 'Learn: ${nextLesson.title}',
                onTap: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => LessonScreen(lesson: nextLesson!))),
              ),
          ],
        );

        final tiles = [
          _SectionTile(
            title: 'Reading',
            subtitle: 'All question types',
            icon: Icons.menu_book_rounded,
            accent: Accents.orange,
            done: passagesDone.length,
            total: passages.length,
            unit: 'passages',
            onTap: () => goToTab(
                context, AppTab.reading, () => const ReadingListScreen()),
          ),
          _SectionTile(
            title: 'Writing',
            subtitle: 'Task 1 & Task 2',
            icon: Icons.edit_note_rounded,
            accent: Accents.lilac,
            done: lessonsDone + exercisesDone,
            total: lessons.length + exercises.length,
            unit: 'done',
            onTap: () =>
                goToTab(context, AppTab.writing, () => const WritingScreen()),
          ),
          _SectionTile(
            title: 'Vocabulary',
            subtitle: '${due.length} due today',
            icon: Icons.style_rounded,
            accent: Accents.blue,
            done: mastered,
            total: words.length,
            unit: 'words',
            onTap: () => goToTab(
                context, AppTab.words, () => const VocabularyScreen()),
          ),
          _SectionTile(
            title: 'Progress',
            subtitle: 'Activity & scores',
            icon: Icons.insights_rounded,
            accent: Accents.green,
            done: progress.recentXp().fold(0, (a, b) => a + b),
            total: null,
            week: progress.recentXp(),
            unit: 'XP this week',
            onTap: () => goToTab(
                context, AppTab.progress, () => const ProgressScreen()),
          ),
        ];

        return Scaffold(
          backgroundColor: Colors.transparent,
          body: SafeArea(
            bottom: false,
            child: PageBody(
              children: [
                const PageHeader(
                  eyebrow: 'Welcome back 👋',
                  title: 'English with me',
                ),
                hero,
                const SizedBox(height: 6),
                const DailyGoalCard(),
                const SectionTitle('Today',
                    subtitle: 'Pick up where you left off'),
                today,
                const SectionTitle('Sections'),
                ResponsiveGrid(minItemWidth: 165, children: tiles),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _HeroCard extends StatelessWidget {
  const _HeroCard(
      {required this.stage, required this.streak, required this.stats});

  final Stage stage;
  final int streak;
  final List<(String, String, String)> stats;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.only(top: 4),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: AppColors.heroGradient,
        borderRadius: BorderRadius.circular(30),
        boxShadow: softShadow(context),
      ),
      child: LayoutBuilder(builder: (context, c) {
        final wide = c.maxWidth > 640;
        final headline = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                _GlassTag(text: 'IELTS Academic'),
                _GlassTag(text: 'Reading & Writing'),
              ],
            ),
            const SizedBox(height: 18),
            Text('Your goal',
                style: theme.textTheme.bodyMedium
                    ?.copyWith(color: AppColors.inkSoft)),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                'Band ${stage.short}',
                maxLines: 1,
                style: theme.textTheme.displaySmall?.copyWith(
                    color: AppColors.ink,
                    fontWeight: FontWeight.w800,
                    fontSize: wide ? 46 : 40),
              ),
            ),
            const SizedBox(height: 4),
            Text(stage.long,
                style: theme.textTheme.bodyMedium
                    ?.copyWith(color: AppColors.inkSoft)),
          ],
        );
        final statsRow = ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: Colors.white.withValues(alpha: 0.6)),
            ),
            child: LayoutBuilder(builder: (context, sc) {
              // With large text, show the four stats as a 2 × 2 grid.
              final textScale =
                  MediaQuery.textScalerOf(context).scale(10) / 10;
              if (sc.maxWidth / 4 / textScale >= 72) {
                return Row(
                  children: [
                    for (var i = 0; i < stats.length; i++) ...[
                      if (i > 0)
                        Container(
                            width: 1,
                            height: 34,
                            color: AppColors.ink.withValues(alpha: 0.08)),
                      Expanded(child: _Stat(stat: stats[i])),
                    ],
                  ],
                );
              }
              return Column(
                children: [
                  for (var r = 0; r < stats.length; r += 2) ...[
                    if (r > 0) const SizedBox(height: 12),
                    Row(
                      children: [
                        for (var i = r; i < r + 2 && i < stats.length; i++)
                          Expanded(child: _Stat(stat: stats[i])),
                      ],
                    ),
                  ],
                ],
              );
            }),
          ),
        );
        if (wide) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(flex: 5, child: headline),
              const SizedBox(width: 20),
              Expanded(flex: 6, child: statsRow),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [headline, const SizedBox(height: 18), statsRow],
        );
      }),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.stat});

  final (String, String, String) stat;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Text(stat.$1,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall
                ?.copyWith(color: AppColors.inkSoft)),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(stat.$2,
              style: theme.textTheme.titleLarge?.copyWith(
                  color: AppColors.ink, fontWeight: FontWeight.w700)),
        ),
        Text(stat.$3,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall
                ?.copyWith(color: AppColors.muted)),
      ],
    );
  }
}

class _GlassTag extends StatelessWidget {
  const _GlassTag({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(text,
          style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.ink)),
    );
  }
}

class _ActionPill extends StatelessWidget {
  const _ActionPill({
    required this.icon,
    required this.label,
    this.onTap,
    this.highlighted = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fg = highlighted ? Colors.white : theme.colorScheme.onSurface;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 340),
      child: Material(
        color: highlighted ? AppColors.ink : theme.colorScheme.surface,
        shape: StadiumBorder(
          side: highlighted
              ? BorderSide.none
              : BorderSide(color: theme.colorScheme.outlineVariant),
        ),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(6, 6, 16, 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: highlighted
                        ? AppColors.accent
                        : theme.colorScheme.primaryContainer,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon,
                      size: 17,
                      color: highlighted ? Colors.white : AppColors.accent),
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: Text(label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelLarge?.copyWith(color: fg)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionTile extends StatelessWidget {
  const _SectionTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.accent,
    required this.done,
    required this.total,
    required this.unit,
    required this.onTap,
    this.week,
  });

  final List<int>? week;

  final String title;
  final String subtitle;
  final IconData icon;
  final (Color, Color) accent;
  final int done;
  final int? total;
  final String unit;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconBubble(icon: icon, color: accent.$1, background: accent.$2),
              const Spacer(),
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: theme.colorScheme.outlineVariant),
                ),
                child: const Icon(Icons.arrow_outward_rounded, size: 18),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium),
          Text(subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text('$done',
                  style: theme.textTheme.headlineMedium
                      ?.copyWith(fontWeight: FontWeight.w700)),
              if (total != null)
                Text(' / $total',
                    style: theme.textTheme.titleMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant)),
              const SizedBox(width: 6),
              Flexible(
                child: Text(unit,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (total != null)
            LinearProgressIndicator(
              value: total == 0 ? 0 : done / total!,
              color: accent.$1,
              backgroundColor: accent.$2,
            )
          else
            Row(
              children: [
                for (var i = 0; i < (week ?? const []).length; i++) ...[
                  if (i > 0) const SizedBox(width: 4),
                  Expanded(
                    child: Container(
                      height: 6,
                      decoration: BoxDecoration(
                        color: week![i] > 0 ? accent.$1 : accent.$2,
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                  ),
                ],
              ],
            ),
        ],
      ),
    );
  }
}
