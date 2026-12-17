"""Check vocabulary-size test items. Usage: python3 validate.py out/band_5.json [...]"""
import json, re, sys
NEED = {1: 12, 2: 12}
def need(b): return NEED.get(b, 25)
errors = 0
def err(m):
    global errors; errors += 1; print('ERROR', m)
for path in sys.argv[1:]:
    d = json.load(open(path)); band = d['band']
    cands = {c['word']: c for c in json.load(open(f'candidates_band_{band}.json'))}
    items = d['items']
    if len(items) != need(band): err(f'{path}: {len(items)} items, need {need(band)}')
    seen = set()
    for it in items:
        w = it.get('word', '?'); tag = f'{path}:{w}'
        for k in ('word', 'pos', 'sentence', 'answer', 'distractors'):
            if k not in it: err(f'{tag}: missing {k}')
        if w not in cands: err(f'{tag}: not a candidate of band {band}')
        if w in seen: err(f'{tag}: duplicate')
        seen.add(w)
        if it.get('pos') not in ('noun', 'verb', 'adjective'): err(f'{tag}: pos must be noun/verb/adjective')
        s = it.get('sentence', '')
        if not re.search(r'\b' + re.escape(w[:max(3, len(w) - 2)]), s, re.I): err(f'{tag}: sentence does not show the word')
        if len(s.split()) > 12: err(f'{tag}: sentence longer than 12 words')
        if not s.endswith('.'): err(f'{tag}: sentence must end with a full stop')
        opts = [it.get('answer', '')] + list(it.get('distractors', []))
        if len(it.get('distractors', [])) != 3: err(f'{tag}: need exactly 3 distractors')
        if len({o.lower().strip() for o in opts}) != 4: err(f'{tag}: options are not distinct')
        fam = set(cands.get(w, {}).get('family', [])) | {w}
        for o in opts:
            if not o or o != o.strip() or o.endswith('.'): err(f'{tag}: bad option {o!r}')
            if len(o.split()) > 9: err(f'{tag}: option too long {o!r}')
            for m in fam:
                if len(m) > 3 and re.search(r'\b' + re.escape(m), o, re.I): err(f'{tag}: option uses the word itself {o!r}')
        lens = [len(o.split()) for o in opts]
        if max(lens) - min(lens) > 4: err(f'{tag}: option lengths differ too much {lens}')
print('errors:', errors)
sys.exit(1 if errors else 0)
