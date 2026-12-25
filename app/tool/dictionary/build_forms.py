"""Write assets/dictionary/forms.txt.gz: which entry a tapped word opens when
it is not simply the word itself ("earned" -> earn, "leaves" -> leaf).

Covers every word of the app's definitions, examples, collocations and usage
notes, plus WordNet's irregular forms. A form that is a word in its own right
in the CEFR lists ("limited", "glasses") keeps its own entry. IELTS entries
are always opened as they are, so they are not listed.

  python3 tool/dictionary/build_forms.py      (needs nltk with WordNet and
                                               wordfreq)
"""
import collections, glob, gzip, json, re
from nltk.corpus import wordnet as wn
from wordfreq import zipf_frequency

wn.ensure_loaded()
EXC = {p: dict(wn._exception_map[p]) for p in 'nva'}

# Listed as adjectives or nouns too, but in running text these are the verb.
VERB = set('''made found known given won built written done saw taken felt lost
paid used earned left kept held said seen shown grown thrown chosen spoken'''.split())
# Forms better served by their own entry.
KEEP = set('''best better worse worst born bound ground grounds wound thought
housing james lay united lower data media may might rent bore shot
according during evening broker flyer tanner collier mater
abiding accounting ageing aging alarming alluring appealing auspices belonging
biased blurred brethren briefing budding casing chilling clad coating
comforting compelling conflicting contented contrasting convincing daring
deserving determined dignified disadvantaged discerning disciplined
diversified dogged doomed engaging enlightening enticing esteemed fated
fleeting flooring footing forbidding forgiving harrowing horrified
illuminating insulting intervening jaded jagged laden landscaping lining
lodging mining mistaken molten outraged overgrown penetrating piercing
pressing prevailing promising railing recurring revolting rewarding rousing
salaried satisfying shrunken spirited stimulating storied structured stunted
sunken taxing touching towering trivia troubling trusting unified upsetting
versed welcoming wording networking martins pilates tees'''.split())
# Names, not plurals of the common word.
NAMES = set('''james wales mars alps ganges marseilles hermes hanks hayes hays
parsons watts welles dawes thebes pyrenees rockies canaries cocos bayes debs
raffles ceres ares evers'''.split())
# WordNet's list has the noun only.
FIX = {'relieves': 'relieve', 'does': 'do', 'has': 'have', 'was': 'be',
       'cannot': 'can', 'ought': 'ought to', 'per': 'per head',
       'others': 'other', 'apps': 'app', 'romans': 'roman', 'quakers': 'quaker', "let's": 'let'}
# Not plurals of "a", "hi", "u".
SKIP = set('as his its us this'.split())


def own_word(w, base):
    """More common than its base: uprising, wrestling (but not giving)."""
    return (w.endswith(('ing', 'ed')) and w in general and w not in VERB
            and not any(w in EXC[p] for p in EXC)
            and zipf_frequency(w, 'en') > zipf_frequency(base, 'en'))


general, plain, caps = {}, set(), set()
for line in gzip.open('assets/dictionary/wordnet.txt.gz', 'rt'):
    f = line.rstrip('\n').split('\t')
    general[f[0].lower()] = [x.split('|') for x in f[1:]]
    if f[0] == f[0].lower():
        plain.add(f[0])
    elif f[0].isupper():
        caps.add(f[0].lower())  # SOS, RES: not plurals
ielts, texts = set(), []
for path in glob.glob('assets/content/vocabulary/*.json'):
    for t in json.load(open(path))['topics']:
        for w in t['words']:
            ielts.add(w['word'].lower())
            texts += [w['definition'], w['example'], w.get('usage') or '']
            texts += w.get('extraExamples', []) + w['collocations'] + w['synonyms']
            for p in w.get('patterns', []):
                texts += [p['pattern'], p['example']]
            for s in w.get('senses', []):
                texts += [s['definition']] + s.get('examples', [])
for senses in general.values():
    for s in senses:
        texts += s[1:4]
for path in glob.glob('assets/model_answers/task*.json'):
    for a in json.load(open(path))['answers']:
        texts += [a['title'], a['task'], *a['paragraphs']]
        for w in a['words']:
            texts += [w['word'], w['meaning'], *w['synonyms'], *w['collocations']]
only_names = general.keys() - plain - caps - NAMES
listed = {l.split('\t')[0].lower() for l in open('assets/dictionary/cefr_list.tsv')}
known = lambda w: w in ielts or w in general

words = collections.Counter()
for t in texts:
    for w in re.findall(r"[^\W\d_]+(?:[-'’][^\W\d_]+)*", t):
        w = re.sub(r"['’]s$", '', w.lower())
        words[w] += 1
        for part in re.split(r"[-'’]", w):
            words[part] += 1
for p in EXC:
    for w in EXC[p]:
        words[w] += 0


def bases(w):
    """Base forms with an entry; the noun first for a plural, else the verb."""
    out = []
    for p in ('nva' if w.endswith('s') or w in EXC['n'] else 'vna'):
        # "laws" is only an entry as a name (Laws): look past it to "law".
        name = w in only_names
        for m in EXC[p].get(w) or (
                [m for m in wn._morphy(w, p) if m in plain]
                if name else [wn.morphy(w, p)]):
            if m and m != w and known(m) and m not in out:
                out.append(m)
    # An IELTS entry says more than a general one.
    return sorted(out, key=lambda m: m not in ielts and w not in EXC['n'])


out = {}
for w in words:
    if w in ielts or w in KEEP or w in SKIP or len(w) < 3:
        continue
    b = bases(w)
    if w in FIX:
        if known(FIX[w]):
            out[w] = FIX[w]
    elif b and (w not in general or w in VERB or w not in listed) and not own_word(w, b[0]):
        out[w] = b[0]
with gzip.open('assets/dictionary/forms.txt.gz', 'wb', 9) as f:
    f.write(''.join(f'{w}\t{out[w]}\n' for w in sorted(out)).encode())
print(len(out), 'forms')
