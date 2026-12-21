"""Record UK/US readings of the app's example sentences, collocations and
lesson examples (recording/phrases.json) on a CI runner.

Same Kokoro-82M model and settings as the word recordings. Voices are mixed
as the user chose: British texts are read by Emma or George, American texts
by Heart or Michael (fixed per text by its id). A reading is kept only when
Whisper small.en hears it with at least 90% of the words in order; otherwise
the other voice of the same accent is tried.

Usage: python record_phrases.py CHUNK CHUNKS PART PARTS OUTDIR
"""
import sys, re, json, subprocess, shutil, difflib
from pathlib import Path
import numpy as np, onnxruntime as ort, sherpa_onnx
from kokoro_onnx import Kokoro

if not shutil.which('ffmpeg'):
    sys.exit('ffmpeg is missing')
chunk, chunks, part, parts, out = int(sys.argv[1]), int(sys.argv[2]), int(sys.argv[3]), int(sys.argv[4]), Path(sys.argv[5])
so = ort.SessionOptions(); so.intra_op_num_threads = 1; so.inter_op_num_threads = 1
k = Kokoro.from_session(ort.InferenceSession('models/kokoro-v1.0.onnx', so, providers=['CPUExecutionProvider']), 'models/voices-v1.0.bin')
M = 'models/sherpa-onnx-whisper-small.en/small.en-'
asr = sherpa_onnx.OfflineRecognizer.from_whisper(encoder=M+'encoder.int8.onnx', decoder=M+'decoder.int8.onnx',
        tokens=M+'tokens.txt', num_threads=1, language='en', task='transcribe')
VOICES = {'uk': ['bf_emma', 'bm_george'], 'us': ['af_heart', 'am_michael']}
LANG = {'uk': 'en-gb', 'us': 'en-us'}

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

def words(s):
    return [spelling(w) for w in re.sub(r'[^a-z0-9 ]', ' ', norm(s).replace('-', ' ')).split()]

def score(h, w):
    a, b = words(h), words(w)
    return difflib.SequenceMatcher(None, a, b).ratio() if a and b else 0.0

def mp3(a, sr, path):
    pcm = (np.clip(a, -1, 1) * 32767).astype('<i2').tobytes()
    subprocess.run(['ffmpeg', '-loglevel', 'error', '-y', '-f', 's16le', '-ar', str(sr), '-ac', '1', '-i', '-',
                    '-ar', '24000', '-b:a', '32k', '-c:a', 'libmp3lame', '-map_metadata', '-1', str(path)],
                   input=pcm, check=True)

import os
rows = json.load(open(os.environ.get('PHRASES', 'recording/phrases.json')))
mine = [r for i, r in enumerate(rows) if i % chunks == chunk]
mine = [r for i, r in enumerate(mine) if i % parts == part]
out.mkdir(parents=True, exist_ok=True)
log = open(out / f"{os.environ.get('LOG_PREFIX', 'plog')}_{chunk}_{part}.jsonl", 'a')
for pid, text, spoken in mine:
    for acc in ('uk', 'us'):
        if Path('phrases', acc, pid[:2], pid + '.mp3').exists():
            continue
        first = int(pid[-1], 16) % 2
        order = [VOICES[acc][first], VOICES[acc][1 - first]]
        best = None
        for v in order:
            try:
                a, sr = k.create(spoken, voice=v, speed=0.95, lang=LANG[acc])
            except Exception as e:
                best = best or (0.0, None, None, v, f'error: {e}'); break
            a = trim(a, sr); got = heard(a, sr); s = score(got, spoken)
            if best is None or s > best[0]:
                best = (s, a, sr, v, got)
            if s >= 0.9:
                break
        s, a, sr, v, got = best
        ok = s >= 0.9
        if ok:
            target = out / 'phrases' / acc / pid[:2] / f'{pid}.mp3'
            target.parent.mkdir(parents=True, exist_ok=True)
            mp3(a, sr, target)
        log.write(json.dumps({'id': pid, 'acc': acc, 'ok': ok, 'voice': v, 'score': round(s, 3), 'heard': got}) + '\n'); log.flush()
