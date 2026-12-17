import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_scope.dart';
import '../models/content.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../data/progress_store.dart';
import '../data/quiz_generator.dart';
import 'exercise_screen.dart';
import 'flashcards_screen.dart';
import '../widgets/fx.dart';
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
        final all = scope.content.allWords;
        // Reviews that are due, then the course's new words up to today.
        final course = scope.content.course;
        final today = course.currentDay(progress).number;
        final due = [
          ..._dueEasiestFirst(
              progress, [for (final w in all) if (!progress.isNew(w)) w]),
          for (final w in course.wordsIntroducedBy(today))
            if (progress.isNew(w)) w,
        ];
        final newDue = due.where(progress.isNew).length;

        // One pass for the mastered counts, overall and per level.
        var mastered = 0;
        final levelTotal = {for (final s in Stage.values) s: 0};
        final levelMastered = {for (final s in Stage.values) s: 0};
        for (final w in all) {
          final level = Stage.fromNumber(w.stage);
          levelTotal[level] = levelTotal[level]! + 1;
          if (progress.boxOf(w) >= 3) {
            mastered++;
            levelMastered[level] = levelMastered[level]! + 1;
          }
        }

        final theme = Theme.of(context);
        final starredKeys = progress.starredKeys;
        final starred = <Word>[];
        if (starredKeys.isNotEmpty) {
          final byKey = {for (final w in all) w.key: w};
          for (final k in starredKeys) {
            final w = byKey[k];
            if (w != null) starred.add(w);
          }
        }
        final categories = [
          for (final c in TopicCategory.values)
            (category: c, topics: scope.content.topicsIn(c)),
        ];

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
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Flexible(
                                  flex: 2,
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.bottomLeft,
                                    child: Text(
                                      '${due.length}',
                                      style: theme.textTheme.displaySmall
                                          ?.copyWith(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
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
                            if (due.isNotEmpty)
                              Text(
                                '${due.length - newDue} to review · '
                                '$newDue new',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: Colors.white60,
                                ),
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
                    'collocations and sentences in the quiz. Reviews and '
                    'easier words come first.',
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
                            : () {
                                final dueSet = due.toSet();
                                openQuiz(context, 'Mixed quiz', [
                                  ...due,
                                  ...(all
                                      .where((w) => !dueSet.contains(w))
                                      .toList()
                                    ..shuffle()),
                                ]);
                              },
                        icon: const Icon(Icons.quiz_rounded),
                        label: const Text('Quiz (12)'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (all.isNotEmpty)
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Mastered by level',
                        style: theme.textTheme.titleMedium),
                    const SizedBox(height: 4),
                    for (final (i, level) in Stage.values.indexed)
                      if (levelTotal[level]! > 0)
                        LabeledBar(
                          label: level.long,
                          done: levelMastered[level]!,
                          total: levelTotal[level]!,
                          color: [
                            Accents.green.$1,
                            Accents.blue.$1,
                            Accents.lilac.$1,
                          ][i],
                        ),
                  ],
                ),
              ),
            if (starred.isNotEmpty) _StarredCard(words: starred),
            for (final (:category, :topics) in categories)
              if (topics.isNotEmpty) ...[
                SectionTitle(
                  category.title,
                  subtitle: '${plural(topics.length, 'topic')} · '
                      '${plural(topics.fold(0, (n, t) => n + t.words.length), 'word')}',
                ),
                ResponsiveGrid(
                  minItemWidth: 280,
                  maxColumns: 3,
                  children: [
                    for (final topic in topics) _TopicTile(topic: topic),
                  ],
                ),
              ],
          ],
        );
      },
    );
  }
}

/// Words that are due today: reviews of weak words first, then new words
/// from the easiest level up. Ties keep the course order.
List<Word> _dueEasiestFirst(ProgressStore progress, List<Word> words) {
  final due = [
    for (var i = 0; i < words.length; i++)
      if (progress.isDue(words[i]))
        (index: i, word: words[i], box: progress.boxOf(words[i])),
  ];
  int rank(int box) => box < 0 ? 1 << 20 : box; // new words after reviews
  due.sort((a, b) {
    final byBox = rank(a.box).compareTo(rank(b.box));
    if (byBox != 0) return byBox;
    final byLevel = a.word.stage.compareTo(b.word.stage);
    if (byLevel != 0) return byLevel;
    return a.index.compareTo(b.index);
  });
  return [for (final d in due) d.word];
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
  const _TopicTile({required this.topic});

  final Topic topic;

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
    final words = topic.words;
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

Future<void> openFlashcards(BuildContext context, List<Word> words) =>
    Navigator.of(context).push<void>(
        MaterialPageRoute(builder: (_) => FlashcardsScreen(words: words)));

/// Opens a memorisation quiz. Words listed first are asked first.
Future<void> openQuiz(BuildContext context, String title, List<Word> words,
    {int count = 12}) {
  final scope = AppScope.of(context);
  final quiz = QuizGenerator(scope.content.allWords).build(words, count: count);
  return Navigator.of(context).push<void>(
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

class _StarredCard extends StatelessWidget {
  const _StarredCard({required this.words});

  final List<Word> words;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const IconBubble(
                icon: Icons.star_rounded,
                color: Color(0xFFE6A100),
                background: Color(0xFFFFF3CF),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Starred words', style: theme.textTheme.titleMedium),
                    Text(
                      '${plural(words.length, 'word')} you saved to practise',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.tonalIcon(
                onPressed: () =>
                    openFlashcards(context, words.take(20).toList()),
                icon: const Icon(Icons.style_rounded),
                label: const Text('Flashcards'),
              ),
              OutlinedButton.icon(
                onPressed: () => openQuiz(
                  context,
                  'Starred words',
                  List.of(words)..shuffle(),
                ),
                icon: const Icon(Icons.quiz_rounded),
                label: const Text('Quiz'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Colour and label for a word's spaced-repetition state.
({Color color, String label}) _statusStyle(ProgressStore progress, Word w) {
  if (progress.isNew(w)) return (color: AppColors.accent, label: 'New');
  if (progress.boxOf(w) >= 3) {
    return (color: AppColors.success, label: 'Mastered');
  }
  return (color: Accents.blue.$1, label: 'Learning');
}

class TopicWordsScreen extends StatelessWidget {
  const TopicWordsScreen({super.key, required this.topic});

  final Topic topic;

  @override
  Widget build(BuildContext context) {
    final progress = AppScope.of(context).progress;
    return ListenableBuilder(
      listenable: progress,
      builder: (context, _) {
        final theme = Theme.of(context);
        final words = topic.words;
        final due = _dueEasiestFirst(progress, words);
        var mastered = 0;
        var fresh = 0;
        final byLevel = {for (final s in Stage.values) s: <Word>[]};
        final levelMastered = {for (final s in Stage.values) s: 0};
        for (final w in words) {
          final level = Stage.fromNumber(w.stage);
          byLevel[level]!.add(w);
          if (progress.boxOf(w) >= 3) {
            mastered++;
            levelMastered[level] = levelMastered[level]! + 1;
          } else if (progress.isNew(w)) {
            fresh++;
          }
        }
        final learning = words.length - mastered - fresh;
        final levels = [
          for (final s in Stage.values)
            if (byLevel[s]!.isNotEmpty) s,
        ];
        final levelRange = levels.isEmpty
            ? null
            : levels.length == 1
            ? 'Band ${levels.first.short}'
            : 'Band ${levels.first.short.split('–').first}–'
                  '${levels.last.short.split('–').last}';
        Widget count(String label, int n, Color color) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  '$n $label',
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        );
        return Scaffold(
          appBar: AppBar(
            title: Text(topic.title),
            actions: const [ZoomButton(), SizedBox(width: 8)],
          ),
          body: PageBody(
            maxWidth: 820,
            children: [
              AppCard(
                gradient: AppColors.heroGradient,
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (levelRange != null) ...[
                                Tag(
                                  levelRange,
                                  color: AppColors.ink,
                                  background: Colors.white.withValues(
                                    alpha: 0.6,
                                  ),
                                ),
                                const SizedBox(height: 10),
                              ],
                              Text(
                                topic.title,
                                style: theme.textTheme.headlineSmall?.copyWith(
                                  color: AppColors.ink,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                topic.category.title,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: AppColors.inkSoft,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        ScoreRing(
                          value: words.isEmpty ? 0 : mastered / words.length,
                          size: 92,
                          stroke: 9,
                          color: AppColors.ink,
                          trackColor: Colors.white.withValues(alpha: 0.5),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '$mastered/${words.length}',
                                style: theme.textTheme.titleMedium?.copyWith(
                                  color: AppColors.ink,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                'mastered',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: AppColors.inkSoft,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        count('new', fresh, AppColors.accent),
                        count('learning', learning, Accents.blue.$1),
                        count('mastered', mastered, AppColors.success),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.ink,
                          ),
                          onPressed: words.isEmpty
                              ? null
                              : () => openFlashcards(
                                  context,
                                  (due.isEmpty ? words : due).take(20).toList(),
                                ),
                          icon: const Icon(Icons.style_rounded),
                          label: Text(
                            due.isEmpty
                                ? 'Flashcards'
                                : 'Flashcards (${due.length > 20 ? 20 : due.length})',
                          ),
                        ),
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: AppColors.ink,
                          ),
                          onPressed: words.length < 2
                              ? null
                              : () => openQuiz(
                                  context,
                                  topic.title,
                                  List.of(words)..shuffle(),
                                ),
                          icon: const Icon(Icons.quiz_rounded),
                          label: const Text('Quiz'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (words.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(top: 22),
                  child: Text('No words in this topic yet.'),
                )
              else
                Padding(
                  padding: const EdgeInsets.only(top: 14, left: 4),
                  child: Text(
                    'Words are grouped by level, easiest first. Tap a word '
                    'for collocations and examples.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              for (final level in levels) ...[
                SectionTitle(
                  level.long,
                  subtitle:
                      '${plural(byLevel[level]!.length, 'word')} · '
                      '${levelMastered[level]} mastered',
                  trailing: byLevel[level]!.length < 2
                      ? null
                      : TextButton.icon(
                          onPressed: () => openQuiz(
                            context,
                            '${topic.title} · Band ${level.short}',
                            List.of(byLevel[level]!)..shuffle(),
                          ),
                          icon: const Icon(Icons.quiz_rounded, size: 18),
                          label: const Text('Quiz'),
                        ),
                ),
                for (final w in byLevel[level]!) _WordRow(word: w),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _WordRow extends StatelessWidget {
  const _WordRow({required this.word});

  final Word word;

  @override
  Widget build(BuildContext context) {
    final progress = AppScope.of(context).progress;
    final theme = Theme.of(context);
    final status = _statusStyle(progress, word);
    final starred = progress.isStarred(word);
    return AppCard(
      padding: const EdgeInsets.fromLTRB(16, 12, 6, 12),
      onTap: () => Navigator.of(
        context,
      ).push(MaterialPageRoute(builder: (_) => WordDetailScreen(word: word))),
      child: Row(
        children: [
          Tooltip(
            message: status.label,
            child: Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: status.color,
                shape: BoxShape.circle,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(word.word, style: theme.textTheme.titleMedium),
                    Tag(word.pos),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  word.definition,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: starred ? 'Remove star' : 'Star this word',
            onPressed: () => progress.toggleStar(word),
            icon: Icon(
              starred ? Icons.star_rounded : Icons.star_outline_rounded,
              color: starred
                  ? const Color(0xFFE6A100)
                  : theme.colorScheme.onSurfaceVariant,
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
    final progress = AppScope.of(context).progress;
    return Scaffold(
      appBar: AppBar(
        title: Text(word.word),
        actions: [
          ListenableBuilder(
            listenable: progress,
            builder: (context, _) {
              final starred = progress.isStarred(word);
              return IconButton(
                tooltip: starred ? 'Remove star' : 'Star this word',
                onPressed: () => progress.toggleStar(word),
                icon: Icon(
                  starred ? Icons.star_rounded : Icons.star_outline_rounded,
                  color: starred ? const Color(0xFFE6A100) : null,
                ),
              );
            },
          ),
          const ZoomButton(),
          const SizedBox(width: 8),
        ],
      ),
      body: PageBody(
        maxWidth: 760,
        children: [WordDetails(word: word, showDictionaries: true)],
      ),
    );
  }
}

/// Pattern that finds [word] (or an inflected form) inside a sentence.
RegExp _wordPattern(String word) {
  String stem(String p) {
    if (p.length > 6) return p.substring(0, p.length - 2);
    if (p.length > 4 && (p.endsWith('e') || p.endsWith('y'))) {
      return p.substring(0, p.length - 1);
    }
    return p;
  }

  final parts = word
      .trim()
      .split(RegExp(r'[\s-]+'))
      .where((p) => p.isNotEmpty)
      .map((p) => '${RegExp.escape(stem(p))}\\w*');
  return RegExp('\\b${parts.join(r'[\s-]+')}', caseSensitive: false);
}

/// Splits [text] into spans with every match of [word] in [bold].
List<TextSpan> _emphasise(String text, String word, TextStyle bold) {
  final spans = <TextSpan>[];
  var pos = 0;
  for (final m in _wordPattern(word).allMatches(text)) {
    if (m.start > pos) spans.add(TextSpan(text: text.substring(pos, m.start)));
    spans.add(TextSpan(text: m.group(0), style: bold));
    pos = m.end;
  }
  if (pos < text.length) spans.add(TextSpan(text: text.substring(pos)));
  return spans;
}

/// Full information about a word. Also used on the back of a flashcard,
/// where it is shown in a compact form (when [showDictionaries] is false).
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

  bool get _compact => !showDictionaries;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final bold = TextStyle(
      fontWeight: FontWeight.w800,
      color: _compact ? scheme.onSurface : AppColors.accentInk,
    );

    Widget label(String text, IconData icon) => Padding(
      padding: EdgeInsets.only(top: _compact ? 14 : 20, bottom: 8),
      child: Row(
        children: [
          Icon(icon, size: 18, color: AppColors.accent),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text.toUpperCase(),
              style: theme.textTheme.labelMedium?.copyWith(
                letterSpacing: 1.1,
                fontWeight: FontWeight.w700,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );

    Widget block(Widget child, {Color? color}) => _compact
        ? Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: color ?? scheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(16),
            ),
            child: child,
          )
        : AppCard(margin: EdgeInsets.zero, color: color, child: child);

    Widget pill(Widget child, {required Color bg}) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: child,
    );

    final stage = Stage.fromNumber(word.stage);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_compact)
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(word.word, style: theme.textTheme.headlineSmall),
              Tag(word.pos),
            ],
          )
        else
          _WordHero(word: word, stage: stage),
        label('Definition', Icons.menu_book_rounded),
        block(
          Text(
            word.definition,
            style: theme.textTheme.bodyLarge?.copyWith(height: 1.5),
          ),
        ),
        if (word.collocations.isNotEmpty) ...[
          label('Collocations', Icons.link_rounded),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final c in word.collocations)
                pill(
                  Text.rich(
                    TextSpan(children: _emphasise(c, word.word, bold)),
                    style: theme.textTheme.bodyMedium,
                  ),
                  bg: scheme.surface,
                ),
            ],
          ),
        ],
        label('Example', Icons.format_quote_rounded),
        block(
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '“',
                style: theme.textTheme.displaySmall?.copyWith(
                  color: AppColors.accent,
                  height: 0.9,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text.rich(
                  TextSpan(children: _emphasise(word.example, word.word, bold)),
                  style: theme.textTheme.bodyLarge?.copyWith(
                    fontStyle: FontStyle.italic,
                    height: 1.5,
                  ),
                ),
              ),
            ],
          ),
          color: AppColors.accentSoft,
        ),
        if (word.synonyms.isNotEmpty) ...[
          label('Synonyms', Icons.swap_horiz_rounded),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final s in word.synonyms)
                Tag(s, background: AppColors.cool, color: AppColors.inkSoft),
            ],
          ),
        ],
        if (showDictionaries) ...[
          label('Read more in official dictionaries', Icons.public_rounded),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: () => _launch(oxfordUrl(word.word)),
                icon: const Icon(Icons.open_in_new_rounded),
                label: const Text('Oxford Learner\'s'),
              ),
              OutlinedButton.icon(
                onPressed: () => _launch(cambridgeUrl(word.word)),
                icon: const Icon(Icons.open_in_new_rounded),
                label: const Text('Cambridge Dictionary'),
              ),
            ],
          ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }

  Future<void> _launch(Uri url) =>
      launchUrl(url, mode: LaunchMode.externalApplication);
}

class _WordHero extends StatelessWidget {
  const _WordHero({required this.word, required this.stage});

  final Word word;
  final Stage stage;

  @override
  Widget build(BuildContext context) {
    final progress = AppScope.of(context).progress;
    final theme = Theme.of(context);
    final glass = Colors.white.withValues(alpha: 0.6);
    return ListenableBuilder(
      listenable: progress,
      builder: (context, _) {
        final status = _statusStyle(progress, word);
        return Container(
          width: double.infinity,
          margin: const EdgeInsets.only(top: 6),
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            gradient: AppColors.heroGradient,
            borderRadius: BorderRadius.circular(28),
            boxShadow: softShadow(context),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  Tag(word.pos, color: AppColors.ink, background: glass),
                  Tag(
                    'Band ${stage.short}',
                    color: AppColors.ink,
                    background: glass,
                  ),
                  if (progress.isStarred(word))
                    const Tag(
                      '★ Starred',
                      color: Colors.white,
                      background: Color(0xFFE6A100),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                word.word,
                style: theme.textTheme.displaySmall?.copyWith(
                  color: AppColors.ink,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 9,
                      height: 9,
                      decoration: BoxDecoration(
                        color: status.color,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        progress.statusOf(word),
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: AppColors.ink,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
