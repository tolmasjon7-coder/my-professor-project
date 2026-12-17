import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../data/progress_store.dart';
import '../models/content.dart';
import '../widgets/common.dart';

int countWords(String text) =>
    RegExp(r"[A-Za-z0-9’'-]+").allMatches(text).length;

class WritingPracticeScreen extends StatefulWidget {
  const WritingPracticeScreen({super.key, required this.prompt});

  final WritingPrompt prompt;

  @override
  State<WritingPracticeScreen> createState() => _WritingPracticeScreenState();
}

class _WritingPracticeScreenState extends State<WritingPracticeScreen> {
  static const examTime = Duration(minutes: 40);
  static const minWords = 250;

  final _controller = TextEditingController();
  final _stopwatch = Stopwatch();
  Timer? _ticker;
  Timer? _autosave;
  bool _loaded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_loaded) {
      _loaded = true;
      _controller.text =
          AppScope.of(context).progress.workInProgress(widget.prompt.id) ?? '';
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _autosave?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _toggleTimer() {
    setState(() {
      if (_stopwatch.isRunning) {
        _stopwatch.stop();
        _ticker?.cancel();
      } else {
        _stopwatch.start();
        _ticker = Timer.periodic(
            const Duration(seconds: 1), (_) => setState(() {}));
      }
    });
  }

  void _onChanged(String text) {
    setState(() {});
    _autosave?.cancel();
    final progress = AppScope.of(context).progress;
    _autosave = Timer(const Duration(seconds: 1),
        () => progress.saveWorkInProgress(widget.prompt.id, text));
  }

  Future<void> _finish() async {
    _stopwatch.stop();
    _ticker?.cancel();
    final progress = AppScope.of(context).progress;
    final content = AppScope.of(context).content;
    final text = _controller.text;
    await progress.saveDraft(Draft(
      promptId: widget.prompt.id,
      text: text,
      words: countWords(text),
      savedAt: DateTime.now(),
      minutes: _stopwatch.elapsed.inMinutes,
    ));
    if (!mounted) return;
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => SelfCheckScreen(
        criteria: content.writing.criteria,
        stage: progress.stage,
        text: text,
      ),
    ));
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final words = countWords(_controller.text);
    final remaining = examTime - _stopwatch.elapsed;
    final overtime = remaining.isNegative;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.prompt.type),
        actions: [
          TextButton.icon(
            onPressed: _toggleTimer,
            icon: Icon(_stopwatch.isRunning ? Icons.pause : Icons.timer),
            label: Text(
              overtime
                  ? '+${formatDuration(-remaining)}'
                  : formatDuration(remaining),
              style: TextStyle(
                  color: overtime ? theme.colorScheme.error : null),
            ),
          ),
        ],
      ),
      body: PageBody(
        children: [
          Card(
            color: theme.colorScheme.surfaceContainerHigh,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: SelectableText(widget.prompt.prompt,
                  style: theme.textTheme.bodyLarge
                      ?.copyWith(fontWeight: FontWeight.w600)),
            ),
          ),
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: const Text('Plan & useful language'),
            children: [
              Bullets(widget.prompt.plan, icon: Icons.format_list_numbered),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final w in widget.prompt.usefulWords)
                    Chip(label: Text(w)),
                ],
              ),
              const SizedBox(height: 8),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _controller,
            onChanged: _onChanged,
            minLines: 14,
            maxLines: null,
            keyboardType: TextInputType.multiline,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              hintText: 'Start writing your essay here...',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(
                words >= minWords ? Icons.check_circle : Icons.info_outline,
                size: 18,
                color: words >= minWords
                    ? Colors.green
                    : theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 6),
              Text('$words / $minWords words'),
              const Spacer(),
              FilledButton(
                onPressed: words < 20 ? null : _finish,
                child: const Text('Finish & self-check'),
              ),
            ],
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

/// After writing, the learner checks the essay against the 4 criteria.
class SelfCheckScreen extends StatefulWidget {
  const SelfCheckScreen({
    super.key,
    required this.criteria,
    required this.stage,
    required this.text,
  });

  final List<Criterion> criteria;
  final Stage stage;
  final String text;

  @override
  State<SelfCheckScreen> createState() => _SelfCheckScreenState();
}

class _SelfCheckScreenState extends State<SelfCheckScreen> {
  final Set<String> _ticked = {};

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final total = widget.criteria
        .fold<int>(0, (n, c) => n + c.checks[widget.stage.number]!.length);
    final words = countWords(widget.text);

    return Scaffold(
      appBar: AppBar(title: const Text('Self-check')),
      body: PageBody(
        children: [
          Text(
            'Re-read your essay and tick only what is really true.',
            style: theme.textTheme.bodyLarge,
          ),
          Text(
            'Inshoingizni qayta o\'qing va faqat haqiqatan bajarilganlarini belgilang.',
            style: theme.textTheme.bodyMedium
                ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
          if (words < 250)
            Card(
              color: theme.colorScheme.errorContainer,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                    'Only $words words. Under 250 words loses marks in Task Response.'),
              ),
            ),
          for (final c in widget.criteria) ...[
            SectionTitle(c.name, subtitle: c.uz),
            for (final check in c.checks[widget.stage.number]!)
              CheckboxListTile(
                value: _ticked.contains('${c.id}:$check'),
                onChanged: (v) => setState(() => v == true
                    ? _ticked.add('${c.id}:$check')
                    : _ticked.remove('${c.id}:$check')),
                title: Text(check),
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: EdgeInsets.zero,
              ),
          ],
          const SizedBox(height: 12),
          Card(
            color: theme.colorScheme.primaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                '${_ticked.length} / $total checks · '
                '${_ticked.length == total ? 'Ready for the next stage target!' : 'Work on the unticked points in your next essay.'}',
                style: theme.textTheme.titleMedium,
              ),
            ),
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Save & finish'),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}
