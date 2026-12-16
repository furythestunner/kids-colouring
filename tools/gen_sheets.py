"""Makes colouring sheets with Gemini from short prompts, then runs them through the sheet quality tool.

The key is read from the environment variable GEMINI_API_KEY. It is never written to a file or printed.
In a cloud session whose environment holds a network secret for generativelanguage.googleapis.com, the proxy adds the
key by itself: leave GEMINI_API_KEY unset and the tool sends no key.

Backend: --backend gemini (default; the free tier has no image quota, billing is needed), --backend cloudflare
(Workers AI, free; needs CLOUDFLARE_ACCOUNT_ID, and the token as a network secret or CLOUDFLARE_API_TOKEN) or
--backend local (FLUX schnell on the PC with stable-diffusion.cpp: free, no daily limit; see generate_local).

Run (one theme):
  uv run --with pillow --with pymupdf --with numpy --with scipy python -I tools/gen_sheets.py \
      --id allatok2 --name "Állatok 2" --prompts prompts.txt --work <scratch folder>

prompts.txt: one idea per line, in English or Hungarian, e.g. "a smiling cat sitting".
  Add "| portrait" or "| landscape" at the end of a line to force the page shape (default: landscape).
  Add "| simple" or "| character" to pick the FLUX prompt template for that line (default: --mode, simple).
    simple: plain subjects, solid black eyes, a simple background. character: white eyes with black pupil, no background.

What it does:
  1. Wraps each idea in a fixed kid-style prompt (thick black outline, white page, no text, big closed shapes).
  2. Calls the Gemini image model (--model, default below) and saves the raw picture to <work>/inbox/<id>/NN.png.
  3. Builds the theme with make_theme.py and runs sheet_quality.py fix on it.
  4. A sheet that ends as LOOK is generated again, up to --tries times in all (default 3).
  5. Writes <work>/out/<id>/ (the theme), <work>/report/ (report.md, contact.png).
Nothing is published. The result goes to the private themes repo by hand (tools/publish_themes.py).

Do not put copyrighted characters in the ideas for a theme that will be published.
Character mode: FLUX knows few characters by name, so write the look after the name, e.g.
"Bluey, a blue heeler puppy with a dark blue back, cream muzzle and long tail".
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
# FLUX schnell has no negative prompt (cfg 1.0), so every rule is written as a positive "draw X" sentence.
# Two modes (Balázs, 2026-12-16): "simple" for animals, vehicles and other plain subjects; "character" for cartoon
# characters. Pick one per line in prompts.txt ("| character") or for all lines with --mode.
COMMON = (
    "Colouring book page for a toddler. Pure white paper. One very thick, even, smooth black marker outline, "
    "thicker than any detail, the same width everywhere. Only a few big closed shapes, like a sticker. "
    "Every shape is filled with plain white, large areas such as ears, body and dress stay white, never black and never grey. No shading, no colour, no hatching, no patterns. "
    "Any whiskers are a few thick short lines. No fur tufts, no sparkles, no tiny details, no necklaces, no extra decorations that the subject does not need, "
    "no text, no letters, no logos, no border. "
    "Every line is joined to the next one, no gap, no loose line ends. Lines never overlap or touch to leave thin slivers. "
    "The whole subject, feet and hem included, is drawn complete inside the page with a white margin, "
    "no line runs off the page edge, no straight cut-off lines. "
)
STYLES = {
    # Plain subjects: there is little to draw, so a simple background fills the page. Solid black eyes and nose are fine.
    "simple": (
        COMMON + "Subject: {idea}. The subject fills about 70 percent of the page. "
        "Animals have two solid black filled round dots as eyes and a solid black nose; never a smiling line as an eye. "
        "Vehicles and objects have no eyes and no face, no bolts, no grille, no window panes. "
        "Background: {background}, all simple big shapes."
    ),
    # Cartoon characters: recognisable face, no background. The eye is white inside, with a black pupil and a closed
    # outline, so the child cannot colour it (the sheet tools keep the eye white, see sheet_standard.py).
    # FLUX does not know the characters well: describe the look next to the name in prompts.txt.
    "character": (
        COMMON + "Subject: {idea}, full body, in the original cartoon look, easy to recognise. "
        "Each eye is a large round white oval with a thick closed outline and one big solid black pupil inside, "
        "no eyelashes, no sparkle highlight, the eye is not split into parts. Nose and mouth are simple thick shapes. "
        "The head is a separate shape from the body, with a clear closed line between them; "
        "hair is one big shape, braids and curls are drawn inside it as big shapes, not as many thin strands. The dress is one big shape. "
        "No background, no ground, nothing else on the page."
    ),
}
CF_STYLE = STYLES["simple"]  # kept for older callers


# Simple mode: the background changes from sheet to sheet (Balázs, 2026-12-16: sun, cloud and ground were all alike).
# The sheet number picks one, so a theme gets a mix and a re-run gives the same pictures.
BACKGROUNDS = (
    "a ground line, a big round sun in the top left corner and one big cloud on the right",
    "a ground line, two big fluffy clouds and a big flying bird far above the subject",
    "a gentle big hill behind the subject, a big sun peeking over the hill and a big round tree on the left",
    "a ground line, a big flower on each side of the subject and a big cloud in the top right corner",
    "a wavy ground line, a big crescent moon and three big stars in the sky",
    "a ground line, one big round tree on the right, a big butterfly in the air and a small cloud",
    "two big hills behind the subject, a big sun in the top right corner and a big rainbow arc",
    "a ground line, a big house far behind on the left and a big cloud on the right",
)


def build_prompt(idea: str, mode: str = "simple", index: int = 0) -> str:
    return STYLES[mode].format(idea=idea, background=BACKGROUNDS[index % len(BACKGROUNDS)])


def generate_cloudflare(idea: str, model: str, key: str, mode: str = "simple", index: int = 0) -> Image.Image:
    """Cloudflare Workers AI (free 10,000 neurons a day). The token is CLOUDFLARE_API_TOKEN, or the proxy adds it.
    The account id (not a secret) is CLOUDFLARE_ACCOUNT_ID. FLUX makes square pictures; the page shape is not set."""
    account = os.environ.get("CLOUDFLARE_ACCOUNT_ID", "").strip()
    if not account:
        sys.exit("Set CLOUDFLARE_ACCOUNT_ID (the account id is not a secret).")
    token = os.environ.get("CLOUDFLARE_API_TOKEN", "").strip()
    body = {"prompt": build_prompt(idea, mode, index), "steps": 8}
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


LOCAL_FILES = {  # file names inside <sd dir>/models, as the spike on the PC used them (2026-12-15)
    "diffusion": "flux1-schnell-Q4_K_S.gguf", "vae": "ae.safetensors",
    "clip_l": "clip_l.safetensors", "t5xxl": "t5xxl_fp8_e4m3fn.safetensors"}


def generate_local(idea: str, sd_dir: Path, size: int, threads: int, mode: str = "simple", index: int = 0) -> Image.Image:
    """FLUX schnell on this PC with stable-diffusion.cpp (Vulkan, AMD or any GPU; no ROCm). Free, no daily limit.
    <sd dir>/bin/sd-cli(.exe) and <sd dir>/models/ hold the program and the model files (LOCAL_FILES).
    About 47 s a 768 px picture on an RX 9070 XT. It runs at below-normal priority so the PC stays usable."""
    exe = next((p for p in (sd_dir / "bin" / "sd-cli.exe", sd_dir / "bin" / "sd-cli") if p.exists()), None)
    if exe is None:
        sys.exit(f"sd-cli not found in {sd_dir / 'bin'} (set --sd-dir or SD_DIR).")
    models = sd_dir / "models"
    out = sd_dir / "_last.png"
    out.unlink(missing_ok=True)
    cmd = [str(exe), "--diffusion-model", str(models / LOCAL_FILES["diffusion"]), "--vae", str(models / LOCAL_FILES["vae"]),
           "--clip_l", str(models / LOCAL_FILES["clip_l"]), "--t5xxl", str(models / LOCAL_FILES["t5xxl"]),
           "-p", build_prompt(idea, mode, index), "--cfg-scale", "1.0", "--sampling-method", "euler", "--steps", "4",
           "-W", str(size), "-H", str(size), "-t", str(threads), "-o", str(out)]
    flags = getattr(subprocess, "BELOW_NORMAL_PRIORITY_CLASS", 0) if os.name == "nt" else 0
    r = subprocess.run(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, text=True, creationflags=flags)
    if r.returncode != 0 or not out.exists():
        raise RuntimeError(f"sd-cli failed for '{idea}': exit {r.returncode} {r.stderr.strip()[-200:]}")
    return Image.open(out).convert("RGB")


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
    ap.add_argument("--backend", choices=("gemini", "cloudflare", "local"), default="gemini")
    ap.add_argument("--model", default=None, help="default: gemini-2.5-flash-image or the Cloudflare FLUX model")
    ap.add_argument("--mode", choices=sorted(STYLES), default="simple",
                    help="FLUX prompt template for lines without a mode tag: simple (plain subjects, with background) or character")
    ap.add_argument("--tries", type=int, default=3)
    ap.add_argument("--sd-dir", type=Path, default=Path(os.environ.get("SD_DIR", "_sd-test")),
                    help="local backend: folder with bin/ and models/ (default: env SD_DIR or _sd-test)")
    ap.add_argument("--size", type=int, default=768, help="local backend: picture side in pixels")
    ap.add_argument("--threads", type=int, default=6, help="local backend: CPU threads (fewer keeps the PC responsive)")
    args = ap.parse_args()
    key = api_key()
    model = args.model or (MODEL if args.backend == "gemini" else CF_MODEL)
    if args.backend == "local":
        model = "flux1-schnell-Q4_K_S (local)"

    ideas = []
    for line in args.prompts.read_text(encoding="utf-8").splitlines():
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        idea, *tags = [t.strip().lower() for t in line.split("|")]
        shape = next((t for t in tags if t in ("portrait", "landscape")), "landscape")
        mode = next((t for t in tags if t in STYLES), args.mode)
        ideas.append((idea, shape, mode))

    inbox = args.work / "inbox" / args.id
    inbox.mkdir(parents=True, exist_ok=True)
    for old in inbox.iterdir():
        old.unlink()
    todo = list(range(len(ideas)))
    for attempt in range(1, args.tries + 1):
        for i in todo:
            try:
                if args.backend == "gemini":
                    img = generate(*ideas[i][:2], model, key)
                elif args.backend == "cloudflare":
                    img = generate_cloudflare(ideas[i][0], model, key, ideas[i][2], i)
                else:
                    img = generate_local(ideas[i][0], args.sd_dir, args.size, args.threads, ideas[i][2], i)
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
