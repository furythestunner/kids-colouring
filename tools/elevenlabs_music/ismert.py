"""Two known tunes (public domain) with ElevenLabs Music v2.5, one instrument setting each. Standard library only.
  python ismert.py      makes the missing ones: out/7-boci.mp3, out/8-csillagocska.mp3 (60 s each)
Boci: first uploads our own rendering of the tune as a reference; when the plan does not allow that, the notes go in the prompt.
A finished track is skipped. Stops at the first other error. The key comes from ELEVENLABS_API_KEY and is never printed."""
import array, io, json, math, uuid, urllib.error, urllib.request, wave, winreg
from pathlib import Path

OUT = Path(__file__).resolve().parent / "out"
API = "https://api.elevenlabs.io/v1/"
STYLES = ["instrumental", "gentle children's folk tune", "fingerpicked nylon guitar plays the melody clearly", "soft harp accompaniment",
          "96 BPM, 2/4", "C major", "warm close-miked acoustic recording", "calm, even gentle volume", "simple and faithful to the melody"]
AVOID = ["vocals", "lyrics", "violin", "strings section", "celesta", "music box", "glockenspiel", "drum kit", "synthesizer", "loud",
         "build-up"]
COMMON = (" Purely instrumental, for a calm colouring app for children aged 3 to 5. Warm, natural, close-miked acoustic "
          "instruments, high quality studio recording, even gentle volume, no sudden loud moments, no big build-up. No vocals, "
          "no violin, no strings section, no celesta, no music box, no glockenspiel, no drum kit, no synthesizer.")
NOTES = {"C": 60, "D": 62, "E": 64, "F": 65, "G": 67, "A": 69, "B": 71, "c": 72}
BOCI = [(n, 0.5 if i < 4 else 1) for line in ("CECEGG", "CECEGG", "cBAGFA", "GFEDCC") for i, n in enumerate(line)]


def tune(rate=44100, beat=0.625):
    """The tune twice, 20 s, plucked sound, as WAV bytes."""
    out = array.array("h")
    for note, beats in BOCI * 2:
        f, length = 440 * 2 ** ((NOTES[note] - 69) / 12), int(beats * beat * rate)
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


def compose(name, body):
    data = call("music?output_format=mp3_44100_128", json.dumps({"model_id": "music_v2_5", **body}).encode(), "application/json")
    (OUT / f"{name}.mp3").write_bytes(data)
    print("ok", name, len(data), "bytes", flush=True)


def by_prompt(text):
    return {"prompt": text + COMMON, "music_length_ms": 60000, "force_instrumental": True}


def boci():
    mark = uuid.uuid4().hex
    form = (f'--{mark}\r\nContent-Disposition: form-data; name="file"; filename="boci.wav"\r\nContent-Type: audio/wav\r\n\r\n'
            ).encode() + tune() + f"\r\n--{mark}--\r\n".encode()
    try:
        song = json.loads(call("music/upload", form, f"multipart/form-data; boundary={mark}"))["song_id"]
    except urllib.error.HTTPError as error:
        print("upload refused:", error.code, error.read().decode(errors="replace")[:500], flush=True)
        return by_prompt("Faithful instrumental arrangement of the traditional Hungarian nursery rhyme \"Boci, boci tarka\", public "
                         "domain, 96 BPM in 2/4, C major. The melody, one note at a time, in eighth and quarter notes: C E C E G G, "
                         "C E C E G G, high C B A G F A, G F E D C C. Fingerpicked nylon guitar plays exactly this melody again and "
                         "again, soft harp accompanies.")
    print("upload ok", flush=True)
    chunk = {"duration_ms": 20000, "positive_styles": STYLES, "negative_styles": AVOID, "context_adherence": "high",
             "conditioning_ref": {"song_id": song, "range": {"start_ms": 0, "end_ms": 20000}}, "condition_strength": "xhigh"}
    return {"composition_plan": {"chunks": [{"text": t, **chunk} for t in ("[Theme]", "[Theme]", "[Theme]")]}}


OUT.mkdir(exist_ok=True)
try:
    if not (OUT / "7-boci.mp3").exists():
        compose("7-boci", boci())
    if not (OUT / "8-csillagocska.mp3").exists():
        compose("8-csillagocska", by_prompt(
            "Faithful instrumental arrangement of the traditional 18th century French tune Ah vous dirai-je maman, known as Twinkle "
            "Twinkle Little Star, public domain. 88 BPM in 4/4, C major. Vibraphone plays the well-known original melody clearly and "
            "exactly, one note at a time, soft felt piano accompanies."))
    print("DONE")
except urllib.error.HTTPError as error:
    raise SystemExit(f"STOP: HTTP {error.code} {error.read().decode(errors='replace')[:700]}")
