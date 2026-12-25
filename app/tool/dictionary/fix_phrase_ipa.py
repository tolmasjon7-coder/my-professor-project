"""Words that are said in two ways, inside phrases: "bass drum" is /beɪs/ but
"sea bass" /bæs/, "close down" /kləʊz/ but "close call" /kləʊs/, "drug abuse"
/əˈbjuːs/. build_ipa.py reads a phrase word by word and takes the first
pronunciation, so the phrases below get the right one here.

Usage: python3 tool/dictionary/fix_phrase_ipa.py [CHANGED.json]
Run after build_ipa.py (rewrites assets/dictionary/ipa.txt.gz; running it again
changes nothing). CHANGED.json receives the phrases as [phrase, position of the
word, reading] for recording them again.
"""
import gzip, json, re, sys

PATH = 'assets/dictionary/ipa.txt.gz'

# reading: (British, American, the word, phrases)
READINGS = {
    'abuse noun': ('əˈbjuːs', 'əˈbjuːs', 'abuse', 'alcohol abuse; alcoholic abuse; alcoholism abuse; carnal abuse; child abuse; '
                   'drug abuse; drug of abuse; sexual abuse; substance abuse'),
    'ally verb': ('əˈlaɪ', 'əˈlaɪ', 'ally', 'ally with'),
    'animate adjective': ('ˈænɪmət', 'ˈænəmət', 'animate', 'animate being; animate thing'),
    'arsenic adjective': ('ɑːˈsenɪk', 'ɑːrˈsenɪk', 'arsenic', 'arsenic acid'),
    'associate verb': ('əˈsəʊʃɪeɪt', 'əˈsoʊʃiˌeɪt', 'associate', 'free-associate'),
    'bases of base': ('ˈbeɪsɪz', 'ˈbeɪsəz', 'bases', 'run bases'),
    'bass music': ('beɪs', 'beɪs', 'bass', 'bass clarinet; bass clef; bass drum; bass fiddle; bass guitar; bass horn; '
                   'bass part; bass viol; bass voice; double bass; double-bass; figured bass; ground bass; string bass; '
                   'thorough bass'),
    'blessed adjective': ('ˈblesɪd', 'ˈblesɪd', 'blessed', 'blessed event; blessed thistle; Blessed Trinity; Blessed Virgin'),
    'bow bend': ('baʊ', 'baʊ', 'bow', 'bow down; bow out; take a bow'),
    'close verb': ('kləʊz', 'kloʊz', 'close', 'close down; close in; close off; close out'),
    'closer verb': ('ˈkləʊzə', 'ˈkloʊzər', 'closer', 'breech closer'),
    'content noun': ('ˈkɒntent', 'ˈkɑːntent', 'content', 'cognitive content; content word; cubic content unit; heat content; '
                     'latent content'),
    'contents noun': ('ˈkɒntents', 'ˈkɑːntents', 'contents', 'table of contents'),
    'contract verb': ('kənˈtrækt', 'kənˈtrækt', 'contract', 'contract in; contract out'),
    'convict noun': ('ˈkɒnvɪkt', 'ˈkɑːnvɪkt', 'convict', 'convict fish'),
    'deliberate adjective': ('dɪˈlɪbərət', 'dɪˈlɪbərət', 'deliberate', 'deliberate defence; deliberate defense'),
    'deserts deserved': ('dɪˈzɜːts', 'dɪˈzɜːrts', 'deserts', 'just deserts'),
    'diffuse adjective': ('dɪˈfjuːs', 'dɪˈfjuːs', 'diffuse', 'diffuse nebula'),
    'discharge noun': ('ˈdɪstʃɑːdʒ', 'ˈdɪstʃɑːrdʒ', 'discharge', 'brush discharge; corona discharge; discharge lamp; '
                       'discharge pipe; dishonorable discharge; electric discharge; electric-discharge lamp; '
                       'electrical discharge; gas-discharge lamp; gas-discharge tube; honorable discharge; '
                       'vaginal discharge'),
    'elaborate adjective': ('ɪˈlæbərət', 'ɪˈlæbərət', 'elaborate', 'in an elaborate way'),
    'extract noun': ('ˈekstrækt', 'ˈekstrækt', 'extract', 'almond extract; cola extract; lemon extract; vanilla extract'),
    'implant noun': ('ˈɪmplɑːnt', 'ˈɪmplænt', 'implant', 'accommodating lens implant; breast implant; dental implant; '
                     'interocular lens implant; lens implant; multifocal lens implant; penile implant'),
    'import noun': ('ˈɪmpɔːt', 'ˈɪmpɔːrt', 'import', 'import barrier; import credit; import duty; of import'),
    'incline noun': ('ˈɪnklaɪn', 'ˈɪnklaɪn', 'incline', 'incline bench press'),
    'increase noun': ('ˈɪnkriːs', 'ˈɪnkriːs', 'increase', 'cost increase; fare increase; price increase; salary increase; '
                      'tax-increase; wage increase'),
    'infix noun': ('ˈɪnfɪks', 'ˈɪnfɪks', 'infix', 'infix notation'),
    'interlock noun': ('ˈɪntəlɒk', 'ˈɪntərlɑːk', 'interlock', 'ignition interlock'),
    'laminate noun': ('ˈlæmɪnət', 'ˈlæmɪnət', 'laminate', 'plastic laminate'),
    'lead metal': ('led', 'led', 'lead', 'black lead; green lead ore; hard lead; lead acetate; lead arsenate; lead carbonate; '
                   'lead chromate; lead colic; lead glass; lead line; lead ore; lead pencil; lead plant; lead poisoning; '
                   'lead tetraethyl; lead tree; lead-acid accumulator; lead-acid battery; lead-colored; lead-coloured; '
                   'pencil lead; pig lead; red lead; red-lead putty; sounding lead; sugar of lead; tetraethyl lead; '
                   'white lead; white lead ore'),
    'learned adjective': ('ˈlɜːnɪd', 'ˈlɜːrnɪd', 'learned', 'learned person; learned profession'),
    'lima bean': ('ˈliːmə', 'ˈlaɪmə', 'lima', 'lima bean; lima bean plant'),
    'live verb': ('lɪv', 'lɪv', 'live', 'live down; live in; live it up; live on; live out; live over; live together; '
                  'live up to; live with; live-and-die; live-forever'),
    'obligate adjective': ('ˈɒblɪɡət', 'ˈɑːblɪɡət', 'obligate', 'obligate anaerobe'),
    'overflow noun': ('ˈəʊvəfləʊ', 'ˈoʊvərfloʊ', 'overflow', 'overflow incontinence'),
    'overhaul noun': ('ˈəʊvəhɔːl', 'ˈoʊvərhɔːl', 'overhaul', 'interim overhaul'),
    'overhead noun': ('ˈəʊvəhed', 'ˈoʊvərhed', 'overhead', 'command overhead; command processing overhead; '
                      'command processing overhead time; disk overhead; overhead projector; overhead railway'),
    'overload noun': ('ˈəʊvələʊd', 'ˈoʊvərloʊd', 'overload', 'iron overload'),
    'overrun noun': ('ˈəʊvərʌn', 'ˈoʊvərʌn', 'overrun', 'cost overrun'),
    'polish of Poland': ('ˈpəʊlɪʃ', 'ˈpoʊlɪʃ', 'polish', 'reverse polish notation'),
    'postfix noun': ('ˈpəʊstfɪks', 'ˈpoʊstfɪks', 'postfix', 'postfix notation'),
    'postulate noun': ('ˈpɒstjʊlət', 'ˈpɑːstʃələt', 'postulate', "Bayes' postulate; Euclid's postulate"),
    'progress verb': ('prəˈɡres', 'prəˈɡres', 'progress', 'progress to'),
    'putting golf': ('ˈpʌtɪŋ', 'ˈpʌtɪŋ', 'putting', 'putting green; putting iron; putting surface'),
    'read past': ('red', 'red', 'read', 'well-read'),
    'record verb': ('rɪˈkɔːd', 'rɪˈkɔːrd', 'record', 'tape record'),
    'refuse noun': ('ˈrefjuːs', 'ˈrefjuːs', 'refuse', 'refuse collector; refuse heap'),
    'replay noun': ('ˈriːpleɪ', 'ˈriːpleɪ', 'replay', 'action replay; instant replay'),
    'rewrite noun': ('ˈriːraɪt', 'ˈriːraɪt', 'rewrite', 'rewrite man'),
    'separate verb': ('ˈsepəreɪt', 'ˈsepəreɪt', 'separate', 'separate off; separate out'),
    'slough shed': ('slʌf', 'slʌf', 'slough', 'slough off'),
    'sow pig': ('saʊ', 'saʊ', 'sow', 'sow bug; sow thistle'),
    'syndicate noun': ('ˈsɪndɪkət', 'ˈsɪndɪkət', 'syndicate', 'crime syndicate'),
    'tear rip': ('teə', 'ter', 'tear', 'tear apart; tear away; tear down; tear into; tear off; tear sheet; tear up; '
                 'wear and tear'),
    'transplant noun': ('ˈtrɑːnsplɑːnt', 'ˈtrænsplænt', 'transplant', 'corneal transplant; organ transplant'),
    'upset noun': ('ˈʌpset', 'ˈʌpset', 'upset', 'stomach upset; upset price'),
    'use noun': ('juːs', 'juːs', 'use', 'context of use; fair use; in use; out of use; use immunity; use of goods and services'),
    'used to': ('juːst', 'juːst', 'used', 'used to'),
    'wind turn': ('waɪnd', 'waɪnd', 'wind', 'wind off; wind up'),
    'wound past': ('waʊnd', 'waʊnd', 'wound', 'wound up'),
    'Job name': ('dʒəʊb', 'dʒoʊb', 'job', 'Book of Job'),
    "Job's name": ('dʒəʊbz', 'dʒoʊbz', "job's", "Job's tears; Job's comforter"),
}
WHOLE = {
    'close up': ('adverb=kləʊs ʌp;verb=kləʊz ʌp', 'adverb=kloʊs ʌp;verb=kloʊz ʌp'),
    'ill-use': ('ˌɪl ˈjuːz', 'ˌɪl ˈjuːz'),
}


def main():
    ipa = [l.split('\t') for l in gzip.open(PATH, 'rt', encoding='utf-8').read().split('\n')]
    row = {r[0]: r for r in ipa}
    n = 0
    listed = []
    for name, (uk, us, word, phrases) in READINGS.items():
        for phrase in phrases.split('; '):
            if phrase not in row:
                sys.exit(f'{phrase}: not a headword')
            at = [w.lower() for w in re.split('[ -]', phrase)].index(word)
            listed.append([phrase, at, name])
            for k, reading in ((1, uk), (2, us)):
                said = row[phrase][k].split(' ')
                if len(said) != len(re.split('[ -]', phrase)):
                    sys.exit(f'{phrase}: {row[phrase][k]}: words do not line up')
                n += said[at] != reading
                said[at] = reading
                row[phrase][k] = ' '.join(said)
    for phrase, both in WHOLE.items():
        n += row[phrase][1:] != list(both)
        row[phrase][1:] = both
    with open(PATH, 'wb') as raw, gzip.GzipFile(fileobj=raw, mode='wb', compresslevel=9, mtime=0) as g:
        g.write('\n'.join('\t'.join(r) for r in ipa).encode('utf-8'))
    print(len(listed), 'phrases,', n, 'readings changed')
    if len(sys.argv) > 1:
        json.dump(listed, open(sys.argv[1], 'w'), ensure_ascii=False)


if __name__ == '__main__':
    main()
