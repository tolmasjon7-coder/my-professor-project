"""Write assets/audio/available.txt.gz: every verified recording on the
audio-packs branch (word slugs and phrase ids, per accent). The app shows a
play button only for these. Run after new recordings are added:

  python3 tool/audio/build_available.py <audio-packs branch checkout>
"""
import glob, gzip, os, sys

src = sys.argv[1]
out = []
for acc in ('uk', 'us'):
    out.append(f'#words-{acc}')
    out += sorted(os.path.basename(p)[:-4] for p in glob.glob(f'{src}/{acc}/*/*.mp3'))
    out.append(f'#phrases-{acc}')
    out += sorted(os.path.basename(p)[:-4] for p in glob.glob(f'{src}/phrases/{acc}/*/*.mp3'))
with gzip.open('assets/audio/available.txt.gz', 'wb', 9) as f:
    f.write(('\n'.join(out) + '\n').encode())
print(len(out), 'lines')
