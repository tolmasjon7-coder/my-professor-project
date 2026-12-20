"""Zip the recordings into one pack per accent and first letter and write
dist/audio-manifest.json (the app reads it to offer downloads)."""
import json, os, pathlib, zipfile

run = int(os.environ.get('GITHUB_RUN_NUMBER', '0')) * 1000 + int(os.environ.get('GITHUB_RUN_ATTEMPT', '1'))
dist = pathlib.Path('dist'); dist.mkdir(exist_ok=True)
manifest = {}
for acc in ('uk', 'us'):
    for d in sorted(pathlib.Path(acc).iterdir()):
        files = sorted(d.glob('*.mp3'))
        if not files:
            continue
        pid = f'{acc}-{d.name}'
        path = dist / f'{pid}.zip'
        with zipfile.ZipFile(path, 'w', zipfile.ZIP_STORED) as z:
            for f in files:
                z.write(f, f.name)
        manifest[pid] = {'accent': acc, 'letter': d.name, 'count': len(files),
                         'bytes': path.stat().st_size, 'version': run}
# Sentence and collocation readings: one pack per accent and first hex digit.
for acc in ('uk', 'us'):
    root = pathlib.Path('phrases', acc)
    if not root.exists():
        continue
    groups = {}
    for f in sorted(root.rglob('*.mp3')):
        groups.setdefault(f.name[0], []).append(f)
    for h, files in sorted(groups.items()):
        pid = f'{acc}-p{h}'
        path = dist / f'{pid}.zip'
        with zipfile.ZipFile(path, 'w', zipfile.ZIP_STORED) as z:
            for f in files:
                z.write(f, f.name)
        manifest[pid] = {'accent': acc, 'letter': f'p{h}', 'count': len(files),
                         'bytes': path.stat().st_size, 'version': run}
(dist / 'audio-manifest.json').write_text(json.dumps({'packs': manifest}))
print(len(manifest), 'packs,', sum(p['count'] for p in manifest.values()), 'recordings')
