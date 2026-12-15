"""Export Gensokyo Explorer with Godot's single-threaded Web runtime."""
from web_chunks import ENGINE, split_assets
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
    # Propagate stream failures to the preloader instead of leaving progress stuck.
    original = "onloadprogress(reader, controller).then(function () {"
    if loader.count(original) != 1:
        raise RuntimeError("Review Godot stream tracker before changing engine version")
    loader = loader.replace(original, "return " + original)
    (world / f"{ENGINE}.js").write_text(loader)
    for suffix in (".audio.worklet.js", ".audio.position.worklet.js"):
        shutil.copyfile(target / f"game{suffix}", world / f"{ENGINE}{suffix}")
    shutil.copyfile(project / "geography-v3.json", world.parent / "assets" / "geography-v3.json")
    split_assets(world, (target / "game.wasm").read_bytes(), (target / "game.pck").read_bytes())
