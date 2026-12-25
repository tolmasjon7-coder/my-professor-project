import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import 'audio_packs.dart';
import 'pronunciation_audio.dart';

/// Which words and phrases have a verified recording (listed in
/// assets/audio/available.txt.gz). Play buttons are shown only for these:
/// text without a clear recording simply has no button.
///
/// The list on the server can be newer than the one in the app: [refresh]
/// fetches it, so newly made recordings appear without reinstalling the app.
///
/// Format: "#version N", then sections "#words-uk", "#phrases-uk" and, for
/// recordings kept in release shards, `#sentences-<batch>-uk`. "#edition N"
/// goes up when all single words were recorded again: copies of the earlier
/// recordings on the device are then dropped (see [AudioPacks]). "#redone N"
/// with "#redone-uk" and "#redone-us" (`p/<phrase id>`, `w/<word file name>`)
/// does the same for single recordings that were replaced because they were
/// wrong.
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
      _use(await compute(
          _parse, (await bundle.load(asset)).buffer.asUint8List()));
    } catch (_) {
      // No list: only the bundled IELTS recordings are offered.
    }
    try {
      final kept = await _file();
      if (await kept.exists()) {
        _use(await compute(_parse, await kept.readAsBytes()));
      }
    } catch (_) {
      // Unreadable copy: the bundled list stays in use.
    }
    loaded = true;
    notifyListeners();
  }

  /// Version of the list in use.
  int get version => _version;
  int _version = 0;

  /// Edition of the single-word recordings on the server.
  int get wordEdition =>
      int.tryParse(_sets['edition']?.firstOrNull ?? '') ?? 1;

  /// Goes up with every group of replaced recordings; see [redone].
  int get redoneEdition =>
      int.tryParse(_sets['redone']?.firstOrNull ?? '') ?? 0;

  /// Replaced recordings: `p/<phrase id>` and `w/<word file name>`.
  Set<String> redone(Accent a) => _sets['redone-${a.name}'] ?? const {};

  static Future<File> _file() async => File(
      '${(await getApplicationSupportDirectory()).path}/pronunciation/available.txt.gz');

  void _use(Map<String, Set<String>> sets) {
    final v = int.tryParse(sets['version']?.firstOrNull ?? '') ?? 0;
    if (_sets.isNotEmpty && v <= _version) return;
    _sets
      ..clear()
      ..addAll(sets);
    _version = v;
  }

  /// Takes over a newer list from the server, if there is one. Quietly does
  /// nothing when offline.
  Future<void> refresh() async {
    await load();
    try {
      final newest = int.parse(
          utf8.decode(await _get('${AudioPacks.files}/available/version.txt')).trim());
      if (newest <= _version) return;
      final gz = await _get('${AudioPacks.files}/available/available.txt.gz');
      _use(await compute(_parse, gz));
      final f = await _file();
      await f.parent.create(recursive: true);
      await f.writeAsBytes(gz, flush: true);
      await AudioPacks.instance.dropOldWords();
      notifyListeners();
    } catch (_) {
      // Offline or not published yet.
    }
  }

  static Future<Uint8List> _get(String url) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
    try {
      final res = await (await client.getUrl(Uri.parse(url))).close();
      if (res.statusCode != 200) throw HttpException('HTTP ${res.statusCode}');
      return await consolidateHttpClientResponseBytes(res);
    } finally {
      client.close();
    }
  }

  /// For tests.
  void loadText(String text) {
    _sets.clear();
    _version = 0;
    _use(_parseText(text));
    loaded = true;
  }

  static Map<String, Set<String>> _parse(Uint8List gz) =>
      _parseText(utf8.decode(const GZipDecoder().decodeBytes(gz)));

  static Map<String, Set<String>> _parseText(String text) {
    final sets = <String, Set<String>>{};
    var current = <String>{};
    for (final line in const LineSplitter().convert(text)) {
      if (line.startsWith('#version ')) {
        sets['version'] = {line.substring(9).trim()};
      } else if (line.startsWith('#edition ')) {
        sets['edition'] = {line.substring(9).trim()};
      } else if (line.startsWith('#redone ')) {
        sets['redone'] = {line.substring(8).trim()};
      } else if (line.startsWith('#')) {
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
  bool hasPhrase(String text, Accent a) => phraseIdOf(text, a) != null;

  /// The id of the verified recording of [text], if there is one.
  String? phraseIdOf(String text, Accent a) {
    for (final id in AudioPacks.phraseIds(text)) {
      if ((_sets['phrases-${a.name}']?.contains(id) ?? false) ||
          sentenceBatch(id, a) != null) {
        return id;
      }
    }
    return null;
  }

  /// The release batch whose shards hold recording [id], if any.
  String? sentenceBatch(String id, Accent a) {
    for (final MapEntry(:key, :value) in _sets.entries) {
      if (key.startsWith('sentences-') &&
          key.endsWith('-${a.name}') &&
          value.contains(id)) {
        return key.substring(10, key.length - 3);
      }
    }
    return null;
  }
}
