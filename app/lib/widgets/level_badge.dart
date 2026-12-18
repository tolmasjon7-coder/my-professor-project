import 'package:material_ui/material_ui.dart';

import '../data/cefr_levels.dart';
import '../models/content.dart';

/// CEFR level badge (A1–C2), coloured like a learner's dictionary. Levels
/// from a CEFR word list are filled; derived or estimated ones are outlined.
class LevelBadge extends StatelessWidget {
  const LevelBadge(this.level, {super.key, this.estimated = false, this.tooltip});

  /// The badge for a level and its source.
  factory LevelBadge.info(LevelInfo info, {Key? key}) => LevelBadge(
        info.level,
        key: key,
        estimated: !CefrLevels.listed(info.source),
        tooltip: CefrLevels.describe(info),
      );

  final String level;
  final bool estimated;
  final String? tooltip;

  static Color colorOf(String level) => switch (level) {
        'A1' || 'A2' => const Color(0xFF3B8C3F),
        'B1' => const Color(0xFF2F8F5B),
        'B2' => const Color(0xFF2F6FB0),
        'C1' => const Color(0xFF8E3FB0),
        _ => const Color(0xFFB0307A),
      };

  @override
  Widget build(BuildContext context) {
    final color = colorOf(level);
    return Tooltip(
      message: tooltip ??
          (estimated ? 'CEFR $level · estimate' : 'CEFR $level'),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
        decoration: BoxDecoration(
          color: estimated ? Colors.transparent : color,
          border: Border.all(color: color, width: 1.2),
          borderRadius: BorderRadius.circular(5),
        ),
        child: Text(
          level,
          style: TextStyle(
            color: estimated ? color : Colors.white,
            fontSize: 11,
            fontWeight: FontWeight.w800,
            height: 1.2,
          ),
        ),
      ),
    );
  }
}

/// The level of one of the app's own entries, with its source.
class EntryLevelBadge extends StatelessWidget {
  const EntryLevelBadge(this.word, {super.key});

  final Word word;

  @override
  Widget build(BuildContext context) {
    final level = word.level;
    if (level == null) return const SizedBox.shrink();
    return LevelBadge.info((level: level, source: word.levelSource ?? 'estimate'));
  }
}

/// The level of any word or phrase, or nothing when it cannot be told.
class WordLevelBadge extends StatelessWidget {
  const WordLevelBadge(this.text, {super.key, this.phrase = false});

  final String text;

  /// Treat [text] as a phrase (its hardest word decides).
  final bool phrase;

  @override
  Widget build(BuildContext context) {
    final levels = CefrLevels.instance;
    if (levels == null) return const SizedBox.shrink();
    final info = phrase ? levels.ofPhrase(text) : levels.ofWord(text);
    return info == null ? const SizedBox.shrink() : LevelBadge.info(info);
  }
}

/// A short key to the badges.
class LevelLegend extends StatelessWidget {
  const LevelLegend({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = theme.textTheme.bodySmall
        ?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    return Wrap(
      spacing: 8,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        const LevelBadge('B2'),
        Text('level from the CEFR-J / Octanove word lists', style: style),
        const LevelBadge('B2', estimated: true),
        Text('a phrase\'s hardest word, or an estimate', style: style),
      ],
    );
  }
}
