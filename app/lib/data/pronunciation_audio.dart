import 'dart:convert';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// The two accents a word can be heard in.
enum Accent { uk, us }

/// Plays the bundled British and American recordings of vocabulary words.
///
/// Only recordings listed in `assets/audio/index.json` are offered, so a word
/// without a clear recording simply shows no play button.
class PronunciationAudio extends ChangeNotifier {
  PronunciationAudio._();

  static final PronunciationAudio instance = PronunciationAudio._();

  final Map<Accent, Set<String>> _available = {
    Accent.uk: <String>{},
    Accent.us: <String>{},
  };
  Future<void>? _loading;
  AudioPlayer? _player;

  /// The word and accent being played right now, if any.
  String? playingWord;
  Accent? playingAccent;

  static String fileNameFor(String word) =>
      _ownFile[word] ??
      word
          .toLowerCase()
          .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
          .replaceAll(RegExp(r'^_+|_+$'), '');

  /// Words whose plain name belongs to another reading ("us" and "US").
  static const _ownFile = {
    'it': 'it_word', // IT
    'us': 'us_word', // US
    'who': 'who_word', // WHO
    'am': 'am_word', // AM
    'an': 'an_word', // AN
    'me': 'me_word', // ME
    'or': 'or_word', // OR
    'Ms.': 'ms_title', // ms
    'no.': 'number',
    'var.': 'variety', // var
  };

  /// Reads the list of recordings. Safe to call more than once.
  Future<void> load([AssetBundle? bundle]) =>
      _loading ??= _readIndex(bundle ?? rootBundle);

  Future<void> _readIndex(AssetBundle bundle) async {
    try {
      final raw = await bundle.loadString('assets/audio/index.json');
      final data = jsonDecode(raw) as Map<String, dynamic>;
      for (final accent in Accent.values) {
        final names = (data[accent.name] as List?)?.cast<String>() ?? const [];
        _available[accent]!.addAll(names);
      }
    } catch (_) {
      // No recordings bundled: the play buttons stay hidden.
    }
    notifyListeners();
  }

  bool has(String word, Accent accent) =>
      _available[accent]!.contains(fileNameFor(word));

  bool isPlaying(String word, Accent accent) =>
      playingWord == word && playingAccent == accent;

  Future<void> play(String word, Accent accent) async {
    if (!has(word, accent)) return;
    final player = _player ??= _createPlayer();
    playingWord = word;
    playingAccent = accent;
    notifyListeners();
    try {
      await player.stop();
      await player.play(
        AssetSource('audio/${accent.name}/${fileNameFor(word)}.mp3'),
      );
    } catch (_) {
      _finished();
    }
  }

  /// Plays a recording stored on the device (a downloaded pronunciation
  /// pack), shown as playing under [word].
  Future<void> playFile(String word, Accent accent, String path) async {
    final player = _player ??= _createPlayer();
    playingWord = word;
    playingAccent = accent;
    notifyListeners();
    try {
      await player.stop();
      await player.play(DeviceFileSource(path));
    } catch (_) {
      _finished();
    }
  }

  AudioPlayer _createPlayer() {
    final player = AudioPlayer();
    player.setReleaseMode(ReleaseMode.stop);
    player.onPlayerComplete.listen((_) => _finished());
    return player;
  }

  void _finished() {
    playingWord = null;
    playingAccent = null;
    notifyListeners();
  }
}
