#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

GODOT="${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}"
if ! command -v "$GODOT" >/dev/null; then
    GODOT=$(command -v godot4 || command -v godot || true)
fi
if [[ -z "$GODOT" ]]; then
    echo "Set GODOT to the Godot 4 executable." >&2
    exit 1
fi

case "${1:-}" in
    ""|--mac-only) ;;
    *) echo "Usage: ./deploy.sh [--mac-only]" >&2; exit 1 ;;
esac

mkdir -p build output
touch build/.gdignore
touch output/.gdignore
stage=$(mktemp -d "$PWD/output/.release.XXXXXX")
trap 'rm -rf "$stage"' EXIT
run_godot() {
    "$GODOT" --headless --path "$PWD" --log-file "$stage/export.log" "$@"
}

# Godot 4.5.1 ships a universal binary. Extract arm64 before Godot signs the app.
templates="${GODOT_TEMPLATES:-$HOME/Library/Application Support/Godot/export_templates/4.5.1.stable}"
template="$PWD/build/macos-arm64.zip"
if [[ ! -s "$template" || "$templates/macos.zip" -nt "$template" ]]; then
    (
        cd "$stage"
        app=macos_template.app
        bin="$app/Contents/MacOS/godot_macos_release"
        unzip -q "$templates/macos.zip" -x '*godot_macos_debug.*'
        lipo "$bin.universal" -thin arm64 -output "$bin.arm64"
        zip -qr macos-arm64.zip "$app" -x '*.universal'
        mv macos-arm64.zip "$template"
    )
fi

files=("Dice Poker 3D.exe" "Dice Poker 3D.x86_64" "Dice Poker 3D.app")
publish=("${files[@]}")
if [[ "${1:-}" == --mac-only ]]; then
    # Reuse the two existing binaries in the ZIP without replacing them.
    cp "output/${files[0]}" "output/${files[1]}" "$stage/"
    publish=("${files[2]}")
fi
run_godot --import
if [[ "${1:-}" != --mac-only ]]; then
    run_godot --export-release Windows "$stage/${files[0]}"
    run_godot --export-release Linux "$stage/${files[1]}"
fi
run_godot --export-release macOS "$stage/${files[2]}"
(
    cd "$stage"
    test -s "Dice Poker 3D.exe"
    test -s "Dice Poker 3D.x86_64"
    chmod +x "Dice Poker 3D.x86_64"
    test "$(lipo -archs "Dice Poker 3D.app/Contents/MacOS/Dice Poker 3D")" = arm64
    codesign --verify --strict --deep "Dice Poker 3D.app"
    zip -q -r -y "Dice Poker 3D.zip" "${files[@]}" -x '*/.DS_Store'
    unzip -tq "Dice Poker 3D.zip"
)
for file in "${publish[@]}" "Dice Poker 3D.zip"; do
    if [[ -e "output/$file" ]]; then
        mv "output/$file" "$stage/old-$file"
    fi
    mv "$stage/$file" output/
done
echo "Ready: $PWD/output/Dice Poker 3D.zip"
