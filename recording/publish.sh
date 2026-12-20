#!/bin/bash
# Publish dist/* on the "audio-packs" release (needs GH_TOKEN and GH_REPO).
set -e
gh release view audio-packs >/dev/null 2>&1 || gh release create audio-packs \
  --target "$(git rev-parse HEAD)" --prerelease --latest=false \
  --title "Pronunciation packs (general dictionary)" \
  --notes "Downloaded by the app on demand. Recordings made with the open Kokoro-82M voices and checked by speech recognition."
gh release upload audio-packs dist/* --clobber
