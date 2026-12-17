import 'package:material_ui/material_ui.dart';

import '../models/content.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../zoom.dart';

/// Runs a list of auto-checked items one at a time with instant feedback.
/// Used for Writing exercises and for vocabulary quizzes.
class ExerciseScreen extends StatefulWidget {
  const ExerciseScreen({
    super.key,
    required this.title,
    required this.instructions,
    required this.items,
    this.onAnswered,
    this.onFinished,
  });

  final String title;
  final String instructions;
  final List<ExerciseItem> items;
  final Future<void> Function(int index, bool correct)? onAnswered;
  final Future<void> Function(int score, int total)? onFinished;

  @override
  State<ExerciseScreen> createState() => _ExerciseScreenState();
}

class _ExerciseScreenState extends State<ExerciseScreen> {
  int _index = 0;
  int _score = 0;
  String? _given;
  bool _answered = false;
  bool _finished = false;
  final _typed = TextEditingController();
  final List<int> _wrong = [];

  ExerciseItem get _item => widget.items[_index];

  @override
  void dispose() {
    _typed.dispose();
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
      } else {
        _wrong.add(_index);
      }
    });
    await widget.onAnswered?.call(_index, correct);
  }

  Future<void> _next() async {
    if (_index + 1 >= widget.items.length) {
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_finished
            ? widget.title
            : '${widget.title} · ${_index + 1}/${widget.items.length}'),
        actions: const [ZoomButton(), SizedBox(width: 8)],
      ),
      body: _finished ? _summary(context) : _question(context),
    );
  }

  Widget _summary(BuildContext context) {
    final theme = Theme.of(context);
    final total = widget.items.length;
    final pct = total == 0 ? 0 : (_score * 100 / total).round();
    return PageBody(
      maxWidth: 700,
      children: [
        const SizedBox(height: 24),
        Icon(pct >= 80 ? Icons.emoji_events : Icons.trending_up, size: 64),
        const SizedBox(height: 12),
        Text('$_score / $total  ($pct%)',
            textAlign: TextAlign.center, style: theme.textTheme.headlineSmall),
        const SizedBox(height: 8),
        Text(
          pct >= 80
              ? 'Excellent! You have mastered this set.'
              : 'Review your mistakes below and try the set again.',
          textAlign: TextAlign.center,
        ),
        if (_wrong.isNotEmpty) ...[
          const SectionTitle('Review your mistakes'),
          for (final i in _wrong)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(widget.items[i].prompt),
                    const SizedBox(height: 6),
                    Text('✔ ${widget.items[i].answer}',
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 4),
                    Text(widget.items[i].explanation,
                        style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
            ),
        ],
        const SizedBox(height: 16),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Done'),
        ),
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _question(BuildContext context) {
    final theme = Theme.of(context);
    final item = _item;
    final correct = _answered && item.isCorrect(_given);

    return PageBody(
      maxWidth: 760,
      children: [
        LinearProgressIndicator(value: _index / widget.items.length),
        const SizedBox(height: 12),
        Text(widget.instructions,
            style: theme.textTheme.bodyMedium
                ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Text(item.prompt,
                style: theme.textTheme.titleMedium?.copyWith(height: 1.4)),
          ),
        ),
        const SizedBox(height: 8),
        if (item.isChoice)
          for (final o in item.options)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: _OptionButton(
                text: o,
                state: !_answered
                    ? _OptionState.idle
                    : item.isCorrect(o)
                        ? _OptionState.correct
                        : o == _given
                            ? _OptionState.wrong
                            : _OptionState.disabled,
                onTap: () => _submit(o),
              ),
            )
        else ...[
          TextField(
            controller: _typed,
            enabled: !_answered,
            autocorrect: false,
            decoration: const InputDecoration(
              hintText: 'Type your answer',
              border: OutlineInputBorder(),
            ),
            onSubmitted: _submit,
          ),
          const SizedBox(height: 8),
          if (!_answered)
            FilledButton(
              onPressed: () => _submit(_typed.text),
              child: const Text('Check'),
            ),
        ],
        if (_answered) ...[
          const SizedBox(height: 12),
          Card(
            color: correct
                ? AppColors.successSoft
                : theme.colorScheme.errorContainer,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    correct ? '✔ Correct' : '✘ Correct answer: ${item.answer}',
                    style: theme.textTheme.titleSmall,
                  ),
                  const SizedBox(height: 6),
                  Text(item.explanation),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: _next,
            child: Text(_index + 1 >= widget.items.length ? 'Finish' : 'Next'),
          ),
        ],
        const SizedBox(height: 24),
      ],
    );
  }
}

enum _OptionState { idle, correct, wrong, disabled }

class _OptionButton extends StatelessWidget {
  const _OptionButton({
    required this.text,
    required this.state,
    required this.onTap,
  });

  final String text;
  final _OptionState state;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (Color? bg, Color border, IconData? icon) = switch (state) {
      _OptionState.idle => (null, scheme.outline, null),
      _OptionState.correct =>
        (AppColors.successSoft, AppColors.success, Icons.check_circle),
      _OptionState.wrong => (scheme.errorContainer, scheme.error, Icons.cancel),
      _OptionState.disabled => (null, scheme.outlineVariant, null),
    };
    return Material(
      color: bg ?? Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: border),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: state == _OptionState.idle ? onTap : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Expanded(child: Text(text)),
              if (icon != null) Icon(icon, color: border),
            ],
          ),
        ),
      ),
    );
  }
}
