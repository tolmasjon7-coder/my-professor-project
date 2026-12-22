# Pronunciation recordings

`assets/audio/{uk,us}/*.mp3` are British and American recordings of every
vocabulary headword. They are made with the open-source Kokoro-82M speech
model (Apache License 2.0, https://github.com/hexgrad/kokoro) through
kokoro-onnx, then checked by speech recognition (Whisper small.en and
medium.en through sherpa-onnx). Only clips the recogniser hears as the word
are shipped; `assets/audio/index.json` lists them, and the app shows a play
button only for listed clips.

Steps (run from a scratch folder that holds `models/` and a Python venv with
kokoro-onnx, soundfile and sherpa-onnx):

1. `gen.py PART PARTS` records each word with the main voice (UK `bf_emma`,
   US `af_heart`), falling back to other voices and to the curated IPA.
2. `finalize.py` lists clips the recogniser did not hear correctly in `review.json`.
3. `recheck.py PART PARTS` retries those with every voice and the larger recogniser.
4. `fixa.py PART PARTS` re-records clips heard with an extra sound before the word.
5. `finalize.py --write` converts the chosen clips to 40 kbps mono MP3 and writes
   the index. `manual_ok.json` and `manual_reject.json` hold the final decisions.

## Single words read cleanly (December 2026)

Read on its own, a word often got a short "uh" before it ("a hitch"). All single
words were recorded again with `recording/record_words2.py` on the audio-packs
branch, which reads them after a short sentence and cuts them out.

- `bundle_words.py` puts the collected IELTS words into the app.
- `pronunciation_diff.py` lists words the model pronounces differently from the
  IPA in the app; `ipa_phonemes.py` turns that IPA into the model's phonemes.
- `apply_fixes.py` puts the words read from their IPA into the app.

`spoken.py` turns numerals and abbreviations into what is said ("Henry the
fourth", "E-E-G"); it is used for the IPA, for the lists of recordings and by
the recorders (copy it to `recording/spoken.py` on `audio-packs`).
