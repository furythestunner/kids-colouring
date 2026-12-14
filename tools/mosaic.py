"""Turns a theme into a mosaic theme: wavy lines run across every sheet, so tap fill gets many small areas.

Run:
  uv run --with pillow --with numpy python -I tools/mosaic.py --src <theme folder> --out <themes folder> [--id mozaik-starter] [--name "Mozaik"] [--group basic] [--family Disney]

--src is a theme folder with theme.json (built-in, or one made by make_theme.py).
--out is the folder that gets the new theme folder (--id is its name). The source stays as it is.
The wavy lines have the same width as the figure's own lines. The same sheet always gets the same lines.
"""
import argparse
import json
import math
import random
import zlib
from pathlib import Path

from PIL import Image, ImageDraw

LINE = 9          # px, close to the figure lines
CELL = 230        # px, target size of one mosaic cell on a 2048 px sheet
THUMB = 480


def wave(draw, p0, p1, rng, width, steps=160):
    """One long wavy line from p0 to p1, drawn as a smooth chain of points."""
    (x0, y0), (x1, y1) = p0, p1
    dx, dy = x1 - x0, y1 - y0
    length = math.hypot(dx, dy)
    nx, ny = -dy / length, dx / length
    amp = rng.uniform(0.25, 0.45) * CELL
    freq = rng.uniform(0.8, 1.2) * length / (CELL * 3.2)   # about one smooth bend per 3 cells
    freq2 = freq * rng.uniform(1.8, 2.2)
    ph, ph2 = rng.uniform(0, 6.28), rng.uniform(0, 6.28)
    pts = []
    for i in range(steps + 1):
        t = i / steps
        off = amp * (math.sin(t * freq * 2 * math.pi + ph) + 0.18 * math.sin(t * freq2 * 2 * math.pi + ph2))
        pts.append((x0 + dx * t + nx * off, y0 + dy * t + ny * off))
    draw.line(pts, fill=(0, 0, 0, 255), width=width, joint="curve")
    r = width / 2
    for x, y in (pts[0], pts[-1]):
        draw.ellipse([x - r, y - r, x + r, y + r], fill=(0, 0, 0, 255))


def mosaic(img: Image.Image, seed: int) -> Image.Image:
    rng = random.Random(seed)
    w, h = img.size
    scale = w / 2048 if w >= h else h / 2048
    width = max(5, round(LINE * scale))
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    cell = CELL * scale
    margin = cell
    # Two families of long lines, one running across, one down; each pushed out past the page edge.
    for horizontal in (True, False):
        span, other = (h, w) if horizontal else (w, h)
        n = max(3, round(span / cell))
        for i in range(n):
            pos = (i + rng.uniform(0.2, 0.8)) * span / n
            tilt = rng.uniform(-0.12, 0.12) * other
            a, b = -margin, other + margin
            if horizontal:
                wave(d, (a, pos - tilt), (b, pos + tilt), rng, width)
            else:
                wave(d, (pos - tilt, a), (pos + tilt, b), rng, width)
    # The wavy lines go under the figure's own lines, so the figure stays clear.
    out = Image.new("RGBA", img.size, (0, 0, 0, 0))
    out.alpha_composite(layer)
    out.alpha_composite(img.convert("RGBA"))
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--src", required=True, type=Path)
    ap.add_argument("--out", required=True, type=Path)
    ap.add_argument("--id", default=None)
    ap.add_argument("--name", default="Mozaik")
    ap.add_argument("--group", default=None, help="basic or characters (default: same as the source)")
    ap.add_argument("--family", default=None)
    a = ap.parse_args()

    src = json.loads((a.src / "theme.json").read_text(encoding="utf-8"))
    new_id = a.id or f"mozaik-{src['id']}"
    dst = a.out / new_id
    dst.mkdir(parents=True, exist_ok=True)

    sheets = []
    for s in src["sheets"]:
        img = Image.open(a.src / s["image"]).convert("RGBA")
        sid = f"{new_id}-{s['id']}"
        out = mosaic(img, zlib.crc32(sid.encode()))
        out.save(dst / f"{sid}.png")
        thumb = Image.new("RGBA", out.size, (255, 255, 255, 255))
        thumb.alpha_composite(out)
        thumb.thumbnail((THUMB, THUMB))
        thumb.convert("RGB").save(dst / f"{sid}-thumb.png")
        entry = {"id": sid, "image": f"{sid}.png", "thumb": f"{sid}-thumb.png"}
        if s.get("barrier"):
            (dst / f"{sid}-barrier.png").write_bytes((a.src / s["barrier"]).read_bytes())
            entry["barrier"] = f"{sid}-barrier.png"
        # Colour maps do not carry over: the new small areas have no character colours.
        sheets.append(entry)
        print("made", sid)

    manifest = {"id": new_id, "name": a.name, "cover": sheets[0]["thumb"], "sheets": sheets}
    group = a.group or src.get("group")
    if group:
        manifest["group"] = group
    if a.family or src.get("family"):
        manifest["family"] = a.family or src.get("family")
    (dst / "theme.json").write_text(json.dumps(manifest, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print("wrote", dst / "theme.json")


if __name__ == "__main__":
    main()
