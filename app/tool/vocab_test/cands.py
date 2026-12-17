import json, random
from nltk.corpus import wordnet as wn
fams = json.load(open('families.json'))
random.seed(11)
PN = {'n': 'noun', 'v': 'verb', 'a': 'adjective', 's': 'adjective'}
for band in range(1, 13):
    pool = []
    for f in fams:
        if f['band'] != band: continue
        h = f['head']
        if not h.isalpha() or len(h) < (3 if band < 3 else 4): continue
        pos = sorted({PN[s.pos()] for s in wn.synsets(h) if s.pos() in PN and any(l.name() == h for l in s.lemmas())})
        if not pos: continue
        pool.append({'word': h, 'rank': f['rank'], 'family': f['members'], 'wordnet_pos': pos})
    pick = random.sample(pool, min(len(pool), 60 if band > 2 else 30))
    json.dump(sorted(pick, key=lambda x: x['rank']), open(f'candidates_band_{band}.json', 'w'), indent=1)
    print(band, len(pool), len(pick))
