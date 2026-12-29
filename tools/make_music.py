"""NOT USED any more (see tools/music-sources.md): the app now plays Stable Audio tracks (music1 to music14) and ElevenLabs tracks; running this would overwrite music1 to music5.

Makes the app's background music from scratch: original tunes, pure synthesis, no samples, no copyright.

Run: uv run --with numpy python -I tools/make_music.py      (needs ffmpeg on the PATH)
Writes mono AAC files into Colouring/Sounds/ (music1.m4a ... music5.m4a), each about 1.5 to 2 minutes.

How a song is built (so it sounds like a song, not a random walk):
- a form of 8-bar sections: intro, A, A, B, A, B', A, ending. A and B are written once and come back
  note for note, so the ear learns them;
- each section is two 4-bar phrases; the second phrase repeats the first and changes only its last bar
  (question and answer). The melody walks mostly in steps of a major scale, lands on a chord tone on
  the strong beats, ends the first half on the 5th and the last bar on the home note;
- accompaniment: a broken-chord pattern, a soft bass, a quiet pad, a light shaker. A soft room reverb.
The notes come from fixed seeds, so a re-run makes the same files. The player (Music in
Colouring/App/Speech.swift) plays the five songs one after the other.
"""
import subprocess
import tempfile
import wave
from pathlib import Path

import numpy as np

RATE = 32000
OUT = Path(__file__).resolve().parent.parent / "Colouring" / "Sounds"

MAJOR = [0, 2, 4, 5, 7, 9, 11]
# Chords as scale degrees (0 = I). Each chord is built from the degree, +2 and +4 steps of the scale.
DEG = {"I": 0, "ii": 1, "iii": 2, "IV": 3, "V": 4, "vi": 5}


def hz(midi):
    return 440.0 * 2 ** ((midi - 69) / 12)


def scale_midi(root, idx):
    """MIDI note of scale step idx (0 is the root; negative goes below)."""
    return root + 12 * (idx // 7) + MAJOR[idx % 7]


# ---- instruments (each returns a short sample array) --------------------------------------------

def tone(freq, seconds, decay, partials, attack=0.005):
    x = np.arange(int(RATE * seconds)) / RATE
    out = np.zeros_like(x)
    for mult, amp, extra in partials:
        out += amp * np.sin(2 * np.pi * freq * mult * x) * np.exp(-x * extra)
    return out * np.clip(x / attack, 0, 1) * np.exp(-x * decay)


def bell(f, s=2.0):      # glockenspiel / music box
    return tone(f, s, 2.4, [(1, 1.0, 0), (2.76, 0.18, 4), (5.4, 0.06, 9)])


def celesta(f, s=1.6):   # soft and round
    return tone(f, s, 3.0, [(1, 1.0, 0), (2, 0.3, 3), (4, 0.1, 8)])


def marimba(f, s=1.0):
    return tone(f, s, 4.0, [(1, 1.0, 0), (4, 0.2, 14), (10, 0.04, 30)])


def epiano(f, s=1.8):    # warm electric piano
    return tone(f, s, 2.2, [(1, 1.0, 0), (2, 0.45, 2.5), (3, 0.12, 5), (7, 0.04, 14)], attack=0.01)


def pluck(f, s=0.5):
    return tone(f, s, 7.0, [(1, 1.0, 0), (2, 0.3, 6), (3, 0.1, 12)])


def bass(f, s=1.6):
    return tone(f, s, 1.8, [(1, 1.0, 0), (2, 0.22, 3)], attack=0.01)


def pad(freqs, seconds):
    x = np.arange(int(RATE * seconds)) / RATE
    swell = np.sin(np.pi * np.clip(x / seconds, 0, 1)) ** 1.3
    out = sum(np.sin(2 * np.pi * f * x) + 0.15 * np.sin(2 * np.pi * f * 2 * x) for f in freqs)
    return out * swell / len(freqs)


def shaker(seed=0, seconds=0.07):
    rng = np.random.default_rng(seed)
    n = int(RATE * seconds)
    noise = np.diff(rng.standard_normal(n), prepend=0)
    return noise * np.exp(-np.arange(n) / RATE * 70)


def reverb(x, seed, seconds=1.4, wet=0.22):
    rng = np.random.default_rng(seed)
    n = int(RATE * seconds)
    ir = rng.standard_normal(n) * np.exp(-np.arange(n) / RATE * 3.2)
    ir = np.convolve(ir, np.ones(6) / 6, mode="same")  # darker tail
    size = 1 << int(np.ceil(np.log2(len(x) + n)))
    y = np.fft.irfft(np.fft.rfft(x, size) * np.fft.rfft(ir, size), size)[:len(x)]
    return x + wet * y / (np.max(np.abs(y)) or 1) * np.max(np.abs(x))


# ---- composing ------------------------------------------------------------------------------------

RHYTHMS = {
    4: [[2, 2, 2, 2], [3, 1, 2, 2], [2, 1, 1, 2, 2], [2, 2, 3, 1], [1, 1, 2, 2, 2], [3, 1, 4], [2, 1, 1, 4]],
    3: [[2, 2, 2], [3, 1, 2], [2, 1, 1, 2], [1, 1, 2, 2], [4, 2]],
}
END_RHYTHM = {4: [[2, 2, 4], [4, 4], [2, 2, 2, 2]], 3: [[2, 4], [3, 3]]}


def chord_degrees(name):
    d = DEG[name]
    return [d, d + 2, d + 4]


def make_phrase(rng, chords, beats):
    """4 bars of melody for 4 chords. Returns a list per bar of (scale step, duration in eighths)."""
    pos = 7 + int(rng.integers(0, 3))
    phrase = []
    for bar, name in enumerate(chords):
        tones = {d % 7 for d in chord_degrees(name)}
        rhythm = RHYTHMS[beats][rng.integers(len(RHYTHMS[beats]))]
        if bar == 3:
            rhythm = END_RHYTHM[beats][rng.integers(len(END_RHYTHM[beats]))]
        notes = []
        for k, dur in enumerate(rhythm):
            if k == 0:  # strong beat: nearest chord tone
                cands = [i for i in range(pos - 2, pos + 3) if i % 7 in tones]
                pos = min(cands, key=lambda i: (abs(i - pos), -i))
            else:
                pos += int(rng.choice([-2, -1, -1, -1, 0, 1, 1, 1, 2]))
            pos = int(np.clip(pos, 5, 14))
            notes.append((pos, dur))
        phrase.append(notes)
    return phrase


def cadence(phrase, chords, beats, half):
    """Make the last bar of a phrase end on the 5th (half) or on the home note (full)."""
    target = 4 if half else 0
    last = list(phrase[-1])
    pos, dur = last[-1]
    pos = min((i for i in range(5, 15) if i % 7 == target), key=lambda i: abs(i - pos))
    last[-1] = (pos, dur)
    return phrase[:-1] + [last]


def make_section(seed, prog, beats, lift=0):
    rng = np.random.default_rng(seed)
    first = make_phrase(rng, prog[:4], beats)
    second = make_phrase(rng, prog[4:], beats)
    second = first[:3] + [second[3]]  # answer: same three bars, new last bar
    first = cadence(first, prog[:4], beats, half=True)
    second = cadence(second, prog[4:], beats, half=False)
    return [[(p + lift, d) for p, d in bar] for bar in first + second]


def song(name, root, bpm, beats, prog_a, prog_b, lead, seed, arp, accent=0.5):
    slot = 60.0 / bpm / 2  # one eighth note
    per_bar = 8 if beats == 4 else 6
    a = make_section(seed, prog_a, beats)
    b = make_section(seed + 100, prog_b, beats, lift=2)
    # intro: 2 bars of the A chords; then A A B A B' A, then the ending bar.
    form = [("intro", prog_a[:2], None), ("A", prog_a, a), ("A", prog_a, a), ("B", prog_b, b),
            ("A", prog_a, a), ("B", prog_b, b), ("A", prog_a, a)]
    bars = []
    for label, prog, mel in form:
        for i, chord in enumerate(prog):
            bars.append((label, chord, mel[i] if mel else None))
    bars.append(("end", "I", None))

    length = int(RATE * slot * per_bar * len(bars))
    out = np.zeros(length + RATE * 5)
    sh = shaker(seed)

    def put(t, samples, gain):
        i = int(t * RATE)
        out[i:i + len(samples)] += samples * gain

    for n, (label, chord, mel) in enumerate(bars):
        t0 = n * per_bar * slot
        degs = chord_degrees(chord)
        notes = [scale_midi(root, d) for d in degs]
        if label == "end":
            put(t0, bass(hz(root - 12), 5.0), 0.55)
            put(t0, pad([hz(m) for m in notes], 5.0), 0.35)
            put(t0, lead(hz(scale_midi(root, 7) + 12), 4.0), 0.4)
            for k, m in enumerate(notes):
                put(t0 + k * slot * 0.8, celesta(hz(m + 12), 3.0), 0.12)
            continue
        loud = 1.0 if label in ("B",) else 0.9
        # bass: root on 1, fifth on the middle beat
        put(t0, bass(hz(notes[0] - 12)), 0.5)
        mid = 4 if beats == 4 else 2
        put(t0 + mid * slot, bass(hz(notes[0] - 12 + 7)), 0.34)
        put(t0, pad([hz(m) for m in notes], per_bar * slot), 0.07)
        # broken chord under the melody
        for k in range(per_bar):
            idx = arp[k % len(arp)]
            m = notes[idx % 3] + 12 * (idx // 3)
            put(t0 + k * slot, pluck(hz(m)), 0.085 if k % 2 == 0 else 0.06)
            if label != "intro" and k % 2 == 1:
                put(t0 + k * slot, sh, 0.035)
        # the melody
        if mel:
            t = 0
            for pos, dur in mel:
                strong = t == 0
                put(t0 + t * slot, lead(hz(scale_midi(root, pos) + 12), 2.0), (0.34 if strong else 0.28) * loud)
                t += dur

    out = reverb(out, seed)
    out = out[:length + int(RATE * 3.5)]
    fade = int(RATE * 0.8)
    out[:int(RATE * 0.02)] *= np.linspace(0, 1, int(RATE * 0.02))
    out[-fade:] *= np.linspace(1, 0, fade)
    out = np.tanh(out * 1.4) / np.tanh(1.4)
    out = out / (np.max(np.abs(out)) or 1) * 0.6
    data = (out * 32767).astype("<i2").tobytes()
    OUT.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        wav = Path(tmp) / f"{name}.wav"
        with wave.open(str(wav), "wb") as w:
            w.setnchannels(1)
            w.setsampwidth(2)
            w.setframerate(RATE)
            w.writeframes(data)
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(wav), "-c:a", "aac", "-b:a", "64k",
                        str(OUT / f"{name}.m4a")], check=True)
    print(f"{name}.m4a  {len(out) / RATE:.0f} s")


# Chord loops of 8 bars (one chord per bar).
P1 = ["I", "vi", "IV", "V", "I", "iii", "IV", "V"]
P2 = ["I", "V", "vi", "iii", "IV", "I", "IV", "V"]
P3 = ["I", "IV", "I", "V", "vi", "IV", "ii", "V"]
Q1 = ["vi", "IV", "I", "V", "vi", "IV", "ii", "V"]
Q2 = ["IV", "V", "iii", "vi", "IV", "V", "I", "V"]
Q3 = ["ii", "V", "I", "vi", "ii", "V", "I", "V"]

# root MIDI note, tempo, beats per bar. Keys: C, F, G, D, A major.
song("music1", 60, 104, 4, P1, Q1, bell, seed=11, arp=[0, 1, 2, 1, 0, 1, 2, 1])
song("music2", 65, 112, 4, P2, Q2, marimba, seed=23, arp=[0, 2, 1, 2, 0, 2, 1, 2])
song("music3", 67, 96, 3, P3, Q3, celesta, seed=37, arp=[0, 1, 2, 1, 2, 1])
song("music4", 62, 120, 4, P1, Q2, epiano, seed=41, arp=[0, 1, 2, 3, 2, 1, 2, 1])
song("music5", 69, 92, 4, P3, Q1, bell, seed=59, arp=[0, 1, 2, 1, 0, 1, 2, 1])
