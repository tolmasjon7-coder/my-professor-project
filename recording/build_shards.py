"""Put the recordings of one batch into shard files for a GitHub release, so
that thousands of small files do not have to live in git.

Usage: python3 build_shards.py <batch> <clips root (…/phrases/<acc>/<xx>/<id>.mp3)> <dist>

One shard per accent and first two hex digits of the id: <acc>-<xx>.bin
  4 bytes 'EWA1', uint32 count, then per clip (sorted by id)
  8 bytes id, uint32 offset, uint32 length (little endian; offsets from the
  start of the file), then the MP3 data.
The app reads the first 16 KB for the index, then only the bytes of the clip.
Also writes recording/ids/ex_<batch>_<acc>.txt.gz (the ids it holds).
"""
import gzip, pathlib, struct, sys

batch, root, dist = sys.argv[1], pathlib.Path(sys.argv[2]), pathlib.Path(sys.argv[3])
dist.mkdir(parents=True, exist_ok=True)
pathlib.Path('recording/ids').mkdir(parents=True, exist_ok=True)
for acc in ('uk', 'us'):
    groups = {}
    for f in root.glob(f'**/{acc}/??/*.mp3'):
        groups.setdefault(f.stem[:2], {})[f.stem] = f
    ids = []
    for xx, clips in sorted(groups.items()):
        names = sorted(clips)
        assert 8 + 16 * len(names) <= 16384, (acc, xx, len(names))
        pos = 8 + 16 * len(names)
        head, body = [b'EWA1', struct.pack('<I', len(names))], []
        for i in names:
            data = clips[i].read_bytes()
            head.append(bytes.fromhex(i) + struct.pack('<II', pos, len(data)))
            body.append(data); pos += len(data)
        (dist / f'{acc}-{xx}.bin').write_bytes(b''.join(head + body))
        ids += names
    with gzip.open(f'recording/ids/ex_{batch}_{acc}.txt.gz', 'wt') as g:
        g.write('\n'.join(ids) + '\n')
    print(acc, len(groups), 'shards', len(ids), 'clips')
