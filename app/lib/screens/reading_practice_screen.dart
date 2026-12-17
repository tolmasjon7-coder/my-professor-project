import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../models/content.dart';
import '../widgets/common.dart';

class ReadingPracticeScreen extends StatefulWidget {
  const ReadingPracticeScreen({super.key, required this.passage});

  final Passage passage;

  @override
  State<ReadingPracticeScreen> createState() => _ReadingPracticeScreenState();
}

class _ReadingPracticeScreenState extends State<ReadingPracticeScreen> {
  final Map<int, String> _answers = {};
  final Map<int, TextEditingController> _gapControllers = {};
  bool _checked = false;
  final _stopwatch = Stopwatch()..start();
  late final Timer _ticker =
      Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));

  Passage get p => widget.passage;

  @override
  void initState() {
    super.initState();
    _ticker; // start ticking
  }

  @override
  void dispose() {
    _ticker.cancel();
    for (final c in _gapControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  int get _score => [
        for (var i = 0; i < p.questions.length; i++)
          if (p.questions[i].isCorrect(_answers[i])) 1
      ].length;

  Future<void> _check() async {
    _stopwatch.stop();
    setState(() => _checked = true);
    await AppScope.of(context)
        .progress
        .saveReadingScore(p.id, _score, p.questions.length);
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
    final timer = Center(
      child: Padding(
        padding: const EdgeInsets.only(right: 16),
        child: Text(formatDuration(_stopwatch.elapsed),
            style: Theme.of(context).textTheme.titleMedium),
      ),
    );

    if (wide) {
      return Scaffold(
        appBar: AppBar(title: Text(p.title), actions: [timer]),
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
          actions: [timer],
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

  Widget _passageView(BuildContext context) {
    final theme = Theme.of(context);
    final letters = 'ABCDEFGHIJ';
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(p.title, style: theme.textTheme.titleLarge),
        const SizedBox(height: 12),
        for (var i = 0; i < p.paragraphs.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: SelectableText.rich(
              TextSpan(children: [
                TextSpan(
                  text: '${letters[i]}  ',
                  style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: theme.colorScheme.primary),
                ),
                TextSpan(text: p.paragraphs[i]),
              ]),
              style: theme.textTheme.bodyLarge?.copyWith(height: 1.5),
            ),
          ),
      ],
    );
  }

  Widget _questionsView(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (_checked)
          Card(
            color: theme.colorScheme.primaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'Score: $_score / ${p.questions.length}   ·   '
                'Time: ${formatDuration(_stopwatch.elapsed)}',
                style: theme.textTheme.titleMedium,
              ),
            ),
          ),
        for (var i = 0; i < p.questions.length; i++) _question(context, i),
        const SizedBox(height: 8),
        if (!_checked)
          FilledButton(
            onPressed: _answers.isEmpty ? null : _check,
            child: const Text('Check answers'),
          )
        else
          OutlinedButton(onPressed: _reset, child: const Text('Try again')),
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _question(BuildContext context, int i) {
    final q = p.questions[i];
    final theme = Theme.of(context);
    final given = _answers[i];
    final correct = q.isCorrect(given);

    Widget input;
    switch (q.type) {
      case QuestionType.tfng:
      case QuestionType.mcq:
        input = RadioGroup<String>(
          groupValue: given,
          onChanged: (v) {
            if (!_checked && v != null) setState(() => _answers[i] = v);
          },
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
        );
      case QuestionType.gap:
        final controller =
            _gapControllers.putIfAbsent(i, () => TextEditingController());
        input = TextField(
          controller: controller,
          enabled: !_checked,
          decoration: const InputDecoration(
            hintText: 'Your answer',
            border: OutlineInputBorder(),
            isDense: true,
          ),
          onChanged: (v) => setState(() => _answers[i] = v),
        );
    }

    return Card(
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
                      color: correct ? Colors.green : theme.colorScheme.error),
              ],
            ),
            const SizedBox(height: 6),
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
