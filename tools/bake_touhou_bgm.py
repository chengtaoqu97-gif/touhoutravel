#!/usr/bin/env python3
"""Render 7 Touhou Project / Edirol SD-90 style looping BGM tracks via FluidR3_GM.sf2.

Each track renders with wrap-around tail folding so the exported OGG Vorbis loops
seamlessly on the exact bar line. The 3 rhythm-mode tracks preserve exact BPM and beat
counts required by tests/audio_smoke.gd and godot/scripts/rhythm/chart.gd.
"""

from __future__ import annotations

import math
import re
import struct
import subprocess
import sys
import tempfile
import wave
from pathlib import Path

import numpy as np
from scipy.signal import butter, fftconvolve, sosfilt

RATE = 44_100
ROOT = Path(__file__).resolve().parent.parent
AUDIO_DIR = ROOT / "godot" / "audio"
sys.path.insert(0, str(ROOT))

SF_CANDIDATES = [
    Path("/usr/share/sounds/sf2/FluidR3_GM.sf2"),
    Path("/usr/share/sounds/sf2/default-GM.sf2"),
    Path("/usr/share/sounds/sf3/default-GM.sf3"),
    Path("/usr/share/sounds/sf2/TimGM6mb.sf2"),
]


def find_soundfont() -> Path:
    for p in SF_CANDIDATES:
        if p.exists():
            return p
    raise FileNotFoundError("No GM SoundFont found")


SOUNDFONT = find_soundfont()

NOTE_MAP = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}


def mn(note: str | int) -> int:
    if isinstance(note, int):
        return note
    m = re.fullmatch(r"([A-G])([#b]?)([0-9])", note)
    if not m:
        raise ValueError(f"Bad note: {note}")
    name, acc, octv = m.groups()
    semi = NOTE_MAP[name] + (1 if acc == "#" else (-1 if acc == "b" else 0))
    return (int(octv) + 1) * 12 + semi


# ---------------------------------------------------------------------------
# Pure-Python SMF MIDI builder + FluidSynth wrap-around renderer
# ---------------------------------------------------------------------------
def _vlq(n: int) -> bytes:
    n = max(0, int(n))
    out = [n & 0x7F]
    n >>= 7
    while n:
        out.append((n & 0x7F) | 0x80)
        n >>= 7
    return bytes(reversed(out))


class Score:
    def __init__(self, bpm: float, beats: int) -> None:
        self.bpm = float(bpm)
        self.beats = int(beats)
        self.tpq = 480
        self.events: list[tuple[int, int, bytes]] = []
        self.used_channels: set[int] = set()

    def _tk(self, beat: float) -> int:
        return max(0, round(beat * self.tpq))

    def setup(self, ch: int, program: int, vol: int = 100, pan: int = 64, reverb: int = 48, chorus: int = 18) -> None:
        self.used_channels.add(ch)
        self.events.append((0, 1, bytes([0xC0 | ch, program & 0x7F])))
        self.events.append((0, 2, bytes([0xB0 | ch, 7, max(0, min(127, vol))])))
        self.events.append((0, 2, bytes([0xB0 | ch, 10, max(0, min(127, pan))])))
        self.events.append((0, 2, bytes([0xB0 | ch, 91, max(0, min(127, reverb))])))
        self.events.append((0, 2, bytes([0xB0 | ch, 93, max(0, min(127, chorus))])))
        self.events.append((0, 2, bytes([0xB0 | ch, 11, 127])))

    def note(self, ch: int, beat: float, pitch: str | int, dur: float, vel: int = 96) -> None:
        if dur <= 0.0:
            return
        m = max(12, min(115, mn(pitch)))
        v = max(1, min(127, int(vel)))
        t0 = self._tk(beat)
        t1 = max(t0 + 12, self._tk(beat + dur))
        self.events.append((t0, 4, bytes([0x90 | ch, m, v])))
        self.events.append((t1, 3, bytes([0x80 | ch, m, 0])))

    def drum(self, beat: float, note: int, vel: int = 96, dur: float = 0.16) -> None:
        self.note(9, beat, note, dur, vel)

    def render_loop(self, tail_beats: float = 4.0, fs_gain: float = 0.62) -> np.ndarray:
        loop_len_s = self.beats * 60.0 / self.bpm
        exact_samples = round(loop_len_s * RATE)

        # Render slightly longer than loop so note tails wrap back into head seamlessly.
        mpqn = round(60_000_000 / self.bpm)
        msgs = [(0, 0, b"\xFF\x51\x03" + mpqn.to_bytes(3, "big"))] + self.events
        msgs.sort(key=lambda x: (x[0], x[1]))
        end_tk = max(self._tk(self.beats + tail_beats), max(m[0] for m in msgs) + 480)

        body = bytearray()
        last = 0
        for tk, _, data in msgs:
            body.extend(_vlq(tk - last))
            body.extend(data)
            last = tk
        body.extend(_vlq(max(0, end_tk - last)))
        body.extend(b"\xFF\x2F\x00")
        midi = b"MThd" + struct.pack(">IHHH", 6, 0, 1, self.tpq) + b"MTrk" + struct.pack(">I", len(body)) + bytes(body)

        with tempfile.TemporaryDirectory() as tmp:
            mid = Path(tmp) / "bgm.mid"
            wav = Path(tmp) / "bgm.wav"
            mid.write_bytes(midi)
            subprocess.run(
                [
                    "fluidsynth", "-ni", "-q",
                    "-r", str(RATE),
                    "-g", f"{fs_gain:.2f}",
                    "-R", "1", "-C", "1",
                    "-F", str(wav),
                    str(SOUNDFONT),
                    str(mid),
                ],
                check=True,
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
            )
            with wave.open(str(wav), "rb") as wf:
                raw = np.frombuffer(wf.readframes(wf.getnframes()), dtype=np.int16).astype(np.float32) / 32768.0
                ch = wf.getnchannels()
        stereo = raw.reshape(-1, 2) if ch == 2 else np.column_stack([raw, raw])

        # Wrap tail smoothly into start of the loop (zero click at bar wrap).
        out = np.zeros((exact_samples, 2), dtype=np.float32)
        head = min(exact_samples, len(stereo))
        out[:head] = stereo[:head]
        if len(stereo) > exact_samples:
            tail = stereo[exact_samples : min(len(stereo), exact_samples * 2)]
            out[: len(tail)] += tail

        # Tiny 8ms edge polish for zero-crossing safety
        xf = min(exact_samples // 100, round(0.008 * RATE))
        if xf > 2:
            ramp = np.linspace(0.0, 1.0, xf, dtype=np.float32)[:, None]
            out[:xf] = out[:xf] * ramp + out[-xf:] * (1.0 - ramp)

        # Gentle mastering: subtle high-shelf warmth & soft limiting to -1.5 dBFS
        sos_hp = butter(2, 34.0, btype="high", fs=RATE, output="sos")
        out[:, 0] = sosfilt(sos_hp, out[:, 0]).astype(np.float32)
        out[:, 1] = sosfilt(sos_hp, out[:, 1]).astype(np.float32)
        out = np.tanh(out * 1.18) / math.tanh(1.18)
        peak = float(np.max(np.abs(out)))
        if peak < 1e-5:
            raise ValueError("Rendered BGM is silent!")
        target = 10.0 ** (-1.5 / 20.0)
        return np.clip(out * (target / peak), -0.99, 0.99).astype(np.float32)


def add_rock_drums(sc: Score, bars: int, intense: bool = True, taiko_ch: int | None = None) -> None:
    """Classic Touhou arcade drum groove with bar-4/8/16 fills."""
    for bar in range(bars):
        b0 = bar * 4.0
        fill = (bar % 4 == 3)
        crash = (bar % 8 == 0)
        if crash:
            sc.drum(b0, 49, 104 if intense else 82, 0.8)
        for beat in range(4):
            bt = b0 + beat
            # Kick pattern: energetic driving four-on-the-floor / syncopated Touhou feel
            if beat in (0, 2):
                sc.drum(bt, 36, 108 if intense else 88)
            if intense and beat == 1:
                sc.drum(bt + 0.5, 36, 86)
            if intense and beat == 3:
                sc.drum(bt + 0.5, 36, 90)
            # Snare on 2 & 4
            if beat in (1, 3):
                sc.drum(bt, 38, 100 if intense else 78)
            # Crisp 8th/16th hi-hats
            sc.drum(bt, 42, 74 if intense else 56)
            sc.drum(bt + 0.5, 46 if (intense and beat == 3 and not fill) else 42, 66 if intense else 48)
            if intense and beat in (1, 3):
                sc.drum(bt + 0.75, 42, 48)
        if fill:
            for k, t_note in enumerate([50, 48, 47, 45]):
                sc.drum(b0 + 3.0 + k * 0.25, t_note if k > 0 else 38, 88 + k * 6)
        if taiko_ch is not None:
            sc.note(taiko_ch, b0, "D2" if bar % 2 == 0 else "A1", 0.35, 92 if crash else 76)
            if bar % 2 == 1:
                sc.note(taiko_ch, b0 + 2.5, "D2", 0.25, 72)


def add_arp16(sc: Score, ch: int, b0: float, chord_notes: list[str | int], pattern: list[int], vel: int = 76) -> None:
    for i in range(16):
        note = chord_notes[pattern[i % len(pattern)] % len(chord_notes)]
        sc.note(ch, b0 + i * 0.25, note, 0.22, vel + (8 if i % 4 == 0 else 0))


def write_ogg(path: Path, stereo: np.ndarray, quality: int = 5) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    pcm = np.round(np.clip(stereo, -1.0, 1.0) * 32767.0).astype(np.int16)
    with tempfile.TemporaryDirectory() as tmp:
        wav = Path(tmp) / "out.wav"
        with wave.open(str(wav), "wb") as wf:
            wf.setnchannels(2)
            wf.setsampwidth(2)
            wf.setframerate(RATE)
            wf.writeframes(pcm.tobytes())
        subprocess.run(
            [
                "ffmpeg", "-y", "-v", "error",
                "-i", str(wav),
                "-ar", str(RATE), "-ac", "2",
                "-c:a", "libvorbis", "-q:a", str(quality),
                str(path),
            ],
            check=True,
        )


# ---------------------------------------------------------------------------
# 1. summer_wind_letters.ogg — EXACT 94 BPM, 96 beats (61.277 s)
# Preserves bake_music.py HARMONY and MELODY entrances so rhythm chart stays locked!
# ---------------------------------------------------------------------------
def build_summer_wind_letters() -> Score:
    import bake_music as bm
    sc = Score(bpm=94, beats=96)
    sc.setup(0, 73, vol=104, pan=68, reverb=62, chorus=22)   # Concert Flute lead
    sc.setup(1, 0, vol=82, pan=56, reverb=48, chorus=10)     # Acoustic Grand Piano
    sc.setup(2, 46, vol=72, pan=80, reverb=60, chorus=20)    # Orchestral Harp
    sc.setup(3, 48, vol=62, pan=60, reverb=68, chorus=28)    # String Ensemble
    sc.setup(4, 9, vol=54, pan=84, reverb=64, chorus=16)     # Glockenspiel sparkles
    sc.setup(5, 33, vol=86, pan=64, reverb=26, chorus=6)     # Finger Bass
    sc.setup(9, 0, vol=58, pan=64, reverb=34, chorus=0)      # Gentle rhythm kit

    for bar, (bass_note, voicing, strings) in enumerate(bm.HARMONY):
        b0 = bar * 4.0
        sc.note(5, b0, bass_note, 1.9, 86)
        sc.note(5, b0 + 2.0, bass_note, 1.85, 76)
        # Flowing piano & harp broken chords
        for i, n in enumerate(voicing):
            sc.note(1, b0 + i * 0.5, n, 1.6, 72 + (6 if i == 0 else 0))
            sc.note(1, b0 + 2.0 + i * 0.5, n, 1.5, 66 + (6 if i == 0 else 0))
            sc.note(2, b0 + i * 0.5 + 0.25, mn(n) + 12, 1.1, 60)
        # Warm strings pad
        for sn in strings:
            sc.note(3, b0, sn, 3.92, 62 if bar >= 8 else 48)
        # Gentle summer shaker/rim pulse
        sc.drum(b0, 36, 56 if bar >= 4 else 40)
        sc.drum(b0 + 2.0, 37, 46 if bar >= 4 else 32)
        for s in range(4):
            sc.drum(b0 + s + 0.5, 42, 34)
        # Exact MELODY entrances synced with rhythm/chart.gd LETTERS
        for off, note_name, held in bm.MELODY[bar]:
            sc.note(0, b0 + off, note_name, held, 102)
            if bar >= 8 and off < 1.5:
                sc.note(4, b0 + off, mn(note_name) + 12, min(0.65, held), 58)
    return sc


# ---------------------------------------------------------------------------
# 2. cirno_battle.ogg — EXACT 144 BPM, 64 beats (26.667 s) — D minor
# High-energy ice fairy ZUNpet + bright 16th piano + ice celesta sparkles!
# ---------------------------------------------------------------------------
def build_cirno_battle() -> Score:
    sc = Score(bpm=144, beats=64)
    sc.setup(0, 56, vol=106, pan=62, reverb=54, chorus=20)   # ZUNpet Trumpet
    sc.setup(1, 1, vol=88, pan=48, reverb=42, chorus=16)     # Bright Piano 16th riffs
    sc.setup(2, 8, vol=72, pan=86, reverb=62, chorus=22)     # Celesta ice chimes
    sc.setup(3, 48, vol=68, pan=68, reverb=58, chorus=26)    # String Ensemble
    sc.setup(4, 33, vol=96, pan=64, reverb=20, chorus=8)     # Driving Finger Bass
    sc.setup(9, 0, vol=92, pan=64, reverb=28, chorus=0)

    prog = [
        ("D2", ["D4", "F4", "A4", "D5"]), ("Bb1", ["Bb3", "D4", "F4", "Bb4"]),
        ("C2", ["C4", "E4", "G4", "C5"]), ("A1", ["A3", "C#4", "E4", "A4"]),
        ("D2", ["D4", "F4", "A4", "D5"]), ("G2", ["G3", "Bb3", "D4", "G4"]),
        ("Bb1", ["Bb3", "D4", "F4", "Bb4"]), ("A1", ["A3", "C#4", "E4", "A4"]),
        ("F2", ["F4", "A4", "C5", "F5"]), ("C2", ["C4", "E4", "G4", "C5"]),
        ("G2", ["G3", "Bb3", "D4", "G4"]), ("D2", ["D4", "F4", "A4", "D5"]),
        ("Bb1", ["Bb3", "D4", "F4", "Bb4"]), ("C2", ["C4", "E4", "G4", "C5"]),
        ("G2", ["G3", "Bb3", "D4", "G4"]), ("A1", ["A3", "C#4", "E4", "A4"]),
    ]
    mel = [
        [(0, "A5", .5), (.5, "G5", .5), (1, "F5", .5), (1.5, "E5", .5), (2, "D5", 1.0), (3, "A4", .5), (3.5, "D5", .5)],
        [(0, "F5", .75), (.75, "E5", .25), (1, "D5", .5), (1.5, "F5", .5), (2, "G5", .75), (2.75, "F5", .25), (3, "E5", .9)],
        [(0, "G5", .5), (.5, "A5", .5), (1, "Bb5", .5), (1.5, "A5", .5), (2, "G5", .75), (2.75, "F5", .25), (3, "E5", .9)],
        [(0, "E5", .5), (.5, "C#5", .5), (1, "A4", .5), (1.5, "C#5", .5), (2, "E5", .5), (2.5, "G5", .5), (3, "A5", .9)],
        [(0, "A5", .5), (.5, "G5", .5), (1, "F5", .5), (1.5, "A5", .5), (2, "D6", 1.0), (3, "C6", .5), (3.5, "A5", .5)],
        [(0, "Bb5", .75), (.75, "A5", .25), (1, "G5", .5), (1.5, "D5", .5), (2, "G5", 1.0), (3, "Bb5", .5), (3.5, "A5", .5)],
        [(0, "F5", .5), (.5, "G5", .5), (1, "A5", .5), (1.5, "F5", .5), (2, "D5", 1.0), (3, "F5", .5), (3.5, "G5", .5)],
        [(0, "A5", 1.0), (1, "G5", .5), (1.5, "F5", .5), (2, "E5", 1.5), (3.5, "C#5", .45)],
        [(0, "C6", .75), (.75, "Bb5", .25), (1, "A5", .5), (1.5, "F5", .5), (2, "A5", .75), (2.75, "G5", .25), (3, "F5", .9)],
        [(0, "G5", .75), (.75, "F5", .25), (1, "E5", .5), (1.5, "C5", .5), (2, "G5", .5), (2.5, "A5", .5), (3, "G5", .9)],
        [(0, "Bb5", .5), (.5, "A5", .5), (1, "G5", .5), (1.5, "D5", .5), (2, "F5", .75), (2.75, "G5", .25), (3, "A5", .9)],
        [(0, "A5", .75), (.75, "G5", .25), (1, "F5", .5), (1.5, "D5", .5), (2, "F5", .5), (2.5, "A5", .5), (3, "D6", .9)],
        [(0, "D6", .5), (.5, "C6", .5), (1, "Bb5", .5), (1.5, "F5", .5), (2, "D5", .5), (2.5, "F5", .5), (3, "Bb5", .9)],
        [(0, "C6", .5), (.5, "Bb5", .5), (1, "A5", .5), (1.5, "G5", .5), (2, "E5", .5), (2.5, "G5", .5), (3, "C6", .9)],
        [(0, "Bb5", .5), (.5, "A5", .5), (1, "G5", .5), (1.5, "F5", .5), (2, "E5", .5), (2.5, "F5", .5), (3, "G5", .9)],
        [(0, "A5", .75), (.75, "G5", .25), (1, "E5", .5), (1.5, "C#5", .5), (2, "A4", .5), (2.5, "E5", .5), (3, "A5", .9)],
    ]
    for bar, (bass, chd) in enumerate(prog):
        b0 = bar * 4.0
        # Octave bouncing Touhou bass
        for step in range(8):
            sc.note(4, b0 + step * 0.5, mn(bass) + (12 if step % 2 == 1 else 0), 0.42, 98 if step % 2 == 0 else 80)
        # Signature 16th-note bright piano riff
        add_arp16(sc, 1, b0, chd, [0, 2, 1, 3, 2, 1, 0, 2], 78)
        # String harmony pad
        sc.note(3, b0, chd[0], 3.9, 66)
        sc.note(3, b0, chd[2], 3.9, 62)
        # Sparkling ice celesta on upbeat
        for k in range(4):
            sc.note(2, b0 + k + 0.5, mn(chd[k]) + 12, 0.35, 68)
        # ZUNpet heroic lead
        for off, pitch, dur in mel[bar]:
            sc.note(0, b0 + off, pitch, dur * 0.94, 108)
            if bar >= 8:
                sc.note(2, b0 + off, mn(pitch), dur * 0.8, 52)
    add_rock_drums(sc, 16, intense=True)
    return sc


# ---------------------------------------------------------------------------
# 3. rumia_battle.ogg — EXACT 126 BPM, 64 beats (30.476 s) — E minor
# Nocturnal gothic baroque harpsichord + oboe/ZUNpet + moonlit harp!
# ---------------------------------------------------------------------------
def build_rumia_battle() -> Score:
    sc = Score(bpm=126, beats=64)
    sc.setup(0, 68, vol=104, pan=58, reverb=62, chorus=18)   # Oboe nocturnal lead
    sc.setup(1, 56, vol=82, pan=68, reverb=58, chorus=16)    # ZUNpet counter/chorus
    sc.setup(2, 6, vol=84, pan=44, reverb=50, chorus=10)     # Harpsichord baroque riff
    sc.setup(3, 48, vol=70, pan=74, reverb=70, chorus=26)    # Dark Strings
    sc.setup(4, 46, vol=68, pan=86, reverb=68, chorus=22)    # Moonlit Harp
    sc.setup(5, 33, vol=94, pan=64, reverb=22, chorus=6)     # Walking Bass
    sc.setup(9, 0, vol=86, pan=64, reverb=32, chorus=0)

    prog = [
        ("E2", ["E4", "G4", "B4", "E5"]), ("C2", ["C4", "E4", "G4", "C5"]),
        ("D2", ["D4", "F#4", "A4", "D5"]), ("B1", ["B3", "D#4", "F#4", "B4"]),
        ("E2", ["E4", "G4", "B4", "E5"]), ("A2", ["A3", "C4", "E4", "A4"]),
        ("C2", ["C4", "E4", "G4", "C5"]), ("B1", ["B3", "D#4", "F#4", "B4"]),
        ("G2", ["G3", "B3", "D4", "G4"]), ("D2", ["D4", "F#4", "A4", "D5"]),
        ("A2", ["A3", "C4", "E4", "A4"]), ("E2", ["E4", "G4", "B4", "E5"]),
        ("C2", ["C4", "E4", "G4", "C5"]), ("B1", ["B3", "D#4", "F#4", "B4"]),
        ("A2", ["A3", "C4", "E4", "A4"]), ("B1", ["B3", "D#4", "F#4", "B4"]),
    ]
    mel = [
        [(0, "B4", .75), (.75, "E5", .75), (1.5, "G5", .5), (2, "F#5", 1.0), (3, "E5", .9)],
        [(0, "G5", .75), (.75, "E5", .75), (1.5, "C5", .5), (2, "E5", 1.0), (3, "G5", .9)],
        [(0, "A5", .75), (.75, "F#5", .75), (1.5, "D5", .5), (2, "F#5", 1.0), (3, "A5", .9)],
        [(0, "B5", 1.0), (1, "A5", .5), (1.5, "G5", .5), (2, "F#5", 1.0), (3, "D#5", .9)],
        [(0, "E5", .75), (.75, "G5", .75), (1.5, "B5", .5), (2, "C6", 1.0), (3, "B5", .9)],
        [(0, "A5", .5), (.5, "E5", .5), (1, "C5", .5), (1.5, "E5", .5), (2, "A5", 1.2), (3.25, "G5", .7)],
        [(0, "G5", .75), (.75, "F#5", .75), (1.5, "E5", .5), (2, "G5", 1.0), (3, "C6", .9)],
        [(0, "B5", 1.5), (1.5, "A5", .5), (2, "F#5", 1.5), (3.5, "B4", .45)],
        [(0, "B5", .75), (.75, "G5", .75), (1.5, "D5", .5), (2, "G5", 1.0), (3, "B5", .9)],
        [(0, "A5", .75), (.75, "F#5", .75), (1.5, "D5", .5), (2, "A5", 1.0), (3, "F#5", .9)],
        [(0, "E5", .5), (.5, "A5", .5), (1, "C6", .5), (1.5, "B5", .5), (2, "A5", 1.0), (3, "E5", .9)],
        [(0, "G5", .75), (.75, "E5", .75), (1.5, "B4", .5), (2, "E5", 1.0), (3, "G5", .9)],
        [(0, "G5", .5), (.5, "C6", .5), (1, "B5", .5), (1.5, "G5", .5), (2, "E5", 1.0), (3, "G5", .9)],
        [(0, "F#5", .5), (.5, "B5", .5), (1, "A5", .5), (1.5, "F#5", .5), (2, "D#5", 1.0), (3, "F#5", .9)],
        [(0, "E5", .75), (.75, "G5", .75), (1.5, "A5", .5), (2, "C6", 1.0), (3, "A5", .9)],
        [(0, "B5", 1.0), (1, "A5", .5), (1.5, "F#5", .5), (2, "D#5", 1.5), (3.5, "B4", .45)],
    ]
    for bar, (bass, chd) in enumerate(prog):
        b0 = bar * 4.0
        for s in range(4):
            sc.note(5, b0 + s, mn(bass) + (12 if s % 2 == 1 else 0), 0.85, 92)
        add_arp16(sc, 2, b0, chd, [0, 1, 2, 3, 2, 1], 76)
        sc.note(3, b0, chd[0], 3.9, 64)
        sc.note(3, b0, chd[2], 3.9, 58)
        for i, n in enumerate(chd):
            sc.note(4, b0 + i * 0.5, mn(n) + 12, 0.9, 62)
        for off, pitch, dur in mel[bar]:
            sc.note(0, b0 + off, pitch, dur * 0.95, 102)
            if bar >= 8:
                sc.note(1, b0 + off, pitch, dur * 0.92, 86)
    add_rock_drums(sc, 16, intense=True)
    return sc


# ---------------------------------------------------------------------------
# 4. meiling_battle.ogg — NEW (142 BPM, 64 beats, 27.042 s) — B minor / D pentatonic
# Hong Meiling Chinese-styled energetic Touhou gatekeeper battle theme!
# ---------------------------------------------------------------------------
def build_meiling_battle() -> Score:
    sc = Score(bpm=142, beats=64)
    sc.setup(0, 73, vol=106, pan=62, reverb=58, chorus=20)   # Chinese Dizi / Flute lead
    sc.setup(1, 56, vol=90, pan=70, reverb=56, chorus=18)    # ZUNpet heroic chorus
    sc.setup(2, 107, vol=86, pan=44, reverb=54, chorus=14)   # Koto rapid flourishes
    sc.setup(3, 48, vol=68, pan=68, reverb=62, chorus=24)    # String Ensemble
    sc.setup(4, 33, vol=96, pan=64, reverb=22, chorus=6)     # Bass
    sc.setup(5, 116, vol=86, pan=64, reverb=40, chorus=0)    # Taiko
    sc.setup(9, 0, vol=88, pan=64, reverb=30, chorus=0)

    prog = [
        ("B1", ["B3", "D4", "F#4", "A4"]), ("G2", ["G3", "B3", "D4", "F#4"]),
        ("A2", ["A3", "D4", "E4", "A4"]), ("F#2", ["F#3", "A3", "C#4", "F#4"]),
        ("B1", ["B3", "D4", "F#4", "B4"]), ("E2", ["E3", "A3", "B3", "E4"]),
        ("G2", ["G3", "B3", "D4", "G4"]), ("F#2", ["F#3", "A#3", "C#4", "F#4"]),
        ("D2", ["D4", "F#4", "A4", "D5"]), ("A2", ["A3", "D4", "E4", "A4"]),
        ("B1", ["B3", "D4", "F#4", "B4"]), ("G2", ["G3", "B3", "D4", "F#4"]),
        ("E2", ["E3", "A3", "B3", "E4"]), ("F#2", ["F#3", "A3", "C#4", "F#4"]),
        ("G2", ["G3", "B3", "D4", "A4"]), ("F#2", ["F#3", "A#3", "C#4", "F#4"]),
    ]
    mel = [
        [(0, "F#5", .75), (.75, "E5", .25), (1, "D5", .5), (1.5, "B4", .5), (2, "D5", 1.0), (3, "E5", .5), (3.5, "F#5", .5)],
        [(0, "B5", .75), (.75, "A5", .25), (1, "F#5", .5), (1.5, "E5", .5), (2, "D5", 1.25), (3.25, "E5", .7)],
        [(0, "E5", .5), (.5, "F#5", .5), (1, "A5", .5), (1.5, "B5", .5), (2, "A5", 1.0), (3, "F#5", .5), (3.5, "E5", .5)],
        [(0, "F#5", 1.0), (1, "E5", .5), (1.5, "C#5", .5), (2, "A4", 1.0), (3, "C#5", .5), (3.5, "E5", .5)],
        [(0, "F#5", .5), (.5, "A5", .5), (1, "B5", .75), (1.75, "A5", .25), (2, "F#5", 1.0), (3, "D5", .9)],
        [(0, "E5", .75), (.75, "F#5", .25), (1, "A5", .5), (1.5, "F#5", .5), (2, "B5", 1.2), (3.25, "A5", .7)],
        [(0, "B5", .5), (.5, "D6", .5), (1, "B5", .5), (1.5, "A5", .5), (2, "F#5", 1.0), (3, "E5", .9)],
        [(0, "F#5", 1.5), (1.5, "C#5", .5), (2, "F#5", 1.5), (3.5, "E5", .45)],
        [(0, "A5", .75), (.75, "B5", .25), (1, "D6", .5), (1.5, "B5", .5), (2, "A5", 1.0), (3, "F#5", .9)],
        [(0, "E5", .75), (.75, "F#5", .25), (1, "A5", .5), (1.5, "B5", .5), (2, "A5", 1.2), (3.25, "E5", .7)],
        [(0, "B5", .75), (.75, "A5", .25), (1, "F#5", .5), (1.5, "D5", .5), (2, "F#5", 1.0), (3, "B5", .9)],
        [(0, "D6", .5), (.5, "B5", .5), (1, "A5", .5), (1.5, "F#5", .5), (2, "G5", .5), (2.5, "A5", .5), (3, "B5", .9)],
        [(0, "A5", .5), (.5, "F#5", .5), (1, "E5", .5), (1.5, "D5", .5), (2, "E5", 1.0), (3, "F#5", .9)],
        [(0, "A5", .5), (.5, "B5", .5), (1, "A5", .5), (1.5, "F#5", .5), (2, "E5", 1.0), (3, "C#5", .9)],
        [(0, "D5", .5), (.5, "E5", .5), (1, "F#5", .5), (1.5, "A5", .5), (2, "B5", 1.0), (3, "D6", .9)],
        [(0, "C#6", 1.0), (1, "B5", .5), (1.5, "A#5", .5), (2, "F#5", 1.5), (3.5, "E5", .45)],
    ]
    for bar, (bass, chd) in enumerate(prog):
        b0 = bar * 4.0
        for step in range(8):
            sc.note(4, b0 + step * 0.5, mn(bass) + (12 if step % 2 == 1 else 0), 0.42, 96 if step % 2 == 0 else 76)
        add_arp16(sc, 2, b0, chd, [0, 1, 3, 2, 1, 3, 2, 0], 78)
        sc.note(3, b0, chd[0], 3.9, 66)
        sc.note(3, b0, chd[2], 3.9, 62)
        for off, pitch, dur in mel[bar]:
            sc.note(0, b0 + off, pitch, dur * 0.94, 108)
            if bar >= 8:
                sc.note(1, b0 + off, pitch, dur * 0.90, 92)
    add_rock_drums(sc, 16, intense=True, taiko_ch=5)
    return sc


# ---------------------------------------------------------------------------
# 5. aya_battle.ogg — NEW (156 BPM, 64 beats, 24.615 s) — A minor
# High-speed Tengu mountain gale (Shakuhachi + ZUNpet + blistering 16th Piano)!
# ---------------------------------------------------------------------------
def build_aya_battle() -> Score:
    sc = Score(bpm=156, beats=64)
    sc.setup(0, 56, vol=106, pan=62, reverb=54, chorus=20)   # ZUNpet
    sc.setup(1, 77, vol=96, pan=74, reverb=62, chorus=16)    # Shakuhachi
    sc.setup(2, 1, vol=86, pan=44, reverb=42, chorus=12)     # Bright Piano
    sc.setup(3, 48, vol=68, pan=68, reverb=58, chorus=24)    # Strings
    sc.setup(4, 33, vol=96, pan=64, reverb=20, chorus=8)     # Bass
    sc.setup(5, 116, vol=88, pan=64, reverb=38, chorus=0)    # Taiko
    sc.setup(9, 0, vol=94, pan=64, reverb=28, chorus=0)

    prog = [
        ("A1", ["A3", "C4", "E4", "A4"]), ("F2", ["F3", "A3", "C4", "F4"]),
        ("G2", ["G3", "B3", "D4", "G4"]), ("E2", ["E3", "G#3", "B3", "E4"]),
        ("A1", ["A3", "C4", "E4", "A4"]), ("D2", ["D4", "F4", "A4", "D5"]),
        ("G2", ["G3", "B3", "D4", "G4"]), ("E2", ["E3", "G#3", "B3", "E4"]),
        ("C2", ["C4", "E4", "G4", "C5"]), ("G2", ["G3", "B3", "D4", "G4"]),
        ("F2", ["F3", "A3", "C4", "F4"]), ("E2", ["E3", "G#3", "B3", "E4"]),
        ("D2", ["D4", "F4", "A4", "D5"]), ("E2", ["E3", "G#3", "B3", "E4"]),
        ("F2", ["F3", "A3", "C4", "F4"]), ("G2", ["G3", "B3", "D4", "G4"]),
    ]
    mel = [
        [(0, "E5", .5), (.5, "A5", .5), (1, "C6", .5), (1.5, "B5", .5), (2, "A5", .75), (2.75, "G5", .25), (3, "E5", .9)],
        [(0, "F5", .5), (.5, "A5", .5), (1, "C6", .5), (1.5, "A5", .5), (2, "F5", 1.0), (3, "A5", .9)],
        [(0, "G5", .5), (.5, "B5", .5), (1, "D6", .5), (1.5, "B5", .5), (2, "G5", 1.0), (3, "B5", .9)],
        [(0, "B5", .75), (.75, "A5", .25), (1, "G#5", .5), (1.5, "E5", .5), (2, "B5", 1.5), (3.5, "E5", .45)],
        [(0, "A5", .5), (.5, "B5", .5), (1, "C6", .5), (1.5, "D6", .5), (2, "E6", 1.0), (3, "C6", .9)],
        [(0, "D6", .5), (.5, "C6", .5), (1, "A5", .5), (1.5, "F5", .5), (2, "A5", 1.0), (3, "D6", .9)],
        [(0, "D6", .5), (.5, "B5", .5), (1, "G5", .5), (1.5, "A5", .5), (2, "B5", 1.0), (3, "G5", .9)],
        [(0, "E5", .5), (.5, "G#5", .5), (1, "B5", .5), (1.5, "D6", .5), (2, "E6", 1.5), (3.5, "B5", .45)],
        [(0, "E6", .75), (.75, "D6", .25), (1, "C6", .5), (1.5, "G5", .5), (2, "C6", 1.0), (3, "E6", .9)],
        [(0, "D6", .75), (.75, "C6", .25), (1, "B5", .5), (1.5, "G5", .5), (2, "B5", 1.0), (3, "D6", .9)],
        [(0, "C6", .5), (.5, "A5", .5), (1, "F5", .5), (1.5, "A5", .5), (2, "C6", 1.0), (3, "A5", .9)],
        [(0, "B5", .5), (.5, "G#5", .5), (1, "E5", .5), (1.5, "G#5", .5), (2, "B5", 1.0), (3, "E5", .9)],
        [(0, "A5", .5), (.5, "D6", .5), (1, "C6", .5), (1.5, "A5", .5), (2, "F5", 1.0), (3, "A5", .9)],
        [(0, "G#5", .5), (.5, "B5", .5), (1, "E6", .5), (1.5, "B5", .5), (2, "G#5", 1.0), (3, "B5", .9)],
        [(0, "A5", .5), (.5, "C6", .5), (1, "F6", .5), (1.5, "E6", .5), (2, "C6", 1.0), (3, "A5", .9)],
        [(0, "D6", .5), (.5, "B5", .5), (1, "G5", .5), (1.5, "D6", .5), (2, "E6", 1.5), (3.5, "B5", .45)],
    ]
    for bar, (bass, chd) in enumerate(prog):
        b0 = bar * 4.0
        for step in range(8):
            sc.note(4, b0 + step * 0.5, mn(bass) + (12 if step % 2 == 1 else 0), 0.42, 98 if step % 2 == 0 else 80)
        add_arp16(sc, 2, b0, chd, [0, 2, 3, 1, 2, 3, 1, 0], 78)
        sc.note(3, b0, chd[0], 3.9, 64)
        sc.note(3, b0, chd[2], 3.9, 60)
        for off, pitch, dur in mel[bar]:
            sc.note(0, b0 + off, pitch, dur * 0.92, 108)
            sc.note(1, b0 + off, mn(pitch), dur * 0.92, 84 if bar < 8 else 96)
    add_rock_drums(sc, 16, intense=True, taiko_ch=5)
    return sc


# ---------------------------------------------------------------------------
# 6. scarlet_mansion.ogg — NEW (116 BPM, 64 beats, 33.103 s) — G minor
# Scarlet Devil Mansion baroque manor (Harpsichord + Pipe Organ + Strings + Celesta)
# ---------------------------------------------------------------------------
def build_scarlet_mansion() -> Score:
    sc = Score(bpm=116, beats=64)
    sc.setup(0, 6, vol=88, pan=48, reverb=68, chorus=16)     # Harpsichord
    sc.setup(1, 19, vol=76, pan=64, reverb=78, chorus=22)    # Church Pipe Organ
    sc.setup(2, 48, vol=82, pan=74, reverb=76, chorus=28)    # Strings
    sc.setup(3, 8, vol=72, pan=84, reverb=74, chorus=20)     # Celesta
    sc.setup(4, 47, vol=74, pan=60, reverb=66, chorus=0)     # Timpani

    prog = [
        ("G2", ["G3", "Bb3", "D4", "G4"]), ("Eb2", ["Eb3", "G3", "Bb3", "Eb4"]),
        ("C2", ["C4", "Eb4", "G4", "C5"]), ("D2", ["D3", "F#3", "A3", "D4"]),
        ("G2", ["G3", "Bb3", "D4", "G4"]), ("F2", ["F3", "A3", "C4", "F4"]),
        ("Eb2", ["Eb3", "G3", "Bb3", "Eb4"]), ("D2", ["D3", "F#3", "A3", "D4"]),
    ] * 2
    mel = [
        [(0, "D5", 1.5), (1.5, "Eb5", .5), (2, "D5", 1.0), (3, "Bb4", .9)],
        [(0, "C5", 1.5), (1.5, "Bb4", .5), (2, "G4", 1.0), (3, "Eb5", .9)],
        [(0, "Eb5", 1.0), (1, "D5", .5), (1.5, "C5", .5), (2, "G4", 1.0), (3, "C5", .9)],
        [(0, "D5", 1.5), (1.5, "C5", .5), (2, "A4", 1.5), (3.5, "F#4", .45)],
        [(0, "G5", 1.5), (1.5, "F5", .5), (2, "D5", 1.0), (3, "Bb4", .9)],
        [(0, "F5", 1.0), (1, "Eb5", .5), (1.5, "D5", .5), (2, "C5", 1.0), (3, "A4", .9)],
        [(0, "Bb4", 1.0), (1, "D5", .5), (1.5, "Eb5", .5), (2, "G5", 1.0), (3, "Eb5", .9)],
        [(0, "F#5", 1.5), (1.5, "D5", .5), (2, "A4", 1.5), (3.5, "D5", .45)],
    ] * 2
    for bar, (bass, chd) in enumerate(prog):
        b0 = bar * 4.0
        sc.note(1, b0, bass, 3.9, 86)
        sc.note(1, b0, chd[1], 3.9, 64)
        sc.note(1, b0, chd[2], 3.9, 64)
        for i in range(8):
            sc.note(0, b0 + i * 0.5, chd[i % len(chd)], 0.45, 76 if i % 2 == 0 else 60)
        for off, pitch, dur in mel[bar]:
            sc.note(2, b0 + off, pitch, dur * 0.96, 88)
            sc.note(3, b0 + off, mn(pitch) + (12 if bar >= 8 else 0), dur * 0.9, 72)
        if bar % 2 == 0:
            sc.note(4, b0, bass, 0.7, 74)
    return sc


# ---------------------------------------------------------------------------
# 7. patchouli_battle.ogg — NEW (138 BPM, 64 beats, 27.826 s) — C# minor
# Five-element arcane library duel (Pipe Organ + Harpsichord + ZUNpet + Strings)!
# ---------------------------------------------------------------------------
def build_patchouli_battle() -> Score:
    sc = Score(bpm=138, beats=64)
    sc.setup(0, 56, vol=102, pan=64, reverb=62, chorus=20)   # ZUNpet
    sc.setup(1, 19, vol=86, pan=56, reverb=72, chorus=24)    # Pipe Organ
    sc.setup(2, 6, vol=84, pan=44, reverb=54, chorus=12)     # Harpsichord
    sc.setup(3, 48, vol=72, pan=76, reverb=72, chorus=28)    # Strings
    sc.setup(4, 33, vol=94, pan=64, reverb=22, chorus=6)     # Bass
    sc.setup(5, 47, vol=82, pan=64, reverb=52, chorus=0)     # Timpani
    sc.setup(9, 0, vol=88, pan=64, reverb=32, chorus=0)

    prog = [
        ("C#2", ["C#4", "E4", "G#4", "C#5"]), ("A1", ["A3", "C#4", "E4", "A4"]),
        ("B1", ["B3", "D#4", "F#4", "B4"]), ("G#1", ["G#3", "C4", "D#4", "G#4"]),
        ("C#2", ["C#4", "E4", "G#4", "C#5"]), ("F#2", ["F#3", "A3", "C#4", "F#4"]),
        ("A1", ["A3", "C#4", "E4", "A4"]), ("G#1", ["G#3", "C4", "D#4", "G#4"]),
        ("E2", ["E4", "G#4", "B4", "E5"]), ("B1", ["B3", "D#4", "F#4", "B4"]),
        ("F#2", ["F#3", "A3", "C#4", "F#4"]), ("C#2", ["C#4", "E4", "G#4", "C#5"]),
        ("A1", ["A3", "C#4", "E4", "A4"]), ("G#1", ["G#3", "C4", "D#4", "G#4"]),
        ("F#2", ["F#3", "A3", "C#4", "F#4"]), ("G#1", ["G#3", "C4", "D#4", "G#4"]),
    ]
    mel = [
        [(0, "G#5", .75), (.75, "F#5", .25), (1, "E5", .5), (1.5, "C#5", .5), (2, "G#5", 1.0), (3, "B5", .9)],
        [(0, "A5", .75), (.75, "G#5", .25), (1, "E5", .5), (1.5, "C#5", .5), (2, "A5", 1.0), (3, "E5", .9)],
        [(0, "B5", .75), (.75, "A5", .25), (1, "F#5", .5), (1.5, "D#5", .5), (2, "B5", 1.0), (3, "F#5", .9)],
        [(0, "C6", 1.0), (1, "B5", .5), (1.5, "G#5", .5), (2, "D#5", 1.0), (3, "G#5", .9)],
        [(0, "C#6", .75), (.75, "B5", .25), (1, "G#5", .5), (1.5, "E5", .5), (2, "G#5", 1.0), (3, "C#6", .9)],
        [(0, "A5", .5), (.5, "F#5", .5), (1, "C#5", .5), (1.5, "F#5", .5), (2, "A5", 1.0), (3, "C#6", .9)],
        [(0, "B5", .5), (.5, "A5", .5), (1, "G#5", .5), (1.5, "E5", .5), (2, "A5", 1.0), (3, "E5", .9)],
        [(0, "G#5", 1.5), (1.5, "F#5", .5), (2, "D#5", 1.5), (3.5, "C5", .45)],
        [(0, "B5", .75), (.75, "G#5", .25), (1, "E5", .5), (1.5, "G#5", .5), (2, "B5", 1.0), (3, "E6", .9)],
        [(0, "D#6", .75), (.75, "C#6", .25), (1, "B5", .5), (1.5, "F#5", .5), (2, "B5", 1.0), (3, "D#6", .9)],
        [(0, "C#6", .5), (.5, "A5", .5), (1, "F#5", .5), (1.5, "A5", .5), (2, "C#6", 1.0), (3, "A5", .9)],
        [(0, "G#5", .5), (.5, "C#6", .5), (1, "B5", .5), (1.5, "G#5", .5), (2, "E5", 1.0), (3, "G#5", .9)],
        [(0, "A5", .5), (.5, "E5", .5), (1, "C#5", .5), (1.5, "E5", .5), (2, "A5", 1.0), (3, "C#6", .9)],
        [(0, "C6", .5), (.5, "G#5", .5), (1, "D#5", .5), (1.5, "G#5", .5), (2, "C6", 1.0), (3, "G#5", .9)],
        [(0, "F#5", .5), (.5, "A5", .5), (1, "C#6", .5), (1.5, "A5", .5), (2, "F#5", 1.0), (3, "A5", .9)],
        [(0, "G#5", 1.0), (1, "F#5", .5), (1.5, "D#5", .5), (2, "C5", 1.5), (3.5, "G#4", .45)],
    ]
    for bar, (bass, chd) in enumerate(prog):
        b0 = bar * 4.0
        for step in range(8):
            sc.note(4, b0 + step * 0.5, mn(bass) + (12 if step % 2 == 1 else 0), 0.42, 94 if step % 2 == 0 else 76)
        add_arp16(sc, 2, b0, chd, [0, 2, 1, 3, 2, 0, 3, 1], 76)
        sc.note(1, b0, chd[0], 3.9, 64)
        sc.note(1, b0, chd[2], 3.9, 58)
        sc.note(3, b0, chd[0], 3.9, 68)
        sc.note(3, b0, chd[2], 3.9, 64)
        for off, pitch, dur in mel[bar]:
            sc.note(0, b0 + off, pitch, dur * 0.94, 106)
        if bar % 2 == 0:
            sc.note(5, b0, bass, 0.55, 86)
    add_rock_drums(sc, 16, intense=True)
    return sc


TRACKS = {
    "summer_wind_letters": (build_summer_wind_letters, 61.277),
    "cirno_battle": (build_cirno_battle, 26.667),
    "rumia_battle": (build_rumia_battle, 30.476),
    "meiling_battle": (build_meiling_battle, 27.042),
    "aya_battle": (build_aya_battle, 24.615),
    "scarlet_mansion": (build_scarlet_mansion, 33.103),
    "patchouli_battle": (build_patchouli_battle, 27.826),
}


def main() -> None:
    print(f"Using SoundFont: {SOUNDFONT}")
    total_kb = 0.0
    for name, (builder, expected_s) in TRACKS.items():
        sc = builder()
        stereo = sc.render_loop(tail_beats=4.0, fs_gain=0.58)
        dur = len(stereo) / RATE
        out_path = AUDIO_DIR / f"{name}.ogg"
        # q=4 (~128 kbps VBR stereo) keeps total bundle size mobile-friendly & crisp
        write_ogg(out_path, stereo, quality=4)
        sz_kb = out_path.stat().st_size / 1024.0
        total_kb += sz_kb
        rms = float(np.sqrt(np.mean(stereo * stereo)))
        diff = abs(dur - expected_s)
        status = "OK" if diff < 0.03 else "WARN"
        print(f"  [{status}] {name:22s}  {dur:6.3f}s (exp {expected_s:6.3f}s)  rms={rms:.3f}  {sz_kb:6.1f} KB")
    print(f"Done: {len(TRACKS)} BGM tracks baked ({total_kb:.1f} KB total)")


if __name__ == "__main__":
    main()
