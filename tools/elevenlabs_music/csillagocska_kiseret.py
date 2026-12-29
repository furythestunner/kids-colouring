"""Adds a harp, guitar and bass accompaniment (FluidSynth, FluidR3_GM, free) under the one-instrument take of Csillagocska.
python csillagocska_kiseret.py <take.mp3> <out.wav>"""
import subprocess, sys, tempfile, os, mido
BEAT, OFFSET = 0.625, 0.04
CH = ("C4 F2 C2 F2 C2 G2 C2 " + "C2 F2 C2 G2 " * 2 + "C4 F2 C2 F2 C2 G2 C2").split()
T = {"C": (36, 48, 52, 55, 60, 64), "F": (41, 48, 53, 57, 60, 65), "G": (43, 50, 55, 59, 62, 67)}
ev = []
def note(ch, at, length, pitch, vel): ev.extend([(at, 1, ch, pitch, vel), (at + length, 0, ch, pitch, 0)])
def play(start, part):
    at = start
    for word in CH:
        c, n = T[word[0]], int(word[1:])
        for b in range(0, n, 2):
            note(2, at + b, 1.9, c[0], 58)                                   # bass
            order = [1, 3, 4, 3] if part == 0 else [1, 2, 3, 4]
            for i, k in enumerate(order):                                    # broken chord in eighths
                note(0 if part == 0 else 1, at + b + i / 2, 1.6 if part == 0 else .9, c[k], 50 - 6 * (i % 2))
            if part == 1:                                                    # harp answers high on the second beat
                note(0, at + b + 1, 1.5, c[4] + 12, 40); note(0, at + b + 1.5, 1.5, c[5] + 12, 36)
        at += n
play(0, 0); play(48, 1)
mid = mido.MidiFile(ticks_per_beat=480); tr = mido.MidiTrack(); mid.tracks.append(tr)
tr.append(mido.MetaMessage("set_tempo", tempo=int(BEAT * 1e6)))
for ch, prog, pan in ((0, 46, 84), (1, 24, 44), (2, 32, 64)):
    tr += [mido.Message("program_change", channel=ch, program=prog), mido.Message("control_change", channel=ch, control=10, value=pan),
           mido.Message("control_change", channel=ch, control=91, value=50)]
now = 0
for at, on, ch, p, v in sorted(ev):
    t = round(at * 480); tr.append(mido.Message("note_on" if on else "note_off", channel=ch, note=p, velocity=v, time=t - now)); now = t
d = tempfile.mkdtemp(); mid.save(d + "/a.mid")
subprocess.run(["fluidsynth", "-ni", "-q", "-g", "0.7", "-r", "44100", "-F", d + "/a.wav", "/usr/share/sounds/sf2/FluidR3_GM.sf2", d + "/a.mid"], check=True)
fc = (f"[1]adelay={int(OFFSET*1000)}:all=1,highpass=45,lowpass=6500,loudnorm=I=-21:TP=-3[b];[0]aresample=44100,loudnorm=I=-17:TP=-2[a];"
      "[a][b]amix=2:duration=first:normalize=0,aresample=44100[o]")
subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", sys.argv[1], "-i", d + "/a.wav", "-filter_complex", fc, "-map", "[o]", "-t", "60", sys.argv[2]], check=True)
