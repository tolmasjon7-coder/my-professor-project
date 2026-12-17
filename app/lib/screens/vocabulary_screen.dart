import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_scope.dart';
import '../models/content.dart';
import '../widgets/common.dart';
import 'flashcards_screen.dart';

class VocabularyScreen extends StatelessWidget {
  const VocabularyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    return ListenableBuilder(
      listenable: scope.progress,
      builder: (context, _) {
        final progress = scope.progress;
        final stage = progress.stage;
        final all = scope.content.wordsFor(stage);
        final due = progress.dueWords(all);

        return Scaffold(
          appBar: AppBar(title: Text('Vocabulary · ${stage.short}')),
          body: PageBody(
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Today\'s review',
                          style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 4),
                      Text(
                        '${due.length} words due · '
                        '${progress.masteredCount(all)}/${all.length} mastered',
                      ),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: due.isEmpty
                            ? null
                            : () => Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        FlashcardsScreen(words: due),
                                  ),
                                ),
                        icon: const Icon(Icons.play_arrow),
                        label: Text(due.isEmpty
                            ? 'All done for today'
                            : 'Start review'),
                      ),
                    ],
                  ),
                ),
              ),
              const SectionTitle('Topics',
                  subtitle: 'Mavzu bo\'yicha so\'zlar va collocationlar'),
              for (final topic in scope.content.topics)
                Card(
                  child: ListTile(
                    title: Text(topic.title),
                    subtitle: Text(
                        '${topic.titleUz} · ${topic.wordsFor(stage).length} words'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => TopicWordsScreen(topic: topic),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class TopicWordsScreen extends StatelessWidget {
  const TopicWordsScreen({super.key, required this.topic});

  final Topic topic;

  @override
  Widget build(BuildContext context) {
    final progress = AppScope.of(context).progress;
    final stage = progress.stage;
    final words = topic.wordsFor(stage);
    return Scaffold(
      appBar: AppBar(title: Text('${topic.title} · ${stage.short}')),
      body: PageBody(
        children: [
          if (words.length > 1)
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => FlashcardsScreen(words: words),
                  ),
                ),
                icon: const Icon(Icons.style),
                label: const Text('Practise this topic'),
              ),
            ),
          const SizedBox(height: 8),
          for (final w in words)
            Card(
              child: ListTile(
                title: Text(w.word),
                subtitle: Text('${w.pos} · ${w.uz}'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => WordDetailScreen(word: w)),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class WordDetailScreen extends StatelessWidget {
  const WordDetailScreen({super.key, required this.word});

  final Word word;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(word.word)),
      body: PageBody(children: [WordDetails(word: word, showDictionaries: true)]),
    );
  }
}

/// Full information about a word. Also used on the back of a flashcard.
class WordDetails extends StatelessWidget {
  const WordDetails({
    super.key,
    required this.word,
    this.showDictionaries = false,
  });

  final Word word;
  final bool showDictionaries;

  static Uri oxfordUrl(String w) => Uri.parse(
      'https://www.oxfordlearnersdictionaries.com/search/english/?q=${Uri.encodeQueryComponent(w)}');
  static Uri cambridgeUrl(String w) => Uri.parse(
      'https://dictionary.cambridge.org/search/direct/?datasetsearch=english&q=${Uri.encodeQueryComponent(w)}');

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Flexible(
              child: Text(word.word, style: theme.textTheme.headlineSmall),
            ),
            const SizedBox(width: 8),
            Tag(word.pos),
          ],
        ),
        const SizedBox(height: 8),
        Text(word.definition, style: theme.textTheme.bodyLarge),
        const SizedBox(height: 4),
        Text('🇺🇿 ${word.uz}',
            style: theme.textTheme.bodyMedium
                ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        const SectionTitle('Collocations'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [for (final c in word.collocations) Chip(label: Text(c))],
        ),
        const SectionTitle('Example'),
        Text('“${word.example}”',
            style: theme.textTheme.bodyLarge
                ?.copyWith(fontStyle: FontStyle.italic)),
        const SectionTitle('Synonyms'),
        Text(word.synonyms.join(', ')),
        if (showDictionaries) ...[
          const SectionTitle('Read more',
              subtitle: 'To\'liq maqola rasmiy lug\'atlarda'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: () => _launch(oxfordUrl(word.word)),
                icon: const Icon(Icons.open_in_new),
                label: const Text('Oxford Learner\'s'),
              ),
              OutlinedButton.icon(
                onPressed: () => _launch(cambridgeUrl(word.word)),
                icon: const Icon(Icons.open_in_new),
                label: const Text('Cambridge Dictionary'),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Future<void> _launch(Uri url) =>
      launchUrl(url, mode: LaunchMode.externalApplication);
}
