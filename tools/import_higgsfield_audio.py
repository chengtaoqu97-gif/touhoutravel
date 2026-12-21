#!/usr/bin/env python3
"""Drop-in importer for audio files generated with Higgsfield Audio (Seed Audio / Sonilo).

Usage:
    python3 tools/import_higgsfield_audio.py <input_dir>

Matches any <id>.wav / .mp3 / .ogg / .flac inside <input_dir> against the
36 SFX IDs (godot/audio/sfx/<id>.ogg) and 7 BGM IDs (godot/audio/<id>.ogg),
converts to 44.1 kHz stereo OGG Vorbis with peak/loudness normalization
(trimming leading/trailing silence only for one-shot SFX, preserving loops).
"""

from __future__ import annotations

import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
AUDIO_DIR = ROOT / "godot" / "audio"
SFX_DIR = AUDIO_DIR / "sfx"

BGM_IDS = {
    "summer_wind_letters",
    "cirno_battle",
    "rumia_battle",
    "meiling_battle",
    "aya_battle",
    "scarlet_mansion",
    "patchouli_battle",
}

LOOP_SFX = {"laser", "broom_wind", "underwater"}

ONESHOT_SFX = {
    "shoot", "hit", "hit_low", "graze", "pickup", "pichuun", "spell_declare",
    "charge", "spark", "laser_stop", "danmaku", "ice", "shatter", "moon",
    "wind", "rainbow", "book", "book_cycle", "potion", "heal", "break",
    "retreat", "defeat", "shrine_activate", "shrine_warp", "bell", "coin",
    "shutter", "water", "broom_mount", "ui_ok", "ui_select", "ui_cancel",
}

EXTS = {".wav", ".mp3", ".ogg", ".flac", ".m4a"}


def convert(src: Path, dst: Path, is_loop: bool, target_lufs: float) -> None:
    dst.parent.mkdir(parents=True, exist_ok=True)
    filters = []
    if not is_loop:
        filters.append("silenceremove=start_periods=1:start_threshold=-50dB:stop_periods=1:stop_threshold=-52dB:stop_duration=0.05")
    filters.append(f"loudnorm=I={target_lufs:.1f}:TP=-1.5:LRA=11")
    subprocess.run(
        [
            "ffmpeg", "-y", "-v", "error",
            "-i", str(src),
            "-af", ",".join(filters),
            "-ar", "44100", "-ac", "2",
            "-c:a", "libvorbis", "-q:a", "5",
            str(dst),
        ],
        check=True,
    )


def main() -> int:
    if len(sys.argv) != 2:
        print(__doc__.strip())
        return 2
    src_dir = Path(sys.argv[1]).expanduser().resolve()
    if not src_dir.is_dir():
        print(f"ERROR: not a directory: {src_dir}")
        return 1

    imported = 0
    for path in sorted(src_dir.rglob("*")):
        if not path.is_file() or path.suffix.lower() not in EXTS:
            continue
        stem = path.stem.lower()
        if stem in BGM_IDS:
            dst = AUDIO_DIR / f"{stem}.ogg"
            convert(path, dst, is_loop=True, target_lufs=-14.0)
            print(f"BGM  {path.name} -> {dst.relative_to(ROOT)} ({dst.stat().st_size // 1024} KB)")
            imported += 1
        elif stem in LOOP_SFX:
            dst = SFX_DIR / f"{stem}.ogg"
            convert(path, dst, is_loop=True, target_lufs=-16.0)
            print(f"LOOP {path.name} -> {dst.relative_to(ROOT)} ({dst.stat().st_size // 1024} KB)")
            imported += 1
        elif stem in ONESHOT_SFX:
            dst = SFX_DIR / f"{stem}.ogg"
            convert(path, dst, is_loop=False, target_lufs=-13.0)
            print(f"SFX  {path.name} -> {dst.relative_to(ROOT)} ({dst.stat().st_size // 1024} KB)")
            imported += 1
        else:
            print(f"SKIP {path.name} (unrecognized audio ID '{stem}')")

    print(f"\nImported {imported} file(s). Next run: godot --headless --path godot --quit -e")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
