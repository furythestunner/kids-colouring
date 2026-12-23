"""Publishes themes to the private themes repo, only when every picture passes the picture gate.

Run: uv run --with pillow --with numpy --with scipy --with pymupdf --with scikit-image python -I tools/publish_themes.py
     [--clone <private repo>]     the themes repo (default: ../kids-colouring-themes)
     [--in-place]                 cloud session: the themes are edited in the clone itself, on its branch; no push
     [--stamp-all]                only add the gate stamp to every theme whose sheets all verify; no push

Without --in-place: cleaned themes are copied from themes-private/ into the clone, committed and pushed.

Before a changed theme goes out, tools/picture_gate.py runs its script checks and wants a recorded look by eye for
every sheet. The records are in the clone's gate/ folder. A theme that fails is not published; the others still are.
A false alarm goes into the clone's gate/accepted.json (id, rule, hash, reason).

The app reads index.json from the private repo kids-colouring-themes. Each theme has a version number; it goes up
whenever the theme's files change, and the app then downloads that theme again. "gate" is the stamp of the checked
files.
"""
import argparse
import hashlib
import json
import shutil
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import picture_gate as pg  # noqa: E402

HERE = Path(__file__).resolve().parent.parent
SRC = HERE / "themes-private"
CLONE = HERE.parent / "kids-colouring-themes"


def theme_hash(folder: Path) -> str:
    h = hashlib.sha256()
    for f in sorted(p for p in folder.rglob("*") if p.is_file()):
        h.update(f.relative_to(folder).as_posix().encode())
        h.update(f.read_bytes())
    return h.hexdigest()[:16]


def run(clone: Path, *cmd):
    print("$", " ".join(cmd))
    subprocess.run(cmd, cwd=clone, check=True)


def read_index(clone: Path) -> dict:
    path = clone / "index.json"
    return {t["id"]: t for t in json.loads(path.read_text(encoding="utf-8"))["themes"]} if path.exists() else {}


def write_index(clone: Path, themes: list):
    (clone / "index.json").write_text(json.dumps({"themes": themes}, indent=2, ensure_ascii=False) + "\n",
                                      encoding="utf-8", newline="\n")


def theme_folders(src: Path):
    """(folder, theme.json) of every theme with sheets."""
    for folder in sorted(p for p in src.iterdir() if p.is_dir()):
        manifest = json.loads((folder / "theme.json").read_text(encoding="utf-8"))
        if manifest.get("sheets"):
            yield folder, manifest


def stamp_all(clone: Path) -> int:
    records = clone / "gate"
    old = read_index(clone)
    left = []
    for folder, manifest in theme_folders(clone / "themes"):
        tid, entry = manifest["id"], old.get(manifest["id"])
        fails, count = pg.verify_items(pg.sheet_items(folder), records, pg.Base("origin/main", records))
        if not entry or entry.get("hash") != theme_hash(folder):
            fails.append(f"{tid}: index.json is not up to date for these files. Run --in-place first.")
        if fails:
            if entry:
                entry.pop("gate", None)
            left.append(tid)
            for line in fails:
                print("FAIL " + line)
        else:
            entry["gate"] = pg.stamp(folder)
            print(f"{tid}: stamped ({pg.summary(count)})")
    write_index(clone, list(old.values()))
    if left:
        print("NOT STAMPED: " + ", ".join(left))
    return 1 if left else 0


def publish(clone: Path, in_place: bool) -> int:
    records = clone / "gate"
    refused = []
    old = read_index(clone)
    themes = []
    for folder, manifest in theme_folders(clone / "themes" if in_place else SRC):
        tid = manifest["id"]
        digest = theme_hash(folder)
        prev = old.get(tid)
        changed = not prev or prev.get("hash") != digest
        # In place, a theme with a missing or old stamp is checked too: its index.json may be edited by hand.
        if changed or (in_place and prev.get("gate") != pg.stamp(folder)):
            print(f"{tid}: picture gate")
            fails = pg.gate_theme(folder, records)
            if fails:
                for line in fails:
                    print("  FAIL " + line)
                refused.append(tid)
                if prev:
                    themes.append(prev)
                continue
        elif not in_place:
            themes.append(prev)
            continue
        version = prev["version"] + changed if prev else 1
        dest = folder if in_place else clone / "themes" / tid
        if changed and not in_place:
            shutil.rmtree(dest, ignore_errors=True)
            shutil.copytree(folder, dest)
        if changed:
            print(f"{tid}: version {version} ({len(manifest['sheets'])} sheets)")
        themes.append({"id": tid, "name": manifest["name"], "version": version, "hash": digest, "gate": pg.stamp(dest)})
    # Themes removed here stay listed, so the app keeps them (agreed rule).
    for tid, entry in old.items():
        if not any(t["id"] == tid for t in themes):
            themes.append(entry)
    # keep the order of index.json, new themes at the end
    order = list(old)
    themes.sort(key=lambda t: order.index(t["id"]) if t["id"] in order else len(order))
    write_index(clone, themes)
    if not in_place:
        run(clone, "git", "add", "-A")
        if subprocess.run(["git", "diff", "--cached", "--quiet"], cwd=clone).returncode == 0:
            print("No changes.")
        else:
            run(clone, "git", "commit", "-q", "-m", "Update themes")
            run(clone, "git", "push", "-q")
    if refused:
        print("NOT PUBLISHED, the picture gate failed: " + ", ".join(refused))
        print("Repair and look again (.claude/skills/picture-gate), then run this again.")
        return 1
    if in_place:
        print("Done, nothing is pushed. Commit themes/, gate/ and index.json on the branch and open the pull request.")
    return 0


def main() -> int:
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--clone", type=Path, default=CLONE, help="the private themes repo")
    mode = p.add_mutually_exclusive_group()
    mode.add_argument("--in-place", action="store_true", help="check and version the themes in the clone; no push")
    mode.add_argument("--stamp-all", action="store_true", help="stamp every theme whose sheets all verify; no push")
    a = p.parse_args()
    clone = a.clone.resolve()
    try:
        return stamp_all(clone) if a.stamp_all else publish(clone, a.in_place)
    except (pg.BadInput, FileNotFoundError, json.JSONDecodeError, KeyError) as e:
        print(f"bad input: {e}")
        return 2


if __name__ == "__main__":
    sys.exit(main())
