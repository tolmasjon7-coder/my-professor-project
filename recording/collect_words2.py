"""Replace the old single-word recordings with the clean ones from the
downloaded artifacts; a word with no clean recording in any voice loses its
old one (better no button than an extra sound). Words that a stopped chunk
never reached keep what they have.

Usage: python collect_words2.py ielts|general DOWNLOADS
"""
import glob, gzip, json, os, re, shutil, sys

kind, dl = sys.argv[1:3]
root = 'ielts/' if kind == 'ielts' else ''
slug = lambda s: re.sub(r'[^a-z0-9]+', '_', s.lower()).strip('_')
letter = lambda s: s[0] if 'a' <= s[:1] <= 'z' else '0'
# Words the model mispronounces are read from their IPA by the general_fix run;
# the general run must not put its readings of them back.
fix = 'recording/words2_general_fix.json'
other = {(acc, s) for _, s, acc, _ in json.load(open(fix))} if kind == 'general' and os.path.exists(fix) else set()
kept = removed = 0
lines = []
for d in sorted(glob.glob(f'{dl}/w2-clips-*')):
    for f in sorted(glob.glob(f'{d}/w2log_*.jsonl')):
        for l in open(f):
            j = json.loads(l); lines.append(l)
            s = j.get('slug') or slug(j['word'])
            if (j['acc'], s) in other:
                continue
            rel = f"{j['acc']}/{letter(s)}/{s}.mp3"; dst = root + rel
            if j['ok'] and os.path.exists(f'{d}/{rel}'):
                os.makedirs(os.path.dirname(dst), exist_ok=True); shutil.copy(f'{d}/{rel}', dst); kept += 1
            elif not j['ok'] and os.path.exists(dst):
                os.remove(dst); removed += 1
os.makedirs('recording/logs', exist_ok=True)
with gzip.open(f'recording/logs/words2_{kind}.jsonl.gz', 'wt') as g:
    g.writelines(lines)
print(len(lines), 'words checked;', kept, 'clean recordings;', removed, 'old recordings removed')
