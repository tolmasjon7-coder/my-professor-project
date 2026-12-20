import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../data/progress_store.dart';
import '../models/content.dart';
import '../theme.dart';
import '../widgets/speak_button.dart';
import '../widgets/common.dart';
import '../widgets/fx.dart';
import 'writing_screen.dart';
import '../zoom.dart';

/// A Writing lesson presented as a course page: hero header, numbered
/// steps, band-ladder examples, key takeaways and a sticky "learned" bar.
class LessonScreen extends StatefulWidget {
  const LessonScreen({super.key, required this.lesson});

  final Lesson lesson;

  @override
  State<LessonScreen> createState() => _LessonScreenState();
}

class _LessonScreenState extends State<LessonScreen> {
  final _scroll = ScrollController();
  final _readProgress = ValueNotifier<double>(0);
  int _celebration = 0;

  Lesson get lesson => widget.lesson;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
  }

  void _onScroll() {
    if (!_scroll.hasClients) return;
    final max = _scroll.position.maxScrollExtent;
    _readProgress.value = max <= 0 ? 1 : (_scroll.offset / max).clamp(0.0, 1.0);
  }

  @override
  void dispose() {
    _scroll.dispose();
    _readProgress.dispose();
    super.dispose();
  }

  int get _wordCount {
    int words(String? t) => t == null || t.trim().isEmpty
        ? 0
        : t.trim().split(RegExp(r'\s+')).length;
    var n = words(lesson.summary);
    for (final s in lesson.sections) {
      n += words(s.text);
      for (final b in s.bullets) {
        n += words(b);
      }
      for (final e in s.examples) {
        n += words(e.text) + words(e.note);
      }
    }
    return n;
  }

  Future<void> _markLearned(ProgressStore progress) async {
    await progress.markLessonDone(lesson.id);
    if (!mounted) return;
    setState(() => _celebration++);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.ink,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        content: const Row(
          children: [
            Icon(Icons.celebration_rounded, color: AppColors.accent),
            SizedBox(width: 10),
            Expanded(
              child: Text('Lesson learned! +${ProgressStore.xpLesson} XP'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final theme = Theme.of(context);
    final stage = Stage.fromNumber(lesson.stage);
    // A grammar unit continues with the next unit and practises its own
    // sets; a Writing lesson continues within its level.
    final unit = scope.content.grammarUnitOf(lesson.id);
    final stageLessons = unit != null
        ? [for (final u in scope.content.grammar) u.lesson]
        : scope.content.lessonsFor(stage);
    final i = stageLessons.indexWhere((l) => l.id == lesson.id);
    final next = i >= 0 && i + 1 < stageLessons.length
        ? stageLessons[i + 1]
        : null;
    final related = unit != null
        ? unit.exercises
        : scope.content
            .exercisesFor(stage)
            .where((x) => x.task == lesson.task || x.task == 'Both')
            .take(3)
            .toList();
    final takeaways = [
      for (final s in lesson.sections)
        if (s.bullets.isNotEmpty) s.bullets.first,
    ].take(5).toList();

    return ListenableBuilder(
      listenable: scope.progress,
      builder: (context, _) {
        final done = scope.progress.lessonDone(lesson.id);
        return Scaffold(
          appBar: AppBar(
            title: Text(lesson.title),
            actions: const [ZoomButton(), SizedBox(width: 8)],
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(3),
              child: ValueListenableBuilder<double>(
                valueListenable: _readProgress,
                builder: (context, v, _) => LinearProgressIndicator(
                  value: v,
                  minHeight: 3,
                  borderRadius: BorderRadius.zero,
                  backgroundColor: Colors.transparent,
                ),
              ),
            ),
          ),
          bottomNavigationBar: _BottomBar(
            done: done,
            next: next,
            onLearned: () => _markLearned(scope.progress),
          ),
          body: ConfettiBurst(
            key: ValueKey(_celebration),
            play: _celebration > 0,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 860),
                child: ListView(
                  controller: _scroll,
                  padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
                  children: [
                    _Hero(
                      lesson: lesson,
                      stage: stage,
                      done: done,
                      minutes: (_wordCount / 180).ceil().clamp(1, 99),
                      examples: lesson.sections.fold(
                        0,
                        (n, s) => n + s.examples.length,
                      ),
                    ),
                    for (var n = 0; n < lesson.sections.length; n++)
                      _SectionStep(
                        number: n + 1,
                        section: lesson.sections[n],
                        words: lesson.highlight,
                      ),
                    if (takeaways.isNotEmpty)
                      _Takeaways(items: takeaways, words: lesson.highlight),
                    if (related.isNotEmpty) ...[
                      const SectionTitle(
                        'Practise now',
                        subtitle: 'Use what you learned straight away',
                      ),
                      for (final x in related)
                        AppCard(
                          onTap: () => openExercise(context, x),
                          padding: const EdgeInsets.all(14),
                          child: Row(
                            children: [
                              IconBubble(
                                icon: Icons.task_alt_rounded,
                                color: Accents.orange.$1,
                                background: Accents.orange.$2,
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      x.title,
                                      style: theme.textTheme.titleMedium,
                                    ),
                                    Text(
                                      '${plural(x.items.length, 'item')} · ${x.task}',
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(
                                            color: theme
                                                .colorScheme
                                                .onSurfaceVariant,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              const Icon(Icons.arrow_forward_rounded),
                            ],
                          ),
                        ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({
    required this.lesson,
    required this.stage,
    required this.done,
    required this.minutes,
    required this.examples,
  });

  final Lesson lesson;
  final Stage stage;
  final bool done;
  final int minutes;
  final int examples;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget meta(IconData icon, String text) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: AppColors.inkSoft),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            text,
            style: theme.textTheme.labelMedium?.copyWith(
              color: AppColors.inkSoft,
            ),
          ),
        ),
      ],
    );
    final glass = Colors.white.withValues(alpha: 0.6);
    return Container(
      margin: const EdgeInsets.only(top: 6, bottom: 6),
      padding: const EdgeInsets.all(20),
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
              Tag(lesson.task, color: AppColors.ink, background: glass),
              Tag(
                'Band ${stage.short}',
                color: AppColors.ink,
                background: glass,
              ),
              if (done)
                const Tag(
                  'Learned ✓',
                  color: Colors.white,
                  background: AppColors.success,
                ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            lesson.title,
            style: theme.textTheme.headlineSmall?.copyWith(
              color: AppColors.ink,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            lesson.summary,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: AppColors.inkSoft,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Wrap(
              spacing: 16,
              runSpacing: 8,
              children: [
                meta(
                  Icons.format_list_numbered_rounded,
                  plural(lesson.sections.length, 'step'),
                ),
                meta(Icons.schedule_rounded, '$minutes min read'),
                if (examples > 0)
                  meta(Icons.format_quote_rounded, plural(examples, 'example')),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionStep extends StatelessWidget {
  const _SectionStep({
    required this.number,
    required this.section,
    this.words = const {},
  });

  final int number;
  final LessonSection section;
  final Set<String> words;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasBody = section.text != null || section.bullets.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.only(top: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  color: AppColors.accent,
                  shape: BoxShape.circle,
                ),
                child: Text(
                  '$number',
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    section.heading,
                    style: theme.textTheme.titleLarge,
                  ),
                ),
              ),
            ],
          ),
          if (hasBody) ...[
            const SizedBox(height: 10),
            AppCard(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (section.text != null)
                    EmphasisText(
                      section.text!,
                      selectable: true,
                      style: theme.textTheme.bodyLarge?.copyWith(height: 1.6),
                    ),
                  if (section.bullets.isNotEmpty) ...[
                    if (section.text != null) const SizedBox(height: 10),
                    Bullets(
                      section.bullets,
                      icon: Icons.arrow_right_alt_rounded,
                      words: words,
                    ),
                  ],
                ],
              ),
            ),
          ],
          for (final e in section.examples)
            _ExampleCard(example: e, words: words),
        ],
      ),
    );
  }
}

typedef _ExampleStyle = ({Color color, Color soft, IconData? icon});

/// Visual style of an example, chosen from its label.
_ExampleStyle _styleFor(String? label) {
  final l = (label ?? '').toLowerCase();
  final band = RegExp(r'band\s*([6-9])').firstMatch(l);
  if (band != null) {
    return switch (band.group(1)) {
      '6' => (color: AppColors.inkSoft, soft: AppColors.cool, icon: null),
      '7' => (color: Accents.blue.$1, soft: Accents.blue.$2, icon: null),
      '8' => (color: Accents.lilac.$1, soft: Accents.lilac.$2, icon: null),
      _ => (
        color: AppColors.accent,
        soft: AppColors.accentSoft,
        icon: Icons.workspace_premium_rounded,
      ),
    };
  }
  if (RegExp(
    r'✗|✘|incorrect|wrong|avoid|weak|vague|informal|off-topic|unclear|'
    r'repetitive|over-sophisticated|mechanical|before|partly',
  ).hasMatch(l)) {
    return (
      color: AppColors.error,
      soft: AppColors.errorSoft,
      icon: Icons.close_rounded,
    );
  }
  if (RegExp(
    r'✓|✔|correct|better|strong|improved|accurate|natural|clear|formal|'
    r'on-topic|model|developed|after',
  ).hasMatch(l)) {
    return (
      color: AppColors.success,
      soft: AppColors.successSoft,
      icon: Icons.check_rounded,
    );
  }
  return (color: AppColors.muted, soft: AppColors.cardSunken, icon: null);
}

class _ExampleCard extends StatelessWidget {
  const _ExampleCard({required this.example, this.words = const {}});

  final LessonExample example;
  final Set<String> words;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = _styleFor(example.label);
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(18),
          boxShadow: softShadow(context, strength: 0.5),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: Stack(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(19, 14, 16, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (example.label != null) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: style.soft,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (style.icon != null) ...[
                              Icon(style.icon, size: 14, color: style.color),
                              const SizedBox(width: 4),
                            ],
                            Flexible(
                              child: Text(
                                switch (example.label!.trim()) {
                                  '✗' || '✘' => 'Incorrect',
                                  '✓' || '✔' => 'Correct',
                                  final l => l,
                                },
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: style.color,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: EmphasisText(
                            example.text,
                            selectable: true,
                            words: words,
                            style: theme.textTheme.bodyLarge?.copyWith(
                              fontStyle: FontStyle.italic,
                              height: 1.5,
                            ),
                          ),
                        ),
                        SpeakButton(example.text, size: 20),
                      ],
                    ),
                    if (example.note != null) ...[
                      const SizedBox(height: 10),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Padding(
                            padding: EdgeInsets.only(top: 1),
                            child: Icon(
                              Icons.lightbulb_rounded,
                              size: 18,
                              color: AppColors.accent,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: EmphasisText(
                              example.note!,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: AppColors.accentInk,
                                height: 1.45,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              Positioned(
                left: 0,
                top: 0,
                bottom: 0,
                width: 5,
                child: ColoredBox(color: style.color),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Takeaways extends StatelessWidget {
  const _Takeaways({required this.items, this.words = const {}});

  final List<String> items;
  final Set<String> words;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (accent, soft) = Accents.lilac;
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: AppCard(
        color: soft,
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                IconBubble(
                  icon: Icons.key_rounded,
                  color: Colors.white,
                  background: accent,
                  size: 38,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Key takeaways',
                    style: theme.textTheme.titleLarge
                        ?.copyWith(color: AppColors.ink),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            for (var i = 0; i < items.length; i++)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 24,
                      height: 24,
                      alignment: Alignment.center,
                      decoration:
                          BoxDecoration(color: accent, shape: BoxShape.circle),
                      child: Text(
                        '${i + 1}',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: EmphasisText(
                        items[i],
                        words: words,
                        label: true,
                        inExamples: false,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: AppColors.ink,
                          height: 1.45,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({
    required this.done,
    required this.next,
    required this.onLearned,
  });

  final bool done;
  final Lesson? next;
  final VoidCallback onLearned;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final Widget content;
    if (!done) {
      content = SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          onPressed: onLearned,
          icon: const Icon(Icons.check_rounded),
          label: const Text(
            'Mark as learned (+${ProgressStore.xpLesson} XP)',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      );
    } else {
      content = Row(
        children: [
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 8),
              decoration: BoxDecoration(
                color: AppColors.successSoft,
                borderRadius: BorderRadius.circular(30),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.check_circle_rounded,
                    color: AppColors.success,
                    size: 20,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      'Learned',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: AppColors.success,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (next != null) ...[
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton.icon(
                onPressed: () => Navigator.of(context).pushReplacement(
                  MaterialPageRoute(
                    builder: (_) => LessonScreen(lesson: next!),
                  ),
                ),
                icon: const Icon(Icons.arrow_forward_rounded),
                label: const Text(
                  'Next lesson',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
        ],
      );
    }
    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(
          top: BorderSide(color: theme.colorScheme.outlineVariant),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 860),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 10),
              child: content,
            ),
          ),
        ),
      ),
    );
  }
}
