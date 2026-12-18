import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../data/progress_store.dart';
import '../models/content.dart';
import '../theme.dart';
import '../widgets/level_badge.dart';
import '../widgets/common.dart';
import '../widgets/fx.dart';
import '../zoom.dart';

/// Spaced-repetition review: see the word, recall it, flip the card and
/// grade how well you remembered it (Again / Hard / Good / Easy).
class FlashcardsScreen extends StatefulWidget {
  const FlashcardsScreen({super.key, required this.words});

  final List<Word> words;

  @override
  State<FlashcardsScreen> createState() => _FlashcardsScreenState();
}

class _FlashcardsScreenState extends State<FlashcardsScreen>
    with SingleTickerProviderStateMixin {
  late final List<Word> _queue = List.of(widget.words);
  late final int _uniqueCount = widget.words.length;
  final Set<String> _requeued = {};
  final Set<String> _knownKeys = {};
  int _index = 0;
  int _again = 0;
  int _xp = 0;
  bool _busy = false;
  final _focus = FocusNode();

  late final AnimationController _flip = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 450));

  bool get _revealed => _flip.value >= 0.5;
  bool get _done => _index >= _queue.length;

  @override
  void dispose() {
    _flip.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _toggleFlip() {
    if (_done) return;
    if (_flip.status == AnimationStatus.completed ||
        _flip.status == AnimationStatus.forward) {
      _flip.reverse();
    } else {
      _flip.forward();
    }
  }

  Future<void> _grade(ReviewGrade g) async {
    if (_done || !_revealed || _busy) return;
    _busy = true;
    final w = _queue[_index];
    await AppScope.of(context).progress.grade(w, g);
    if (!mounted) return;
    setState(() {
      if (g == ReviewGrade.again) {
        _again++;
        _xp += ProgressStore.xpReviewAgain;
        if (_requeued.add(w.key)) _queue.add(w);
      } else {
        _xp += ProgressStore.xpReviewKnown;
        _knownKeys.add(w.key);
      }
      _index++;
    });
    _flip.value = 0;
    _busy = false;
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent e) {
    if (e is! KeyDownEvent) return KeyEventResult.ignored;
    final k = e.logicalKey;
    if (k == LogicalKeyboardKey.space || k == LogicalKeyboardKey.enter) {
      _toggleFlip();
      return KeyEventResult.handled;
    }
    const keys = [
      LogicalKeyboardKey.digit1,
      LogicalKeyboardKey.digit2,
      LogicalKeyboardKey.digit3,
      LogicalKeyboardKey.digit4,
    ];
    final i = keys.indexOf(k);
    if (i >= 0 && _revealed) {
      _grade(ReviewGrade.values[i]);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Focus(
      focusNode: _focus,
      autofocus: true,
      onKeyEvent: _onKey,
      child: Scaffold(
        appBar: AppBar(
          title: Text(_done ? 'Review complete' : 'Flashcards'),
          actions: const [ZoomButton(), SizedBox(width: 8)],
        ),
        body: _done
            ? _summary(context)
            : PageBody(
                maxWidth: 640,
                children: [
                  _header(theme),
                  const SizedBox(height: 16),
                  GestureDetector(
                    onTap: _toggleFlip,
                    child: AnimatedBuilder(
                      animation: _flip,
                      builder: (context, _) => _flipCard(context),
                    ),
                  ),
                  const SizedBox(height: 16),
                  AnimatedBuilder(
                    animation: _flip,
                    builder: (context, _) => AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      child: _revealed
                          ? _gradeButtons(context, _queue[_index])
                          : FilledButton.icon(
                              key: const ValueKey('show'),
                              onPressed: _toggleFlip,
                              icon: const Icon(Icons.flip_rounded),
                              label: const Text('Show answer'),
                            ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Tip: Space flips the card · keys 1–4 grade it',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _header(ThemeData theme) {
    final total = _queue.length;
    return Column(
      children: [
        Row(
          children: [
            Text('${_index + 1} / $total',
                style: theme.textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700)),
            const Spacer(),
            _CountPill(
              icon: Icons.replay_rounded,
              color: AppColors.error,
              background: AppColors.errorSoft,
              value: _again,
            ),
            const SizedBox(width: 8),
            _CountPill(
              icon: Icons.check_rounded,
              color: AppColors.success,
              background: AppColors.successSoft,
              value: _knownKeys.length,
            ),
          ],
        ),
        const SizedBox(height: 10),
        TweenAnimationBuilder<double>(
          tween: Tween(end: total == 0 ? 0 : _index / total),
          duration: const Duration(milliseconds: 350),
          builder: (context, v, _) => LinearProgressIndicator(
            value: v,
            minHeight: 10,
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ],
    );
  }

  Widget _flipCard(BuildContext context) {
    final w = _queue[_index];
    final angle = _flip.value * pi;
    final showBack = angle > pi / 2;
    final face = showBack ? _back(context, w) : _front(context, w);
    return Transform(
      alignment: Alignment.center,
      transform: Matrix4.identity()
        ..setEntry(3, 2, 0.0012)
        ..rotateY(angle),
      child: Transform(
        alignment: Alignment.center,
        transform: Matrix4.identity()..rotateY(showBack ? pi : 0),
        child: Container(
          constraints: const BoxConstraints(minHeight: 320),
          width: double.infinity,
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: showBack ? Theme.of(context).colorScheme.surface : null,
            gradient: showBack ? null : AppColors.heroGradient,
            borderRadius: BorderRadius.circular(30),
            boxShadow: softShadow(context, strength: 1.2),
          ),
          child: face,
        ),
      ),
    );
  }

  Widget _front(BuildContext context, Word w) {
    final theme = Theme.of(context);
    final progress = AppScope.of(context).progress;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const SizedBox(height: 30),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Tag(w.pos,
                color: AppColors.ink,
                background: Colors.white.withValues(alpha: 0.6)),
            if (w.level != null) ...[
              const SizedBox(width: 6),
              EntryLevelBadge(w),
            ],
          ],
        ),
        const SizedBox(height: 16),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(w.word,
              textAlign: TextAlign.center,
              style: theme.textTheme.displaySmall?.copyWith(
                  color: AppColors.ink, fontWeight: FontWeight.w800)),
        ),
        const SizedBox(height: 10),
        Text(progress.statusOf(w),
            textAlign: TextAlign.center,
            style:
                theme.textTheme.bodyMedium?.copyWith(color: AppColors.inkSoft)),
        const SizedBox(height: 28),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.55),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.touch_app_rounded,
                  size: 18, color: AppColors.ink),
              const SizedBox(width: 6),
              Flexible(
                child: Text('Recall the meaning · tap to reveal',
                    style: theme.textTheme.labelLarge
                        ?.copyWith(color: AppColors.ink)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
      ],
    );
  }

  Widget _back(BuildContext context, Word w) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    Widget label(String t) => Padding(
          padding: const EdgeInsets.only(top: 16, bottom: 6),
          child: Text(t.toUpperCase(),
              style: theme.textTheme.labelSmall?.copyWith(
                  letterSpacing: 1.1,
                  color: AppColors.accent,
                  fontWeight: FontWeight.w700)),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Flexible(
              child: Text(w.word,
                  style: theme.textTheme.headlineSmall
                      ?.copyWith(fontWeight: FontWeight.w800)),
            ),
            const SizedBox(width: 8),
            Tag(w.pos),
            if (w.level != null) ...[
              const SizedBox(width: 6),
              EntryLevelBadge(w),
            ],
          ],
        ),
        const SizedBox(height: 8),
        Text(w.definition,
            style: theme.textTheme.bodyLarge?.copyWith(height: 1.45)),
        if (w.collocations.isNotEmpty) ...[
          label('Collocations'),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final c in w.collocations)
                Tag(c,
                    color: AppColors.accentInk,
                    background: AppColors.accentSoft),
            ],
          ),
        ],
        label('Example'),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(14),
            border: const Border(
                left: BorderSide(color: AppColors.accent, width: 3)),
          ),
          child: Text.rich(
            TextSpan(children: _boldWord(w.example, w.word)),
            style: theme.textTheme.bodyMedium
                ?.copyWith(fontStyle: FontStyle.italic, height: 1.45),
          ),
        ),
        if (w.synonyms.isNotEmpty) ...[
          label('Synonyms'),
          Text(w.synonyms.join(' · '),
              style: theme.textTheme.bodyMedium?.copyWith(color: muted)),
        ],
      ],
    );
  }

  Widget _gradeButtons(BuildContext context, Word w) {
    final progress = AppScope.of(context).progress;
    String caption(ReviewGrade g) {
      final d = progress.daysAfter(w, g);
      return d <= 0 ? 'now' : '${d}d';
    }

    const colors = {
      ReviewGrade.again: (AppColors.error, AppColors.errorSoft),
      ReviewGrade.hard: (Color(0xFFD9731A), Color(0xFFFFEBD6)),
      ReviewGrade.good: (AppColors.inkSoft, AppColors.cool),
      ReviewGrade.easy: (AppColors.success, AppColors.successSoft),
    };
    return Row(
      key: const ValueKey('grades'),
      children: [
        for (final g in ReviewGrade.values) ...[
          if (g != ReviewGrade.again) const SizedBox(width: 8),
          Expanded(
            child: _GradeButton(
              label: g.label,
              caption: caption(g),
              color: colors[g]!.$1,
              background: colors[g]!.$2,
              onTap: () => _grade(g),
            ),
          ),
        ],
      ],
    );
  }

  Widget _summary(BuildContext context) {
    final theme = Theme.of(context);
    final known = _knownKeys.length;
    final pct = _uniqueCount == 0 ? 0.0 : known / _uniqueCount;
    return ConfettiBurst(
      play: pct >= 0.7,
      child: PageBody(
        maxWidth: 640,
        children: [
          const SizedBox(height: 8),
          ResultHeader(
            correct: known,
            total: _uniqueCount,
            title: 'Review complete',
            message: 'Words you found hard will come back soon. Words you '
                'knew return after longer and longer intervals.',
            xp: _xp,
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _SummaryStat(
                  icon: Icons.style_rounded,
                  accent: Accents.blue,
                  value: '$_uniqueCount',
                  label: 'words reviewed',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _SummaryStat(
                  icon: Icons.check_circle_rounded,
                  accent: Accents.green,
                  value: '$known',
                  label: 'remembered',
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            resultTitle(pct),
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Done'),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

/// Splits [text] so that the first occurrence of [word] (or its stem) is bold.
List<TextSpan> _boldWord(String text, String word) {
  final lower = text.toLowerCase();
  final target = word.toLowerCase().split(' ').first;
  var stem = target;
  if (stem.length > 5) stem = stem.substring(0, stem.length - 2);
  final i = lower.indexOf(stem);
  if (i < 0) return [TextSpan(text: text)];
  var end = i + stem.length;
  while (end < text.length && RegExp(r'[A-Za-z\-]').hasMatch(text[end])) {
    end++;
  }
  // Extend to the full phrase for multi-word entries.
  final phrase = word.toLowerCase();
  if (phrase.contains(' ') && lower.startsWith(phrase, i)) {
    end = i + phrase.length;
  }
  return [
    TextSpan(text: text.substring(0, i)),
    TextSpan(
        text: text.substring(i, end),
        style: const TextStyle(
            fontWeight: FontWeight.w800,
            fontStyle: FontStyle.normal,
            color: AppColors.accentInk)),
    TextSpan(text: text.substring(end)),
  ];
}

class _GradeButton extends StatelessWidget {
  const _GradeButton({
    required this.label,
    required this.caption,
    required this.color,
    required this.background,
    required this.onTap,
  });

  final String label;
  final String caption;
  final Color color;
  final Color background;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: background,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
          child: Column(
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(label,
                    style: theme.textTheme.titleSmall?.copyWith(
                        color: color, fontWeight: FontWeight.w800)),
              ),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(caption,
                    style: theme.textTheme.labelSmall
                        ?.copyWith(color: color.withValues(alpha: 0.8))),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CountPill extends StatelessWidget {
  const _CountPill({
    required this.icon,
    required this.color,
    required this.background,
    required this.value,
  });

  final IconData icon;
  final Color color;
  final Color background;
  final int value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 4),
          Text('$value',
              style: TextStyle(fontWeight: FontWeight.w700, color: color)),
        ],
      ),
    );
  }
}

class _SummaryStat extends StatelessWidget {
  const _SummaryStat({
    required this.icon,
    required this.accent,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final (Color, Color) accent;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          IconBubble(
              icon: icon, color: accent.$1, background: accent.$2, size: 38),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(value,
                    style: theme.textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.w700)),
                Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
