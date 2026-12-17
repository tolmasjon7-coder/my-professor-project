import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_scope.dart';
import '../models/content.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../data/quiz_generator.dart';
import 'exercise_screen.dart';
import 'flashcards_screen.dart';
import '../zoom.dart';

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

        final theme = Theme.of(context);
        final mastered = progress.masteredCount(all);

        return SectionPage(
          title: 'Vocabulary',
          subtitle: 'Words & collocations for Academic writing',
          children: [
            AppCard(
              color: AppColors.ink,
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Due today',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: Colors.white70,
                              ),
                            ),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.baseline,
                              textBaseline: TextBaseline.alphabetic,
                              children: [
                                Text(
                                  '${due.length}',
                                  style: theme.textTheme.displaySmall?.copyWith(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Text(
                                    due.length == 1 ? 'word' : 'words',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.titleMedium
                                        ?.copyWith(color: Colors.white70),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      _Ring(
                        value: all.isEmpty ? 0 : mastered / all.length,
                        label: '$mastered/${all.length}',
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Recall each word with flashcards, then use it in '
                    'collocations and sentences in the quiz.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: Colors.white70,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.icon(
                        onPressed: due.isEmpty
                            ? null
                            : () => openFlashcards(
                                context,
                                due.take(20).toList(),
                              ),
                        style: FilledButton.styleFrom(
                          disabledBackgroundColor: Colors.white.withValues(
                            alpha: 0.12,
                          ),
                          disabledForegroundColor: Colors.white54,
                        ),
                        icon: const Icon(Icons.style_rounded),
                        label: Text(
                          due.isEmpty
                              ? 'All reviewed'
                              : 'Flashcards (${due.length > 20 ? 20 : due.length})',
                        ),
                      ),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: AppColors.ink,
                        ),
                        onPressed: all.length < 4
                            ? null
                            : () => openQuiz(context, 'Mixed quiz', [
                                ...due,
                                ...(all.where((w) => !due.contains(w)).toList()
                                  ..shuffle()),
                              ]),
                        icon: const Icon(Icons.quiz_rounded),
                        label: const Text('Quiz (12)'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            for (final category in TopicCategory.values)
              if (scope.content.topicsIn(category).isNotEmpty) ...[
                SectionTitle(
                  category.title,
                  subtitle: plural(
                    scope.content.topicsIn(category).length,
                    'topic',
                  ),
                ),
                ResponsiveGrid(
                  minItemWidth: 280,
                  maxColumns: 3,
                  children: [
                    for (final topic in scope.content.topicsIn(category))
                      _TopicTile(topic: topic, stage: stage),
                  ],
                ),
              ],
          ],
        );
      },
    );
  }
}

class _Ring extends StatelessWidget {
  const _Ring({required this.value, required this.label});

  final double value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 74,
      height: 74,
      child: Stack(
        fit: StackFit.expand,
        children: [
          CircularProgressIndicator(
            value: value,
            strokeWidth: 7,
            strokeCap: StrokeCap.round,
            color: AppColors.accent,
            backgroundColor: Colors.white.withValues(alpha: 0.14),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: FittedBox(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                  const Text(
                    'mastered',
                    style: TextStyle(color: Colors.white60, fontSize: 9),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TopicTile extends StatelessWidget {
  const _TopicTile({required this.topic, required this.stage});

  final Topic topic;
  final Stage stage;

  static const _accents = [
    Accents.orange,
    Accents.blue,
    Accents.lilac,
    Accents.green,
    Accents.navy,
  ];

  @override
  Widget build(BuildContext context) {
    final progress = AppScope.of(context).progress;
    final theme = Theme.of(context);
    final words = topic.wordsFor(stage);
    final mastered = progress.masteredCount(words);
    final accent = _accents[topic.title.length % _accents.length];
    return AppCard(
      padding: const EdgeInsets.all(14),
      onTap: () => Navigator.of(
        context,
      ).push(MaterialPageRoute(builder: (_) => TopicWordsScreen(topic: topic))),
      child: Row(
        children: [
          IconBubble(
            icon: Icons.auto_stories_rounded,
            color: accent.$1,
            background: accent.$2,
            size: 40,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  topic.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(height: 6),
                LinearProgressIndicator(
                  value: words.isEmpty ? 0 : mastered / words.length,
                  color: accent.$1,
                  backgroundColor: accent.$2,
                ),
                const SizedBox(height: 4),
                Text(
                  '${plural(words.length, 'word')} · $mastered mastered',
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

void openFlashcards(BuildContext context, List<Word> words) => Navigator.of(
  context,
).push(MaterialPageRoute(builder: (_) => FlashcardsScreen(words: words)));

/// Opens a memorisation quiz. Words listed first are asked first.
void openQuiz(BuildContext context, String title, List<Word> words) {
  final scope = AppScope.of(context);
  final pool = scope.content.wordsFor(scope.progress.stage);
  final quiz = QuizGenerator(pool.length >= 4 ? pool : scope.content.allWords)
      .build(words, count: 12);
  Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => ExerciseScreen(
        title: title,
        instructions:
            'Choose or type the right word. Every answer updates your '
            'spaced-repetition schedule.',
        items: [for (final q in quiz) q.item],
        onAnswered: (i, correct) =>
            scope.progress.recordQuizAnswer(quiz[i].word, correct: correct),
      ),
    ),
  );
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
        appBar: AppBar(
          title: Text('${topic.title} · ${stage.short}'),
          actions: const [ZoomButton(), SizedBox(width: 8)],
        ),
        body: PageBody(
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: words.isEmpty
                      ? null
                      : () => openFlashcards(context, words),
                  icon: const Icon(Icons.style),
                  label: const Text('Flashcards'),
                ),
                OutlinedButton.icon(
                  onPressed: words.length < 2
                      ? null
                      : () => openQuiz(
                          context,
                          topic.title,
                          List.of(words)..shuffle(),
                        ),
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
                    color: progress.boxOf(w) >= 3 ? AppColors.accent : null,
                  ),
                  title: Text(w.word),
                  subtitle: Text(
                    '${w.pos} · ${w.definition}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => WordDetailScreen(word: w),
                    ),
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
      appBar: AppBar(
        title: Text(word.word),
        actions: const [ZoomButton(), SizedBox(width: 8)],
      ),
      body: PageBody(
        children: [WordDetails(word: word, showDictionaries: true)],
      ),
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
    'https://www.oxfordlearnersdictionaries.com/search/english/?q=${Uri.encodeQueryComponent(w)}',
  );
  static Uri cambridgeUrl(String w) => Uri.parse(
    'https://dictionary.cambridge.org/search/direct/?datasetsearch=english&q=${Uri.encodeQueryComponent(w)}',
  );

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
        const SectionTitle('Collocations'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [for (final c in word.collocations) Chip(label: Text(c))],
        ),
        const SectionTitle('Example'),
        Text(
          '“${word.example}”',
          style: theme.textTheme.bodyLarge?.copyWith(
            fontStyle: FontStyle.italic,
          ),
        ),
        const SectionTitle('Synonyms'),
        Text(word.synonyms.join(', ')),
        if (showDictionaries) ...[
          const SectionTitle(
            'Read more',
            subtitle: 'Full entries in official dictionaries',
          ),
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
