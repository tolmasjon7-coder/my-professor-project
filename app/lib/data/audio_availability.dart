import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'audio_packs.dart';
import 'pronunciation_audio.dart';

/// Which words and phrases have a verified recording (listed in
/// assets/audio/available.txt.gz). Play buttons are shown only for these:
/// text without a clear recording simply has no button.
class AudioAvailability extends ChangeNotifier {
  AudioAvailability._();

  static final instance = AudioAvailability._();

  static const asset = 'assets/audio/available.txt.gz';

  final Map<String, Set<String>> _sets = {};
  bool loaded = false;
  Future<void>? _loading;

  Future<void> load([AssetBundle? bundle]) =>
      _loading ??= _load(bundle ?? rootBundle);

  Future<void> _load(AssetBundle bundle) async {
    try {
      final bytes = (await bundle.load(asset)).buffer.asUint8List();
      _sets.addAll(await compute(_parse, bytes));
    } catch (_) {
      // No list: only the bundled IELTS recordings are offered.
    }
    loaded = true;
    notifyListeners();
  }

  /// For tests.
  void loadText(String text) {
    _sets.addAll(_parseText(text));
    loaded = true;
  }

  static Map<String, Set<String>> _parse(Uint8List gz) =>
      _parseText(utf8.decode(const GZipDecoder().decodeBytes(gz)));

  static Map<String, Set<String>> _parseText(String text) {
    final sets = <String, Set<String>>{};
    var current = <String>{};
    for (final line in const LineSplitter().convert(text)) {
      if (line.startsWith('#')) {
        current = sets.putIfAbsent(line.substring(1), () => <String>{});
      } else if (line.isNotEmpty) {
        current.add(line);
      }
    }
    return sets;
  }

  /// A word can be played: a bundled recording or one on the server.
  bool hasWord(String word, Accent a) =>
      PronunciationAudio.instance.has(word, a) ||
      (_sets['words-${a.name}']
              ?.contains(PronunciationAudio.fileNameFor(word)) ??
          false);

  /// A sentence, collocation or pattern has a verified reading.
  bool hasPhrase(String text, Accent a) =>
      _sets['phrases-${a.name}']?.contains(AudioPacks.phraseId(text)) ?? false;
}
