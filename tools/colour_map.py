"""Finds the app's colouring areas on a theme's sheets and writes colour maps into theme.json.

The area code follows Colouring/Canvas/RegionMap.swift (walls, 4-connected open areas, tiny areas, growth).

Run:
  uv run --with pillow --with numpy --with scipy python -I tools/colour_map.py areas --theme <theme folder> --out <folder>
  uv run --with pillow --with numpy --with scipy python -I tools/colour_map.py apply --theme <theme folder> --map <map.json> --out <folder>

areas: per sheet writes <id>-areas.json (area label -> sample point, pixels) and <id>-areas.png (tinted areas
  with label numbers, 1400 px on the long side).
apply: map.json is {"<sheet id>": {"<label>": "RRGGBB"}}. Writes "colours": [{"at": [fx, fy], "hex": ...}] into
  those sheets in <theme folder>/theme.json (other sheets and keys stay) and <id>-coloured.png.
"""
import argparse
import colorsys
import json
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage

TINY_SHARE = 3000
REACH = 8
PREVIEW = 1400
MIN_TEXT_PIXELS = 400
FOUR = ndimage.generate_binary_structure(2, 1)


def load_art(path: Path) -> Image.Image:
    return Image.open(path).convert("RGBA")


def load_barrier(folder: Path, sheet: dict):
    """The sheet's invisible fill barrier (black stops the fill), if it has one."""
    return Image.open(folder / sheet["barrier"]).convert("L") if sheet.get("barrier") else None


def compute(art: Image.Image, barrier: Image.Image | None = None, colours: list | None = None,
            for_picture: bool = False) -> dict:
    """Labels as the app builds them (RegionMap.build), plus a sample point per area.

    colours: the sheet's colour map. A very small area with an "eye" point keeps its own label. for_picture (puzzle,
    memory, scratch): every very small area does; see picture_colours. The hair join (joinSameColour) is not done here."""
    w, h = art.size
    n = w * h
    paper = Image.new("RGBA", art.size, (255, 255, 255, 255))
    grey = np.asarray(Image.alpha_composite(paper, art).convert("L"))
    wall = grey < 160
    if barrier is not None:
        wall = wall | (np.asarray(barrier) < 160)
    wide = ndimage.binary_dilation(wall, structure=np.ones((3, 3), bool))
    labels, count = ndimage.label(~wide, structure=FOUR)
    labels = labels.astype(np.int32)
    own = labels.copy()
    sizes = np.bincount(labels.ravel(), minlength=count + 1)
    limit = n // TINY_SHARE
    tiny = np.zeros((h, w), bool)
    if not for_picture and (sizes[1:] >= limit).any():
        small = sizes < limit
        small[0] = False
        for c in colours or []:
            x, y = int(c["at"][0] * w), int(c["at"][1] * h)
            if c.get("eye") and 0 <= x < w and 0 <= y < h:
                small[labels[y, x]] = False
        tiny = small[labels]
        labels[tiny] = 0
    pre = labels.copy()

    # Growth, one ring at a time (4 neighbours); after REACH rings only into tiny pixels.
    ring = 0
    while True:
        only_tiny = ring >= REACH
        zero = labels == 0
        if only_tiny:
            zero &= tiny
        new = np.zeros_like(labels)
        pad = np.pad(labels, 1)
        for nb in (pad[1:-1, :-2], pad[1:-1, 2:], pad[:-2, 1:-1], pad[2:, 1:-1]):
            new = np.where((new == 0) & (nb != 0), nb, new)
        new = np.where(zero, new, 0)
        if not (new != 0).any():
            break
        labels = np.where(new != 0, new, labels)
        ring += 1
    back = tiny & (labels == 0)
    labels[back] = own[back]

    border = np.concatenate([labels[0], labels[-1], labels[:, 0], labels[:, -1]])
    border = border[border != 0]
    background = int(np.bincount(border).argmax()) if border.size else 0

    # Sample point: the open pixel furthest from the edge of its area.
    dist_pre = ndimage.distance_transform_edt(pre > 0)
    dist_own = ndimage.distance_transform_edt(own > 0)
    ids = [int(i) for i in np.unique(labels) if i != 0]
    pixels = np.bincount(labels.ravel(), minlength=count + 1)
    pre_ids = set(int(i) for i in np.unique(pre) if i != 0)
    at = {}
    in_pre = [i for i in ids if i in pre_ids]
    if in_pre:
        for i, p in zip(in_pre, ndimage.maximum_position(dist_pre, pre, in_pre)):
            at[i] = (int(p[1]), int(p[0]))
    rest = [i for i in ids if i not in pre_ids]
    if rest:
        for i, p in zip(rest, ndimage.maximum_position(dist_own, own, rest)):
            at[i] = (int(p[1]), int(p[0]))
    areas = {}
    for i in ids:
        x, y = at[i]
        areas[i] = {"at": [round(x / w, 4), round(y / h, 4)], "px": (x, y), "pixels": int(pixels[i])}
    return {"width": w, "height": h, "labels": labels, "background": background, "areas": areas, "open": sizes}


def area_points(colours: list | None) -> list:
    """The points that name an area: all but the circles of very small irises ("iris")."""
    return [c for c in colours or [] if not c.get("iris")]


def paint_irises(rgb: np.ndarray, r: dict, colours: list | None):
    """Paints the circles of very small irises into rgb (h, w, 3), as the app does before the lines go on top.
    Only inside the eye: the face around it is a big area. r: from compute()."""
    h, w = rgb.shape[:2]
    small = r["open"] < w * h // TINY_SHARE
    for c in colours or []:
        if not c.get("iris"):
            continue
        cx, cy, rad = int(c["at"][0] * w), int(c["at"][1] * h), c["iris"] * w
        b = math.ceil(rad)
        x0, y0 = max(0, cx - b), max(0, cy - b)
        part = rgb[y0:cy + b + 1, x0:cx + b + 1]
        yy, xx = np.ogrid[y0:y0 + part.shape[0], x0:x0 + part.shape[1]]
        part[((xx - cx) ** 2 + (yy - cy) ** 2 <= rad * rad)
             & small[r["labels"][y0:cy + b + 1, x0:cx + b + 1]]] = [int(c["hex"][k:k + 2], 16) for k in (0, 2, 4)]


def picture_colours(r: dict, colours: list) -> dict:
    """Label -> RRGGBB as in the app's finished pictures (RegionMap.colouredPicture; r from compute(for_picture=True)):
    the first point in an area wins; a very small unnamed area takes the colour it touches most."""
    lab, w, h = r["labels"], r["width"], r["height"]
    named = {}
    for c in area_points(colours):
        x, y = int(c["at"][0] * w), int(c["at"][1] * h)
        if 0 <= x < w and 0 <= y < h and lab[y, x]:
            named.setdefault(int(lab[y, x]), c["hex"].upper())
    limit = w * h // TINY_SHARE
    small = {i for i, a in r["areas"].items() if i != r["background"] and i not in named and r["open"][i] < limit}
    touching = {}
    for p, q in ((lab[:, :-1], lab[:, 1:]), (lab[:-1], lab[1:])):
        m = (p != q) & (p != 0) & (q != 0)
        pairs, cnt = np.unique(np.stack([p[m], q[m]]), axis=1, return_counts=True)
        for a, b, k in zip(*pairs.tolist(), cnt.tolist()):
            for i, j in ((a, b), (b, a)):
                if i in small and j in named and j != r["background"]:
                    t = touching.setdefault(i, {})
                    t[named[j]] = t.get(named[j], 0) + k
    return named | {i: min(t, key=lambda hx: (-t[hx], int(hx, 16))) for i, t in touching.items()}


def tint(label: int) -> tuple:
    hue = (label * 0.618034) % 1.0
    r, g, b = colorsys.hsv_to_rgb(hue, 0.28, 1.0)
    return int(r * 255), int(g * 255), int(b * 255)


def lut(labels: np.ndarray, colours: dict) -> Image.Image:
    table = np.full((int(labels.max()) + 1, 3), 255, np.uint8)
    for k, c in colours.items():
        table[k] = c
    return Image.fromarray(table[labels], "RGB")


def finish(base: Image.Image, art: Image.Image, path: Path):
    img = base.convert("RGBA")
    img.alpha_composite(art)
    img = img.convert("RGB")
    scale = PREVIEW / max(img.size)
    if scale < 1:
        img = img.resize((round(img.width * scale), round(img.height * scale)), Image.LANCZOS)
    img.save(path)


def font(size: int):
    for name in ("arial.ttf", "DejaVuSans.ttf"):
        try:
            return ImageFont.truetype(name, size)
        except OSError:
            pass
    return ImageFont.load_default()


def load_theme(folder: Path):
    path = folder / "theme.json"
    return path, json.loads(path.read_text(encoding="utf-8"))


def cmd_areas(args):
    theme, data = load_theme(Path(args.theme))
    out = Path(args.out)
    out.mkdir(parents=True, exist_ok=True)
    f = font(22)
    for sheet in data["sheets"]:
        art = load_art(theme.parent / sheet["image"])
        r = compute(art, load_barrier(theme.parent, sheet))
        bg = r["background"]
        info = {
            "width": r["width"],
            "height": r["height"],
            "background": bg,
            "areas": {str(i): {"at": a["at"], "pixels": a["pixels"]} for i, a in r["areas"].items() if i != bg},
        }
        (out / f"{sheet['id']}-areas.json").write_text(json.dumps(info, indent=2), encoding="utf-8")
        base = lut(r["labels"], {i: tint(i) for i in r["areas"] if i != bg})
        draw = ImageDraw.Draw(base)
        for i, a in r["areas"].items():
            if i == bg or a["pixels"] < MIN_TEXT_PIXELS:
                continue
            draw.text(a["px"], str(i), fill=(30, 30, 30), font=f, anchor="mm")
        finish(base, art, out / f"{sheet['id']}-areas.png")
        print(f"{sheet['id']}: {len(info['areas'])} areas")


def cmd_apply(args):
    theme, data = load_theme(Path(args.theme))
    maps = json.loads(Path(args.map).read_text(encoding="utf-8"))
    out = Path(args.out)
    out.mkdir(parents=True, exist_ok=True)
    known = {s["id"] for s in data["sheets"]}
    for sid in maps:
        if sid not in known:
            print(f"warning: sheet {sid} is not in theme.json, skipped")
    for sheet in data["sheets"]:
        if sheet["id"] not in maps:
            continue
        art = load_art(theme.parent / sheet["image"])
        r = compute(art, load_barrier(theme.parent, sheet))
        colours, fills = [], {}
        for key, hexv in maps[sheet["id"]].items():
            try:
                label = int(key)
            except ValueError:
                label = -1
            if label not in r["areas"] or label == r["background"]:
                print(f"warning: {sheet['id']}: label {key} does not exist or is the background, skipped")
                continue
            hexv = hexv.lstrip("#").upper()
            colours.append({"at": r["areas"][label]["at"], "hex": hexv})
            fills[label] = tuple(int(hexv[k:k + 2], 16) for k in (0, 2, 4))
        if colours:
            sheet["colours"] = colours
        else:
            sheet.pop("colours", None)  # no usable label: the app keeps today's numbers
        finish(lut(r["labels"], fills), art, out / f"{sheet['id']}-coloured.png")
        print(f"{sheet['id']}: {len(colours)} colours")
    theme.write_text(json.dumps(data, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = p.add_subparsers(dest="cmd", required=True)
    a = sub.add_parser("areas")
    a.add_argument("--theme", required=True)
    a.add_argument("--out", required=True)
    b = sub.add_parser("apply")
    b.add_argument("--theme", required=True)
    b.add_argument("--map", required=True)
    b.add_argument("--out", required=True)
    args = p.parse_args()
    {"areas": cmd_areas, "apply": cmd_apply}[args.cmd](args)


if __name__ == "__main__":
    sys.exit(main())
