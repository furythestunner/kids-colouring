"""Known tunes (public domain) with ElevenLabs Music v2.5, one instrument setting each. Standard library only.
  python ismert.py      makes the missing ones in out/ (60 s each, about 900 credits)
  python ismert.py regi <folder with music1.m4a ...>   remakes the older app tracks: they are the reference
The script plays the notes itself, uploads that as a reference, and the model follows it. Only the name of the song in a prompt
does not work: the model then plays something else (checked on Silent Night and Twinkle, 2026-12-29).
A finished track is skipped. Stops at the first error. The key comes from ELEVENLABS_API_KEY and is never printed."""
import array, io, json, math, sys, uuid, urllib.error, urllib.request, wave, winreg
from pathlib import Path

OUT = Path(__file__).resolve().parent / "out"
API = "https://api.elevenlabs.io/v1/"
STYLES = ["instrumental", "gentle children's folk tune", "warm close-miked acoustic recording", "calm, even gentle volume",
          "C major", "faithful to the melody", "full, richly arranged small ensemble, all instruments play together"]
AVOID = ["vocals", "lyrics", "violin", "strings section", "celesta", "music box", "glockenspiel", "drum kit", "synthesizer", "loud",
         "build-up", "bare solo melody", "empty, thin sound"]
PITCH = {"g": 55, "C": 60, "D": 62, "E": 64, "F": 65, "G": 67, "A": 69, "B": 71, "c": 72, "d": 74, "e": 76, "f": 77}
BOCI = [(n, 0.5 if i < 4 else 1) for line in ("CECEGG", "CECEGG", "cBAGFA", "GFEDCC") for i, n in enumerate(line)]
STAR = [(n, 1 if i < 6 else 2) for line in ("CCGGAAG", "FFEEDDC", "GGFFEED", "GGFFEED", "CCGGAAG", "FFEEDDC") for i, n in enumerate(line)]


def score(text):
    """"G1.5 A.5" -> [("G", 1.5), ("A", 0.5)]; small c to f are an octave higher, but g is the low G."""
    return [(word[0], float(word[1:])) for word in text.split()]


JANOS = score("C1 D1 E1 C1 " * 2 + "E1 F1 G2 " * 2 + "G.5 A.5 G.5 F.5 E1 C1 " * 2 + "C1 g1 C2 " * 2)
SILENT = score("G1.5 A.5 G1 E3 " * 2 + "d2 d1 B3 c2 c1 G3 " + "A2 A1 c1.5 B.5 A1 G1.5 A.5 G1 E3 " * 2
               + "d2 d1 f1.5 d.5 B1 c3 e3 c1.5 G.5 E1 G1.5 F.5 D1 C6")
BELLS = score("E1 E1 E2 E1 E1 E2 E1 G1 C1.5 D.5 E4 F1 F1 F1.5 F.5 F1 E1 E1 E.5 E.5 E1 D1 D1 E1 D2 G2 "
              "E1 E1 E2 E1 E1 E2 E1 G1 C1.5 D.5 E4 F1 F1 F1.5 F.5 F1 E1 E1 E.5 E.5 G1 G1 F1 D1 C4")
# File name, notes (pitch, beats), chords (name, beats), seconds of one beat, times the tune plays in one part, own styles.
# No chords for Csillagocska: with them the upload was refused as copyrighted (a false alarm).
# The bare tune was accepted once, then refused too: do not upload it again. csillagocska_kiseret.py adds the accompaniment.
# A part is played until 60 s. The first takes had no chords in the reference: they came out as a bare melody (Balázs, 2026-12-29).
TUNES = [
    ("7-boci-3", BOCI, "C4 C4 C2 F2 G2 C2", 0.625, 2,
     ["fingerpicked nylon guitar plays the melody", "harp broken chords", "vibraphone counter-melody", "soft upright bass", "96 BPM, 2/4"]),
    ("9-csendes-ej-3", SILENT, "C12 G6 C6 F6 C6 F6 C6 G6 C6 C3 G3 C6", 30 / 72, 1,
     ["felt piano plays the melody", "flowing harp arpeggios", "warm nylon guitar", "soft upright bass", "slow lullaby in 3/4"]),
    ("10-janos-bacsi", JANOS, "C32", 0.625, 1, ["felt piano plays the melody", "light nylon guitar accompaniment", "96 BPM, 4/4"]),
    ("11-szancsengo-3", BELLS, "C16 F4 C4 G8 C16 F4 C4 G4 C4", 30 / 64, 1,
     ["nylon guitar plays the melody", "vibraphone counter-melody", "felt piano broken chords", "soft upright bass",
      "128 BPM, 4/4", "light and cosy"]),
    ("8-csillagocska-3", STAR, "", 0.625, 1,
     ["vibraphone plays the melody", "felt piano broken chords", "harp counter-melody", "soft upright bass", "96 BPM, 4/4"]),
]
CHORDS = {"C": (48, 55, 64), "F": (41, 53, 57), "G": (43, 55, 59)}  # bass, middle, top


def tune(notes, chords, beat, steps=4, rate=44100):
    """The melody with a bass and broken chords, plucked sound, as WAV bytes. steps: notes of one round of the
    broken chord (4, or 6 in 3/4)."""
    total = sum(beats for _, beats in notes)
    voices, at = [], 0
    for note, beats in notes:
        voices.append((at, beats, PITCH[note] + 12, 1.0))
        at += beats
    at = 0
    for chord, beats in chords:
        bass, middle, top = CHORDS[chord]
        for i in range(int(beats * 2)):
            step = i % steps
            pitch = bass if step == 0 else middle if step % 2 else top
            voices.append((at + i / 2, 1.5 if step == 0 else 1, pitch, 0.6 if step == 0 else 0.4))
        at += beats
    assert at == total or not chords, (at, total)
    size = int(total * beat * rate)
    sound = [0.0] * size
    for start, beats, pitch, volume in voices:
        f, first, length = 440 * 2 ** ((pitch - 69) / 12), int(start * beat * rate), int(beats * beat * rate)
        for i in range(min(length, size - first)):
            t = i / rate
            s = sum(math.sin(2 * math.pi * f * k * t) * math.exp(-t * (2 + k)) / k for k in (1, 2, 3))
            sound[first + i] += volume * s * min(1, i / 200) * min(1, (length - i) / 400)
    peak = max(map(abs, sound))
    out = array.array("h", (int(26000 * s / peak) for s in sound))
    memory = io.BytesIO()
    with wave.open(memory, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(rate); w.writeframes(out.tobytes())
    return memory.getvalue()


def call(path, data, kind):
    with winreg.OpenKey(winreg.HKEY_CURRENT_USER, "Environment") as k:
        key = winreg.QueryValueEx(k, "ELEVENLABS_API_KEY")[0].strip()
    request = urllib.request.Request(API + path, data, {"xi-api-key": key, "Content-Type": kind})
    with urllib.request.urlopen(request, timeout=600) as reply:
        return reply.read()


def upload(data, name, kind):
    mark = uuid.uuid4().hex
    form = (f'--{mark}\r\nContent-Disposition: form-data; name="file"; filename="{name}"\r\nContent-Type: {kind}\r\n\r\n'
            ).encode() + data + f"\r\n--{mark}--\r\n".encode()
    return json.loads(call("music/upload", form, f"multipart/form-data; boundary={mark}"))["song_id"]


# What changes from part to part, so that the repeats do not sound the same.
FORM = [("Theme", ["warm and intimate start, accompaniment from the first note"]),
        ("Variation", ["second instrument takes over the melody, first instrument plays a counter-melody, fuller accompaniment"]),
        ("Last theme", ["all instruments together, gentle ending"])]


def compose(name, song, parts, styles, strength):
    """parts: (start, end) in ms, the piece of the reference that each part follows, at most 30 s each."""
    chunks = [{"text": f"[{title}]", "duration_ms": end - start, "positive_styles": styles + more, "negative_styles": AVOID,
               "context_adherence": "high",
               "conditioning_ref": {"song_id": song, "range": {"start_ms": start, "end_ms": end}}, "condition_strength": strength}
              for (start, end), (title, more) in zip(parts, FORM)]
    data = call("music?output_format=mp3_44100_128",
                json.dumps({"model_id": "music_v2_5", "composition_plan": {"chunks": chunks}}).encode(), "application/json")
    (OUT / f"{name}.mp3").write_bytes(data)
    print("ok", name, len(data), "bytes", flush=True)


def known():
    for name, notes, chords, beat, times, styles in TUNES:
        if not (OUT / f"{name}.mp3").exists():
            notes, chords = notes * times, score(chords) * times
            length = round(sum(beats for _, beats in notes) * beat * 1000)
            song = upload(tune(notes, chords, beat, 6 if "3/4" in styles[-1] else 4), "tune.wav", "audio/wav")
            compose(name, song, [(0, length)] * (60000 // length), STYLES + styles, "high" if chords else "medium")


# Older app track: name of the new one, its instrument. Only these three were remade from a reference. For the others the upload
# is not worth it (one was refused as copyrighted, probably by mistake, and still cost half the price): see zene.py.
OLD = {7: ("napfeny", "solo fingerpicked nylon guitar"), 10: ("eso", "solo kalimba, soft and round"),
       2: ("ret", "kalimba, soft and round, with quiet nylon guitar")}


def old(folder):
    """A free remake: with "high" the model copied the old recording, its weak sound too (measured on music1 and music4)."""
    for number, (title, instrument) in OLD.items():
        if not (OUT / f"uj{number}-{title}.mp3").exists():
            song = upload((folder / f"music{number}.m4a").read_bytes(), f"music{number}.m4a", "audio/mp4")
            styles = ["instrumental", instrument, "warm close-miked acoustic recording, high quality studio sound",
                      "calm, even gentle volume", "tender, simple melody for small children", "natural human performance"]
            second = (30000, 60000) if number == 2 else (0, 30000)
            compose(f"uj{number}-{title}", song, [(0, 30000), second], styles, "low")


OUT.mkdir(exist_ok=True)
try:
    known()
    if sys.argv[1:2] == ["regi"]:
        old(Path(sys.argv[2]))
    print("DONE")
except urllib.error.HTTPError as error:
    raise SystemExit(f"STOP: HTTP {error.code} {error.read().decode(errors='replace')[:700]}")
