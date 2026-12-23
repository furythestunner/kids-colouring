"""NOTE: tap, erase, undo and twinkle in Colouring/Sounds now come from Stable Audio (tools/music-sources.md); running this script overwrites them.

Makes the app's sound effects from scratch (pure synthesis, no samples, no copyright).

Run: uv run --with numpy python -I tools/make_sounds.py
Writes 16-bit mono WAV files into Colouring/Sounds/.
"""
import wave
from pathlib import Path

import numpy as np

RATE = 44100
OUT = Path(__file__).resolve().parent.parent / "Colouring" / "Sounds"
rng = np.random.default_rng(7)


def t(seconds):
    return np.arange(int(RATE * seconds)) / RATE


def env(n, attack=0.005, decay=8.0):
    """Quick attack, exponential decay."""
    x = np.arange(n) / RATE
    a = np.clip(x / attack, 0, 1)
    return a * np.exp(-x * decay)


def marimba(freq, seconds=0.45, decay=9.0):
    x = t(seconds)
    tone = np.sin(2 * np.pi * freq * x) + 0.25 * np.sin(2 * np.pi * freq * 4 * x) * np.exp(-x * 30)
    return tone * env(len(x), decay=decay)


def sweep(f0, f1, seconds, decay=6.0):
    x = t(seconds)
    f = np.geomspace(f0, f1, len(x))
    phase = 2 * np.pi * np.cumsum(f) / RATE
    return np.sin(phase) * env(len(x), attack=0.004, decay=decay)


def noise(seconds, smooth=8, decay=10.0, attack=0.01):
    x = rng.standard_normal(int(RATE * seconds))
    kernel = np.ones(smooth) / smooth
    x = np.convolve(x, kernel, mode="same")
    x = x - np.convolve(x, np.ones(smooth * 6) / (smooth * 6), mode="same")  # take out the rumble
    return x * env(len(x), attack=attack, decay=decay)


def mix(*parts):
    """parts: (start_seconds, samples)"""
    end = max(int(s * RATE) + len(p) for s, p in parts)
    out = np.zeros(end)
    for s, p in parts:
        i = int(s * RATE)
        out[i:i + len(p)] += p
    return out


def save(name, samples, peak=0.55):
    samples = samples / (np.max(np.abs(samples)) or 1) * peak
    fade = min(len(samples), int(0.01 * RATE))
    samples[-fade:] *= np.linspace(1, 0, fade)
    data = (samples * 32767).astype("<i2").tobytes()
    OUT.mkdir(parents=True, exist_ok=True)
    with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(data)
    print(f"{name}.wav  {len(samples) / RATE:.2f} s")


def note(semitones_from_c5):
    return 523.25 * 2 ** (semitones_from_c5 / 12)


# Buttons and choices
save("tap", sweep(700, 1100, 0.07, decay=40), peak=0.35)
save("colour", mix((0, marimba(note(7), 0.3, 14)), (0.05, marimba(note(12), 0.3, 14) * 0.6)), peak=0.45)
save("undo", mix((0, marimba(note(9), 0.25, 16)), (0.08, marimba(note(4), 0.35, 12))), peak=0.45)

# Painting
save("fill", sweep(1100, 260, 0.22, decay=12) + 0.3 * sweep(2200, 520, 0.22, decay=16), peak=0.5)
save("erase", noise(0.22, smooth=6, decay=12, attack=0.03), peak=0.35)
save("clear", noise(0.6, smooth=3, decay=4, attack=0.15) * np.linspace(0.4, 1, int(RATE * 0.6)), peak=0.4)
twinkle = mix(*[(i * 0.045, marimba(f, 0.35, 14) * (0.9 - i * 0.15))
                for i, f in enumerate([note(19), note(24), note(28), note(31)])])
save("twinkle", twinkle, peak=0.35)

# Stickers: a little boing
x = t(0.35)
wobble = 380 * (1 + 0.35 * np.exp(-x * 9) * np.sin(2 * np.pi * 14 * x)) * np.geomspace(1, 1.6, len(x))
save("sticker", np.sin(2 * np.pi * np.cumsum(wobble) / RATE) * env(len(x), decay=9), peak=0.5)
save("pop", mix((0, sweep(400, 1600, 0.06, decay=50)), (0, 0.4 * noise(0.04, smooth=2, decay=80))), peak=0.4)

# The little train (Rajzvasut): a short and a long toot of a wooden whistle, two notes together
def whistle(freq, seconds):
    x = t(seconds)
    f = freq * (1 + 0.004 * np.sin(2 * np.pi * 6 * x)) * (1 - 0.06 * np.exp(-x * 40))
    phase = 2 * np.pi * np.cumsum(f) / RATE
    tone = np.sin(phase) + 0.18 * np.sin(2 * phase) + 0.1 * np.sin(3 * phase)
    return tone * np.clip(x / 0.03, 0, 1) * np.clip((seconds - x) / 0.09, 0, 1)


save("toot", mix((0, whistle(note(2), 0.2)), (0, whistle(note(6), 0.2) * 0.8),
                 (0.27, whistle(note(2), 0.42)), (0.27, whistle(note(6), 0.42) * 0.8)), peak=0.3)

# Dot game: each dot plays the next note of a happy scale, then a fanfare
scale = [0, 2, 4, 7, 9, 12, 14, 16, 19, 21, 24, 26, 28, 31, 33, 36, 38, 40, 43, 45]
for i, s in enumerate(scale):
    save(f"dot{i}", marimba(note(s - 5), 0.5, 7), peak=0.5)
fanfare = mix(
    (0.00, marimba(note(0), 0.4, 8)),
    (0.12, marimba(note(4), 0.4, 8)),
    (0.24, marimba(note(7), 0.4, 8)),
    (0.36, marimba(note(12), 1.2, 3)),
    (0.36, marimba(note(16), 1.2, 3) * 0.7),
    (0.36, marimba(note(19), 1.2, 3) * 0.6),
    (0.50, twinkle * 0.6),
)
save("fanfare", fanfare, peak=0.6)

# Firkalény: it wakes with four rising notes, and giggles when it is touched
save("wake", mix(*[(at, sweep(f, f * 1.35, 0.2, decay=9)) for at, f in [(0, 520), (0.12, 650), (0.24, 780), (0.4, 910)]]), peak=0.45)
save("giggle", mix(*[(i * 0.11, sweep(760, 900, 0.1, decay=14) if i % 2 else sweep(900, 700, 0.1, decay=14)) for i in range(4)]), peak=0.45)
