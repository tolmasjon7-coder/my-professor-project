import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../data/mistake_reasons.dart';
import '../data/progress_store.dart';
import '../data/test_session.dart';
import '../models/content.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/fx.dart';
import '../zoom.dart';
import 'vocabulary_screen.dart';

/// One IELTS Academic passage with its question groups, a 20-minute timer,
/// a question navigator, vocabulary help in the passage, automatic marking,
/// explanations and evidence highlighted in the passage.
class ReadingPracticeScreen extends StatefulWidget {
  const ReadingPracticeScreen({
    super.key,
    required this.passage,
    this.session,
    this.part = 0,
  });

  final Passage passage;

  /// Set when the passage is part [part] of a full test: the test's shared
  /// 60-minute timer is used, answers are kept in the session and marking
  /// happens only when the whole test is submitted.
  final TestSession? session;
  final int part;

  @override
  State<ReadingPracticeScreen> createState() => _ReadingPracticeScreenState();
}

/// A vocabulary word found in a paragraph.
class _VocabMatch {
  _VocabMatch(this.start, this.end, this.word, this.recognizer);

  final int start;
  final int end;
  final Word word;
  final TapGestureRecognizer recognizer;
}

enum _Opt { idle, selected, correct, wrong, muted }

class _ReadingPracticeScreenState extends State<ReadingPracticeScreen>
    with SingleTickerProviderStateMixin {
  static const timeLimit = Duration(minutes: 20);
  static const _wideBreakpoint = 900.0;

  late final Map<int, String> _answers =
      widget.session?.answers[widget.part] ?? {};
  final Map<int, TextEditingController> _gapControllers = {};
  late bool _checked = widget.session?.submitted ?? false;
  int _round = 0;
  late final Stopwatch _stopwatch =
      widget.session?.stopwatch ?? (Stopwatch()..start());

  TestSession? get _session => widget.session;
  bool get _inTest => _session != null;
  int get _offset => _session?.offsetOf(widget.part) ?? 0;
  Duration get _limit => _inTest ? ReadingTest.timeLimit : timeLimit;
  Timer? _ticker;

  late final TabController _tabs = TabController(length: 2, vsync: this);
  final _questionsScroll = ScrollController();
  late final List<GlobalKey> _questionKeys =
      List.generate(_questions.length, (_) => GlobalKey());
  late final List<GlobalKey> _paragraphKeys =
      List.generate(p.paragraphs.length, (_) => GlobalKey());

  List<List<_VocabMatch>>? _vocab;

  Passage get p => widget.passage;
  late final List<ReadingQuestion> _questions = p.questions;

  @override
  void initState() {
    super.initState();
    _session?.start();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _checked) return;
      final s = _session;
      if (s != null && s.timeUp) {
        s.submit();
        Navigator.of(context).pop();
        return;
      }
      setState(() {});
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _vocab ??= _findVocabulary(AppScope.of(context).content.allWords);
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _tabs.dispose();
    _questionsScroll.dispose();
    for (final c in _gapControllers.values) {
      c.dispose();
    }
    for (final list in _vocab ?? const <List<_VocabMatch>>[]) {
      for (final m in list) {
        m.recognizer.dispose();
      }
    }
    super.dispose();
  }

  // ---- Vocabulary in context ------------------------------------------------

  /// Regular expression matching a vocabulary entry and simple inflections.
  static RegExp _pattern(String entry) {
    final parts = entry.toLowerCase().split(RegExp(r'\s+'));
    final last = parts.removeLast();
    final alts = <String>{'${RegExp.escape(last)}(?:s|es|ed|d|ing)?'};
    if (last.length > 3 && last.endsWith('e')) {
      alts.add('${RegExp.escape(last.substring(0, last.length - 1))}(?:ing|ed)');
    }
    if (last.length > 3 && last.endsWith('y')) {
      alts.add('${RegExp.escape(last.substring(0, last.length - 1))}(?:ies|ied)');
    }
    final lastPattern = '(?:${alts.join('|')})';
    final prefix = parts.map(RegExp.escape).join(r'\s+');
    final body = prefix.isEmpty ? lastPattern : '$prefix\\s+$lastPattern';
    return RegExp('(?<![A-Za-z])$body(?![A-Za-z])', caseSensitive: false);
  }

  List<List<_VocabMatch>> _findVocabulary(List<Word> words) {
    final unique = <String, Word>{};
    for (final w in words) {
      if (w.word.length >= 4) unique.putIfAbsent(w.word.toLowerCase(), () => w);
    }
    final sorted = unique.values.toList()
      ..sort((a, b) => b.word.length.compareTo(a.word.length));
    final patterns = [for (final w in sorted) (w, _pattern(w.word))];

    return [
      for (final text in p.paragraphs)
        () {
          final found = <_VocabMatch>[];
          for (final (w, re) in patterns) {
            for (final m in re.allMatches(text)) {
              final overlaps =
                  found.any((f) => m.start < f.end && f.start < m.end);
              if (overlaps) continue;
              found.add(_VocabMatch(m.start, m.end, w,
                  TapGestureRecognizer()..onTap = () => _showWord(w)));
            }
          }
          found.sort((a, b) => a.start.compareTo(b.start));
          return found;
        }(),
    ];
  }

  void _showWord(Word w) {
    final progress = AppScope.of(context).progress;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      constraints: const BoxConstraints(maxWidth: 600),
      builder: (sheet) {
        final theme = Theme.of(sheet);
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(22, 0, 22, 22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Wrap(
                        spacing: 10,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(w.word, style: theme.textTheme.headlineSmall),
                          Tag(w.pos,
                              color: AppColors.accentInk,
                              background: AppColors.accentSoft),
                        ],
                      ),
                    ),
                    ListenableBuilder(
                      listenable: progress,
                      builder: (context, _) {
                        final starred = progress.isStarred(w);
                        return IconButton(
                          tooltip: starred ? 'Remove star' : 'Star this word',
                          onPressed: () => progress.toggleStar(w),
                          icon: Icon(
                            starred
                                ? Icons.star_rounded
                                : Icons.star_outline_rounded,
                            color: starred ? AppColors.accent : null,
                          ),
                        );
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(w.definition, style: theme.textTheme.bodyLarge),
                if (w.collocations.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Text('Collocations',
                      style: theme.textTheme.labelLarge?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final c in w.collocations.take(3))
                        Tag(c,
                            color: AppColors.inkSoft,
                            background: AppColors.cool),
                    ],
                  ),
                ],
                const SizedBox(height: 14),
                _QuoteBlock(text: w.example),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () {
                      Navigator.of(sheet).pop();
                      Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => WordDetailScreen(word: w)));
                    },
                    icon: const Icon(Icons.menu_book_rounded),
                    label: const Text('Open full entry'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ---- Answers and marking --------------------------------------------------

  bool _isAnswered(int i) => (_answers[i]?.trim().isNotEmpty) ?? false;

  int get _answeredCount =>
      [for (var i = 0; i < _questions.length; i++) if (_isAnswered(i)) 1]
          .length;

  int get _score => [
        for (var i = 0; i < _questions.length; i++)
          if (_questions[i].isCorrect(_answers[i])) 1
      ].length;

  int get _xpEarned =>
      _score * ProgressStore.xpReadingCorrect + ProgressStore.xpPassageBonus;

  bool get _wide => MediaQuery.sizeOf(context).width > _wideBreakpoint;

  Future<void> _requestCheck() async {
    final missing = _questions.length - _answeredCount;
    if (missing > 0) {
      final go = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: const Text('Check your answers?'),
          content: Text(
              'You have $missing unanswered question${missing == 1 ? '' : 's'}. '
              'Check anyway?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialog).pop(false),
              child: const Text('Keep working'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialog).pop(true),
              child: const Text('Check anyway'),
            ),
          ],
        ),
      );
      if (go != true || !mounted) return;
    }
    await _check();
  }

  Future<void> _check() async {
    _stopwatch.stop();
    setState(() => _checked = true);
    if (_questionsScroll.hasClients) {
      unawaited(_questionsScroll.animateTo(0,
          duration: const Duration(milliseconds: 400), curve: Curves.easeOut));
    }
    await AppScope.of(context)
        .progress
        .saveReadingScore(p.id, _score, _questions.length);
  }

  void _reset() {
    setState(() {
      _answers.clear();
      for (final c in _gapControllers.values) {
        c.clear();
      }
      _checked = false;
      _round++;
      _stopwatch
        ..reset()
        ..start();
    });
    if (_questionsScroll.hasClients) _questionsScroll.jumpTo(0);
  }

  // ---- Navigation -----------------------------------------------------------

  Future<void> _reveal(GlobalKey key, {required int tab}) async {
    if (!_wide && _tabs.index != tab) {
      _tabs.animateTo(tab);
      await Future<void>.delayed(const Duration(milliseconds: 380));
    }
    final ctx = key.currentContext;
    if (ctx != null && ctx.mounted) {
      await Scrollable.ensureVisible(ctx,
          alignment: 0.08,
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOutCubic);
    }
  }

  int? _paragraphOf(String evidence) {
    final e = evidence.trim().toLowerCase();
    if (e.length < 4) return null;
    for (var i = 0; i < p.paragraphs.length; i++) {
      if (p.paragraphs[i].toLowerCase().contains(e)) return i;
    }
    return null;
  }

  // ---- Build ----------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final elapsed = _stopwatch.elapsed;
    final remaining = _limit - elapsed;
    final over = remaining.isNegative;
    final timeBar = LinearProgressIndicator(
      value: (elapsed.inMilliseconds / _limit.inMilliseconds).clamp(0.0, 1.0),
      minHeight: 3,
      borderRadius: BorderRadius.zero,
      color: over ? theme.colorScheme.error : AppColors.accent,
      backgroundColor: theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
    );
    final actions = [
      _TimerPill(
        text: _checked
            ? formatDuration(elapsed)
            : over
                ? '+${formatDuration(-remaining)}'
                : formatDuration(remaining),
        over: over && !_checked,
        done: _checked,
      ),
      const SizedBox(width: 6),
      const ZoomButton(),
      const SizedBox(width: 8),
    ];
    final title = Text(
        _inTest
            ? 'Passage ${widget.part + 1} of ${_session!.test.passages.length}'
            : p.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis);

    if (_wide) {
      return Scaffold(
        appBar: AppBar(
          title: title,
          actions: actions,
          bottom: PreferredSize(
              preferredSize: const Size.fromHeight(3), child: timeBar),
        ),
        body: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ColoredBox(
                color: theme.colorScheme.surface,
                child: _passageView(context),
              ),
            ),
            VerticalDivider(width: 1, color: theme.colorScheme.outlineVariant),
            Expanded(child: _questionsView(context)),
          ],
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: title,
        actions: actions,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(kTextTabBarHeight + 3),
          child: Column(
            children: [
              TabBar(
                controller: _tabs,
                indicatorSize: TabBarIndicatorSize.label,
                dividerColor: Colors.transparent,
                labelStyle: theme.textTheme.titleSmall,
                tabs: const [Tab(text: 'Passage'), Tab(text: 'Questions')],
              ),
              timeBar,
            ],
          ),
        ),
      ),
      body: TabBarView(
        controller: _tabs,
        children: [
          ColoredBox(
            color: theme.colorScheme.surface,
            child: _passageView(context),
          ),
          _questionsView(context),
        ],
      ),
    );
  }

  // ---- Passage pane -----------------------------------------------------------

  List<(int, int)> _evidenceRanges(String text) {
    if (!_checked) return const [];
    final lower = text.toLowerCase();
    final ranges = <(int, int)>[];
    for (final q in _questions) {
      final e = q.evidence.trim().toLowerCase();
      if (e.length < 4) continue;
      final i = lower.indexOf(e);
      if (i >= 0) ranges.add((i, i + e.length));
    }
    ranges.sort((a, b) => a.$1.compareTo(b.$1));
    final merged = <(int, int)>[];
    for (final r in ranges) {
      if (merged.isNotEmpty && r.$1 <= merged.last.$2) {
        final last = merged.removeLast();
        merged.add((last.$1, r.$2 > last.$2 ? r.$2 : last.$2));
      } else {
        merged.add(r);
      }
    }
    return merged;
  }

  List<InlineSpan> _paragraphSpans(int index) {
    final text = p.paragraphs[index];
    final evidence = _evidenceRanges(text);
    final vocab = _vocab?[index] ?? const <_VocabMatch>[];
    final cuts = <int>{0, text.length};
    for (final (s, e) in evidence) {
      cuts..add(s)..add(e);
    }
    for (final m in vocab) {
      cuts..add(m.start)..add(m.end);
    }
    final points = cuts.toList()..sort();
    const mark = Color(0xFFFFD2B3);
    final spans = <InlineSpan>[];
    for (var k = 0; k + 1 < points.length; k++) {
      final a = points[k], b = points[k + 1];
      if (a >= b) continue;
      final inEvidence = evidence.any((r) => a >= r.$1 && b <= r.$2);
      _VocabMatch? match;
      if (!inEvidence) {
        for (final m in vocab) {
          if (a >= m.start && b <= m.end) {
            match = m;
            break;
          }
        }
      }
      spans.add(TextSpan(
        text: text.substring(a, b),
        recognizer: match?.recognizer,
        mouseCursor: match != null ? SystemMouseCursors.click : null,
        style: inEvidence
            ? const TextStyle(backgroundColor: mark)
            : match != null
                ? const TextStyle(
                    decoration: TextDecoration.underline,
                    decorationStyle: TextDecorationStyle.dotted,
                    decorationColor: AppColors.accent,
                    decorationThickness: 2,
                  )
                : null,
      ));
    }
    return spans;
  }

  Widget _passageView(BuildContext context) {
    final theme = Theme.of(context);
    final hasVocab = (_vocab ?? const []).any((l) => l.isNotEmpty);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  Tag('Band ${Stage.fromNumber(p.stage).short}',
                      color: AppColors.accentInk,
                      background: AppColors.accentSoft),
                  Tag(p.topic),
                  Tag('${p.wordCount} words'),
                  Tag(plural(_questions.length, 'question')),
                ],
              ),
              const SizedBox(height: 12),
              Text(p.title, style: theme.textTheme.headlineSmall),
              const SizedBox(height: 4),
              Text(p.skill,
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
              const SizedBox(height: 12),
              if (_checked)
                const _HintRow(
                  icon: Icons.format_color_fill_rounded,
                  text: 'Highlighted text is the evidence for the answers.',
                )
              else if (hasVocab)
                const _HintRow(
                  icon: Icons.touch_app_rounded,
                  text: 'Tap an underlined word to see its meaning.',
                ),
              const SizedBox(height: 16),
              SelectionArea(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var i = 0; i < p.paragraphs.length; i++)
                      Padding(
                        key: _paragraphKeys[i],
                        padding: const EdgeInsets.only(bottom: 18),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 28,
                              height: 28,
                              margin: const EdgeInsets.only(right: 12, top: 1),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: AppColors.accentSoft,
                                borderRadius: BorderRadius.circular(9),
                              ),
                              child: Text(
                                String.fromCharCode(65 + i),
                                style: theme.textTheme.labelLarge?.copyWith(
                                    color: AppColors.accent,
                                    fontWeight: FontWeight.w800),
                              ),
                            ),
                            Expanded(
                              child: Text.rich(
                                TextSpan(children: _paragraphSpans(i)),
                                style: theme.textTheme.bodyLarge
                                    ?.copyWith(height: 1.62),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ---- Questions pane ---------------------------------------------------------

  Widget _navigator(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(
            bottom: BorderSide(color: theme.colorScheme.outlineVariant)),
      ),
      padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
      child: Row(
        children: [
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                  _checked
                      ? '$_score/${_questions.length}'
                      : '$_answeredCount/${_questions.length}',
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800)),
              Text(_checked ? 'correct' : 'answered',
                  style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant)),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: SizedBox(
              height: 38,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _questions.length,
                separatorBuilder: (_, _) => const SizedBox(width: 6),
                itemBuilder: (context, i) {
                  final answered = _isAnswered(i);
                  final correct = _questions[i].isCorrect(_answers[i]);
                  final (Color bg, Color border, Color fg) = _checked
                      ? correct
                          ? (AppColors.successSoft, AppColors.success,
                              AppColors.success)
                          : (AppColors.errorSoft, AppColors.error,
                              AppColors.error)
                      : answered
                          ? (AppColors.accentSoft, AppColors.accent,
                              AppColors.accentInk)
                          : (theme.colorScheme.surface,
                              theme.colorScheme.outlineVariant,
                              theme.colorScheme.onSurfaceVariant);
                  return Semantics(
                    button: true,
                    label: 'Go to question ${_offset + i + 1}',
                    excludeSemantics: true,
                    child: InkResponse(
                      onTap: () => _reveal(_questionKeys[i], tab: 1),
                      radius: 22,
                      child: Container(
                        width: 38,
                        height: 38,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: bg,
                          shape: BoxShape.circle,
                          border: Border.all(color: border, width: 1.4),
                        ),
                        child: Text('${_offset + i + 1}',
                            style: theme.textTheme.labelLarge?.copyWith(
                                color: fg, fontWeight: FontWeight.w700)),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _questionsView(BuildContext context) {
    final children = <Widget>[];
    if (_checked && !_inTest) children.addAll(_results(context));

    var number = 0;
    for (final g in p.groups) {
      children.add(_groupCard(context, g, number));
      number += g.questions.length;
    }

    children.add(const SizedBox(height: 10));
    if (_inTest) {
      children.add(_testButtons(context));
    } else if (!_checked) {
      children.add(SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          onPressed: _answeredCount == 0 ? null : _requestCheck,
          icon: const Icon(Icons.fact_check_rounded),
          label: Text('Check answers ($_answeredCount/${_questions.length})'),
        ),
      ));
    } else {
      children.add(Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: _reset,
              icon: const Icon(Icons.restart_alt_rounded),
              label: const Text('Try again'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: FilledButton.icon(
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(Icons.check_rounded),
              label: const Text('Done'),
            ),
          ),
        ],
      ));
    }

    return Column(
      children: [
        _navigator(context),
        Expanded(
          child: SingleChildScrollView(
            controller: _questionsScroll,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: children,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ---- Full test mode ------------------------------------------------------

  Widget _testButtons(BuildContext context) {
    final s = _session!;
    final last = widget.part == s.test.passages.length - 1;
    if (_checked) {
      return FilledButton.icon(
        onPressed: () => Navigator.of(context).pop(),
        icon: const Icon(Icons.arrow_back_rounded),
        label: const Text('Back to test results'),
      );
    }
    void open(int part) => Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) => ReadingPracticeScreen(
              passage: s.test.passages[part],
              session: s,
              part: part,
            ),
          ),
        );
    return Row(
      children: [
        if (widget.part > 0) ...[
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () => open(widget.part - 1),
              icon: const Icon(Icons.arrow_back_rounded),
              label: const Text('Previous'),
            ),
          ),
          const SizedBox(width: 10),
        ],
        Expanded(
          flex: 2,
          child: FilledButton.icon(
            onPressed: last ? _finishTest : () => open(widget.part + 1),
            icon: Icon(last ? Icons.flag_rounded : Icons.arrow_forward_rounded),
            label: Text(last ? 'Finish test' : 'Next: Passage ${widget.part + 2}'),
          ),
        ),
      ],
    );
  }

  Future<void> _finishTest() async {
    final s = _session!;
    final missing = s.total - s.answered;
    final go = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Finish the test?'),
        content: Text(missing > 0
            ? 'You have $missing unanswered question${missing == 1 ? '' : 's'} '
                'in the whole test. You cannot change answers after finishing.'
            : 'You cannot change your answers after finishing.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(false),
            child: const Text('Keep working'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialog).pop(true),
            child: const Text('Finish test'),
          ),
        ],
      ),
    );
    if (go != true || !mounted) return;
    s.submit();
    Navigator.of(context).pop();
  }

  List<Widget> _results(BuildContext context) {
    final theme = Theme.of(context);
    final total = _questions.length;
    final score = _score;
    final pct = total == 0 ? 0.0 : score / total;
    final band = academicReadingBand((score * 40 / total).round());

    // Accuracy per question type.
    final byType = <String, (int, int, GroupType)>{};
    var n = 0;
    for (final g in p.groups) {
      for (final q in g.questions) {
        final prev = byType[g.label] ?? (0, 0, g.type);
        byType[g.label] =
            (prev.$1 + (q.isCorrect(_answers[n]) ? 1 : 0), prev.$2 + 1, g.type);
        n++;
      }
    }
    MapEntry<String, (int, int, GroupType)>? weakest;
    for (final e in byType.entries) {
      final r = e.value.$1 / e.value.$2;
      if (r < 1 &&
          (weakest == null || r < weakest.value.$1 / weakest.value.$2)) {
        weakest = e;
      }
    }

    return [
      ConfettiBurst(
        play: pct >= 0.6,
        child: ResultHeader(
          correct: score,
          total: total,
          title: resultTitle(pct),
          message: 'Estimated band ≈ ${band.toStringAsFixed(1)}\n'
              '(your score scaled to a 40-question test)',
          xp: _xpEarned,
          extra: _InfoPill(
            icon: Icons.timer_outlined,
            text: formatDuration(_stopwatch.elapsed),
          ),
        ),
      ),
      const SizedBox(height: 12),
      AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const IconBubble(
                  icon: Icons.insights_rounded,
                  color: Color(0xFF3E6FD8),
                  background: Color(0xFFE3EBFB),
                  size: 38,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text('By question type',
                      style: theme.textTheme.titleMedium),
                ),
              ],
            ),
            const SizedBox(height: 8),
            for (final e in byType.entries)
              LabeledBar(
                label: e.key,
                done: e.value.$1,
                total: e.value.$2,
                color: e.value.$1 / e.value.$2 >= 0.7
                    ? AppColors.success
                    : AppColors.accent,
              ),
            if (weakest != null) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.lilac,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.lightbulb_rounded,
                        color: Color(0xFF7B61C9), size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Focus next on ${weakest.key}. '
                        '${_typeTip(weakest.value.$3)}',
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
      const SizedBox(height: 6),
    ];
  }

  static String _typeTip(GroupType t) => switch (t) {
        GroupType.tfng =>
          'FALSE means the passage contradicts the statement; NOT GIVEN means '
              'it says nothing about it.',
        GroupType.ynng =>
          'These questions test the writer\'s views – look for opinion words '
              'and hedging.',
        GroupType.mcq =>
          'Eliminate options that are only partly true or reuse passage words '
              'with a changed meaning.',
        GroupType.match =>
          'Match the main idea of each paragraph, not single words.',
        GroupType.gap =>
          'Check the word limit and the word class needed, and copy spelling '
              'exactly.',
      };

  static IconData _typeIcon(GroupType t) => switch (t) {
        GroupType.tfng || GroupType.ynng => Icons.rule_rounded,
        GroupType.mcq => Icons.radio_button_checked_rounded,
        GroupType.match => Icons.compare_arrows_rounded,
        GroupType.gap => Icons.edit_rounded,
      };

  Widget _groupCard(BuildContext context, QuestionGroup g, int start) {
    final theme = Theme.of(context);
    final first = _offset + start + 1;
    final last = _offset + start + g.questions.length;
    return AppCard(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconBubble(icon: _typeIcon(g.type), size: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                        first == last
                            ? 'Question $first'
                            : 'Questions $first–$last',
                        style: theme.textTheme.titleMedium),
                    const SizedBox(height: 4),
                    Tag(g.label),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(g.instructions,
              style: theme.textTheme.bodyMedium?.copyWith(
                  fontStyle: FontStyle.italic,
                  color: theme.colorScheme.onSurfaceVariant)),
          if (g.showsOptionList) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: theme.colorScheme.outlineVariant),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final o in g.options)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Text(o, style: theme.textTheme.bodyMedium),
                    ),
                ],
              ),
            ),
          ],
          for (var k = 0; k < g.questions.length; k++) ...[
            if (k > 0) const Divider(height: 8),
            KeyedSubtree(
              key: _questionKeys[start + k],
              child: _question(context, g, g.questions[k], start + k),
            ),
          ],
        ],
      ),
    );
  }

  _Opt _optState(ReadingQuestion q, String option, String? given) {
    if (!_checked) return option == given ? _Opt.selected : _Opt.idle;
    if (q.isCorrect(option)) return _Opt.correct;
    if (option == given) return _Opt.wrong;
    return _Opt.muted;
  }

  Widget _question(
      BuildContext context, QuestionGroup g, ReadingQuestion q, int i) {
    final theme = Theme.of(context);
    final given = _answers[i];
    final correct = q.isCorrect(given);

    void answer(String? v) {
      if (!_checked && v != null) setState(() => _answers[i] = v);
    }

    final Widget input = switch (g.type) {
      GroupType.tfng || GroupType.ynng => Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final o in q.options)
              _ChoiceTile(
                text: o,
                state: _optState(q, o, given),
                pill: true,
                onTap: () => answer(o),
              ),
          ],
        ),
      GroupType.mcq => Column(
          children: [
            for (var k = 0; k < q.options.length; k++)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _ChoiceTile(
                  text: q.options[k],
                  letter: String.fromCharCode(65 + k),
                  state: _optState(q, q.options[k], given),
                  onTap: () => answer(q.options[k]),
                ),
              ),
          ],
        ),
      GroupType.match => DropdownButtonFormField<String>(
          key: ValueKey('d$i-$_round-$_checked'),
          initialValue: given,
          isExpanded: true,
          borderRadius: BorderRadius.circular(16),
          decoration: InputDecoration(
            isDense: true,
            hintText: 'Choose an answer',
            fillColor: given != null && !_checked
                ? AppColors.accentSoft
                : null,
          ),
          items: [
            for (final o in q.options)
              DropdownMenuItem(
                value: o,
                child: Text(o, maxLines: 2, overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: _checked ? null : answer,
        ),
      GroupType.gap => TextField(
          controller:
              _gapControllers.putIfAbsent(
                  i, () => TextEditingController(text: _answers[i] ?? '')),
          enabled: !_checked,
          autocorrect: false,
          decoration: InputDecoration(
            isDense: true,
            hintText: 'Type your answer',
            prefixIcon: const Icon(Icons.edit_outlined, size: 20),
            suffixIcon: _checked
                ? Icon(correct ? Icons.check_circle : Icons.cancel,
                    color: correct ? AppColors.success : AppColors.error)
                : null,
          ),
          onChanged: (v) => setState(() => _answers[i] = v),
        ),
    };

    final paragraph = _checked ? _paragraphOf(q.evidence) : null;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 28,
                height: 28,
                margin: const EdgeInsets.only(right: 10),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.ink,
                  shape: BoxShape.circle,
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text('${i + 1}',
                      style: theme.textTheme.labelMedium?.copyWith(
                          color: Colors.white, fontWeight: FontWeight.w700)),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Text(q.prompt,
                      style: theme.textTheme.bodyLarge?.copyWith(height: 1.45)),
                ),
              ),
              if (_checked)
                Padding(
                  padding: const EdgeInsets.only(left: 8, top: 2),
                  child: Icon(
                      correct ? Icons.check_circle_rounded : Icons.cancel_rounded,
                      color: correct ? AppColors.success : AppColors.error),
                ),
            ],
          ),
          const SizedBox(height: 12),
          input,
          if (_checked) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: correct ? AppColors.successSoft : AppColors.errorSoft,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                          correct
                              ? Icons.check_circle_rounded
                              : Icons.lightbulb_rounded,
                          size: 20,
                          color: correct ? AppColors.success : AppColors.error),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          correct ? 'Correct' : 'Answer: ${q.answer}',
                          style: theme.textTheme.titleSmall,
                        ),
                      ),
                    ],
                  ),
                  if (q.evidence.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    _QuoteBlock(text: q.evidence),
                  ],
                  const SizedBox(height: 10),
                  EmphasisText(q.explanation, style: theme.textTheme.bodyMedium),
                  if (paragraph != null)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                        ),
                        onPressed: () =>
                            _reveal(_paragraphKeys[paragraph], tab: 0),
                        icon: const Icon(Icons.find_in_page_rounded, size: 18),
                        label: Text(
                            'Show in passage (paragraph '
                            '${String.fromCharCode(65 + paragraph)})'),
                      ),
                    ),
                  if (!correct)
                    _ReasonPicker(
                      questionKey: '${widget.passage.id}#$i',
                      questionType: g.label,
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ---- Small widgets ------------------------------------------------------------

/// Asks the learner why a question was missed, so the Progress page can show
/// where marks are really being lost.
class _ReasonPicker extends StatelessWidget {
  const _ReasonPicker({required this.questionKey, required this.questionType});

  final String questionKey;
  final String questionType;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final progress = AppScope.of(context).progress;
    return ListenableBuilder(
      listenable: progress,
      builder: (context, _) => _build(context, theme, progress),
    );
  }

  Widget _build(BuildContext context, ThemeData theme, ProgressStore progress) {
    final chosen = progress.mistakeReason(questionKey);
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(chosen == null ? 'Why did you miss it?' : 'Why you missed it',
              style: theme.textTheme.labelLarge
                  ?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final r in MistakeReason.values)
                ChoiceChip(
                  label: Text(r.label),
                  selected: chosen == r,
                  showCheckmark: false,
                  selectedColor: AppColors.accentSoft,
                  backgroundColor: theme.colorScheme.surface,
                  labelStyle: theme.textTheme.bodySmall?.copyWith(
                    fontWeight:
                        chosen == r ? FontWeight.w700 : FontWeight.w500,
                    color: chosen == r ? AppColors.ink : null,
                  ),
                  side: BorderSide(
                      color:
                          chosen == r ? AppColors.accent : AppColors.line),
                  onSelected: (_) =>
                      progress.setMistakeReason(questionKey, r, questionType),
                ),
            ],
          ),
          if (chosen != null) ...[
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.tips_and_updates_rounded,
                    size: 18, color: AppColors.accent),
                const SizedBox(width: 6),
                Expanded(
                    child: Text(chosen.advice,
                        style: theme.textTheme.bodySmall
                            ?.copyWith(height: 1.4))),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _TimerPill extends StatelessWidget {
  const _TimerPill({required this.text, required this.over, required this.done});

  final String text;
  final bool over;
  final bool done;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fg = over
        ? AppColors.error
        : done
            ? AppColors.success
            : theme.colorScheme.onSurface;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: over
            ? AppColors.errorSoft
            : done
                ? AppColors.successSoft
                : theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
            color: over || done
                ? Colors.transparent
                : theme.colorScheme.outlineVariant),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(done ? Icons.flag_rounded : Icons.timer_outlined,
              size: 18, color: fg),
          const SizedBox(width: 5),
          Text(text,
              style: theme.textTheme.labelLarge?.copyWith(
                  color: fg,
                  fontFeatures: const [FontFeature.tabularFigures()])),
        ],
      ),
    );
  }
}

class _InfoPill extends StatelessWidget {
  const _InfoPill({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: AppColors.ink),
          const SizedBox(width: 4),
          Text(text,
              style: const TextStyle(
                  fontWeight: FontWeight.w700, color: AppColors.ink)),
        ],
      ),
    );
  }
}

class _HintRow extends StatelessWidget {
  const _HintRow({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: AppColors.accent),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text,
                style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant)),
          ),
        ],
      ),
    );
  }
}

/// Italic quotation with an orange bar on the left.
class _QuoteBlock extends StatelessWidget {
  const _QuoteBlock({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
      decoration: const BoxDecoration(
        border: Border(left: BorderSide(color: AppColors.accent, width: 3)),
      ),
      child: Text('“$text”',
          style: theme.textTheme.bodyMedium
              ?.copyWith(fontStyle: FontStyle.italic, height: 1.45)),
    );
  }
}

/// A selectable answer option: a pill (True/False/Not Given) or a full-width
/// tile with a letter (multiple choice).
class _ChoiceTile extends StatelessWidget {
  const _ChoiceTile({
    required this.text,
    required this.state,
    required this.onTap,
    this.letter,
    this.pill = false,
  });

  final String text;
  final _Opt state;
  final VoidCallback onTap;
  final String? letter;
  final bool pill;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final (Color bg, Color border, Color fg, IconData? icon) = switch (state) {
      _Opt.idle => (scheme.surface, scheme.outlineVariant, scheme.onSurface, null),
      _Opt.selected =>
        (AppColors.accentSoft, AppColors.accent, AppColors.accentInk, null),
      _Opt.correct => (AppColors.successSoft, AppColors.success,
          AppColors.success, Icons.check_circle_rounded),
      _Opt.wrong => (AppColors.errorSoft, AppColors.error, AppColors.error,
          Icons.cancel_rounded),
      _Opt.muted => (scheme.surface, scheme.outlineVariant,
          scheme.onSurfaceVariant, null),
    };
    final radius = BorderRadius.circular(pill ? 24 : 16);
    final label = Text(text,
        style: theme.textTheme.bodyMedium?.copyWith(
            color: fg,
            fontWeight: state == _Opt.idle || state == _Opt.muted
                ? FontWeight.w500
                : FontWeight.w700));
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: radius,
        border: Border.all(
            color: border,
            width: state == _Opt.idle || state == _Opt.muted ? 1.2 : 1.8),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: radius,
          onTap: state == _Opt.idle || state == _Opt.selected ? onTap : null,
          child: Padding(
            padding: pill
                ? const EdgeInsets.symmetric(horizontal: 16, vertical: 10)
                : const EdgeInsets.all(12),
            child: pill
                ? Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (icon != null) ...[
                        Icon(icon, size: 18, color: fg),
                        const SizedBox(width: 6),
                      ],
                      Flexible(child: label),
                    ],
                  )
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (letter != null)
                        Container(
                          width: 26,
                          height: 26,
                          margin: const EdgeInsets.only(right: 10),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: state == _Opt.idle || state == _Opt.muted
                                ? scheme.surfaceContainerLow
                                : border,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(letter!,
                              style: theme.textTheme.labelMedium?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: state == _Opt.idle ||
                                          state == _Opt.muted
                                      ? scheme.onSurfaceVariant
                                      : Colors.white)),
                        ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(top: 3),
                          child: label,
                        ),
                      ),
                      if (icon != null) ...[
                        const SizedBox(width: 8),
                        Icon(icon, size: 20, color: fg),
                      ],
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
