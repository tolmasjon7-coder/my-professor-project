"""List the dictionary sentences that still need recordings, for
recording/ex_phrases_<batch>.json on the audio-packs branch.

Usage: python3 list_sentences.py <wordnet.txt.gz> <audio branch checkout> <out.json> [<out dir with our sentences> t000 t064]
"""
import glob, gzip, json, os, sys


def fnv64(s):
    h = 0xcbf29ce484222325
    for b in s.encode('utf-8'):
        h = ((h ^ b) * 0x100000001b3) & 0xFFFFFFFFFFFFFFFF
    return f'{h:016x}'


def ids(e):
    """Ids a recording can have (see AudioPacks.phraseIds in the app)."""
    forms = [e] + ([e[:-1]] if e.endswith('.') else [])
    return {fnv64(x) for f in forms for x in (f, f[0].lower() + f[1:]) if f}


wn, branch, dst, *rest = sys.argv[1:]
only = None
if rest:
    d, a, b = rest
    only = {json.loads(l).get('ex') for f in glob.glob(f'{d}/*.jsonl')
            if a <= os.path.basename(f)[:4] <= b for l in open(f, encoding='utf-8')}
shown = dict.fromkeys(e for line in gzip.open(wn, 'rt', encoding='utf-8')
                      for s in line.rstrip('\n').split('\t')[1:]
                      if len(p := s.split('|')) == 5 for e in p[2].split('~') if e)
tried = set()
for f in glob.glob(f'{branch}/recording/*phrases*.json'):
    if os.path.abspath(f) != os.path.abspath(dst):
        tried |= {r[0] for r in json.load(open(f, encoding='utf-8'))}
rows = []
for e in shown:
    if only is None or e in only:
        i = fnv64(e)
        if not ids(e) & tried:
            rows.append([i, e, e])
json.dump(rows, open(dst, 'w', encoding='utf-8'), ensure_ascii=False)
print(len(shown), 'sentences shown;', len(rows), 'to record')
