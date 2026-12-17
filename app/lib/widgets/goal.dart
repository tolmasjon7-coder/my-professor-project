import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../data/progress_store.dart';
import '../theme.dart';
import 'common.dart';
import 'fx.dart';

/// Daily XP goal ring with the learner's level.
class DailyGoalCard extends StatelessWidget {
  const DailyGoalCard({super.key});

  @override
  Widget build(BuildContext context) {
    final progress = AppScope.of(context).progress;
    final theme = Theme.of(context);
    return ListenableBuilder(
      listenable: progress,
      builder: (context, _) {
        final xp = progress.xpToday;
        final goal = progress.dailyGoal;
        final reached = xp >= goal;
        final lv = progress.level;
        return AppCard(
          onTap: () => showGoalPicker(context),
          child: Row(
            children: [
              ScoreRing(
                value: goal == 0 ? 0 : xp / goal,
                size: 76,
                stroke: 9,
                color: reached ? AppColors.success : AppColors.accent,
                child: reached
                    ? const Icon(Icons.check_rounded,
                        color: AppColors.success, size: 30)
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('$xp',
                              style: theme.textTheme.titleLarge
                                  ?.copyWith(fontWeight: FontWeight.w800)),
                          Text('/ $goal',
                              style: theme.textTheme.labelSmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant)),
                        ],
                      ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            reached ? 'Daily goal reached!' : 'Daily goal',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleMedium,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Icon(Icons.edit_rounded,
                            size: 16,
                            color: theme.colorScheme.onSurfaceVariant),
                      ],
                    ),
                    Text(
                      reached
                          ? '$xp XP today · come back tomorrow'
                          : '${goal - xp} XP to go today',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Tag('Level ${lv.level}',
                            color: Colors.white, background: AppColors.ink),
                        Text('${lv.into} / ${lv.need} XP',
                            style: theme.textTheme.labelSmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant)),
                      ],
                    ),
                    const SizedBox(height: 6),
                    LinearProgressIndicator(
                      value: lv.into / lv.need,
                      color: Accents.lilac.$1,
                      backgroundColor: Accents.lilac.$2,
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

Future<void> showGoalPicker(BuildContext context) {
  final progress = AppScope.of(context).progress;
  const labels = {30: 'Casual', 50: 'Regular', 100: 'Serious', 150: 'Intense'};
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    backgroundColor: Theme.of(context).colorScheme.surface,
    constraints: const BoxConstraints(maxWidth: 560),
    builder: (context) {
      final theme = Theme.of(context);
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Daily goal', style: theme.textTheme.titleLarge),
              const SizedBox(height: 4),
              Text(
                'Earn XP for every right answer (10), reviewed word (5), '
                'passage (5 per answer + 20) and lesson (30).',
                style: theme.textTheme.bodyMedium
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
              const SizedBox(height: 14),
              for (final g in ProgressStore.goalOptions)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Material(
                    color: progress.dailyGoal == g
                        ? theme.colorScheme.primaryContainer
                        : theme.colorScheme.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(18),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: () {
                        progress.setDailyGoal(g);
                        Navigator.of(context).pop();
                      },
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          children: [
                            const IconBubble(
                                icon: Icons.bolt_rounded, size: 40),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Text(labels[g] ?? '$g',
                                  style: theme.textTheme.titleMedium),
                            ),
                            Text('$g XP / day',
                                style: theme.textTheme.labelLarge),
                            if (progress.dailyGoal == g) ...[
                              const SizedBox(width: 8),
                              const Icon(Icons.check_circle,
                                  color: AppColors.accent),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    },
  );
}
