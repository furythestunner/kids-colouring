#!/usr/bin/env python3
"""Record the storyteller voice: every page of the stories (Mese) and every praise line.

    python3 tools/make_voice.py            record what is missing, then check it by ear (a second AI writes down what it hears)
    python3 tools/make_voice.py --list     what is missing or no longer used, records nothing
    python3 tools/make_voice.py --redo "Bravó!" "A kis csillag. Reggel ..."    record these again (the start of the text is enough)

Writes Colouring/Voice/voice-<id>.m4a and Colouring/Voice/voice.json ("text the app says": "file name"). The app looks up the
exact text (Speech.swift) and uses the iPad's own voice for a text that is not there, so after changing a story or a praise
line run this again. The free Gemini plan makes 10 recordings a day (2026-12-24), so the texts are recorded many in one
go, with long pauses between them, and cut apart where the second AI hears the next one start. A text that comes out wrong is not kept: run it again. Listen to a new recording: the voice sometimes says a word wrong ("bokoly" for "bagoly").

Voice: Gemini TTS, "Vindemiatrix" (chosen by Balázs, 2026-12-24). Needs ffmpeg, numpy and GEMINI_API_KEY (a cloud session of
this project needs no key: the connection adds it). The recordings are for family use: read Google's terms before an App Store release.
"""
import argparse
import base64
import concurrent.futures
import difflib
import hashlib
import json
import os
import re
import subprocess
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "Colouring" / "Voice"
INDEX = OUT / "voice.json"
API = "https://generativelanguage.googleapis.com/v1beta/"
VOICE = "Vindemiatrix"
STORY = "warm bedtime storyteller, slow and gentle, playful character voices"
PRAISE = "warm, delighted praise for a small child"
RATE = 24000
TOGETHER = 20
PAUSE = " <long pause> <long pause>\n\n"
RAW = ROOT / "dist" / "voice-raw"  # not in git
EAR, SECOND_EAR = "gemini-3.5-flash-lite", "gemini-3.6-flash"  # write down what they hear; the second one when the first hears it wrong


def texts():
    """{text the app says: how to say it}"""
    out = {}
    for f in sorted((ROOT / "Colouring" / "Stories").glob("story-*.json")):
        story = json.loads(f.read_text(encoding="utf-8"))
        pages = list(enumerate(story["pages"]))
        for world in (story.get("doors") or {}).get("pages", {}).values():
            pages += [(int(n), page) for n, page in world.items()]
        for n, page in pages:
            # As in StoryView.read: the first page starts with the title of the book.
            out[(story["title"] + ". " if n == 0 else "") + page["say"]] = STORY
    swift = (ROOT / "Colouring" / "App" / "Speech.swift").read_text(encoding="utf-8")
    lists = re.findall(r"static let (?:praise|picture)(?:HU|EN) = \[(.*?)\]", swift, re.S)
    if len(lists) != 4:
        sys.exit("Speech.swift: the four praise lists were not found")
    for line in re.findall(r'"([^"]+)"', " ".join(lists)):
        out[line] = PRAISE
    return out


def post(path, body):
    request = urllib.request.Request(API + path, json.dumps(body).encode(), {
        "x-goog-api-key": os.environ.get("GEMINI_API_KEY", "none"), "Content-Type": "application/json"})
    for wait in (5, 15, 30, 60, 60, None):
        try:
            with urllib.request.urlopen(request, timeout=120) as r:
                return json.load(r)
        except urllib.error.HTTPError as e:
            message = e.read().decode(errors="replace")
            if wait is None or "per day" in message or "PerDay" in message or e.code not in (429, 500, 502, 503, 504):
                raise RuntimeError(f"{e.code} {" ".join(message.split())[:300]}") from None
        except OSError as e:
            if wait is None:
                raise RuntimeError(str(e)) from None
        time.sleep(wait)


def record(text, style, model):
    """The text as a wav file."""
    answer = post("interactions", {
        "model": model,
        "input": [{"type": "user_input", "content": [
            {"type": "text", "text": text, "annotations": [{"type": "speech_metadata", "style": style}]}]}],
        "response_format": {"type": "audio"},
        "generation_config": {"speech_config": [{"voice": VOICE}]}})
    data = next((c["data"] for s in answer.get("steps", []) for c in s.get("content", []) if c.get("data")), None)
    if not data:
        raise RuntimeError("no sound in the answer")
    return base64.b64decode(data)


def samples(wav):
    """24 kHz samples from -1 to 1."""
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", "-", "-f", "s16le", "-ac", "1", "-ar", str(RATE), "-"],
                         input=wav, capture_output=True, check=True).stdout
    return np.frombuffer(raw, "<i2").astype(np.float32) / 32768


def groups(todo, want):
    """The texts of one recording: one style, at most TOGETHER."""
    for style in (STORY, PRAISE):
        same = [t for t in todo if want[t] == style]
        parts = -(-len(same) // TOGETHER)
        for i in range(parts):
            yield same[i * len(same) // parts:(i + 1) * len(same) // parts], style


def phrases(x):
    """The recording cut at every pause."""
    step = RATE // 50
    level = np.sqrt((x[:len(x) // step * step].reshape(-1, step) ** 2).mean(1))
    loud = np.flatnonzero(level > 0.01)
    return np.split(x, [int(a + b) // 2 * step for a, b in zip(loud, loud[1:]) if b - a > 17])  # 0.35 s


def match(part, said):
    """How many phrases belong to each text, so that what was heard fits the texts best."""
    goal = ["".join(words(t)) for t in part]
    best = {0: (0.0, [])}
    for g in goal:
        new = {}
        for i, (score, counts) in best.items():
            got = ""
            for j in range(i, len(said)):
                got += "".join(words(said[j]))
                if len(got) > 2 * len(g) + 20:
                    break
                fit = score + len(g) * difflib.SequenceMatcher(None, g, got, False).ratio()
                if j + 1 not in new or fit > new[j + 1][0]:
                    new[j + 1] = (fit, counts + [j + 1 - i])
        best = new
    if len(said) not in best:
        raise RuntimeError("what was heard does not fit the texts")
    return best[len(said)][1]


def tidy(x):
    """Cut the silence at both ends and bring every recording to the same loudness."""
    step = RATE // 50
    level = np.sqrt((x[:len(x) // step * step].reshape(-1, step) ** 2).mean(1))
    loud = np.flatnonzero(level > 0.01)
    if not len(loud):
        raise RuntimeError("the recording is silent")
    speech = level[level > 0.01]
    x = x[max(0, (loud[0] - 4) * step):(loud[-1] + 12) * step].copy()
    x *= 0.12 / np.sqrt((speech ** 2).mean())
    fade = np.linspace(0, 1, step, dtype=np.float32)
    x[:step] *= fade
    x[-step:] *= fade[::-1]
    return x


def save(x, path):
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(RATE), "-ac", "1", "-i", "-",
                    "-af", "alimiter=limit=0.85:level=0", "-c:a", "aac", "-b:a", "64k", str(path)],
                   input=x.astype("<f4").tobytes(), check=True)


def heard(x, ear=EAR):
    """What a second AI hears in one clip. It does not get the text, so it cannot guess. One clip per question: with many
    clips in one question it mixed up their numbers, and texts were cut in the wrong place (2026-12-25)."""
    quiet = np.zeros(RATE // 5, np.float32)
    mp3 = subprocess.run(["ffmpeg", "-v", "error", "-f", "f32le", "-ar", str(RATE), "-ac", "1", "-i", "-", "-b:a", "64k", "-f", "mp3", "-"],
                         input=np.concatenate([quiet, x, quiet]).astype("<f4").tobytes(), capture_output=True, check=True).stdout
    answer = post(f"models/{ear}:generateContent", {"contents": [{"parts": [
        {"inlineData": {"mimeType": "audio/mp3", "data": base64.b64encode(mp3).decode()}},
        {"text": "Write down word for word the speech (Hungarian or English), as pronounced. Only the words, nothing else."}]}]})
    return "".join(p.get("text", "") for p in answer["candidates"][0].get("content", {}).get("parts", [])).strip()


def words(text):
    return re.findall(r"\w+", text.lower())


def fits(a, b):
    """From 0 to 1: how near what was heard is to the text."""
    return difflib.SequenceMatcher(None, "".join(a), "".join(b), False).ratio()


def raw_file(part, style, model):
    """The uncut recording is kept, so a bad cut or a failed check costs no new recording."""
    return RAW / (hashlib.sha1("|".join([model, VOICE, style, *part]).encode()).hexdigest()[:12] + ".wav")


def make(part, style, model, again):
    """[(text, file, what was heard differently)]; the file is None when it is not this text."""
    raw = raw_file(part, style, model)
    if again or not raw.exists():
        RAW.mkdir(parents=True, exist_ok=True)
        raw.write_bytes(record(PAUSE.join(part), style, model))
    clips = phrases(samples(raw.read_bytes()))
    notes = raw.with_suffix(".json")  # what was heard is kept too: the free plan allows few questions a minute
    known = json.loads(notes.read_text(encoding="utf-8")) if notes.exists() and not again else []
    for x in clips[len(known):]:
        known.append(heard(x))
        notes.write_text(json.dumps(known, ensure_ascii=False), encoding="utf-8")
    said = known
    # Sometimes the voice reads the pause mark aloud.
    keep = [n for n, t in enumerate(said) if not re.search(r"\b(long|lang|lánk) p", t.lower())]
    clips, said = [clips[n] for n in keep], [said[n] for n in keep]
    out, at = [], 0
    try:
        counts = match(part, said)
    except RuntimeError:
        raw.unlink()
        notes.unlink()
        raise
    for text, count in zip(part, counts):
        x = tidy(np.concatenate(clips[at:at + count]))
        a, b = words(text), words(heard(x))
        if "".join(a) != "".join(b):
            b = max(b, words(heard(x, SECOND_EAR)), key=lambda w: fits(a, w))
        at += count
        # "Mókus mama" and "Mókusmama" sound the same.
        wrong = [] if "".join(a) == "".join(b) else [
            f"{' '.join(a[i:j]) or '-'} -> {' '.join(b[k:l]) or '-'}"
            for tag, i, j, k, l in difflib.SequenceMatcher(None, a, b, False).get_opcodes() if tag != "equal"]
        good = fits(a, b) >= 0.8
        path = OUT / f"voice-{hashlib.sha1(text.encode()).hexdigest()[:10]}.m4a"
        if good:
            save(x, path)
        out.append((text, path.stem if good else None, wrong))
    return out


def main():
    args = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    args.add_argument("--list", action="store_true")
    args.add_argument("--redo", nargs="+", default=[])
    args.add_argument("--model", default="gemini-3.8-flash-tts", help="another model only to try the script: it sounds different")
    args = args.parse_args()

    OUT.mkdir(exist_ok=True)
    want = texts()
    index = json.loads(INDEX.read_text(encoding="utf-8")) if INDEX.exists() else {}
    unknown = [r for r in args.redo if not any(t.startswith(r) for t in want)]
    if unknown:
        sys.exit(f"the app does not say: {unknown}")
    todo = [t for t in want if t not in index or not (OUT / f"{index[t]}.m4a").exists()
            or any(t.startswith(r) for r in args.redo)]
    old = [t for t in index if t not in want]
    if args.list:
        for t in todo:
            print("MISSING ", t)
        for t in old:
            print("NOT USED", t)
        print(f"{len(want)} texts, {len(todo)} missing, {len(old)} not used")
        return 1 if todo or old else 0

    for t in old:
        (OUT / f"{index.pop(t)}.m4a").unlink(missing_ok=True)
    failed = 0
    pool = concurrent.futures.ThreadPoolExecutor(3)
    jobs = [(part, pool.submit(make, part, style, args.model, bool(args.redo))) for part, style in groups(todo, want)]
    for part, job in jobs:
        try:
            made = job.result()
        except Exception as e:  # one failed recording must not lose the others
            failed += len(part)
            print(f"FAILED {len(part)} texts from {part[0][:40]!r} | {e}", flush=True)
            continue
        for t, name, wrong in made:
            if name:
                index[t] = name
            else:
                failed += 1
                if not (OUT / f"{index.get(t)}.m4a").exists():
                    index.pop(t, None)
            print("ok    " if not wrong else "LISTEN" if name else "WRONG ", name or "-", t[:60], "|", "; ".join(wrong), flush=True)
        INDEX.write_text(json.dumps({t: index[t] for t in want if t in index}, ensure_ascii=False, indent=1) + "\n",
                         encoding="utf-8")
    print(f"{len(want)} texts, {len(index)} recorded, {failed} failed")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
