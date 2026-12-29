"""Known tunes (public domain) with ElevenLabs Music v2.5, one instrument setting each. Standard library only.
  python ismert.py      makes the missing ones in out/ (60 s each, about 900 credits)
The script plays the notes itself, uploads that as a reference, and the model follows it. Only the name of the song in a prompt
does not work: the model then plays something else (checked on Silent Night and Twinkle, 2026-12-29).
A finished track is skipped. Stops at the first error. The key comes from ELEVENLABS_API_KEY and is never printed."""
import array, io, json, math, uuid, urllib.error, urllib.request, wave, winreg
from pathlib import Path

OUT = Path(__file__).resolve().parent / "out"
API = "https://api.elevenlabs.io/v1/"
STYLES = ["instrumental", "gentle children's folk tune", "warm close-miked acoustic recording", "calm, even gentle volume",
          "C major", "simple and faithful to the melody"]
AVOID = ["vocals", "lyrics", "violin", "strings section", "celesta", "music box", "glockenspiel", "drum kit", "synthesizer", "loud",
         "build-up"]
PITCH = {"C": 60, "D": 62, "E": 64, "F": 65, "G": 67, "A": 69, "B": 71, "c": 72}
BOCI = [(n, 0.5 if i < 4 else 1) for line in ("CECEGG", "CECEGG", "cBAGFA", "GFEDCC") for i, n in enumerate(line)]
STAR = [(n, 1 if i < 6 else 2) for line in ("CCGGAAG", "FFEEDDC", "GGFFEED", "GGFFEED", "CCGGAAG", "FFEEDDC") for i, n in enumerate(line)]
# File name, notes (pitch, beats), seconds of one beat, times the tune plays in one part, own styles. A part is played until 60 s.
TUNES = [
    ("7-boci", BOCI, 0.625, 2, ["fingerpicked nylon guitar plays the melody clearly", "soft harp accompaniment", "96 BPM, 2/4"]),
    ("8-csillagocska-2", STAR, 0.625, 1, ["vibraphone plays the melody clearly", "soft felt piano accompaniment", "96 BPM, 4/4"]),
]


def tune(notes, beat, rate=44100):
    """The notes with a plucked sound, as WAV bytes."""
    out = array.array("h")
    for note, beats in notes:
        f, length = 440 * 2 ** ((PITCH[note] - 69) / 12), int(beats * beat * rate)
        for i in range(length):
            t = i / rate
            s = sum(math.sin(2 * math.pi * f * k * t) * math.exp(-t * (2 + k)) / k for k in (1, 2, 3, 4))
            out.append(int(13000 * s * min(1, i / 200) * min(1, (length - i) / 400)))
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


def make(name, notes, beat, times, styles):
    notes = notes * times
    length = round(sum(beats for _, beats in notes) * beat * 1000)
    mark = uuid.uuid4().hex
    form = (f'--{mark}\r\nContent-Disposition: form-data; name="file"; filename="tune.wav"\r\nContent-Type: audio/wav\r\n\r\n'
            ).encode() + tune(notes, beat) + f"\r\n--{mark}--\r\n".encode()
    song = json.loads(call("music/upload", form, f"multipart/form-data; boundary={mark}"))["song_id"]
    chunk = {"text": "[Theme]", "duration_ms": length, "positive_styles": STYLES + styles, "negative_styles": AVOID,
             "context_adherence": "high", "conditioning_ref": {"song_id": song, "range": {"start_ms": 0, "end_ms": length}},
             "condition_strength": "xhigh"}
    body = {"model_id": "music_v2_5", "composition_plan": {"chunks": [chunk] * (60000 // length)}}
    data = call("music?output_format=mp3_44100_128", json.dumps(body).encode(), "application/json")
    (OUT / f"{name}.mp3").write_bytes(data)
    print("ok", name, len(data), "bytes", flush=True)


OUT.mkdir(exist_ok=True)
try:
    for name, *rest in TUNES:
        if not (OUT / f"{name}.mp3").exists():
            make(name, *rest)
    print("DONE")
except urllib.error.HTTPError as error:
    raise SystemExit(f"STOP: HTTP {error.code} {error.read().decode(errors='replace')[:700]}")
