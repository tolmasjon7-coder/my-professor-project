import 'package:material_ui/material_ui.dart';

import '../data/cefr_levels.dart';
import '../models/content.dart';

/// CEFR level badge (A1–C2): always filled with the level's own colour.
/// Where the level comes from (word list, derived or estimate) is told in
/// the tooltip.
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
        'A1' => const Color(0xFFFD7B02), // orange
        'A2' => const Color(0xFF009EA0), // teal
        'B1' => const Color(0xFFF80201), // red
        'B2' => const Color(0xFF037D3F), // green
        'C1' => const Color(0xFF2E60FD), // blue
        _ => const Color(0xFF9F2DA3), // C2: purple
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
          color: color,
          border: Border.all(color: color, width: 1.2),
          borderRadius: BorderRadius.circular(5),
        ),
        child: Text(
          level,
          style: const TextStyle(
            color: Colors.white,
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
  const WordLevelBadge(this.text, {super.key, this.phrase = false, this.atLeast});

  final String text;

  /// Treat [text] as a phrase (its hardest word decides).
  final bool phrase;

  /// The level of the entry a pattern or collocation belongs to: "bottom out
  /// at something" is not easier than "bottom out".
  final String? atLeast;

  @override
  Widget build(BuildContext context) {
    final levels = CefrLevels.instance;
    if (levels == null) return const SizedBox.shrink();
    final info = phrase ? levels.ofPhrase(text, atLeast: atLeast) : levels.ofWord(text);
    return info == null ? const SizedBox.shrink() : LevelBadge.info(info);
  }
}

/// A short key to the badge colours.
class LevelLegend extends StatelessWidget {
  const LevelLegend({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [for (final l in CefrLevels.order) LevelBadge(l)],
        ),
        const SizedBox(height: 6),
        Text(
          'Levels come from the CEFR-J and Octanove word lists; a phrase '
          'takes the level of its hardest word. Press and hold a badge to '
          'see its source.',
          style: theme.textTheme.bodySmall
              ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
        ),
      ],
    );
  }
}
