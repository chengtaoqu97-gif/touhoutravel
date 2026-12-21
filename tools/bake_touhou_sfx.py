#!/usr/bin/env python3
"""Bake 36 authentic Touhou Project-style sound effects into godot/audio/sfx/*.ogg.

Combines real-sampled General MIDI layers rendered with FluidSynth (default-GM.sf3
or TimGM6mb.sf2) with multi-layer arcade FM/PSG synthesis, resonant foley filters,
and stereo convolution room ambience. Zero sterile single-sine oscillator sweeps.
"""

from __future__ import annotations

import math
import os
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
OUT_DIR = ROOT / "godot" / "audio" / "sfx"

SF_CANDIDATES = [
    Path("/usr/share/sounds/sf3/default-GM.sf3"),
    Path("/usr/share/sounds/sf2/default-GM.sf2"),
    Path("/usr/share/sounds/sf2/TimGM6mb.sf2"),
]


def find_soundfont() -> Path:
    for p in SF_CANDIDATES:
        if p.exists():
            return p
    raise FileNotFoundError("No GM SoundFont found under /usr/share/sounds/")


SOUNDFONT = find_soundfont()


# ---------------------------------------------------------------------------
# Pure-Python Standard MIDI File writer + FluidSynth renderer
# ---------------------------------------------------------------------------
def _vlq(n: int) -> bytes:
    n = max(0, int(n))
    out = [n & 0x7F]
    n >>= 7
    while n:
        out.append((n & 0x7F) | 0x80)
        n >>= 7
    return bytes(reversed(out))


def render_midi_stereo(
    events: list[tuple[float, str, int, int, int]],
    duration: float,
    programs: dict[int, int] | None = None,
    reverb_level: int = 36,
    gain: float = 0.85,
) -> np.ndarray:
    """Render MIDI events [(time_sec, 'on'|'off'|'cc', ch, a, b), ...] to stereo float32."""
    tpq = 480
    bpm = 120.0
    sec_to_tick = lambda s: max(0, round(s * (bpm / 60.0) * tpq))

    track_msgs: list[tuple[int, int, bytes]] = []
    # Tempo meta event (500,000 us per beat = 120 BPM)
    track_msgs.append((0, 0, b"\xFF\x51\x03" + (500_000).to_bytes(3, "big")))
    if programs:
        for ch, prog in programs.items():
            track_msgs.append((0, 1, bytes([0xC0 | (ch & 0x0F), prog & 0x7F])))
            track_msgs.append((0, 2, bytes([0xB0 | (ch & 0x0F), 7, 112])))
            track_msgs.append((0, 2, bytes([0xB0 | (ch & 0x0F), 11, 127])))
            track_msgs.append((0, 2, bytes([0xB0 | (ch & 0x0F), 91, reverb_level & 0x7F])))

    order = {"cc": 2, "off": 3, "on": 4}
    for t_sec, kind, ch, a, b in events:
        tk = sec_to_tick(t_sec)
        if kind == "on":
            track_msgs.append((tk, order[kind], bytes([0x90 | (ch & 0x0F), a & 0x7F, max(1, min(127, b))])))
        elif kind == "off":
            track_msgs.append((tk, order[kind], bytes([0x80 | (ch & 0x0F), a & 0x7F, 0])))
        elif kind == "cc":
            track_msgs.append((tk, order[kind], bytes([0xB0 | (ch & 0x0F), a & 0x7F, b & 0x7F])))

    end_tick = max(sec_to_tick(duration + 0.6), max((m[0] for m in track_msgs), default=0) + 240)
    track_msgs.sort(key=lambda x: (x[0], x[1]))

    body = bytearray()
    last_tk = 0
    for tk, _, data in track_msgs:
        body.extend(_vlq(tk - last_tk))
        body.extend(data)
        last_tk = tk
    body.extend(_vlq(max(0, end_tick - last_tk)))
    body.extend(b"\xFF\x2F\x00")

    header = b"MThd" + struct.pack(">IHHH", 6, 0, 1, tpq)
    track = b"MTrk" + struct.pack(">I", len(body)) + bytes(body)

    with tempfile.TemporaryDirectory() as tmp:
        mid_path = Path(tmp) / "sfx.mid"
        wav_path = Path(tmp) / "sfx.wav"
        mid_path.write_bytes(header + track)
        subprocess.run(
            [
                "fluidsynth", "-ni", "-q",
                "-r", str(RATE),
                "-g", f"{gain:.2f}",
                "-R", "1", "-C", "0",
                "-F", str(wav_path),
                str(SOUNDFONT),
                str(mid_path),
            ],
            check=True,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
        )
        with wave.open(str(wav_path), "rb") as wf:
            frames = wf.readframes(wf.getnframes())
            ch = wf.getnchannels()
    arr = np.frombuffer(frames, dtype=np.int16).astype(np.float32) / 32768.0
    if ch == 2:
        stereo = arr.reshape(-1, 2)
    else:
        stereo = np.column_stack([arr, arr])
    target = round(duration * RATE)
    if len(stereo) < target:
        pad = np.zeros((target - len(stereo), 2), dtype=np.float32)
        stereo = np.vstack([stereo, pad])
    return stereo[:target].copy()


def note_events(ch: int, notes: list[tuple[float, int, float, int]]) -> list[tuple[float, str, int, int, int]]:
    out = []
    for t, midi, dur, vel in notes:
        out.append((t, "on", ch, midi, vel))
        out.append((t + dur, "off", ch, midi, 0))
    return out


# ---------------------------------------------------------------------------
# DSP building blocks
# ---------------------------------------------------------------------------
def t_axis(seconds: float) -> np.ndarray:
    return np.arange(max(1, round(seconds * RATE)), dtype=np.float32) / RATE


def bp(sig: np.ndarray, lo: float, hi: float, order: int = 2) -> np.ndarray:
    hi = min(hi, RATE * 0.45)
    lo = max(20.0, min(lo, hi * 0.9))
    sos = butter(order, [lo, hi], btype="band", fs=RATE, output="sos")
    return sosfilt(sos, sig).astype(np.float32)


def lp(sig: np.ndarray, cutoff: float, order: int = 2) -> np.ndarray:
    cutoff = max(40.0, min(cutoff, RATE * 0.45))
    sos = butter(order, cutoff, btype="low", fs=RATE, output="sos")
    return sosfilt(sos, sig).astype(np.float32)


def hp(sig: np.ndarray, cutoff: float, order: int = 2) -> np.ndarray:
    cutoff = max(25.0, min(cutoff, RATE * 0.45))
    sos = butter(order, cutoff, btype="high", fs=RATE, output="sos")
    return sosfilt(sos, sig).astype(np.float32)


def noise(seconds: float, rng: np.random.Generator) -> np.ndarray:
    return rng.standard_normal(max(1, round(seconds * RATE))).astype(np.float32)


def phase_of(freq_arr: np.ndarray) -> np.ndarray:
    return np.cumsum(2.0 * np.pi * freq_arr / RATE, dtype=np.float64).astype(np.float32)


def pan_mono(mono: np.ndarray, pan: float = 0.0) -> np.ndarray:
    """Equal-power pan: -1 left, 0 center, +1 right."""
    p = max(-1.0, min(1.0, pan))
    ang = (p + 1.0) * (np.pi / 4.0)
    return np.column_stack([mono * math.cos(ang), mono * math.sin(ang)]).astype(np.float32)


def mix_layers(*layers: np.ndarray) -> np.ndarray:
    max_len = max(len(x) for x in layers)
    out = np.zeros((max_len, 2), dtype=np.float32)
    for x in layers:
        s = x if x.ndim == 2 else pan_mono(x, 0.0)
        out[: len(s)] += s
    return out


def env_ad(t: np.ndarray, attack: float, decay_rate: float) -> np.ndarray:
    att = np.clip(t / max(1e-5, attack), 0.0, 1.0)
    return (att * np.exp(-np.maximum(0.0, t - attack) * decay_rate)).astype(np.float32)


def fade_edges(stereo: np.ndarray, fade_in_s: float = 0.002, fade_out_s: float = 0.015) -> np.ndarray:
    out = stereo.copy()
    fi = min(len(out) // 3, round(fade_in_s * RATE))
    fo = min(len(out) // 2, round(fade_out_s * RATE))
    if fi > 1:
        ramp = np.linspace(0.0, 1.0, fi, dtype=np.float32)[:, None]
        out[:fi] *= ramp
    if fo > 1:
        ramp = np.linspace(1.0, 0.0, fo, dtype=np.float32)[:, None]
        out[-fo:] *= ramp
    return out


def apply_reverb(stereo: np.ndarray, wet: float = 0.18, decay_s: float = 0.45, lp_hz: float = 5200.0, seed: int = 101) -> np.ndarray:
    if wet <= 0.0:
        return stereo
    rng = np.random.default_rng(seed)
    ir_len = max(256, round(decay_s * 1.45 * RATE))
    t = np.arange(ir_len, dtype=np.float32) / RATE
    decay = np.exp(-t / max(0.04, decay_s * 0.34))
    ir_l = lp(rng.standard_normal(ir_len).astype(np.float32) * decay, lp_hz)
    ir_r = lp(rng.standard_normal(ir_len).astype(np.float32) * decay, lp_hz)
    # Crisp early reflections
    for delay_ms, amp in [(7.5, 0.42), (13.2, 0.34), (19.8, 0.28), (29.1, 0.20)]:
        idx = min(ir_len - 1, round(delay_ms * 0.001 * RATE))
        ir_l[idx] += amp
        ir_r[min(ir_len - 1, idx + 19)] += amp * 0.9
    ir_l /= max(1e-5, float(np.sqrt(np.sum(ir_l * ir_l))))
    ir_r /= max(1e-5, float(np.sqrt(np.sum(ir_r * ir_r))))
    tail_pad = np.zeros((min(ir_len, round(decay_s * RATE)), 2), dtype=np.float32)
    padded = np.vstack([stereo, tail_pad])
    wl = fftconvolve(padded[:, 0], ir_l, mode="full")[: len(padded)]
    wr = fftconvolve(padded[:, 1], ir_r, mode="full")[: len(padded)]
    return (padded * (1.0 - wet * 0.35) + np.column_stack([wl, wr]) * wet).astype(np.float32)


def make_seamless_loop(stereo: np.ndarray, crossfade_s: float = 0.28) -> np.ndarray:
    """Wrap the tail across the head with equal-power crossfade for click-free loops."""
    xf = min(len(stereo) // 4, round(crossfade_s * RATE))
    body_len = len(stereo) - xf
    out = stereo[:body_len].copy()
    ang = np.linspace(0.0, np.pi / 2.0, xf, dtype=np.float32)[:, None]
    out[:xf] = out[:xf] * np.sin(ang) + stereo[body_len:] * np.cos(ang)
    return out


def soft_limit_normalize(stereo: np.ndarray, target_peak_db: float = -1.5, drive: float = 1.0) -> np.ndarray:
    x = np.nan_to_num(stereo, nan=0.0, posinf=0.0, neginf=0.0).astype(np.float32)
    if drive != 1.0:
        x = np.tanh(x * drive) / math.tanh(drive)
    peak = float(np.max(np.abs(x)))
    if peak < 1e-6:
        raise ValueError("Rendered audio is silent")
    target = 10.0 ** (target_peak_db / 20.0)
    return np.clip(x * (target / peak), -0.99, 0.99).astype(np.float32)


def write_ogg(path: Path, stereo: np.ndarray, quality: int = 5) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    pcm = np.round(np.clip(stereo, -1.0, 1.0) * 32767.0).astype(np.int16)
    with tempfile.TemporaryDirectory() as tmp:
        wav_path = Path(tmp) / "out.wav"
        with wave.open(str(wav_path), "wb") as wf:
            wf.setnchannels(2)
            wf.setsampwidth(2)
            wf.setframerate(RATE)
            wf.writeframes(pcm.tobytes())
        subprocess.run(
            [
                "ffmpeg", "-y", "-v", "error",
                "-i", str(wav_path),
                "-ar", str(RATE), "-ac", "2",
                "-c:a", "libvorbis", "-q:a", str(quality),
                str(path),
            ],
            check=True,
        )


def sweep_band_noise(n: np.ndarray, f_start: float, f_end: float, width_oct: float = 1.0, slices: int = 10) -> np.ndarray:
    """Smoothly swept bandpass noise via overlapping cosine windows."""
    total = len(n)
    out = np.zeros(total, dtype=np.float32)
    win = max(128, total // slices)
    for i in range(slices):
        a = max(0, i * win - win // 2)
        b = min(total, (i + 1) * win + win // 2)
        frac = (i + 0.5) / slices
        fc = f_start * ((f_end / max(20.0, f_start)) ** frac)
        lo = max(25.0, fc / (2.0 ** (width_oct * 0.5)))
        hi = min(RATE * 0.44, fc * (2.0 ** (width_oct * 0.5)))
        chunk = bp(n[a:b], lo, hi, order=2)
        w = np.hanning(b - a).astype(np.float32)
        out[a:b] += chunk * w
    return out


# ---------------------------------------------------------------------------
# 36 Touhou Project-style SFX recipes
# ---------------------------------------------------------------------------
def build_all() -> dict[str, tuple[np.ndarray, bool]]:
    rng = np.random.default_rng(20261221)
    sfx: dict[str, tuple[np.ndarray, bool]] = {}

    # 1. shoot — Marisa star-shot (se_plst00): crisp, light, ear-friendly at 7.5 Hz
    t = t_axis(0.088)
    f = 1580.0 * np.exp(-t * 28.0) + 420.0
    ph = phase_of(f)
    fm = np.sin(ph + 1.9 * np.exp(-t * 55.0) * np.sin(2.51 * ph))
    spark = np.sin(ph * 1.99) * np.exp(-t * 52.0) * 0.34
    click = hp(noise(0.088, rng), 2600.0) * np.exp(-t * 170.0) * 0.24
    mono = (fm * 0.62 + spark + click) * env_ad(t, 0.0022, 34.0)
    sfx["shoot"] = (soft_limit_normalize(fade_edges(pan_mono(mono, 0.0), 0.001, 0.012), -3.5, 1.15), False)

    # 2. hit — Enemy damage (se_damage00): snappy arcade thud + crisp tick
    t = t_axis(0.082)
    f = 340.0 * np.exp(-t * 40.0) + 92.0
    body = np.sin(phase_of(f)) * env_ad(t, 0.0015, 36.0)
    crunch = bp(noise(0.082, rng), 900.0, 4200.0) * env_ad(t, 0.001, 68.0) * 0.48
    tick = np.sin(2.0 * np.pi * 2180.0 * t) * env_ad(t, 0.001, 95.0) * 0.16
    sfx["hit"] = (soft_limit_normalize(fade_edges(pan_mono(body * 0.72 + crunch + tick, 0.0), 0.001, 0.01), -2.5, 1.25), False)

    # 3. hit_low — Boss <28% HP urgent metallic hit (se_damage01)
    t = t_axis(0.095)
    f = 520.0 * np.exp(-t * 34.0) + 165.0
    ph = phase_of(f)
    metal = (np.sin(ph) + 0.55 * np.sin(ph * 2.41) + 0.30 * np.sin(ph * 3.83)) * env_ad(t, 0.0012, 30.0)
    ping = np.sin(2.0 * np.pi * 2840.0 * t) * env_ad(t, 0.001, 52.0) * 0.32
    grit = hp(noise(0.095, rng), 2400.0) * env_ad(t, 0.001, 70.0) * 0.42
    sfx["hit_low"] = (soft_limit_normalize(fade_edges(pan_mono(metal * 0.45 + ping + grit, 0.0), 0.001, 0.012), -2.0, 1.35), False)

    # 4. graze — Razor electrostatic spark (se_graze)
    t = t_axis(0.068)
    sizzle = bp(noise(0.068, rng), 4200.0, 11500.0) * env_ad(t, 0.001, 66.0)
    zf = 2400.0 + 3800.0 * (1.0 - np.exp(-t * 58.0))
    zing = np.sin(phase_of(zf)) * env_ad(t, 0.001, 72.0) * 0.34
    crack = hp(noise(0.068, rng), 7500.0) * np.exp(-t * 140.0) * 0.42
    sfx["graze"] = (soft_limit_normalize(fade_edges(pan_mono(sizzle * 0.72 + zing + crack, 0.08), 0.001, 0.01), -3.0, 1.2), False)

    # 5. pickup — Sampled Glockenspiel/Celesta bright fifth (se_item00)
    ev = note_events(0, [(0.0, 84, 0.09, 108), (0.042, 91, 0.16, 116)]) + note_events(1, [(0.042, 96, 0.14, 72)])
    gm = render_midi_stereo(ev, 0.25, {0: 9, 1: 8}, reverb_level=45, gain=0.95)
    t = t_axis(0.25)
    shimmer = np.sin(2.0 * np.pi * 3136.0 * t) * env_ad(t, 0.045, 22.0) * 0.06
    sfx["pickup"] = (soft_limit_normalize(fade_edges(mix_layers(gm, pan_mono(shimmer, 0.15)), 0.001, 0.03), -2.5), False)

    # 6. pichuun — Iconic Touhou miss/death (se_pldead00 ぴちゅーん!)
    t = t_axis(0.80)
    # Initial glass snap + sub thump
    sub = np.sin(phase_of(135.0 * np.exp(-t * 8.5) + 38.0)) * env_ad(t, 0.002, 5.2) * 0.65
    crack = bp(noise(0.80, rng), 1400.0, 8500.0) * env_ad(t, 0.001, 24.0) * 0.58
    # Signature falling resonant whine with slight vibrato & FM bite
    wf = 1520.0 * np.exp(-t * 4.4) + 108.0 + 26.0 * np.sin(2.0 * np.pi * 24.0 * t) * np.clip(t * 6.0, 0.0, 1.0)
    wph = phase_of(wf)
    whine = (
        np.tanh(2.1 * np.sin(wph)) * 0.52
        + np.sin(wph + 2.4 * np.exp(-t * 3.8) * np.sin(2.0 * wph)) * 0.34
    ) * env_ad(t, 0.003, 3.6)
    # High crystal scatter ring
    ev_p = note_events(0, [(0.0, 88, 0.18, 92), (0.04, 83, 0.22, 74), (0.09, 76, 0.30, 62)])
    shatter_bell = render_midi_stereo(ev_p, 0.80, {0: 14}, reverb_level=62, gain=0.45)
    sweep = sweep_band_noise(noise(0.80, rng), 5800.0, 420.0, 1.2, 12) * env_ad(t, 0.008, 4.1) * 0.38
    layer = mix_layers(pan_mono(sub + crack + whine * 0.78 + sweep, 0.0), shatter_bell * 0.35)
    sfx["pichuun"] = (soft_limit_normalize(fade_edges(apply_reverb(layer, 0.22, 0.55, 5800.0, 11), 0.001, 0.06), -1.0, 1.25), False)

    # 7. spell_declare — Spell Card Declaration (se_cat00): reverse suction + brass/gong/bell chord burst
    t = t_axis(0.76)
    suck_t = np.clip(t / 0.13, 0.0, 1.0)
    suck = sweep_band_noise(noise(0.76, rng), 350.0, 7200.0, 1.3, 12) * (suck_t ** 2.4) * (t < 0.14) * 0.52
    burst = sweep_band_noise(noise(0.76, rng), 6500.0, 720.0, 1.5, 14) * np.exp(-np.maximum(0.0, t - 0.11) * 5.2) * (t >= 0.10) * 0.58
    ev_sd = (
        note_events(0, [(0.11, 74, 0.55, 118), (0.11, 81, 0.55, 112), (0.11, 86, 0.55, 120)])
        + note_events(1, [(0.11, 62, 0.45, 115), (0.11, 69, 0.45, 110)])
        + note_events(9, [(0.11, 49, 0.55, 110), (0.11, 36, 0.3, 115)])
        + note_events(2, [(0.0, 74, 0.13, 95)])
    )
    gm_sd = render_midi_stereo(ev_sd, 0.76, {0: 14, 1: 61, 2: 119}, reverb_level=72, gain=0.95)
    boom = np.sin(phase_of(180.0 * np.exp(-np.maximum(0.0, t - 0.11) * 14.0) + 46.0)) * np.exp(-np.maximum(0.0, t - 0.11) * 6.5) * (t >= 0.11) * 0.52
    layer = mix_layers(gm_sd * 0.95, pan_mono(suck + burst + boom, 0.0))
    sfx["spell_declare"] = (soft_limit_normalize(fade_edges(apply_reverb(layer, 0.25, 0.65, 6800.0, 22), 0.002, 0.07), -1.0, 1.15), False)

    # 8. charge — Boss/Spark energy gathering (se_ch00 / se_power0)
    dur = 1.45
    t = t_axis(dur)
    prog = t / dur
    env = (prog ** 1.45) * (1.0 - np.clip((t - (dur - 0.06)) / 0.06, 0.0, 1.0))
    swirl = sweep_band_noise(noise(dur, rng), 240.0, 4800.0, 1.1, 16) * env * 0.48
    rise_f = 160.0 * (2.0 ** (prog * 3.1))
    trem = 0.76 + 0.24 * np.sin(2.0 * np.pi * (5.0 + 18.0 * prog) * t)
    ph = phase_of(rise_f)
    hum = (np.sin(ph) * 0.52 + np.sin(ph * 1.50) * 0.34 + np.sin(ph * 2.01) * 0.22) * env * trem
    ev_ch = (
        note_events(0, [(0.05, 57, 1.25, 95), (0.05, 64, 1.25, 95), (0.25, 69, 1.05, 108)])
        + note_events(1, [(0.18 + i * 0.11, 76 + (i % 5) * 2 + (i // 5) * 5, 0.18, 65 + i * 5) for i in range(10)])
    )
    gm_ch = render_midi_stereo(ev_ch, dur, {0: 48, 1: 46}, reverb_level=68, gain=0.72)
    sfx["charge"] = (soft_limit_normalize(fade_edges(apply_reverb(mix_layers(gm_ch, pan_mono(swirl + hum * 0.55)), 0.22, 0.5, 6200.0, 33), 0.015, 0.05), -1.8), False)

    # 9. spark — Iconic Marisa 恋符「极限火花」 (se_nep00 Master Spark!)
    dur = 3.25
    t = t_axis(dur)
    att = np.clip(t / 0.025, 0.0, 1.0)
    tail = np.clip((dur - t) / 0.42, 0.0, 1.0) ** 1.3
    beam_env = att * tail * (0.86 + 0.14 * np.exp(-t * 2.2))
    # Massive sub-bass impact & cannon rumble
    impact = np.sin(phase_of(195.0 * np.exp(-t * 9.5) + 34.0)) * env_ad(t, 0.004, 2.4) * 0.92
    sub_drone = np.sin(phase_of(55.0 + 4.0 * np.sin(2.0 * np.pi * 6.5 * t))) * beam_env * 0.42
    # Multi-band roaring plasma cannon (decorrelated stereo)
    nl = noise(dur, rng)
    nr = noise(dur, rng)
    roar_l = (bp(nl, 110.0, 520.0) * 0.65 + bp(nl, 550.0, 2200.0) * 0.52 + hp(nl, 2800.0) * 0.34) * beam_env
    roar_r = (bp(nr, 110.0, 520.0) * 0.65 + bp(nr, 550.0, 2200.0) * 0.52 + hp(nr, 2800.0) * 0.34) * beam_env
    roar_l *= 0.85 + 0.15 * np.sin(2.0 * np.pi * 17.0 * t)
    roar_r *= 0.85 + 0.15 * np.sin(2.0 * np.pi * 19.3 * t + 0.9)
    # Harmonic rainbow laser core (fifth + octave shimmer)
    lf = 220.0 + 18.0 * np.exp(-t * 4.0) + 5.0 * np.sin(2.0 * np.pi * 11.0 * t)
    lph = phase_of(lf)
    core = (np.tanh(2.4 * np.sin(lph)) * 0.28 + np.sin(lph * 1.498) * 0.22 + np.sin(lph * 2.005) * 0.18 + np.sin(lph * 3.008) * 0.10) * beam_env
    # Sparkling star cascade via FluidSynth Glockenspiel + Harp + Taiko/Crash detonation
    ev_sp = note_events(9, [(0.0, 49, 2.2, 127), (0.0, 57, 2.0, 120), (0.0, 36, 0.5, 127)])
    ev_sp += note_events(0, [(0.0, 45, 2.6, 120), (0.0, 52, 2.6, 114), (0.0, 57, 2.6, 110)])
    star_notes = [76, 81, 83, 85, 88, 93, 88, 91, 93, 95, 97]
    for i, midi in enumerate(star_notes):
        ev_sp += note_events(1, [(0.04 + i * 0.14, midi, 0.35, max(55, 108 - i * 4))])
    gm_sp = render_midi_stereo(ev_sp, dur, {0: 61, 1: 9}, reverb_level=80, gain=0.72)
    stereo = mix_layers(
        np.column_stack([roar_l, roar_r]) * 0.80,
        pan_mono(impact + sub_drone + core, 0.0),
        gm_sp * 0.62,
    )
    sfx["spark"] = (soft_limit_normalize(fade_edges(apply_reverb(stereo, 0.24, 0.72, 6500.0, 44), 0.002, 0.12), -0.8, 1.35), False)

    # 10. laser — Seamless arcane beam loop (se_lazer00)
    dur = 2.68  # trimmed by 0.28 crossfade => 2.40s exact loop
    t = t_axis(dur)
    # Periodic LFO frequencies so waveform wraps nicely
    lfo = 0.82 + 0.18 * np.sin(2.0 * np.pi * (8.0 / 2.40) * t)
    lfo2 = 0.84 + 0.16 * np.sin(2.0 * np.pi * (13.0 / 2.40) * t + 0.8)
    f0 = 261.63
    ph = 2.0 * np.pi * f0 * t
    core = (np.sin(ph) * 0.36 + np.sin(ph * 1.50) * 0.26 + np.sin(ph * 2.0) * 0.20 + np.sin(ph * 3.0) * 0.11 + np.sin(ph * 4.0) * 0.07) * lfo
    nl = bp(noise(dur, rng), 900.0, 4600.0) * 0.30 * lfo2
    nr = bp(noise(dur, rng), 900.0, 4600.0) * 0.30 * lfo
    stereo = np.column_stack([core + nl, core + nr])
    sfx["laser"] = (soft_limit_normalize(make_seamless_loop(stereo, 0.28), -3.5, 1.15), True)

    # 11. laser_stop — Clean beam cut
    t = t_axis(0.18)
    f = 920.0 * np.exp(-t * 18.0) + 120.0
    body = np.sin(phase_of(f)) * env_ad(t, 0.002, 22.0) * 0.65
    hiss = bp(noise(0.18, rng), 600.0, 3800.0) * env_ad(t, 0.002, 28.0) * 0.42
    sfx["laser_stop"] = (soft_limit_normalize(fade_edges(pan_mono(body + hiss), 0.001, 0.03), -4.0), False)

    # 12. danmaku — Classic crisp bullet-ring cast (se_tan00)
    t = t_axis(0.13)
    f = 1320.0 * np.exp(-t * 22.0) + 340.0
    ph = phase_of(f)
    blip = (np.sin(ph) * 0.6 + np.sin(ph * 2.0) * 0.28 + 0.12 * np.tanh(3.0 * np.sin(ph))) * env_ad(t, 0.0015, 28.0)
    air = bp(noise(0.13, rng), 2000.0, 7500.0) * env_ad(t, 0.001, 55.0) * 0.24
    sfx["danmaku"] = (soft_limit_normalize(fade_edges(pan_mono(blip + air), 0.001, 0.015), -3.8), False)

    # 13. ice — Frost crystal volley (se_kira00 / se_msl)
    ev_i = note_events(0, [(0.0, 88, 0.16, 108), (0.025, 95, 0.18, 104), (0.05, 99, 0.24, 112)])
    ev_i += note_events(1, [(0.0, 103, 0.26, 90), (0.035, 98, 0.22, 85)])
    gm_i = render_midi_stereo(ev_i, 0.40, {0: 8, 1: 9}, reverb_level=58, gain=0.9)
    t = t_axis(0.40)
    frost = hp(noise(0.40, rng), 4500.0) * env_ad(t, 0.002, 18.0) * 0.28
    sfx["ice"] = (soft_limit_normalize(fade_edges(apply_reverb(mix_layers(gm_i, pan_mono(frost)), 0.18, 0.35, 8000.0, 55), 0.001, 0.04), -2.5), False)

    # 14. shatter — Crisp glass/ice shard burst
    t = t_axis(0.38)
    snap = hp(noise(0.38, rng), 2200.0) * env_ad(t, 0.001, 38.0) * 0.65
    shards = np.zeros_like(t)
    for k in range(8):
        dt = 0.008 * k + float(rng.uniform(0.0, 0.02))
        mask = t >= dt
        tt = np.maximum(0.0, t - dt)
        hz = float(rng.uniform(2200.0, 6800.0))
        shards += np.sin(2.0 * np.pi * hz * tt) * np.exp(-tt * float(rng.uniform(32.0, 68.0))) * mask * 0.18
    sfx["shatter"] = (soft_limit_normalize(fade_edges(apply_reverb(pan_mono(snap + shards), 0.16, 0.32, 8500.0, 66), 0.001, 0.04), -2.8), False)

    # 15. moon — Nocturnal dark crescent orb (Rumia)
    ev_m = note_events(0, [(0.0, 62, 0.32, 102), (0.04, 65, 0.30, 96), (0.08, 72, 0.34, 92), (0.12, 76, 0.34, 88)])
    gm_m = render_midi_stereo(ev_m, 0.48, {0: 46}, reverb_level=72, gain=0.88)
    t = t_axis(0.48)
    whoosh = sweep_band_noise(noise(0.48, rng), 320.0, 1450.0, 1.1, 10) * env_ad(t, 0.04, 5.5) * 0.48
    sfx["moon"] = (soft_limit_normalize(fade_edges(apply_reverb(mix_layers(gm_m, pan_mono(whoosh)), 0.28, 0.52, 4800.0, 77), 0.002, 0.05), -2.2), False)

    # 16. wind — Tengu blade air slice (se_slash)
    t = t_axis(0.42)
    slice_w = sweep_band_noise(noise(0.42, rng), 6200.0, 880.0, 1.05, 12) * env_ad(t, 0.004, 9.2) * 0.85
    whip = np.sin(phase_of(2100.0 * np.exp(-t * 16.0) + 320.0)) * env_ad(t, 0.002, 22.0) * 0.32
    ev_w = note_events(0, [(0.0, 81, 0.16, 86), (0.04, 86, 0.20, 78)])
    gm_w = render_midi_stereo(ev_w, 0.42, {0: 77}, reverb_level=55, gain=0.58)
    sfx["wind"] = (soft_limit_normalize(fade_edges(apply_reverb(mix_layers(pan_mono(slice_w + whip), gm_w), 0.18, 0.36, 7000.0, 88), 0.001, 0.05), -2.0), False)

    # 17. rainbow — Hong Meiling 华彩乱战 (14-step pentatonic Harp+Glockenspiel+Qi punch)
    dur = 1.22
    step = 0.072
    penta = [74, 78, 81, 83, 86, 90, 93, 95, 93, 90, 86, 83, 81, 78]
    ev_r = []
    for i, midi in enumerate(penta):
        ev_r += note_events(0, [(i * step, midi, 0.24, 102 + (i % 3) * 8)])
        ev_r += note_events(1, [(i * step + 0.012, midi - 12, 0.22, 78)])
    ev_r += note_events(9, [(0.0, 45, 0.2, 92), (0.50, 47, 0.2, 96), (0.98, 55, 0.2, 100)])
    gm_r = render_midi_stereo(ev_r, dur, {0: 9, 1: 46}, reverb_level=62, gain=0.92)
    t = t_axis(dur)
    qi = sweep_band_noise(noise(dur, rng), 900.0, 3800.0, 1.3, 14) * np.sin(np.pi * np.clip(t / dur, 0.0, 1.0)) * 0.22
    sfx["rainbow"] = (soft_limit_normalize(fade_edges(apply_reverb(mix_layers(gm_r, pan_mono(qi)), 0.20, 0.45, 7600.0, 99), 0.002, 0.06), -2.0), False)

    # 18. book — Patchouli grimoire cast (parchment flip + Harpsichord/Celesta arpeggio)
    ev_b = note_events(0, [(0.03 + i * 0.045, m, 0.22, 102) for i, m in enumerate([69, 74, 78, 81, 86])])
    ev_b += note_events(1, [(0.08, 86, 0.28, 85), (0.14, 93, 0.28, 82)])
    gm_b = render_midi_stereo(ev_b, 0.46, {0: 6, 1: 8}, reverb_level=58, gain=0.90)
    t = t_axis(0.46)
    page = bp(noise(0.46, rng), 1200.0, 6500.0) * env_ad(t, 0.008, 36.0) * 0.52
    sfx["book"] = (soft_limit_normalize(fade_edges(apply_reverb(mix_layers(gm_b, pan_mono(page)), 0.20, 0.40, 6800.0, 111), 0.002, 0.05), -2.2), False)

    # 19. book_cycle — Crisp parchment flip + soft bell tick
    t = t_axis(0.16)
    page = bp(noise(0.16, rng), 1400.0, 6800.0) * env_ad(t, 0.006, 44.0) * 0.70
    ev_bc = note_events(0, [(0.02, 86, 0.10, 72)])
    gm_bc = render_midi_stereo(ev_bc, 0.16, {0: 8}, reverb_level=30, gain=0.62)
    sfx["book_cycle"] = (soft_limit_normalize(fade_edges(mix_layers(gm_bc, pan_mono(page)), 0.001, 0.02), -3.5), False)

    # 20. potion — Glass cork-pop + throw whoosh + alchemy shimmer
    t = t_axis(0.40)
    pop = np.sin(phase_of(320.0 + 480.0 * np.exp(-t * 36.0))) * env_ad(t, 0.002, 42.0) * 0.58
    whoosh = sweep_band_noise(noise(0.40, rng), 600.0, 2600.0, 1.0, 8) * env_ad(t, 0.03, 10.0) * 0.45
    ev_po = note_events(0, [(0.08, 84, 0.15, 84), (0.13, 88, 0.16, 88), (0.18, 91, 0.20, 92)])
    gm_po = render_midi_stereo(ev_po, 0.40, {0: 9}, reverb_level=50, gain=0.72)
    sfx["potion"] = (soft_limit_normalize(fade_edges(mix_layers(pan_mono(pop + whoosh), gm_po), 0.001, 0.04), -2.4), False)

    # 21. heal — Extend / Recovery fanfare (se_extend)
    ev_h = (
        note_events(0, [(0.0, 74, 0.14, 100), (0.07, 78, 0.14, 106), (0.14, 81, 0.16, 112), (0.21, 86, 0.32, 120)])
        + note_events(1, [(0.0, 62, 0.45, 92), (0.07, 66, 0.40, 88), (0.14, 69, 0.38, 94), (0.21, 74, 0.40, 100)])
    )
    gm_h = render_midi_stereo(ev_h, 0.65, {0: 9, 1: 46}, reverb_level=66, gain=0.95)
    sfx["heal"] = (soft_limit_normalize(fade_edges(apply_reverb(gm_h, 0.24, 0.50, 7800.0, 122), 0.002, 0.06), -2.0), False)

    # 22. break — Spell card break / card get (se_enep02 / se_cardget)
    t = t_axis(0.86)
    boom = np.sin(phase_of(165.0 * np.exp(-t * 10.0) + 42.0)) * env_ad(t, 0.002, 5.2) * 0.72
    glass = hp(noise(0.86, rng), 2600.0) * env_ad(t, 0.002, 15.0) * 0.52
    ev_br = (
        note_events(9, [(0.0, 49, 0.7, 112), (0.0, 36, 0.35, 118)])
        + note_events(0, [(0.0, 50, 0.5, 115)])
        + note_events(1, [(0.02 + i * 0.048, m, 0.28, 106) for i, m in enumerate([74, 78, 81, 86, 90, 93])])
    )
    gm_br = render_midi_stereo(ev_br, 0.86, {0: 116, 1: 9}, reverb_level=72, gain=0.92)
    sfx["break"] = (soft_limit_normalize(fade_edges(apply_reverb(mix_layers(gm_br, pan_mono(boom + glass)), 0.25, 0.62, 7400.0, 133), 0.001, 0.07), -1.2), False)

    # 23. retreat — Snappy fairy defeat pop (se_enep00)
    t = t_axis(0.32)
    pop = np.sin(phase_of(760.0 * np.exp(-t * 14.0) + 120.0)) * env_ad(t, 0.002, 13.0) * 0.68
    puff = bp(noise(0.32, rng), 650.0, 3800.0) * env_ad(t, 0.002, 16.0) * 0.48
    ev_re = note_events(0, [(0.0, 81, 0.14, 92), (0.05, 86, 0.18, 78)])
    gm_re = render_midi_stereo(ev_re, 0.32, {0: 8}, reverb_level=48, gain=0.68)
    sfx["retreat"] = (soft_limit_normalize(fade_edges(mix_layers(pan_mono(pop + puff), gm_re), 0.001, 0.04), -2.2), False)

    # 24. defeat — Epic Boss double detonation (se_enep01)
    dur = 1.48
    t = t_axis(dur)
    b1 = np.sin(phase_of(155.0 * np.exp(-t * 6.5) + 34.0)) * env_ad(t, 0.004, 2.8) * 0.85
    b2 = np.sin(phase_of(205.0 * np.exp(-np.maximum(0.0, t - 0.16) * 7.2) + 38.0)) * env_ad(np.maximum(0.0, t - 0.16), 0.004, 2.5) * (t >= 0.16) * 0.72
    roar = sweep_band_noise(noise(dur, rng), 4200.0, 260.0, 1.5, 16) * env_ad(t, 0.005, 2.9) * 0.68
    ev_df = (
        note_events(9, [(0.0, 49, 1.2, 127), (0.16, 57, 1.2, 122), (0.0, 36, 0.5, 127)])
        + note_events(0, [(0.0, 50, 0.7, 122), (0.16, 57, 0.9, 118)])
        + note_events(1, [(0.08 + i * 0.075, m, 0.45, 102) for i, m in enumerate([74, 81, 86, 90, 93, 98])])
    )
    gm_df = render_midi_stereo(ev_df, dur, {0: 47, 1: 14}, reverb_level=82, gain=0.92)
    sfx["defeat"] = (soft_limit_normalize(fade_edges(apply_reverb(mix_layers(gm_df, pan_mono(b1 + b2 + roar)), 0.28, 0.78, 6500.0, 144), 0.002, 0.12), -0.8, 1.2), False)

    # 25. shrine_activate — Sacred circle awakening (Tubular Bell + Koto/Harp glissando)
    dur = 1.18
    koto_notes = [62, 64, 67, 69, 74, 76, 79, 81, 86]
    ev_sa = (
        note_events(0, [(0.0, 62, 0.95, 116), (0.0, 74, 0.95, 104)])
        + note_events(1, [(0.05 + i * 0.068, m, 0.42, 92 + i * 3) for i, m in enumerate(koto_notes)])
        + note_events(2, [(0.24, 86, 0.70, 96), (0.34, 93, 0.65, 90)])
    )
    gm_sa = render_midi_stereo(ev_sa, dur, {0: 14, 1: 107, 2: 9}, reverb_level=78, gain=0.95)
    sfx["shrine_activate"] = (soft_limit_normalize(fade_edges(apply_reverb(gm_sa, 0.28, 0.72, 7400.0, 155), 0.002, 0.10), -1.8), False)

    # 26. shrine_warp — Spatial fold teleport (se_warpl)
    dur = 0.72
    t = t_axis(dur)
    whoosh = sweep_band_noise(noise(dur, rng), 280.0, 4600.0, 1.0, 14) * np.sin(np.pi * np.clip(t / dur, 0.0, 1.0)) * 0.62
    swirl = np.sin(phase_of(440.0 + 780.0 * np.sin(np.pi * t / dur))) * env_ad(t, 0.05, 3.8) * 0.24
    ev_sw = note_events(0, [(0.04, 74, 0.35, 90), (0.10, 81, 0.38, 96), (0.16, 86, 0.42, 102)])
    gm_sw = render_midi_stereo(ev_sw, dur, {0: 8}, reverb_level=74, gain=0.78)
    sfx["shrine_warp"] = (soft_limit_normalize(fade_edges(apply_reverb(mix_layers(gm_sw, pan_mono(whoosh + swirl)), 0.26, 0.55, 7000.0, 166), 0.002, 0.08), -2.0), False)

    # 27. bell — Shinto suzu brass shake + temple bell resonance
    dur = 1.50
    ev_bl = (
        note_events(0, [(0.0, 62, 1.25, 112), (0.0, 74, 1.20, 96)])
        + note_events(1, [(0.02 + i * 0.085, 86 + (i % 2) * 7, 0.14, 104 - i * 14) for i in range(5)])
    )
    gm_bl = render_midi_stereo(ev_bl, dur, {0: 14, 1: 9}, reverb_level=80, gain=0.92)
    t = t_axis(dur)
    shake = bp(noise(dur, rng), 5200.0, 12500.0) * (
        env_ad(t, 0.004, 24.0)
        + 0.7 * env_ad(np.maximum(0.0, t - 0.11), 0.004, 24.0) * (t >= 0.11)
        + 0.45 * env_ad(np.maximum(0.0, t - 0.22), 0.004, 22.0) * (t >= 0.22)
    ) * 0.24
    sfx["bell"] = (soft_limit_normalize(fade_edges(apply_reverb(mix_layers(gm_bl, pan_mono(shake)), 0.28, 0.75, 7800.0, 177), 0.002, 0.12), -1.8), False)

    # 28. coin — 5-yen saisen coin toss + wooden box clatter + lucky sparkle
    dur = 0.50
    t = t_axis(dur)
    wood = bp(noise(dur, rng), 260.0, 1100.0) * env_ad(t, 0.002, 46.0) * 0.55
    clink = (
        np.sin(2.0 * np.pi * 3920.0 * t) * 0.34
        + np.sin(2.0 * np.pi * 5840.0 * t) * 0.24
        + np.sin(2.0 * np.pi * 8110.0 * t) * 0.14
    ) * env_ad(t, 0.001, 20.0)
    ev_c = note_events(0, [(0.08, 91, 0.18, 96), (0.14, 98, 0.24, 102)])
    gm_c = render_midi_stereo(ev_c, dur, {0: 9}, reverb_level=50, gain=0.72)
    sfx["coin"] = (soft_limit_normalize(fade_edges(mix_layers(pan_mono(wood + clink), gm_c), 0.001, 0.05), -2.4), False)

    # 29. shutter — Tengu SLR camera shutter (th095)
    t = t_axis(0.24)
    c1 = hp(noise(0.24, rng), 1800.0) * env_ad(t, 0.001, 145.0) * 0.85
    t2 = np.maximum(0.0, t - 0.038)
    c2 = bp(noise(0.24, rng), 1100.0, 5600.0) * env_ad(t2, 0.001, 115.0) * (t >= 0.038) * 0.95
    thump = np.sin(phase_of(210.0 * np.exp(-t * 48.0) + 65.0)) * env_ad(t, 0.001, 65.0) * 0.52
    flash = np.sin(2.0 * np.pi * (4200.0 + 1800.0 * t) * t) * env_ad(np.maximum(0.0, t - 0.055), 0.005, 16.0) * (t >= 0.055) * 0.06
    sfx["shutter"] = (soft_limit_normalize(fade_edges(pan_mono(c1 + c2 + thump + flash), 0.0005, 0.025), -2.0, 1.2), False)

    # 30. water — Lake plunge plop + layered splash + rising bubbles
    dur = 0.48
    t = t_axis(dur)
    plop = np.sin(phase_of(180.0 + 360.0 * (1.0 - np.exp(-t * 28.0)))) * env_ad(t, 0.003, 18.0) * 0.62
    splash = bp(noise(dur, rng), 450.0, 4800.0) * env_ad(t, 0.006, 9.5) * 0.72
    bubbles = np.zeros_like(t)
    for k in range(5):
        dt = 0.08 + k * 0.055
        tt = np.maximum(0.0, t - dt)
        bf = float(rng.uniform(360.0, 740.0)) * (1.0 + 1.15 * (1.0 - np.exp(-tt * 22.0)))
        bubbles += np.sin(phase_of(bf)) * env_ad(tt, 0.003, 28.0) * (t >= dt) * 0.24
    sfx["water"] = (soft_limit_normalize(fade_edges(apply_reverb(pan_mono(plop + splash + bubbles), 0.16, 0.34, 5200.0, 188), 0.002, 0.05), -2.4), False)

    # 31. broom_mount — Magical star-wand flourish + brisk takeoff whoosh
    dur = 0.48
    t = t_axis(dur)
    whoosh = sweep_band_noise(noise(dur, rng), 380.0, 3200.0, 1.0, 10) * env_ad(t, 0.03, 7.2) * 0.62
    ev_bm = note_events(0, [(0.0, 74, 0.14, 88), (0.045, 81, 0.16, 92), (0.09, 86, 0.22, 96), (0.14, 90, 0.24, 90)])
    gm_bm = render_midi_stereo(ev_bm, dur, {0: 46}, reverb_level=56, gain=0.82)
    sfx["broom_mount"] = (soft_limit_normalize(fade_edges(apply_reverb(mix_layers(gm_bm, pan_mono(whoosh)), 0.18, 0.38, 6800.0, 199), 0.002, 0.05), -2.4), False)

    # 32. ui_ok — Crisp warm wooden-bell confirm (se_ok00)
    ev_ok = note_events(0, [(0.0, 79, 0.08, 96), (0.035, 86, 0.10, 104)])
    gm_ok = render_midi_stereo(ev_ok, 0.16, {0: 9}, reverb_level=28, gain=0.85)
    t = t_axis(0.16)
    wood = np.sin(phase_of(1180.0 * np.exp(-t * 25.0) + 640.0)) * env_ad(t, 0.001, 48.0) * 0.26
    sfx["ui_ok"] = (soft_limit_normalize(fade_edges(mix_layers(gm_ok, pan_mono(wood)), 0.001, 0.02), -3.5), False)

    # 33. ui_select — Soft lacquer cursor tick (se_select00)
    ev_sel = note_events(0, [(0.0, 91, 0.05, 82)])
    gm_sel = render_midi_stereo(ev_sel, 0.09, {0: 115}, reverb_level=16, gain=0.82)
    sfx["ui_select"] = (soft_limit_normalize(fade_edges(gm_sel, 0.001, 0.015), -4.5), False)

    # 34. ui_cancel — Gentle descending two-note cancel (se_cancel00)
    ev_ca = note_events(0, [(0.0, 76, 0.06, 86), (0.045, 71, 0.09, 78)])
    gm_ca = render_midi_stereo(ev_ca, 0.16, {0: 9}, reverb_level=28, gain=0.80)
    sfx["ui_cancel"] = (soft_limit_normalize(fade_edges(gm_ca, 0.001, 0.02), -3.8), False)

    # 35. broom_wind — Seamless high-altitude flight wind loop (~3.2s)
    dur = 3.55  # 0.35s crossfade => 3.20s loop
    t = t_axis(dur)
    gust_l = 0.68 + 0.32 * np.sin(2.0 * np.pi * (1.0 / 3.20) * t)
    gust_r = 0.68 + 0.32 * np.sin(2.0 * np.pi * (1.0 / 3.20) * t + 1.1)
    wl = bp(noise(dur, rng), 240.0, 1450.0) * gust_l + hp(noise(dur, rng), 1800.0) * 0.14 * gust_r
    wr = bp(noise(dur, rng), 240.0, 1450.0) * gust_r + hp(noise(dur, rng), 1800.0) * 0.14 * gust_l
    sfx["broom_wind"] = (soft_limit_normalize(make_seamless_loop(np.column_stack([wl, wr]), 0.35), -4.5), True)

    # 36. underwater — Seamless muffled underwater current + sparse bubbles (~3.6s)
    dur = 4.00  # 0.40s crossfade => 3.60s loop
    t = t_axis(dur)
    sw = 0.76 + 0.24 * np.sin(2.0 * np.pi * (2.0 / 3.60) * t)
    ul = lp(noise(dur, rng), 320.0, order=3) * sw
    ur = lp(noise(dur, rng), 320.0, order=3) * (0.76 + 0.24 * np.sin(2.0 * np.pi * (2.0 / 3.60) * t + 0.9))
    for k in range(6):
        dt = 0.35 + k * 0.56
        tt = np.maximum(0.0, t - dt)
        bf = float(rng.uniform(280.0, 560.0)) * (1.0 + 1.1 * (1.0 - np.exp(-tt * 18.0)))
        bub = np.sin(phase_of(bf)) * env_ad(tt, 0.004, 24.0) * (t >= dt) * 0.22
        ul += bub * (0.7 if k % 2 == 0 else 0.4)
        ur += bub * (0.4 if k % 2 == 0 else 0.7)
    sfx["underwater"] = (soft_limit_normalize(make_seamless_loop(np.column_stack([ul, ur]), 0.40), -4.5), True)

    return sfx


def main() -> None:
    print(f"Using SoundFont: {SOUNDFONT}")
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    all_sfx = build_all()
    total_bytes = 0
    for name, (stereo, is_loop) in sorted(all_sfx.items()):
        out_path = OUT_DIR / f"{name}.ogg"
        write_ogg(out_path, stereo, quality=5)
        sz = out_path.stat().st_size
        total_bytes += sz
        peak = float(np.max(np.abs(stereo)))
        rms = float(np.sqrt(np.mean(stereo * stereo)))
        dur = len(stereo) / RATE
        tag = "LOOP" if is_loop else "SHOT"
        print(f"  [{tag}] {name:18s}  {dur:5.2f}s  peak={peak:.2f}  rms={rms:.3f}  {sz/1024:6.1f} KB")
    print(f"Done: {len(all_sfx)} SFX baked into {OUT_DIR} ({total_bytes/1024:.1f} KB total)")


if __name__ == "__main__":
    main()
