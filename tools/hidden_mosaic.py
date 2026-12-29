"""Makes the hidden pictures of the colour by number game: a mosaic where nobody sees the figure before it is coloured.

Run:
  uv run --with pillow --with numpy --with scipy python -I tools/hidden_mosaic.py --src Resources/Themes/hazi --out Resources/Themes [--count 12] [--ids ID ...] [--only ID ...] [--preview DIR]

Every line has the same width (Balázs, 2026-12-29). The lines are not the lines of the drawing: they are the edges between
areas. An area is one mosaic cell in one colour, so the only trace of the figure is where two colours meet, and copies of
the figure's own curves in other places hide that too. The eyes, the mouth and all other details are not on the sheet.
They come at the end: `reveal` is the drawing itself, and the app paints it into the finished picture.
The background has colours too (sky and grass), and a white animal is cream: an area without a number would give it away.
The same sheet always gets the same lines.
"""
import argparse
import json
import math
import sys
import zlib
from multiprocessing import Pool
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

sys.path.insert(0, str(Path(__file__).resolve().parent))
import colour_map as cm  # noqa: E402

LONG = 2048          # px, the longer side of the sheets
LINE = 11            # px, the width of every line
CELL = 340           # px, size of one mosaic cell
MIN_ROOM = 30        # px, free room around the digit of an area
MIN_AREA = 11000     # px, a smaller area joins a neighbour
MAX_COLOURS = 6      # with the background
SKY, GRASS, CREAM = "BFE3F5", "AED581", "FFE9C4"
THUMB = 480
ROUND = 16           # px, how much the figure's edge is rounded (no fur, no fingers)
PART = 0.018        # share of the sheet: a smaller part of the figure (inner ear, nose) takes the colour around it
DECOYS = 3
SEED = {"hazi-06-lo": "-2"}  # other random lines, where the first ones let the figure show
WHITE_IS_PAPER = {"hazi-06-lo"}  # the white parts of these sheets are paper between the legs, not a white animal
FOUR = ndimage.generate_binary_structure(2, 1)


def rgb(hx):
    return np.array([int(hx[i:i + 2], 16) for i in (0, 2, 4)], float)


def is_white(hx):
    """White, and cream so light that it looks like an area she has not coloured yet."""
    return rgb(hx).min() >= 0xE0


def nearest(labels):
    """Every 0 pixel takes the label of the nearest other pixel."""
    i = ndimage.distance_transform_edt(labels == 0, return_distances=False, return_indices=True)
    return labels[tuple(i)]


def body_colours(r, sheet):
    """Label -> colour, without the white parts that are paper."""
    named = cm.picture_colours(r, sheet["colours"])
    if sheet["id"] in WHITE_IS_PAPER:
        named = {k: v for k, v in named.items() if not is_white(v)}
    return named


def figure_colours(folder, sheet):
    """(colour index of every pixel, 0 = background; the colours, index 1 first). Eyes take the colour around them."""
    art = cm.load_art(folder / sheet["image"])
    colours = sheet["colours"]
    r = cm.compute(art, cm.load_barrier(folder, sheet), colours, for_picture=True)
    lab, w, h = r["labels"], r["width"], r["height"]
    eyes = set()
    for c in colours:
        if c.get("eye"):
            eyes.add(int(lab[min(h - 1, int(c["at"][1] * h)), min(w - 1, int(c["at"][0] * w))]))
    painted = {k: v for k, v in body_colours(r, sheet).items() if k not in eyes and k != r["background"]}
    hexes = []
    out = np.zeros(lab.shape, np.int32)
    out[lab == r["background"]] = 1
    for label, hx in painted.items():
        hx = CREAM if is_white(hx.upper()) else hx.upper()
        if hx not in hexes:
            hexes.append(hx)
        out[lab == label] = hexes.index(hx) + 2
    # Paper closed in by the figure (between the legs) is background as well.
    size = np.bincount(lab.ravel())
    for label in range(1, len(size)):
        if label not in painted and label not in eyes and label != r["background"] and size[label] > lab.size / 1500:
            out[lab == label] = 1
    return art, nearest(out) - 1, hexes


def fewer_colours(idx, hexes, most):
    """The colours with the least area join the most similar other colour."""
    hexes = list(hexes)
    while True:
        size = np.bincount(idx.ravel(), minlength=len(hexes) + 1)[1:]
        live = [i for i in range(len(hexes)) if size[i]]
        small = [i for i in live if size[i] < idx.size / 250]
        if len(live) < 2 or (len(live) <= most and not small):
            return idx, hexes
        i = min(small or live, key=lambda k: size[k])
        j = min((k for k in live if k != i), key=lambda k: np.linalg.norm(rgb(hexes[k]) - rgb(hexes[i])))
        idx = np.where(idx == i + 1, j + 1, idx)


def simple_shapes(idx, k):
    """The figure without its telltale small parts and with a rounded edge."""
    for v in range(1, int(idx.max()) + 1):
        lab, n = ndimage.label(idx == v, structure=FOUR)
        size = np.bincount(lab.ravel())
        small = [i for i in range(1, n + 1) if size[i] < PART * idx.size]
        idx = np.where(np.isin(lab, small), -1, idx)
    idx = nearest(idx + 1) - 1
    return smooth(idx + 1, ROUND * k) - 1


def side(shape, rng, horizontal, n, cell):
    """Which strip between long wavy lines each pixel lies in."""
    h, w = shape
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    along, across, length, span = (xx, yy, w, h) if horizontal else (yy, xx, h, w)
    out = np.zeros(shape, np.int32)
    for i in range(n):
        pos = (i + rng.uniform(0.3, 0.7)) * span / n
        tilt = rng.uniform(-0.12, 0.12)
        f = rng.uniform(0.8, 1.2) / (cell * 3.0)
        p, q = rng.uniform(0, 2 * math.pi, 2)
        amp = rng.uniform(0.28, 0.42) * cell
        line = pos + tilt * (along - length / 2) + amp * (np.sin(2 * math.pi * f * along + p)
                                                        + 0.2 * np.sin(2 * math.pi * f * 2.1 * along + q))
        out += across > line
    return out


def decoy(mask, rng):
    """The outline of the figure turned, mirrored and moved: a false edge that curves like the true one."""
    h, w = mask.shape
    a = rng.uniform(0, 2 * math.pi)
    k = rng.uniform(0.9, 1.3)
    m = np.array([[math.cos(a), -math.sin(a)], [math.sin(a), math.cos(a)]]) * k @ np.diag([1, rng.choice([-1, 1])])
    centre = np.array([h / 2, w / 2])
    to = np.array([h * rng.uniform(0.25, 0.75), w * rng.uniform(0.2, 0.8)])
    return ndimage.affine_transform(mask.astype(np.uint8), m, centre - m @ to, order=0, mode="constant")


def pieces(*maps):
    """Connected parts that have the same value in every map, numbered from 1."""
    key = np.zeros(maps[0].shape, np.int64)
    for m in maps:
        key = key * (int(m.max()) + 1) + m
    out = np.zeros(key.shape, np.int32)
    n = 0
    for v in np.unique(key):
        lab, k = ndimage.label(key == v, structure=FOUR)
        out[lab > 0] = lab[lab > 0] + n
        n += k
    return out


def merge_small(lab, colour, line):
    """Areas without room for a digit join the neighbour with the longest common edge, one of their own colour first."""
    n = int(lab.max()) + 1
    col = np.zeros(n, np.int32)
    col[lab.ravel()] = colour.ravel()
    while True:
        size = np.bincount(lab.ravel(), minlength=n)
        edge = np.zeros(lab.shape, bool)
        edge[:, 1:] |= lab[:, 1:] != lab[:, :-1]
        edge[1:] |= lab[1:] != lab[:-1]
        edge[0] = edge[-1] = edge[:, 0] = edge[:, -1] = True
        dist = ndimage.distance_transform_edt(~edge)
        room = ndimage.maximum(dist, lab, np.arange(n)) - line / 2
        bad = [i for i in range(1, n) if size[i] and (size[i] < MIN_AREA or room[i] < MIN_ROOM)]
        if not bad:
            return lab, col
        share = {}
        for p, q in ((lab[:, :-1], lab[:, 1:]), (lab[:-1], lab[1:])):
            m = p != q
            keys, count = np.unique(p[m].astype(np.int64) * n + q[m], return_counts=True)
            for key, c in zip(keys.tolist(), count.tolist()):
                a, b = divmod(key, n)
                share.setdefault(a, {}).setdefault(b, 0)
                share.setdefault(b, {}).setdefault(a, 0)
                share[a][b] += c
                share[b][a] += c
        move = np.arange(n)
        busy = set()
        for i in sorted(bad, key=lambda k: size[k]):
            around = share.get(i, {})
            if i in busy or not around:
                continue
            j = max(around, key=lambda k: (col[k] == col[i], around[k]))
            if j in busy:
                continue
            busy |= {i, j}
            move[i] = j
        lab = move[lab]


def smooth(lab, sigma=5):
    """Rounds the edges between the areas: each pixel goes to the area that is strongest around it."""
    best = np.zeros(lab.shape, np.float32)
    out = lab.copy()
    for i, box in enumerate(ndimage.find_objects(lab), 1):
        if box is None:
            continue
        pad = tuple(slice(max(0, s.start - round(4 * sigma)), s.stop + round(4 * sigma)) for s in box)
        g = ndimage.gaussian_filter((lab[pad] == i).astype(np.float32), sigma, mode="nearest")
        better = g > best[pad]
        out[pad][better] = i
        best[pad][better] = g[better]
    return out


def lines_of(lab, width):
    """Ink (0 to 1) of one even line along every edge between two areas."""
    edge = np.zeros(lab.shape, bool)
    d = lab[:, 1:] != lab[:, :-1]
    edge[:, 1:] |= d
    d = lab[1:] != lab[:-1]
    edge[1:] |= d
    soft = ndimage.gaussian_filter(ndimage.distance_transform_edt(~edge), 1.0)
    return np.clip(width / 2 + 0.5 - soft, 0, 1)


def open_parts(ink):
    """The areas a finger can fill, as the app finds them: (labels, how many)."""
    wide = ndimage.binary_dilation(ink > 0.37, structure=np.ones((3, 3), bool))
    return ndimage.label(~wide, structure=FOUR)


def make(folder, sheet, new_id):
    art, idx, hexes = figure_colours(folder, sheet)
    idx, hexes = fewer_colours(idx, hexes, MAX_COLOURS - 2)
    h, w = idx.shape
    k = max(h, w) / LONG
    rng = np.random.default_rng(zlib.crc32((new_id + SEED.get(sheet["id"], "")).encode()))
    cell = CELL * k
    across = side(idx.shape, rng, True, max(3, round(h / cell)), cell)
    down = side(idx.shape, rng, False, max(3, round(w / cell)), cell)
    idx = simple_shapes(idx, k)
    figure = idx > 0
    colour = idx.copy()
    ys = np.nonzero(figure.any(1))[0]
    yy, xx = np.mgrid[0:h, 0:w]
    horizon = ys[-1] - 0.30 * (ys[-1] - ys[0]) + 0.10 * cell * np.sin(xx / w * 5 + rng.uniform(0, 6))
    n = len(hexes)
    colour[~figure] = np.where(yy > horizon, n + 2, n + 1)[~figure]
    hexes = hexes + [SKY, GRASS]
    lab = pieces(colour, across, down, *(decoy(figure, rng) for _ in range(DECOYS)))
    lab, col = merge_small(lab, colour, LINE * k)
    lab = smooth(lab, 6 * k)
    # Where an area is narrower than the line, the line cuts it in two. The cut-off part joins a neighbour.
    for _ in range(4):
        parts, n = open_parts(lines_of(lab, LINE * k))
        if n == len(np.unique(lab)):
            break
        colour = col[lab]
        lab = nearest(parts)
        of = np.array([0] + [np.bincount(colour[box][lab[box] == i]).argmax() for i, box in enumerate(ndimage.find_objects(lab), 1)])
        lab, col = merge_small(lab, of[lab], LINE * k)
    ink = lines_of(lab, LINE * k)
    picture = np.zeros((h, w, 4), np.uint8)
    picture[..., 3] = np.round(ink * 255)
    # One colour point per area, where the digit has the most room.
    parts, n = open_parts(ink)
    dist = ndimage.distance_transform_edt(parts > 0)
    points = []
    for i, box in enumerate(ndimage.find_objects(parts), 1):
        if (parts[box] == i).sum() < parts.size / cm.TINY_SHARE:
            continue  # the app joins it to a neighbour
        d = np.where(parts[box] == i, dist[box], 0)
        y, x = np.unravel_index(int(d.argmax()), d.shape)
        y, x = y + box[0].start, x + box[1].start
        points.append({"at": [round((x + 0.5) / w, 5), round((y + 0.5) / h, 5)], "hex": hexes[col[lab[y, x]] - 1]})
    return art, Image.fromarray(picture, "RGBA"), points, yy > horizon


def reveal(art, folder, sheet, horizon, sky, grass):
    """The coloured drawing with its eyes and its background: what the child finds at the end. No clear pixels."""
    r = cm.compute(art, cm.load_barrier(folder, sheet), sheet["colours"], for_picture=True)
    lab = r["labels"]
    size = np.bincount(lab.ravel())
    named = body_colours(r, sheet)
    eyes = {int(lab[int(c["at"][1] * r["height"]), int(c["at"][0] * r["width"])]) for c in sheet["colours"] if c.get("eye")}
    table = np.zeros((len(size), 3))
    paper = np.zeros(len(size), bool)
    for i in range(1, len(size)):
        hx = named.get(i)
        if i == r["background"] or (hx is None and size[i] > lab.size / 1500):
            paper[i] = True
        elif hx:
            table[i] = rgb(CREAM if is_white(hx) and i not in eyes else hx)
        else:
            table[i] = 255
    lab = nearest(lab)
    out = table[lab]
    ground = np.where(horizon[..., None], rgb(grass), rgb(sky))
    out = np.where(paper[lab][..., None], ground, out)
    cm.paint_irises(out, r | {"labels": lab}, sheet["colours"])
    picture = Image.fromarray(out.astype(np.uint8), "RGB").convert("RGBA")
    picture.alpha_composite(art)
    return picture.convert("RGB")


def one(job):
    folder, s, sid, dst, preview = job
    art, picture, points, horizon = make(folder, s, sid)
    picture.save(dst / f"{sid}.png", optimize=True)
    done = reveal(art, folder, s, horizon, SKY, GRASS)
    done.quantize(64, dither=Image.Dither.NONE).save(dst / f"{sid}-reveal.png", optimize=True)
    paper = Image.new("RGBA", picture.size, "white")
    paper.alpha_composite(picture)
    paper = paper.convert("RGB")
    paper.thumbnail((THUMB, THUMB), Image.LANCZOS)
    paper.save(dst / f"{sid}-thumb.png", optimize=True)
    if preview:
        end = done.convert("RGBA")
        end.alpha_composite(picture)
        both = Image.new("RGB", (paper.width * 2 + 10, paper.height), "red")
        both.paste(paper, (0, 0))
        both.paste(end.convert("RGB").resize(paper.size, Image.LANCZOS), (paper.width + 10, 0))
        both.save(preview / f"{s['id']}.png")
    print("made", sid, len(points), "areas,", len({p["hex"] for p in points}), "colours", flush=True)
    return {"id": sid, "image": f"{sid}.png", "thumb": f"{sid}-thumb.png", "colours": points, "reveal": f"{sid}-reveal.png"}


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--src", required=True, type=Path)
    ap.add_argument("--out", required=True, type=Path)
    ap.add_argument("--id", default=None)
    ap.add_argument("--name", default="Rejtett képek")
    ap.add_argument("--count", type=int, default=12)
    ap.add_argument("--ids", nargs="*")
    ap.add_argument("--only", nargs="*", help="make these source sheets again, keep the others as they are")
    ap.add_argument("--preview", type=Path)
    a = ap.parse_args()
    src = json.loads((a.src / "theme.json").read_text(encoding="utf-8"))
    new_id = a.id or f"{src['id']}-rejtett-mozaik"
    dst = a.out / new_id
    dst.mkdir(parents=True, exist_ok=True)
    chosen = [s for s in src["sheets"] if s["id"] in a.ids] if a.ids else src["sheets"][:a.count]
    if a.preview:
        a.preview.mkdir(parents=True, exist_ok=True)
    with Pool() as pool:
        sheets = pool.map(one, [(a.src, s, f"{new_id}-{s['id']}", dst, a.preview) for s in chosen
                                if not a.only or s["id"] in a.only], chunksize=1)
    if a.only:
        made = {s["id"]: s for s in sheets}
        old = json.loads((dst / "theme.json").read_text(encoding="utf-8"))["sheets"]
        sheets = [made.get(s["id"], s) for s in old]
    manifest = {"id": new_id, "name": a.name, "cover": sheets[0]["thumb"], "sheets": sheets, "group": src.get("group", "basic"),
                "only": "numbers"}
    (dst / "theme.json").write_text(json.dumps(manifest, indent=1, ensure_ascii=False) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
