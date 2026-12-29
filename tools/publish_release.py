"""Publishes a built .ipa to the public AltStore feed (kids-colouring-releases).

Run: uv run python -I tools/publish_release.py --ipa dist/Colouring-5.ipa [--notes "What changed"] [--skip-existing]
In GitHub Actions: .github/workflows/release.yml runs it after a green build on main.

1. Reads version, build and privacy keys from the app's Info.plist inside the .ipa.
2. Creates a GitHub release v<version>-<build> in the releases repo with the .ipa attached.
3. Adds the version at the top of apps.json, commits and pushes.
The .ipa must hold no private themes: the script refuses one with a Themes folder other than 'hazi', 'vad', 'viz', 'jarmu', 'gyumi', 'otthon', 'kert', 'kabala', 'hazi-mozaik' or 'hazi-rejtett-mozaik' (the built-in sheets; the last two are mosaics, made by tools/mosaic.py and tools/hidden_mosaic.py).
"""
import argparse
import datetime as dt
import json
import os
import plistlib
import subprocess
import zipfile
from pathlib import Path

REPO = "furythestunner/kids-colouring-releases"
HERE = Path(__file__).resolve().parent.parent
# In GitHub Actions the workflow clones the releases repo and sets RELEASES_CLONE.
CLONE = Path(os.environ.get("RELEASES_CLONE") or HERE.parent / "kids-colouring-releases")
ALLOWED_THEMES = {"hazi", "vad", "viz", "jarmu", "gyumi", "otthon", "kert", "kabala", "hazi-mozaik", "hazi-rejtett-mozaik"}  # both mosaics: made from the first 12 hazi sheets


def read_ipa(ipa: Path):
    with zipfile.ZipFile(ipa) as z:
        names = z.namelist()
        plist_name = next(n for n in names if n.count("/") == 2 and n.endswith(".app/Info.plist"))
        info = plistlib.loads(z.read(plist_name))
        themes = {n.split("/")[3] for n in names if "/Themes/" in n and len(n.split("/")) > 4}
    bad = themes - ALLOWED_THEMES
    if bad:
        raise SystemExit(f"Refusing: private themes inside the .ipa: {sorted(bad)}")
    privacy = {k: v for k, v in info.items() if k.endswith("UsageDescription")}
    return info["CFBundleShortVersionString"], info["CFBundleVersion"], info.get("MinimumOSVersion", "17.0"), privacy


def run(*cmd, cwd=None):
    print("$", " ".join(cmd))
    subprocess.run(cmd, cwd=cwd, check=True)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--ipa", required=True, type=Path)
    ap.add_argument("--notes", default="")
    ap.add_argument("--skip-existing", action="store_true",
                    help="Do nothing when the feed already has this build or a newer one (no duplicate publish)")
    args = ap.parse_args()

    ipa = args.ipa.resolve()
    version, build, min_os, privacy = read_ipa(ipa)
    if args.skip_existing:
        known = json.loads((CLONE / "apps.json").read_text(encoding="utf-8"))["apps"][0]["versions"]
        newest = max((int(v["buildVersion"]) for v in known if str(v.get("buildVersion", "")).isdigit()), default=0)
        if build.isdigit() and int(build) <= newest:
            print(f"Skipping build {build}: the feed already has build {newest}.")
            return
    tag = f"v{version}-{build}"
    asset = f"Szinezo-{version}-{build}.ipa"
    staged = CLONE / asset
    staged.write_bytes(ipa.read_bytes())
    try:
        run("gh", "release", "create", tag, str(staged), "--repo", REPO,
            "--title", f"{version} ({build})", "--notes", args.notes or f"Build {build}")
    finally:
        staged.unlink(missing_ok=True)

    feed_path = CLONE / "apps.json"
    feed = json.loads(feed_path.read_text(encoding="utf-8"))
    app = feed["apps"][0]
    app["versions"] = [v for v in app["versions"] if not (v["version"] == version and v["buildVersion"] == build)]
    app["versions"].insert(0, {
        "version": version,
        "buildVersion": build,
        "date": dt.date.today().isoformat(),
        "localizedDescription": args.notes or f"Build {build}",
        "downloadURL": f"https://github.com/{REPO}/releases/download/{tag}/{asset}",
        "size": ipa.stat().st_size,
        "minOSVersion": min_os,
    })
    app["versions"] = app["versions"][:10]
    app["appPermissions"]["privacy"] = privacy
    feed_path.write_text(json.dumps(feed, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")

    run("git", "add", "apps.json", cwd=CLONE)
    run("git", "commit", "-q", "-m", f"Release {version} ({build})", cwd=CLONE)
    run("git", "push", "-q", cwd=CLONE)
    print(f"Published {tag}: {app['versions'][0]['downloadURL']}")


if __name__ == "__main__":
    main()
