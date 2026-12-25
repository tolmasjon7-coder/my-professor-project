"""Corrections to assets/dictionary/ipa.txt.gz after build_ipa.py.

Usage (from app/): python3 tool/dictionary/patch_ipa.py [extra.txt.gz]

extra.txt.gz: lines "headword TAB uk TAB us" for headwords added later. Then,
for every line: the long central vowel is always written ɜː, an American r is
not written twice across a syllable (ərˈr -> əˈr), and the article "a" inside a
phrase is ə (not the letter at the end: vitamin a). READ holds readings the lexicons get wrong.
"""
import gzip
import re
import sys

ASSET = 'assets/dictionary/ipa.txt.gz'
READ = {l.split(' = ')[0]: l.split(' = ')[1].split(' | ') for l in '''aka = ˌeɪ keɪ ˈeɪ | ˌeɪ keɪ ˈeɪ
because = bɪˈkɒz | bɪˈkɔːz
because of = bɪˈkɒz ɒv | bɪˈkɔːz ʌv
anticlimactically = ˌæntiklaɪˈmæktɪkli | ˌæntiklaɪˈmæktɪkli
antivirus = ˈæntivaɪrəs | ˈæntiˌvaɪrəs
cliché = ˈkliːʃeɪ | kliːˈʃeɪ
cropland = ˈkrɒplænd | ˈkrɑːplænd
downward spiral = ˈdaʊnwəd ˈspaɪərəl | ˈdaʊnwərd ˈspaɪrəl
echolocate = ˈekəʊləʊˌkeɪt | ˈekoʊloʊˌkeɪt
enabler = ɪˈneɪblə | ɪˈneɪblər
everybody = ˈevrɪbɒdi | ˈevriˌbɑːdi
everyone = ˈevrɪwʌn | ˈevriˌwʌn
everything = ˈevrɪθɪŋ | ˈevriˌθɪŋ
exaltedly = ɪɡˈzɔːltɪdli | ɪɡˈzɔːltədli
flexitime = ˈfleksɪtaɪm | ˈfleksiˌtaɪm
genomically = dʒɪˈnəʊmɪkli | dʒəˈnoʊmɪkli
generative AI = ˈdʒenərətɪv ˌeɪ ˈaɪ | ˈdʒenərətɪv ˌeɪ ˈaɪ
herself = hɜːˈself | hərˈself
id card = ˌaɪ ˈdiː kɑːd | ˌaɪ ˈdiː kɑːrd
ingratiatingly = ɪnˈɡreɪʃɪeɪtɪŋli | ɪnˈɡreɪʃiˌeɪtɪŋli
insightfully = ˈɪnsaɪtfəli | ˈɪnˌsaɪtfəli
meaninglessly = ˈmiːnɪŋləsli | ˈmiːnɪŋləsli
means to an end = miːnz tuː ən end | miːnz tuː ən end
mixed-use = ˌmɪkst ˈjuːs | ˌmɪkst ˈjuːs
multi-use = ˌmʌlti ˈjuːs | ˌmʌlti ˈjuːs
multi-level = ˌmʌlti ˈlevəl | ˌmʌlti ˈlevəl
multi-purpose = ˌmʌlti ˈpɜːpəs | ˌmʌlti ˈpɜːrpəs
multi-storey = ˌmʌlti ˈstɔːri | ˌmʌlti ˈstɔːri
mutual respect = ˈmjuːtʃuəl rɪˈspekt | ˈmjuːtʃuəl rɪˈspekt
outgoings = ˈaʊtɡəʊɪŋz | ˈaʊtˌɡoʊɪŋz
owing to = ˈəʊɪŋ tuː | ˈoʊɪŋ tuː
pedestrianized = pɪˈdestrɪənaɪzd | pəˈdestriəˌnaɪzd
policymakers = ˈpɒləsiˌmeɪkəz | ˈpɑːləsiˌmeɪkərz
pre-treated = ˌpriː ˈtriːtɪd | ˌpriː ˈtriːtɪd
residential care = ˌrezɪˈdenʃəl keə | ˌrezəˈdenʃəl ker
reoffending = ˌriːəˈfendɪŋ | ˌriːəˈfendɪŋ
reskill = ˌriːˈskɪl | ˌriːˈskɪl
reverb = ˈriːvɜːb | ˈriːˌvɜːrb
semi-final = ˌsemɪˈfaɪnəl | ˌsemiˈfaɪnəl
semi-permeable = ˌsemɪˈpɜːmɪəbəl | ˌsemiˈpɜːrmiəbəl
social capital = ˈsəʊʃəl ˈkæpɪtəl | ˈsoʊʃəl ˈkæpətəl
social inclusion = ˈsəʊʃəl ɪnˈkluːʒən | ˈsoʊʃəl ɪnˈkluːʒən
social networking = ˈsəʊʃəl ˈnetwɜːkɪŋ | ˈsoʊʃəl ˈnetˌwɜːrkɪŋ
networking = ˈnetwɜːkɪŋ | ˈnetˌwɜːrkɪŋ
socio-economic = ˌsəʊʃɪəʊˌiːkəˈnɒmɪk | ˌsoʊsioʊˌekəˈnɑːmɪk
standout = ˈstændaʊt | ˈstændˌaʊt
take-off = ˈteɪkɒf | ˈteɪkˌɔːf
twelvefold = ˈtwelvfəʊld | ˈtwelvˌfoʊld
unenviably = ʌnˈenvɪəbli | ʌnˈenviəbli
until = ʌnˈtɪl | ənˈtɪl
upgrades = ˈʌpɡreɪdz | ˈʌpˌɡreɪdz
vs = ˈvɜːsəs | ˈvɜːrsəs
wherein = weərˈɪn | werˈɪn'''.split('\n')}

for path in ('loan_phrases', 'abbreviations'):  # vis-a-vis, en route ...; AI, kg, mRNA ...
    with open(f'tool/dictionary/{path}.txt', encoding='utf-8') as f:
        READ |= {l.split(' = ')[0]: l.strip().split(' = ')[1].split(' | ') for l in f}

lines = {}
for path in [ASSET] + sys.argv[1:]:
    with gzip.open(path, 'rt', encoding='utf-8') as f:
        for l in f:
            head, uk, us = l.rstrip('\n').split('\t')
            lines.setdefault(head, [uk, us])
LETTER = {'A-OK', 'a-ok', 'a-okay', 'hepatitis a virus'}
changed = 0
for head, both in lines.items():
    was = list(both)
    if head in READ:
        both[:] = READ[head]
    both[:] = [x.replace('əː', 'ɜː') for x in both]
    both[1] = re.sub(r'ər([ˈˌ])r', r'ə\1r', both[1])
    words = re.split(r'[ -]', head)
    if head not in READ and head not in LETTER and 'a' in words[:-1] and words[1] != 'kempis':
        for k in (0, 1):
            said = both[k].split(' ')
            if len(said) == len(words):
                both[k] = ' '.join('ə' if w == 'a' and s == 'eɪ' else s
                                   for w, s in zip(words[:-1], said))
                both[k] += ' ' + said[-1]
    changed += both != was
with open(ASSET, 'wb') as f:
    f.write(gzip.compress(''.join(
        f'{h}\t{b[0]}\t{b[1]}\n' for h, b in sorted(lines.items(), key=lambda x: (x[0].lower(), x[0]))
    ).encode('utf-8'), 9, mtime=0))
print(len(lines), 'headwords,', changed, 'corrected')
