"""Find words that the voice model (through eSpeak) pronounces differently from
the IPA the app shows, and write a list for recording/record_words2.py that has
them read from that IPA instead. Notation differences do not count: compared
are the consonants, the place of the main stress and the stressed vowel.

Words without a recording in LOG.jsonl.gz (if given) are added to the list.

  python tool/audio/pronunciation_diff.py WORDS.json OUT.json [LOG.jsonl.gz]
WORDS.json: [[text, slug, accent], ...] (recording/words2_general.json).
Needs a Python with kokoro_onnx (for its phonemiser); about a minute per 60,000.
"""
import gzip, json, os, re, sys
from multiprocessing import Pool

sys.path.insert(0, os.path.dirname(__file__))
from ipa_phonemes import conv
from spoken import numerals

LANG = {'uk': 'en-gb', 'us': 'en-us'}
V='aeiouɑɒɔəɛɜʌʊɪæɐɚɝᵻɨʉ'
def clean(s):
    s=re.sub(r'\([^)]*\)','',s.strip(' /'))
    for a,b in (('tʃ','C'),('ʧ','C'),('dʒ','J'),('ʤ','J'),('ɹ','r'),('ɾ','t'),('ɡ','g'),('ɫ','l'),('ʔ','t'),('̩',''),('ɚ','ər'),('ɝ','ɜr'),('ː',''),('.',''),('‿',''),('x','k'),('ç','h')): s=s.replace(a,b)
    return s
def cons(s,acc):
    s=re.sub(r'[ˈˌ \-]','',s); s=re.sub(rf'r(?![{V}])','',s); s=re.sub(rf'[{V}j]','',s)
    s=s.replace('ŋ','n').replace('nC','nʃ')
    if acc=='us': s=s.replace('d','t')
    return re.sub(r'(.)\1+',r'\1',s)
def main(s,acc):
    """consonants before the main stress's vowel, and that vowel"""
    if 'ˈ' not in s:
        s='ˈ'+s.replace('ˌ','')
    a,b=s.rsplit('ˈ',1) if False else s.split('ˈ',1)
    m=re.match(rf'([^{V}]*)([{V}]+)(r?)',b.replace('ˌ','').replace(' ',''))
    if not m: return None
    v=m[2]
    for x,y in (('ɛ','e'),('æ','a'),('ᵻ','ɪ'),('ɐ','ə'),('oʊ','O'),('əʊ','O'),('eɪ','E'),('aɪ','A'),('aʊ','W'),('ɔɪ','Y'),('iə','I'),('ɪə','I'),('eə','R')): v=v.replace(x,y)
    if acc=='us': v=v.replace('ɑ','ɔ').replace('ɒ','ɔ')
    return cons(a+m[1],acc),v[:1]
SAME=[set('iɪI'),set('uʊ'),set('ɔʊ'),set('eR'),set('ɔO')]
def eqv(a,b): return a==b or any(a in s and b in s for s in SAME)


tk = None

def differs(row):
    """The dictionary IPA to read instead, or None when the reading is right."""
    global tk
    if tk is None:
        from kokoro_onnx.tokenizer import Tokenizer
        tk = Tokenizer()
    text, acc, field = row
    o = clean(tk.phonemize(text, LANG[acc])); best = None
    for alt in [x.split('=')[-1] for x in field.split(';')]:
        s = clean(alt); bad = cons(s, acc) != cons(o, acc)
        A, O = s.split(' '), o.split(' ')
        if len(A) == len(O):
            for x, y in zip(A, O):
                if len(A) > 1 and 'ˈ' not in y:
                    continue  # small unstressed words
                p, q = main(x, acc), main(y, acc)
                bad = bad or bool(p and q and (p[0] != q[0] or not eqv(p[1], q[1])))
        if not bad:
            return None
        best = best or alt
    return best


if __name__ == '__main__':
    words = json.load(open(sys.argv[1]))
    ipa = {}
    for l in gzip.open('assets/dictionary/ipa.txt.gz', 'rt'):
        h, uk, us = l.rstrip('\n').split('\t')
        ipa.setdefault((h, 'uk'), uk); ipa.setdefault((h, 'us'), us)
    failed = set()
    if len(sys.argv) > 3:
        for l in gzip.open(sys.argv[3], 'rt'):
            j = json.loads(l)
            if not j['ok']:
                failed.add((j['word'], j['acc']))
    rows = [(t, a, ipa.get((t, a)) or '') for t, _, a in words]
    with Pool(4) as pool:
        diff = pool.map(differs, rows, 500)
    out = []
    for (text, slug, acc), (_, _, field), d in zip(words, rows, diff):
        if not d and field and (text, acc) in failed:
            d = field.split(';')[0].split('=')[-1]
        if d:
            out.append([numerals(text), slug, acc, conv(d, acc)])
    json.dump(out, open(sys.argv[2], 'w'), ensure_ascii=False)
    print(len(out), 'of', len(words), 'to be read from their IPA')
