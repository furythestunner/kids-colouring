"""Makes the app's background music from scratch (pure synthesis, original tunes, no copyright).

Run: uv run --with numpy python -I tools/make_music.py
Writes 16-bit mono WAV loops into Colouring/Sounds/ (music1.wav ... music3.wav).

Each tune is a little song: a catchy 2-bar melody (eighth notes, pentatonic, so every note fits every
chord) that comes back in an A A' B A form, a bouncy bass (root and fifth), off-beat chord plucks and
a soft shaker. The melodies come from fixed random seeds, so a re-run makes the same files. Each loop
is a whole number of bars; the tail of the last notes wraps to the start, so the loop has no gap.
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


def pluck(freq, seconds=0.5):
    """A short bright chord pluck, for the off-beats."""
    return tone(freq, seconds, 9.0, [(1, 1.0, 0), (2, 0.3, 6), (3, 0.12, 12)])


def shaker(seconds=0.08, seed=0):
    rng = np.random.default_rng(seed)
    n = int(RATE * seconds)
    x = np.arange(n) / RATE
    noise = rng.standard_normal(n)
    noise = np.diff(noise, prepend=0)  # brighter: keep the hiss, drop the rumble
    return noise * np.exp(-x * 60)


def make_motif(rng, scale_len):
    """A 2-bar melody: 16 eighth-note steps; None is a rest, a number is a step in the scale."""
    patterns = [
        [1, 0, 1, 1, 1, 0, 1, 0], [1, 1, 1, 0, 1, 0, 1, 1], [1, 0, 1, 0, 1, 1, 1, 0],
        [1, 1, 0, 1, 1, 0, 1, 0], [1, 0, 0, 1, 1, 1, 1, 0],
    ]
    rhythm = patterns[rng.integers(len(patterns))] + [1, 0, 1, 1, 1, 0, 0, 0]
    pos = scale_len // 2
    notes = []
    for hit in rhythm:
        if not hit:
            notes.append(None)
            continue
        pos = int(np.clip(pos + rng.choice([-2, -1, 1, 1, 2, 3, -3]), 1, scale_len - 2))
        notes.append(pos)
    return notes


def song(name, root, bpm, progression, lead, seed, peak=0.55):
    """progression: one chord per bar, 16 bars, played as A (bars 1-4) A' (5-8) B (9-12) A (13-16)."""
    rng = np.random.default_rng(seed)
    beat = 60.0 / bpm
    eighth = beat / 2
    bars = len(progression)
    length = int(RATE * beat * 4 * bars)
    out = np.zeros(length + RATE * 4)

    def put(start_s, samples, gain):
        i = int(start_s * RATE)
        out[i:i + len(samples)] += samples * gain

    scale = [root + o * 12 + p for o in range(2) for p in PENTATONIC] + [root + 24]
    a = make_motif(rng, len(scale))
    b = make_motif(rng, len(scale))
    a_end = a[:12] + [a[11] and max(1, a[11] - 1), None, 0, None]   # A' ends on the low root
    parts = [a, a_end, b, a]
    shake = shaker(seed=seed)

    for bar in range(bars):
        chord = CHORDS[progression[bar]]
        t0 = bar * 4 * beat
        # Bouncy bass: root on 1, fifth on 3.
        put(t0, soft_bass(hz(root - 12 + chord[0]), 1.0), 0.5)
        put(t0 + 2 * beat, soft_bass(hz(root - 12 + chord[0] + 7), 1.0), 0.38)
        # Chord plucks on the off-beats ("and" of each beat).
        for k in range(4):
            for c in chord:
                put(t0 + k * beat + eighth, pluck(hz(root + c)), 0.07)
        # Shaker on every eighth, a little louder on the off-beats.
        for k in range(8):
            put(t0 + k * eighth, shake, 0.05 if k % 2 else 0.025)
        # Melody: which 2-bar phrase, and which half of it.
        phrase = parts[(bar // 4) % 4]
        half = phrase[(bar % 2) * 8:(bar % 2) * 8 + 8]
        for k, step in enumerate(half):
            if step is None:
                continue
            note = scale[step]
            # On beat 1, nudge to the nearest chord tone so the melody sits on the harmony.
            if k == 0:
                tones = [i for i, m in enumerate(scale) if (m - root) % 12 in [c % 12 for c in chord]]
                note = scale[min(tones, key=lambda i: abs(i - step))]
            put(t0 + k * eighth, lead(hz(note + 12)), 0.30 if k % 2 == 0 else 0.24)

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


def bright_box(freq, seconds=0.9):
    """Music box and marimba together: a clear, cheerful lead."""
    return 0.65 * music_box(freq, seconds) + 0.5 * marimba(freq, seconds)


# Three cheerful songs of about 35 to 40 seconds. Keys: C, F and G major (MIDI 60, 65, 67).
song("music1", 60, 108, ["I", "vi", "IV", "V"] * 2 + ["IV", "I", "ii", "V"] + ["I", "vi", "IV", "V"], bright_box, seed=5)
song("music2", 65, 116, ["I", "IV", "V", "I"] * 2 + ["vi", "IV", "ii", "V"] + ["I", "IV", "V", "I"], marimba, seed=8)
song("music3", 67, 100, ["I", "V", "vi", "IV"] * 2 + ["IV", "V", "I", "vi"] + ["I", "V", "IV", "I"], bright_box, seed=17)
