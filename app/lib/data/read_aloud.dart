import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

import 'audio_packs.dart';
import 'pronunciation_audio.dart';

/// Plays the verified recordings of collocations, patterns and example
/// sentences (Kokoro voices, British and American), downloading each the
/// first time and keeping it on the device. Text without a verified
/// recording has no play button at all.
class ReadAloud extends ChangeNotifier {
  ReadAloud._();

  static final instance = ReadAloud._();

  AudioPlayer? _player;

  /// The text being read now, if any, and in which accent.
  String? speaking;
  Accent? speakingAccent;

  bool isSpeaking(String text, Accent a) =>
      speaking == text && speakingAccent == a;

  /// Set when the last reading could not be played (e.g. offline).
  String? problem;

  bool get supported => AudioPacks.instance.supported;

  AudioPlayer get _audio => _player ??= (AudioPlayer()
    ..setReleaseMode(ReleaseMode.stop)
    ..onPlayerComplete.listen((_) => _done()));

  void _done() {
    speaking = null;
    speakingAccent = null;
    notifyListeners();
  }

  /// Plays [text] in [accent]; tapping again while it plays stops it.
  Future<void> toggle(String text, Accent accent) async {
    if (!supported) return;
    if (isSpeaking(text, accent)) {
      await _player?.stop();
      _done();
      return;
    }
    await _player?.stop();
    problem = null;
    speaking = text;
    speakingAccent = accent;
    notifyListeners();
    try {
      final file = await AudioPacks.instance.fetchPhrase(text, accent);
      if (file == null) {
        _done();
        return;
      }
      if (!isSpeaking(text, accent)) return;
      await _audio.play(DeviceFileSource(file.path));
    } catch (_) {
      problem = 'Connect to the internet once to hear this; it then plays '
          'offline.';
      _done();
    }
  }
}
