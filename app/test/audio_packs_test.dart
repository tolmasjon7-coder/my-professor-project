import 'package:english_with_me/data/audio_packs.dart';
import 'package:english_with_me/data/pronunciation_audio.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('words map to packs by accent and first letter', () {
    expect(AudioPacks.packId(Accent.uk, 'mitigate'), 'uk-m');
    expect(AudioPacks.packId(Accent.us, '3d_printer'), 'us-0');
    expect(AudioPacks.letterOf(''), '0');
    expect(PronunciationAudio.fileNameFor('Cause-and-effect'), 'cause_and_effect');
  });

  test('phrase ids match the recording server (FNV-1a 64)', () {
    expect(AudioPacks.phraseId('deplete natural resources'), '7919c4ffebc866aa');
    expect(AudioPacks.phraseId('Café – naïve'), 'e0804d03f5bb0c00');
  });

  test('a pack reads from the manifest', () {
    final p = AudioPack.fromJson('uk-s', {
      'accent': 'uk',
      'letter': 's',
      'count': 4120,
      'bytes': 35 << 20,
      'version': 3,
    });
    expect(p.accent, Accent.uk);
    expect(p.sizeLabel, '35 MB');
  });
}
