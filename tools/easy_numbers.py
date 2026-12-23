#!/usr/bin/env python3
"""Finds the sheets for the easy colour by number folder (Colouring/Model/EasyNumbers.swift).

    python3 tools/easy_numbers.py --theme Resources/Themes/hazi [--theme ...] [--json out.json]

It plays the app's easy plan (CanvasView.numberPlan) on every sheet: only the big areas get a number, the small ones
fill by themselves at the end. A sheet is easy when 2 to 4 colours are left on 3 to 16 big areas, and the areas that
fill by themselves are a small part of the picture. Prints the best sheets of each theme, best first. Copy the ids
into EasyNumbers.swift after looking at the pictures. Run it again for a new theme or changed line art.
About 3 s per sheet and processor.
"""
import argparse
import json
from multiprocessing import Pool
from pathlib import Path

import numpy as np

import colour_map as cm

MIN_ROOM = 0.02        # as EasyNumbers.minRoom: share of the sheet's width around the digit
MAX_COLOURS = 4        # as EasyNumbers.maxColours
AREAS = range(3, 17)
MAX_AUTO = 0.12        # share of the coloured part that may fill by itself
PER_THEME = 5
SAME_COLOUR_SHARE = 33  # as RegionMap.sameColourShare


def is_white(hx: str) -> bool:
    """As NumberPalette.isWhite."""
    v = [int(hx[i:i + 2], 16) for i in (0, 2, 4)]
    return min(v) >= 0xE0 and max(v) - min(v) <= 8


def join_same_colour(lab: np.ndarray, named: dict) -> np.ndarray:
    """As RegionMap.joinSameColour: touching small areas of one colour become one area."""
    size = np.bincount(lab.ravel()).tolist()
    parent = list(range(len(size)))
    limit = lab.size // SAME_COLOUR_SHARE

    def root(a):
        while parent[a] != a:
            a = parent[a]
        return a

    pairs = set()
    for p, q in ((lab[:, :-1], lab[:, 1:]), (lab[:-1], lab[1:])):
        m = (p != q) & (p != 0) & (q != 0)
        pairs |= set(np.unique(p[m].astype(np.int64) * len(size) + q[m]).tolist())
    for k in sorted(pairs):
        a, b = divmod(k, len(size))
        if a in named and named[a] == named.get(b):
            ra, rb = root(a), root(b)
            if ra != rb and size[ra] + size[rb] < limit:
                parent[ra] = rb
                size[rb] += size[ra]
    return np.array([root(i) for i in range(len(size))], np.int32)[lab]


def room(lab: np.ndarray, label: int, box: tuple, limit: int = 160) -> int:
    """As RegionMap.numberSpots: the most steps to the edge in 8 directions, over a grid of 13 x 13 points."""
    h, w = lab.shape
    ys, xs = box
    y0, y1, x0, x1 = ys.start, ys.stop, xs.start, xs.stop
    gy, gx = np.meshgrid([int(y0 + (y1 - y0) * k / 14) for k in range(1, 14)],
                         [int(x0 + (x1 - x0) * k / 14) for k in range(1, 14)], indexing="ij")
    keep = lab[gy, gx] == label
    py, px = gy[keep], gx[keep]
    if not py.size:
        return 0
    best = np.full(py.shape, limit)
    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (1, -1), (-1, 1), (-1, -1)):
        k = np.arange(1, limit)[:, None]
        yy, xx = py + dy * k, px + dx * k
        inside = (yy >= 0) & (xx >= 0) & (yy < h) & (xx < w)
        same = inside & (lab[yy.clip(0, h - 1), xx.clip(0, w - 1)] == label)
        out = ~same
        best = np.minimum(best, np.where(out.any(0), out.argmax(0) + 1, limit))
    return int(best.max())


def check(job: tuple) -> dict:
    folder, sheet = job
    colours = cm.area_points(sheet["colours"])
    r = cm.compute(cm.load_art(folder / sheet["image"]), cm.load_barrier(folder, sheet), colours)
    lab, w, h = r["labels"], r["width"], r["height"]

    def at(c):
        x, y = int(c["at"][0] * w), int(c["at"][1] * h)
        return int(lab[y, x]) if 0 <= x < w and 0 <= y < h else 0

    def named(skip):
        out = {}
        eyes = {at(c) for c in colours if c.get("eye")}
        for c in colours:
            label = at(c)
            if label and label not in eyes and label != skip:
                out.setdefault(label, c["hex"].upper())
        return out

    lab = join_same_colour(lab, named(None))
    border = np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]])
    background = int(np.bincount(border[border != 0]).argmax()) if (border != 0).any() else 0
    boxes = cm.ndimage.find_objects(lab)
    size = np.bincount(lab.ravel())
    areas = [(hx, room(lab, label, boxes[label - 1]) / w, int(size[label]) / (w * h))
             for label, hx in named(background).items() if not is_white(hx)]
    big = [a for a in areas if a[1] >= MIN_ROOM]
    total = {}
    for hx, _, share in big:
        total[hx] = total.get(hx, 0) + share
    top = sorted(total, key=lambda hx: (-total[hx], int(hx, 16)))[:MAX_COLOURS]
    badges = [a for a in big if a[0] in top]
    painted = sum(a[2] for a in areas) or 1
    auto = 1 - sum(a[2] for a in badges) / painted
    return {"theme": folder.name, "id": sheet["id"], "colours": len(top), "areas": len(badges),
            "auto": round(auto, 3), "smallest": round(min((a[1] for a in badges), default=0), 4),
            "easy": len(top) >= 2 and len(badges) in AREAS and auto <= MAX_AUTO}


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--theme", action="append", required=True, type=Path)
    p.add_argument("--json", type=Path, help="write every sheet's numbers here")
    args = p.parse_args()
    jobs = []
    for folder in args.theme:
        path, data = cm.load_theme(folder)
        jobs += [(path.parent, s) for s in data["sheets"] if s.get("colours")]
    with Pool() as pool:
        rows = pool.map(check, jobs, chunksize=1)
    if args.json:
        args.json.write_text(json.dumps(rows, indent=1), encoding="utf-8")
    for theme in dict.fromkeys(r["theme"] for r in rows):
        # More colours are more fun; then the sheets where less fills by itself.
        easy = sorted((r for r in rows if r["theme"] == theme and r["easy"]), key=lambda r: (-r["colours"], r["auto"]))
        print(f'{theme}: {len(easy)} easy: ' + ", ".join(f'"{r["id"]}"' for r in easy[:PER_THEME]))


if __name__ == "__main__":
    main()
