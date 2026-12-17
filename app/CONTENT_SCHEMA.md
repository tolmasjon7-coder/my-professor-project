# English with me: content format

All learning content lives in `app/assets/content/` as JSON files, one folder per
section. The app loads **every** `.json` file in each folder, so new content is
added by adding a new file. Check every file with:

```bash
python3 app/tool/validate_content.py app/assets/content/<folder>/<file>.json
```

The validator must print `OK` with no errors before a file is committed.

## General rules

- The programme is **IELTS Academic only**.
- Learners are Uzbek speakers who already have B2. There are three stages:
  - `stage: 1` = Band 6.0 → 7.0 (B2+ → C1)
  - `stage: 2` = Band 7.0 → 8.0 (C1)
  - `stage: 3` = Band 8.0 → 9.0 (C1+ → C2)
- **All text is original.** Do not copy definitions, passages, example
  sentences or exercises from Oxford, Cambridge, Cullen or any other book or
  website. Use your own words. Standard collocations (e.g. "mitigate the
  effects of") are facts of the language and may be used.
- **Accuracy first.** British spelling (organise, behaviour, centre).
  Uzbek text in Latin script, using a straight apostrophe: o', g', and ' for
  tutuq belgisi (e.g. "ta'lim", "o'zgarish", "sog'liq").
- In reading passages, only state facts that are well established. Avoid
  precise statistics, dates or names unless you are certain they are correct;
  prefer hedged, general statements. Never invent named studies, journals or
  quotations attributed to real people. Researchers may be described
  generically ("a team of ecologists") or as clearly fictional individuals
  with ordinary names only when the question type needs named people
  (matching features); in that case do not attach them to real institutions.
- `id` values must be unique across the whole app: always use the prefix you
  were given.

## Vocabulary: `assets/content/vocabulary/*.json`

```json
{
  "topics": [
    {
      "id": "environment",
      "title": "Environment",
      "titleUz": "Atrof-muhit",
      "category": "task2",
      "words": [
        {
          "word": "mitigate",
          "pos": "verb",
          "stage": 2,
          "definition": "to make something harmful or unpleasant less severe",
          "uz": "(zararni) yumshatmoq, kamaytirmoq",
          "collocations": ["mitigate the effects of", "mitigate the risk", "help to mitigate"],
          "example": "Planting trees in cities can help to mitigate the effects of extreme heat.",
          "synonyms": ["alleviate", "lessen"]
        }
      ]
    }
  ]
}
```

- `category`: `"task2"` (essay topic vocabulary), `"task1"` (language for
  describing graphs, tables, processes and maps), `"academic"` (general
  academic writing language: linking, hedging, cause and effect, argument) or
  `"reading"` (subject vocabulary that often appears in Academic Reading
  passages: biology, earth science, psychology, history and so on).
- A `word` must be unique across **all** vocabulary files. Check a file with
  `python3 tool/validate_content.py --dupes assets/content/vocabulary/<file>.json`.
- Topics with the same `id` in different files are merged, so a file may add
  more words to an existing topic.
- `pos`: noun, verb, adjective, adverb, phrase, phrasal verb, noun phrase,
  linking phrase, etc.
- `word` may be a phrase ("rote learning", "a steady decline").
- `definition`: learner-dictionary style, your own words, one line.
- `uz`: the accurate Uzbek meaning, as a learner would say it.
- `collocations`: 3–4 strong, natural collocations that are useful in
  IELTS Writing. Each collocation **must contain the word** (or a form of it).
- `example`: one natural, IELTS-Academic-style sentence that **contains the
  word** (or a form of it, e.g. "depleted" for "deplete").
- `synonyms`: 2 (or 1 if there is no good second) near-synonyms.
- Stage reflects difficulty and band value: stage 1 = solid Band 7 words,
  stage 2 = precise Band 8 words, stage 3 = sophisticated Band 9 words.
- No duplicate `word` within a topic.

## Reading: `assets/content/reading/*.json`

```json
{
  "passages": [
    {
      "id": "r1a-coral-reefs",
      "stage": 1,
      "title": "Rebuilding Coral Reefs",
      "topic": "Environment",
      "skill": "Paraphrase recognition",
      "paragraphs": ["First paragraph...", "Second paragraph..."],
      "groups": [
        {
          "type": "tfng",
          "instructions": "Do the following statements agree with the information given in the passage? Choose TRUE, FALSE or NOT GIVEN.",
          "questions": [
            {
              "prompt": "Statement...",
              "answer": "False",
              "evidence": "exact words copied from the passage",
              "explanation": "Why, showing the paraphrase."
            }
          ]
        }
      ]
    }
  ]
}
```

Paragraphs are automatically labelled A, B, C... in the app. Questions are
numbered automatically across groups.

Group `type`s:

| type | Used for | Fields |
|---|---|---|
| `tfng` | True / False / Not Given | `answer` is `True`, `False` or `Not Given` |
| `ynng` | Yes / No / Not Given (writer's views and claims) | `answer` is `Yes`, `No` or `Not Given` |
| `mcq` | Multiple choice | each question has its own `options` (4 items); `answer` is one of them |
| `match` | Matching headings, matching information (which paragraph), matching features, matching sentence endings, summary completion **with a word box** | the group has a shared `options` list; each `answer` is exactly one of the group options |
| `gap` | Sentence completion, summary / note / table completion **from the passage**, short-answer questions | `answer` is the expected words; `accept` lists every acceptable version; the `instructions` state the word limit, e.g. "Choose NO MORE THAN TWO WORDS from the passage for each answer." |

Rules:

- Every question needs `prompt`, `answer`, `evidence` and `explanation`.
- `evidence` must be copied **exactly** from the passage (a phrase or one
  sentence). It may be `""` only for Not Given answers.
- `gap` answers must appear word-for-word in the passage and respect the word
  limit. Write the blank in the prompt as `______`.
- Matching headings: options are headings written as `"i  The cost of..."`,
  `"ii  ..."` (roman numeral, two spaces, heading). Give 2–3 more headings
  than questions. Prompts are `"Paragraph B"` etc.
- Matching information: options are paragraph letters `["A", "B", ...]`
  (one per paragraph); instructions say a letter may be used more than once.
- Summary completion with a word box: options are single words or short
  phrases (more options than gaps); each prompt is one sentence of the summary
  containing `______`.
- Explanations: English, 1–3 sentences, clearly showing which words in the
  question paraphrase which words in the passage, and why wrong options are
  wrong where useful.
- Length and difficulty:
  - stage 1: 650–800 words, 13 questions, B2+/C1 vocabulary, clear structure.
  - stage 2: 750–900 words, 13 questions, C1 vocabulary, more inference and
    hedging, at least one `ynng` or writer's-view `mcq` group.
  - stage 3: 850–1000 words, 13–14 questions, C2 vocabulary, dense academic
    argument, competing views, subtle Not Given / No distinctions.
- Each passage has **3 different group types**. Distribute answers fairly
  (e.g. TRUE, FALSE and NOT GIVEN all appear; MCQ answers not always B).

## Writing (learning, not essay submission): `assets/content/writing/*.json`

The Writing section teaches *how* to write at a higher band: structure,
vocabulary, collocations, grammar and style, with interactive exercises.
Learners do not submit essays.

```json
{
  "lessons": [
    {
      "id": "wl1-overview",
      "stage": 1,
      "task": "Task 1",
      "title": "Writing a clear overview",
      "titleUz": "Aniq umumiy xulosa (overview) yozish",
      "summary": "One-sentence summary of the lesson.",
      "sections": [
        {
          "heading": "Why the overview matters",
          "text": "Explanation in English.",
          "uz": "Qisqa o'zbekcha izoh (optional).",
          "bullets": ["optional bullet", "another"],
          "examples": [
            {"label": "Band 6", "text": "Overall, the graph shows many changes.", "note": "Too vague."},
            {"label": "Band 8", "text": "Overall, ...", "note": "Identifies the two key trends."}
          ]
        }
      ]
    }
  ],
  "exercises": [
    {
      "id": "wx1-trend-verbs",
      "stage": 1,
      "task": "Task 1",
      "title": "Verbs of change",
      "instructions": "Choose the best option to complete each sentence.",
      "items": [
        {
          "prompt": "Sales ______ sharply between 2010 and 2015, from 20 to 45 million units.",
          "options": ["rose", "raised", "arose", "rised"],
          "answer": "rose",
          "explanation": "'Rise' is intransitive (rise – rose – risen); 'raise' needs an object."
        },
        {
          "prompt": "Type the noun form of 'decline' used in: There was a sharp ______ in sales.",
          "answer": "decline",
          "accept": ["decline"],
          "explanation": "..."
        }
      ]
    }
  ]
}
```

- `task`: `"Task 1"`, `"Task 2"` or `"Both"`.
- A section needs `heading` and at least one of `text`, `bullets`, `examples`.
  `uz` is an optional short Uzbek explanation of the key point.
- Lesson examples should often show a **band ladder**: the same idea written
  at Band 6, 7, 8 and 9, with a `note` saying what improved.
- Exercise items: with `options` (2–4 options, `answer` is one of them) the
  item is multiple choice; without `options` the learner types the answer and
  `accept` lists all acceptable answers (case is ignored).
- Each exercise set has 10–12 items. Explanations are short and teach the rule.
- Exercise types to use: collocation choice, word form, error correction,
  choose the higher-band version, linking words, hedging, paraphrasing the
  question, Task 1 data language (trends, comparisons, approximations,
  proportions), process passives and sequencers, map language, article and
  preposition accuracy, academic tone (informal → formal).

## Full Reading tests: `assets/content/tests/*.json`

```json
{
  "tests": [
    {
      "id": "t01",
      "title": "Full Reading Test 1",
      "passages": [ { "id": "t01-p1-...", "stage": 1, ... }, { "stage": 2 }, { "stage": 3 } ]
    }
  ]
}
```

- Exactly **3 passages** in the reading format above, rising in difficulty
  (`stage` 1, 2, 3), with **40 questions in total** (13 + 13 + 14).
- Passage ids start with the test id (`t01-p1-...`).
- Test passages are kept apart from the practice passages: they are only used
  for checkpoint and gate tests (60 minutes, scored out of 40).
- Across the three passages use at least six different question tasks, as in
  the real test: matching headings, matching information, matching features,
  T/F/NG, Y/N/NG, multiple choice, sentence completion, summary completion.
