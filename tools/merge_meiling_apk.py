#!/usr/bin/env python3
"""Inject licensed Hong Meiling assets from v0.30.0 Parallel APK into unsigned v0.32.0 APK.

Preserves exact compress_type of every entry (ZIP_STORED for resources.arsc & meiling .scn)
and strips any META-INF signature entries before zipalign + apksigner.
"""
import sys
import zipfile
from pathlib import Path

MEILING_FILES = [
    ("assets/.godot/imported/meiling.glb-a461bd44a8ed2ef11a487a9d1fa7dccd.scn", zipfile.ZIP_STORED),
    ("assets/boss/meiling/meiling.glb.import", zipfile.ZIP_DEFLATED),
    ("assets/MEILING-CREDITS.txt", zipfile.ZIP_DEFLATED),
]


def merge(v30_apk: Path, unsigned_apk: Path, out_apk: Path) -> None:
    wanted = {name: ctype for name, ctype in MEILING_FILES}
    copied = set()

    with zipfile.ZipFile(unsigned_apk, "r") as zin, \
         zipfile.ZipFile(v30_apk, "r") as zv30, \
         zipfile.ZipFile(out_apk, "w", allowZip64=True) as zout:
        for info in zin.infolist():
            upper = info.filename.upper()
            # Drop stale signature metadata so apksigner writes a clean v1/v2/v3 signature.
            if upper.startswith("META-INF/") and (
                upper.endswith(".SF") or upper.endswith(".RSA") or upper.endswith(".DSA")
                or upper.endswith(".EC") or upper == "META-INF/MANIFEST.MF"
            ):
                continue
            if info.filename in wanted:
                # Will replace with v30 version below.
                continue
            data = zin.read(info.filename)
            zi = zipfile.ZipInfo(info.filename, date_time=info.date_time)
            zi.compress_type = info.compress_type
            zi.external_attr = info.external_attr
            zi.create_system = info.create_system
            zout.writestr(zi, data)

        for name, ctype in MEILING_FILES:
            src_info = zv30.getinfo(name)
            data = zv30.read(name)
            zi = zipfile.ZipInfo(name, date_time=src_info.date_time)
            zi.compress_type = ctype
            zi.external_attr = src_info.external_attr
            zout.writestr(zi, data)
            copied.add(name)
            print(f"Injected {name}: {len(data)} bytes (compress_type={ctype})")

    assert copied == set(wanted.keys()), f"Missing injected files: {set(wanted.keys()) - copied}"
    print(f"Wrote {out_apk} ({out_apk.stat().st_size} bytes)")


if __name__ == "__main__":
    if len(sys.argv) != 4:
        print(f"Usage: {sys.argv[0]} <v30.apk> <unsigned-v32.apk> <merged-v32.apk>")
        sys.exit(2)
    merge(Path(sys.argv[1]), Path(sys.argv[2]), Path(sys.argv[3]))
