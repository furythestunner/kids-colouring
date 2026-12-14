"""Makes the app's background music from scratch: original songs, pure synthesis, no copyright, no samples.

Run: uv run --with numpy python -I tools/make_music.py      (needs ffmpeg on the PATH)
Writes AAC files (about 1 MB each) into Colouring/Sounds/: music1.m4a ... music4.m4a.

Each song is 32 bars in four sections: A (the tune), B (a new, higher tune), A' (the tune again, with
a little change and a counter-line) and C (a calm ending that slows into the next song). Under the
tune play a music box lead, a soft pad, a rolling broken-chord accompaniment and a warm bass.
A light reverb gives it room. The melodies are built, not random: every phrase has a
call and an answer, strong beats sit on chord tones, and the steps in between are small. The
random seeds only choose between good options, so a re-run makes the same files.
The songs are not gap-looped: the app plays them one after another, so the music does not repeat
for several minutes.
"""
import subprocess
import tempfile
import wave
from pathlib import Path

import numpy as np

RATE = 32000
OUT = Path(__file__).resolve().parent.parent / "Colouring" / "Sounds"
MAJOR = [0, 2, 4, 5, 7, 9, 11]


def hz(midi):
    return 440.0 * 2 ** ((midi - 69) / 12)


def env(n, attack=0.008):
    x = np.arange(n) / RATE
    return np.clip(x / attack, 0, 1), x


def bell(midi, seconds=2.0):
    """Music box: a clear tone with a quiet metallic overtone that dies fast."""
    n = int(RATE * seconds)
    a, x = env(n, 0.004)
    f = hz(midi)
    s = (np.sin(2 * np.pi * f * x) * np.exp(-x * 2.4)
         + 0.30 * np.sin(2 * np.pi * f * 2 * x) * np.exp(-x * 4.0)
         + 0.10 * np.sin(2 * np.pi * f * 5.4 * x) * np.exp(-x * 14))
    return s * a


def keys(midi, seconds=1.2):
    """Soft electric-piano-like pluck for the broken chords."""
    n = int(RATE * seconds)
    a, x = env(n, 0.006)
    f = hz(midi)
    s = (np.sin(2 * np.pi * f * x) * np.exp(-x * 3.2)
         + 0.35 * np.sin(2 * np.pi * f * 2 * x) * np.exp(-x * 6)
         + 0.08 * np.sin(2 * np.pi * f * 3 * x) * np.exp(-x * 9))
    return s * a


def bass(midi, seconds=1.6):
    n = int(RATE * seconds)
    a, x = env(n, 0.012)
    f = hz(midi)
    return (np.sin(2 * np.pi * f * x) + 0.22 * np.sin(2 * np.pi * f * 2 * x)) * np.exp(-x * 1.8) * a


def pad(midis, seconds):
    n = int(RATE * seconds)
    x = np.arange(n) / RATE
    swell = np.clip(x / 0.5, 0, 1) * np.clip((seconds - x) / 0.6, 0, 1)
    s = sum(np.sin(2 * np.pi * hz(m) * x) + 0.15 * np.sin(2 * np.pi * hz(m) * 2.003 * x) for m in midis)
    return s * swell / len(midis)


def reverb(mono, seed):
    """Stereo room: two different decaying-noise impulse responses, mixed under the dry sound."""
    rng = np.random.default_rng(seed)
    n = int(RATE * 1.6)
    t = np.arange(n) / RATE
    channels = []
    for _ in range(2):
        ir = rng.standard_normal(n) * np.exp(-t * 3.2)
        ir[: int(RATE * 0.015)] = 0
        size = 1 << int(np.ceil(np.log2(len(mono) + n)))
        wet = np.fft.irfft(np.fft.rfft(mono, size) * np.fft.rfft(ir, size), size)[: len(mono)]
        channels.append(wet / (np.max(np.abs(wet)) or 1))
    wet = np.stack(channels, axis=1)
    dry = np.stack([mono, mono], axis=1)
    return dry * 0.8 + wet * np.max(np.abs(mono)) * 0.35


# Chords of the major key: semitones above the root, and the scale degree (0 to 6) of the chord root.
CHORDS = {
    "I": ([0, 4, 7], 0), "ii": ([2, 5, 9], 1), "iii": ([4, 7, 11], 2), "IV": ([5, 9, 12], 3),
    "V": ([7, 11, 14], 4), "vi": ([9, 12, 16], 5),
}

# Rhythm bank for one bar of 4 beats, in beats. Each bar of a phrase picks one; the answer reuses it.
RHYTHMS = [
    [1, 1, 1, 1], [1.5, 0.5, 1, 1], [1, 1, 2], [0.5, 0.5, 1, 1, 1], [1, 0.5, 0.5, 1, 1],
    [2, 1, 1], [1.5, 0.5, 2], [1, 1, 0.5, 0.5, 1],
]
WALTZ = [[1, 1, 1], [2, 1], [1, 2], [1.5, 0.5, 1], [1, 0.5, 0.5, 1]]


def phrase(rng, chords, rhythms, beats, start_deg, end_deg, high, low):
    """One melodic phrase over `chords` (one chord per bar). Returns (beat offset, degree, length) notes.

    The first bar states a motif; later bars repeat its rhythm and lean up or down, so the ear hears
    a tune. Strong beats take a chord tone, the notes between move by small steps, and the last
    note lands on `end_deg`."""
    notes = []
    deg = start_deg
    motif = rhythms[int(rng.integers(len(rhythms)))]
    for bar, chord in enumerate(chords):
        last = bar == len(chords) - 1
        tones = [d for d in range(low, high + 1) if MAJOR[d % 7] in {c % 12 for c in CHORDS[chord][0]}]
        direction = int(rng.choice([-1, 1])) if bar else 1
        t = 0.0
        for k, dur in enumerate(motif):
            if k == 0:
                deg = min(tones, key=lambda d: (abs(d - (deg + direction)), abs(d - deg)))
            elif k == len(motif) - 1 and last:
                deg = end_deg
            else:
                deg = int(np.clip(deg + int(rng.choice([-1, 1, 1, -1, 2, -2, 0])), low, high))
            notes.append((bar * beats + t, deg, dur))
            t += dur
    return notes


def song(name, key, bpm, sections, seed, waltz=False):
    """sections: four lists of 8 chord names (A, B, A', C). Builds, mixes and encodes one song."""
    rng = np.random.default_rng(seed)
    beats = 3 if waltz else 4
    beat = 60.0 / bpm
    progression = [c for sec in sections for c in sec]
    bars = len(progression)
    length = int(RATE * beat * beats * bars)
    out = np.zeros(length + RATE * 5)
    bank = WALTZ if waltz else RHYTHMS

    def deg_midi(d):
        return key + MAJOR[d % 7] + 12 * (d // 7)

    def put(t, samples, gain):
        i = int(t * RATE)
        out[i:i + len(samples)] += samples[: len(out) - i] * gain

    # ---- Melody. Degree 7 is the root one octave up. Section A sits low, B high, C low and calm.
    def make_tune(chords, start, end, low, high):
        """8 bars: four 2-bar phrases (call, answer, call, answer); the last one ends on `end`."""
        notes = []
        for part in range(4):
            bars_chords = chords[part * 2:(part + 1) * 2]
            p_end = end if part == 3 else int(rng.choice([2, 4, 5])) + (7 if low >= 7 else 0)
            for off, d, dur in phrase(rng, bars_chords, bank, beats, start, p_end, high, low):
                notes.append((part * 2 * beats + off, d, dur))
            start = p_end
        return notes

    a_tune = make_tune(sections[0], 4, 7, 4, 10)
    b_tune = make_tune(sections[1], 9, 7, 7, 12)
    c_tune = make_tune(sections[3], 7, 7, 4, 9)
    # A' repeats A, with the last two bars of each half changed a little, so it is the same song, not a copy.
    a2_tune = [(t, d + (1 if (t // beats) % 4 >= 2 and rng.random() < 0.5 else 0), dur) for t, d, dur in a_tune]
    tunes = [a_tune, b_tune, a2_tune, c_tune]

    for s, tune in enumerate(tunes):
        for t, d, dur in tune:
            when = (s * 8) * beats * beat + t * beat
            gain = 0.34 if s != 3 else 0.28
            put(when, bell(deg_midi(d) + 12, 2.2 if dur >= 2 else 1.4), gain)

    # ---- Accompaniment.
    for bar, chord_name in enumerate(progression):
        sec = bar // 8
        chord, root_deg = CHORDS[chord_name]
        t0 = bar * beats * beat
        calm = sec == 3
        r = key + MAJOR[root_deg]
        # Bass: root on 1, root or fifth later.
        put(t0, bass(r - 24), 0.5 * (0.8 if calm else 1))
        if not waltz:
            put(t0 + 2 * beat, bass(r - 24 + (7 if (bar % 2) else 0)), 0.34 * (0.8 if calm else 1))
        # Pad holds the chord for the bar.
        put(t0, pad([key + c - 12 for c in chord], beat * beats), 0.10 if calm else 0.07)
        # Rolling broken chord, eighth notes: low-mid-high-mid.
        shape = [chord[0], chord[1], chord[2], chord[1]]
        steps = 6 if waltz else 8
        for k in range(steps):
            note = key + shape[k % 4] - (12 if k % 4 == 0 else 0)
            gain = 0.085 if not calm else 0.055
            put(t0 + k * beat / 2, keys(note), gain * (1.3 if k % 2 == 0 else 1))
    # ---- Counter-line in A': a soft held note one octave below the tune's end of each 4-bar phrase.
    for bar in range(16, 24, 4):
        put(bar * beats * beat, pad([key + 7 - 12, key + 12 - 12], beat * beats * 4), 0.08)

    # ---- Mix down: wrap the tail, add reverb, fade the end, normalise.
    tail = out[length:]
    mono = out[:length]
    mono = np.concatenate([mono, np.zeros(RATE * 3)])
    mono[length:length + len(tail[: RATE * 3])] += tail[: RATE * 3]
    stereo = reverb(mono, seed)
    fade = np.ones(len(stereo))
    fade[-RATE * 2:] = np.linspace(1, 0, RATE * 2)
    fade[: int(RATE * 0.05)] = np.linspace(0, 1, int(RATE * 0.05))
    stereo = stereo * fade[:, None]
    stereo = stereo / np.max(np.abs(stereo)) * 0.6
    pcm = (stereo * 32767).astype("<i2")

    OUT.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        wav = Path(tmp) / f"{name}.wav"
        with wave.open(str(wav), "wb") as w:
            w.setnchannels(2)
            w.setsampwidth(2)
            w.setframerate(RATE)
            w.writeframes(pcm.tobytes())
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(wav), "-c:a", "aac", "-b:a", "72k",
                        str(OUT / f"{name}.m4a")], check=True)
    print(f"{name}.m4a  {len(stereo) / RATE:.0f} s, {bars} bars, {bpm} bpm")


def sections(*rows):
    return [r.split() for r in rows]


# Four songs, each four sections of 8 bars. Keys: C, G (waltz), F and D major (MIDI 60, 67, 65, 62).
song("music1", 60, 104, sections(
    "I V vi iii IV I IV V", "vi IV I V vi IV V V", "I V vi iii IV I IV V", "IV I IV I ii V I I"), seed=11)
song("music2", 67, 104, sections(
    "I vi IV V I vi ii V", "IV V iii vi IV V I I", "I vi IV V I vi ii V", "IV I IV V I I V I"), seed=23, waltz=True)
song("music3", 65, 92, sections(
    "I IV I V I IV V I", "vi V IV I vi V IV V", "I IV I V I IV V I", "ii V I vi IV V I I"), seed=37)
song("music4", 62, 112, sections(
    "I iii IV V I iii IV V", "vi IV I V vi IV ii V", "I iii IV V I iii IV V", "IV V I I IV V I I"), seed=49)
