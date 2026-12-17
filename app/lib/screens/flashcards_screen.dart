import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../models/content.dart';
import '../widgets/common.dart';
import 'vocabulary_screen.dart';
import '../zoom.dart';

/// Spaced-repetition review: see the word, try to recall it, then reveal.
class FlashcardsScreen extends StatefulWidget {
  const FlashcardsScreen({super.key, required this.words});

  final List<Word> words;

  @override
  State<FlashcardsScreen> createState() => _FlashcardsScreenState();
}

class _FlashcardsScreenState extends State<FlashcardsScreen> {
  late final List<Word> _queue = List.of(widget.words);
  int _index = 0;
  bool _revealed = false;
  int _known = 0;

  Future<void> _answer(bool known) async {
    await AppScope.of(context)
        .progress
        .review(_queue[_index], known: known);
    setState(() {
      if (known) _known++;
      _index++;
      _revealed = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final done = _index >= _queue.length;
    return Scaffold(
      appBar: AppBar(
        title: Text(done ? 'Review complete' : '${_index + 1} / ${_queue.length}'),
        actions: const [ZoomButton(), SizedBox(width: 8)],
      ),
      body: done ? _summary(context) : _card(context, _queue[_index]),
    );
  }

  Widget _summary(BuildContext context) {
    return PageBody(
      maxWidth: 600,
      children: [
        const SizedBox(height: 40),
        const Icon(Icons.emoji_events, size: 72),
        const SizedBox(height: 16),
        Text(
          'You knew $_known of ${_queue.length} words',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 8),
        const Text(
          'Words you did not know will come back tomorrow. Words you knew '
          'will return after longer and longer intervals.',
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Done'),
        ),
      ],
    );
  }

  Widget _card(BuildContext context, Word w) {
    final theme = Theme.of(context);
    return PageBody(
      maxWidth: 640,
      children: [
        LinearProgressIndicator(value: _index / _queue.length),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: _revealed
                ? WordDetails(word: w)
                : Column(
                    children: [
                      const SizedBox(height: 24),
                      Text(w.word,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.displaySmall),
                      const SizedBox(height: 8),
                      Tag(w.pos),
                      const SizedBox(height: 24),
                      Text(
                        'Recall its meaning, two collocations and an example sentence.',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 24),
                    ],
                  ),
          ),
        ),
        const SizedBox(height: 16),
        if (!_revealed)
          FilledButton(
            onPressed: () => setState(() => _revealed = true),
            child: const Text('Show answer'),
          )
        else
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _answer(false),
                  icon: const Icon(Icons.replay),
                  label: const Text('Again'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => _answer(true),
                  icon: const Icon(Icons.check),
                  label: const Text('I knew it'),
                ),
              ),
            ],
          ),
      ],
    );
  }
}
