"""Correct faults that WordNet's own texts came with. Run it last, after
add_examples.py and tidy_examples.py (those find a meaning by its original
definition).

* Definitions lost their quotations but kept the authors: "unequivocally
  detestable; ; ; ; - Edmund Burke". The leftovers go; "; North America" stays.
* Meanings listed twice in the same words become one.
* Misspelt words and broken sentences, listed below.

Usage: python3 tool/dictionary/tidy_texts.py     (rewrites wordnet.txt.gz)
It prints the examples whose wording changed (they need new recordings).
Running it again changes nothing.
"""
import gzip, re, sys

PATH = 'assets/dictionary/wordnet.txt.gz'

SPELLING = dict(x.split('>') for x in '''accusitive>accusative adhereing>adhering
ancts>acts apparantly>apparently arteriovenus>arteriovenous assassinators>assassins
backetball>basketball bahmins>brahmins capetbag>carpetbag capiscum>capsicum
centurey>century chinchona>cinchona chrosomal>chromosomal colonical>colonial
compnay>company congreation>congregation defering>deferring despit>despite
disabilites>disabilities dispossed>dispossessed distruction>destruction
doctorial>doctoral drizzing>drizzling embassadors>ambassadors
endxxeavor>endeavor equiping>equipping expres>express
flunitrazepan>flunitrazepam foreswearing>forswearing genetive>genitive
hydrolize>hydrolyze incomatibility>incompatibility lowset>low-set
luminence>luminance miror>mirror negociated>negotiated nucleous>nucleus
oponent>opponent overhal>overhaul policement>policemen praetorial>praetorian
pyrimid>pyramid rancourous>rancorous renegociate>renegotiate
renegociated>renegotiated rhymic>rhythmic sightsing>sight-sing
sightread>sight-read sluming>slumming smoothely>smoothly theives>thieves
timeing>timing torpedos>torpedoes tradititions>traditions
transfering>transferring transmiting>transmitting typoes>typos
theumy>rheumy unbiasgoted>unbiased unsuprised>unsurprised verbetrate>vertebrate'''.split())
WORD = re.compile(r'\b(' + '|'.join(SPELLING) + r')\b')

# Broken texts, by their full wording (after the spelling above).
TEXTS = {
    # examples
    'He exploit the new taxation system.': 'He exploited the new taxation system.',
    'Analysts content that the stock market is due for a technical rally.': 'Analysts contend that the stock market is due for a technical rally.',
    'at the time appointed (or the appointed time': 'at the time appointed (or the appointed time)',
    'He was in bondage to fear:; .': 'He was in bondage to fear.',
    'Ambulance drivers are paramedical to give emergency medical aid; .':
        'Paramedical staff give emergency medical aid on the way to the hospital.',
    'Compound leaves are composed of several lobes; .': 'Compound leaves are composed of several lobes.',
    'an fair penny': 'a fair penny',
    'Children are custosby-the-waymarily expected to be seen but not heard.':
        'Children are customarily expected to be seen but not heard.',
    "engraved the trophy cupt with the winner's": "engraved the trophy cup with the winner's name",
    'The storm left the drivewaylittered with sticks nd debris.':
        'The storm left the driveway littered with sticks and debris.',
    'an inner lahne': 'an inner lane',
    'long branched hairs on its legson which pollen collects':
        'long branched hairs on its legs on which pollen collects',
    'the hornof an anvil': 'the horn of an anvil',
    'the prosm disperses light': 'the prism disperses light',
    'the boat wasset adrift': 'the boat was set adrift',
    'long-toed;': 'long-toed',
    ';': '',
    # definitions
    'move to a better position in life or to a better job; "She ascended from a life of poverty to one of great':
        'move to a better position in life or to a better job',
    'capable of taking (gas, light, or liquids) into a solution; "an assimilative substance':
        'capable of taking (gas, light, or liquids) into a solution',
    'trade in in a bartering transaction': 'trade in a bartering transaction',
    'the state of being under the control of a force or influence or abstract power; he sought release from his bondage to Satana self freed from the bondage of time"':
        'the state of being under the control of a force or influence or abstract power',
    'select to play,sing, or dance a part in a play, movie, musical, opera, or ballet':
        'select to play, sing, or dance a part in a play, movie, musical, opera, or ballet',
    'of or pertaining to or characteristic of the ancient Greek and Roman cultures; "classical':
        'of or pertaining to or characteristic of the ancient Greek and Roman cultures',
    '(language) having the form used by ancient standard authors; "classical Greek':
        '(language) having the form used by ancient standard authors',
    'composed of more than one part; compound flower heads"': 'composed of more than one part',
    'close in; darkness enclosed him"': 'close in',
    'put together out of artificial or natural components or parts; He manufactured a popular cereal"':
        'put together out of artificial or natural components or parts',
    'expressions used when when two dice are thrown and both come up showing one spot':
        'expressions used when two dice are thrown and both come up showing one spot',
    'fixed or established especially by order or command; )': 'fixed or established especially by order or command',
    'deeply religious; H.L.Mencken': 'deeply religious',
    'utter with seeming casualness; drop names"': 'utter with seeming casualness',
    'spin,wind, or twist together': 'spin, wind, or twist together',
    'characterized by errors; not agreeing with a model or not following established rules; the wrong side of the road"':
        'characterized by errors; not agreeing with a model or not following established rules',
    'lacking substance or significance; a fragile claim to fame"': 'lacking substance or significance',
    'large large-footed North American hare; white in winter': 'large-footed North American hare; white in winter',
    'lacking in strength or firmness or resilience; G.K.Chesterton': 'lacking in strength or firmness or resilience',
    'a local branch where postal services are available"': 'a local branch where postal services are available',
    'the group -NO3': 'the group -NO2',
    'an announcement containing information about an event; "a notice of sale':
        'an announcement containing information about an event',
    'of or denoting a person who assists physicians and nurses or is trained physicians and nurses in their activities; ambulance drivers are paramedical personnel"':
        'of or denoting a person who is trained to assist physicians and nurses in their activities',
    'a small adhesive token stuck on a letter or package to indicate that that postal fees have been paid':
        'a small adhesive token stuck on a letter or package to indicate that postal fees have been paid',
    'focus once again; The physicist refocused the light beam"': 'focus once again',
    'arrange or or coil around': 'arrange or coil around',
    '''the commodities purchased from stores; women carrying home shopping didn't give me a second glance"''':
        'the commodities purchased from stores',
    'having a toe or toes of a specified kind; often used in combination; five-toed"':
        'having a toe or toes of a specified kind; often used in combination',
    'of or relating to or characteristic of Vietnam or its people or its language; the Vietnamese tonesVietnamese boat people"':
        'of or relating to or characteristic of Vietnam or its people or its language',
    '''fueled by wood; "a wood-burning stove\'''': 'fueled by wood',
    'of the distant or comparatively distant past; is': 'of the distant or comparatively distant past',
}


def spelled(text):
    text = re.sub(r'\s+', ' ', WORD.sub(lambda m: SPELLING[m[0]], text)).strip()
    return re.sub(r'(?<=\w) ([,;.!?:])(?=\s|$)', r'\1', text)


def definition(text):
    parts = [p.strip() for p in text.split(';')]
    text = '; '.join(p for p in parts if re.search(r'\w', p) and not re.match(r'[-–]+\s*[A-Z`(]', p))
    text = re.sub(r'\s*[:,]$', '', spelled(text))
    return TEXTS.get(text, text)


def example(text):
    text = spelled(text)
    return TEXTS.get(text, text)


def merged(senses):
    """One entry for meanings listed twice in the same words."""
    out = {}
    for s in senses:
        pos, text, *lists = s.split('|')
        have = out.setdefault((pos, text), [[], [], []])
        for old, new in zip(have, lists):
            old += [x for x in new.split('~') if x and x not in old]
    return ['|'.join([*k, *('~'.join(x) for x in v)]) for k, v in out.items()]


def main():
    changed, defs, out = {}, 0, []
    for line in gzip.open(PATH, 'rt', encoding='utf-8').read().split('\n'):
        head, *senses = line.split('\t')
        for k, s in enumerate(senses):
            f = s.split('|')
            assert len(f) == 5, line
            d = definition(f[1])
            assert d, (head, f[1])
            defs += d != f[1]
            f[1] = d
            new = []
            for e in f[2].split('~') if f[2] else []:
                n = example(e)
                if n != e:
                    changed[e] = n
                if n and n not in new:
                    new.append(n)
            f[2] = '~'.join(new)
            f[3] = '~'.join(x for x in f[3].split('~') if x != head)
            senses[k] = '|'.join(f)
        senses = merged(senses)
        out.append('\t'.join([head, *senses]))
    with open(PATH, 'wb') as raw, gzip.GzipFile(fileobj=raw, mode='wb', compresslevel=9, mtime=0) as g:
        g.write('\n'.join(out).encode('utf-8'))
    print(defs, 'definitions,', len(changed), 'examples corrected', file=sys.stderr)
    for a, b in changed.items():
        print(f'{a}\t{b}')


if __name__ == '__main__':
    main()
