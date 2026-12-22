"""Generate a versioned offline cache from the completed Godot export."""
import base64
import hashlib
import json
import sys
from pathlib import Path

output = Path(sys.argv[1])
template = (Path(__file__).resolve().parents[1] / "web/sw.js").read_text()
files = sorted(p.name for p in output.iterdir() if p.is_file() and p.suffix in
               {".html", ".js", ".wasm", ".pck", ".png", ".webmanifest"} and p.name != "sw.js")
version = hashlib.sha256(template.encode())
integrity = {}
for name in files:
    version.update(name.encode())
    digest = hashlib.sha256((output / name).read_bytes()).digest()
    version.update(digest)
    integrity[name] = "sha256-" + base64.b64encode(digest).decode()
(output / "sw.js").write_text(template.replace("__VERSION__", version.hexdigest())
                             .replace("__FILES__", json.dumps(integrity)))
