"""Build assets/dictionary/ipa.txt.gz: British and American IPA for every
general-dictionary headword, written the way learner's dictionaries write it
(/ˈmɜːmə/, /ˈmɜːrmər/: stress mark before the stressed syllable, no stress on
one-syllable words).

Sources, in order:
  1. the misaki pronunciation lexicons (Apache 2.0; gold, then silver) - the
     lexicons made for the Kokoro voices used for the app's recordings;
  2. for phrases and hyphenated words, the same lexicons word by word;
  3. eSpeak NG (the phonemiser the recordings were made with) for the rest.

Usage (with a Python that has phonemizer + espeakng_loader installed):
  python build_ipa.py <misaki data dir> <wordnet.txt.gz> <out ipa.txt.gz>
Output lines: headword TAB uk TAB us; a field with several pronunciations by
part of speech reads "noun=…;verb=…".
"""
import gzip, json, os, re, sys

sys.path.insert(0, f'{os.path.dirname(os.path.abspath(__file__))}/../audio')
from spoken import WORDS, numerals

MISAKI = {'A': 'eɪ', 'I': 'aɪ', 'W': 'aʊ', 'Y': 'ɔɪ', 'ʤ': 'dʒ', 'ʧ': 'tʃ',
          'ᵊ': 'ə', 'ᵻ': 'ɪ', 'ɐ': 'ə'}
VOWELS = ['aɪ', 'aʊ', 'eɪ', 'oʊ', 'əʊ', 'ɔɪ', 'ɪə', 'eə', 'ʊə', 'iː', 'uː', 'ɑː',
          'ɔː', 'ɜː', 'i', 'u', 'ɪ', 'ʊ', 'e', 'æ', 'ʌ', 'ɒ', 'ə', 'ɑ', 'ɔ', 'ɜ', 'o',
          'a']
CONS2 = ['tʃ', 'dʒ']
ONSETS = {(c,) for c in 'p b t d k ɡ f v θ ð s z ʃ ʒ h tʃ dʒ m n l r w j'.split()} | {
    tuple(o.split()) for o in '''p l|p r|p j|b l|b r|b j|t r|t w|t j|d r|d w|d j|k l|k r|k w|k j|ɡ l|ɡ r|ɡ w|ɡ j
f l|f r|f j|θ r|θ w|θ j|v j|s l|s w|s m|s n|s p|s t|s k|s f|s j|ʃ r|m j|n j|h j|l j
s p l|s p r|s t r|s k r|s k w|s p j|s t j|s k j|s k l|z j'''.replace('|', '\n').split('\n') if o.strip()}


# Words spelt the same but said differently in different meanings of the
# same part of speech: the lexicons give only one, so both are listed here.
OVERRIDES = {
    'lead': ('to guide=liːd;the metal=led', 'to guide=liːd;the metal=led'),
    'bass': ('music=beɪs;the fish=bæs', 'music=beɪs;the fish=bæs'),
    'row': ('a line, to row a boat=rəʊ;an argument=raʊ', 'a line, to row a boat=roʊ;an argument=raʊ'),
    'wound': ('an injury=wuːnd;past of wind=waʊnd', 'an injury=wuːnd;past of wind=waʊnd'),
    'tear': ('from the eye=tɪə;to rip=teə', 'from the eye=tɪr;to rip=ter'),
    'bow': ('to bend, front of a ship=baʊ;a weapon, a knot=bəʊ', 'to bend, front of a ship=baʊ;a weapon, a knot=boʊ'),
    # entries that hold both a capitalised and a plain word
    'august': ('the month=ˈɔːɡəst;impressive=ɔːˈɡʌst', 'the month=ˈɔːɡəst;impressive=ɔːˈɡʌst'),
    'polish': ('to make shine=ˈpɒlɪʃ;of Poland=ˈpəʊlɪʃ', 'to make shine=ˈpɑːlɪʃ;of Poland=ˈpoʊlɪʃ'),
    'xi': ('Greek letter=ksaɪ;eleven=ɪˈlevən', 'Greek letter=zaɪ;eleven=ɪˈlevən'),
    'sow': ('to plant seeds=səʊ;a female pig=saʊ', 'to plant seeds=soʊ;a female pig=saʊ'),
}


LETTERS = {
    'uk': 'eɪ biː siː diː iː ef dʒiː eɪtʃ aɪ dʒeɪ keɪ el em en əʊ piː kjuː ɑː es tiː juː viː ˈdʌbljuː eks waɪ zed'.split(),
    'us': 'eɪ biː siː diː iː ef dʒiː eɪtʃ aɪ dʒeɪ keɪ el em en oʊ piː kjuː ɑːr es tiː juː viː ˈdʌbəljuː eks waɪ ziː'.split(),
}


def spell(word, acc):
    """An initialism said letter by letter: MOT -> ˌem əʊ ˈtiː."""
    names = [LETTERS[acc][ord(c) - 65] for c in word]
    names = [n.replace('ˈ', '') for n in names]
    if len(names) > 1:
        names[:-1] = ['ˌ' + n for n in names[:-1]]
        names[-1] = 'ˈ' + names[-1]
    return ' '.join(names)


def tokens(s):
    out, i = [], 0
    while i < len(s):
        for t in VOWELS + CONS2:
            if s.startswith(t, i):
                out.append(t); i += len(t); break
        else:
            out.append(s[i]); i += 1
    return out


def is_vowel(t):
    return t in VOWELS


def tidy(raw, accent, spelling):
    """misaki/eSpeak notation -> learner's-dictionary IPA for one word."""
    s = raw.strip()
    for a, b in MISAKI.items():
        s = s.replace(a, b)
    s = s.replace('O', 'oʊ').replace('Q', 'əʊ')
    s = s.replace('ɚ', 'əɹ').replace('ɝ', 'ɜɹ')
    s = s.replace('ɡ', 'ɡ').replace('g', 'ɡ').replace('ʔ', 't')
    s = re.sub(r'ɛ(?!ː)', 'e', s)
    s = s.replace('ɛː', 'eə')
    s = s.replace('ɾ', 'd' if ('d' in spelling and 't' not in spelling) else 't')
    if accent == 'uk':
        s = re.sub(r'a(?![ɪʊ])', 'æ', s)
        s = s.replace('iə', 'ɪə')
        s = s.replace('ɹ', 'r')
    else:
        s = s.replace('əʊ', 'oʊ')
        s = re.sub(r'ɜː?ɹ?', 'ɜːr', s)
        s = s.replace('əɹ', 'ər').replace('ɹ', 'r')
        s = re.sub(r'ɑ(?!ː)', 'ɑː', s)
        s = re.sub(r'ɔ(?![ːɪ])', 'ɔː', s)
        # long i/u where stressed (misaki and eSpeak mark the vowel itself)
        s = re.sub(r'([ˈˌ])i(?!ː)', r'\1iː', s)
        s = re.sub(r'([ˈˌ])u(?!ː)', r'\1uː', s)
        if sum(1 for t in tokens(s) if is_vowel(t)) == 1:
            s = re.sub(r'i(?!ː)', 'iː', s); s = re.sub(r'(?<![aoə])u(?!ː)', 'uː', s)
    s = s.replace('ːː', 'ː')
    s = stress(s)
    if accent == 'us':
        # minority variants of the American lexicon -> the usual pronunciation
        s = re.sub(r'h([ˈˌ]?)w', r'\1w', s)                      # hw-heel
        if re.search(r'[aeiou]rl', spelling):
            s = re.sub(r'ɜːrə([ˈˌ]?)l', r'ɜːr\1l', s)            # wor-uld
        if 'mph' in spelling:
            s = re.sub(r'mp([ˈˌ]?)f', r'm\1f', s)                # am-p-phibian
        if re.search(r'ns[tk]', spelling):
            s = re.sub(r'nz([ˈˌ]?[tk])', r'ns\1', s)             # in-z-tall
    return s


def stress(s):
    toks = tokens(s)
    marks = [t for t in toks if t in 'ˈˌ']
    vowels = sum(1 for t in toks if is_vowel(t))
    if vowels <= 1:
        return ''.join(t for t in toks if t not in 'ˈˌ')
    if 'ˈ' not in marks and 'ˌ' in marks:
        k = toks.index('ˌ'); toks[k] = 'ˈ'
    # move each mark from before its vowel to before the syllable's onset
    out = []
    i = 0
    plain = []          # tokens without marks, with mark positions
    pending = {}
    for t in toks:
        if t in 'ˈˌ':
            pending[len(plain)] = t
        else:
            plain.append(t)
    result = list(plain)
    inserts = []
    for pos, mark in pending.items():
        # pos is the index of the token the mark stood before
        v = pos
        while v < len(plain) and not is_vowel(plain[v]):
            v += 1
        start = v
        while start > 0 and not is_vowel(plain[start - 1]):
            start -= 1
        cluster = plain[start:v]
        best = v
        for k in range(len(cluster) + 1):
            if k == 0 or tuple(cluster[len(cluster) - k:]) in ONSETS:
                best = v - k
        if start == 0:
            best = 0
        inserts.append((best, mark))
    for p, m in sorted(inserts, reverse=True):
        result.insert(p, m)
    return ''.join(result)


def main(mdir, wn_path, out_path):
    lex = {}
    for acc, files in (('uk', ['gb_gold', 'gb_silver']), ('us', ['us_gold', 'us_silver'])):
        data = [json.load(open(f'{mdir}/{f}.json', encoding='utf-8')) for f in files]
        d = {}
        for one in data:
            for k, v in one.items():
                d.setdefault(k, v)
        # "Bed" may stand in for "bed" only when there is no "bed" itself
        for one in data:
            for k, v in one.items():
                d.setdefault(k.lower(), v)
        lex[acc] = d

    heads = [l.split('\t', 1)[0] for l in gzip.open(wn_path, 'rt', encoding='utf-8')]

    gold = {acc: json.load(open(f'{mdir}/{f}.json', encoding='utf-8'))
            for acc, f in (('uk', 'gb_gold'), ('us', 'us_gold'))}

    def acronym_said_as_word(word, acc):
        # the lexicon keeps real ones (NATO); "MOT" there is only "mot" again
        g = gold[acc]
        d = lambda v: v.get('DEFAULT') if isinstance(v, dict) else v
        return word in g and d(g[word]) != d(g.get(word.lower()))

    # Slips in the lexicons, found by comparing with independent dictionaries
    # (tool/audio/pronunciation_diff.py): word TAB accent TAB IPA.
    fixed = {}
    for l in open(f'{os.path.dirname(__file__)}/ipa_overrides.tsv', encoding='utf-8'):
        w, a, p = l.rstrip('\n').split('\t')
        fixed[(w, a)] = p

    def from_lex(word, acc):
        if (word, acc) in fixed:
            return {'': fixed[(word, acc)]}
        if re.fullmatch(r'[A-Z]{2,5}', word) and word not in WORDS and not acronym_said_as_word(word, acc) \
                and not (len(word) >= 4 and word in gold[acc]):
            return {'': spell(word, acc)}
        v = lex[acc].get(word, lex[acc].get(word.lower()))
        if v is None:
            return None
        if isinstance(v, str):
            return {'': tidy(v, acc, word.lower())}
        names = {'NOUN': 'noun', 'VERB': 'verb', 'ADJ': 'adjective', 'ADV': 'adverb'}
        out = {}
        for k, x in v.items():
            if x and (k == 'DEFAULT' or k in names):
                out['' if k == 'DEFAULT' else names[k]] = tidy(x, acc, word.lower())
        if len(set(out.values())) == 1:
            out = {'': next(iter(out.values()))}
        return out or None

    todo = {'uk': [], 'us': []}
    result = {}
    for h in heads:
        for acc in ('uk', 'us'):
            r = from_lex(h, acc) if numerals(h) == h else None
            if r is None:
                parts = [p for p in re.split(r'[\s\-]+', numerals(h)) if p]
                got = [from_lex(p, acc) for p in parts]
                if len(parts) > 1 and all(got):
                    r = {'': ' '.join(g.get('', next(iter(g.values()))) for g in got)}
            if r is None:
                todo[acc].append(h)
            else:
                result[(h, acc)] = r

    # eSpeak for whatever the lexicons do not have, word by word
    from phonemizer.backend.espeak.wrapper import EspeakWrapper
    import espeakng_loader
    EspeakWrapper.set_library(espeakng_loader.get_library_path())
    EspeakWrapper.set_data_path(espeakng_loader.get_data_path())
    from phonemizer.backend import EspeakBackend
    for acc, lang in (('uk', 'en-gb'), ('us', 'en-us')):
        words = sorted({p for h in todo[acc] for p in re.split(r'[\s\-]+', numerals(h)) if p})
        words = [w for w in words if from_lex(w, acc) is None]
        be = EspeakBackend(lang, with_stress=True, preserve_punctuation=False)
        es = {}
        for i in range(0, len(words), 2000):
            chunk = words[i:i + 2000]
            for w, p in zip(chunk, be.phonemize(chunk, strip=True)):
                es[w] = tidy(p, acc, w.lower())
        for h in todo[acc]:
            parts = [p for p in re.split(r'[\s\-]+', numerals(h)) if p]
            bits = []
            for p in parts:
                g = from_lex(p, acc)
                bits.append(g.get('', next(iter(g.values()))) if g else es.get(p, ''))
            if all(bits):
                result[(h, acc)] = {'': ' '.join(bits)}

    def field(r):
        if not r:
            return ''
        if list(r) == ['']:
            return r['']
        return ';'.join(f'{k or "other"}={v}' for k, v in r.items())

    n = 0
    with gzip.open(out_path, 'wt', encoding='utf-8', compresslevel=9) as f:
        for h in heads:
            uk, us = field(result.get((h, 'uk'))), field(result.get((h, 'us')))
            if h in ('OR', 'IN'):  # Oregon, Indiana: not the words
                uk, us = spell(h, 'uk'), spell(h, 'us')
            if h in OVERRIDES:
                uk, us = OVERRIDES[h]
            if uk or us:
                f.write(f'{h}\t{uk}\t{us}\n'); n += 1
    print(f'{n} of {len(heads)} headwords have IPA')


if __name__ == '__main__':
    main(*sys.argv[1:4])
