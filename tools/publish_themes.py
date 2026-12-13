"""Copies cleaned themes from themes-private/ into the private themes repo and pushes them.

Run: uv run python -I tools/publish_themes.py

The app reads index.json from the private repo kids-colouring-themes. Each theme has a version
number; it goes up whenever the theme's files change, and the app then downloads that theme again.
"""
import hashlib
import json
import shutil
import subprocess
from pathlib import Path

HERE = Path(__file__).resolve().parent.parent
SRC = HERE / "themes-private"
CLONE = HERE.parent / "kids-colouring-themes"


def theme_hash(folder: Path) -> str:
    h = hashlib.sha256()
    for f in sorted(folder.iterdir()):
        if f.is_file():
            h.update(f.name.encode())
            h.update(f.read_bytes())
    return h.hexdigest()[:16]


def run(*cmd):
    print("$", " ".join(cmd))
    subprocess.run(cmd, cwd=CLONE, check=True)


def main():
    index_path = CLONE / "index.json"
    old = {t["id"]: t for t in json.loads(index_path.read_text(encoding="utf-8"))["themes"]} if index_path.exists() else {}
    themes = []
    for folder in sorted(p for p in SRC.iterdir() if p.is_dir()):
        manifest = json.loads((folder / "theme.json").read_text(encoding="utf-8"))
        if not manifest.get("sheets"):
            continue
        digest = theme_hash(folder)
        prev = old.get(manifest["id"])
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
        return
    run("git", "commit", "-q", "-m", "Update themes")
    run("git", "push", "-q")


if __name__ == "__main__":
    main()
