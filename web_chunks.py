"""Make each browser download independently verifiable, decompressible and retryable."""
import gzip
import hashlib
import json
from pathlib import Path


BUILD = "v57.0"
ENGINE_BUILD = "v26.0"  # Reuse the unchanged Godot 4.6.3 Web runtime.
ENGINE = f"game-{ENGINE_BUILD}"
BOOT = f"boot-{BUILD}.json"
PACK = f"summer-{BUILD}.pck"
BASE_BUILD = "v54.0"  # Latest published Pages chunk layout for incremental reuse.


def _matching_parts(world: Path, raw: bytes):
    """Find byte-identical published blocks, even after a change in PCK offsets."""
    manifest = world / f"boot-{BASE_BUILD}.json"
    if not manifest.exists():
        return
    base = f"summer-{BASE_BUILD}.pck"
    cursor = 0
    for part in json.loads(manifest.read_text())["world/" + base]:
        name = Path(part["url"]).name
        if part["url"] != "world/" + name or not name.startswith((base + ".", "summer-v56.1.pck.", "summer-v56.0.pck.", "summer-v55.1.pck.", "summer-v55.0.pck.", "summer-v54.0.pck.", "summer-v53.0.pck.", "summer-v52.0.pck.", "summer-v51.0.pck.", "summer-v50.0.pck.", "summer-v49.0.pck.", "summer-v45.0.pck.", "summer-v44.0.pck.", "summer-v43.0.pck.", "summer-v42.1.pck.", "summer-v42.0.pck.", "summer-v41.0.pck.", "summer-v40.0.pck.", "summer-v39.0.pck.", "summer-v37.0.pck.", "summer-v36.0.pck.", "summer-v35.0.pck.")):
            raise ValueError("Unexpected pack chunk path")
        if not (world / name).is_file():
            continue
        data = (world / name).read_bytes()
        if len(data) != part["size"] or hashlib.sha256(data).hexdigest() != part["hash"]:
            raise ValueError(f"Published pack chunk changed: {name}")
        block = gzip.decompress(data)
        if not block or len(block) != part["plain"]:
            raise ValueError(f"Invalid pack chunk length: {name}")
        start = raw.find(block, cursor)
        if start >= 0:
            cursor = start + len(block)
            yield start, cursor, part


def split_assets(world: Path, wasm: bytes | None, pack: bytes) -> None:
    """Use exact already published runtime bytes if wasm is None.

    In reuse mode, world must contain the previous engine boot manifest and
    its files, copied byte-for-byte from that verified Pages release.
    """
    chunks = {}
    included = {f"{ENGINE}{suffix}" for suffix in (".js", ".audio.worklet.js", ".audio.position.worklet.js")}
    included.add(BOOT)
    step = 4 * 1024**2
    runtime_asset = f"{ENGINE}.wasm"
    if wasm is None:
        old_boot = json.loads((world / f"boot-{ENGINE_BUILD}.json").read_text())
        parts = old_boot["world/" + runtime_asset]
        if not parts:
            raise ValueError("Missing published engine chunks")
        for part in parts:
            name = Path(part["url"]).name
            if part["url"] != "world/" + name or not name.startswith(runtime_asset + "."):
                raise ValueError("Unexpected engine chunk path")
            data = (world / name).read_bytes()
            if (len(data) != part["size"] or hashlib.sha256(data).hexdigest() != part["hash"]
                    or len(gzip.decompress(data)) != part["plain"]):
                raise ValueError(f"Published engine chunk changed: {name}")
            included.add(name)
        chunks["world/" + runtime_asset] = parts
    assets = [(PACK, pack)] if wasm is None else [(runtime_asset, wasm), (PACK, pack)]
    for asset, raw in assets:
        parts = []
        cursor = 0
        matches = list(_matching_parts(world, raw)) if wasm is None and asset == PACK else []
        for start, end, reuse in matches + [(len(raw), len(raw), None)]:
            for offset in range(cursor, start, step):
                block = raw[offset:min(offset+step, start)]
                data = gzip.compress(block, compresslevel=6, mtime=0)
                digest = hashlib.sha256(data).hexdigest()
                name = f"{asset}.{len(parts):02d}.{digest[:12]}.bin"
                (world / name).write_bytes(data)
                included.add(name)
                parts.append({"url": "world/"+name, "size": len(data), "plain": len(block), "hash": digest})
            if reuse:
                parts.append(reuse)
                included.add(Path(reuse["url"]).name)
            cursor = end
        chunks["world/"+asset] = parts
    (world / BOOT).write_text(json.dumps(chunks, separators=(",", ":")))
    dist = world.parent
    manifest = f"assets/resources-{BUILD}.json"
    assets = sorted(p.relative_to(dist).as_posix() for p in dist.rglob("*")
                    if p.is_file() and p.name != "sw.js" and not p.name.startswith("resources-v")
                    and p.relative_to(dist).parts[0] != "windows"
                    and not p.relative_to(dist).parts[0].startswith("release-")
                    and (p.parent != world or p.name in included))
    (dist / manifest).write_text(json.dumps(assets + [manifest], ensure_ascii=False))
