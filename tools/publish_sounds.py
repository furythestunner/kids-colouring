#!/usr/bin/env python3
"""Put the ElevenLabs sound effects (Model/SoundPack.swift) into a clone of the PRIVATE themes repo.

    python3 tools/publish_sounds.py <folder with the .wav files> [--repo ../kids-colouring-themes]

A file named like a sound that is there already replaces it; the other sounds stay. Raises the version in sounds.json, so
the app downloads them again. Nothing is pushed: commit on a branch and open the pull request there. The ElevenLabs terms
forbid sharing the sounds as separate files: never put them into this public repo.
"""
import argparse
import hashlib
import json
import re
import shutil
import sys
import wave
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def main():
    args = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    args.add_argument("folder", type=Path)
    args.add_argument("--repo", type=Path, default=ROOT.parent / "kids-colouring-themes")
    args = args.parse_args()
    if not (args.repo / "index.json").exists():
        sys.exit(f"{args.repo} is not a clone of the themes repo")
    swift = (ROOT / "Colouring/Model/SoundPack.swift").read_text(encoding="utf-8")
    cases = "\n".join(line for line in swift.split("var url")[0].splitlines() if line.strip().startswith("case "))
    known = set(re.findall(r'"([a-z0-9_]+)"', cases)) | {"scratch"} | {f"dot_{i}" for i in range(20)}
    new = sorted(args.folder.glob("*.wav"))
    unknown = [f.name for f in new if f.stem not in known]
    if not new or unknown:
        sys.exit(f"the app does not know these sounds: {unknown}" if unknown else "no .wav files there")
    target = args.repo / "sounds"
    target.mkdir(exist_ok=True)
    for f in new:
        with wave.open(str(f)) as w:
            if w.getnchannels() != 1 or w.getsampwidth() != 2:
                sys.exit(f"{f.name}: must be mono, 16 bit")
        shutil.copyfile(f, target / f.name)
    index = args.repo / "sounds.json"
    version = json.loads(index.read_text(encoding="utf-8"))["version"] + 1 if index.exists() else 1
    files = {f.name: hashlib.sha256(f.read_bytes()).hexdigest() for f in sorted(target.glob("*.wav"))}
    index.write_text(json.dumps({"version": version, "files": files}, indent=2) + "\n", encoding="utf-8", newline="\n")
    print(f"version {version}, {len(files)} sounds, {sum(f.stat().st_size for f in target.glob('*.wav')) / 1e6:.1f} MB; "
          f"still missing: {sorted(known - {Path(f).stem for f in files})}")


if __name__ == "__main__":
    main()
