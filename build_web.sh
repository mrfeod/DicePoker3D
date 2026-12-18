#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")"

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

# Configure Web export
cat > export_presets.cfg <<'CFG'
[preset.0]

name="Web"
platform="Web"
runnable=true
export_filter="all_resources"
include_filter=""
exclude_filter=""
export_path="build/web/index.html"

[preset.0.options]

variant/extensions_support=false
variant/thread_support=false
vram_texture_compression/for_desktop=true
vram_texture_compression/for_mobile=false
html/export_icon=true
html/canvas_resize_policy=2
html/focus_canvas_on_start=true
progressive_web_app/enabled=false
CFG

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

# Verify output
test -s "$OUTPUT/index.html"
test -s "$OUTPUT/index.wasm"
test -s "$OUTPUT/index.pck"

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
