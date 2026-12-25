import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../data/word_links.dart';
import '../screens/dictionary_screen.dart';
import '../theme.dart';

/// Text inside a [LinkedText] that is not linked, such as a label.
class PlainSpan extends TextSpan {
  const PlainSpan({super.text, super.style});
}

/// Text that is one link when it has an entry as a whole ("natural
/// selection"); otherwise its words are linked one by one.
class PhraseSpan extends TextSpan {
  const PhraseSpan({
    required String super.text,
    super.style,
    this.lookup,
    this.onMissing,
  });

  /// What to look up when it differs from the text ("held up" → hold up).
  final String? lookup;

  /// Called on a tap when the phrase has no entry; without it the words are
  /// linked one by one.
  final VoidCallback? onMissing;
}

/// Text in which every word that has an entry can be tapped to open it. The
/// words look like the rest of the text; the one under the mouse or finger
/// is highlighted. Words of the entry being read ([current]) are not linked.
class LinkedText extends StatefulWidget {
  const LinkedText(
    this.spans, {
    super.key,
    this.style,
    this.current,
    this.selectable = false,
  });

  final List<InlineSpan> spans;
  final TextStyle? style;
  final String? current;
  final bool selectable;

  @override
  State<LinkedText> createState() => _LinkedTextState();
}

class _LinkedTextState extends State<LinkedText> {
  /// One recognizer per link, kept between builds so that a rebuild (the
  /// highlight) does not break off a tap.
  final _recognizers = <TapGestureRecognizer>[];
  final _actions = <VoidCallback>[];
  int? _active;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    WordLinks.ensureLoaded(AppScope.of(context).content);
  }

  @override
  void dispose() {
    for (final r in _recognizers) {
      r.dispose();
    }
    super.dispose();
  }

  void _highlight(int? index) {
    if (mounted && _active != index) setState(() => _active = index);
  }

  void _leave(int index) {
    if (_active == index) _highlight(null);
  }

  TextSpan _link(String text, VoidCallback action) {
    final i = _actions.length;
    _actions.add(action);
    if (_recognizers.length <= i) {
      _recognizers.add(TapGestureRecognizer()
        ..onTapDown = ((_) => _highlight(i))
        ..onTapCancel = (() => _leave(i))
        ..onTap = () {
          _leave(i);
          _actions[i]();
        });
    }
    return TextSpan(
      text: text,
      recognizer: _recognizers[i],
      mouseCursor: SystemMouseCursors.click,
      onEnter: (_) => _highlight(i),
      onExit: (_) => _leave(i),
      style: _active == i
          ? TextStyle(
              backgroundColor: AppColors.accent.withValues(alpha: 0.20))
          : null,
    );
  }

  bool _isCurrent(String entry) =>
      entry.toLowerCase() == widget.current?.toLowerCase();

  InlineSpan _linked(InlineSpan span, WordLinks links) {
    if (span is! TextSpan || span is PlainSpan || span.recognizer != null) {
      return span;
    }
    final text = span.text;
    final whole = span is PhraseSpan && text != null
        ? links.entryFor(span.lookup ?? text)
        : null;
    final missing = span is PhraseSpan ? span.onMissing : null;
    return TextSpan(
      style: span.style,
      children: [
        if (text != null)
          if (whole != null && !_isCurrent(whole))
            _link(text, () => openEntry(context, whole))
          else if (whole == null && missing != null)
            _link(text, missing)
          else
            for (final p in links.split(text))
              if (p.entry case final e? when !_isCurrent(e))
                _link(p.text, () => openEntry(context, e))
              else
                TextSpan(text: p.text),
        for (final c in span.children ?? const <InlineSpan>[])
          _linked(c, links),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: WordLinks.ready,
        builder: (context, links, _) {
          _actions.clear();
          final span = TextSpan(
            style: widget.style,
            children: links == null
                ? widget.spans
                : [for (final s in widget.spans) _linked(s, links)],
          );
          return widget.selectable
              ? SelectableText.rich(span)
              : Text.rich(span);
        },
      );
}
