"""Makes colouring sheets with Gemini from short prompts, then runs them through the sheet quality tool.

The key is read from the environment variable GEMINI_API_KEY. It is never written to a file or printed.
In a cloud session whose environment holds a network secret for generativelanguage.googleapis.com, the proxy adds the
key by itself: leave GEMINI_API_KEY unset and the tool sends no key.

Backend: --backend gemini (default; the free tier has no image quota, billing is needed) or --backend cloudflare
(Workers AI, free; needs CLOUDFLARE_ACCOUNT_ID, and the token as a network secret or CLOUDFLARE_API_TOKEN).

Run (one theme):
  uv run --with pillow --with pymupdf --with numpy --with scipy python -I tools/gen_sheets.py \
      --id allatok2 --name "Állatok 2" --prompts prompts.txt --work <scratch folder>

prompts.txt: one idea per line, in English or Hungarian, e.g. "a smiling cat sitting".
  Add "| portrait" or "| landscape" at the end of a line to force the page shape (default: landscape).

What it does:
  1. Wraps each idea in a fixed kid-style prompt (thick black outline, white page, no text, big closed shapes).
  2. Calls the Gemini image model (--model, default below) and saves the raw picture to <work>/inbox/<id>/NN.png.
  3. Builds the theme with make_theme.py and runs sheet_quality.py fix on it.
  4. A sheet that ends as LOOK is generated again, up to --tries times in all (default 3).
  5. Writes <work>/out/<id>/ (the theme), <work>/report/ (report.md, contact.png).
Nothing is published. The result goes to the private themes repo by hand (tools/publish_themes.py).

Do not put copyrighted characters in the ideas for a theme that will be published.
"""
import argparse
import base64
import io
import json
import os
import subprocess
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path

from PIL import Image

HERE = Path(__file__).resolve().parent
MODEL = "gemini-2.5-flash-image"
URL = "https://generativelanguage.googleapis.com/v1beta/models/{model}:generateContent"

STYLE = (
    "Colouring book page for a 3 to 5 year old child. Subject: {idea}. "
    "Pure black outline drawing on a pure white background. Thick, even, smooth lines (about 6 pixels at 1000 pixels wide). "
    "Every shape is fully closed, so no gap in any line. Few, big shapes: at most about 25 areas to colour. "
    "Simple, cute, friendly, rounded. The subject is centred and fills most of the page, with a white margin. "
    "No text, no letters, no numbers, no signature, no watermark. No shading, no grey, no fill, no hatching, no colour, no border or frame."
)


def api_key() -> str:
    return os.environ.get("GEMINI_API_KEY", "").strip()  # empty: the proxy may add the key (network secret)


CF_URL = "https://api.cloudflare.com/client/v4/accounts/{account}/ai/run/{model}"
CF_MODEL = "@cf/black-forest-labs/flux-1-schnell"


# FLUX ignores "no detail" in long prompts and draws thin, busy lines; a short, blunt prompt works better.
CF_STYLE = (
    "Very simple colouring book page for a toddler: {idea}. Bold thick black outline, white background. "
    "Only a few big closed shapes. No whiskers, no fur, no patterns, no stripes, no hatching, no small details. "
    "No text, no letters, no shading, no grey, no colour. Whole subject centred, white margin."
)


def generate_cloudflare(idea: str, model: str, key: str) -> Image.Image:
    """Cloudflare Workers AI (free 10,000 neurons a day). The token is CLOUDFLARE_API_TOKEN, or the proxy adds it.
    The account id (not a secret) is CLOUDFLARE_ACCOUNT_ID. FLUX makes square pictures; the page shape is not set."""
    account = os.environ.get("CLOUDFLARE_ACCOUNT_ID", "").strip()
    if not account:
        sys.exit("Set CLOUDFLARE_ACCOUNT_ID (the account id is not a secret).")
    token = os.environ.get("CLOUDFLARE_API_TOKEN", "").strip()
    body = {"prompt": CF_STYLE.format(idea=idea), "steps": 8}
    req = urllib.request.Request(CF_URL.format(account=account, model=model), data=json.dumps(body).encode(),
                                 headers={"Content-Type": "application/json", **({"Authorization": f"Bearer {token}"} if token else {})})
    last = None
    for wait in (0, 5, 20):
        time.sleep(wait)
        try:
            with urllib.request.urlopen(req, timeout=120) as r:
                data = json.load(r)
        except urllib.error.HTTPError as e:
            last = f"HTTP {e.code}"
            if e.code in (400, 401, 403, 404):
                break
            continue
        except OSError as e:
            last = type(e).__name__
            continue
        img = (data.get("result") or {}).get("image")
        if img:
            return Image.open(io.BytesIO(base64.b64decode(img))).convert("RGB")
        last = "no image in the answer"
    raise RuntimeError(f"Cloudflare failed for '{idea}': {last}")


def generate(idea: str, shape: str, model: str, key: str) -> Image.Image:
    prompt = STYLE.format(idea=idea) + (" Portrait page (taller than wide)." if shape == "portrait" else " Landscape page (wider than tall).")
    body = {"contents": [{"parts": [{"text": prompt}]}],
            "generationConfig": {"responseModalities": ["IMAGE"]}}
    req = urllib.request.Request(URL.format(model=model), data=json.dumps(body).encode(),
                                 headers={"Content-Type": "application/json", **({"x-goog-api-key": key} if key else {})})
    last = None
    for wait in (0, 5, 20):
        time.sleep(wait)
        try:
            with urllib.request.urlopen(req, timeout=120) as r:
                data = json.load(r)
        except urllib.error.HTTPError as e:
            last = f"HTTP {e.code}"  # the body may echo the request, so it is not printed
            if e.code in (400, 401, 403, 404):
                break
            continue
        except OSError as e:
            last = type(e).__name__
            continue
        for cand in data.get("candidates", []):
            for part in cand.get("content", {}).get("parts", []):
                inline = part.get("inlineData") or part.get("inline_data")
                if inline:
                    return Image.open(io.BytesIO(base64.b64decode(inline["data"]))).convert("RGB")
        last = "no image in the answer (" + str(data.get("promptFeedback", {}).get("blockReason", "no reason")) + ")"
    raise RuntimeError(f"Gemini failed for '{idea}': {last}")


def run_quality(work: Path, theme_id: str, name: str) -> list:
    out = work / "out"
    for sub in ("out", "report"):
        (work / sub).mkdir(exist_ok=True)
    py = [sys.executable, "-I"]
    subprocess.run(py + [str(HERE / "make_theme.py"), "--src", str(work / "inbox" / theme_id), "--id", theme_id,
                         "--name", name, "--out", str(out)], check=True, stdout=subprocess.DEVNULL)
    subprocess.run(py + [str(HERE / "sheet_quality.py"), "fix", "--theme", str(out / theme_id),
                         "--out", str(work / "report")], check=True, stdout=subprocess.DEVNULL)
    return json.loads((work / "report" / "report.json").read_text(encoding="utf-8"))


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--id", required=True)
    ap.add_argument("--name", required=True)
    ap.add_argument("--prompts", required=True, type=Path)
    ap.add_argument("--work", required=True, type=Path)
    ap.add_argument("--backend", choices=("gemini", "cloudflare"), default="gemini")
    ap.add_argument("--model", default=None, help="default: gemini-2.5-flash-image or the Cloudflare FLUX model")
    ap.add_argument("--tries", type=int, default=3)
    args = ap.parse_args()
    key = api_key()
    model = args.model or (MODEL if args.backend == "gemini" else CF_MODEL)

    ideas = []
    for line in args.prompts.read_text(encoding="utf-8").splitlines():
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        idea, _, shape = line.partition("|")
        ideas.append((idea.strip(), shape.strip().lower() or "landscape"))

    inbox = args.work / "inbox" / args.id
    inbox.mkdir(parents=True, exist_ok=True)
    for old in inbox.iterdir():
        old.unlink()
    todo = list(range(len(ideas)))
    for attempt in range(1, args.tries + 1):
        for i in todo:
            try:
                img = (generate(*ideas[i], model, key) if args.backend == "gemini"
                       else generate_cloudflare(ideas[i][0], model, key))
                img.save(inbox / f"{i + 1:02d}.png")
                print(f"sheet {i + 1} try {attempt}: generated")
            except RuntimeError as e:
                print(e)
                if not (inbox / f"{i + 1:02d}.png").exists():
                    continue
        files = sorted(inbox.glob("*.png"))
        if not files:
            sys.exit("No sheet was generated.")
        report = run_quality(args.work, args.id, args.name)
        # make_theme numbers sheets by sorted file name, so the report order is the file order
        # a missing colour map is expected here (colours are a later step), so it does not count
        todo = [int(f.stem) - 1 for f, r in zip(files, report)
                if any(not l.startswith("no colour map") for l in r["look"])]
        todo += [i for i in range(len(ideas)) if not (inbox / f"{i + 1:02d}.png").exists()]
        todo = sorted(set(todo))
        print(f"after try {attempt}: {len(todo)} sheet(s) to generate again")
        if not todo:
            break
    print(f"Done. Theme: {args.work / 'out' / args.id}  Report: {args.work / 'report' / 'report.md'}")


if __name__ == "__main__":
    main()
