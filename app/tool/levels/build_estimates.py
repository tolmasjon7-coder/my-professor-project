"""Write assets/dictionary/estimates.tsv and give the same levels to the
vocabulary entries and to the key words of the model answers.

A phrase is often harder than its words ("bottom out" is not A1), so phrases
and compounds that are in neither CEFR list get a level judged one by one:
tool/levels/estimates.txt, lines "B2: word; phrase; ...". The app shows them
as estimates. Words in the lists are never changed. tool/levels/added.txt does
the same for the words added to the general dictionary ("app", "in line with").

  python3 tool/levels/build_estimates.py     (after build_levels.py)
"""
import collections, glob, json

judged, added, twice = {}, set(), []
for path in ('tool/levels/estimates.txt', 'tool/levels/added.txt'):
    for line in open(path, encoding='utf-8'):
        level, _, items = line.strip().partition(': ')
        for item in items.split('; '):
            if judged.get(item, level) != level:
                twice.append((item, judged[item], level))
            judged[item] = level
            if 'added' in path:
                added.add(item)
assert not twice, twice

listed = {}
for line in open('assets/dictionary/cefr_list.tsv', encoding='utf-8'):
    f = line.rstrip('\n').split('\t')
    listed.setdefault(f[0], f[2])

answers = [json.load(open(f'assets/model_answers/task{n}.json', encoding='utf-8')) for n in (1, 2)]
key_words = [w for d in answers for a in d['answers'] for w in a['words']]
# Levels the answers came with are better than a judgement.
judged.update({w['word'].lower(): w['level'] for w in key_words
               if not w.get('estimated')})

entries, changed = {}, collections.Counter()
for path in sorted(glob.glob('assets/content/vocabulary/*.json')):
    data = json.load(open(path, encoding='utf-8'))
    for t in data['topics']:
        for w in t['words']:
            h = w['word'].lower()
            if h in judged and w['levelSource'] in ('derived', 'estimate'):
                changed['entries'] += w['level'] != judged[h]
                w['level'], w['levelSource'] = judged[h], 'estimate'
            entries[h] = w
    with open(path, 'w', encoding='utf-8') as out:
        json.dump(data, out, ensure_ascii=False, indent=2)
        out.write('\n')

table = {}
for w in key_words:
    h = w['word'].lower()
    if not w.get('estimated') or w.get('rareSense') or h in listed:
        continue
    if h in entries:
        level = entries[h]['level']
    else:
        level = table[h] = judged.get(h, 'C1')
    changed['key words'] += w['level'] != level
    w['level'] = level
table.update({h: judged[h] for h in added if h not in listed and h not in entries})
for n, d in zip((1, 2), answers):
    with open(f'assets/model_answers/task{n}.json', 'w', encoding='utf-8') as out:
        json.dump(d, out, ensure_ascii=False, separators=(',', ':'))
with open('assets/dictionary/estimates.tsv', 'w', encoding='utf-8') as out:
    out.write(''.join(f'{w}\t{table[w]}\n' for w in sorted(table)))
print(dict(changed), 'table', collections.Counter(table.values()))
