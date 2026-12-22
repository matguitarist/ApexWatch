#!/bin/zsh
# Packs the Mac app's built-in watchfaces into the Android app: one .bin and one .png each,
# in android/app/src/main/assets/dials (ignored by git, so run this before a release build).
set -euo pipefail
ROOT="${0:A:h:h}"
OUT="$ROOT/android/app/src/main/assets/dials"
cd "$ROOT"
swift build -q --product apexwatch-cli --scratch-path ~/Library/Developer/ApexWatch/build
rm -rf "$OUT"
~/Library/Developer/ApexWatch/build/debug/apexwatch-cli build-presets "$OUT"
