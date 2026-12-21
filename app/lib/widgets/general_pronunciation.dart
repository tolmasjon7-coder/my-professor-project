import 'package:material_ui/material_ui.dart';

import '../data/audio_availability.dart';
import '../data/audio_packs.dart';
import '../data/pronunciation_audio.dart';
import '../theme.dart';

/// UK and US play buttons for a general-dictionary word. A recording is
/// downloaded the first time it is played (a few kilobytes) and kept on the
/// device; whole packs can be downloaded from the Dictionary page.
class GeneralPronunciation extends StatelessWidget {
  const GeneralPronunciation({super.key, required this.word, this.onHero = false});

  final String word;
  final bool onHero;

  @override
  Widget build(BuildContext context) {
    if (!AudioPacks.instance.supported) return const SizedBox.shrink();
    final audio = PronunciationAudio.instance;
    final available = AudioAvailability.instance;
    return ListenableBuilder(
      listenable: Listenable.merge([audio, available]),
      builder: (context, _) => Wrap(
        spacing: 8,
        runSpacing: 6,
        children: [
          for (final accent in Accent.values)
            if (available.hasWord(word, accent))
              _button(context, accent, audio.isPlaying(word, accent)),
        ],
      ),
    );
  }

  Widget _button(BuildContext context, Accent accent, bool playing) {
    final theme = Theme.of(context);
    return OutlinedButton.icon(
      style: OutlinedButton.styleFrom(
        visualDensity: VisualDensity.compact,
        backgroundColor: onHero ? Colors.white.withValues(alpha: 0.7) : null,
        side: BorderSide(color: AppColors.ink.withValues(alpha: 0.15)),
      ),
      onPressed: () => _play(context, accent),
      icon: Icon(playing ? Icons.graphic_eq_rounded : Icons.volume_up_rounded,
          size: 18, color: AppColors.accent),
      label: Text(accent == Accent.uk ? 'UK' : 'US',
          style: theme.textTheme.labelLarge?.copyWith(color: AppColors.ink)),
    );
  }

  Future<void> _play(BuildContext context, Accent accent) async {
    final messenger = ScaffoldMessenger.of(context);
    final name = accent == Accent.uk ? 'British' : 'American';
    try {
      final file = await AudioPacks.instance.fetch(word, accent);
      if (file != null) {
        await PronunciationAudio.instance.playFile(word, accent, file.path);
      } else {
        messenger.showSnackBar(SnackBar(
            content: Text('There is no $name recording of "$word" yet.')));
      }
    } catch (_) {
      messenger.showSnackBar(const SnackBar(
          content: Text('Connect to the internet once to hear this word; '
              'it then plays offline.')));
    }
  }
}

/// Dictionary page card: download all packs of an accent at once.
class PronunciationPacksCard extends StatefulWidget {
  const PronunciationPacksCard({super.key});

  @override
  State<PronunciationPacksCard> createState() => _PronunciationPacksCardState();
}

class _PronunciationPacksCardState extends State<PronunciationPacksCard> {
  @override
  void initState() {
    super.initState();
    if (AudioPacks.instance.supported) AudioPacks.instance.ensureReady();
  }

  @override
  Widget build(BuildContext context) {
    final packs = AudioPacks.instance;
    if (!packs.supported) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return ListenableBuilder(
      listenable: packs,
      builder: (context, _) {
        final all = packs.packs;
        String mb(int b) => '${(b / (1 << 20)).round()} MB';
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              all.isEmpty
                  ? (packs.error ?? 'Checking which recordings are available…')
                  : 'Recordings of about '
                      '${all.where((p) => p.accent == Accent.uk).fold(0, (n, p) => n + p.count)}'
                      ' words, example sentences and collocations in each '
                      'accent so far. A recording downloads by itself the '
                      'first time you play it; download the packs to hear '
                      'everything offline.',
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 10),
            for (final accent in Accent.values)
              if (all.any((p) => p.accent == accent))
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Builder(builder: (context) {
                    final mine = all.where((p) => p.accent == accent).toList();
                    final done = mine
                        .where((p) =>
                            packs.isInstalled(p.id) && !packs.hasUpdate(p.id))
                        .length;
                    final busy =
                        mine.any((p) => packs.downloading.containsKey(p.id));
                    final left = packs.remainingBytes(accent);
                    return Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(accent == Accent.uk ? 'British' : 'American',
                                  style: theme.textTheme.titleSmall),
                              const SizedBox(height: 4),
                              LinearProgressIndicator(
                                  value: done / mine.length, minHeight: 6),
                              const SizedBox(height: 2),
                              Text('$done / ${mine.length} packs on this device',
                                  style: theme.textTheme.labelSmall),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        if (left > 0)
                          FilledButton.tonal(
                            onPressed:
                                busy ? null : () => packs.downloadAll(accent),
                            child: Text(busy ? 'Downloading…' : 'Get all (${mb(left)})'),
                          )
                        else
                          const Icon(Icons.check_circle_rounded,
                              color: AppColors.success),
                      ],
                    );
                  }),
                ),
          ],
        );
      },
    );
  }
}
