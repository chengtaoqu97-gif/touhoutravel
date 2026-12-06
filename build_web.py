"""Export Gensokyo Explorer with Godot's single-threaded Web runtime."""
import gzip
import json
import shutil
import subprocess
import tempfile
from pathlib import Path

root = Path(__file__).resolve().parent
project = root / "godot"
world = root / "dist" / "world"
world.mkdir(parents=True, exist_ok=True)
subprocess.run(["godot", "--headless", "--editor", "--path", str(project), "--import"], check=True)
with tempfile.TemporaryDirectory() as tmp:
    target = Path(tmp)
    subprocess.run(["godot", "--headless", "--path", str(project), "--export-release", "Web", str(target / "game.html")], check=True)
    loader = (target / "game.js").read_text()
    original = "return fetch(file).then(function (response) {"
    if loader.count(original) != 1:
        raise RuntimeError("Review the Godot loader before patching this engine version")
    loader = loader.replace(original, "return window.gensoAsset(file).then(function (response) {")
    (world / "game.js").write_text(loader)
    for name in ("game.pck", "game.audio.worklet.js", "game.audio.position.worklet.js"):
        shutil.copyfile(target / name, world / ("summer-v16.8.pck" if name == "game.pck" else name))
    pack = (world / "summer-v16.8.pck").read_bytes()
    compressed = gzip.compress(pack, compresslevel=6, mtime=0)
    midpoint = len(compressed) // 2
    for number, part in enumerate([compressed[:midpoint], compressed[midpoint:]]):
        (world / f"summer-v16.8.pck.{number}.bin").write_bytes(part)
    wasm = (target / "game.wasm").read_bytes()
    (world / "game.wasm.bin").write_bytes(gzip.compress(wasm, compresslevel=9, mtime=0))
    sizes = {"world/game.wasm": len(wasm), "world/summer-v16.8.pck": (world / "summer-v16.8.pck").stat().st_size}
    (world / "sizes-v16.8.json").write_text(json.dumps(sizes))
dist = root / "dist"
shutil.copyfile(project / "geography-v3.json", dist / "assets" / "geography-v3.json")
current_world = {"game.js", "game.audio.worklet.js", "game.audio.position.worklet.js", "game.wasm.bin",
                 "summer-v16.8.pck.0.bin", "summer-v16.8.pck.1.bin", "sizes-v16.8.json"}
assets = sorted(p.relative_to(dist).as_posix() for p in dist.rglob("*")
                if p.is_file() and p.name != "sw.js" and not p.name.startswith("resources-v")
                and (p.parent != world or p.name in current_world))
(dist / "assets" / "resources-v16.8.json").write_text(json.dumps(assets + ["assets/resources-v16.8.json"], ensure_ascii=False))
