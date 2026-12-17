import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../models/content.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../zoom.dart';

/// One IELTS Academic passage with its question groups, a 20-minute timer,
/// automatic marking, explanations and evidence highlighted in the passage.
class ReadingPracticeScreen extends StatefulWidget {
  const ReadingPracticeScreen({super.key, required this.passage});

  final Passage passage;

  @override
  State<ReadingPracticeScreen> createState() => _ReadingPracticeScreenState();
}

class _ReadingPracticeScreenState extends State<ReadingPracticeScreen> {
  static const timeLimit = Duration(minutes: 20);

  final Map<int, String> _answers = {};
  final Map<int, TextEditingController> _gapControllers = {};
  bool _checked = false;
  final _stopwatch = Stopwatch()..start();
  Timer? _ticker;

  Passage get p => widget.passage;
  late final List<ReadingQuestion> _questions = p.questions;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && !_checked) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    for (final c in _gapControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  int get _score => [
        for (var i = 0; i < _questions.length; i++)
          if (_questions[i].isCorrect(_answers[i])) 1
      ].length;

  Future<void> _check() async {
    _stopwatch.stop();
    setState(() => _checked = true);
    await AppScope.of(context)
        .progress
        .saveReadingScore(p.id, _score, _questions.length);
  }

  void _reset() {
    setState(() {
      _answers.clear();
      for (final c in _gapControllers.values) {
        c.clear();
      }
      _checked = false;
      _stopwatch
        ..reset()
        ..start();
    });
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width > 900;
    final remaining = timeLimit - _stopwatch.elapsed;
    final theme = Theme.of(context);
    final timer = Center(
      child: Padding(
        padding: const EdgeInsets.only(right: 16),
        child: Text(
          remaining.isNegative
              ? '+${formatDuration(-remaining)}'
              : formatDuration(remaining),
          style: theme.textTheme.titleMedium?.copyWith(
              color: remaining.isNegative ? theme.colorScheme.error : null),
        ),
      ),
    );

    if (wide) {
      return Scaffold(
        appBar: AppBar(title: Text(p.title), actions: [timer, const ZoomButton(), const SizedBox(width: 8)]),
        body: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: _passageView(context)),
            const VerticalDivider(width: 1),
            Expanded(child: _questionsView(context)),
          ],
        ),
      );
    }
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(p.title),
          actions: [timer, const ZoomButton(), const SizedBox(width: 8)],
          bottom: const TabBar(
            tabs: [Tab(text: 'Passage'), Tab(text: 'Questions')],
          ),
        ),
        body: TabBarView(
          children: [_passageView(context), _questionsView(context)],
        ),
      ),
    );
  }

  /// Splits [text] into spans, highlighting every evidence quote.
  List<TextSpan> _highlight(String text, Color color) {
    if (!_checked) return [TextSpan(text: text)];
    final lower = text.toLowerCase();
    final ranges = <(int, int)>[];
    for (final q in _questions) {
      final e = q.evidence.trim().toLowerCase();
      if (e.length < 4) continue;
      final i = lower.indexOf(e);
      if (i >= 0) ranges.add((i, i + e.length));
    }
    if (ranges.isEmpty) return [TextSpan(text: text)];
    ranges.sort((a, b) => a.$1.compareTo(b.$1));
    final spans = <TextSpan>[];
    var pos = 0;
    for (final (start, end) in ranges) {
      if (end <= pos) continue;
      final s = start < pos ? pos : start;
      if (s > pos) spans.add(TextSpan(text: text.substring(pos, s)));
      spans.add(TextSpan(
          text: text.substring(s, end),
          style: TextStyle(backgroundColor: color)));
      pos = end;
    }
    if (pos < text.length) spans.add(TextSpan(text: text.substring(pos)));
    return spans;
  }

  Widget _passageView(BuildContext context) {
    final theme = Theme.of(context);
    final mark = const Color(0xFFFFD2B3);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(p.title, style: theme.textTheme.titleLarge),
        const SizedBox(height: 4),
        Text('${p.topic} · ${p.skill}', style: theme.textTheme.bodySmall),
        if (_checked)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text('Highlighted = evidence for the answers',
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: theme.colorScheme.primary)),
          ),
        const SizedBox(height: 12),
        for (var i = 0; i < p.paragraphs.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: SelectableText.rich(
              TextSpan(children: [
                TextSpan(
                  text: '${String.fromCharCode(65 + i)}  ',
                  style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: theme.colorScheme.primary),
                ),
                ..._highlight(p.paragraphs[i], mark),
              ]),
              style: theme.textTheme.bodyLarge?.copyWith(height: 1.55),
            ),
          ),
      ],
    );
  }

  Widget _questionsView(BuildContext context) {
    final theme = Theme.of(context);
    var number = 0;
    final children = <Widget>[];
    if (_checked) {
      final band = academicReadingBand(
          (_score * 40 / _questions.length).round());
      children.add(Card(
        color: theme.colorScheme.primaryContainer,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Score: $_score / ${_questions.length}',
                  style: theme.textTheme.titleLarge),
              Text('Time: ${formatDuration(_stopwatch.elapsed)} · '
                  'Estimated band ≈ ${band.toStringAsFixed(1)}'),
              Text('(Estimate: your score scaled to a 40-question test)',
                  style: theme.textTheme.bodySmall),
            ],
          ),
        ),
      ));
    }
    for (final g in p.groups) {
      final first = number + 1;
      final last = number + g.questions.length;
      children.add(Padding(
        padding: const EdgeInsets.only(top: 12, bottom: 4),
        child: Text(first == last ? 'Question $first' : 'Questions $first–$last',
            style: theme.textTheme.titleMedium),
      ));
      children.add(Text(g.instructions,
          style: theme.textTheme.bodyMedium
              ?.copyWith(fontStyle: FontStyle.italic)));
      if (g.showsOptionList) {
        children.add(Card(
          color: theme.colorScheme.surfaceContainerHigh,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final o in g.options)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Text(o),
                  ),
              ],
            ),
          ),
        ));
      }
      for (final q in g.questions) {
        children.add(_question(context, g, q, number));
        number++;
      }
    }
    children.add(const SizedBox(height: 8));
    children.add(!_checked
        ? FilledButton(
            onPressed: _answers.isEmpty ? null : _check,
            child: Text(
                'Check answers (${_answers.values.where((a) => a.trim().isNotEmpty).length}/${_questions.length})'),
          )
        : OutlinedButton(onPressed: _reset, child: const Text('Try again')));
    children.add(const SizedBox(height: 32));
    return ListView(padding: const EdgeInsets.all(16), children: children);
  }

  Widget _question(
      BuildContext context, QuestionGroup g, ReadingQuestion q, int i) {
    final theme = Theme.of(context);
    final given = _answers[i];
    final correct = q.isCorrect(given);

    void answer(String? v) {
      if (!_checked && v != null) setState(() => _answers[i] = v);
    }

    final Widget input = switch (g.type) {
      GroupType.tfng || GroupType.ynng || GroupType.mcq => RadioGroup<String>(
          groupValue: given,
          onChanged: answer,
          child: Column(
            children: [
              for (final o in q.options)
                RadioListTile<String>(
                  value: o,
                  dense: true,
                  enabled: !_checked,
                  contentPadding: EdgeInsets.zero,
                  title: Text(o),
                ),
            ],
          ),
        ),
      GroupType.match => DropdownButtonFormField<String>(
          initialValue: given,
          isExpanded: true,
          decoration: const InputDecoration(
            border: OutlineInputBorder(),
            isDense: true,
            hintText: 'Choose',
          ),
          items: [
            for (final o in q.options)
              DropdownMenuItem(
                value: o,
                child: Text(o, maxLines: 2, overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: _checked ? null : answer,
        ),
      GroupType.gap => TextField(
          controller:
              _gapControllers.putIfAbsent(i, () => TextEditingController()),
          enabled: !_checked,
          autocorrect: false,
          decoration: const InputDecoration(
            hintText: 'Your answer',
            border: OutlineInputBorder(),
            isDense: true,
          ),
          onChanged: (v) => setState(() => _answers[i] = v),
        ),
    };

    return Card(
      key: ValueKey('q$i-$_checked'),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${i + 1}. ',
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                Expanded(child: Text(q.prompt)),
                if (_checked)
                  Icon(correct ? Icons.check_circle : Icons.cancel,
                      color: correct ? AppColors.success : theme.colorScheme.error),
              ],
            ),
            const SizedBox(height: 8),
            input,
            if (_checked) ...[
              const Divider(),
              if (!correct)
                Text('Correct answer: ${q.answer}',
                    style: const TextStyle(fontWeight: FontWeight.bold)),
              if (q.evidence.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text('Evidence: “${q.evidence}”',
                    style: const TextStyle(fontStyle: FontStyle.italic)),
              ],
              const SizedBox(height: 4),
              Text(q.explanation),
            ],
          ],
        ),
      ),
    );
  }
}
