"""Build assets/dictionary/cefr_list.tsv from the open CEFR lists and set the
level of every vocabulary entry from them.

Sources (see assets/dictionary/CEFR_LISTS_LICENSE.txt):
  - CEFR-J Wordlist 1.5 (Yukio Tono, Tokyo University of Foreign Studies), A1-B2
  - Octanove Vocabulary Profile C1/C2 1.0 (Octanove Labs, CC BY-SA 4.0)
from https://github.com/openlanguageprofiles/olp-en-cefrj

Usage: python3 tool/levels/build_levels.py <path to olp-en-cefrj checkout>

Each entry gets "level" and "levelSource":
  "CEFR-J" / "Octanove"  the word (with its part of speech if possible) is in the list
  "derived"              a phrase: the level of its hardest listed word
  "estimate"             not in the lists: the entry's own estimate is kept
"""
import csv, glob, json, re, sys
from pathlib import Path

ORDER = ['A1', 'A2', 'B1', 'B2', 'C1', 'C2']
IGNORE = set('''a an the of to in on at for by with from and or but as be is are was were been
being it its this that these those than somebody something someone sb sth one one's somebody's
something's your his her their our my about into over up out not no do does did have has had can
will would should may might must more most very so such'''.split())

def load(src):
    lists = {}
    for name, f in (('CEFR-J', 'cefrj-vocabulary-profile-1.5.csv'),
                    ('Octanove', 'octanove-vocabulary-profile-c1c2-1.0.csv')):
        for r in csv.DictReader(open(Path(src) / f, encoding='utf-8-sig')):
            for h in r['headword'].split('/'):
                h = h.strip().lower()
                if h:
                    lists.setdefault((h, r['pos'].strip()), (r['CEFR'].strip(), name))
    return lists

def lemmas(t):
    out = [t]
    for suf, rep in (('ies', 'y'), ('es', ''), ('s', ''), ('ied', 'y'), ('ed', ''), ('ed', 'e'),
                     ('ing', ''), ('ing', 'e'), ('er', ''), ('est', ''), ('ly', '')):
        if t.endswith(suf) and len(t) - len(suf) >= 3:
            out.append(t[:-len(suf)] + rep)
    if len(t) > 4 and t[-3] == t[-4] and t.endswith(('ed', 'ing')):
        out.append(t[:-3] if t.endswith('ed') else t[:-4])
    return out

def main(src):
    lists = load(src)
    by_word = {}
    for (h, p), v in lists.items():
        cur = by_word.get(h)
        if cur is None or ORDER.index(v[0]) < ORDER.index(cur[0]):
            by_word[h] = v
    rows = sorted(f'{h}\t{p}\t{l}\t{s}' for (h, p), (l, s) in lists.items())
    Path('assets/dictionary/cefr_list.tsv').write_text('\n'.join(rows) + '\n', encoding='utf-8')

    def word_level(t):
        for l in lemmas(t):
            if l in by_word:
                return by_word[l]
        return None

    counts = {}
    for f in sorted(glob.glob('assets/content/vocabulary/*.json')):
        data = json.load(open(f, encoding='utf-8'))
        for t in data['topics']:
            for w in t['words']:
                h, pos = w['word'].lower(), w['pos'].split()[0]
                found = lists.get((h, pos)) or by_word.get(h)
                if found:
                    level, source = found
                elif ' ' in h or '-' in h:
                    toks = [x for x in re.findall(r"[a-z][a-z']*", h) if x not in IGNORE]
                    levels = [word_level(x) for x in toks]
                    if toks and all(levels):
                        level = max((x[0] for x in levels), key=ORDER.index)
                        source = 'derived'
                    else:
                        level, source = w.get('level') or 'C2', 'estimate'
                else:
                    level, source = w.get('level') or 'C2', 'estimate'
                w['level'], w['levelSource'] = level, source
                counts[source] = counts.get(source, 0) + 1
        with open(f, 'w', encoding='utf-8') as out:
            json.dump(data, out, ensure_ascii=False, indent=2)
            out.write('\n')
    print('list rows', len(rows), 'entries', counts)

if __name__ == '__main__':
    main(sys.argv[1])
