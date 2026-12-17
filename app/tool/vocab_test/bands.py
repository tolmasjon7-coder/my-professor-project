"""Rank English word families by frequency (wordfreq data, CC BY-SA) and cut them into 1,000-family bands."""
import json, re, collections
from nltk.corpus import wordnet as wn
import wordfreq

forms = wordfreq.top_n_list('en', 80000)
POS = [wn.NOUN, wn.VERB, wn.ADJ, wn.ADV]

def proper(lemma):
    syn = wn.synsets(lemma)
    return bool(syn) and all(all(l.name()[0].isupper() for l in s.lemmas() if l.name().lower() == lemma) for s in syn)

parent = {}
def find(x):
    while parent.setdefault(x, x) != x:
        parent[x] = parent[parent[x]]; x = parent[x]
    return x
def union(a, b):
    ra, rb = find(a), find(b)
    if ra != rb: parent[max(ra, rb, key=len)] = min(ra, rb, key=len)

freq = collections.Counter(); lemma_of = {}
for i, f in enumerate(forms):
    if not re.fullmatch(r"[a-z]+", f): continue
    lemmas = {wn.morphy(f, p) for p in POS} - {None}
    if lemmas:
        lemma = min(lemmas, key=lambda l: (len(l), l))
        if proper(lemma): continue
    elif i < 3000: lemma = f
    else: continue
    lemma_of[f] = lemma
    freq[lemma] += wordfreq.word_frequency(f, 'en')
    find(lemma)

lemmas = set(freq)
for l in lemmas:
    for s in wn.synsets(l):
        for le in s.lemmas():
            if le.name() != l: continue
            rel = [r.name() for r in le.derivationally_related_forms()] + [p.name() for p in le.pertainyms()]
            for r in rel:
                if r in lemmas and r[:4] == l[:4] and r != l: union(l, r)

fam = collections.defaultdict(list)
for l in lemmas: fam[find(l)].append(l)
fams = sorted(fam.items(), key=lambda kv: -sum(freq[m] for m in kv[1]))
out = []
for rank, (head, members) in enumerate(fams):
    members.sort(key=lambda m: -freq[m])
    out.append({'band': rank // 1000 + 1, 'rank': rank + 1, 'head': head, 'members': members[:8]})
json.dump(out, open('families.json', 'w'))
print(len(out), 'families')
for b in (1, 4, 6, 8, 10, 12):
    print(b, [f['head'] for f in out if f['band'] == b][::97][:10])
