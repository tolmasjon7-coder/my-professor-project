import 'package:material_ui/material_ui.dart';

/// The look of a word's page: white paper, navy headword, blue links and
/// pale pink section bars.
abstract final class DictLook {
  static const headword = Color(0xFF1A3562);
  static const link = Color(0xFF0069B3);
  static const text = Color(0xFF333333);
  static const muted = Color(0xFF707070);
  static const bar = Color(0xFFFBE8E2);
  static const barEdge = Color(0xFFF08B6D);
  static const uk = Color(0xFF283583);
  static const us = Color(0xFFCA1353);
  static const serif = 'NotoSerif';

  static ThemeData theme(ThemeData base) {
    final scheme = base.colorScheme.copyWith(
      surface: Colors.white,
      onSurface: text,
      onSurfaceVariant: muted,
      surfaceContainerLow: Colors.white,
    );
    final t = base.textTheme.apply(
        fontFamily: 'SourceSans3', bodyColor: text, displayColor: headword);
    TextStyle? s(TextStyle? x, double size) =>
        x?.copyWith(fontSize: size, letterSpacing: 0);
    return base.copyWith(
      colorScheme: scheme,
      scaffoldBackgroundColor: Colors.white,
      textTheme: t.copyWith(
        bodyLarge: s(t.bodyLarge, 18),
        bodyMedium: s(t.bodyMedium, 17.5),
        labelMedium: s(t.labelMedium, 14),
        labelSmall: s(t.labelSmall, 14),
      ),
      appBarTheme: base.appBarTheme.copyWith(
        backgroundColor: Colors.white,
        foregroundColor: link,
        elevation: 2,
        scrolledUnderElevation: 2,
        shadowColor: Colors.black38,
        iconTheme: const IconThemeData(color: link),
        actionsIconTheme: const IconThemeData(color: link),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: (base.outlinedButtonTheme.style ?? const ButtonStyle()).copyWith(
          textStyle: const WidgetStatePropertyAll(TextStyle(
              fontFamily: 'SourceSans3',
              fontSize: 16,
              fontWeight: FontWeight.w600)),
          foregroundColor: const WidgetStatePropertyAll(link),
        ),
      ),
    );
  }
}

/// A headword in navy with its part of speech in italics.
class DictHeadword extends StatelessWidget {
  const DictHeadword(this.word, {super.key, required this.pos});

  final String word;
  final String pos;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Text.rich(TextSpan(children: [
      TextSpan(
        text: word,
        style: t.displaySmall?.copyWith(
          color: DictLook.headword,
          fontWeight: FontWeight.w700,
          letterSpacing: 0,
        ),
      ),
      TextSpan(
        text: '  $pos',
        style: t.titleLarge?.copyWith(
          color: DictLook.text,
          fontWeight: FontWeight.w400,
          fontStyle: FontStyle.italic,
          letterSpacing: 0,
        ),
      ),
    ]));
  }
}

/// The small grey dot before an example.
class DictBullet extends StatelessWidget {
  const DictBullet({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 5,
              height: 5,
              margin: const EdgeInsets.only(top: 11, right: 10),
              decoration: const BoxDecoration(
                  color: DictLook.muted, shape: BoxShape.circle),
            ),
            Expanded(child: child),
          ],
        ),
      );
}

/// A pink section bar; tapping it folds the section away or opens it again.
class DictSection extends StatefulWidget {
  const DictSection({super.key, required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  State<DictSection> createState() => _DictSectionState();
}

class _DictSectionState extends State<DictSection> {
  bool _open = true;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 20),
          Semantics(
            button: true,
            expanded: _open,
            child: Material(
              color: DictLook.bar,
              child: InkWell(
                onTap: () => setState(() => _open = !_open),
                child: Container(
                  decoration: const BoxDecoration(
                    border: Border(
                        left: BorderSide(color: DictLook.barEdge, width: 3)),
                  ),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  child: Row(children: [
                    Icon(_open ? Icons.remove : Icons.add,
                        size: 17, color: DictLook.barEdge),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(widget.title,
                          style: Theme.of(context).textTheme.bodyLarge),
                    ),
                  ]),
                ),
              ),
            ),
          ),
          if (_open)
            Padding(padding: const EdgeInsets.only(top: 12), child: widget.child),
        ],
      );
}
