#!/usr/bin/env python3
"""Put a book that reads itself aloud (Model/AudioBook.swift) into a clone of the PRIVATE themes repo.

    python3 tools/publish_book.py <id> "<title>" <sound.mp3> "0,89.0,189.0" <page 1.jpg> <page 2.jpg> ... [--series "<folder>"] [--repo ../kids-colouring-themes]

The numbers are the second of the recording where each page comes. Writes books/<id>/ and raises the version in books.json,
so the app downloads the book again. Nothing is pushed: commit on a branch and open the pull request there.
Look at every picture at full size first. The stories are private: never put them into this public repo.
"""
import argparse
import hashlib
import json
import re
import shutil
import sys
from pathlib import Path


def main():
    args = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    args.add_argument("id")
    args.add_argument("title")
    args.add_argument("sound", type=Path)
    args.add_argument("starts")
    args.add_argument("pictures", type=Path, nargs="+")
    args.add_argument("--series", help='the folder on the stories tab, by its title; "" takes the book out of its folder. Left out: a book keeps the one it has')
    args.add_argument("--repo", type=Path, default=Path(__file__).resolve().parent.parent.parent / "kids-colouring-themes")
    args = args.parse_args()
    starts = [float(s) for s in args.starts.split(",")]
    if len(starts) != len(args.pictures) or starts != sorted(starts) or starts[0] != 0:
        sys.exit("one start for each picture, from 0 upwards")
    if not re.fullmatch(r"[a-z0-9][a-z0-9_-]{0,63}", args.id):
        sys.exit("the id: small letters without accents, digits, - and _")
    if not (args.repo / "index.json").exists():
        sys.exit(f"{args.repo} is not a clone of the themes repo")

    missing = [str(p) for p in [args.sound, *args.pictures] if not p.is_file()]
    if missing:
        sys.exit(f"not found: {missing}")

    index = args.repo / "books.json"
    books = json.loads(index.read_text(encoding="utf-8"))["books"] if index.exists() else []
    old = next((b for b in books if b["id"] == args.id), None)
    folder = args.repo / "books" / args.id
    names = [f"page-{n}{p.suffix.lower()}" for n, p in enumerate(args.pictures, 1)]
    sound = "sound" + args.sound.suffix.lower()
    # Read first: the new files may come from the old folder of the book.
    data = {name: source.read_bytes() for source, name in zip([args.sound, *args.pictures], [sound, *names])}
    shutil.rmtree(folder, ignore_errors=True)
    folder.mkdir(parents=True)
    for name, content in data.items():
        (folder / name).write_bytes(content)
    book = {"id": args.id, "title": args.title, "version": old["version"] + 1 if old else 1, "sound": sound,
            "pages": [{"picture": n, "start": s} for n, s in zip(names, starts)],
            "files": {f.name: hashlib.sha256(f.read_bytes()).hexdigest() for f in sorted(folder.iterdir())}}
    series = old.get("series") if args.series is None and old else args.series
    if series:
        book["series"] = series
    books = [book if b["id"] == args.id else b for b in books] if old else [*books, book]
    index.write_text(json.dumps({"books": books}, indent=2, ensure_ascii=False) + "\n", encoding="utf-8", newline="\n")
    print(f"{args.id}: version {book['version']}, {len(names)} pages, {sum(f.stat().st_size for f in folder.iterdir()) / 1e6:.1f} MB")


if __name__ == "__main__":
    main()
