"""Copy new recordings into the audio-packs branch checkout, commit and push.
Usage: python3 sync_branch.py <recordings dir with uk/ us/> <branch checkout>"""
import shutil, subprocess, sys, time
from pathlib import Path

src, dst = Path(sys.argv[1]), Path(sys.argv[2])
new = 0
for acc in ('uk', 'us'):
    for f in (src / acc).glob('*.mp3'):
        c = f.stem[:1]
        letter = c if 'a' <= c <= 'z' else '0'
        target = dst / acc / letter / f.name
        if not target.exists():
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(f, target)
            new += 1
print('new recordings:', new)
if new:
    git = lambda *a: subprocess.run(['git', '-C', str(dst), *a], check=True)
    git('add', '-A')
    total = sum(1 for _ in (dst / 'uk').rglob('*.mp3')) + sum(1 for _ in (dst / 'us').rglob('*.mp3'))
    git('commit', '-q', '-m', f'Add {new} recordings ({total} in total)')
    for attempt in range(4):
        if subprocess.run(['git', '-C', str(dst), 'push', '-q', '-u', 'origin', 'audio-packs']).returncode == 0:
            print('pushed'); break
        time.sleep(4 * (attempt + 1))
    else:
        sys.exit('push failed')
