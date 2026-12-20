"""Copies cleaned themes from themes-private/ into the private themes repo and pushes them.

Run: uv run --with pillow --with numpy --with scipy python -I tools/publish_themes.py [--allow <sheet id> ...]

Before a changed theme goes out, tools/sheet_floodcheck.py fills every sheet the way the app does. A theme with a
LEAK sheet (one tap on the paper paints part of the figure) is not published; the other themes still are.
--allow <sheet id> lets one known sheet through anyway (only when Balázs said so for that sheet).

The app reads index.json from the private repo kids-colouring-themes. Each theme has a version
number; it goes up whenever the theme's files change, and the app then downloads that theme again.
"""
import argparse
import hashlib
import json
import shutil
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import sheet_floodcheck as fc  # noqa: E402

HERE = Path(__file__).resolve().parent.parent
SRC = HERE / "themes-private"
CLONE = HERE.parent / "kids-colouring-themes"


def theme_hash(folder: Path) -> str:
    h = hashlib.sha256()
    for f in sorted(p for p in folder.rglob("*") if p.is_file()):
        h.update(f.relative_to(folder).as_posix().encode())
        h.update(f.read_bytes())
    return h.hexdigest()[:16]


def run(*cmd):
    print("$", " ".join(cmd))
    subprocess.run(cmd, cwd=CLONE, check=True)


def leaking_sheets(folder: Path, allow: set[str]) -> list[str]:
    """Sheets of the theme that fail the flood-fill gate, minus the allowed ones."""
    bad = []
    for sid, res in fc.check_theme(folder):
        if res["status"] == "LEAK":
            note = " (allowed with --allow)" if sid in allow else ""
            print(f"  LEAK {sid}: {res['leak']:.1%} of the sheet fills with the paper{note}")
            if sid not in allow:
                bad.append(sid)
    return bad


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--allow", action="append", default=[], help="sheet id that may pass the flood-fill gate")
    allow = set(p.parse_args().allow)
    refused = []
    index_path = CLONE / "index.json"
    old = {t["id"]: t for t in json.loads(index_path.read_text(encoding="utf-8"))["themes"]} if index_path.exists() else {}
    themes = []
    for folder in sorted(p for p in SRC.iterdir() if p.is_dir()):
        manifest = json.loads((folder / "theme.json").read_text(encoding="utf-8"))
        if not manifest.get("sheets"):
            continue
        digest = theme_hash(folder)
        prev = old.get(manifest["id"])
        if not prev or prev.get("hash") != digest:
            print(f"{manifest['id']}: flood-fill check")
            bad = leaking_sheets(folder, allow)
            if bad:
                refused.append(f"{manifest['id']} ({', '.join(bad)})")
                if prev:
                    themes.append(prev)
                continue
        version = prev["version"] if prev and prev.get("hash") == digest else (prev["version"] + 1 if prev else 1)
        dest = CLONE / "themes" / manifest["id"]
        if not prev or prev.get("hash") != digest:
            shutil.rmtree(dest, ignore_errors=True)
            shutil.copytree(folder, dest)
            print(f"{manifest['id']}: version {version} ({len(manifest['sheets'])} sheets)")
        themes.append({"id": manifest["id"], "name": manifest["name"], "version": version, "hash": digest})
    # Themes removed here stay listed, so the app keeps them (agreed rule).
    for tid, entry in old.items():
        if not any(t["id"] == tid for t in themes):
            themes.append(entry)
    index_path.write_text(json.dumps({"themes": themes}, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    run("git", "add", "-A")
    if subprocess.run(["git", "diff", "--cached", "--quiet"], cwd=CLONE).returncode == 0:
        print("No changes.")
    else:
        run("git", "commit", "-q", "-m", "Update themes")
        run("git", "push", "-q")
    if refused:
        print("NOT PUBLISHED, the fill leaks: " + "; ".join(refused))
        print("Fix the sheets (or drop them from theme.json) and run this again. Pictures: tools/sheet_floodcheck.py --out")
        sys.exit(1)


if __name__ == "__main__":
    main()
