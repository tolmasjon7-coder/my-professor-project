"""Add our own example sentences to the general dictionary.

The sentences were written for this app, one meaning at a time, then edited
and audited (tool/dictionary/examples.jsonl.gz). Every meaning gets the sentence
that uses the headword itself first, then the WordNet examples. A headword with
neither (mostly rare spellings: hinderance) gets the sentence of the member of
the same meaning that is closest to it (hindrance).

Usage: python3 add_examples.py <wordnet.txt.gz> <examples.jsonl.gz> <new.txt.gz>
Running it again on its own output is safe: the sentences it adds are
recognised and replaced.
"""
import collections, difflib, gzip, hashlib, json, sys


def main(src, examples, dst):
    mine = collections.defaultdict(list)            # meaning id -> [(word, sentence)]
    ours = set()
    for line in gzip.open(examples, 'rt', encoding='utf-8'):
        o = json.loads(line)
        mine[o['id'].split('-')[0]].append((o['word'], o['ex']))
        ours.add(o['ex'])
    lines, stats, used = [], collections.Counter(), set()
    for line in gzip.open(src, 'rt', encoding='utf-8'):
        head, *senses = line.rstrip('\n').split('\t')
        for k, s in enumerate(senses):
            f = s.split('|')
            if len(f) != 5:
                continue
            stats['meanings'] += 1
            old = [x for x in f[2].split('~') if x and x not in ours]
            members = sorted({head.lower()} | {x.lower() for x in f[3].split('~') if x})
            sid = hashlib.md5(f'{f[0]}|{f[1]}|{"~".join(members)}'.encode()).hexdigest()[:10]
            new = mine.get(sid, [])
            used.update({sid} if new else ())
            own = [e for w, e in new if w.lower() == head.lower()]
            ex = list(dict.fromkeys(own + old))
            if not ex and new:
                near = lambda w: difflib.SequenceMatcher(None, w.lower(), head.lower()).ratio()
                ex = [max(new, key=lambda x: near(x[0]))[1]]
            f[2] = '~'.join(ex)
            senses[k] = '|'.join(f)
            stats['with an example'] += bool(ex)
            stats['with our sentence'] += bool(new)
        lines.append('\t'.join([head, *senses]))
    with open(dst, 'wb') as raw, gzip.GzipFile(fileobj=raw, mode='wb', compresslevel=9, mtime=0) as g:
        g.write(('\n'.join(lines) + '\n').encode('utf-8'))
    print(dict(stats), 'sentence groups not used:', len(set(mine) - used))


if __name__ == '__main__':
    main(*sys.argv[1:5])
