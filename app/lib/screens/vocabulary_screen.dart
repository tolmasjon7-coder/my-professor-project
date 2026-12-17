import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_scope.dart';
import '../models/content.dart';
import '../widgets/common.dart';
import '../data/quiz_generator.dart';
import 'exercise_screen.dart';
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
                      Text('Today',
                          style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 4),
                      Text(
                        '${due.length} words due · '
                        '${progress.masteredCount(all)}/${all.length} mastered '
                        'in this stage',
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '1) Kartochkalar bilan so\'zni eslang. 2) Quiz bilan '
                        'collocation va gaplarda ishlatishni mashq qiling.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          FilledButton.icon(
                            onPressed: due.isEmpty
                                ? null
                                : () => openFlashcards(context, due.take(20).toList()),
                            icon: const Icon(Icons.style),
                            label: Text(due.isEmpty
                                ? 'All reviewed'
                                : 'Flashcards (${due.length > 20 ? 20 : due.length})'),
                          ),
                          FilledButton.tonalIcon(
                            onPressed: all.length < 4
                                ? null
                                : () => openQuiz(context, 'Mixed quiz',
                                    [...due, ...(all.where((w) => !due.contains(w)).toList()..shuffle())]),
                            icon: const Icon(Icons.quiz),
                            label: const Text('Quiz (12)'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              for (final category in TopicCategory.values)
                if (scope.content.topicsIn(category).isNotEmpty) ...[
                  SectionTitle(category.title, subtitle: category.titleUz),
                  for (final topic in scope.content.topicsIn(category))
                    Card(
                      child: ListTile(
                        title: Text(topic.title),
                        subtitle: Text(
                            '${topic.titleUz} · ${topic.wordsFor(stage).length} words · '
                            '${progress.masteredCount(topic.wordsFor(stage))} mastered'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => TopicWordsScreen(topic: topic),
                          ),
                        ),
                      ),
                    ),
                ],
              const SizedBox(height: 24),
            ],
          ),
        );
      },
    );
  }
}

void openFlashcards(BuildContext context, List<Word> words) =>
    Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => FlashcardsScreen(words: words)));

/// Opens a memorisation quiz. Words listed first are asked first.
void openQuiz(BuildContext context, String title, List<Word> words) {
  final scope = AppScope.of(context);
  final pool = scope.content.wordsFor(scope.progress.stage);
  final quiz = QuizGenerator(pool.length >= 4 ? pool : scope.content.allWords)
      .build(words, count: 12);
  Navigator.of(context).push(MaterialPageRoute(
    builder: (_) => ExerciseScreen(
      title: title,
      instructions: 'Choose or type the right word. Every answer updates your '
          'spaced-repetition schedule.',
      items: [for (final q in quiz) q.item],
      onAnswered: (i, correct) =>
          scope.progress.recordQuizAnswer(quiz[i].word, correct: correct),
    ),
  ));
}

class TopicWordsScreen extends StatelessWidget {
  const TopicWordsScreen({super.key, required this.topic});

  final Topic topic;

  @override
  Widget build(BuildContext context) {
    final progress = AppScope.of(context).progress;
    final stage = progress.stage;
    final words = topic.wordsFor(stage);
    return ListenableBuilder(
      listenable: progress,
      builder: (context, _) => Scaffold(
      appBar: AppBar(title: Text('${topic.title} · ${stage.short}')),
      body: PageBody(
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed:
                    words.isEmpty ? null : () => openFlashcards(context, words),
                icon: const Icon(Icons.style),
                label: const Text('Flashcards'),
              ),
              OutlinedButton.icon(
                onPressed: words.length < 2
                    ? null
                    : () => openQuiz(context, topic.title,
                        List.of(words)..shuffle()),
                icon: const Icon(Icons.quiz),
                label: const Text('Quiz'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (words.isEmpty)
            const Text('No words for this stage in this topic yet.'),
          for (final w in words)
            Card(
              child: ListTile(
                leading: Icon(
                  progress.boxOf(w) >= 3
                      ? Icons.star
                      : progress.isNew(w)
                          ? Icons.fiber_new_outlined
                          : Icons.autorenew,
                  color: progress.boxOf(w) >= 3 ? Colors.amber : null,
                ),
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
