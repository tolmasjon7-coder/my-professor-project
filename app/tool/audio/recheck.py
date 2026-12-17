"""Second pass for clips the small recogniser rejected.

Tries every voice (and the curated IPA) again, judged by the larger
medium.en recogniser. A clip is kept when the recogniser writes the word,
or when what it heard sounds the same (espeak phonemes nearly identical).
Words with no such clip get no audio.
"""
import sys, re, json, glob, difflib
import numpy as np, soundfile as sf, onnxruntime as ort, sherpa_onnx
from kokoro_onnx import Kokoro
import importlib.util
spec = importlib.util.spec_from_file_location('fin', 'finalize.py')

APP = '/home/user/my-professor-project/app'
part, parts = int(sys.argv[1]), int(sys.argv[2])
so = ort.SessionOptions(); so.intra_op_num_threads = 1; so.inter_op_num_threads = 1
k = Kokoro.from_session(ort.InferenceSession('models/kokoro-v1.0.onnx', so, providers=['CPUExecutionProvider']), 'models/voices-v1.0.bin')
M = 'models/sherpa-onnx-whisper-medium.en/medium.en-'
asr = sherpa_onnx.OfflineRecognizer.from_whisper(encoder=M+'encoder.int8.onnx', decoder=M+'decoder.int8.onnx',
        tokens=M+'tokens.txt', num_threads=1, language='en', task='transcribe')
src = open('gen.py').read()
ns = {}
for name in ('VOICES', 'LANG', 'VOWELS'):
    exec(re.search(rf'^{name} = .*?(?=^\w)', src, re.S | re.M).group(0), ns)
for fn in ('norm', 'from_ipa', 'trim'):
    exec(re.search(rf'^def {fn}\(.*?(?=^\S)', src, re.S | re.M).group(0), {**ns, 're': re, 'np': np}, ns)
fin = open('finalize.py').read()
exec(re.search(r'^def loose\(.*?(?=^\S)', fin, re.S | re.M).group(0), {'re': re}, ns)
slug = lambda s: re.sub(r'[^a-z0-9]+', '_', s.lower()).strip('_')

def heard(a, sr):
    a = np.concatenate([np.zeros(int(sr*.3), 'float32'), a.astype('float32'), np.zeros(int(sr*.3), 'float32')])
    s = asr.create_stream(); s.accept_waveform(sr, a); asr.decode_stream(s); return s.result.text

def phon(t, lang):
    t = re.sub(r"[^A-Za-z0-9' -]", ' ', t).strip()
    return re.sub(r'[ˈˌ ː.]', '', k.tokenizer.phonemize(t, lang)) if t else ''

words = {w['word']: w for f in glob.glob(APP + '/assets/content/vocabulary/*.json')
         for t in json.load(open(f))['topics'] for w in t['words']}
items = [r for i, r in enumerate(json.load(open('review.json'))) if i % parts == part]
out = open(f'recheck_{part}.jsonl', 'a')
done = {(j['acc'], j['word']) for f in glob.glob('recheck_*.jsonl') for j in map(json.loads, open(f))}
for acc, text, _, _ in items:
    if (acc, text) in done: continue
    w = words[text]; lang = ns['LANG'][acc]
    target = phon(text, lang)
    best = None
    tries = [(v, False) for v in ns['VOICES'][acc]] + [(ns['VOICES'][acc][0], True)]
    for voice, use_ipa in tries:
        if use_ipa:
            ph = ns['from_ipa'](w['ipa'][acc], acc)
            if ' ' in text or not ph: continue
            a, sr = k.create(ph, voice=voice, speed=0.9, is_phonemes=True)
        else:
            a, sr = k.create(text, voice=voice, speed=0.9, lang=lang)
        a = ns['trim'](a, sr); got = heard(a, sr)
        lg, lt = ns['loose'](got), ns['loose'](text)
        exact = lg == lt or (lg.endswith(lt) and len(lg) - len(lt) <= 2 and len(lt) >= 5)
        sim = 1.0 if exact else difflib.SequenceMatcher(None, target, phon(got, lang)).ratio()
        if best is None or sim > best[0]: best = (sim, a, sr, voice, use_ipa, got)
        if exact: break
    sim, a, sr, voice, use_ipa, got = best
    keep = sim >= 0.85
    if keep: sf.write(f'wav/{acc}/{slug(text)}.wav', a, sr)
    out.write(json.dumps({'acc': acc, 'word': text, 'keep': keep, 'sim': round(sim, 2), 'voice': voice,
                          'ipa': use_ipa, 'heard': got, 'target': target}, ensure_ascii=False) + '\n'); out.flush()
