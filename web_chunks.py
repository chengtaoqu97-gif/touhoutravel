"""Make each browser download independently verifiable, decompressible and retryable."""
import gzip
import hashlib
import json
from pathlib import Path


BUILD = "v29.0"
ENGINE_BUILD = "v26.0"  # Reuse the unchanged Godot 4.6.3 Web runtime.
ENGINE = f"game-{ENGINE_BUILD}"
BOOT = f"boot-{BUILD}.json"
PACK = f"summer-{BUILD}.pck"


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
