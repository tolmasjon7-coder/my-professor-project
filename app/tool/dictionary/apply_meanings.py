"""Put the rewritten learner meanings into assets/dictionary/wordnet.txt.gz.

Usage (from app/): python3 tool/dictionary/apply_meanings.py [meanings.jsonl.gz]

WordNet explains words for linguists. The meanings of the common words were
written again for learners and are kept in tool/dictionary/meanings.jsonl.gz,
one word per line: {"w": word, "s": [{"p", "d", "e", "y", "x"}, ...]} (part of
speech, definition, examples, synonyms, opposites), most frequent meaning
first. An entry replaces the word's WordNet entry; words WordNet lacks
("because", "during", "media") are added.

tool/dictionary/thesaurus.jsonl.gz (same format, apply it second) does this
for the IELTS words: the app opens their own IELTS entry and uses these
meanings, synonyms and opposites on the Thesaurus page only, so meanings
added there need no example.
"""
import gzip
import json
import sys

ASSET = 'assets/dictionary/wordnet.txt.gz'
IPA = 'assets/dictionary/ipa.txt.gz'
SOURCE = sys.argv[1] if len(sys.argv) > 1 else 'tool/dictionary/meanings.jsonl.gz'

# WordNet headwords that are misspelt, and descriptions that are no headwords.
RENAME = {
    "one one's coattails": "on one's coattails",
    'have-to doe with': 'have to do with',
    'rachet up': 'ratchet up',
    'carry-the can': 'carry the can',
    'car-mechanic': 'car mechanic',
    'cross examine': 'cross-examine',
    'double-bass': 'double bass',
    'give the once over': 'give the once-over',
    'give-up the ghost': 'give up the ghost',
    'scot free': 'scot-free',
    'tv-antenna': 'TV antenna',
    'vase-fine': 'vase vine',
    'anno domini': 'Anno Domini',
    'before christ': 'before Christ',
    'go dutch': 'go Dutch',
    'id card': 'ID card',
    'on the qt': 'on the QT',
    'scotch tape': 'Scotch tape',
    'take the fifth': 'take the Fifth',
    'to a t': 'to a T',
}
# Names and abbreviations that are written with capital letters.
RENAME |= {w.lower(): w for w in '''A-OK Adam-and-Eve Adonis AI Airbus al-Fatah al-Jihad al-Qa'ida al-Qaeda al-Qaida al-Qur'an Angelus Anjou anti-American
anti-Catholicism anti-Semite anti-Semitic anti-Semitism Apache AR Argentine AWOL Bartlett Bastille BBS Benedictine Berlin
Bluetooth BM Bolivia bridged-T C-note CCC cDNA Christ Christian Ci Collins Corinthian CV CX dB Dec Delft DJ Doric Dr Drosophila
Easter El EQ Escherichia Ethernet Etna Euclidean EV Excellency Fabian fair-maids-of-France fMRI ft-L Fuji Geneva Geordie Gilbert
Google Highness Hotspur Ibn-Sina IC II III IL iPod IRA IV IX J Jr. Kabbalah kHz kV kW kW-hr Lenten Levis LIV LV Macon Manhattan Ms
Marseille marvel-of-Peru mid-Atlantic mRNA mV Nazi Negro neo-Darwinian neo-Darwinism Neolithic Newmarket non-Catholic non-Jew non-U
Nordic off-Broadway Oreo OTC out-Herod Oxford Pentecostal pH pre-Christian pre-Columbian pre-Jurassic pre-Socratic pride-of-India
Protestant Quaker quasi-NGO Raj Rh-negative Rh-positive Roman S-shaped Sherlock Siamese Sodom Sr. sub-Saharan three-D tRNA TV
U-drive U-turn un-American V-shaped Velcro VI Victorian VII VIII Waterloo Welsh X-ray XC XII XIII XIX XL XV XXI'''.split()}
DROP = {
    'shall-flower', 'ball over', 'out in', 'create by mental act', 'create from raw material',
    'create from raw stuff', 'create mentally', 'create verbally', 'displaying incompetence',
    'cross question', 'make vibrant sounds', 'matt-up', 'travel purposefully', 'travel rapidly',
}


def clean(items):
    return list(dict.fromkeys(RENAME.get(x, x) for x in items if x not in DROP))


def field(items):
    for x in items:
        assert not set(x) & set('|~\t\n'), x
    return '~'.join(items)


with gzip.open(ASSET, 'rt', encoding='utf-8') as f:
    lines = {l.split('\t', 1)[0]: l.rstrip('\n') for l in f}
new = 0
with gzip.open(SOURCE, 'rt', encoding='utf-8') as f:
    for row in f:
        o = json.loads(row)
        o['w'] = RENAME.get(o['w'], o['w'])
        if o['w'] in DROP:
            continue
        new += o['w'] not in lines
        lines[o['w']] = '\t'.join([o['w']] + [
            '|'.join([s['p'], field([s['d']]), field(s['e']), field(clean(s['y'])), field(clean(s['x']))])
            for s in o['s']])
for old, right in RENAME.items():
    if old in lines:
        rest = lines.pop(old).split('\t', 1)[1]
        lines.setdefault(right, f'{right}\t{rest}')
for h in DROP:
    lines.pop(h, None)
for h, l in lines.items():  # the same corrections where they are synonyms
    senses = [x.split('|') for x in l.split('\t')[1:]]
    if any(w in RENAME or w in DROP for x in senses for k in (3, 4) for w in x[k].split('~')):
        for x in senses:
            x[3], x[4] = ('~'.join(clean(x[k].split('~'))) for k in (3, 4))
        lines[h] = '\t'.join([h] + ['|'.join(x) for x in senses])
with gzip.open(IPA, 'rt', encoding='utf-8') as f:
    ipa = {l.split('\t', 1)[0]: l.rstrip('\n') for l in f}
for old, right in RENAME.items():
    if old in ipa:
        ipa.setdefault(right, right + '\t' + ipa.pop(old).split('\t', 1)[1])
        ipa.pop(old, None)
for h in DROP:
    ipa.pop(h, None)
with open(IPA, 'wb') as f:
    f.write(gzip.compress(''.join(l + '\n' for l in ipa.values()).encode('utf-8'), 9, mtime=0))
keys = sorted(lines, key=lambda h: (h.lower(), h))
data = ''.join(lines[k] + '\n' for k in keys).encode('utf-8')
with open(ASSET, 'wb') as f:
    f.write(gzip.compress(data, 9, mtime=0))
print(len(keys), 'headwords,', new, 'new')
