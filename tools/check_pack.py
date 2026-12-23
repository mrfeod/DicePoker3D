"""Synchronize the four Godot presets with --sync, or audit exported PCKs."""
import re
import struct
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PRESETS = ROOT / "export_presets.cfg"
# Keep editor-only artwork (including old button variants) out of releases.
RUNTIME = (
    "scripts/*.gd", "scripts/*.gdshader", "shaders/*.gdshader", "shaders/*.gdshaderinc",
    "models/*.obj", "models/table_hd.res", "assets/*.tres",
    "assets/*_texture*.png", "assets/*_relief.png", "assets/graphics_*.png",
    "assets/hand_*.png", "assets/hud_*.png", "assets/fonts/BetinaScriptRegular.ttf",
    "assets/buttons.png", "assets/classic_fire.png", "assets/hook.png",
    "assets/board_light.png", "assets/candle_depth.png", "assets/rate.png",
)
WAX_MAPS = ("wax_bounce.png", "wax_detail.png", "wax_transmission.png", "wax_window.png")
EXCLUDE = ("assets/wax_grain.png", "models/table.obj")


def check_presets(sync):
    current = PRESETS.read_text()
    updated = current
    for key, value in (("include_filter", ",".join(RUNTIME)), ("exclude_filter", ",".join(EXCLUDE))):
        updated, count = re.subn(f"^{key}=.*$", f'{key}="{value}"', updated, flags=re.M)
        if count != 4:
            raise SystemExit(f"Expected four {key} entries")
    if current != updated:
        if not sync:
            raise SystemExit("Export filters changed. Run python3 tools/check_pack.py --sync")
        PRESETS.write_text(updated)


def read_paths(path):
    # Godot 4.5 pack v3, standalone or embedded in an executable.
    with path.open("rb") as f:
        start = 0
        if f.read(4) != b"GDPC":
            f.seek(-12, 2)
            length, magic = struct.unpack("<Q4s", f.read(12))
            if magic != b"GDPC":
                raise ValueError(f"No embedded pack in {path}")
            start = f.tell() - 12 - length
        f.seek(start)
        magic, version, offset = struct.unpack("<4sI24xQ", f.read(40))
        if magic != b"GDPC" or version != 3:
            raise ValueError(f"Unexpected pack header in {path}")
        f.seek(start + offset)
        count, = struct.unpack("<I", f.read(4))
        for _ in range(count):
            size, = struct.unpack("<I", f.read(4))
            yield f.read(size).rstrip(b"\0").decode()
            f.seek(36, 1)  # offset, size, hash and flags


def check_pack(path):
    if path.is_dir():
        path, = (path / "Contents/Resources").glob("*.pck")
    paths = set(read_paths(path))
    sources = {p.removesuffix(".import").removesuffix(".remap") for p in paths}
    required = {"Main.tscn", "assets/back_sound.ogg", "assets/boot.png", "assets/icon.png"}
    for pattern in RUNTIME:
        required.update(p.relative_to(ROOT).as_posix() for p in ROOT.glob(pattern))
    # Scene dependencies may be exported implicitly. Require their payloads too.
    required.update("assets/" + name for name in WAX_MAPS)
    extra = sorted(p for p in paths if p.startswith(("tests/", "tools/", "media/", "original_src/",
                   "assets/button_", "assets/fire1_")) or "gameplay.webp" in p or p.removesuffix(".import") in EXCLUDE)
    missing = sorted(required - sources - set(EXCLUDE))
    for name in WAX_MAPS:
        if not any(p.startswith(f".godot/imported/{name}-") and p.endswith(".ctex") for p in paths):
            missing.append(f"{name} (imported texture)")
    for script in ROOT.glob("scripts/*.gd"):
        name = script.relative_to(ROOT).as_posix()
        for entry in (name + ".remap", name + "c"):
            if entry not in paths:
                missing.append(entry)
    if missing or extra:
        raise SystemExit(f"{path}: missing {missing}, unexpected {extra}")
    print(f"{path.name}: verified {len(required)} runtime resources")


if __name__ == "__main__":
    check_presets(sys.argv[1:] == ["--sync"])
    for arg in sys.argv[1:]:
        if arg != "--sync":
            check_pack(Path(arg))
