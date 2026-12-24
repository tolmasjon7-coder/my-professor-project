import 'package:material_ui/material_ui.dart';

import '../data/audio_availability.dart';
import '../data/pronunciation_audio.dart';
import '../data/read_aloud.dart';
import '../theme.dart';
import 'dictionary_look.dart';

/// Small UK and US buttons that play the verified recording of [text];
/// an accent without a clear recording has no button. Tapping the one that
/// is playing stops it.
class SpeakButton extends StatelessWidget {
  const SpeakButton(this.text, {super.key, this.size = 18, this.color, this.plain = false});

  final String text;
  final double size;
  final Color? color;

  /// Bare blue (UK) and red (US) speakers, as on a word's page.
  final bool plain;

  @override
  Widget build(BuildContext context) {
    final reader = ReadAloud.instance;
    final available = AudioAvailability.instance;
    if (!reader.supported) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: Listenable.merge([reader, available]),
      builder: (context, _) {
        // Only accents with a verified recording get a button.
        final accents = [
          for (final a in Accent.values)
            if (available.hasPhrase(text, a)) a,
        ];
        if (accents.isEmpty) return const SizedBox.shrink();
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [for (final a in accents) _one(context, reader, a)],
        );
      },
    );
  }

  Future<void> _play(BuildContext context, ReadAloud reader, Accent a) async {
    await reader.toggle(text, a);
    final p = reader.problem;
    if (p != null && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(p)));
    }
  }

  Widget _one(BuildContext context, ReadAloud reader, Accent a) {
    final on = reader.isSpeaking(text, a);
    final c = color ?? AppColors.accent;
    final label = a == Accent.uk ? 'UK' : 'US';
    if (plain) {
      return Tooltip(
        message: a == Accent.uk ? 'Listen (British)' : 'Listen (American)',
        child: InkWell(
          onTap: () => _play(context, reader, a),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
            child: Icon(on ? Icons.stop_rounded : Icons.volume_up,
                size: 24,
                color: a == Accent.uk ? DictLook.uk : DictLook.us,
                semanticLabel: on ? 'Stop' : 'Read aloud ($label)'),
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Material(
        color: on ? c : c.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () => _play(context, reader, a),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  on ? Icons.stop_rounded : Icons.volume_up_rounded,
                  size: size - 1,
                  color: on ? Colors.white : c,
                  semanticLabel: on ? 'Stop' : 'Read aloud ($label)',
                ),
                const SizedBox(width: 2),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: size - 5,
                    fontWeight: FontWeight.w800,
                    fontStyle: FontStyle.normal,
                    color: on ? Colors.white : c,
                    height: 1.1,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
