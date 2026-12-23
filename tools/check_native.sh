#!/usr/bin/env bash
set -euo pipefail
log=$(mktemp)
"$1" --headless --audio-driver Dummy --quit-after 10 2>&1 | tee "$log"
# The forced headless exit can leave the audio stream open.
if grep -E 'SCRIPT ERROR|ERROR:' "$log" | grep -v 'resources still in use at exit'; then
    exit 1
fi
