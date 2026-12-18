#!/bin/sh
set -eu
cd "$(dirname "$0")"

if [ -z "${GODOT:-}" ]; then
    for candidate in /Applications/Godot.app/Contents/MacOS/Godot \
        "$HOME/Applications/Godot.app/Contents/MacOS/Godot" godot4 godot; do
        if command -v "$candidate" >/dev/null 2>&1; then
            GODOT="$candidate"
            break
        fi
    done
fi
if ! command -v "${GODOT:-}" >/dev/null 2>&1; then
    echo "Godot 4 not found. Set GODOT to the Godot executable path." >&2
    exit 1
fi

if [ ! -d .godot/imported ]; then
    "$GODOT" --headless --path . --import
fi
exec "$GODOT" --path . "$@"
