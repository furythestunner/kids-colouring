#!/usr/bin/env python3
"""Make a one-minute track longer with a repeat inside it that nobody should notice (Balázs, 2026-12-30).

    python3 tools/loop_music.py <folder with .mp3 or .wav files> <output folder> [name=seconds ...]

Finds two moments, a (early) and b (late), where the music around them is most alike: same chord, same beat, same loudness.
Plays the start to b, goes back to a in a short crossfade just before a note, then plays to the real end. So the track has no
fade and no silence in the middle. Writes <name>.wav and prints where the join is and how good it is, against the ordinary
moments of the same track: under about 10% in one of the three numbers means the join may be heard, so listen to it.
name is the file name without .mp3; name=seconds fixes the length of the repeated part: a known tune must come back at the same place of its melody (szancsengo=30
csillagocska=30; hold=30 only joins better). Then run publish_music.py on the output folder. Needs librosa and soundfile.
"""
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import librosa
import numpy as np
import soundfile

HOP, RATE = 256, 22050
AROUND = 3.0        # seconds of music compared before and after the join
FADE = 0.18         # crossfade, ends just before the next note
EARLY, LATE = (3, 24), (42, 55)   # where a and b may be; the end of the track stays as it is


def features(mono):
    harmony = librosa.feature.chroma_cqt(y=mono, sr=RATE, hop_length=HOP)
    colour = librosa.power_to_db(librosa.feature.melspectrogram(y=mono, sr=RATE, hop_length=HOP, n_mels=48, fmax=8000), ref=np.max)
    onset = librosa.onset.onset_strength(y=mono, sr=RATE, hop_length=HOP)
    n = min(harmony.shape[1], colour.shape[1], len(onset))
    harmony, colour, onset = harmony[:, :n], np.maximum(colour[:, :n], -60), onset[:n]
    harmony = harmony - harmony.mean(0)
    colour = (colour - colour.mean(1, keepdims=True)) / 12
    return harmony / (np.linalg.norm(harmony, axis=0) + 1e-6), colour, onset / (onset.std() + 1e-6)


def find(mono, repeat=None):
    """The best pairs (likeness, a, b) in seconds, each pair at least half a second away from the others."""
    harmony, colour, onset = features(mono)
    second = RATE / HOP
    width = int(AROUND * second)
    a0, a1, b0, b1 = (int(t * second) for t in (*EARLY, *LATE))
    b1 = min(b1, len(onset) - width - 1)
    peaks = librosa.util.peak_pick(onset, pre_max=6, post_max=6, pre_avg=20, post_avg=20, delta=0.5, wait=8)
    best = []
    for lag in range(b0 - a1, b1 - a0 + 1):
        if repeat and abs(lag / second - repeat) > 0.2:
            continue
        x = np.arange(a0 - width, min(a1 + width, len(onset) - lag))
        x = x[x >= 0]
        same = (harmony[:, x] * harmony[:, x + lag]).sum(0) - 0.25 * np.sqrt(((colour[:, x] - colour[:, x + lag]) ** 2).mean(0)) \
            - 0.10 * np.abs(onset[x] - onset[x + lag]).clip(0, 4)
        total = np.concatenate([[0], np.cumsum(same)])
        for a in peaks[(peaks >= max(a0, x[0] + width)) & (peaks <= a1)]:
            if b0 <= a + lag <= b1 and onset[a + lag - 3:a + lag + 4].max() > 0.5:
                i = a - x[0]
                if i + width < len(total):
                    best.append(((total[i + width] - total[i - width]) / (2 * width), a, a + lag))
    chosen = []
    for score, a, b in sorted(best, reverse=True):
        if all(abs(a - c[1]) + abs(b - c[2]) > second / 2 for c in chosen):
            chosen.append((score, a, b))
        if len(chosen) == 150:
            break
    return [(score, a / second, b / second) for score, a, b in chosen]


def attacks(sound, rate):
    """Loudness steps of the whole track, one value every millisecond."""
    step = rate / 1000
    edges = (np.arange(int(len(sound) / step) + 1) * step).astype(int)
    level = np.sqrt(np.diff(np.concatenate([[0], np.cumsum(sound.mean(1) ** 2)])[edges]) / step + 1e-7)
    level = np.convolve(np.log(level), np.ones(8) / 8, "same")
    return np.convolve(np.diff(level, prepend=level[0]).clip(0), np.ones(8) / 8, "same")


def timing(steps, a, b):
    """How many ms b's beat is later than a's, from 2.5 s of notes on both sides, and how well the notes fall together."""
    ia, ib, w = int(a * 1000), int(b * 1000), 2500
    one = steps[ia - w:ia + w] - steps[ia - w:ia + w].mean()
    results = []
    for shift in range(-60, 61):
        two = steps[ib + shift - w:ib + shift + w]
        if len(two) == len(one):
            two = two - two.mean()
            results.append((float((one * two).sum() / np.sqrt((one ** 2).sum() * (two ** 2).sum())), shift))
    return max(results)[::-1]


def join(sound, rate, steps, a, b):
    """The long track: start to b, then from a to the end."""
    ia = int(a * 1000)
    note = ia - 60 + int(np.argmax(steps[ia - 60:ia + 60]))   # the attack of the note, in ms
    ib = int((note - 15 + int(b * 1000) - ia) * rate / 1000)
    ia = int((note - 15) * rate / 1000)
    n = int(FADE * rate)
    ramp = np.linspace(0, 1, n)[:, None]
    before, after = sound[ib - n:ib], sound[ia - n:ia]
    like = float((before * after).sum() / (np.sqrt((before ** 2).sum() * (after ** 2).sum()) + 1e-9))
    down, up = np.cos(ramp * np.pi / 2), np.sin(ramp * np.pi / 2)
    mixed = (before * down + after * up) / np.sqrt(1 + 2 * max(like, 0) * down * up)
    return np.concatenate([sound[:ib - n], mixed, sound[ia:]]), ib / rate, ia / rate


class Flow:
    """How well the music runs on across a moment, against the ordinary moments of the same track. The join is tried on the
    measured curves, so no sound has to be made for each try."""

    def __init__(self, mono):
        self.hop = RATE / 128
        self.onset = librosa.onset.onset_strength(y=mono, sr=RATE, hop_length=128)
        n = len(self.onset)
        self.harmony = np.repeat(librosa.feature.chroma_cqt(y=mono, sr=RATE, hop_length=256), 2, axis=1)[:, :n]
        self.power = librosa.feature.rms(y=mono, frame_length=512, hop_length=128)[0][:n] ** 2
        again = librosa.autocorrelate(self.onset - self.onset.mean(), max_size=int(3 * self.hop))
        self.beat = int(0.35 * self.hop) + int(np.argmax(again[int(0.35 * self.hop):]))
        usual = [self.measure(t, t) for t in np.arange(5.5, len(mono) / RATE - 9, 0.7)]
        self.usual = np.array(usual)

    def measure(self, at, back):
        """Rhythm that goes on, harmony that fits, loudness step (dB) when the music jumps from at to back."""
        w, i, k = int(2.6 * self.hop), int(at * self.hop), int(back * self.hop)
        line = np.concatenate([self.onset[i - w:i], self.onset[k:k + 4 * w]])
        rhythm = -1.0
        for times in (1, 2, 3):
            for more in range(-12, 13):
                step = times * self.beat + more
                first = max(0, w - step)   # only the notes whose echo lies after the join
                x, y = line[first:w], line[first + step:w + step]
                if len(x) > 30 and len(x) == len(y):
                    rhythm = max(rhythm, float(np.corrcoef(x, y)[0, 1]))
        h = int(1.5 * self.hop)
        harmony = np.corrcoef(self.harmony[:, i - h:i].mean(1), self.harmony[:, k:k + h].mean(1))[0, 1]
        return rhythm, harmony, abs(10 * np.log10((self.power[k:k + h].mean() + 1e-9) / (self.power[i - h:i].mean() + 1e-9)))

    def rank(self, at, back):
        """Percent of the ordinary moments that run on worse than the join: rhythm, harmony, loudness."""
        rhythm, harmony, step = self.measure(at, back)
        return (100 * np.mean(self.usual[:, 0] <= rhythm), 100 * np.mean(self.usual[:, 1] <= harmony),
                100 * np.mean(self.usual[:, 2] >= step))


def extend(f, target, repeat):
    sound, rate = soundfile.read(f, always_2d=True, dtype="float32")
    steps = attacks(sound, rate)
    mono = librosa.resample(sound.mean(1), orig_sr=rate, target_sr=RATE)
    flow = Flow(mono)
    options = []
    for score, a, b in find(mono, repeat):
        late, together = timing(steps, a, b)
        b += late / 1000
        ranks = flow.rank(b, a)
        longer = len(sound) / rate + b - a
        value = score + 0.5 * together + 0.004 * min(longer, 105) + 0.012 * sum(min(r, 30) for r in ranks) - 0.004 * abs(late)
        options.append((value, a, b, score, together, late, *ranks))
    if not options:
        return f"{f.stem}: NO JOIN FOUND, no file written"
    best = max(options)
    long, at, back = join(sound, rate, steps, best[1], best[2])
    soundfile.write(target / f"{f.stem}.wav", long, rate, subtype="PCM_16")
    return (f"{f.stem}: {len(long) / rate:.0f} s, join at {at:.2f} (back to {back:.2f}), " +
            "alike %.2f, notes together %.2f, moved %d ms, runs on better than %.0f/%.0f/%.0f%% of the track (rhythm/harmony/loudness)" % best[3:])


if __name__ == "__main__":
    source, target = Path(sys.argv[1]), Path(sys.argv[2])
    target.mkdir(exist_ok=True)
    files = sorted(p for p in source.iterdir() if p.suffix in (".mp3", ".wav"))
    repeats = {name: float(value) for name, value in (word.split("=") for word in sys.argv[3:])}
    if unknown := set(repeats) - {f.stem for f in files}:
        sys.exit(f"no such track: {', '.join(sorted(unknown))}")
    with ProcessPoolExecutor(3) as pool:
        for line in pool.map(extend, files, [target] * len(files), [repeats.get(f.stem) for f in files]):
            print(line, flush=True)
