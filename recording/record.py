"""Record UK/US pronunciation clips for the general dictionary on a CI runner.

Same models, voices, speed, trimming, speech-recognition check and MP3
settings as the recordings made for the app before (gen_all.py), so the
quality is identical. A clip is kept only when Whisper small.en hears the
word correctly; up to three voices are tried per accent.

Usage: python record.py CHUNK CHUNKS PART PARTS OUTDIR
"""
import sys, re, json, subprocess, shutil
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
VOICES = {'uk': ['bf_emma', 'bm_george', 'bf_isabella'], 'us': ['af_heart', 'am_michael', 'af_bella']}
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

def good(h, w):
    if PRE.match(re.sub(r'^[^A-Za-z]+', '', h)) and not PRE.match(w): return False
    return norm(h) == norm(w) or loose(h) == loose(w)

def mp3(a, sr, path):
    pcm = (np.clip(a, -1, 1) * 32767).astype('<i2').tobytes()
    subprocess.run(['ffmpeg', '-loglevel', 'error', '-y', '-f', 's16le', '-ar', str(sr), '-ac', '1', '-i', '-',
                    '-ar', '24000', '-b:a', '32k', '-c:a', 'libmp3lame', '-map_metadata', '-1', str(path)],
                   input=pcm, check=True)

def letter(slug):
    c = slug[:1]
    return c if 'a' <= c <= 'z' else '0'

ielts = json.load(open('recording/ielts_index.json'))
ielts = {acc: set(v) for acc, v in ielts.items()}
words = json.load(open('recording/words.json'))
mine = [w for i, w in enumerate(words) if i % chunks == chunk]
mine = [w for i, w in enumerate(mine) if i % parts == part]
out.mkdir(parents=True, exist_ok=True)
log = open(out / f'log_{chunk}_{part}.jsonl', 'a')
for text, slug in mine:
    for acc in ('uk', 'us'):
        if slug in ielts[acc] or Path(acc, letter(slug), slug + '.mp3').exists():
            continue
        ok, got, voice = False, '', None
        for v in VOICES[acc]:
            try:
                a, sr = k.create(text, voice=v, speed=0.9, lang=LANG[acc])
            except Exception as e:
                got = f'error: {e}'; break
            a = trim(a, sr); got = heard(a, sr)
            if good(got, text):
                target = out / acc / letter(slug) / f'{slug}.mp3'
                target.parent.mkdir(parents=True, exist_ok=True)
                mp3(a, sr, target); ok, voice = True, v; break
        log.write(json.dumps({'slug': slug, 'word': text, 'acc': acc, 'ok': ok, 'voice': voice, 'heard': got}) + '\n'); log.flush()
