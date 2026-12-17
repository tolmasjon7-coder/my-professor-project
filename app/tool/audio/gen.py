"""Generate UK/US pronunciation clips, keep only the ones speech recognition hears correctly."""
import sys, os, re, json, glob, subprocess
import numpy as np, soundfile as sf, onnxruntime as ort, sherpa_onnx
from kokoro_onnx import Kokoro

APP = '/home/user/my-professor-project/app'
OUT = 'wav'
part, parts = int(sys.argv[1]), int(sys.argv[2])
limit = int(sys.argv[3]) if len(sys.argv) > 3 else None

so = ort.SessionOptions(); so.intra_op_num_threads = 1; so.inter_op_num_threads = 1
sess = ort.InferenceSession('models/kokoro-v1.0.onnx', so, providers=['CPUExecutionProvider'])
k = Kokoro.from_session(sess, 'models/voices-v1.0.bin')
M = 'models/sherpa-onnx-whisper-small.en/small.en-'
asr = sherpa_onnx.OfflineRecognizer.from_whisper(encoder=M+'encoder.int8.onnx', decoder=M+'decoder.int8.onnx',
        tokens=M+'tokens.txt', num_threads=1, language='en', task='transcribe')

VOICES = {'uk': ['bf_emma', 'bm_george', 'bf_isabella', 'bm_lewis', 'bf_alice', 'bm_daniel'],
          'us': ['af_heart', 'am_michael', 'af_bella', 'am_fenrir', 'af_nicole', 'am_puck']}
LANG = {'uk': 'en-gb', 'us': 'en-us'}
VOWELS = set('aeiouæɑɒɐɔəɘɚɛɜɝɞɪʊʌɨʉɯɤøœɶy')

slug = lambda s: re.sub(r'[^a-z0-9]+', '_', s.lower()).strip('_')

def norm(s):
    s = s.lower().replace('24', 'twenty four').replace('-', ' ')
    s = re.sub(r"[^a-z' ]+", ' ', s)
    s = re.sub(r'\s+', ' ', s).strip()
    for a, b in (('yze', 'yse'), ('iza', 'isa'), ('ize', 'ise'), ('izi', 'isi'), ('our', 'or'), ('ll', 'l'), ('tre', 'ter')):
        s = s.replace(a, b)
    s = re.sub(r"^(a|an|the) (?!.*\bthe\b)", '', s) if not s.startswith('the ') else s
    return s

def from_ipa(ipa, acc):
    p = ipa.strip('/').split(',')[0].strip()
    p = re.sub(r'\(.*?\)', '', p) if acc == 'uk' else p.replace('(', '').replace(')', '')
    p = p.replace('r', 'ɹ').replace('g', 'ɡ').replace('.', '')
    out, pending = [], ''
    for ch in p:  # move stress marks from syllable start to just before the vowel
        if ch in 'ˈˌ': pending = ch; continue
        if pending and (ch in VOWELS): out.append(pending); pending = ''
        out.append(ch)
    return ''.join(out)

def heard(a, sr):
    a = np.concatenate([np.zeros(int(sr*.3), 'float32'), a.astype('float32'), np.zeros(int(sr*.3), 'float32')])
    s = asr.create_stream(); s.accept_waveform(sr, a); asr.decode_stream(s); return s.result.text

def trim(a, sr):
    env = np.abs(a); thr = max(env.max() * 0.02, 1e-4)
    idx = np.where(env > thr)[0]
    a = a[max(0, idx[0] - int(sr*.03)): idx[-1] + int(sr*.06)]
    a = a / (np.abs(a).max() + 1e-9) * 0.89
    return np.concatenate([np.zeros(int(sr*.05)), a, np.zeros(int(sr*.08))])

words = sorted({w['word']: w for f in glob.glob(APP + '/assets/content/vocabulary/*.json')
                for t in json.load(open(f))['topics'] for w in t['words']}.items())
words = [w for i, w in enumerate(words) if i % parts == part][:limit]
log = open(f'log_{part}.jsonl', 'a')
done = {(j['word'], j['acc']) for f in glob.glob('log_*.jsonl') for j in map(json.loads, open(f))}
for text, w in words:
    for acc in ('uk', 'us'):
        if (text, acc) in done: continue
        tries = [(v, False) for v in VOICES[acc][:1]] + [(VOICES[acc][0], True)] + [(v, False) for v in VOICES[acc][1:]]
        first, res = None, None
        for voice, use_ipa in tries:
            if use_ipa:
                ph = from_ipa(w['ipa'][acc], acc)
                if ' ' in text or not ph: continue
                a, sr = k.create(ph, voice=voice, speed=0.9, is_phonemes=True)
            else:
                a, sr = k.create(text, voice=voice, speed=0.9, lang=LANG[acc])
            a = trim(a, sr); got = heard(a, sr)
            if first is None: first = (a, sr, voice, use_ipa, got)
            if norm(got) == norm(text):
                res = (a, sr, voice, use_ipa, got); break
        ok = res is not None
        a, sr, voice, use_ipa, got = res or first
        sf.write(f'{OUT}/{acc}/{slug(text)}.wav', a, sr)
        log.write(json.dumps({'word': text, 'acc': acc, 'ok': ok, 'voice': voice, 'ipa': use_ipa, 'heard': got}) + '\n'); log.flush()
