import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../data/cefr_levels.dart';
import '../data/model_answers.dart';
import '../data/progress_store.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/dictionary_look.dart';
import '../widgets/level_badge.dart';
import '../widgets/linked_text.dart';
import '../widgets/speak_button.dart';
import '../zoom.dart';

/// The library of Band 9 model answers: 100 for Task 1, 100 for Task 2.
class ModelAnswersScreen extends StatefulWidget {
  const ModelAnswersScreen({super.key, this.task = 1});

  final int task;

  @override
  State<ModelAnswersScreen> createState() => _ModelAnswersScreenState();
}

class _ModelAnswersScreenState extends State<ModelAnswersScreen> {
  late int _task = widget.task;
  String? _group;
  String _query = '';
  bool _unreadOnly = false;

  void _open(ModelAnswerBook book, ModelAnswer a) =>
      Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => ModelAnswerScreen(book: book, answer: a)));

  @override
  Widget build(BuildContext context) {
    final progress = AppScope.of(context).progress;
    final theme = Theme.of(context);
    return FutureBuilder(
      key: ValueKey(_task),
      future: ModelAnswerBook.load(_task),
      builder: (context, snap) => ListenableBuilder(
        listenable: progress,
        builder: (context, _) {
          final book = snap.data;
          final all = book?.answers ?? const <ModelAnswer>[];
          final read = all.where((a) => progress.lessonDone(a.progressId)).length;
          final next = all
              .where((a) => !progress.lessonDone(a.progressId))
              .firstOrNull;
          final shown = [
            for (final a in all)
              if ((_group == null || a.group == _group) &&
                  a.matches(_query) &&
                  !(_unreadOnly && progress.lessonDone(a.progressId)))
                a,
          ];
          return SectionPage(
            title: 'Model answers',
            children: [
              SegmentedButton<int>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: 1, label: Text('Task 1')),
                  ButtonSegment(value: 2, label: Text('Task 2')),
                ],
                selected: {_task},
                onSelectionChanged: (s) => setState(() {
                  _task = s.first;
                  _group = null;
                }),
              ),
              const SizedBox(height: 10),
              if (snap.hasError)
                const Text('The model answers could not be opened.')
              else if (book == null)
                const Padding(
                  padding: EdgeInsets.all(40),
                  child: Center(child: CircularProgressIndicator()),
                )
              else ...[
                AppCard(
                  gradient: AppColors.heroGradient,
                  onTap: next == null ? null : () => _open(book, next),
                  child: Row(children: [
                    const IconBubble(
                      icon: Icons.auto_stories_rounded,
                      background: Colors.white,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                              next == null
                                  ? 'You have read them all'
                                  : 'Read next: ${next.title}',
                              style: theme.textTheme.titleMedium
                                  ?.copyWith(color: AppColors.ink)),
                          Text('$read / ${all.length} read · Band 9 · tap any '
                              'word to look it up',
                              style: theme.textTheme.bodySmall
                                  ?.copyWith(color: AppColors.inkSoft)),
                        ],
                      ),
                    ),
                    if (next != null)
                      const Icon(Icons.arrow_forward_rounded,
                          color: AppColors.ink),
                  ]),
                ),
                _AnswerCard(
                  icon: Icons.lightbulb_outline_rounded,
                  accent: Accents.lilac,
                  title: 'Task $_task advice',
                  subtitle: 'Marking criteria, structure, useful language and '
                      'common mistakes',
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => AdviceScreen(task: _task, book: book))),
                ),
                const SizedBox(height: 6),
                TextField(
                  onChanged: (v) => setState(() => _query = v),
                  decoration: const InputDecoration(
                    hintText: 'Search a topic or a key word',
                    prefixIcon: Icon(Icons.search_rounded),
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    FilterChip(
                      label: const Text('Not read yet'),
                      selected: _unreadOnly,
                      onSelected: (v) => setState(() => _unreadOnly = v),
                    ),
                    for (final g in book.groups)
                      ChoiceChip(
                        showCheckmark: false,
                        label: Text(
                            '$g · ${all.where((a) => a.group == g).length}'),
                        selected: _group == g,
                        onSelected: (v) =>
                            setState(() => _group = v ? g : null),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                if (shown.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(20),
                    child: Text('Nothing matches this search.'),
                  ),
                for (final a in shown)
                  _AnswerCard(
                    icon: progress.lessonDone(a.progressId)
                        ? Icons.check_rounded
                        : _iconFor(a),
                    accent: progress.lessonDone(a.progressId)
                        ? Accents.green
                        : Accents.orange,
                    title: '${a.number}. ${a.title}',
                    subtitle: '${a.type} · ${a.wordCount} words',
                    onTap: () => _open(book, a),
                  ),
              ],
            ],
          );
        },
      ),
    );
  }

  static IconData _iconFor(ModelAnswer a) => switch (a.group) {
        'Line graph' => Icons.show_chart_rounded,
        'Bar chart' => Icons.bar_chart_rounded,
        'Pie charts' => Icons.pie_chart_outline_rounded,
        'Table' => Icons.table_chart_outlined,
        'Mixed charts' => Icons.dashboard_outlined,
        'Process' => Icons.account_tree_outlined,
        'Maps' => Icons.map_outlined,
        _ => Icons.article_outlined,
      };
}

class _AnswerCard extends StatelessWidget {
  const _AnswerCard({
    required this.icon,
    required this.accent,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final (Color, Color) accent;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Row(children: [
        IconBubble(icon: icon, color: accent.$1, background: accent.$2),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: theme.textTheme.titleMedium),
              const SizedBox(height: 2),
              Text(subtitle,
                  style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant)),
            ],
          ),
        ),
      ]),
    );
  }
}

/// Splits "a **bold** b" into plain and bold parts.
Iterable<({String text, bool bold})> _marked(String s) sync* {
  final parts = s.split('**');
  for (var i = 0; i < parts.length; i++) {
    if (parts[i].isNotEmpty) yield (text: parts[i], bold: i.isOdd);
  }
}

const _bold = TextStyle(fontWeight: FontWeight.w700);

/// Text with bold parts in which every word can be tapped.
class _Prose extends StatelessWidget {
  const _Prose(this.text, {this.style});

  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => LinkedText([
        for (final p in _marked(text))
          TextSpan(text: p.text, style: p.bold ? _bold : null),
      ], style: style ?? Theme.of(context).textTheme.bodyLarge);
}

/// The frame of the reading pages: the look of a word's page, with a line
/// width that is comfortable to read.
class _ReadingPage extends StatelessWidget {
  const _ReadingPage({required this.title, required this.children, this.bottom});

  final String title;
  final List<Widget> children;
  final Widget? bottom;

  @override
  Widget build(BuildContext context) => Theme(
        data: DictLook.theme(Theme.of(context)),
        child: Scaffold(
          appBar: AppBar(
            title: Text(title, style: const TextStyle(fontSize: 17)),
            actions: const [ZoomButton(), SizedBox(width: 8)],
          ),
          bottomNavigationBar: bottom,
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 820),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 18, 18, 32),
                children: children,
              ),
            ),
          ),
        ),
      );
}

/// One model answer: the task with its chart, the answer and its key words.
class ModelAnswerScreen extends StatelessWidget {
  const ModelAnswerScreen({super.key, required this.book, required this.answer});

  final ModelAnswerBook book;
  final ModelAnswer answer;

  @override
  Widget build(BuildContext context) {
    final progress = AppScope.of(context).progress;
    final a = answer;
    final i = book.answers.indexOf(a);
    final next = i + 1 < book.answers.length ? book.answers[i + 1] : null;
    return _ReadingPage(
      title: 'Task ${a.id[1]} · ${a.number} of ${book.answers.length}',
      bottom: _ReadBar(book: book, answer: a, next: next, progress: progress),
      children: [
        Builder(builder: (context) {
          final t = Theme.of(context).textTheme;
          var key = 0; // the bold parts are the key words, in order
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(a.title,
                  style: t.headlineSmall?.copyWith(
                      color: DictLook.headword,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0)),
              const SizedBox(height: 4),
              Text('${a.type} · ${a.wordCount} words',
                  style: t.bodyMedium?.copyWith(
                      color: DictLook.muted, fontStyle: FontStyle.italic)),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                    border: Border.all(color: AppColors.line),
                    borderRadius: BorderRadius.circular(8)),
                child: _Prose(a.task, style: t.bodyMedium),
              ),
              for (final f in a.figures) ...[
                const SizedBox(height: 14),
                _FigureView(figure: f, label: a.title),
              ],
              DictSection(
                title: 'Model answer (Band 9)',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final p in a.paragraphs)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: LinkedText([
                          for (final part in _marked(p))
                            if (part.bold)
                              _keySpan(context, part.text, a.words[key++])
                            else
                              TextSpan(text: part.text),
                        ], style: t.bodyLarge?.copyWith(height: 1.6)),
                      ),
                  ],
                ),
              ),
              DictSection(
                title: 'Vocabulary',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var n = 0; n < a.words.length; n++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: _KeyWordView(a.words[n], number: n + 1),
                      ),
                  ],
                ),
              ),
            ],
          );
        }),
      ],
    );
  }

  /// A key word opens its own entry; a phrase that has none is explained in
  /// a small sheet.
  static PhraseSpan _keySpan(BuildContext context, String text, KeyWord w) =>
      PhraseSpan(
        text: text,
        style: _bold,
        lookup: w.word,
        onMissing: () => showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          showDragHandle: true,
          backgroundColor: Colors.white,
          builder: (sheet) => Theme(
            data: Theme.of(context),
            child: SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                child: _KeyWordView(w, inSheet: true),
              ),
            ),
          ),
        ),
      );
}

/// A key word with its level, meaning, synonyms and collocations.
class _KeyWordView extends StatelessWidget {
  const _KeyWordView(this.word, {this.number, this.inSheet = false});

  final KeyWord word;
  final int? number;
  final bool inSheet;

  Widget _badge() {
    if (!word.estimated) return LevelBadge(word.level);
    if (word.rareSense) return LevelBadge(word.level, estimated: true);
    final own = CefrLevels.instance?.ofWord(word.word);
    return own != null && CefrLevels.listed(own.source)
        ? LevelBadge.info(own)
        : LevelBadge(word.level, estimated: true);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final label = t.labelMedium?.copyWith(
        color: DictLook.muted, letterSpacing: 0.6, fontWeight: FontWeight.w400);
    Widget list(String title, List<String> items, TextStyle? style) => Padding(
          padding: const EdgeInsets.only(top: 3),
          child: LinkedText([
            PlainSpan(text: '$title  ', style: label),
            for (var i = 0; i < items.length; i++) ...[
              if (i > 0) const PlainSpan(text: ', '),
              PhraseSpan(text: items[i], style: style),
            ],
          ], style: t.bodyMedium),
        );
    Widget example(String text) => Padding(
          padding: const EdgeInsets.only(left: 4, top: 3),
          child: LinkedText([
            PlainSpan(text: '•  ', style: TextStyle(color: DictLook.muted)),
            TextSpan(
                text: text, style: const TextStyle(fontStyle: FontStyle.italic)),
            WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: SpeakButton(text, size: 17, plain: true),
            ),
          ], style: t.bodyMedium),
        );
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LinkedText([
          PhraseSpan(
              text: word.word,
              style: _bold.copyWith(color: DictLook.headword, fontSize: 19)),
          const PlainSpan(text: '  '),
          PlainSpan(
              text: word.pos, style: const TextStyle(fontStyle: FontStyle.italic)),
          const PlainSpan(text: '  '),
          WidgetSpan(
              alignment: PlaceholderAlignment.middle, child: _badge()),
        ], style: t.bodyMedium),
        const SizedBox(height: 2),
        LinkedText([TextSpan(text: word.meaning)], style: t.bodyLarge),
        for (final e in word.examples) example(e),
        if (word.synonyms.isNotEmpty)
          list('SYNONYMS', word.synonyms,
              _bold.copyWith(color: DictLook.link, fontWeight: FontWeight.w600)),
        if (word.collocations.isNotEmpty)
          list('COLLOCATIONS', word.collocations,
              const TextStyle(fontStyle: FontStyle.italic)),
        for (final o in word.others) ...[
          const SizedBox(height: 6),
          LinkedText([
            PlainSpan(text: 'ALSO  ', style: label),
            PlainSpan(
                text: '${o.pos}  ',
                style: const TextStyle(fontStyle: FontStyle.italic)),
            TextSpan(text: o.meaning),
          ], style: t.bodyMedium),
          example(o.example),
        ],
      ],
    );
    if (number == null) return body;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
            width: 28, child: Text('$number', style: t.bodyLarge?.merge(_bold))),
        Expanded(child: body),
      ],
    );
  }
}

/// A chart picture (tap to enlarge) or a table of figures.
class _FigureView extends StatelessWidget {
  const _FigureView({required this.figure, required this.label});

  final Figure figure;
  final String label;

  @override
  Widget build(BuildContext context) {
    final f = figure;
    final t = Theme.of(context).textTheme;
    if (f.image case final image?) {
      final asset = 'assets/model_answers/$image';
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: AspectRatio(
            aspectRatio: f.width / f.height,
            child: Semantics(
              button: true,
              label: 'Chart: $label. Tap to enlarge',
              child: InkWell(
                onTap: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => _ChartScreen(asset: asset, label: label))),
                child: Image.asset(asset,
                    fit: BoxFit.contain, filterQuality: FilterQuality.medium),
              ),
            ),
          ),
        ),
      );
    }
    if (f.table.isEmpty) return Text(f.caption ?? '', style: t.titleMedium);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (f.caption != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(f.caption!, style: t.bodyLarge?.merge(_bold)),
          ),
        _Grid(f.table, wrap: f.table.first.length <= 3),
      ],
    );
  }
}

/// A table. With [wrap] it fits the page and long cells wrap; otherwise the
/// columns are as wide as their content and it scrolls sideways.
class _Grid extends StatelessWidget {
  const _Grid(this.rows, {this.wrap = false});

  final List<List<String>> rows;
  final bool wrap;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context)
        .textTheme
        .bodyMedium
        ?.copyWith(fontSize: 15.5, height: 1.3);
    final table = Table(
      defaultColumnWidth:
          wrap ? const FlexColumnWidth() : const MaxColumnWidth(
              FixedColumnWidth(70), IntrinsicColumnWidth()),
      border: TableBorder.all(color: AppColors.line),
      children: [
        for (var r = 0; r < rows.length; r++)
          TableRow(
            decoration: BoxDecoration(color: r == 0 ? DictLook.bar : null),
            children: [
              for (final c in rows[r])
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: wrap || r > 0
                      ? _Prose(c, style: r == 0 ? style?.merge(_bold) : style)
                      : ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 120),
                          child: _Prose(c, style: style?.merge(_bold)),
                        ),
                ),
            ],
          ),
      ],
    );
    return wrap
        ? table
        : SingleChildScrollView(scrollDirection: Axis.horizontal, child: table);
  }
}

/// A chart on its own, for pinching and dragging.
class _ChartScreen extends StatelessWidget {
  const _ChartScreen({required this.asset, required this.label});

  final String asset;
  final String label;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(title: Text(label, style: const TextStyle(fontSize: 17))),
        body: InteractiveViewer(
          maxScale: 6,
          child: Center(
              child: Image.asset(asset, filterQuality: FilterQuality.medium)),
        ),
      );
}

/// "Mark as read" and the way to the next answer.
class _ReadBar extends StatelessWidget {
  const _ReadBar({
    required this.book,
    required this.answer,
    required this.next,
    required this.progress,
  });

  final ModelAnswerBook book;
  final ModelAnswer answer;
  final ModelAnswer? next;
  final ProgressStore progress;

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.white,
        elevation: 8,
        child: SafeArea(
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 820),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                child: ListenableBuilder(
                  listenable: progress,
                  builder: (context, _) {
                    final done = progress.lessonDone(answer.progressId);
                    return Row(children: [
                      Expanded(
                        child: done
                            ? OutlinedButton.icon(
                                onPressed: null,
                                icon: const Icon(Icons.check_rounded),
                                label: const Text('Read'),
                              )
                            : FilledButton.icon(
                                onPressed: () => progress
                                    .markLessonDone(answer.progressId),
                                icon: const Icon(Icons.check_rounded),
                                label: const Text('Mark as read'),
                              ),
                      ),
                      if (next case final n?) ...[
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => Navigator.of(context)
                                .pushReplacement(MaterialPageRoute(
                                    builder: (_) => ModelAnswerScreen(
                                        book: book, answer: n))),
                            icon: const Icon(Icons.arrow_forward_rounded),
                            label: const Text('Next'),
                          ),
                        ),
                      ],
                    ]);
                  },
                ),
              ),
            ),
          ),
        ),
      );
}

/// Advice for one task: criteria, structure, useful language, mistakes.
class AdviceScreen extends StatelessWidget {
  const AdviceScreen({super.key, required this.task, required this.book});

  final int task;
  final ModelAnswerBook book;

  @override
  Widget build(BuildContext context) => _ReadingPage(
        title: 'Task $task advice',
        children: [
          for (final s in book.advice)
            DictSection(
              title: s.title,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final b in s.blocks)
                    if (b.bullet case final x?)
                      DictBullet(child: _Prose(x))
                    else
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: b.table.isEmpty
                            ? _Prose(b.text ?? '')
                            : _Grid(b.table, wrap: true),
                      ),
                ],
              ),
            ),
        ],
      );
}
