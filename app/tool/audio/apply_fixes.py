"""Put corrected IELTS word recordings (record_words2.py output) into the app.
A corrected word replaces its recording; one that still failed loses it, since
the earlier reading was wrong or unclear.

  python3 tool/audio/apply_fixes.py OUTPUT_DIR [OUTPUT_DIR ...]   (later wins)
"""
import glob, json, os, re, shutil, sys

app = 'assets/audio'
slug = lambda s: re.sub(r'[^a-z0-9]+', '_', s.lower()).strip('_')
index = {a: set(v) for a, v in json.load(open(f'{app}/index.json')).items()}
last = {}
for d in sys.argv[1:]:
    for f in glob.glob(f'{d}/w2log_*.jsonl'):
        for l in open(f):
            j = json.loads(l)
            last[(j['acc'], slug(j['word']))] = (j['ok'], d)
for (acc, s), (ok, d) in last.items():
    dst = f'{app}/{acc}/{s}.mp3'
    if ok:
        letter = s[0] if 'a' <= s[:1] <= 'z' else '0'
        shutil.copy(f'{d}/{acc}/{letter}/{s}.mp3', dst)
        index[acc].add(s)
    else:
        index[acc].discard(s)
        if os.path.exists(dst):
            os.remove(dst)
for acc, v in index.items():
    assert {f[:-4] for f in os.listdir(f'{app}/{acc}')} == v, acc
json.dump({a: sorted(v) for a, v in index.items()}, open(f'{app}/index.json', 'w'))
print({a: len(v) for a, v in index.items()}, 'removed:',
      sorted(f'{a}/{s}' for (a, s), (ok, _) in last.items() if not ok))
