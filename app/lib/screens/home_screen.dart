import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../data/course.dart';
import '../data/dictionary_apps.dart';
import '../data/model_answers.dart';
import '../data/progress_store.dart';
import '../models/content.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/general_pronunciation.dart';
import '../widgets/level_badge.dart';
import '../zoom.dart';
import 'app_shell.dart';
import 'course_screen.dart';
import 'dictionary_screen.dart';
import 'grammar_screen.dart';
import 'model_answers_screen.dart';
import 'progress_screen.dart';
import 'reading_list_screen.dart';
import 'size_test_screen.dart';
import 'vocabulary_screen.dart';
import 'writing_screen.dart';

/// The first page: every section of the app at a glance. Side-by-side
/// columns with direct links on a wide screen, coloured cards on a phone.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  /// Headwords in the general dictionary, rounded down.
  static const dictionaryWords = 114000;

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    return ListenableBuilder(
      listenable: scope.progress,
      builder: (context, _) => Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: LayoutBuilder(builder: (context, c) {
            final sections = _sections(scope);
            final side = c.maxWidth >= 700 ? 32.0 : 16.0;
            final textScale = MediaQuery.textScalerOf(context).scale(10) / 10;
            // Width in "normal text" units: large text needs fewer columns.
            final room = c.maxWidth / textScale;
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1500),
                child: ListView(
                  padding: EdgeInsets.fromLTRB(side, 14, side, 20),
                  children: [
                    _Header(wide: room >= 700),
                    const SizedBox(height: 16),
                    _CourseBanner(wide: room >= 700),
                    const SizedBox(height: 16),
                    if (room >= 700)
                      _rows(
                        [for (final s in sections) _SectionColumn(section: s)],
                        room >= 1080 ? 6 : 3,
                      )
                    else
                      _rows(
                        [for (final s in sections) _SectionTile(section: s)],
                        room >= 300 ? 2 : 1,
                      ),
                  ],
                ),
              ),
            );
          }),
        ),
      ),
    );
  }

  /// Rows of [perRow] equally wide and equally tall cards.
  static Widget _rows(List<Widget> cards, int perRow) => Column(
        children: [
          for (var i = 0; i < cards.length; i += perRow)
            Padding(
              padding: EdgeInsets.only(top: i == 0 ? 0 : 12),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var j = i; j < i + perRow; j++) ...[
                      if (j > i) const SizedBox(width: 12),
                      Expanded(child: cards[j]),
                    ],
                  ],
                ),
              ),
            ),
        ],
      );

  static void _push(BuildContext context, Widget page) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));

  static void _tab(BuildContext context, AppTab tab) =>
      ShellTabs.maybeOf(context)?.value = tab;

  static void _say(BuildContext context, String text) =>
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(SnackBar(content: Text(text)));

  static void _openWords(
      BuildContext context, String title, List<Word> words, String empty) {
    if (words.isEmpty) return _say(context, empty);
    _push(
      context,
      TopicWordsScreen(
        topic: Topic(
          id: title,
          title: title,
          titleUz: title,
          category: TopicCategory.academic,
          words: words,
        ),
      ),
    );
  }

  static List<_Section> _sections(AppScope scope) {
    final content = scope.content;
    final progress = scope.progress;
    final course = content.course;
    final due = dueWords(scope).length;
    final starred = starredWords(scope);
    final myWords = progress.myWords;
    final mistakes = progress.mistakeKeys.length;
    final streak = progress.streak;

    String passages(Stage s) =>
        '${content.passages.where((p) => p.stage == s.number).length}';
    String lessons(String task) => '${content.lessons.where((l) => l.task == task || l.task == 'Both').length}';
    _Link reading(ReadingPart part, [String? count]) => _Link(part.title,
        (c) => _push(c, ReadingListScreen(part: part)), count);
    _Link grammar(String label, GrammarCategory category) => _Link(
        label, (c) => _push(c, GrammarScreen(category: category)));
    _Link results(String label, ProgressPart part) =>
        _Link(label, (c) => _push(c, ProgressScreen(part: part)));

    return [
      _Section(
        tab: AppTab.reading,
        color: const Color(0xFF2F6BDE),
        soft: const Color(0xFFE6EEFD),
        stat: plural(content.passages.length, 'passage'),
        about: 'Exam skills, passages, full tests',
        links: [
          reading(ReadingPart.skills, '${content.readingSkills.length}'),
          reading(ReadingPart.band67, passages(Stage.s1)),
          reading(ReadingPart.band78, passages(Stage.s2)),
          reading(ReadingPart.band89, passages(Stage.s3)),
          _Link('Full Reading test', (c) {
            // The next test day of the course; it explains what is left to do
            // when it is not open yet.
            final day = course.days.where((d) =>
                d.steps.any((s) =>
                    s.kind == StepKind.test && !course.stepDone(d, s, progress)));
            openDay(c, day.isEmpty ? course.days.last : day.first);
          }),
          reading(ReadingPart.tips),
        ],
      ),
      _Section(
        tab: AppTab.writing,
        color: const Color(0xFFE8590C),
        soft: const Color(0xFFFFEBDD),
        stat: '200 model answers',
        about: 'Lessons, exercises, essays to read',
        links: [
          _Link('Model answers', (c) => _push(c, const ModelAnswersScreen()),
              '200'),
          for (final task in const ['Task 1', 'Task 2'])
            _Link(
              '$task lessons',
              (c) => _push(
                  c, WritingScreen(task: task, part: WritingPart.lessons)),
              lessons(task),
            ),
          _Link(
            'Exercises',
            (c) => _push(c, const WritingScreen(part: WritingPart.exercises)),
            '${content.exercises.length}',
          ),
          _Link('Advice', (c) => _push(c, const _WritingAdviceScreen())),
          _Link(
            'Mistake notebook',
            (c) => mistakes == 0
                ? _say(c, 'Your mistake notebook is empty.')
                : openMistakeNotebook(c),
            mistakes == 0 ? null : '$mistakes',
          ),
        ],
      ),
      _Section(
        tab: AppTab.grammar,
        color: const Color(0xFF12926A),
        soft: const Color(0xFFDFF5EC),
        stat: plural(content.grammar.length, 'unit'),
        about: 'Tenses, articles, linking and more',
        links: [
          grammar('Tenses', GrammarCategory.tenses),
          grammar('Articles and nouns', GrammarCategory.nouns),
          grammar('Sentence structure', GrammarCategory.sentences),
          grammar('Linking', GrammarCategory.linking),
          grammar('Punctuation', GrammarCategory.punctuation),
          _Link('All units', (c) => _tab(c, AppTab.grammar)),
        ],
      ),
      _Section(
        tab: AppTab.words,
        color: const Color(0xFF7B51D3),
        soft: const Color(0xFFEFE8FC),
        stat: '${_thousands(content.allWords.length)} IELTS words',
        about: 'Flashcards, quizzes, topics',
        links: [
          _Link(
            'Flashcards',
            (c) => due == 0
                ? _say(c, 'No words are due now. Well done!')
                : openFlashcards(c, dueWords(scope).take(20).toList()),
            due == 0 ? null : '${due > 20 ? 20 : due}',
          ),
          _Link('Mixed quiz', openMixedQuiz),
          _Link('Topics',
              (c) => _push(c, const VocabularyScreen(topicsOnly: true))),
          _Link(
            'Starred words',
            (c) => _openWords(c, 'Starred words', starred,
                'No starred words yet. Tap the star on a word page to save it.'),
            starred.isEmpty ? null : '${starred.length}',
          ),
          _Link(
            'My words',
            (c) => _openWords(c, 'My words', myWords,
                'Words you miss in the vocabulary size test are saved here.'),
            myWords.isEmpty ? null : '${myWords.length}',
          ),
          _Link('Vocabulary size test', openSizeTest),
        ],
      ),
      _Section(
        tab: AppTab.dictionary,
        color: const Color(0xFF0C8599),
        soft: const Color(0xFFDDF4F7),
        stat: '${_thousands(dictionaryWords)} words',
        about: 'Meanings, synonyms, collocations',
        links: [
          _Link('Look up a word',
              (c) => _push(c, const DictionaryScreen(autofocus: true))),
          _Link(
              'Collocations',
              (c) => _push(c,
                  const DictionaryScreen(mode: DictionaryMode.collocations))),
          _Link(
              'Thesaurus',
              (c) => _push(
                  c, const DictionaryScreen(mode: DictionaryMode.thesaurus))),
          _Link(
              'Pronunciation packs',
              (c) => _push(
                  c,
                  const SectionPage(title: 'Pronunciation packs', children: [
                    AppCard(child: PronunciationPacksCard()),
                  ]))),
          _Link(
              'CEFR levels',
              (c) => _push(
                  c,
                  const SectionPage(
                      title: 'CEFR levels', children: [LevelLegend()]))),
          _Link(
              DictionaryApp.onAndroid
                  ? 'Dictionary apps'
                  : 'Dictionary websites',
              (c) => _push(c, const DictionaryAppsScreen())),
        ],
      ),
      _Section(
        tab: AppTab.progress,
        color: const Color(0xFFD6336C),
        soft: const Color(0xFFFDE5EE),
        stat: streak == 0 ? 'Start your streak today' : '$streak-day streak',
        about: 'Daily goal, band gates, results',
        links: [
          results('Daily goal', ProgressPart.goal),
          results('This week', ProgressPart.week),
          results('Band gates', ProgressPart.gates),
          _Link('Total XP', (c) => _tab(c, AppTab.progress),
              _thousands(progress.totalXp)),
          _Link('Words learned', (c) => _tab(c, AppTab.progress),
              '${progress.masteredCount(content.allWords)}'),
          results('Why I lose marks', ProgressPart.marks),
        ],
      ),
    ];
  }

  static String _thousands(int n) => n >= 1000
      ? '${n ~/ 1000},${(n % 1000).toString().padLeft(3, '0')}'
      : '$n';
}

class _Link {
  const _Link(this.label, this.open, [this.count]);

  final String label;
  final void Function(BuildContext) open;
  final String? count;
}

class _Section {
  const _Section({
    required this.tab,
    required this.color,
    required this.soft,
    required this.stat,
    required this.about,
    required this.links,
  });

  final AppTab tab;
  final Color color;
  final Color soft;
  final String stat;
  final String about;
  final List<_Link> links;
}

// ---- Top of the page --------------------------------------------------------

class _Header extends StatelessWidget {
  const _Header({required this.wide});

  final bool wide;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    void search() =>
        HomeScreen._push(context, const DictionaryScreen(autofocus: true));
    return Row(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFFFF9A56), AppColors.accent],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Icon(Icons.auto_stories_rounded,
              color: Colors.white, size: 24),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text('English with me',
                    maxLines: 1, style: theme.textTheme.titleLarge),
              ),
              Text(
                'IELTS Academic · Band 6 → 9',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        if (wide)
          SizedBox(
            width: 340,
            child: Material(
                color: AppColors.cardSunken,
                shape: const StadiumBorder(
                    side: BorderSide(color: AppColors.line)),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: search,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 12),
                    child: Row(
                      children: [
                        const Icon(Icons.search_rounded,
                            color: AppColors.muted, size: 20),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Look up any word',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodyMedium
                                ?.copyWith(color: AppColors.muted),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ),
          )
        else
          IconButton(
            tooltip: 'Look up a word',
            onPressed: search,
            icon: const Icon(Icons.search_rounded),
          ),
        const SizedBox(width: 6),
        const ZoomButton(),
      ],
    );
  }
}

class _CourseBanner extends StatelessWidget {
  const _CourseBanner({required this.wide});

  final bool wide;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scope = AppScope.of(context);
    final ProgressStore progress = scope.progress;
    final course = scope.content.course;
    final day = course.currentDay(progress);
    final daysDone = course.daysCompleted(progress);
    final finished = daysDone >= Course.totalDays;
    final band = course.currentBand(progress).toStringAsFixed(1);
    return AppCard(
      margin: EdgeInsets.zero,
      gradient: AppColors.heroGradient,
      padding: EdgeInsets.all(wide ? 20 : 16),
      onTap: () => HomeScreen._tab(context, AppTab.course),
      child: Row(
        children: [
          if (wide) ...[
            const IconBubble(
                icon: Icons.route_rounded, background: Colors.white, size: 52),
            const SizedBox(width: 16),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Course',
                    style: theme.textTheme.labelLarge
                        ?.copyWith(color: AppColors.accentInk)),
                Text(
                  finished
                      ? 'Course complete'
                      : 'Day ${day.number} of ${Course.totalDays}',
                  style: theme.textTheme.titleLarge
                      ?.copyWith(color: AppColors.ink),
                ),
                Text(
                  'Band $band · ${course.stepsDone(day, progress)} of '
                  '${plural(day.steps.length, 'step')} done today',
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: AppColors.inkSoft),
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: daysDone / Course.totalDays,
                    minHeight: 7,
                    color: AppColors.ink,
                    backgroundColor: Colors.white.withValues(alpha: 0.55),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(width: wide ? 28 : 12),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.ink,
              padding: EdgeInsets.symmetric(
                  horizontal: wide ? 22 : 18, vertical: 14),
            ),
            onPressed: () => openDay(context, day),
            child: Text(wide ? "Open today's plan" : 'Today'),
          ),
        ],
      ),
    );
  }
}

// ---- Sections ---------------------------------------------------------------

/// A section with its direct links, for wide screens.
class _SectionColumn extends StatelessWidget {
  const _SectionColumn({required this.section});

  final _Section section;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = section;
    return Material(
      color: theme.colorScheme.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: s.color.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Ink(
            color: s.soft,
            child: InkWell(
              onTap: () => HomeScreen._tab(context, s.tab),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 12, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    IconBubble(
                      icon: s.tab.selectedIcon,
                      color: Colors.white,
                      background: s.color,
                      size: 42,
                    ),
                    const SizedBox(height: 12),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(s.tab.label,
                          maxLines: 1,
                          style: theme.textTheme.titleLarge
                              ?.copyWith(color: AppColors.ink)),
                    ),
                    Text(
                      s.stat,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: AppColors.inkSoft),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          for (final link in s.links)
            InkWell(
              onTap: () => link.open(context),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        link.label,
                        style: theme.textTheme.bodyMedium
                            ?.copyWith(fontWeight: FontWeight.w500),
                      ),
                    ),
                    const SizedBox(width: 6),
                    if (link.count case final count?)
                      Text(
                        count,
                        style: theme.textTheme.labelMedium?.copyWith(
                            color: s.color, fontWeight: FontWeight.w700),
                      )
                    else
                      Icon(Icons.chevron_right_rounded,
                          size: 18, color: s.color.withValues(alpha: 0.7)),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

/// A section as one coloured card, for phones.
class _SectionTile extends StatelessWidget {
  const _SectionTile({required this.section});

  final _Section section;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = section;
    return Material(
      color: s.soft,
      borderRadius: BorderRadius.circular(22),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => HomeScreen._tab(context, s.tab),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconBubble(
                    icon: s.tab.selectedIcon,
                    color: Colors.white,
                    background: s.color,
                    size: 46,
                  ),
                  Icon(Icons.arrow_forward_rounded, color: s.color, size: 20),
                ],
              ),
              const SizedBox(height: 14),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(s.tab.label,
                    maxLines: 1,
                    style: theme.textTheme.titleLarge
                        ?.copyWith(color: AppColors.ink)),
              ),
              const SizedBox(height: 2),
              Text(s.stat,
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: AppColors.inkSoft)),
              const SizedBox(height: 6),
              Text(s.about,
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: AppColors.muted, height: 1.35)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Chooses between the advice for Task 1 and Task 2.
class _WritingAdviceScreen extends StatelessWidget {
  const _WritingAdviceScreen();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SectionPage(
      title: 'Writing advice',
      children: [
        for (final task in const [1, 2])
          AppCard(
            onTap: () async {
              final book = await ModelAnswerBook.load(task);
              if (!context.mounted) return;
              HomeScreen._push(context, AdviceScreen(task: task, book: book));
            },
            child: Row(
              children: [
                const IconBubble(icon: Icons.lightbulb_outline_rounded),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Task $task advice',
                          style: theme.textTheme.titleMedium),
                      Text(
                        'Marking criteria, structure, useful language and '
                        'common mistakes',
                        style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.arrow_forward_rounded),
              ],
            ),
          ),
      ],
    );
  }
}
