"""Make each browser download independently verifiable, decompressible and retryable."""
import gzip
import hashlib
import json
from pathlib import Path


BUILD = "v26.0"
ENGINE = f"game-{BUILD}"
BOOT = f"boot-{BUILD}.json"
PACK = f"summer-{BUILD}.pck"


def split_assets(world: Path, wasm: bytes, pack: bytes) -> None:
    chunks = {}
    included = {f"{ENGINE}{suffix}" for suffix in (".js", ".audio.worklet.js", ".audio.position.worklet.js")}
    included.add(BOOT)
    step = 4 * 1024**2
    for asset, raw in ((f"{ENGINE}.wasm", wasm), (PACK, pack)):
        parts = []
        for offset in range(0, len(raw), step):
            block = raw[offset:offset+step]
            data = gzip.compress(block, compresslevel=6, mtime=0)
            digest = hashlib.sha256(data).hexdigest()
            name = f"{asset}.{offset//step:02d}.{digest[:12]}.bin"
            (world / name).write_bytes(data)
            included.add(name)
            parts.append({"url": "world/"+name, "size": len(data), "plain": len(block), "hash": digest})
        chunks["world/"+asset] = parts
    (world / BOOT).write_text(json.dumps(chunks, separators=(",", ":")))
    dist = world.parent
    manifest = f"assets/resources-{BUILD}.json"
    assets = sorted(p.relative_to(dist).as_posix() for p in dist.rglob("*")
                    if p.is_file() and p.name != "sw.js" and not p.name.startswith("resources-v")
                    and (p.parent != world or p.name in included))
    (dist / manifest).write_text(json.dumps(assets + [manifest], ensure_ascii=False))
