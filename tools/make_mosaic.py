"""Makes a "mosaic" theme: the same sheets, with curvy lines drawn around the figure.

The lines cut the empty page around the figure into many small areas, so tap fill has lots to colour.
They only go where the page is empty (outside the figure's outline): the figure stays as it is.

Run (the source is theme folders made by make_theme.py or built in; each holds a theme.json):
  uv run --with pillow --with numpy python -I tools/make_mosaic.py --src <theme folder> [--src <another>] --out <themes folder>

Output: <out>/mozaik/ with theme.json (id "mozaik") and one sheet per source sheet.
Same sheet size, so a colour map ("colours" in theme.json) is copied unchanged.
"""
import argparse
import json
import math
import random
from collections import deque
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

INK = 60  # alpha above this counts as ink


def outer_region(ink: np.ndarray) -> np.ndarray:
    """Empty pixels connected to the page border without crossing ink (the page around the figure)."""
    h, w = ink.shape
    free = ~ink
    seen = np.zeros_like(ink)
    queue = deque()
    for x in range(w):
        for y in (0, h - 1):
            if free[y, x] and not seen[y, x]:
                seen[y, x] = True
                queue.append((y, x))
    for y in range(h):
        for x in (0, w - 1):
            if free[y, x] and not seen[y, x]:
                seen[y, x] = True
                queue.append((y, x))
    while queue:
        y, x = queue.popleft()
        for ny, nx in ((y + 1, x), (y - 1, x), (y, x + 1), (y, x - 1)):
            if 0 <= ny < h and 0 <= nx < w and free[ny, nx] and not seen[ny, nx]:
                seen[ny, nx] = True
                queue.append((ny, nx))
    return seen


def wave_lines(size: tuple[int, int], rng: random.Random, spacing: int, width: int) -> Image.Image:
    """Two families of wavy lines, one across and one down, as a white-on-black mask."""
    w, h = size
    mask = Image.new("L", size, 0)
    draw = ImageDraw.Draw(mask)
    for across in (True, False):
        length = w if across else h
        other = h if across else w
        pos = -spacing // 2
        while pos < other + spacing:
            amp = rng.uniform(0.25, 0.45) * spacing
            period = rng.uniform(1.6, 2.8) * spacing
            phase = rng.uniform(0, 2 * math.pi)
            points = []
            for t in range(-20, length + 21, 8):
                off = pos + amp * math.sin(2 * math.pi * t / period + phase)
                points.append((t, off) if across else (off, t))
            draw.line(points, fill=255, width=width, joint="curve")
            pos += spacing * rng.uniform(0.85, 1.15)
    return mask


def mosaic(sheet: Image.Image, rng: random.Random, spacing: int) -> Image.Image:
    rgba = sheet.convert("RGBA")
    alpha = np.array(rgba.split()[3])
    ink = alpha > INK
    outside = outer_region(ink)
    # Line width follows the figure: a thin sheet gets thin lines.
    width = 8
    lines = np.array(wave_lines(rgba.size, rng, spacing, width)) > 127
    # Lines go only on empty page outside the figure; they stop where they meet its outline.
    new = lines & outside & ~ink
    out = np.array(rgba)
    out[new] = (0, 0, 0, 255)
    return Image.fromarray(out)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--src", required=True, type=Path, action="append",
                    help="theme folder with theme.json (repeat for several themes)")
    ap.add_argument("--out", required=True, type=Path)
    ap.add_argument("--id", default="mozaik")
    ap.add_argument("--name", default="Mozaik")
    ap.add_argument("--spacing", type=int, default=300, help="distance between lines in pixels (default 300)")
    ap.add_argument("--seed", type=int, default=7)
    args = ap.parse_args()

    out = args.out / args.id
    out.mkdir(parents=True, exist_ok=True)
    sheets = []
    for src in args.src:
        manifest = json.loads((src / "theme.json").read_text(encoding="utf-8"))
        for info in manifest["sheets"]:
            rng = random.Random(f"{args.seed}/{manifest['id']}/{info['id']}")
            sheet = mosaic(Image.open(src / info["image"]), rng, args.spacing)
            sid = f"{args.id}-{len(sheets) + 1:02d}"
            sheet.save(out / f"{sid}.png")
            thumb = Image.new("RGB", sheet.size, "white")
            thumb.paste(sheet, mask=sheet.split()[3])
            thumb.thumbnail((480, 480), Image.LANCZOS)
            thumb.save(out / f"{sid}-thumb.png")
            entry = {"id": sid, "image": f"{sid}.png", "thumb": f"{sid}-thumb.png",
                     "source": f"{manifest['id']}/{info['id']}"}
            if info.get("colours"):
                entry["colours"] = info["colours"]
            sheets.append(entry)
            print(f"{sid} <- {manifest['id']}/{info['id']}")
    result = {"id": args.id, "name": args.name, "group": "characters",
              "cover": sheets[0]["thumb"] if sheets else "", "sheets": sheets}
    (out / "theme.json").write_text(json.dumps(result, indent=2, ensure_ascii=False), encoding="utf-8")
    print(f"{len(sheets)} sheets -> {out}")


if __name__ == "__main__":
    main()
