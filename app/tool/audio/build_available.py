"""Write assets/audio/available.txt.gz: every verified recording on the
audio-packs branch (word slugs and phrase ids, per accent) and in its sentence
releases (recording/ids/). The app shows a play button only for these. Also
writes available/ on the branch checkout with the next version number, so
installed apps pick the new list up; push that branch afterwards. Run after new
recordings are added:

  python3 tool/audio/build_available.py <audio-packs branch checkout>
"""
import glob, gzip, os, re, shutil, sys

src = sys.argv[1]
vf = f'{src}/available/version.txt'
version = (int(open(vf).read()) if os.path.exists(vf) else 1) + 1
# Raised by hand after all single words were recorded again (the app then drops
# its copies of the earlier ones).
ef = f'{src}/recording/words-edition.txt'
out = [f'#version {version}', '#edition ' + (open(ef).read().strip() if os.path.exists(ef) else '1')]
# Readings replaced by a later batch, or dropped because they were wrong.
sf = f'{src}/recording/superseded.txt'
gone = set(open(sf).read().split()) if os.path.exists(sf) else set()
# Recordings replaced on the server because a word was read wrongly: devices
# drop their copies (recording/redone.txt: "uk p/<id>" or "us w/<file name>";
# the number in its first line goes up with every new group). Batches a to c no
# longer count for those sentences.
redone = {'uk': [], 'us': []}
rf = f'{src}/recording/redone.txt'
if os.path.exists(rf):
    lines = open(rf).read().split('\n')
    out.append('#redone ' + lines[0].strip())
    for l in filter(None, lines[1:]):
        redone[l[:2]].append(l[3:])
for acc in ('uk', 'us'):
    out += [f'#redone-{acc}', *redone[acc]]
    again = {x[2:] for x in redone[acc] if x.startswith('p/')}
    out.append(f'#words-{acc}')
    out += sorted(os.path.basename(p)[:-4] for p in glob.glob(f'{src}/{acc}/*/*.mp3'))
    out.append(f'#phrases-{acc}')
    out += sorted(os.path.basename(p)[:-4] for p in glob.glob(f'{src}/phrases/{acc}/*/*.mp3'))
    for f in sorted(glob.glob(f'{src}/recording/ids/ex_*_{acc}.txt.gz')):
        batch = re.fullmatch(r'ex_(.+)_' + acc, os.path.basename(f)[:-7]).group(1)
        out.append(f'#sentences-{batch}-{acc}')
        ids = gzip.open(f, 'rt').read().split()
        if batch in 'abc':
            ids = [i for i in ids if i not in again]
        out += ids if batch not in ('a', 'b') else [i for i in ids if i not in gone]
with gzip.open('assets/audio/available.txt.gz', 'wb', 9) as f:
    f.write(('\n'.join(out) + '\n').encode())
print(len(out), 'lines')
os.makedirs(f'{src}/available', exist_ok=True)
shutil.copy('assets/audio/available.txt.gz', f'{src}/available/available.txt.gz')
open(vf, 'w').write(f'{version}\n')
