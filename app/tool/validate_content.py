#!/usr/bin/env python3
"""Validate English with me content files against CONTENT_SCHEMA.md.

Usage:
  python3 tool/validate_content.py FILE.json [FILE.json ...]
  python3 tool/validate_content.py --all          # every file in assets/content

The section (vocabulary / reading / writing) is taken from the parent folder.
Prints a short report per file and exits with status 1 if there are errors.
"""
import json
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent / "assets" / "content"

ROMAN = re.compile(r"^(i|ii|iii|iv|v|vi|vii|viii|ix|x|xi|xii)  \S")
WORD_LIMITS = {"ONE WORD": 1, "TWO WORDS": 2, "THREE WORDS": 3}


def norm(s):
    s = s.replace("\u2019", "'").replace("\u2018", "'")
    s = s.replace("\u201c", '"').replace("\u201d", '"')
    s = s.replace("\u2013", "-").replace("\u2014", "-")
    return re.sub(r"\s+", " ", s).strip().lower()


def stem_in(word, text):
    """True if `word` (or an inflected form of it) appears in `text`."""
    t = norm(text)
    w = norm(word)
    if w in t:
        return True
    parts = w.split()
    stems = [p[:-2] if len(p) > 5 else (p[:-1] if len(p) > 3 else p) for p in parts]
    pattern = r"\b" + r"\w*\W+".join(re.escape(s) for s in stems)
    return re.search(pattern, t) is not None


class Report:
    def __init__(self, name):
        self.name = name
        self.errors = []
        self.warnings = []
        self.info = []

    def err(self, where, msg):
        self.errors.append(f"{where}: {msg}")

    def warn(self, where, msg):
        self.warnings.append(f"{where}: {msg}")


def need(r, obj, where, *fields):
    ok = True
    for f in fields:
        v = obj.get(f)
        if v is None or (isinstance(v, (str, list)) and len(v) == 0):
            r.err(where, f"missing or empty '{f}'")
            ok = False
    return ok


def check_vocab(data, r):
    topics = data.get("topics")
    if not isinstance(topics, list) or not topics:
        r.err("root", "'topics' must be a non-empty list")
        return
    total = 0
    for ti, t in enumerate(topics):
        tw = f"topic[{ti}] {t.get('id')}"
        need(r, t, tw, "id", "title", "titleUz", "category", "words")
        if t.get("category") not in ("task1", "task2", "academic"):
            r.err(tw, "category must be task1, task2 or academic")
        seen = set()
        per_stage = {1: 0, 2: 0, 3: 0}
        for wi, w in enumerate(t.get("words", [])):
            ww = f"{tw} word[{wi}] {w.get('word')}"
            if not need(r, w, ww, "word", "pos", "stage", "definition", "uz",
                        "collocations", "example", "synonyms"):
                continue
            key = w["word"].lower()
            if key in seen:
                r.err(ww, "duplicate word in topic")
            seen.add(key)
            if w["stage"] not in (1, 2, 3):
                r.err(ww, "stage must be 1, 2 or 3")
            else:
                per_stage[w["stage"]] += 1
            if len(w["collocations"]) < 3:
                r.err(ww, "needs at least 3 collocations")
            for c in w["collocations"]:
                if not stem_in(w["word"], c):
                    r.warn(ww, f"collocation does not contain the word: {c!r}")
            if not stem_in(w["word"], w["example"]):
                r.err(ww, "example does not contain the word")
            if not w["example"].rstrip().endswith((".", "?", "!")):
                r.warn(ww, "example should be a full sentence")
            total += 1
        r.info.append(f"{t.get('id')}: {per_stage[1]}/{per_stage[2]}/{per_stage[3]} words (stage 1/2/3)")
    r.info.append(f"total words: {total}")


def check_reading(data, r):
    passages = data.get("passages")
    if not isinstance(passages, list) or not passages:
        r.err("root", "'passages' must be a non-empty list")
        return
    for pi, p in enumerate(passages):
        pw = f"passage[{pi}] {p.get('id')}"
        if not need(r, p, pw, "id", "stage", "title", "topic", "skill",
                    "paragraphs", "groups"):
            continue
        if p["stage"] not in (1, 2, 3):
            r.err(pw, "stage must be 1, 2 or 3")
        text = norm(" ".join(p["paragraphs"]))
        words = len(" ".join(p["paragraphs"]).split())
        letters = [chr(65 + i) for i in range(len(p["paragraphs"]))]
        types = set()
        nq = 0
        for gi, g in enumerate(p["groups"]):
            gw = f"{pw} group[{gi}] {g.get('type')}"
            need(r, g, gw, "type", "instructions", "questions")
            gt = g.get("type")
            types.add(gt)
            if gt not in ("tfng", "ynng", "mcq", "match", "gap"):
                r.err(gw, "unknown type")
                continue
            opts = g.get("options")
            if gt == "match":
                if not opts or len(set(opts)) != len(opts):
                    r.err(gw, "match group needs unique 'options'")
                    opts = opts or []
                if any(ROMAN.match(o) for o in opts) and not all(ROMAN.match(o) for o in opts):
                    r.err(gw, "heading options must all look like 'iv  Heading'")
                if all(len(o) == 1 and o.isalpha() for o in opts):
                    bad = [o for o in opts if o not in letters]
                    if bad:
                        r.err(gw, f"paragraph letters not in passage: {bad}")
            limit = None
            for k, v in WORD_LIMITS.items():
                if k in g.get("instructions", "").upper():
                    limit = v
            for qi, q in enumerate(g.get("questions", [])):
                nq += 1
                qw = f"{gw} q[{qi}]"
                if not need(r, q, qw, "prompt", "answer", "explanation"):
                    continue
                ans = q["answer"]
                if gt == "tfng" and ans not in ("True", "False", "Not Given"):
                    r.err(qw, "answer must be True, False or Not Given")
                if gt == "ynng" and ans not in ("Yes", "No", "Not Given"):
                    r.err(qw, "answer must be Yes, No or Not Given")
                if gt == "mcq":
                    o = q.get("options") or []
                    if len(o) < 3 or ans not in o:
                        r.err(qw, "mcq needs 3-5 options including the answer")
                if gt == "match" and ans not in (opts or []):
                    r.err(qw, "answer is not one of the group options")
                if gt == "gap":
                    acc = q.get("accept") or []
                    if not acc:
                        r.err(qw, "gap needs 'accept'")
                    if norm(ans) not in text:
                        r.err(qw, f"gap answer not found in passage: {ans!r}")
                    if limit and len(ans.split()) > limit:
                        r.err(qw, f"answer longer than word limit {limit}")
                    if "______" not in q["prompt"]:
                        r.warn(qw, "gap prompt should contain ______")
                ev = q.get("evidence", "")
                if not ev and ans != "Not Given":
                    r.err(qw, "evidence is required")
                if ev and norm(ev) not in text:
                    r.err(qw, f"evidence not found verbatim in passage: {ev[:60]!r}")
        if len(types) < 3:
            r.warn(pw, f"only {len(types)} group types: {sorted(types)}")
        r.info.append(f"{p['id']} (stage {p['stage']}): {words} words, {nq} questions, types {sorted(types)}")


def check_writing(data, r):
    lessons = data.get("lessons", [])
    exercises = data.get("exercises", [])
    if not lessons and not exercises:
        r.err("root", "file needs 'lessons' and/or 'exercises'")
    for li, l in enumerate(lessons):
        lw = f"lesson[{li}] {l.get('id')}"
        if not need(r, l, lw, "id", "stage", "task", "title", "titleUz", "summary", "sections"):
            continue
        if l["stage"] not in (1, 2, 3):
            r.err(lw, "stage must be 1, 2 or 3")
        if l["task"] not in ("Task 1", "Task 2", "Both"):
            r.err(lw, "task must be 'Task 1', 'Task 2' or 'Both'")
        for si, s in enumerate(l["sections"]):
            sw = f"{lw} section[{si}]"
            need(r, s, sw, "heading")
            if not (s.get("text") or s.get("bullets") or s.get("examples")):
                r.err(sw, "needs text, bullets or examples")
            for ei, e in enumerate(s.get("examples", [])):
                need(r, e, f"{sw} example[{ei}]", "text")
        r.info.append(f"lesson {l['id']} (stage {l['stage']}, {l['task']}): {len(l['sections'])} sections")
    for xi, x in enumerate(exercises):
        xw = f"exercise[{xi}] {x.get('id')}"
        if not need(r, x, xw, "id", "stage", "task", "title", "instructions", "items"):
            continue
        if x["stage"] not in (1, 2, 3):
            r.err(xw, "stage must be 1, 2 or 3")
        if x["task"] not in ("Task 1", "Task 2", "Both"):
            r.err(xw, "task must be 'Task 1', 'Task 2' or 'Both'")
        for ii, it in enumerate(x["items"]):
            iw = f"{xw} item[{ii}]"
            if not need(r, it, iw, "prompt", "answer", "explanation"):
                continue
            o = it.get("options")
            if o:
                if len(o) < 2 or len(set(o)) != len(o) or it["answer"] not in o:
                    r.err(iw, "options must be unique and include the answer")
            elif not it.get("accept"):
                r.err(iw, "typed item needs 'accept'")
        if not 8 <= len(x["items"]) <= 15:
            r.warn(xw, f"{len(x['items'])} items (aim for 10-12)")
        r.info.append(f"exercise {x['id']} (stage {x['stage']}, {x['task']}): {len(x['items'])} items")


CHECKERS = {"vocabulary": check_vocab, "reading": check_reading, "writing": check_writing}


def collect_ids(paths):
    """Errors for ids that are used in more than one place across files."""
    seen = {}
    errors = []
    for p in paths:
        try:
            data = json.loads(p.read_text(encoding="utf-8"))
        except Exception:
            continue
        for key in ("passages", "lessons", "exercises"):
            for item in data.get(key, []):
                i = item.get("id")
                if i in seen:
                    errors.append(f"duplicate id {i!r} in {p.name} and {seen[i]}")
                seen[i] = p.name
    return errors


def main(argv):
    if not argv:
        print(__doc__)
        return 2
    if argv == ["--all"]:
        paths = sorted(ROOT.glob("*/*.json"))
    else:
        paths = [pathlib.Path(a).resolve() for a in argv]
    failed = False
    for p in paths:
        section = p.parent.name
        r = Report(p.name)
        try:
            data = json.loads(p.read_text(encoding="utf-8"))
        except Exception as e:  # noqa: BLE001
            print(f"\n== {p.name}: INVALID JSON: {e}")
            failed = True
            continue
        if section not in CHECKERS:
            print(f"\n== {p.name}: unknown section folder {section!r}")
            failed = True
            continue
        CHECKERS[section](data, r)
        print(f"\n== {section}/{p.name}")
        for line in r.info:
            print("  " + line)
        for w in r.warnings:
            print("  WARNING " + w)
        for e in r.errors:
            print("  ERROR " + e)
        print("  " + ("OK" if not r.errors else f"{len(r.errors)} error(s)"))
        failed |= bool(r.errors)
    if argv == ["--all"]:
        for e in collect_ids(paths):
            print("ERROR " + e)
            failed = True
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
