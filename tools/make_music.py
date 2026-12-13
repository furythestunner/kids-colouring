"""Makes the app's quiet background music from scratch (pure synthesis, original tunes, no copyright).

Run: uv run --with numpy python -I tools/make_music.py
Writes 16-bit mono WAV loops into Colouring/Sounds/ (music1.wav ... music3.wav).

Each tune: a slow chord pattern, a soft bass, and a music-box melody made only of pentatonic notes,
so every note fits every chord. The melody comes from a fixed random seed, so a re-run makes the
same files. Each loop is a whole number of bars; the tail of the last notes wraps to the start,
so the loop has no click and no gap.
"""
import wave
from pathlib import Path

import numpy as np

RATE = 22050  # half rate: soft music needs no high notes, and the files stay small
OUT = Path(__file__).resolve().parent.parent / "Colouring" / "Sounds"


def tone(freq, seconds, decay, partials):
    x = np.arange(int(RATE * seconds)) / RATE
    out = np.zeros_like(x)
    for mult, amp, extra_decay in partials:
        out += amp * np.sin(2 * np.pi * freq * mult * x) * np.exp(-x * extra_decay)
    attack = np.clip(x / 0.006, 0, 1)
    return out * attack * np.exp(-x * decay)


def music_box(freq, seconds=1.6):
    return tone(freq, seconds, 2.2, [(1, 1.0, 0), (2, 0.35, 3), (4.2, 0.12, 9)])


def marimba(freq, seconds=1.2):
    return tone(freq, seconds, 3.5, [(1, 1.0, 0), (4, 0.22, 14), (10, 0.05, 30)])


def soft_bass(freq, seconds=2.4):
    return tone(freq, seconds, 1.2, [(1, 1.0, 0), (2, 0.25, 2)])


def pad(freqs, seconds):
    """A quiet held chord with a slow swell, under the melody."""
    x = np.arange(int(RATE * seconds)) / RATE
    swell = np.sin(np.pi * np.clip(x / seconds, 0, 1)) ** 1.5
    out = sum(np.sin(2 * np.pi * f * x) + 0.2 * np.sin(2 * np.pi * f * 2 * x) for f in freqs)
    return out * swell / len(freqs)


def hz(midi):
    return 440.0 * 2 ** ((midi - 69) / 12)


# Chords as semitones above the key's root: I, vi, IV, V and I, IV, ii, V.
CHORDS = {
    "I": [0, 4, 7], "ii": [2, 5, 9], "IV": [5, 9, 12], "V": [7, 11, 14], "vi": [9, 12, 16],
}
PENTATONIC = [0, 2, 4, 7, 9]


def tune(name, root, bpm, progression, voice, seed, bars_per_chord=1, beats=4, peak=0.5):
    rng = np.random.default_rng(seed)
    beat = 60.0 / bpm
    bars = len(progression) * bars_per_chord
    length = int(RATE * beat * beats * bars)
    out = np.zeros(length + RATE * 4)

    def put(start_s, samples, gain):
        i = int(start_s * RATE)
        out[i:i + len(samples)] += samples * gain

    # Melody notes: pentatonic over two octaves, small steps, chord tones on the first beat.
    scale = [root + 12 + o * 12 + p for o in range(2) for p in PENTATONIC]
    pos = len(scale) // 2
    rhythm_bank = [[1, 1, 1, 1], [2, 1, 1], [1, 1, 2], [2, 2], [1.5, 0.5, 2], [3, 1], [1, 0.5, 0.5, 2]]
    motif = [rhythm_bank[i] for i in rng.integers(0, len(rhythm_bank), 2)]
    for bar in range(bars):
        chord = CHORDS[progression[bar // bars_per_chord]]
        bar_start = bar * beats * beat
        # Bass on beat 1 and a quiet chord pad for the bar.
        put(bar_start, soft_bass(hz(root - 12 + chord[0])), 0.55)
        if bar % bars_per_chord == 0:
            put(bar_start, pad([hz(root + c) for c in chord], beat * beats * bars_per_chord), 0.10)
        # Melody: the two motifs take turns, so the tune repeats a little and feels like a song.
        rhythm = motif[bar % 2] if bar % 4 != 3 else [2, 2]
        t = 0.0
        for k, dur in enumerate(rhythm):
            if k == 0:
                targets = [i for i, m in enumerate(scale) if (m - root) % 12 in [c % 12 for c in chord]]
                pos = min(targets, key=lambda i: abs(i - pos))
            else:
                pos = int(np.clip(pos + rng.choice([-2, -1, -1, 1, 1, 2, 0]), 0, len(scale) - 1))
            if bar == bars - 1 and k == len(rhythm) - 1:
                pos = min((i for i, m in enumerate(scale) if (m - root) % 12 == 0), key=lambda i: abs(i - pos))
            put(bar_start + t * beat, voice(hz(scale[pos])), 0.32 if k == 0 else 0.26)
            t += dur

    # Wrap the tail into the start, so the loop joins without a gap.
    tail = out[length:]
    out = out[:length]
    out[:len(tail)] += tail[:length]
    out = out / (np.max(np.abs(out)) or 1) * peak
    data = (out * 32767).astype("<i2").tobytes()
    OUT.mkdir(parents=True, exist_ok=True)
    with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(data)
    print(f"{name}.wav  {length / RATE:.1f} s")


# Three calm loops of about 40 to 50 seconds each. Keys: C, F and G major (MIDI 60, 65, 67).
tune("music1", 60, 76, ["I", "vi", "IV", "V"] * 2 + ["I", "IV", "ii", "V"] * 2, music_box, seed=11)
tune("music2", 65, 84, ["I", "IV", "vi", "V"] * 2 + ["IV", "I", "ii", "V"] * 2, marimba, seed=23)
tune("music3", 67, 72, ["I", "ii", "IV", "I"] + ["vi", "IV", "V", "I"] + ["I", "vi", "ii", "V"] * 2, music_box, seed=37)
