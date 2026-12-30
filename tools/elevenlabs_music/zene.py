"""Instrumental tracks with ElevenLabs Music v2.5. Standard library only.
  python zene.py check   prints the credit balance, makes nothing
  python zene.py         makes every missing track (out/<id>.mp3), stops at the first error
  python zene.py <id> .. makes only these, if missing
A finished track is skipped, so a second run costs nothing for it.
The key comes from the Windows user variable ELEVENLABS_API_KEY and is never printed."""
import json, sys, urllib.error, urllib.request, winreg
from pathlib import Path

OUT = Path(__file__).resolve().parent / "out"
API = "https://api.elevenlabs.io/v1/"
COMMON = (" Purely instrumental, for a calm colouring app for children aged 3 to 5. Warm, natural, close-miked acoustic "
          "instruments, high quality studio recording, simple memorable melody in a major key, even gentle volume, no sudden "
          "loud moments, no big build-up. No vocals, no violin, no strings section, no celesta, no music box, no glockenspiel, "
          "no drum kit, no synthesizer.")
TRACKS = [
    ("1-szinezo", "Slow, tender piece at 72 BPM in 4/4, F major. Soft felt piano plays a simple singable melody, harp answers with "
                  "light arpeggios. Calm, focused, cosy."),
    ("6-csendes-ej", "Faithful instrumental arrangement of the traditional 1818 Christmas carol Silent Night (Stille Nacht), "
                     "composed by Franz Xaver Gruber, public domain. Slow 6/8, C major. Felt piano plays the well-known original "
                     "melody clearly and exactly, one note at a time, nylon guitar and harp accompany softly."),
    ("2-fomenu", "Cheerful, welcoming piece at 104 BPM in 4/4, G major. Fingerpicked nylon guitar with a catchy little tune, "
                 "vibraphone doubles and answers it, soft upright bass. Sunny morning, friendly smile."),
    ("3-jatekos", "Playful, bouncy piece at 116 BPM in 2/4, C major. Vibraphone and pizzicato-like nylon guitar trade short "
                  "skipping phrases, felt piano on the off-beat, soft finger snaps. Curious, light-footed, never loud."),
    ("4-esti", "Lullaby at 60 BPM in 3/4, D major. Solo harp with a rocking accompaniment and a very simple melody, a few quiet "
               "felt piano notes. Sleepy, safe, starry night."),
    ("5-vizi", "Floating, dreamy piece at 80 BPM in 6/8, E flat major. Vibraphone with slow soft tremolo carries the melody over "
               "flowing harp waves and warm nylon guitar. Little fish gliding in clear blue water."),
    # Second round, 2026-12-29: in place of older app tracks (the number is the old one).
    ("uj1-alom", "Dreamy piece at 66 BPM in 3/4, A flat major, for a full small ensemble from the first bar. Felt piano carries a "
                 "tender singable melody, harp plays flowing broken chords, warm nylon guitar adds a counter-melody, soft upright "
                 "bass holds the ground. Halfway the vibraphone takes over the melody. Afternoon nap by the window."),
    ("uj4-felho", "Airy piece at 76 BPM in 4/4, B flat major, for a full small ensemble from the first bar. Harp carries a clear little "
                  "melody, nylon guitar plays rising arpeggios, felt piano adds warm chords, soft upright bass holds the ground. "
                  "Halfway a soft wooden flute answers the melody. White clouds drifting over a meadow."),
    ("uj8-patak", "Flowing piece at 92 BPM in 6/8, D major. Soft round kalimba plays a rippling little melody, quiet harp answers. A "
                  "small brook running over pebbles."),
    ("uj13-hold", "Quiet night piece at 64 BPM in 4/4, F major. Soft round kalimba with a slow, simple melody, quiet felt piano chords "
                  "underneath. The moon looks into the nursery."),
    ("uj5-szello", "Gentle piece at 84 BPM in 3/4, G major. Soft breathy wooden flute sings a simple folk-like melody, quiet harp "
                   "accompanies. A warm breeze in the garden."),
    ("uj11-liget", "Friendly walking piece at 96 BPM in 4/4, C major. Soft wooden flute with a cheerful, simple tune, fingerpicked nylon "
                   "guitar walks along. A stroll under green trees."),
    ("uj14-madar", "Light, curious piece at 100 BPM in 2/4, E flat major. Soft wooden flute plays short bird-like phrases, never shrill, "
                   "felt piano answers softly. A small bird hops on the branch."),
]


def call(path, body=None):
    with winreg.OpenKey(winreg.HKEY_CURRENT_USER, "Environment") as k:
        key = winreg.QueryValueEx(k, "ELEVENLABS_API_KEY")[0].strip()
    request = urllib.request.Request(API + path, json.dumps(body).encode() if body else None,
                                     {"xi-api-key": key, "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(request, timeout=600) as reply:
            return reply.read(), reply.headers.get("character-cost")
    except urllib.error.HTTPError as error:
        sys.exit(f"STOP {path}: HTTP {error.code} {error.read().decode(errors='replace')[:700]}")


if "check" in sys.argv:
    info = json.loads(call("user/subscription")[0])
    print({k: info.get(k) for k in ("tier", "character_count", "character_limit", "next_character_count_reset_unix")})
    sys.exit()
OUT.mkdir(exist_ok=True)
wanted = sys.argv[1:]
if set(wanted) - {name for name, _ in TRACKS}:
    sys.exit("STOP: unknown track")
for name, prompt in TRACKS:
    if wanted and name not in wanted:
        continue
    target = OUT / f"{name}.mp3"
    if target.exists():
        print("skip", name)
        continue
    data, cost = call("music?output_format=mp3_44100_128", {"model_id": "music_v2_5", "prompt": prompt + COMMON,
                                                            "music_length_ms": 60000, "force_instrumental": True})
    target.write_bytes(data)
    print("ok", name, len(data), "bytes, credits", cost, flush=True)
print("DONE")
