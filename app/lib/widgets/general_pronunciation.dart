import 'package:material_ui/material_ui.dart';

import '../data/audio_availability.dart';
import '../data/audio_packs.dart';
import '../data/dictionary_ipa.dart';
import '../data/pronunciation_audio.dart';
import '../theme.dart';
import 'dictionary_look.dart';

/// UK and US pronunciation of a general-dictionary word: the IPA, and a play
/// button where a checked recording exists. A recording is downloaded the
/// first time it is played (a few kilobytes) and kept on the device; whole
/// packs can be downloaded from the Dictionary page.
class GeneralPronunciation extends StatelessWidget {
  const GeneralPronunciation({
    super.key,
    required this.word,
    this.partsOfSpeech = const [],
    this.buttons = true,
  });

  /// Whether to show play buttons (the IPA is always shown).
  final bool buttons;

  final String word;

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
      builder: (context, _) => LayoutBuilder(
        builder: (context, box) => _lines(
            context, audio, available, ipa, canPlay, box.maxWidth),
      ),
    );
  }

  Widget _lines(
    BuildContext context,
    PronunciationAudio audio,
    AudioAvailability available,
    DictionaryIpa ipa,
    bool canPlay,
    double width,
  ) => Wrap(
        direction: Axis.vertical,
        spacing: 6,
        children: [
          for (final accent in Accent.values)
            if (canPlay && available.hasWord(word, accent) ||
                ipa.of(word, accent).isNotEmpty)
              ConstrainedBox(
                // A vertical Wrap has no width limit of its own.
                constraints: BoxConstraints(maxWidth: width),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (canPlay && available.hasWord(word, accent)) ...[
                      _button(context, accent, audio.isPlaying(word, accent)),
                      const SizedBox(width: 6),
                    ],
                    if (ipa.of(word, accent).isNotEmpty) ...[
                      Flexible(
                        child: _ipaText(context,
                            ipa.of(word, accent, partsOfSpeech: partsOfSpeech)),
                      ),
                      const SizedBox(width: 8),
                    ],
                    _accentLabel(accent),
                  ],
                ),
              ),
        ],
      );

  static Color _ink(Accent a) => a == Accent.uk ? DictLook.uk : DictLook.us;

  Widget _accentLabel(Accent accent) => Text(
        accent == Accent.uk ? 'UK' : 'US',
        style: TextStyle(
            fontSize: 13, fontWeight: FontWeight.w700, color: _ink(accent)),
      );

  Widget _ipaText(BuildContext context, List<IpaVariant> variants) {
    const ipaStyle = TextStyle(
        fontFamily: DictLook.serif,
        fontSize: 18,
        height: 1.35,
        color: DictLook.text);
    final labelStyle = Theme.of(context)
        .textTheme
        .labelMedium
        ?.copyWith(fontStyle: FontStyle.italic, color: DictLook.muted);
    return SelectableText.rich(TextSpan(children: [
      for (final (i, v) in variants.indexed) ...[
        if (i > 0) TextSpan(text: '  ·  ', style: labelStyle),
        TextSpan(text: '/${v.ipa}/', style: ipaStyle),
        if (v.label.isNotEmpty) TextSpan(text: ' ${v.label}', style: labelStyle),
      ],
    ]));
  }

  Widget _button(BuildContext context, Accent accent, bool playing) => Tooltip(
        message:
            'Listen (${accent == Accent.uk ? 'British' : 'American'})',
        child: InkWell(
          onTap: () => _play(context, accent),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Icon(playing ? Icons.graphic_eq_rounded : Icons.volume_up,
                size: 30, color: _ink(accent)),
          ),
        ),
      );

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
