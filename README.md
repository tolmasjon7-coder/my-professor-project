# Pronunciation recordings (English with me)

This branch only stores the British (`uk/`) and American (`us/`) recordings of
the app's general dictionary (Princeton WordNet 3.0 headwords). They are
generated with the open Kokoro-82M text-to-speech model and kept only when a
speech recogniser hears the word correctly.

- One MP3 per word: `uk/<first letter>/<slug>.mp3`, where the slug is the
  word in lower case with every run of other characters replaced by `_`.
  Words that start with a digit are under `0/`.
- The app downloads single words from here on demand, and whole packs from the
  `audio-packs` release, which the workflow on this branch builds on every push.

The app's code is on the other branches; this branch has no common history
with them.
