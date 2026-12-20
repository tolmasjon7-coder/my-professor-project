import 'package:material_ui/material_ui.dart';

import '../data/pronunciation_audio.dart';
import '../data/read_aloud.dart';
import '../theme.dart';

/// A small speaker button that reads [text] aloud (device voice).
class SpeakButton extends StatelessWidget {
  const SpeakButton(this.text, {super.key, this.size = 18, this.color});

  final String text;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final reader = ReadAloud.instance;
    if (!reader.supported) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: reader,
      builder: (context, _) {
        final on = reader.speaking == text;
        return InkResponse(
          radius: size + 6,
          onTap: () async {
            await reader.toggle(text);
            final p = reader.problem;
            if (p != null && context.mounted) {
              ScaffoldMessenger.of(context)
                  .showSnackBar(SnackBar(content: Text(p)));
            }
          },
          child: Padding(
            padding: const EdgeInsets.all(3),
            child: Icon(
              on ? Icons.stop_circle_outlined : Icons.volume_up_outlined,
              size: size,
              color: color ?? AppColors.accent,
              semanticLabel: on ? 'Stop reading' : 'Read aloud',
            ),
          ),
        );
      },
    );
  }
}

/// UK / US choice for read-aloud.
class ReadAloudAccentSwitch extends StatelessWidget {
  const ReadAloudAccentSwitch({super.key});

  @override
  Widget build(BuildContext context) {
    final reader = ReadAloud.instance;
    if (!reader.supported) return const SizedBox.shrink();
    reader.loadAccent();
    return ListenableBuilder(
      listenable: reader,
      builder: (context, _) => SegmentedButton<Accent>(
        showSelectedIcon: false,
        style: const ButtonStyle(visualDensity: VisualDensity.compact),
        segments: const [
          ButtonSegment(value: Accent.uk, label: Text('British voice')),
          ButtonSegment(value: Accent.us, label: Text('American voice')),
        ],
        selected: {reader.accent},
        onSelectionChanged: (s) => reader.setAccent(s.first),
      ),
    );
  }
}
