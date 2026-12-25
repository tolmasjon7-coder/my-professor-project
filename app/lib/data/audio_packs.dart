import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'audio_availability.dart';
import 'pronunciation_audio.dart';
import 'sentence_shards.dart';

/// One downloadable pack: the recordings of one accent for the words whose
/// file name starts with one letter (or a digit: "0").
class AudioPack {
  const AudioPack({
    required this.id,
    required this.accent,
    required this.letter,
    required this.bytes,
    required this.count,
    required this.version,
  });

  factory AudioPack.fromJson(String id, Map<String, dynamic> j) => AudioPack(
        id: id,
        accent: Accent.values.byName(j['accent'] as String),
        letter: j['letter'] as String,
        bytes: j['bytes'] as int,
        count: j['count'] as int,
        version: j['version'] as int,
      );

  final String id;
  final Accent accent;
  final String letter;
  final int bytes;
  final int count;
  final int version;

  String get sizeLabel => bytes >= 1 << 20
      ? '${(bytes / (1 << 20)).toStringAsFixed(bytes >= 10 << 20 ? 0 : 1)} MB'
      : '${(bytes / 1024).ceil()} KB';
}

/// British and American recordings of the general dictionary's words
/// (about 110,000), downloaded on demand in packs from the app's GitHub
/// release and kept on the device, so they play offline afterwards.
class AudioPacks extends ChangeNotifier {
  AudioPacks._();

  static final instance = AudioPacks._();

  static const base = 'https://github.com/tolmasjon7-coder/'
      'my-professor-project/releases/download/audio-packs';

  /// Single recordings, from the repository's audio-packs branch.
  static const files = 'https://raw.githubusercontent.com/tolmasjon7-coder/'
      'my-professor-project/audio-packs';

  /// Local folder of sentence readings. Its name changes when readings on the
  /// server were improved, so older copies on the device are not used.
  static const phraseDir = 'phrases-v2';

  /// Words already looked for online without a recording (this session).
  final Set<String> _missing = {};

  SentenceShards? _shards;
  Map<String, AudioPack>? _remote;
  Map<String, int> _installed = {};
  Directory? _dir;
  Future<void>? _ready;

  /// Pack id → download progress (0..1) while downloading.
  final Map<String, double> downloading = {};

  /// Set when the last manifest or download failed (e.g. offline).
  String? error;

  /// Ids a recording of [text] can have. The dictionary's older examples were
  /// recorded before they got a capital letter and a full stop, which does not
  /// change how they are read.
  static List<String> phraseIds(String text) {
    final forms = {text};
    for (final t in [
      text,
      if (text.endsWith('.')) text.substring(0, text.length - 1),
    ]) {
      forms.add(t);
      if (t.isNotEmpty) forms.add(t[0].toLowerCase() + t.substring(1));
    }
    return [for (final f in forms) phraseId(f)];
  }

  /// Stable id of a phrase recording: FNV-1a 64-bit of its UTF-8 text, as
  /// 16 hex digits (the same function names the files on the server).
  static String phraseId(String text) {
    // FNV-1a, 64-bit; BigInt keeps it exact on every platform
    final mask = (BigInt.one << 64) - BigInt.one;
    final prime = BigInt.from(1099511628211);
    var h = BigInt.parse('cbf29ce484222325', radix: 16);
    for (final b in utf8.encode(text)) {
      h = ((h ^ BigInt.from(b)) * prime) & mask;
    }
    return h.toRadixString(16).padLeft(16, '0');
  }

  static String letterOf(String slug) {
    final c = slug.isEmpty ? '0' : slug[0];
    return RegExp(r'[a-z]').hasMatch(c) ? c : '0';
  }

  static String packId(Accent accent, String slug) =>
      '${accent.name}-${letterOf(slug)}';

  List<AudioPack> get packs => [...?_remote?.values];

  bool get supported => !kIsWeb;

  Future<void> ensureReady() => _ready ??= _init();

  Future<void> _init() async {
    final support = await getApplicationSupportDirectory();
    _dir = Directory('${support.path}/pronunciation');
    await _dir!.create(recursive: true);
    final state = File('${_dir!.path}/installed.json');
    if (await state.exists()) {
      _installed = Map<String, int>.from(
          jsonDecode(await state.readAsString()) as Map<String, dynamic>);
    }
    await AudioAvailability.instance.load();
    await _dropOldWords();
    await refreshManifest();
  }

  /// Removes single-word recordings kept from an earlier edition, so the
  /// better ones on the server are fetched instead.
  Future<void> dropOldWords() async {
    if (!supported) return;
    await ensureReady();
    await _dropOldWords();
    notifyListeners();
  }

  Future<void> _dropOldWords() async {
    if (await dropWordsBefore(
        _dir!, AudioAvailability.instance.wordEdition, _installed)) {
      _missing.removeWhere((k) => !k.startsWith('p/'));
    }
    final list = AudioAvailability.instance;
    await dropRedone(_dir!, list.redoneEdition,
        {for (final a in Accent.values) a: list.redone(a)});
  }

  /// Clears the word recordings in [dir] when they are older than [edition];
  /// sentence readings stay. Word packs are taken off [installed].
  @visibleForTesting
  static Future<bool> dropWordsBefore(
      Directory dir, int edition, Map<String, int> installed) async {
    final mark = File('${dir.path}/word-edition.txt');
    final have =
        await mark.exists() ? int.tryParse(await mark.readAsString()) ?? 1 : 1;
    if (have >= edition) return false;
    for (final a in Accent.values) {
      final d = Directory('${dir.path}/${a.name}');
      if (await d.exists()) await d.delete(recursive: true);
    }
    // Word packs are named by one character, sentence packs by two ("p0").
    installed.removeWhere((id, _) => id.split('-').last.length == 1);
    await File('${dir.path}/installed.json')
        .writeAsString(jsonEncode(installed), flush: true);
    await mark.writeAsString('$edition', flush: true);
    return true;
  }

  /// Deletes this device's copies of recordings that were replaced on the
  /// server ([redone]: `p/<phrase id>`, `w/<word file name>`), once for each
  /// [edition] of that list.
  @visibleForTesting
  static Future<int> dropRedone(
      Directory dir, int edition, Map<Accent, Set<String>> redone) async {
    final mark = File('${dir.path}/redone-edition.txt');
    final have =
        await mark.exists() ? int.tryParse(await mark.readAsString()) ?? 0 : 0;
    if (have >= edition) return 0;
    var n = 0;
    for (final MapEntry(key: a, value: names) in redone.entries) {
      for (final name in names) {
        final id = name.substring(2);
        final f = File(name.startsWith('p/')
            ? '${dir.path}/$phraseDir/${a.name}/$id.mp3'
            : '${dir.path}/${a.name}/$id.mp3');
        if (await f.exists()) {
          await f.delete();
          n++;
        }
      }
    }
    await mark.writeAsString('$edition', flush: true);
    return n;
  }

  /// Fetches the list of packs. Without internet, installed packs still work.
  Future<void> refreshManifest() async {
    try {
      final text = await _get('$base/audio-manifest.json');
      final data = jsonDecode(utf8.decode(text)) as Map<String, dynamic>;
      _remote = {
        for (final e in (data['packs'] as Map<String, dynamic>).entries)
          e.key: AudioPack.fromJson(e.key, e.value as Map<String, dynamic>),
      };
      error = null;
    } catch (e) {
      error = 'Could not reach the pronunciation packs. Check the internet '
          'connection.';
    }
    notifyListeners();
  }

  bool isInstalled(String id) => _installed.containsKey(id);

  /// Installed, but the online pack has more recordings now.
  bool hasUpdate(String id) {
    final r = _remote?[id];
    final v = _installed[id];
    return r != null && v != null && r.version > v;
  }

  AudioPack? packFor(Accent accent, String word) =>
      _remote?[packId(accent, PronunciationAudio.fileNameFor(word))];

  /// The downloaded recording of [word], if any.
  Future<File?> fileFor(String word, Accent accent) async {
    await ensureReady();
    final slug = PronunciationAudio.fileNameFor(word);
    final f = File('${_dir!.path}/${accent.name}/$slug.mp3');
    return await f.exists() ? f : null;
  }

  /// The recording of [word]: from the device, or downloaded now (a few
  /// kilobytes). Null when there is no recording; throws when offline.
  Future<File?> fetch(String word, Accent accent) async {
    final local = await fileFor(word, accent);
    if (local != null) return local;
    final slug = PronunciationAudio.fileNameFor(word);
    final key = '${accent.name}/$slug';
    if (slug.isEmpty || _missing.contains(key)) return null;
    final client = HttpClient();
    try {
      final req = await client.getUrl(
          Uri.parse('$files/${accent.name}/${letterOf(slug)}/$slug.mp3'));
      final res = await req.close();
      if (res.statusCode == 404) {
        await res.drain<void>();
        _missing.add(key);
        return null;
      }
      if (res.statusCode != 200) throw HttpException('HTTP ${res.statusCode}');
      final f = File('${_dir!.path}/${accent.name}/$slug.mp3');
      await f.parent.create(recursive: true);
      final sink = f.openWrite();
      await res.pipe(sink);
      return f;
    } finally {
      client.close();
    }
  }

  /// The recording of a sentence or collocation: from the device, or
  /// downloaded now. Null when there is no recording; throws when offline.
  Future<File?> fetchPhrase(String text, Accent accent) async {
    await ensureReady();
    final id = AudioAvailability.instance.phraseIdOf(text, accent) ??
        phraseId(text);
    final f = File('${_dir!.path}/$phraseDir/${accent.name}/$id.mp3');
    if (await f.exists()) return f;
    final batch = AudioAvailability.instance.sentenceBatch(id, accent);
    if (batch != null) {
      final shards = _shards ??= SentenceShards(Directory('${_dir!.path}/shards'));
      final data = await shards.read(batch, accent.name, id);
      if (data == null) return null;
      await f.parent.create(recursive: true);
      return f.writeAsBytes(data, flush: true);
    }
    final key = 'p/${accent.name}/$id';
    if (_missing.contains(key)) return null;
    final client = HttpClient();
    try {
      final req = await client.getUrl(Uri.parse(
          '$files/phrases/${accent.name}/${id.substring(0, 2)}/$id.mp3'));
      final res = await req.close();
      if (res.statusCode == 404) {
        await res.drain<void>();
        _missing.add(key);
        return null;
      }
      if (res.statusCode != 200) throw HttpException('HTTP ${res.statusCode}');
      await f.parent.create(recursive: true);
      await res.pipe(f.openWrite());
      return f;
    } finally {
      client.close();
    }
  }

  /// Downloads and unpacks one pack.
  Future<bool> download(AudioPack pack) async {
    await ensureReady();
    if (downloading.containsKey(pack.id)) return false;
    downloading[pack.id] = 0;
    notifyListeners();
    final tmp = File('${_dir!.path}/${pack.id}.zip');
    try {
      await _getToFile('$base/${pack.id}.zip', tmp, pack.bytes, (p) {
        downloading[pack.id] = p;
        notifyListeners();
      });
      // Word packs are named by letter; phrase packs ("p0"–"pf") hold the
      // sentence and collocation readings.
      final out = Directory(pack.letter.startsWith('p') && pack.letter.length == 2
          ? '${_dir!.path}/$phraseDir/${pack.accent.name}'
          : '${_dir!.path}/${pack.accent.name}');
      await out.create(recursive: true);
      await extractFileToDisk(tmp.path, out.path);
      _installed[pack.id] = pack.version;
      await File('${_dir!.path}/installed.json')
          .writeAsString(jsonEncode(_installed));
      error = null;
      return true;
    } catch (e) {
      error = 'The download did not finish. Check the internet connection '
          'and try again.';
      return false;
    } finally {
      downloading.remove(pack.id);
      if (await tmp.exists()) await tmp.delete();
      notifyListeners();
    }
  }

  /// Total size of the packs of [accent] that are not installed yet.
  int remainingBytes(Accent accent) => packs
      .where((p) => p.accent == accent && (!isInstalled(p.id) || hasUpdate(p.id)))
      .fold(0, (n, p) => n + p.bytes);

  Future<void> downloadAll(Accent accent) async {
    for (final p in packs.where((p) => p.accent == accent)) {
      if (!isInstalled(p.id) || hasUpdate(p.id)) {
        if (!await download(p)) break;
      }
    }
  }

  static Future<Uint8List> _get(String url) async {
    final client = HttpClient();
    try {
      final req = await client.getUrl(Uri.parse(url));
      final res = await req.close();
      if (res.statusCode != 200) throw HttpException('HTTP ${res.statusCode}');
      final bytes = <int>[];
      await for (final chunk in res) {
        bytes.addAll(chunk);
      }
      return Uint8List.fromList(bytes);
    } finally {
      client.close();
    }
  }

  static Future<void> _getToFile(String url, File file, int expected,
      void Function(double) onProgress) async {
    final client = HttpClient();
    try {
      final req = await client.getUrl(Uri.parse(url));
      final res = await req.close();
      if (res.statusCode != 200) throw HttpException('HTTP ${res.statusCode}');
      final total = res.contentLength > 0 ? res.contentLength : expected;
      final sink = file.openWrite();
      var got = 0;
      await for (final chunk in res) {
        sink.add(chunk);
        got += chunk.length;
        if (total > 0) onProgress((got / total).clamp(0, 1));
      }
      await sink.close();
    } finally {
      client.close();
    }
  }
}
