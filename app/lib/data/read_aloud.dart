import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'audio_packs.dart';
import 'pronunciation_audio.dart';

/// Reads collocations, phrases and example sentences aloud with the
/// device's own text-to-speech voices (Android or Windows), in a British or
/// American voice. Single words of the app keep their checked recordings;
/// this is for everything else.
class ReadAloud extends ChangeNotifier {
  ReadAloud._();

  static final instance = ReadAloud._();

  static const _accentKey = 'readAloudAccent';

  FlutterTts? _tts;
  AudioPlayer? _player;
  Accent accent = Accent.uk;
  bool _loaded = false;

  /// The text being read now, if any, and in which accent.
  String? speaking;
  Accent? speakingAccent;

  bool isSpeaking(String text, Accent a) =>
      speaking == text && speakingAccent == a;

  /// Set when the device has no voice for the chosen accent.
  String? problem;

  bool get supported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.windows);

  AudioPlayer get _audio => _player ??= (AudioPlayer()
    ..setReleaseMode(ReleaseMode.stop)
    ..onPlayerComplete.listen((_) => _done()));

  Future<void> _ensure() async {
    if (_tts != null) return;
    await loadAccent();
    final tts = FlutterTts();
    await tts.awaitSpeakCompletion(false);
    tts.setCompletionHandler(_done);
    tts.setCancelHandler(_done);
    tts.setErrorHandler((_) => _done());
    _tts = tts;
  }

  void _done() {
    speaking = null;
    speakingAccent = null;
    notifyListeners();
  }

  Future<void> setAccent(Accent a) async {
    accent = a;
    problem = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_accentKey, a.name);
    notifyListeners();
  }

  Future<void> loadAccent() async {
    if (_loaded) return;
    final prefs = await SharedPreferences.getInstance();
    accent = prefs.getString(_accentKey) == 'us' ? Accent.us : Accent.uk;
    _loaded = true;
    notifyListeners();
  }

  /// Reads [text] in [voice] (default: the chosen accent); tapping again
  /// while it is being read stops it.
  Future<void> toggle(String text, [Accent? voice]) async {
    if (!supported) return;
    await _ensure();
    final tts = _tts!;
    final accent = voice ?? this.accent;
    if (isSpeaking(text, accent)) {
      await tts.stop();
      await _player?.stop();
      _done();
      return;
    }
    await tts.stop();
    await _player?.stop();
    problem = null;
    speaking = text;
    speakingAccent = accent;
    notifyListeners();
    // A recorded reading (Kokoro voices, checked) if there is one;
    // otherwise the device's own voice.
    try {
      final file = await AudioPacks.instance.fetchPhrase(text, accent);
      if (file != null) {
        if (!isSpeaking(text, accent)) return;
        await _audio.play(DeviceFileSource(file.path));
        return;
      }
    } catch (_) {
      // Offline or not downloadable: fall back to the device voice.
    }
    if (!isSpeaking(text, accent)) return;
    final lang = accent == Accent.uk ? 'en-GB' : 'en-US';
    problem = null;
    // Each setting is tried on its own: if one is not supported on this
    // platform, the text is still read.
    try {
      if (defaultTargetPlatform == TargetPlatform.windows) {
        await _chooseWindowsVoice(tts, lang);
      } else {
        if (await tts.isLanguageAvailable(lang) == false) {
          problem = _noVoiceFor(lang == 'en-GB' ? Accent.uk : Accent.us);
        }
        await tts.setLanguage(lang);
      }
    } catch (_) {}
    try {
      // Android's normal rate is 0.5; Windows uses 1.0 for normal.
      await tts.setSpeechRate(
          defaultTargetPlatform == TargetPlatform.android ? 0.45 : 0.9);
    } catch (_) {}
    speaking = text;
    speakingAccent = accent;
    notifyListeners();
    try {
      await tts.speak(_clean(text));
    } catch (_) {
      _done();
    }
  }

  static String _noVoiceFor(Accent a) =>
      'This device has no ${a == Accent.uk ? 'British' : 'American'} voice, '
      'so another English voice is used. You can add one in the system '
      'speech settings.';

  /// Windows: pick a voice for [lang] ("en-GB"/"en-US") from the installed
  /// voices, else any English voice.
  Future<void> _chooseWindowsVoice(FlutterTts tts, String lang) async {
    final voices = [
      for (final v in (await tts.getVoices as List? ?? const []))
        if (v is Map) {for (final e in v.entries) '${e.key}': '${e.value}'},
    ];
    String norm(String? l) => (l ?? '').toLowerCase().replaceAll('_', '-');
    Map<String, String>? pick = voices
        .where((v) => norm(v['locale']) == lang.toLowerCase())
        .firstOrNull;
    if (pick == null) {
      problem = _noVoiceFor(lang == 'en-GB' ? Accent.uk : Accent.us);
      pick = voices.where((v) => norm(v['locale']).startsWith('en')).firstOrNull;
    }
    if (pick != null) {
      await tts.setVoice({'name': pick['name']!, 'locale': pick['locale']!});
    }
  }

  /// Placeholders read badly ("sb", "sth", "/"); say them in full.
  static String _clean(String t) => t
      .replaceAll(RegExp(r'\bsb\b'), 'somebody')
      .replaceAll(RegExp(r'\bsth\b'), 'something')
      .replaceAll('/', ' or ')
      .replaceAll('…', ', ')
      .replaceAll(RegExp(r'_{2,}'), 'blank');
}
