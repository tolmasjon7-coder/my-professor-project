"""Replace the bundled IELTS word recordings with the clean ones collected in
ielts/ on the audio-packs branch. A word that had no clean take in any voice
loses its old recording (no button is better than an extra sound), also on the
branch. Words that were never reached stop the script.

  python3 tool/audio/bundle_words.py <audio-packs branch checkout>
"""
import gzip, json, os, re, shutil, sys

src = sys.argv[1]
app = 'assets/audio'
slug = lambda s: re.sub(r'[^a-z0-9]+', '_', s.lower()).strip('_')
letter = lambda s: s[0] if 'a' <= s[:1] <= 'z' else '0'

checked = {}
for l in gzip.open(f'{src}/recording/logs/words2_ielts.jsonl.gz', 'rt'):
    j = json.loads(l)
    checked[(j['acc'], slug(j['word']))] = j['ok']
wanted = {(acc, name) for _, name, acc in json.load(open(f'{src}/recording/words2_ielts.json'))}
missing = wanted - checked.keys()
if missing:
    sys.exit(f'{len(missing)} words were not recorded yet, e.g. {sorted(missing)[:5]}')

index, gone = {'uk': [], 'us': []}, []
for acc, s in sorted(wanted):
    new, old = f'{src}/ielts/{acc}/{letter(s)}/{s}.mp3', f'{app}/{acc}/{s}.mp3'
    if checked[(acc, s)] and os.path.exists(new):
        shutil.copy(new, old)
        index[acc].append(s)
    else:
        gone.append(f'{acc}/{s}')
        if os.path.exists(old):
            os.remove(old)
    # single words of this list once fetched from the branch
    served = f'{src}/{acc}/{letter(s)}/{s}.mp3'
    if os.path.exists(served):
        os.remove(served)
for acc in index:
    extra = {f[:-4] for f in os.listdir(f'{app}/{acc}')} - set(index[acc])
    assert not extra, (acc, sorted(extra)[:5])
json.dump(index, open(f'{app}/index.json', 'w'))
print({a: len(v) for a, v in index.items()}, 'without a recording:', len(gone), gone)
