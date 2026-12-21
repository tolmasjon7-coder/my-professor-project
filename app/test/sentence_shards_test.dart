import 'dart:io';
import 'dart:typed_data';

import 'package:english_with_me/data/audio_availability.dart';
import 'package:english_with_me/data/audio_packs.dart';
import 'package:english_with_me/data/pronunciation_audio.dart';
import 'package:english_with_me/data/sentence_shards.dart';
import 'package:flutter_test/flutter_test.dart';

/// Same layout as recording/build_shards.py writes.
Uint8List shard(Map<String, List<int>> clips) {
  final out = BytesBuilder()..add('EWA1'.codeUnits);
  void u32(int v) => out.add(
      (ByteData(4)..setUint32(0, v, Endian.little)).buffer.asUint8List());
  u32(clips.length);
  var at = 8 + 16 * clips.length;
  clips.forEach((id, data) {
    for (var i = 0; i < 16; i += 2) {
      out.addByte(int.parse(id.substring(i, i + 2), radix: 16));
    }
    u32(at);
    u32(data.length);
    at += data.length;
  });
  clips.values.forEach(out.add);
  return out.takeBytes();
}

void main() {
  const a = 'ab00000000000001', b = 'ab00000000000002';
  final file = shard({a: List.filled(20000, 7), b: List.filled(500, 9)});

  test('an index that is cut short is not used', () {
    expect(SentenceShards.parseIndex(Uint8List.sublistView(file, 0, 30)), null);
    expect(SentenceShards.parseIndex(Uint8List(40)), null);
    expect(SentenceShards.parseIndex(file)!.keys, [a, b]);
  });

  for (final ranges in [true, false]) {
    test('clips are read from a server ${ranges ? 'with' : 'without'} Range',
        () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final asked = <String>[];
      server.listen((req) async {
        final range = req.headers.value('range')!;
        asked.add('${req.uri.path} $range');
        final m = RegExp(r'bytes=(\d+)-(\d+)').firstMatch(range)!;
        final from = int.parse(m[1]!);
        final to = (int.parse(m[2]!) + 1).clamp(0, file.length);
        req.response.statusCode = ranges ? 206 : 200;
        req.response.add(ranges ? file.sublist(from, to) : file);
        await req.response.close().catchError((_) {});
      });
      final dir = await Directory.systemTemp.createTemp('shards');
      final base = 'http://localhost:${server.port}';
      final shards = SentenceShards(dir, base: base);
      expect(await shards.read('x', 'uk', b), List.filled(500, 9));
      expect(await shards.read('x', 'uk', a), List.filled(20000, 7));
      expect(await shards.read('x', 'uk', 'ab00000000000003'), null);
      expect(asked.length, 3, reason: 'the index is fetched once');
      expect(asked.first, startsWith('/audio-sentences-x/uk-ab.bin bytes=0-'));

      // a new start uses the index kept on the device
      asked.clear();
      expect(await SentenceShards(dir, base: base).read('x', 'uk', b),
          List.filled(500, 9));
      expect(asked.length, 1);
      await server.close(force: true);
      await dir.delete(recursive: true);
    });
  }

  test('the list says which batch holds a sentence', () {
    final id = AudioPacks.phraseId('She murmured a prayer.');
    final av = AudioAvailability.instance
      ..loadText('#version 7\n#phrases-uk\n#phrases-us\n'
          '#sentences-a-uk\n#sentences-b-us\n$id\n');
    expect(av.version, 7);
    expect(av.sentenceBatch(id, Accent.us), 'b');
    expect(av.sentenceBatch(id, Accent.uk), null);
    expect(av.hasPhrase('She murmured a prayer.', Accent.us), isTrue);
    expect(av.hasPhrase('She murmured a prayer.', Accent.uk), isFalse);
  });
}
