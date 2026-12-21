"""Write WordNet's example sentences like sentences.

WordNet prints its examples without capitals and full stops ("she grumbles
when she feels overworked"). Whole sentences (a finite verb with a subject,
found with spaCy) get a capital letter and a full stop; phrases ("an oil
baron") stay as they are, as in other dictionaries. The app finds recordings
made from the old spelling too (AudioPacks.phraseIds).

Usage: python3 tidy_examples.py <wordnet.txt.gz> <examples.jsonl.gz> <new.txt.gz>
Needs spacy and en_core_web_sm. Running it again changes nothing.
"""
import gzip, json, sys
import spacy

FINITE = {'VBD', 'VBP', 'VBZ', 'MD'}


def is_sentence(doc):
    # commands: "Don't pay him any mind", "Check out the engine"
    if doc.text.lower().startswith(("don't ", 'do not ', "let's ", 'please ')):
        return True
    if doc[0].tag_ == 'VB' and doc[0].dep_ == 'ROOT' and doc.text[0].isupper():
        return True
    for root in (t for t in doc if t.head == t):
        verbs = [root] + [c for c in root.children if c.dep_ in ('aux', 'auxpass')]
        subject = any(c.dep_ in ('nsubj', 'nsubjpass', 'csubj', 'csubjpass', 'expl')
                      for c in root.children)
        if subject and any(v.tag_ in FINITE for v in verbs):
            return True
    return False


def main(src, examples, dst):
    ours = {json.loads(l)['ex'] for l in gzip.open(examples, 'rt', encoding='utf-8')}
    lines = gzip.open(src, 'rt', encoding='utf-8').read().split('\n')
    old = dict.fromkeys(e for l in lines for s in l.split('\t')[1:]
                        if len(f := s.split('|')) == 5
                        for e in f[2].split('~') if e and e not in ours)
    nlp = spacy.load('en_core_web_sm', disable=['ner', 'lemmatizer'])
    new = {}
    for e, doc in zip(old, nlp.pipe(old, batch_size=512, n_process=3)):
        end = e[-1] in '.!?'
        if end or is_sentence(doc):
            t = e[0].upper() + e[1:]
            new[e] = t if end or t.endswith(('"', "'", ',', ':', ';')) else t + '.'
    out = []
    for l in lines:
        head, *senses = l.split('\t')
        for k, s in enumerate(senses):
            f = s.split('|')
            if len(f) == 5 and f[2]:
                f[2] = '~'.join(dict.fromkeys(new.get(e, e) for e in f[2].split('~')))
                senses[k] = '|'.join(f)
        out.append('\t'.join([head, *senses]))
    with open(dst, 'wb') as raw, gzip.GzipFile(fileobj=raw, mode='wb', compresslevel=9, mtime=0) as g:
        g.write('\n'.join(out).encode('utf-8'))
    print(len(old), 'examples from WordNet;', sum(a != b for a, b in new.items()), 'tidied')


if __name__ == '__main__':
    main(*sys.argv[1:4])
