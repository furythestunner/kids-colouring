#!/usr/bin/env python3
"""Put background music made with ElevenLabs (Model/MusicPack.swift) into a clone of the PRIVATE themes repo.

    python3 tools/publish_music.py <folder with .mp3 or .wav files> [--replaces 3 6] [--repo ../kids-colouring-themes]

Levels every track to the loudness of the app's own music (-15.5 LUFS), fades the ends, writes music/<name>.m4a (a number in
front of the name, as in 1-szinezo.mp3, is dropped) and raises the version in music.json. A track with the same name is
replaced; the others stay. --replaces adds numbers of older app tracks (music<n>.m4a) that the app stops playing.
Needs ffmpeg. Nothing is pushed: commit on a branch and open the pull request there. The ElevenLabs terms forbid sharing the
music as separate files: never put it into this public repo.
"""
import argparse
import hashlib
import json
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
LUFS, PEAK = -15.5, -1.5


def ffmpeg(*args):
    run = subprocess.run(["ffmpeg", "-hide_banner", "-nostdin", "-y", *map(str, args)], capture_output=True, text=True)
    if run.returncode:
        sys.exit(run.stderr[-800:])
    return run.stderr


def loudness(path):
    return float(re.findall(r"I:\s+(-?[\d.]+) LUFS", ffmpeg("-i", path, "-af", "ebur128", "-f", "null", "-"))[-1])


def convert(source, target):
    seconds = float(subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", str(source)],
                                   capture_output=True, text=True, check=True).stdout)
    gain = LUFS - loudness(source)
    for _ in range(4):  # the limiter takes some loudness away: go closer in a few steps
        ffmpeg("-i", source, "-map_metadata", "-1", "-vn", "-af",
               f"volume={gain:.2f}dB,alimiter=limit={10 ** (PEAK / 20):.4f}:level=false,afade=t=in:d=0.3,afade=t=out:st={seconds - 2:.2f}:d=2",
               "-ar", "44100", "-c:a", "aac", "-b:a", "128k", "-movflags", "+faststart", target)
        off = LUFS - loudness(target)
        if abs(off) < 0.3:
            break
        gain += off
    return seconds, gain, loudness(target)


def main():
    args = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    args.add_argument("folder", type=Path)
    args.add_argument("--replaces", type=int, nargs="*", default=[])
    args.add_argument("--repo", type=Path, default=ROOT.parent / "kids-colouring-themes")
    args = args.parse_args()
    if not (args.repo / "index.json").exists():
        sys.exit(f"{args.repo} is not a clone of the themes repo")
    new = sorted(f for f in args.folder.iterdir() if f.suffix in (".mp3", ".wav"))
    if not new:
        sys.exit("no .mp3 or .wav files there")
    target = args.repo / "music"
    target.mkdir(exist_ok=True)
    for f in new:
        name = re.sub(r"^\d+-", "", f.stem)
        if not re.fullmatch(r"[a-z0-9-]+", name):
            sys.exit(f"{f.name}: only small letters, digits and - in the name")
        seconds, gain, level = convert(f, target / f"{name}.m4a")
        print(f"{name}: {seconds:.0f} s, {gain:+.1f} dB, now {level} LUFS")
    index = args.repo / "music.json"
    old = json.loads(index.read_text(encoding="utf-8")) if index.exists() else {"version": 0, "replaces": []}
    files = {f.name: hashlib.sha256(f.read_bytes()).hexdigest() for f in sorted(target.glob("*.m4a"))}
    pack = {"version": old["version"] + 1, "files": files, "replaces": sorted({*old["replaces"], *args.replaces})}
    index.write_text(json.dumps(pack, indent=2) + "\n", encoding="utf-8", newline="\n")
    print(f"version {pack['version']}, {len(files)} tracks, {sum(f.stat().st_size for f in target.glob('*.m4a')) / 1e6:.1f} MB, "
          f"older tracks off: {pack['replaces']}")


if __name__ == "__main__":
    main()
