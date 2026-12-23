#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")"
python3 tools/check_pack.py

GODOT="${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}"
OUTPUT="$PWD/build/web"

# Find Godot
if [ ! -x "$GODOT" ]; then
    GODOT="$(command -v godot || command -v godot4 || true)"
fi

if [ -z "$GODOT" ]; then
    echo "Godot not found"
    exit 1
fi


# Prepare output
mkdir -p "$PWD/build"
touch "$PWD/build/.gdignore"
rm -rf "$OUTPUT"
mkdir -p "$OUTPUT"

# Import resources
"$GODOT" --headless --path "$PWD" --editor --import

# Build release
"$GODOT" --headless --path "$PWD" \
    --export-release "Web" "$OUTPUT/index.html"
python3 tools/check_pack.py "$OUTPUT/index.pck"

# Godot re-encodes the splash on export. Keep the losslessly optimized PNG.
cp assets/boot.png "$OUTPUT/index.png"
cp web/icons/{favicon,apple-touch-icon,skull-144,skull-192,skull-512}.png \
    web/manifest.webmanifest "$OUTPUT/"
cp web/icons/apple-touch-icon.png "$OUTPUT/apple-touch-icon-180x180.png"

# Verify output
test -s "$OUTPUT/index.html"
test -s "$OUTPUT/index.wasm"
test -s "$OUTPUT/index.pck"
for style in classic hd; do
    LC_ALL=C grep -aEq "graphics_${style}\.png-[[:xdigit:]]+\.ctex" "$OUTPUT/index.pck" || {
        echo "Missing graphics button texture: $style" >&2
        exit 1
    }
done

python3 tools/build_offline.py "$OUTPUT"

if [ "${1:-}" = "--pages" ]; then
    exit 0
fi

cd "$OUTPUT"

# macOS launcher
cat > RunMac.command <<'MAC'
#!/bin/bash
cd "$(dirname "$0")"
(sleep 1; open http://127.0.0.1:8765) &
python3 -m http.server 8765 --bind 127.0.0.1
MAC

# Linux launcher
cat > RunLinux.sh <<'LINUX'
#!/bin/bash
cd "$(dirname "$0")"
(sleep 1; xdg-open http://127.0.0.1:8765) &
python3 -m http.server 8765 --bind 127.0.0.1
LINUX

# Windows launcher
cat > RunWindows.bat <<'WINDOWS'
@echo off
cd /d "%~dp0"
where py >nul 2>&1
if %errorlevel% equ 0 (
    set PYTHON=py -3
) else (
    set PYTHON=python
)
start "" cmd /c "timeout /t 2 /nobreak >nul & start http://127.0.0.1:8765"
%PYTHON% -m http.server 8765 --bind 127.0.0.1
pause
WINDOWS

chmod +x RunMac.command RunLinux.sh

# Package release
rm -f ../web.zip
zip -qr ../web.zip .

echo ""
echo "========================================"
echo "BUILD SUCCESSFUL"
echo "========================================"
echo "Output: $OUTPUT"
echo "ZIP:    $OUTPUT/../web.zip"
echo "========================================"

# Open output directory on macOS
if [ "$(uname)" = "Darwin" ]; then
    open "$OUTPUT/.."
fi
