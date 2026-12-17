"""Pick the clips to ship, convert them to MP3 and write the index."""
import json, glob, re, os, sys, subprocess, difflib
from concurrent.futures import ThreadPoolExecutor

APP = '/home/user/my-professor-project/app/assets/audio'
slug = lambda s: re.sub(r'[^a-z0-9]+', '_', s.lower()).strip('_')
extra_ok = set(json.load(open('manual_ok.json'))) if os.path.exists('manual_ok.json') else set()
reject = set(json.load(open('manual_reject.json'))) if os.path.exists('manual_reject.json') else set()

def loose(s):
    s = s.lower().replace('24', 'twentyfour')
    s = re.sub(r'[^a-z]', '', s)
    for a, b in (('ae', 'e'), ('oe', 'e'), ('eing', 'ing'), ('eable', 'able'), ('ogue', 'og'), ('yse', 'yze'),
                 ('ise', 'ize'), ('isa', 'iza'), ('our', 'or'), ('ll', 'l'), ('tre', 'ter'), ('ence', 'ense')):
        s = s.replace(a, b)
    return re.sub(r'^(a|an|the)', '', s)

rows = {}
for f in glob.glob('log_*.jsonl'):
    for j in map(json.loads, open(f)):
        rows[(j['word'], j['acc'])] = j
ship, review = {'uk': [], 'us': []}, []
for (w, acc), j in sorted(rows.items()):
    key = f'{acc}:{w}'
    good = (j['ok'] or loose(j['heard']) == loose(w) or key in extra_ok) and key not in reject
    if good: ship[acc].append(slug(w))
    else: review.append((acc, w, j['heard'], round(difflib.SequenceMatcher(None, loose(w), loose(j['heard'])).ratio(), 2)))
print('ship', {k: len(v) for k, v in ship.items()}, 'review', len(review))
json.dump(review, open('review.json', 'w'), indent=0, ensure_ascii=False)
if '--write' in sys.argv:
    for acc in ship:
        os.makedirs(f'{APP}/{acc}', exist_ok=True)
        for old in glob.glob(f'{APP}/{acc}/*.mp3'):
            if os.path.basename(old)[:-4] not in ship[acc]: os.remove(old)
    def conv(t):
        acc, s = t
        subprocess.run(['ffmpeg', '-loglevel', 'error', '-y', '-i', f'wav/{acc}/{s}.wav', '-ac', '1', '-ar', '24000',
                        '-b:a', '40k', '-c:a', 'libmp3lame', '-map_metadata', '-1', f'{APP}/{acc}/{s}.mp3'], check=True)
    with ThreadPoolExecutor(4) as ex: list(ex.map(conv, [(a, s) for a in ship for s in ship[a]]))
    json.dump({k: sorted(v) for k, v in ship.items()}, open(f'{APP}/index.json', 'w'), separators=(',', ':'))
    print('written')
