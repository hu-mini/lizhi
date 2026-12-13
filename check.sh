#!/bin/bash
set -eu
app="$1"
log=$(mktemp)
"$app/Contents/MacOS/Lychee" --verify-library "$HOME/Documents/lizhi音乐库" > "$log" 2>&1 || { cat "$log"; exit 1; }
cat "$log"
grep -q 'WINDOW READY' "$log"
grep -q 'PLAYBACK OK' "$log"
grep -q 'WINDOW OK' "$log"
grep -q 'KEYS OK' "$log"
grep -q 'TRACK SWITCH OK' "$log"
grep -q 'ERROR STATE OK' "$log"
