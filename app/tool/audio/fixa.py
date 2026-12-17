"""Re-record clips that were heard with an extra sound before the word."""
import sys, re, json, glob
import numpy as np, soundfile as sf, onnxruntime as ort, sherpa_onnx
from kokoro_onnx import Kokoro
part, parts = int(sys.argv[1]), int(sys.argv[2])
src = open('gen.py').read(); ns = {'re': re, 'np': np}
exec(re.search(r'^def trim\(.*?(?=^\S)', src, re.S | re.M).group(0), ns)
exec(re.search(r'^def loose\(.*?(?=^\S)', open('finalize.py').read(), re.S | re.M).group(0), ns)
so = ort.SessionOptions(); so.intra_op_num_threads = 1; so.inter_op_num_threads = 1
k = Kokoro.from_session(ort.InferenceSession('models/kokoro-v1.0.onnx', so, providers=['CPUExecutionProvider']), 'models/voices-v1.0.bin')
M = 'models/sherpa-onnx-whisper-medium.en/medium.en-'
asr = sherpa_onnx.OfflineRecognizer.from_whisper(encoder=M+'encoder.int8.onnx', decoder=M+'decoder.int8.onnx',
        tokens=M+'tokens.txt', num_threads=1, language='en', task='transcribe')
slug = lambda s: re.sub(r'[^a-z0-9]+', '_', s.lower()).strip('_')
TRY = {'uk': ['bf_isabella', 'bm_george', 'bf_lily', 'bf_alice', 'bm_lewis', 'bf_emma'],
       'us': ['am_michael', 'af_bella', 'af_nicole', 'am_fenrir', 'af_sarah', 'af_heart']}
LANG = {'uk': 'en-gb', 'us': 'en-us'}
PRE = re.compile(r"^(a|an|the|i|i'm|you're|like|uh|um)\b", re.I)

def heard(a, sr):
    a = np.concatenate([np.zeros(int(sr*.3), 'float32'), a.astype('float32'), np.zeros(int(sr*.3), 'float32')])
    s = asr.create_stream(); s.accept_waveform(sr, a); asr.decode_stream(s); return s.result.text.strip()

def extra(h, w):
    h = re.sub(r'^[^A-Za-z]+', '', h)
    return bool(PRE.match(h)) and not PRE.match(w)

reject = set(json.load(open('manual_reject.json')))
last = {}
for f in sorted(glob.glob('log_*.jsonl')) + sorted(glob.glob('recheck_*.jsonl')):
    for j in map(json.loads, open(f)): last[(j['acc'], j['word'])] = j['heard']
items = sorted(k_ for k_, h in last.items() if extra(h, k_[1]) and f'{k_[0]}:{k_[1]}' not in reject)
if part == 0: print('items', len(items), flush=True)
items = items[part::parts]
out = open(f'fixa_{part}.jsonl', 'a')
done = {(j['acc'], j['word']) for f in glob.glob('fixa_*.jsonl') for j in map(json.loads, open(f))}
for acc, w in items:
    if (acc, w) in done: continue
    res = None
    for v in TRY[acc]:
        a, sr = k.create(w, voice=v, speed=0.9, lang=LANG[acc]); a = ns['trim'](a, sr); h = heard(a, sr)
        if not extra(h, w) and ns['loose'](h) == ns['loose'](w):
            res = (v, h); sf.write(f'wav/{acc}/{slug(w)}.wav', a, sr); break
    out.write(json.dumps({'acc': acc, 'word': w, 'fixed': res is not None, 'voice': res and res[0], 'heard': res and res[1]}) + '\n'); out.flush()
