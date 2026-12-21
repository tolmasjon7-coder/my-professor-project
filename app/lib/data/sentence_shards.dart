import 'dart:io';
import 'dart:typed_data';

/// Recordings of the dictionary's example sentences. They live in shard files
/// of GitHub releases (several GB in all), one file per accent and first two
/// hex digits of the id, and the app reads only the bytes it needs: the
/// shard's index once, then the clip.
///
/// Shard format (tool: recording/build_shards.py on the audio-packs branch):
/// "EWA1", uint32 count, then per clip 8 bytes id, uint32 offset and uint32
/// length (little endian), then the MP3 data.
class SentenceShards {
  SentenceShards(this.directory, {this.base = releases});

  static const releases =
      'https://github.com/tolmasjon7-coder/my-professor-project/releases/download';

  /// Enough for the index of any shard (at most 1,023 clips).
  static const _headBytes = 16384;

  /// Where shard indexes are kept on the device.
  final Directory directory;
  final String base;

  final Map<String, Map<String, (int, int)>> _indexes = {};

  /// The MP3 bytes of recording [id] of [batch], or null when the shard does
  /// not hold it. Throws when offline.
  Future<Uint8List?> read(String batch, String accent, String id) async {
    final shard = '$accent-${id.substring(0, 2)}';
    final url = '$base/audio-sentences-$batch/$shard.bin';
    final index = _indexes['$batch/$shard'] ??= await _index(batch, shard, url);
    final at = index[id];
    if (at == null) return null;
    final (offset, length) = at;
    final data = await _range(url, offset, length);
    if (data.length != length) throw const HttpException('Incomplete recording');
    return data;
  }

  Future<Map<String, (int, int)>> _index(
      String batch, String shard, String url) async {
    final file = File('${directory.path}/$batch/$shard.idx');
    if (await file.exists()) {
      final kept = parseIndex(await file.readAsBytes());
      if (kept != null) return kept;
    }
    final head = await _range(url, 0, _headBytes);
    final index = parseIndex(head);
    if (index == null) throw const FormatException('Not a recording shard');
    await file.parent.create(recursive: true);
    await file.writeAsBytes(
        Uint8List.sublistView(head, 0, 8 + 16 * index.length));
    return index;
  }

  /// Id → (offset, length), or null when [head] is not a whole index.
  static Map<String, (int, int)>? parseIndex(Uint8List head) {
    if (head.length < 8 || String.fromCharCodes(head, 0, 4) != 'EWA1') {
      return null;
    }
    final data = ByteData.sublistView(head);
    final count = data.getUint32(4, Endian.little);
    if (head.length < 8 + 16 * count) return null;
    final out = <String, (int, int)>{};
    for (var k = 0; k < count; k++) {
      final p = 8 + 16 * k;
      final id = [
        for (var i = p; i < p + 8; i++) head[i].toRadixString(16).padLeft(2, '0')
      ].join();
      out[id] = (
        data.getUint32(p + 8, Endian.little),
        data.getUint32(p + 12, Endian.little),
      );
    }
    return out;
  }

  static Future<Uint8List> _range(String url, int start, int length) async {
    final client = HttpClient();
    try {
      final req = await client.getUrl(Uri.parse(url));
      req.headers.set(
          HttpHeaders.rangeHeader, 'bytes=$start-${start + length - 1}');
      final res = await req.close();
      if (res.statusCode != 206 && res.statusCode != 200) {
        await res.drain<void>();
        throw HttpException('HTTP ${res.statusCode}', uri: Uri.parse(url));
      }
      final all = BytesBuilder(copy: false);
      // a server that ignores Range sends the whole file from the start
      final from = res.statusCode == 200 ? start : 0;
      await for (final part in res) {
        all.add(part);
        if (all.length >= from + length) break;
      }
      final bytes = all.takeBytes();
      final end = from + length < bytes.length ? from + length : bytes.length;
      return from >= end
          ? Uint8List(0)
          : Uint8List.sublistView(bytes, from, end);
    } finally {
      client.close(force: true);
    }
  }
}
