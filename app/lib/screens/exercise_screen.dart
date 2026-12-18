import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../models/content.dart';
import '../theme.dart';
import '../widgets/level_badge.dart';
import '../widgets/common.dart';
import '../widgets/fx.dart';
import '../zoom.dart';

/// Runs a list of auto-checked items one at a time with instant feedback.
/// Used for Writing exercises, the mistake notebook and vocabulary quizzes.
class ExerciseScreen extends StatefulWidget {
  const ExerciseScreen({
    super.key,
    required this.title,
    required this.instructions,
    required this.items,
    this.onAnswered,
    this.onFinished,
    this.xpPerCorrect = 10,
  });

  final String title;
  final String instructions;
  final List<ExerciseItem> items;
  final Future<void> Function(int index, bool correct)? onAnswered;
  final Future<void> Function(int score, int total)? onFinished;
  final int xpPerCorrect;

  @override
  State<ExerciseScreen> createState() => _ExerciseScreenState();
}

class _ExerciseScreenState extends State<ExerciseScreen> {
  int _index = 0;
  int _score = 0;
  int _combo = 0;
  int _bestCombo = 0;
  String? _given;
  bool _answered = false;
  bool _finished = false;
  final _typed = TextEditingController();
  final _typedFocus = FocusNode();
  final Map<int, String> _wrong = {};

  ExerciseItem get _item => widget.items[_index];
  bool get _isLast => _index + 1 >= widget.items.length;

  @override
  void dispose() {
    _typed.dispose();
    _typedFocus.dispose();
    super.dispose();
  }

  Future<void> _submit(String value) async {
    if (_answered || value.trim().isEmpty) return;
    final correct = _item.isCorrect(value);
    setState(() {
      _given = value;
      _answered = true;
      if (correct) {
        _score++;
        _combo++;
        if (_combo > _bestCombo) _bestCombo = _combo;
      } else {
        _combo = 0;
        _wrong[_index] = value;
      }
    });
    await widget.onAnswered?.call(_index, correct);
  }

  Future<void> _next() async {
    if (_isLast) {
      setState(() => _finished = true);
      await widget.onFinished?.call(_score, widget.items.length);
      return;
    }
    setState(() {
      _index++;
      _given = null;
      _answered = false;
      _typed.clear();
    });
  }

  void _restart() {
    setState(() {
      _index = 0;
      _score = 0;
      _combo = 0;
      _bestCombo = 0;
      _given = null;
      _answered = false;
      _finished = false;
      _wrong.clear();
      _typed.clear();
    });
  }

  Future<void> _close() async {
    final midSession = !_finished && (_index > 0 || _answered);
    if (!midSession) {
      Navigator.of(context).pop();
      return;
    }
    final quit = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Quit this set?'),
        content: const Text('Your progress in this set will be lost.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Keep going'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Quit'),
          ),
        ],
      ),
    );
    if (quit == true && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _finished || (_index == 0 && !_answered),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              _topBar(context),
              Expanded(
                child: _finished ? _summary(context) : _question(context),
              ),
              if (!_finished) _feedbackPanel(context),
            ],
          ),
        ),
      ),
    );
  }

  // ---- Top bar ------------------------------------------------------------

  Widget _topBar(BuildContext context) {
    final total = widget.items.length;
    final progress = total == 0
        ? 0.0
        : _finished
        ? 1.0
        : (_index + (_answered ? 1 : 0)) / total;
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 12, 4),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Close',
            onPressed: _close,
            icon: const Icon(Icons.close_rounded),
          ),
          const SizedBox(width: 4),
          Expanded(child: _ThickProgress(value: progress)),
          const SizedBox(width: 10),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            transitionBuilder: (child, a) =>
                ScaleTransition(scale: a, child: child),
            child: _combo >= 2 && !_finished
                ? _ComboPill(key: ValueKey(_combo), combo: _combo)
                : const SizedBox.shrink(key: ValueKey('none')),
          ),
          const SizedBox(width: 6),
          const ZoomButton(),
        ],
      ),
    );
  }

  // ---- Question -----------------------------------------------------------

  Widget _question(BuildContext context) {
    final theme = Theme.of(context);
    final item = _item;
    return PageBody(
      maxWidth: 760,
      children: [
        const SizedBox(height: 4),
        Row(
          children: [
            Flexible(
              child: Text(
                widget.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: AppColors.accent,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '${_index + 1} / ${widget.items.length}',
              style: theme.textTheme.labelLarge?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const IconBubble(icon: Icons.lightbulb_outline_rounded, size: 34),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                widget.instructions,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        AppCard(
          padding: const EdgeInsets.all(22),
          child: Text(
            item.prompt,
            style: theme.textTheme.titleLarge?.copyWith(
              height: 1.45,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (item.isChoice)
          for (var i = 0; i < item.options.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: _OptionTile(
                letter: String.fromCharCode(65 + i),
                text: item.options[i],
                state: !_answered
                    ? _OptionState.idle
                    : item.isCorrect(item.options[i])
                    ? _OptionState.correct
                    : item.options[i] == _given
                    ? _OptionState.wrong
                    : _OptionState.disabled,
                onTap: () => _submit(item.options[i]),
              ),
            )
        else ...[
          TextField(
            controller: _typed,
            focusNode: _typedFocus,
            enabled: !_answered,
            autocorrect: false,
            style: theme.textTheme.titleMedium,
            minLines: item.isRewrite ? 3 : 1,
            maxLines: item.isRewrite ? 6 : 1,
            textInputAction: item.isRewrite
                ? TextInputAction.newline
                : TextInputAction.done,
            decoration: InputDecoration(
              hintText: item.isRewrite
                  ? 'Write the whole improved sentence'
                  : 'Type your answer',
              prefixIcon: item.isRewrite
                  ? null
                  : const Icon(Icons.edit_rounded),
              filled: true,
              fillColor: _answered
                  ? (item.isCorrect(_given)
                        ? AppColors.successSoft
                        : AppColors.errorSoft)
                  : theme.colorScheme.surface,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 18,
                vertical: 18,
              ),
            ),
            onSubmitted: item.isRewrite ? null : _submit,
          ),
          const SizedBox(height: 12),
          if (!_answered)
            ListenableBuilder(
              listenable: _typed,
              builder: (context, _) => FilledButton.icon(
                onPressed: _typed.text.trim().isEmpty
                    ? null
                    : () => _submit(_typed.text),
                icon: const Icon(Icons.check_rounded),
                label: const Text('Check'),
              ),
            ),
        ],
        const SizedBox(height: 24),
      ],
    );
  }

  // ---- Feedback panel -----------------------------------------------------

  Widget _feedbackPanel(BuildContext context) {
    final theme = Theme.of(context);
    final item = _item;
    final correct = _answered && item.isCorrect(_given);
    final color = correct ? AppColors.success : AppColors.error;
    final soft = correct ? AppColors.successSoft : AppColors.errorSoft;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.62;
    final compare = _optionWords(context, item);

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 280),
      switchInCurve: Curves.easeOutCubic,
      transitionBuilder: (child, a) => SlideTransition(
        position: Tween(begin: const Offset(0, 1), end: Offset.zero).animate(a),
        child: child,
      ),
      child: !_answered
          ? const SizedBox(key: ValueKey('empty'), width: double.infinity)
          : Container(
              key: ValueKey('fb$_index'),
              width: double.infinity,
              constraints: BoxConstraints(maxHeight: maxHeight),
              decoration: BoxDecoration(
                color: soft,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(28),
                ),
                boxShadow: softShadow(context, strength: 1.4),
              ),
              child: Align(
                alignment: Alignment.topCenter,
                heightFactor: 1,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 760),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Flexible(
                          child: SingleChildScrollView(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      width: 34,
                                      height: 34,
                                      decoration: BoxDecoration(
                                        color: color,
                                        shape: BoxShape.circle,
                                      ),
                                      child: Icon(
                                        correct
                                            ? Icons.check_rounded
                                            : Icons.close_rounded,
                                        color: Colors.white,
                                        size: 20,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        item.isRewrite
                                            ? (correct
                                                  ? 'Great rewrite!'
                                                  : 'Almost there')
                                            : correct
                                            ? 'Correct!'
                                            : 'Not quite',
                                        style: theme.textTheme.titleLarge
                                            ?.copyWith(
                                              color: color,
                                              fontWeight: FontWeight.w800,
                                            ),
                                      ),
                                    ),
                                    if (correct) XpBadge(widget.xpPerCorrect),
                                  ],
                                ),
                                if (item.isRewrite) ...[
                                  const SizedBox(height: 10),
                                  _RewriteCheck(
                                    item: item,
                                    given: _given ?? '',
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    'Model answer:',
                                    style: theme.textTheme.labelLarge?.copyWith(
                                      color: color,
                                    ),
                                  ),
                                  Text(
                                    item.answer,
                                    style: theme.textTheme.titleMedium
                                        ?.copyWith(fontWeight: FontWeight.w700),
                                  ),
                                ] else if (!correct) ...[
                                  const SizedBox(height: 10),
                                  Text(
                                    'Correct answer:',
                                    style: theme.textTheme.labelLarge?.copyWith(
                                      color: color,
                                    ),
                                  ),
                                  Text(
                                    item.answer,
                                    style: theme.textTheme.titleMedium
                                        ?.copyWith(fontWeight: FontWeight.w700),
                                  ),
                                ],
                                if (!_coveredByCards(item, compare)) ...[
                                  const SizedBox(height: 8),
                                  EmphasisText(
                                    item.explanation,
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      height: 1.45,
                                    ),
                                  ),
                                ],
                                if (compare.isNotEmpty) ...[
                                  const SizedBox(height: 14),
                                  Text(
                                    'Compare the options',
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'What each word means and when to use it',
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  for (final e in compare)
                                    _OptionCard(
                                      word: e.word,
                                      option: e.option,
                                      isAnswer: item.isCorrect(e.option),
                                      isChosen: e.option == _given,
                                    ),
                                ],
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: color,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                          ),
                          onPressed: _next,
                          child: Text(_isLast ? 'Finish' : 'Continue'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
    );
  }

  /// Dictionary entries for the options of [item], answer first. Empty when
  /// fewer than two options are dictionary words (e.g. sentence options).
  List<({String option, Word word})> _optionWords(
    BuildContext context,
    ExerciseItem item,
  ) {
    if (item.options.length < 2) return const [];
    final content = AppScope.of(context).content;
    final found = [
      for (final o in item.options)
        if (content.lookupWord(o) case final w?) (option: o, word: w),
    ];
    if (found.length < 2) return const [];
    found.sort(
      (a, b) => (item.isCorrect(a.option) ? 0 : 1).compareTo(
        item.isCorrect(b.option) ? 0 : 1,
      ),
    );
    return found;
  }

  /// True when the explanation only repeats what the answer's card shows.
  bool _coveredByCards(
    ExerciseItem item,
    List<({String option, Word word})> cards,
  ) {
    if (cards.isEmpty) return false;
    final answer = cards.first;
    return item.isCorrect(answer.option) &&
        item.explanation.contains(answer.word.definition);
  }

  // ---- Summary ------------------------------------------------------------

  Widget _summary(BuildContext context) {
    final theme = Theme.of(context);
    final total = widget.items.length;
    final pct = total == 0 ? 0.0 : _score / total;
    final body = PageBody(
      maxWidth: 760,
      children: [
        const SizedBox(height: 8),
        ResultHeader(
          correct: _score,
          total: total,
          title: resultTitle(pct),
          message: pct >= 0.8
              ? 'Excellent! You have mastered this set.'
              : 'Review your mistakes below and try the set again.',
          xp: _score * widget.xpPerCorrect,
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _StatChip(
                icon: Icons.local_fire_department_rounded,
                accent: Accents.orange,
                value: '$_bestCombo',
                label: 'best combo',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _StatChip(
                icon: Icons.track_changes_rounded,
                accent: Accents.blue,
                value: '${(pct * 100).round()}%',
                label: 'accuracy',
              ),
            ),
          ],
        ),
        if (_wrong.isNotEmpty) ...[
          SectionTitle(
            'Review your mistakes',
            subtitle: plural(_wrong.length, 'item'),
          ),
          for (final e in _wrong.entries)
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.items[e.key].prompt,
                    style: theme.textTheme.titleSmall?.copyWith(height: 1.4),
                  ),
                  const SizedBox(height: 10),
                  _AnswerLine(
                    icon: Icons.close_rounded,
                    color: AppColors.error,
                    background: AppColors.errorSoft,
                    text: e.value,
                    strike: true,
                  ),
                  const SizedBox(height: 6),
                  _AnswerLine(
                    icon: Icons.check_rounded,
                    color: AppColors.success,
                    background: AppColors.successSoft,
                    text: widget.items[e.key].answer,
                  ),
                  const SizedBox(height: 10),
                  EmphasisText(
                    widget.items[e.key].explanation,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
        ],
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _restart,
                icon: const Icon(Icons.replay_rounded),
                label: const Text('Try again'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Done'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
      ],
    );
    return ConfettiBurst(play: pct >= 0.7, child: body);
  }
}

// ---- Small widgets ----------------------------------------------------------

class _ThickProgress extends StatelessWidget {
  const _ThickProgress({required this.value});

  final double value;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 14,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.outlineVariant,
        borderRadius: BorderRadius.circular(10),
      ),
      child: LayoutBuilder(
        builder: (context, c) => Align(
          alignment: Alignment.centerLeft,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 400),
            curve: Curves.easeOutCubic,
            width: c.maxWidth * value.clamp(0, 1),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFFF9A56), AppColors.accent],
              ),
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        ),
      ),
    );
  }
}

class _ComboPill extends StatelessWidget {
  const _ComboPill({super.key, required this.combo});

  final int combo;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.accentSoft,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.local_fire_department_rounded,
            size: 18,
            color: AppColors.accent,
          ),
          const SizedBox(width: 2),
          Text(
            '$combo',
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              color: AppColors.accentInk,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatChip extends StatelessWidget {
  const _StatChip({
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
            icon: icon,
            color: accent.$1,
            background: accent.$2,
            size: 38,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AnswerLine extends StatelessWidget {
  const _AnswerLine({
    required this.icon,
    required this.color,
    required this.background,
    required this.text,
    this.strike = false,
  });

  final IconData icon;
  final Color color;
  final Color background;
  final String text;
  final bool strike;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.w600,
                decoration: strike ? TextDecoration.lineThrough : null,
                decorationColor: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

enum _OptionState { idle, correct, wrong, disabled }

class _OptionTile extends StatelessWidget {
  const _OptionTile({
    required this.letter,
    required this.text,
    required this.state,
    required this.onTap,
  });

  final String letter;
  final String text;
  final _OptionState state;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final (
      Color bg,
      Color border,
      Color badge,
      Color badgeText,
      IconData? icon,
    ) = switch (state) {
      _OptionState.idle => (
        scheme.surface,
        scheme.outlineVariant,
        AppColors.accentSoft,
        AppColors.accentInk,
        null,
      ),
      _OptionState.correct => (
        AppColors.successSoft,
        AppColors.success,
        AppColors.success,
        Colors.white,
        Icons.check_circle_rounded,
      ),
      _OptionState.wrong => (
        AppColors.errorSoft,
        AppColors.error,
        AppColors.error,
        Colors.white,
        Icons.cancel_rounded,
      ),
      _OptionState.disabled => (
        scheme.surface.withValues(alpha: 0.6),
        scheme.outlineVariant,
        scheme.surfaceContainerHighest,
        scheme.onSurfaceVariant,
        null,
      ),
    };
    final faded = state == _OptionState.disabled;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: border,
          width: state == _OptionState.idle ? 1.2 : 2,
        ),
        boxShadow: state == _OptionState.idle
            ? softShadow(context, strength: 0.5)
            : null,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: state == _OptionState.idle ? onTap : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            child: Row(
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  width: 32,
                  height: 32,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: badge,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    letter,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: badgeText,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    text,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: faded ? scheme.onSurfaceVariant : scheme.onSurface,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                if (icon != null) ...[
                  const SizedBox(width: 8),
                  Icon(icon, color: border),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// One option of a question explained: meaning, example and collocations,
/// marked as the right answer or the learner's wrong choice.
class _OptionCard extends StatelessWidget {
  const _OptionCard({
    required this.word,
    required this.option,
    required this.isAnswer,
    required this.isChosen,
  });

  final Word word;
  final String option;
  final bool isAnswer;
  final bool isChosen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final accent = isAnswer
        ? AppColors.success
        : isChosen
        ? AppColors.error
        : muted;
    final label = isAnswer
        ? 'Fits here'
        : isChosen
        ? 'Your choice · does not fit'
        : 'Does not fit';
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isAnswer || isChosen
              ? accent.withValues(alpha: 0.55)
              : theme.colorScheme.outlineVariant,
          width: isAnswer || isChosen ? 1.5 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                word.word,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                word.pos,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: muted,
                  fontStyle: FontStyle.italic,
                ),
              ),
              if (word.level != null) EntryLevelBadge(word),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      isAnswer ? Icons.check_rounded : Icons.close_rounded,
                      size: 14,
                      color: accent,
                    ),
                    const SizedBox(width: 3),
                    Flexible(
                      child: Text(
                        label,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: accent,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            word.definition,
            style: theme.textTheme.bodyMedium?.copyWith(height: 1.4),
          ),
          const SizedBox(height: 6),
          Text(
            '“${word.example}”',
            style: theme.textTheme.bodyMedium?.copyWith(
              height: 1.4,
              fontStyle: FontStyle.italic,
              color: muted,
            ),
          ),
          if (word.collocations.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: 'Use with: ',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: accent,
                    ),
                  ),
                  TextSpan(text: word.collocations.take(3).join(' · ')),
                ],
              ),
              style: theme.textTheme.bodySmall?.copyWith(height: 1.4),
            ),
          ],
        ],
      ),
    );
  }
}

/// For a rewrite item: which required phrases the learner used.
class _RewriteCheck extends StatelessWidget {
  const _RewriteCheck({required this.item, required this.given});

  final ExerciseItem item;
  final String given;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final used = item.usedPhrases(given);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (i, group) in item.mustUse.indexed)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  used[i] != null
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked_rounded,
                  size: 20,
                  color: used[i] != null ? AppColors.success : AppColors.error,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    used[i] != null
                        ? 'You used “${used[i]}”'
                        : 'Use one of: ${group.take(5).join(', ')}',
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
