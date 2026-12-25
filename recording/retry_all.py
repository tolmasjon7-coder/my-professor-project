"""Retry every rejected word and reading (recording/retry.json) with all six
voices at two speeds, judged by Whisper medium.en on SOUNDS as well as words:
the recogniser is trained mostly on American English, so a correct British
"hinder" (non-rhotic, heard as "hinda") failed before. A take is kept when
the words match, or when the heard text, turned into phonemes for the same
accent, is at least 90% the same as the intended text's phonemes (85% for
single words, as before).

Same Kokoro model, speed, trimming and MP3 settings as the first pass, but
all six voices of the accent are tried and a stronger recogniser (Whisper
medium.en) judges: a clip is kept when it hears the word exactly, or when
what it heard sounds the same (espeak phonemes at least 85% alike), as in
the second pass used for the app's IELTS words. An extra sound before the
word ("a component") is always rejected.

A task of kind "fixed" carries a sixth field, the phonemes to say: sentences
with a word of two pronunciations that eSpeak reads wrongly ("a lead pipe",
"she lives here"). The recogniser may spell that word as it sounds (HEARD_AS).

Usage: python retry_all.py CHUNK CHUNKS PART PARTS OUTDIR
"""
import os, sys, re, json, subprocess, shutil, difflib
from pathlib import Path
import numpy as np, onnxruntime as ort, sherpa_onnx
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from spoken import canon
from kokoro_onnx import Kokoro

if not shutil.which('ffmpeg'):
    sys.exit('ffmpeg is missing')
chunk, chunks, part, parts, out = int(sys.argv[1]), int(sys.argv[2]), int(sys.argv[3]), int(sys.argv[4]), Path(sys.argv[5])
so = ort.SessionOptions(); so.intra_op_num_threads = 1; so.inter_op_num_threads = 1
k = Kokoro.from_session(ort.InferenceSession('models/kokoro-v1.0.onnx', so, providers=['CPUExecutionProvider']), 'models/voices-v1.0.bin')
M = 'models/sherpa-onnx-whisper-medium.en/medium.en-'
asr = sherpa_onnx.OfflineRecognizer.from_whisper(encoder=M+'encoder.int8.onnx', decoder=M+'decoder.int8.onnx',
        tokens=M+'tokens.txt', num_threads=1, language='en', task='transcribe')
VOICES = {'uk': ['bf_emma', 'bm_george', 'bf_isabella', 'bm_lewis', 'bf_alice', 'bm_daniel'],
          'us': ['af_heart', 'am_michael', 'af_bella', 'am_fenrir', 'af_nicole', 'am_puck']}
LANG = {'uk': 'en-gb', 'us': 'en-us'}
PRE = re.compile(r"^(a|an|the|i|uh|um)\b", re.I)

def norm(s):
    s = s.lower().replace('24', 'twenty four').replace('-', ' ')
    s = re.sub(r"[^a-z' ]+", ' ', s)
    s = re.sub(r'\s+', ' ', s).strip()
    for a, b in (('yze', 'yse'), ('iza', 'isa'), ('ize', 'ise'), ('izi', 'isi'), ('our', 'or'), ('ll', 'l'), ('tre', 'ter')):
        s = s.replace(a, b)
    s = re.sub(r"^(a|an|the) (?!.*\bthe\b)", '', s) if not s.startswith('the ') else s
    return s


def trim(a, sr):
    env = np.abs(a); thr = max(env.max() * 0.02, 1e-4)
    idx = np.where(env > thr)[0]
    a = a[max(0, idx[0] - int(sr*.03)): idx[-1] + int(sr*.06)]
    a = a / (np.abs(a).max() + 1e-9) * 0.89
    return np.concatenate([np.zeros(int(sr*.05)), a, np.zeros(int(sr*.08))])


def loose(s):
    s = s.lower().replace('24', 'twentyfour')
    s = re.sub(r'[^a-z]', '', s)
    for a, b in (('ae', 'e'), ('oe', 'e'), ('eing', 'ing'), ('eable', 'able'), ('ogue', 'og'), ('yse', 'yze'),
                 ('ise', 'ize'), ('isa', 'iza'), ('our', 'or'), ('ll', 'l'), ('tre', 'ter'), ('ence', 'ense')):
        s = s.replace(a, b)
    return re.sub(r'^(a|an|the)', '', s)



def heard(a, sr):
    a = np.concatenate([np.zeros(int(sr*.3), 'float32'), a.astype('float32'), np.zeros(int(sr*.3), 'float32')])
    s = asr.create_stream(); s.accept_waveform(sr, a); asr.decode_stream(s); return s.result.text.strip()

def phon(t, lang):
    t = re.sub(r"[^A-Za-z0-9' -]", ' ', t).strip()
    return re.sub(r'[ˈˌ ː.]', '', k.tokenizer.phonemize(t, lang)) if t else ''

def mp3(a, sr, path):
    pcm = (np.clip(a, -1, 1) * 32767).astype('<i2').tobytes()
    subprocess.run(['ffmpeg', '-loglevel', 'error', '-y', '-f', 's16le', '-ar', str(sr), '-ac', '1', '-i', '-',
                    '-ar', '24000', '-b:a', '32k', '-c:a', 'libmp3lame', '-map_metadata', '-1', str(path)],
                   input=pcm, check=True)

def letter(slug):
    c = slug[:1]
    return c if 'a' <= c <= 'z' else '0'

# British and American spellings of the same word count as the same word
# (the recogniser writes American spelling, the app's texts are British).
SPELL = {'ageing': 'aging', 'programme': 'program', 'programmes': 'programs', 'grey': 'gray',
         'tyre': 'tire', 'tyres': 'tires', 'cheque': 'check', 'kerb': 'curb', 'mould': 'mold',
         'plough': 'plow', 'storey': 'story', 'storeys': 'stories', 'sceptical': 'skeptical',
         'licence': 'license', 'defence': 'defense', 'offence': 'offense', 'practise': 'practice',
         'manoeuvre': 'maneuver', 'aluminium': 'aluminum', 'judgement': 'judgment',
         'enrol': 'enroll', 'fulfil': 'fulfill', 'distil': 'distill', 'instil': 'instill',
         'catalogue': 'catalog', 'dialogue': 'dialog', 'analogue': 'analog', 'pyjamas': 'pajamas',
         'whilst': 'while', 'amongst': 'among', 'percent': 'per cent'}

def spelling(w):
    w = SPELL.get(w, w)
    for a, b in (('ae', 'e'), ('oe', 'e'), ('ise', 'ize'), ('isa', 'iza'), ('yse', 'yze'),
                 ('our', 'or'), ('ll', 'l'), ('tre', 'ter'), ('ogue', 'og')):
        w = w.replace(a, b)
    return w

def sounds_same(heard_text, spoken, lang):
    """Every word that differs must sound the same in this accent (e.g. a
    British "hinder" heard as "hinda"); a missing or extra word fails."""
    x, y = words(heard_text), words(spoken)
    if not x or not y:
        return False
    for tag, i1, i2, j1, j2 in difflib.SequenceMatcher(None, y, x).get_opcodes():
        if tag == 'equal':
            continue
        ys, xs = ' '.join(y[i1:i2]), ' '.join(x[j1:j2])
        if not ys or not xs:
            return False
        if difflib.SequenceMatcher(None, phon(ys, lang), phon(xs, lang)).ratio() < 0.75:
            return False
    return True

def words(s):
    return [spelling(w) for w in re.sub(r'[^a-z0-9 ]', ' ', norm(s).replace('-', ' ')).split()]

HEARD_AS = {'lead': 'led', 'bow': 'bough', 'bows': 'boughs', 'tear': 'tare', 'read': 'red', 'sow': 'sough',
            'wound': 'wowned', 'axes': 'axis', 'putting': 'putting'}

# Phrases try the voices the first pass did not use first.
PHRASE_VOICES = {'uk': ['bf_isabella', 'bm_lewis', 'bf_alice', 'bm_daniel', 'bf_emma', 'bm_george'],
                 'us': ['af_bella', 'am_fenrir', 'af_nicole', 'am_puck', 'af_heart', 'am_michael']}

import os
tasks = json.load(open(os.environ.get('GAPS', 'recording/retry.json')))
mine = [r for i, r in enumerate(tasks) if i % chunks == chunk]
mine = [r for i, r in enumerate(mine) if i % parts == part]
out.mkdir(parents=True, exist_ok=True)
import os
log = open(out / f"{os.environ.get('LOG_PREFIX', 'glog')}_{chunk}_{part}.jsonl", 'a')
for kind, text, key, acc, spoken, *more in mine:
    lang = LANG[acc]; best = None
    say = more[0] if more else None
    if kind == 'word':
        target = phon(text, lang)
        for v, speed in [(v, sp) for sp in (0.9, 1.0) for v in VOICES[acc]]:
            try:
                a, sr = k.create(text, voice=v, speed=speed, lang=lang)
            except Exception:
                break
            a = trim(a, sr); got = heard(a, sr)
            if PRE.match(re.sub(r'^[^A-Za-z]+', '', got)) and not PRE.match(text):
                sim = 0.0
            else:
                exact = loose(got) == loose(text) or norm(got) == norm(text)
                sim = 1.0 if exact else difflib.SequenceMatcher(None, target, phon(got, lang)).ratio()
            if best is None or sim > best[0]:
                best = (sim, a, sr, v, got)
            if sim >= 1.0:
                break
        ok = best is not None and best[0] >= 0.85
        dst = out / acc / letter(key) / f'{key}.mp3'
    elif kind == 'verify':
        # Re-check an existing short reading with the stronger recogniser.
        src = Path('phrases', acc, key[:2], key + '.mp3')
        pcm = subprocess.run(['ffmpeg', '-loglevel', 'error', '-i', str(src), '-f', 'f32le', '-ac', '1',
                              '-ar', '24000', '-'], capture_output=True, check=True).stdout
        old = np.frombuffer(pcm, dtype='<f4')
        got = heard(old, 24000)
        x, y = words(got), words(spoken)
        sim = difflib.SequenceMatcher(None, x, y).ratio() if x and y else 0.0
        if sim >= 0.9:
            log.write(json.dumps({'kind': kind, 'key': key, 'acc': acc, 'ok': True, 'voice': 'kept',
                                  'sim': round(sim, 3), 'heard': got}) + '\n'); log.flush()
            continue
        best = None
        for v in PHRASE_VOICES[acc]:
            try:
                a, sr = k.create(spoken, voice=v, speed=0.95, lang=lang)
            except Exception:
                break
            a = trim(a, sr); h = heard(a, sr)
            x2 = words(h)
            s2 = difflib.SequenceMatcher(None, x2, y).ratio() if x2 and y else 0.0
            if best is None or s2 > best[0]:
                best = (s2, a, sr, v, h)
            if s2 >= 1.0:
                break
        ok = best is not None and best[0] >= 0.9
        if ok:
            dst = out / 'replace' / 'phrases' / acc / key[:2] / f'{key}.mp3'
            dst.parent.mkdir(parents=True, exist_ok=True)
            mp3(best[1], best[2], dst)
        else:
            with open(out / f'remove_{chunk}_{part}.txt', 'a') as rm:
                rm.write(f'phrases/{acc}/{key[:2]}/{key}.mp3\n')
        log.write(json.dumps({'kind': kind, 'key': key, 'acc': acc, 'ok': ok, 'voice': best and best[3],
                              'sim': best and round(best[0], 3), 'heard': best and best[4], 'was': got}) + '\n'); log.flush()
        continue
    else:
        target = phon(spoken, lang)
        for v, speed in [(v, sp) for sp in (0.95, 0.85) for v in PHRASE_VOICES[acc]]:
            try:
                a, sr = (k.create(say, voice=v, speed=speed, lang=lang, is_phonemes=True) if say
                         else k.create(spoken, voice=v, speed=speed, lang=lang))
            except Exception:
                break
            a = trim(a, sr); got = heard(a, sr)
            for w, sound in HEARD_AS.items() if say else ():
                if re.search(rf'\b{w}\b', text, re.I) and not re.search(rf'\b{sound}\b', text, re.I):
                    got = re.sub(rf'\b{sound}\b', w, got, flags=re.I)
            x, y = words(canon(got)), words(canon(spoken if kind == 'fixed' else text))
            sim = difflib.SequenceMatcher(None, x, y).ratio() if x and y else 0.0
            if sim < 0.9 and target and sounds_same(canon(got), canon(spoken if kind == 'fixed' else text), lang):
                sim = 0.95
            if best is None or sim > best[0]:
                best = (sim, a, sr, v, got)
            if sim >= 0.9:
                break
        ok = best is not None and best[0] >= 0.9
        dst = out / 'phrases' / acc / key[:2] / f'{key}.mp3'
    if ok:
        dst.parent.mkdir(parents=True, exist_ok=True)
        mp3(best[1], best[2], dst)
    log.write(json.dumps({'kind': kind, 'key': key, 'acc': acc, 'ok': ok, 'voice': best and best[3],
                          'sim': best and round(best[0], 3), 'heard': best and best[4]}) + '\n'); log.flush()
