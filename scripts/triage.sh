#!/bin/bash
XMLLINT=~/afl-libxml2-fuzz/libxml2-2.9.4/xmllint
CRASH_DIR=~/afl-libxml2-fuzz/afl_out/default/crashes

for f in "$CRASH_DIR"/id:*; do
  echo "=== $(basename "$f") ==="
  ASAN_OPTIONS=detect_leaks=0 "$XMLLINT" --memory --noenc --nocdata \
    --dtdattr --loaddtd --valid --xinclude "$f" 2>&1 \
    | grep -E 'ERROR: AddressSanitizer|#[0-9] ' | head -8
done
