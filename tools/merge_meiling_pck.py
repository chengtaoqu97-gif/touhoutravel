#!/usr/bin/env python3
"""Merge licensed Meiling model entries from summer-v30.0.pck into a GDPC v3 PCK.

Keeps boss/meiling/meiling.glb (.scn and .import) strictly inside the exported
Web PCK and never commits them to git main.
"""
import hashlib
import struct
import sys
from pathlib import Path

KEYS_TO_COPY = [
    ".godot/imported/meiling.glb-a461bd44a8ed2ef11a487a9d1fa7dccd.scn",
    "boss/meiling/meiling.glb.import",
]


def read_pck(path: Path):
    data = path.read_bytes()
    magic, fmt, vmaj, vmin, vpat, flags, file_base, dir_off = struct.unpack_from("<4sIIIIIQQ", data, 0)
    if magic != b"GDPC" or fmt != 3:
        raise ValueError(f"{path}: expected GDPC v3, got {magic!r} fmt={fmt}")
    if not (flags & 2):
        raise ValueError(f"{path}: expected PACK_REL_FILEBASE flag (2), got flags={flags}")
    file_count = struct.unpack_from("<I", data, dir_off)[0]
    pos = dir_off + 4
    entries = {}
    for _ in range(file_count):
        plen = struct.unpack_from("<I", data, pos)[0]
        pos += 4
        raw_name = data[pos : pos + plen]
        pos += plen
        name = raw_name.rstrip(b"\x00").decode("utf-8")
        off, size = struct.unpack_from("<QQ", data, pos)
        pos += 16
        md5 = data[pos : pos + 16]
        pos += 16
        eflags = struct.unpack_from("<I", data, pos)[0]
        pos += 4
        entries[name] = {
            "off": off,
            "size": size,
            "md5": md5,
            "eflags": eflags,
        }
    return {
        "data": data,
        "header": data[:file_base],
        "fmt": fmt,
        "ver": (vmaj, vmin, vpat),
        "flags": flags,
        "file_base": file_base,
        "dir_off": dir_off,
        "entries": entries,
    }


def align_pad(buf: bytearray, alignment: int = 16) -> None:
    rem = len(buf) % alignment
    if rem:
        buf.extend(b"\x00" * (alignment - rem))


def merge(src_v30_path: Path, base_pck_path: Path, out_pck_path: Path) -> None:
    src = read_pck(src_v30_path)
    base = read_pck(base_pck_path)

    # Copy base file payload region up to dir_off, preserving relative offsets & alignment.
    file_base = base["file_base"]
    payload = bytearray(base["data"][file_base : base["dir_off"]])
    merged_entries = dict(base["entries"])

    for key in KEYS_TO_COPY:
        if key not in src["entries"]:
            raise KeyError(f"{key} not found in {src_v30_path}")
        if key in merged_entries:
            print(f"Skipping already-present entry: {key}")
            continue
        meta = src["entries"][key]
        abs_off = src["file_base"] + meta["off"]
        blob = src["data"][abs_off : abs_off + meta["size"]]
        actual_md5 = hashlib.md5(blob).digest()
        if actual_md5 != meta["md5"]:
            raise ValueError(f"MD5 mismatch for {key}: expected {meta['md5'].hex()}, got {actual_md5.hex()}")
        align_pad(payload, 16)
        new_off = len(payload)
        payload.extend(blob)
        merged_entries[key] = {
            "off": new_off,
            "size": len(blob),
            "md5": actual_md5,
            "eflags": meta["eflags"],
        }
        print(f"Merged {key}: {len(blob)} bytes at rel_off={new_off} md5={actual_md5.hex()}")

    align_pad(payload, 16)
    new_dir_off = file_base + len(payload)

    # Rebuild directory sorted by path for determinism.
    directory = bytearray()
    directory.extend(struct.pack("<I", len(merged_entries)))
    for name in sorted(merged_entries):
        meta = merged_entries[name]
        name_bytes = name.encode("utf-8") + b"\x00"
        pad_len = (4 - (len(name_bytes) % 4)) % 4
        name_bytes += b"\x00" * pad_len
        directory.extend(struct.pack("<I", len(name_bytes)))
        directory.extend(name_bytes)
        directory.extend(struct.pack("<QQ", meta["off"], meta["size"]))
        directory.extend(meta["md5"])
        directory.extend(struct.pack("<I", meta["eflags"]))

    # Update dir_off in GDPC v3 header (offset 32: <4sIIIIIQQ => file_base at 24, dir_off at 32).
    header = bytearray(base["header"])
    struct.pack_into("<Q", header, 32, new_dir_off)

    out_bytes = bytes(header) + bytes(payload) + bytes(directory)
    out_pck_path.write_bytes(out_bytes)
    print(f"Wrote {out_pck_path}: {len(out_bytes)} bytes, {len(merged_entries)} files (dir_off={new_dir_off})")

    # Re-read and verify every entry's bounds.
    check = read_pck(out_pck_path)
    assert len(check["entries"]) == len(merged_entries)
    for key in KEYS_TO_COPY:
        assert key in check["entries"]
        m = check["entries"][key]
        abs_o = check["file_base"] + m["off"]
        assert abs_o + m["size"] <= check["dir_off"]
        assert hashlib.md5(check["data"][abs_o : abs_o + m["size"]]).digest() == m["md5"]
    print("Verification passed: GDPC v3 directory and MD5 checksums intact.")


if __name__ == "__main__":
    if len(sys.argv) != 4:
        print(f"Usage: {sys.argv[0]} <summer-v30.0.pck> <base-v32.0.pck> <out-v32.0.pck>")
        sys.exit(2)
    merge(Path(sys.argv[1]), Path(sys.argv[2]), Path(sys.argv[3]))
