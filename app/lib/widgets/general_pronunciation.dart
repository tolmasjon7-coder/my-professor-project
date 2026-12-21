import 'package:material_ui/material_ui.dart';

import '../data/audio_availability.dart';
import '../data/audio_packs.dart';
import '../data/dictionary_ipa.dart';
import '../data/pronunciation_audio.dart';
import '../theme.dart';

/// UK and US pronunciation of a general-dictionary word: the IPA, and a play
/// button where a checked recording exists. A recording is downloaded the
/// first time it is played (a few kilobytes) and kept on the device; whole
/// packs can be downloaded from the Dictionary page.
class GeneralPronunciation extends StatelessWidget {
  const GeneralPronunciation({
    super.key,
    required this.word,
    this.onHero = false,
    this.partsOfSpeech = const [],
    this.buttons = true,
  });

  /// Whether to show play buttons (the IPA is always shown).
  final bool buttons;

  final String word;
  final bool onHero;

  /// The entry's parts of speech, to label pronunciations that differ by
  /// part of speech (record: noun /ˈrekɔːd/, verb /rɪˈkɔːd/).
  final List<String> partsOfSpeech;

  @override
  Widget build(BuildContext context) {
    final audio = PronunciationAudio.instance;
    final available = AudioAvailability.instance;
    final ipa = DictionaryIpa.instance;
    ipa.load();
    final canPlay = buttons && AudioPacks.instance.supported;
    return ListenableBuilder(
      listenable: Listenable.merge([audio, available, ipa]),
      builder: (context, _) => Wrap(
        spacing: 18,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          for (final accent in Accent.values)
            if (canPlay && available.hasWord(word, accent) ||
                ipa.of(word, accent).isNotEmpty)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (canPlay && available.hasWord(word, accent))
                    _button(context, accent, audio.isPlaying(word, accent))
                  else
                    _accentLabel(context, accent),
                  const SizedBox(width: 8),
                  Flexible(
                    child: _ipaText(context,
                        ipa.of(word, accent, partsOfSpeech: partsOfSpeech)),
                  ),
                ],
              ),
        ],
      ),
    );
  }

  Widget _accentLabel(BuildContext context, Accent accent) => Text(
        accent == Accent.uk ? 'UK' : 'US',
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
            color: AppColors.ink, fontWeight: FontWeight.w700),
      );

  Widget _ipaText(BuildContext context, List<IpaVariant> variants) {
    if (variants.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final ipaStyle = theme.textTheme.titleMedium?.copyWith(
        color: AppColors.ink, fontWeight: FontWeight.w500, height: 1.3);
    final labelStyle = theme.textTheme.labelMedium?.copyWith(
        color: AppColors.ink.withValues(alpha: 0.65), fontStyle: FontStyle.italic);
    return SelectableText.rich(TextSpan(children: [
      for (final (i, v) in variants.indexed) ...[
        if (i > 0) TextSpan(text: '  ·  ', style: labelStyle),
        TextSpan(text: '/${v.ipa}/', style: ipaStyle),
        if (v.label.isNotEmpty) TextSpan(text: ' ${v.label}', style: labelStyle),
      ],
    ]));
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
