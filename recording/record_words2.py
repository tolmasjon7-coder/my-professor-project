"""Record single words without the extra sound Kokoro makes before (and
sometimes after) a word that it reads on its own ("a hitch" for "hitch").

Read alone, most words start with a short uh-like sound of 0.1 s. Read as the
next sentence after a short one, they do not. So every word is read after
"And now the next word is this one.", cut out at the silence around it, and
kept only when
  * the sound starts where the model placed the first phoneme (no lead-in),
  * nothing voiced comes before a voiceless first sound or after a voiceless
    last one, and
  * speech recognition hears exactly the word, or one that sounds the same,
    without an extra "a", "an" or "the".

Usage: python record_words2.py LIST.json CHUNK CHUNKS PART PARTS OUTDIR
LIST.json: [[text, slug, accent], ...]; a fourth item gives the phonemes to
read, for words the model would pronounce wrongly.
"""
import sys, re, os, json, subprocess, shutil, difflib
from pathlib import Path
import numpy as np, onnx, onnxruntime as ort, sherpa_onnx
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from spoken import canon
from kokoro_onnx import Kokoro

if not shutil.which('ffmpeg'):
    sys.exit('ffmpeg is missing')
lst, chunk, chunks, part, parts, out = sys.argv[1], *map(int, sys.argv[2:6]), Path(sys.argv[6])

# --- the voice model, with its phoneme lengths as a second output
LEN = '/encoder/Clip_output_0'; MODEL = f'models/kokoro-len.{part}.onnx'
if not os.path.exists(MODEL):
    m = onnx.load('models/kokoro-v1.0.onnx')
    m.graph.output.append(onnx.helper.make_tensor_value_info(LEN, onnx.TensorProto.FLOAT, None))
    onnx.save(m, MODEL); del m
so = ort.SessionOptions(); so.intra_op_num_threads = 1; so.inter_op_num_threads = 1
sess = ort.InferenceSession(MODEL, so, providers=['CPUExecutionProvider'])
k = Kokoro.from_session(sess, 'models/voices-v1.0.bin')
NAMES = [i.name for i in sess.get_inputs()]
LANG = {'uk': 'en-gb', 'us': 'en-us'}
BEFORE = {a: k.tokenizer.phonemize('And now the next word is this one', l) + '. ' for a, l in LANG.items()}
SR = 24000


def read(ph, voice, acc, speed=0.9):
    """The reading, and the samples where the word starts, its last phoneme
    starts and it ends (the sound itself comes about 80 ms earlier)."""
    a, b = k.tokenizer.tokenize(BEFORE[acc]), k.tokenizer.tokenize(ph)
    t = a + b + k.tokenizer.tokenize('.')
    wav, d = sess.run(None, {
        NAMES[0]: np.array([[0, *t, 0]], dtype=np.int64),
        NAMES[1]: np.array(k.get_voice_style(voice)[len(t)], dtype=np.float32),
        NAMES[2]: np.array([speed], dtype=np.float32)})
    at = np.cumsum(d.squeeze()) * 600
    return wav.squeeze(), int(at[len(a)]), int(at[len(a) + len(b) - 1]), int(at[len(a) + len(b)])


# --- is there anything before or after the word?
F=120  # 5 ms
def env(a):
    n=len(a)//F; e=np.sqrt((a[:n*F].reshape(n,F)**2).mean(1)); return 20*np.log10(e+1e-7)
def runs(m):
    out=[];s=None
    for i,x in enumerate(m):
        if x and s is None:s=i
        if not x and s is not None: out.append((s,i)); s=None
    if s is not None: out.append((s,len(m)))
    return out
def edges(a,p,q,thr=-36,gap=8):
    """lead: ms of sound before the first phoneme mark; tail: ms of sound after the last mark. None: no silence."""
    e=env(a); P,Q=p//F,q//F; pk=e[max(0,P-10):Q+1].max(); quiet=e<pk+thr; R=[r for r in runs(quiet) if r[1]-r[0]>=gap]
    L=[r for r in R if r[1]<=P+6]; T=[r for r in R if r[0]>=Q-14]
    lead=(P-L[-1][1])*5 if L else None; tail=(T[0][0]-Q)*5 if T else None
    return lead,tail,(L[-1][1]*F if L else None),(T[0][0]*F if T else None)
VOICELESS=set('ptkfsʃθhc')
def voiced(a):
    """Per 5 ms frame: level (dB) of the 80-900 Hz band minus that of 2-8 kHz, and the low band's own level."""
    N=480; n=(len(a)-N)//F; ix=np.arange(N)[None]+F*np.arange(n)[:,None]; S=np.abs(np.fft.rfft(a[ix]*np.hanning(N),axis=1))**2
    lo=10*np.log10(S[:,2:19].sum(1)+1e-9); hi=10*np.log10(S[:,40:161].sum(1)+1e-9); return lo,hi
def judge(a,p,q,ph,r):
    """Problems in a reading whose phonemes run from sample p to q, and where to cut it."""
    bare=[c for c in ph if c not in 'ˈˌ ː.']; first,last=bare[0],bare[-1]
    lead,_,s,_=edges(a,p,q); bad=[]
    if s is None or lead>(160 if first in 'sʃfθhʧ' else 115): bad.append(f'lead{lead}')
    lo,hi=voiced(a); P,Q=p//F-2,q//F-2; pk=lo[max(0,P):Q].max(); v=(lo>pk-26)&(lo>hi+3)
    if s is not None and first in VOICELESS:
        z=v[s//F-2:P-(6 if first=='h' else 10)]       # voicing before a voiceless first sound
        if z.sum()>=5: bad.append(f'pre{z.sum()*5}')
    e=env(a); m=e[max(0,P-10):Q].max(); end=len(e)
    # the word ends at the last sound that is not cut off by silence from the word
    k=Q-16
    while k<end and not (e[k:k+6]<m-36).all(): k+=1
    if (k-Q)*5>20: bad.append(f'tail{(k-Q)*5}')
    if last in VOICELESS:
        from_=(r//F+2) if r else Q-20
        noisy=np.where((hi[:k]>lo[:k])&(e[:len(hi)][:k]>m-40))[0]; from_=max(from_,noisy[-1]+1 if len(noisy) else 0)
        if from_<k:
            z=v[from_:k]
            if z.sum()>=5: bad.append(f'post{z.sum()*5}')
    return bad,(max(0,s-F*2) if s is not None else None),min(len(a),k*F+F*4)

# --- speech recognition: the small model first, the stronger one when it doubts
def recogniser(n):
    M = f'models/sherpa-onnx-whisper-{n}/{n}-'
    return sherpa_onnx.OfflineRecognizer.from_whisper(encoder=M+'encoder.int8.onnx', decoder=M+'decoder.int8.onnx',
        tokens=M+'tokens.txt', num_threads=1, language='en', task='transcribe')
SMALL, MEDIUM = recogniser('small.en'), recogniser('medium.en')
PRE = re.compile(r"^(a|an|the|i|uh|um|oh|and)\b", re.I)


def norm(s):
    s = s.lower().replace('24', 'twenty four').replace('-', ' ')
    s = re.sub(r"[^a-z' ]+", ' ', s)
    s = re.sub(r'\s+', ' ', s).strip()
    for a, b in (('yze', 'yse'), ('iza', 'isa'), ('ize', 'ise'), ('izi', 'isi'), ('our', 'or'), ('ll', 'l'), ('tre', 'ter')):
        s = s.replace(a, b)
    s = re.sub(r"^(a|an|the) (?!.*\bthe\b)", '', s) if not s.startswith('the ') else s
    return s

def loose(s):
    s = s.lower().replace('24', 'twentyfour')
    s = re.sub(r'[^a-z]', '', s)
    for a, b in (('ae', 'e'), ('oe', 'e'), ('eing', 'ing'), ('eable', 'able'), ('ogue', 'og'), ('yse', 'yze'),
                 ('ise', 'ize'), ('isa', 'iza'), ('our', 'or'), ('ll', 'l'), ('tre', 'ter'), ('ence', 'ense')):
        s = s.replace(a, b)
    return re.sub(r'^(a|an|the)', '', s)

def heard(asr, a, sr=SR):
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


VOICES = {'uk': ['bf_emma', 'bm_george', 'bf_isabella', 'bm_lewis'],
          'us': ['af_heart', 'am_michael', 'af_bella', 'af_sarah']}
SPARE = {'uk': ['bf_alice', 'bm_daniel'], 'us': ['am_fenrir', 'af_nicole']}


def cut(a, s, e):
    a = a[s:e].astype('float64').copy()
    f, g = min(len(a), 120), min(len(a), 480)
    a[:f] *= np.linspace(0, 1, f); a[-g:] *= np.linspace(1, 0, g)
    a = a / (np.abs(a).max() + 1e-9) * 0.89
    return np.concatenate([np.zeros(int(SR*.05)), a, np.zeros(int(SR*.08))])


def plain(p):
    for a, b in (('ɐ', 'ə'), ('ᵻ', 'ɪ'), ('ɾ', 't'), ('æ', 'a'), ('i', 'ɪ')):
        p = p.replace(a, b)
    return p

def same(got, text, target, lang):
    """1.0: the word itself; otherwise how alike the two sound; 0: extra word."""
    got, text = canon(got), canon(text)
    # "a lot" for "allot", "pigeon" for "pidgin": other letters, same sounds
    if got and plain(phon(got, lang)) == plain(target):
        return 1.0
    if PRE.match(re.sub(r'^[^A-Za-z]+', '', got)) and not PRE.match(text):
        return 0.0
    if loose(got) == loose(text) or norm(got) == norm(text):
        return 1.0
    return difflib.SequenceMatcher(None, target, phon(got, lang)).ratio()


tasks = [t for i, t in enumerate(json.load(open(lst))) if i % chunks == chunk]
tasks = [t for i, t in enumerate(tasks) if i % parts == part]
out.mkdir(parents=True, exist_ok=True)
log = open(out / f'w2log_{chunk}_{part}.jsonl', 'a')
for text, slug, acc, *given in tasks:
    lang = LANG[acc]; ph = given[0] if given else k.tokenizer.phonemize(text, lang)
    target = re.sub(r'[ˈˌ ː.]', '', ph)
    # The voices take turns, so words are read by women and men alike.
    n = sum(slug.encode()) % len(VOICES[acc]); order = VOICES[acc][n:] + VOICES[acc][:n] + SPARE[acc]
    kept, why = None, []
    for v, speed in [(v, 0.9) for v in order] + [(v, 1.0) for v in order[:2]]:
        try:
            a, p, r, q = read(ph, v, acc, speed)
            bad, s, e = judge(a, p, q, ph, r)
        except Exception as x:
            why.append(f'{v}:{type(x).__name__}'); continue
        if bad:
            why.append(f"{v}:{'+'.join(bad)}"); continue
        clip = cut(a, s, e); got = heard(SMALL, clip); sim = same(got, text, target, lang)
        if sim < 1:
            got = heard(MEDIUM, clip); sim = same(got, text, target, lang)
        if sim >= 0.85:
            kept = (clip, v, got, sim); break
        why.append(f'{v}:heard {got} {sim:.2f}')
    if kept:
        dst = out / acc / letter(slug) / f'{slug}.mp3'; dst.parent.mkdir(parents=True, exist_ok=True)
        mp3(kept[0], SR, dst)
    log.write(json.dumps({'word': text, 'slug': slug, 'acc': acc, 'ok': bool(kept), 'voice': kept and kept[1], 'heard': kept and kept[2],
                          'sim': kept and round(kept[3], 3), 'why': why}) + '\n'); log.flush()
