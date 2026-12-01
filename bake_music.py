"""Render the original Summer Wind Letters loop for Godot.

Requires NumPy, SciPy and FFmpeg with libvorbis. Each voice is synthesized
from the score below. Rendering into a ring carries release and reverb tails
across the last bar, so the exported stream loops at the natural bar line.
"""

from pathlib import Path
import re
import subprocess
import tempfile
import wave

import numpy as np
from scipy.signal import butter, fftconvolve, sosfilt


RATE = 44_100
BPM = 94
BEAT = 60 / BPM
BARS = 24
SAMPLES = round(4 * BARS * BEAT * RATE)
ROOT = Path(__file__).resolve().parent
OUTPUT = ROOT / "godot" / "audio" / "summer_wind_letters.ogg"

# Pedal notes, voicing and the sustained string notes for each bar.
HARMONY = (
    ("D2", ("A3", "E4", "F#4", "A4"), ("D4", "A4")),
    ("A2", ("C#4", "E4", "B4", "A4"), ("C#4", "E4")),
    ("B2", ("A3", "D4", "F#4", "C#5"), ("D4", "F#4")),
    ("G2", ("B3", "D4", "F#4", "A4"), ("B3", "D4")),
    ("D3", ("A3", "E4", "A4", "F#4"), ("D4", "E4")),
    ("E3", ("G3", "B3", "D4", "F#4"), ("B3", "G4")),
    ("G2", ("B3", "D4", "F#4", "B4"), ("D4", "F#4")),
    ("A2", ("A3", "D4", "E4", "C#4"), ("E4", "A4")),
    ("F#2", ("A3", "C#4", "F#4", "G#4"), ("C#4", "F#4")),
    ("B2", ("F#3", "A3", "D4", "F#4"), ("D4", "A4")),
    ("G2", ("B3", "D4", "A4", "B4"), ("B3", "D4")),
    ("D3", ("F#3", "A3", "D4", "E4"), ("E4", "A4")),
    ("E3", ("G3", "B3", "D4", "F#4"), ("G3", "D4")),
    ("B2", ("A3", "C#4", "D4", "F#4"), ("C#4", "F#4")),
    ("G2", ("B3", "D4", "F#4", "A4"), ("B3", "F#4")),
    ("A2", ("A3", "D4", "E4", "C#4"), ("E4", "A4")),
    ("D2", ("A3", "E4", "F#4", "A4"), ("D4", "F#4")),
    ("A2", ("C#4", "E4", "B4", "A4"), ("E4", "B4")),
    ("B2", ("A3", "D4", "F#4", "A4"), ("D4", "F#4")),
    ("G2", ("A3", "B3", "D4", "F#4"), ("B3", "D4")),
    ("E3", ("G3", "B3", "D4", "F#4"), ("G3", "D4")),
    ("G2", ("A3", "D4", "F#4", "B4"), ("B3", "F#4")),
    ("A2", ("A3", "B3", "C#4", "E4"), ("C#4", "E4")),
    ("A2", ("A3", "D4", "E4", "C#4"), ("E4", "A4")),
)

# Original pentatonic melody. Each event is (beat offset, note, beats held).
MELODY = (
    ((.45, "F#4", .54), (1., "A4", .78), (2.25, "D5", 1.42)),
    ((.25, "E5", 1.04), (1.57, "C#5", .70), (2.65, "B4", .81)),
    ((.18, "A4", 1.08), (1.5, "D5", .38), (2., "F#5", 1.69)),
    ((.1, "E5", .75), (1.12, "D5", 1.24), (3.03, "A4", .65)),
    ((.15, "F#4", .67), (1., "A4", .79), (2.18, "E5", 1.45)),
    ((.15, "D5", 1.45), (2.05, "B4", .74), (3.08, "A4", .58)),
    ((.17, "D5", .75), (1.15, "F#5", 1.09), (2.77, "E5", .82)),
    ((.18, "D5", .71), (1.16, "C#5", 1.52), (3.24, "A4", .51)),
    ((.25, "C#5", 1.30), (1.81, "F#5", .44), (2.48, "A5", 1.06)),
    ((.08, "F#5", 1.12), (1.59, "D5", .60), (2.47, "C#5", 1.05)),
    ((.25, "B4", 1.25), (1.80, "D5", .69), (2.78, "E5", .82)),
    ((.12, "F#5", 2.10), (2.75, "A4", .63)),
    ((.18, "B4", .87), (1.35, "E5", .74), (2.40, "D5", 1.17)),
    ((.08, "F#5", 1.77), (2.15, "C#5", 1.30)),
    ((.18, "B4", .63), (1., "A4", .66), (2.04, "D5", 1.39)),
    ((.08, "E5", 1.68), (2.02, "C#5", .81), (3.14, "A4", .55)),
    ((.15, "F#4", .62), (1.04, "A4", .67), (2.11, "D5", 1.39)),
    ((.18, "E5", .90), (1.58, "F#5", 1.25), (3.18, "C#5", .49)),
    ((.08, "D5", 1.22), (1.65, "A4", .84), (2.9, "F#4", .74)),
    ((.12, "A4", 1.38), (1.84, "B4", .59), (2.76, "D5", .88)),
    ((.1, "E5", 1.32), (1.68, "D5", .83), (2.94, "B4", .63)),
    ((.15, "A4", .63), (1.07, "D5", .77), (2.2, "F#5", 1.44)),
    ((.21, "E5", 1.47), (2.15, "C#5", .62), (3.09, "B4", .54)),
    ((.13, "A4", 1.33), (1.86, "F#4", .71), (2.9, "E4", .58)),
)

NOTE_NUMBER = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
BREATH_FILTER = butter(2, [510, 3500], fs=RATE, btype="band", output="sos")
ROOM_FILTER = butter(2, 3800, fs=RATE, output="sos")


def frequency(note: str) -> float:
    name, accidental, octave = re.fullmatch(r"([A-G])(#?)([0-9])", note).groups()
    number = (int(octave) + 1) * 12 + NOTE_NUMBER[name] + int(bool(accidental))
    return 440.0 * 2 ** ((number - 69) / 12)


def sample_times(seconds: float) -> np.ndarray:
    return np.arange(round(seconds * RATE)) / RATE


def piano(freq: float, hold: float, expression: float, rng: np.random.Generator) -> np.ndarray:
    """Felt hammer strike, slightly inharmonic strings and soft dampers."""
    t = sample_times(hold + 1.18)
    dampers = np.exp(-np.maximum(0., t - hold) / (.20 if freq < 155 else .145))
    strike = 1.0 - np.exp(-t / .006)
    sound = np.zeros_like(t)
    for harmonic in range(1, 10):
        partial = freq * harmonic * np.sqrt(1 + .00024 * harmonic**2)
        if partial >= RATE * .36:
            break
        shape = (.70 + .30 * expression) ** (harmonic - 1)
        strength = (1 if harmonic == 1 else np.sin(harmonic * .47) * .92) * shape / harmonic**1.24
        decay = (1.02 + .38 * min(1., 260. / freq)) / harmonic**.81
        angle = 2 * np.pi * partial * t + rng.uniform(0, .24)
        strings = .75 * np.sin(angle) + .25 * np.sin(angle * (1. + .00086))
        sound += strength * strings * np.exp(-t / decay)
    hammer = sosfilt(BREATH_FILTER, rng.standard_normal(len(t))) * np.exp(-t / .014)
    return (sound + hammer * .019) * strike * dampers


def flute(freq: float, hold: float, expression: float, rng: np.random.Generator) -> np.ndarray:
    """Rounded flute tone with air, a slight onset bend and late vibrato."""
    t = sample_times(hold + .31)
    vibrato = (1. - np.exp(-np.maximum(0., t - .11) / .22)) * (1.8 + expression)
    pitch = freq + vibrato * np.sin(2 * np.pi * (4.7 + rng.uniform(-.2, .2)) * t)
    pitch -= freq * .008 * np.exp(-t / .034)
    phase = 2 * np.pi * np.cumsum(pitch) / RATE
    onset = 1. - np.exp(-t / min(.054, hold * .23))
    release = np.exp(-np.maximum(0., t - hold) / .073)
    air = sosfilt(BREATH_FILTER, rng.standard_normal(len(t)))
    pressure = 1. + .025 * np.sin(2 * np.pi * 3.2 * t)
    pipe = (np.sin(phase) + .154 * np.sin(2 * phase + .39) + .052 * np.sin(3 * phase + .88))
    return (pipe * pressure + air * (.026 + .064 * np.exp(-t / .074))) * onset * release


def strings(freq: float, hold: float, expression: float, rng: np.random.Generator) -> np.ndarray:
    """Two bowed voices detuned by a few cents, using rounded harmonics."""
    t = sample_times(hold + .91)
    attack = 1. - np.exp(-t / .251)
    release = np.exp(-np.maximum(0., t - hold) / .220)
    tone = np.zeros_like(t)
    for offset in (-.0015, .0018):
        angular = 2 * np.pi * freq * (1. + offset) * t
        vibrato = np.sin(2 * np.pi * rng.uniform(4.05, 4.7) * t) * .19
        for n, gain in enumerate((.81, .34, .22, .108, .060), start=1):
            tone += gain * np.sin(n * (angular + vibrato) + rng.uniform(0., np.pi))
    swell = (.93 + .07 * np.sin(2 * np.pi * t / max(hold, .5))) * (.94 + .06 * expression)
    return .5 * tone * attack * release * swell


def play(
    mix: np.ndarray,
    voice,
    note: str,
    beat: float,
    hold: float,
    gain: float,
    pan: float,
    expression: float,
    rng: np.random.Generator,
) -> None:
    mono = voice(frequency(note), hold * BEAT, expression, rng)
    n = (round(beat * BEAT * RATE) + np.arange(len(mono))) % len(mix)
    balance = np.array([np.cos(pan * np.pi * .5), np.sin(pan * np.pi * .5)])
    mix[n] += mono[:, None] * (gain * balance)


def add_room(dry: np.ndarray, rng: np.random.Generator) -> np.ndarray:
    """A short stereo room, convolved periodically to avoid a reverb cut."""
    taps = ((.020, .61), (.037, .28), (.066, .21), (.106, -.14), (.153, .099))
    t = sample_times(1.46)
    mix = dry.copy()
    for channel in range(2):
        for index, (second, reflection_gain) in enumerate(taps):
            later = second + .0048 * (channel == index % 2)
            source = dry[:, (channel + (index % 2)) % 2]
            mix[:, channel] += .20 * reflection_gain * np.roll(source, round(later * RATE))
        color = sosfilt(ROOM_FILTER, rng.standard_normal(len(t)))
        impulse = color * np.exp(-t / .186) * (1 - np.exp(-t / .015))
        impulse /= np.sqrt(np.sum(impulse ** 2))
        tail = fftconvolve(dry[:, channel] * .77 + dry[:, 1 - channel] * .23, impulse)
        mix[:, channel] += tail[:len(dry)] * .19
        mix[:len(tail) - len(dry), channel] += tail[len(dry):] * .19
    return mix


def render() -> np.ndarray:
    rng = np.random.default_rng(81931)
    dry = np.zeros((SAMPLES, 2), dtype=np.float64)
    for bar, (bass, voicing, pad) in enumerate(HARMONY):
        start = bar * 4
        swell = 1. + .075 * np.sin(bar * np.pi / 6)
        play(dry, piano, bass, start, 2.85, .101 * swell, .36, .56, rng)
        # Voicing moves in overlapping broken chords, allowing room for the flute.
        pattern = ((.54, 0), (1.34, 1), (2.13, 2), (2.77, 1), (3.43, 3))
        if bar % 4 == 3:
            pattern = ((.61, 0), (1.31, 1), (1.95, 2), (2.95, 3))
        for event, (offset, index) in enumerate(pattern):
            jitter = rng.uniform(-.026, .027)
            gain = .060 if event in (0, 2) else .045
            play(dry, piano, voicing[index], start + offset + jitter, 1.16,
                 gain * swell, .39 + .082 * index, .48 + .09 * (event == 0), rng)
        if bar >= 2:
            for index, note in enumerate(pad):
                play(dry, strings, note, start + index * .11, 3.80 - index * .23,
                     (.021 - index * .003) * swell, .23 + index * .57, .54, rng)
        lead = piano if bar < 2 or 12 <= bar < 14 or bar == 23 else flute
        for event, (offset, note, hold) in enumerate(MELODY[bar]):
            human = rng.uniform(-.019, .021)
            phrase = (.88 + .12 * min(1., hold)) * (1.09 if hold > 1.0 else 1.)
            gain = (.124 if lead is piano else .079) * phrase * swell
            play(dry, lead, note, start + offset + human, hold, gain,
                 .55 if lead is piano else .62, .52 + .08 * (event == 0), rng)
            if lead is flute and event == 0 and bar in (2, 4, 10, 16, 20):
                play(dry, piano, note, start + offset + .03, hold * .64, .043, .48, .42, rng)
    mix = add_room(dry, rng)
    # Gentle gain staging, with headroom for ambient sounds and interactions.
    mix -= mix.mean(axis=0)
    rms = float(np.sqrt(np.mean(mix**2)))
    scale = min(.117 / rms, .72 / np.max(np.abs(mix)))
    mix *= scale
    return np.rint(mix * 32767).astype("<i2")


def main() -> None:
    music = render()
    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as temporary:
        wav = Path(temporary) / "summer_wind_letters.wav"
        with wave.open(str(wav), "wb") as stream:
            stream.setparams((2, 2, RATE, 0, "NONE", "not compressed"))
            stream.writeframes(music.tobytes())
        subprocess.run(
            ["ffmpeg", "-hide_banner", "-loglevel", "error", "-y", "-i", str(wav),
             "-c:a", "libvorbis", "-q:a", "4", "-metadata", "title=Summer Wind Letters", str(OUTPUT)],
            check=True,
        )
    print(f"{OUTPUT.name}: {len(music) / RATE:.3f} s, {OUTPUT.stat().st_size / 1024:.1f} KiB")


if __name__ == "__main__":
    main()
