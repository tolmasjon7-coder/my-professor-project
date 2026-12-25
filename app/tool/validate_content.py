#!/usr/bin/env python3
"""Validate English with me content files against CONTENT_SCHEMA.md.

Usage:
  python3 tool/validate_content.py FILE.json [FILE.json ...]
  python3 tool/validate_content.py --all          # every file in assets/content
  python3 tool/validate_content.py --dupes FILE   # words in FILE already used elsewhere

The section (vocabulary / reading / writing / tests) is taken from the parent
folder.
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
    parts = re.split(r"[\s-]+", w)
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


LEVELS = ("A1", "A2", "B1", "B2", "C1", "C2")
LEVEL_SOURCES = ("CEFR-J", "Octanove", "derived", "estimate")
POS = ("noun", "verb", "adjective", "adverb", "phrasal verb", "noun phrase",
       "verb phrase", "adjective phrase", "adverb phrase",
       "prepositional phrase", "linking phrase", "phrase", "conjunction",
       "preposition", "determiner", "pronoun")
PATTERN_POS = ("verb", "adjective", "phrasal verb")


def sentence(text):
    return isinstance(text, str) and text.strip().endswith((".", "?", "!"))


def word_forms(w):
    """The headword plus its listed forms ("falls, falling, fell, fallen")."""
    forms = [w["word"]]
    for part in re.split(r"[,;]", w.get("forms") or ""):
        part = re.sub(r"^[^:]*:", "", part).strip()  # "plural: criteria"
        part = re.sub(r"\(.*?\)", "", part).strip()
        if part and len(part.split()) <= 6:
            forms.append(part)
    return forms


def has_word(w, text):
    return any(stem_in(f, text) for f in word_forms(w))


def check_rich_word(w, ww, r):
    """Dictionary-style fields: pronunciation, level, patterns, more
    examples, other meanings, a usage note and the word family."""
    if w["pos"] not in POS:
        r.err(ww, f"pos must be one of {POS}: {w['pos']!r}")
    ipa = w.get("ipa")
    if not isinstance(ipa, dict) or not ipa.get("uk") or not ipa.get("us"):
        r.err(ww, "needs ipa {uk, us}")
    else:
        for k in ("uk", "us"):
            v = ipa[k]
            if not (v.startswith("/") and v.endswith("/") and len(v) > 2):
                r.err(ww, f"ipa.{k} must look like /.../: {v!r}")
    if w.get("level") not in LEVELS:
        r.err(ww, f"level must be one of {LEVELS}")
    if w.get("levelSource", "estimate") not in LEVEL_SOURCES:
        r.err(ww, f"levelSource must be one of {LEVEL_SOURCES}")
    for k in ("register", "forms", "usage"):
        if k in w and (not isinstance(w[k], str) or not w[k].strip()):
            r.err(ww, f"{k} must be a non-empty string")
    if len(w.get("usage", "")) < 40:
        r.err(ww, "needs a usage note (when to use it, vs close words), 40+ chars")
    examples = [w["example"]]
    pats = w.get("patterns", [])
    if not isinstance(pats, list):
        r.err(ww, "patterns must be a list")
        pats = []
    if w["pos"] in PATTERN_POS and not pats:
        r.err(ww, "verbs and adjectives need at least 1 grammar pattern")
    for p in pats:
        if not isinstance(p, dict) or not p.get("pattern") or not p.get("example"):
            r.err(ww, "pattern needs 'pattern' and 'example'")
            continue
        if not stem_in(w["word"], p["pattern"]):
            r.warn(ww, f"pattern does not contain the word: {p['pattern']!r}")
        if not has_word(w, p["example"]):
            r.err(ww, f"pattern example does not contain the word: {p['example']!r}")
        if not sentence(p["example"]):
            r.err(ww, f"pattern example should be a full sentence: {p['example']!r}")
        examples.append(p["example"])
    extra = w.get("extraExamples", [])
    if not isinstance(extra, list) or len(extra) < 2:
        r.err(ww, "needs at least 2 extraExamples")
        extra = extra if isinstance(extra, list) else []
    for e in extra:
        if not has_word(w, e):
            r.err(ww, f"extra example does not contain the word: {e!r}")
        if not sentence(e):
            r.err(ww, f"extra example should be a full sentence: {e!r}")
        examples.append(e)
    senses = w.get("senses", [])
    if not isinstance(senses, list):
        r.err(ww, "senses must be a list")
        senses = []
    for si, sn in enumerate(senses):
        sw = f"{ww} sense[{si}]"
        if not isinstance(sn, dict) or not sn.get("definition"):
            r.err(sw, "needs a definition")
            continue
        if sn.get("pos") is not None and sn["pos"] not in POS:
            r.err(sw, f"pos must be one of {POS}: {sn['pos']!r}")
        if sn["definition"].strip().lower() == w["definition"].strip().lower():
            r.err(sw, "repeats the main definition")
        ex = sn.get("examples")
        if not isinstance(ex, list) or not ex:
            r.err(sw, "needs at least 1 example")
            continue
        for e in ex:
            if not has_word(w, e):
                r.warn(sw, f"example does not contain the word: {e!r}")
            if not sentence(e):
                r.err(sw, f"example should be a full sentence: {e!r}")
            examples.append(e)
    lowered = [norm(e) for e in examples]
    if len(set(lowered)) != len(lowered):
        r.err(ww, "the same example is used twice")
    fam = w.get("family", [])
    if not isinstance(fam, list):
        r.err(ww, "family must be a list")
        fam = []
    for f in fam:
        if not isinstance(f, dict) or not f.get("word") or not f.get("pos"):
            r.err(ww, "family entries need 'word' and 'pos'")


def check_vocab(data, r):
    topics = data.get("topics")
    if not isinstance(topics, list) or not topics:
        r.err("root", "'topics' must be a non-empty list")
        return
    total = 0
    for ti, t in enumerate(topics):
        tw = f"topic[{ti}] {t.get('id')}"
        need(r, t, tw, "id", "title", "titleUz", "category", "words")
        if t.get("category") not in ("task1", "task2", "academic", "reading", "advanced"):
            r.err(tw, "category must be task1, task2, academic, reading or advanced")
        seen = set()
        per_stage = {1: 0, 2: 0, 3: 0}
        for wi, w in enumerate(t.get("words", [])):
            ww = f"{tw} word[{wi}] {w.get('word')}"
            if not need(r, w, ww, "word", "pos", "stage", "definition", "uz",
                        "collocations", "example"):
                continue
            # Technical nouns may have no true synonym: an empty list is
            # allowed (the quiz then asks by definition), a missing one is not.
            if not isinstance(w.get("synonyms"), list):
                r.err(ww, "'synonyms' must be a list (it may be empty)")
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
            if not has_word(w, w["example"]):
                r.err(ww, "example does not contain the word")
            if not w["example"].rstrip().endswith((".", "?", "!")):
                r.warn(ww, "example should be a full sentence")
            check_rich_word(w, ww, r)
            total += 1
        r.info.append(f"{t.get('id')}: {per_stage[1]}/{per_stage[2]}/{per_stage[3]} words (stage 1/2/3)")
    r.info.append(f"total words: {total}")


def check_reading(data, r):
    passages = data.get("passages")
    if not isinstance(passages, list) or not passages:
        r.err("root", "'passages' must be a non-empty list")
        return
    for pi, p in enumerate(passages):
        if not isinstance(p, dict):
            r.err(f"passage[{pi}]", "must be an object")
            continue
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


def check_tests(data, r):
    tests = data.get("tests")
    if not isinstance(tests, list) or not tests:
        r.err("root", "'tests' must be a non-empty list")
        return
    for ti, t in enumerate(tests):
        tw = f"test[{ti}] {t.get('id')}"
        if not need(r, t, tw, "id", "title", "passages"):
            continue
        if len(t["passages"]) != 3:
            r.err(tw, "a full test needs exactly 3 passages")
        sub = Report(tw)
        check_reading({"passages": t["passages"]}, sub)
        r.errors += [f"{tw} {e}" for e in sub.errors]
        r.warnings += [f"{tw} {w}" for w in sub.warnings]
        r.info += [f"{tw} {i}" for i in sub.info]
        nq = sum(len(g.get("questions", [])) for p in t["passages"]
                 if isinstance(p, dict) for g in p.get("groups", []))
        if nq != 40:
            r.err(tw, f"a full test needs exactly 40 questions, found {nq}")
        stages = [p.get("stage") for p in t["passages"] if isinstance(p, dict)]
        if stages != [1, 2, 3]:
            r.warn(tw, f"passages should rise in difficulty (stages 1, 2, 3), found {stages}")
        r.info.append(f"{tw}: {nq} questions")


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
    check_exercises(exercises, r, ("Task 1", "Task 2", "Both"))


def uses_chunk(text, alternatives):
    """True when text contains one of the alternatives as whole words."""
    t = " " + re.sub(r"[^a-z0-9']+", " ", text.lower().replace("’", "'")) + " "
    return any(" " + re.sub(r"[^a-z0-9']+", " ", a.lower()).strip() + " " in t for a in alternatives)


def check_exercises(exercises, r, tasks):
    for xi, x in enumerate(exercises):
        xw = f"exercise[{xi}] {x.get('id')}"
        if not need(r, x, xw, "id", "stage", "task", "title", "instructions", "items"):
            continue
        if x["stage"] not in (1, 2, 3):
            r.err(xw, "stage must be 1, 2 or 3")
        if x["task"] not in tasks:
            r.err(xw, "task must be one of " + ", ".join(tasks))
        for ii, it in enumerate(x["items"]):
            iw = f"{xw} item[{ii}]"
            if not need(r, it, iw, "prompt", "answer", "explanation"):
                continue
            o = it.get("options")
            if it.get("kind") == "rewrite":
                groups = it.get("mustUse")
                if not groups or not all(isinstance(g, list) and g and all(isinstance(a, str) and a.strip() for a in g) for g in groups):
                    r.err(iw, "rewrite needs 'mustUse': a list of non-empty lists of phrases")
                elif not all(uses_chunk(it["answer"], g) for g in groups):
                    r.err(iw, "the model answer does not use every 'mustUse' group")
                if o:
                    r.err(iw, "rewrite items have no options")
            elif it.get("kind") not in (None, "rewrite"):
                r.err(iw, "unknown kind")
            elif o:
                if len(o) < 2 or len(set(o)) != len(o) or it["answer"] not in o:
                    r.err(iw, "options must be unique and include the answer")
            elif not it.get("accept"):
                r.err(iw, "typed item needs 'accept'")
        if not 8 <= len(x["items"]) <= 15:
            r.warn(xw, f"{len(x['items'])} items (aim for 10-12)")
        r.info.append(f"exercise {x['id']} (stage {x['stage']}, {x['task']}): {len(x['items'])} items")


def check_reading_skills(data, r):
    exercises = data.get("exercises", [])
    if not exercises:
        r.err("root", "file needs 'exercises'")
    check_exercises(exercises, r, ("Reading",))


GRAMMAR_CATEGORIES = ("tenses", "sentences", "nouns", "verbs", "modality",
                      "linking", "comparison", "emphasis", "punctuation")


def check_grammar(data, r):
    units = data.get("units", [])
    if not units:
        r.err("root", "file needs 'units'")
    for ui, u in enumerate(units):
        uw = f"unit[{ui}] {u.get('id')}"
        if not need(r, u, uw, "id", "stage", "category", "title", "summary",
                    "sections", "exercises"):
            continue
        if not str(u["id"]).startswith("gr-"):
            r.err(uw, "unit ids start with 'gr-'")
        if u["stage"] not in (1, 2, 3):
            r.err(uw, "stage must be 1, 2 or 3")
        if u["category"] not in GRAMMAR_CATEGORIES:
            r.err(uw, "category must be one of " + ", ".join(GRAMMAR_CATEGORIES))
        if not 4 <= len(u["sections"]) <= 8:
            r.warn(uw, f"{len(u['sections'])} sections (aim for 5-7)")
        for si, sct in enumerate(u["sections"]):
            sw = f"{uw} section[{si}]"
            need(r, sct, sw, "heading")
            if not (sct.get("text") or sct.get("bullets") or sct.get("examples")):
                r.err(sw, "needs text, bullets or examples")
            if sct.get("uz"):
                r.err(sw, "grammar explanations are in English only (no 'uz')")
            for ei, e in enumerate(sct.get("examples", [])):
                need(r, e, f"{sw} example[{ei}]", "text")
        sets = [dict(x, stage=u["stage"], task="Grammar") for x in u["exercises"]]
        for x in u["exercises"]:
            if not str(x.get("id", "")).startswith(u["id"].replace("gr-", "grx-", 1)):
                r.err(uw, f"exercise id {x.get('id')!r} must start with "
                          f"{u['id'].replace('gr-', 'grx-', 1)!r}")
        check_exercises(sets, r, ("Grammar",))
        r.info.append(f"unit {u['id']} (stage {u['stage']}, {u['category']}): "
                      f"{len(u['sections'])} sections, "
                      f"{sum(len(x.get('items', [])) for x in u['exercises'])} items")


CHECKERS = {
    "grammar": check_grammar,
    "reading_skills": check_reading_skills,
    "vocabulary": check_vocab,
    "reading": check_reading,
    "writing": check_writing,
    "tests": check_tests,
}


def collect_ids(paths):
    """Errors for ids that are used in more than one place across files."""
    seen = {}
    errors = []
    for p in paths:
        try:
            data = json.loads(p.read_text(encoding="utf-8"))
        except Exception:
            continue
        items = [x for key in ("passages", "lessons", "exercises", "tests")
                 for x in data.get(key, [])]
        items += [p for t in data.get("tests", []) for p in t.get("passages", [])]
        items += data.get("units", [])
        items += [x for u in data.get("units", []) for x in u.get("exercises", [])]
        for item in items:
            if True:
                i = item.get("id")
                if i in seen:
                    errors.append(f"duplicate id {i!r} in {p.name} and {seen[i]}")
                seen[i] = p.name
    return errors


def vocab_words(path):
    data = json.loads(path.read_text(encoding="utf-8"))
    return [(t["id"], w["word"].lower()) for t in data.get("topics", [])
            for w in t.get("words", [])]


def duplicate_words(paths):
    """Errors for words that appear in more than one topic or file."""
    seen = {}
    errors = []
    for p in paths:
        if p.parent.name != "vocabulary":
            continue
        for topic, word in vocab_words(p):
            if word in seen and seen[word] != (p.name, topic):
                errors.append(f"duplicate word {word!r}: {p.name}/{topic} and "
                              f"{seen[word][0]}/{seen[word][1]}")
            seen.setdefault(word, (p.name, topic))
    return errors


def check_dupes(path):
    """Prints words in `path` that other vocabulary files already contain."""
    others = {}
    for p in sorted((ROOT / "vocabulary").glob("*.json")):
        if p.resolve() == path.resolve():
            continue
        for topic, word in vocab_words(p):
            others.setdefault(word, f"{p.name}/{topic}")
    clashes = [(t, w, others[w]) for t, w in vocab_words(path) if w in others]
    for t, w, where in clashes:
        print(f"DUPLICATE {t}/{w}  (already in {where})")
    print(f"{len(clashes)} duplicate(s)")
    return 1 if clashes else 0


def main(argv):
    if not argv:
        print(__doc__)
        return 2
    if len(argv) == 2 and argv[0] == "--dupes":
        return check_dupes(pathlib.Path(argv[1]))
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
        for e in collect_ids(paths) + duplicate_words(paths):
            print("ERROR " + e)
            failed = True
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
