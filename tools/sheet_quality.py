"""Quality check and cleanup for colouring sheets. No AI at run time: fixed rules, same answer every run.

Run on a theme folder (the one with theme.json), for a new theme or an existing one:
  uv run --with pillow --with numpy --with scipy --with scikit-image python -I tools/sheet_quality.py check --theme <theme folder> --out <report folder>
  uv run --with pillow --with numpy --with scipy --with scikit-image python -I tools/sheet_quality.py fix   --theme <theme folder> --out <new folder>

check: changes nothing. Writes report.md, report.json and contact.png (every sheet, status colour on top,
  red boxes where something needs a look) into --out.
fix:   writes a fixed copy of the theme to <new folder>/<theme id>/ (sheets, thumbnails, theme.json) plus the
  same report. The source folder is never changed. Copy the result back yourself after a look at contact.png.

Per sheet the status is PASS (nothing found), FIXED (changes made; in check: FIXABLE) or LOOK (a human decides).

What it does (numbers are at 2048 x 1536; the limits scale with the sheet):
  canvas   2048x1536 or 1536x2048, ink inside a 60 px margin, figure not off-centre, not too small (under 60% of the free area: enlarged, at most 2.5x); fix = refit.
  ink      pure black, no grey haze; faint watermarks (pale marks) are removed.
  bars     a solid black rectangle (footer strip, caption box) is removed.
  text     rows of letter-sized marks (logos, (c) marks, captions, website names) outside the figure or in the
           outer band are removed; inside the figure: LOOK. Big title lettering (a name over the picture, letters over 3.5% of the page height, in the outer 30%) is
           found and shown in red; fix removes it only with --titles. Marks touching the canvas edge are kept.
  specks   marks under 40 px are removed.
  busy     pinholes under 25 px are filled with ink (bigger holes are eyes and shine: kept); many tiny areas or too many areas in total: LOOK.
  leaks    a gap of 3 to 6 px in a line that opens a new area is closed (fill would leak through it).
  bridge   a line that stops in the open and has another line ahead of it within about 28 px (60 degrees off its
           direction at most) is joined to it with a stroke of the same width (scikit-image; skipped with a note
           when missing). Only ink is added. Runs with the 3 to 6 px leak closing, before it.
  thin     strokes of 1 to 2 px (a thin face line) get one pixel of ink on each side. Never near a small closed
           area (eye, nostril, shine), and undone if it would lose a tappable area. Only ink is added.
  lines    stroke width against the median of the theme; further than 25% away is thinned; a line under 45% of it is thickened by one step.
  colours  every tappable area has a colour in theme.json "colours" (colour by number); a missing or partial map:
           LOOK, with the numbered areas picture from tools/colour_map.py as the next step. Colour points are
           moved along with a refit. Areas too small for a number badge: LOOK.
  edges    a sheet cropped from a bigger picture has lines that run off its edge and stop: the fill leaks out
           through the open skirt or hand into the paper. A straight line is drawn along the cut edge, only
           where it closes a new tappable area. `edges` runs only this step on an existing, clean theme.
  files    thumbnail is 480 px, sheet file under 1.5 MB, ids are <theme>-NN and match the file names.
Not possible on a flat picture: lines that overlap behind a shape. That is fixed in the SVG source
(tools/draw_themes.py hides them); a downloaded sheet has no shapes to hide behind.
"""
import argparse
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage


LONG, SHORT = 2048, 1536
MARGIN = 60
EIGHT = np.ones((3, 3), bool)
FOUR = ndimage.generate_binary_structure(2, 1)

SPECK_PX = 40
SPECK_ALONE_PX = 40            # a mark this far from all other ink is a speck; nearer it is detail (nostril, pupil)
HOLE_FILL_PX = 25             # only pinholes: bigger holes are eyes, irises, shine; the app joins tiny areas by itself
APP_MERGE_DIV = 3000          # the app joins areas under (w*h)/3000 px (RegionMap.swift)
MAX_AREAS = 60                # more tappable areas than this is a lot for a 3 to 5 year old
MIN_AREAS = 2
BADGE_RADIUS = 18             # an area needs room for a number badge this big (px at 2048)
MAX_SHEET_BYTES = 1_500_000
THUMB_LONG = 480
LINE_TOLERANCE = 0.25
THIN_BELOW = 0.45             # a line under 45% of the theme's is thickened (one step); thicker pens turn detail into blobs
EDGE_BAND = 0.08
TITLE_ZONE = 0.30             # title lettering sits in the outer 30% of the page
SMALL_FIGURE = 0.60          # a figure under 60% of the free width and height is enlarged
MAX_ENLARGE = 2.5
MAX_REMOVED = 0.30            # text removal that would take more than 30% of the ink is not done


# ---------- small helpers ----------

def scale_of(size) -> float:
    return max(size) / LONG


def disk(r: int) -> np.ndarray:
    y, x = np.ogrid[-r:r + 1, -r:r + 1]
    return x * x + y * y <= r * r


def regions(ink: np.ndarray):
    """Open areas the way the app sees them (walls = ink widened by 1 px, 4-connected)."""
    wide = ndimage.binary_dilation(ink, structure=EIGHT)
    labels, count = ndimage.label(~wide, structure=FOUR)
    return labels, count, wide


def big_regions(ink: np.ndarray, min_px: int) -> int:
    labels, count, _ = regions(ink)
    sizes = np.bincount(labels.ravel(), minlength=count + 1)[1:]
    return int((sizes >= min_px).sum())


def line_width(ink: np.ndarray) -> float:
    """Average stroke width: 2 x area / perimeter."""
    if not ink.any():
        return 0.0
    edge = ink & ~ndimage.binary_erosion(ink, structure=FOUR)
    first = 2.0 * ink.sum() / max(1, edge.sum())
    # Solid areas (a black bar, big fills) would make every line look thick: measure the strokes only.
    r = max(4, int(round(2.5 * first)))
    core = ndimage.distance_transform_edt(ink) > r          # opening by a disk, done with distance maps (fast)
    if core.any():
        thick = ndimage.distance_transform_edt(~core) <= r + 1
        strokes = ink & ~thick
        if strokes.sum() > 0.2 * ink.sum():
            e2 = strokes & ~ndimage.binary_erosion(strokes, structure=FOUR)
            return 2.0 * strokes.sum() / max(1, e2.sum())
    return first


def components(ink: np.ndarray):
    labels, count = ndimage.label(ink, structure=EIGHT)
    boxes = ndimage.find_objects(labels)
    areas = np.bincount(labels.ravel(), minlength=count + 1)
    items = []
    for i, sl in enumerate(boxes, start=1):
        y0, y1, x0, x1 = sl[0].start, sl[0].stop, sl[1].start, sl[1].stop
        items.append({"id": i, "box": (x0, y0, x1, y1), "area": int(areas[i]), "h": y1 - y0, "w": x1 - x0})
    return labels, items


def text_rows(items, size, max_frac=0.06, min_marks=3, vertical=False, min_frac=0.0):
    """Groups of letter-sized marks on one line (or one column, vertical=True).
    Marks that touch the canvas edge are a cut figure, not text."""
    w, h = size
    s = scale_of(size)
    if vertical:  # work on a turned copy, turn the boxes back at the end
        items = [dict(c, box=(c["box"][1], c["box"][0], c["box"][3], c["box"][2]), h=c["w"], w=c["h"]) for c in items]
        w, h = h, w
    cands = [c for c in items
             if max(8 * s, min_frac * h) <= c["h"] <= max_frac * h and c["w"] <= max_frac * 1.4 * w and c["area"] >= SPECK_PX * s * s
             and c["box"][0] > 2 and c["box"][1] > 2 and c["box"][2] < w - 2 and c["box"][3] < h - 2]
    cands.sort(key=lambda c: c["box"][1] + c["h"] / 2)
    rows, row = [], []
    for c in cands:
        cy = c["box"][1] + c["h"] / 2
        if row and cy - np.mean([k["box"][1] + k["h"] / 2 for k in row]) > 0.7 * np.median([k["h"] for k in row]):
            rows.append(row)
            row = []
        row.append(c)
    if row:
        rows.append(row)
    clusters = []
    for r in rows:
        r.sort(key=lambda c: c["box"][0])
        med = np.median([c["h"] for c in r])
        cur = []
        for c in r:
            if cur and c["box"][0] - cur[-1]["box"][2] > 2.5 * med:
                clusters.append(cur)
                cur = []
            if not cur or 0.5 <= c["h"] / med <= 1.8:
                cur.append(c)
        clusters.append(cur)
    clusters = [c for c in clusters if len(c) >= min_marks]
    if vertical:
        clusters = [[dict(c, box=(c["box"][1], c["box"][0], c["box"][3], c["box"][2])) for c in cl] for cl in clusters]
    return clusters


def box_of(cluster):
    return (min(c["box"][0] for c in cluster), min(c["box"][1] for c in cluster),
            max(c["box"][2] for c in cluster), max(c["box"][3] for c in cluster))


def inside(box, others) -> bool:
    cx, cy = (box[0] + box[2]) / 2, (box[1] + box[3]) / 2
    return any(o[0] < cx < o[2] and o[1] < cy < o[3] for o in others)


def in_band(box, size) -> bool:
    w, h = size
    return (box[1] > (1 - EDGE_BAND) * h or box[3] < EDGE_BAND * h or
            box[0] > (1 - EDGE_BAND) * w or box[2] < EDGE_BAND * w)


# ---------- the checks and fixes on one sheet ----------

def erase(a: np.ndarray, ink: np.ndarray, mask: np.ndarray):
    """Removes the marked ink pieces, with their soft edge pixels."""
    gone = ndimage.binary_dilation(mask, structure=EIGHT, iterations=2) & (a < 200) | mask
    a[gone] = 0
    ink[gone] = False


def cut_edges(ink: np.ndarray, thick: int, min_tap: int):
    """Sheets cropped from a bigger picture: lines run to the edge of the drawing and stop, with no line
    to close the shape (a skirt, a hand). The fill then runs out into the paper. Draws a straight line
    along such an edge, but only where it closes off a new tappable area. Returns (added pixels, count)."""
    ys, xs = np.where(ink)
    if not len(xs):
        return np.zeros_like(ink), 0
    x0, x1, y0, y1 = int(xs.min()), int(xs.max()), int(ys.min()), int(ys.max())
    if x1 - x0 < 50 or y1 - y0 < 50:
        return np.zeros_like(ink), 0
    # The edge of the drawing as a closed walk: top, right, bottom, left.
    pts = ([(x, y0, "t") for x in range(x0, x1 + 1)] + [(x1, y, "r") for y in range(y0 + 1, y1 + 1)]
           + [(x, y1, "b") for x in range(x1 - 1, x0 - 1, -1)] + [(x0, y, "l") for y in range(y1 - 1, y0, -1)])
    n = len(pts)
    px = np.array([p[0] for p in pts]); py = np.array([p[1] for p in pts])
    side = np.array([p[2] for p in pts])
    # Ink on the edge: a pixel on the walk, or one of the 2 pixels inside it.
    hit = np.zeros(n, bool)
    for d in range(3):
        xx = np.clip(px + np.where(side == "l", d, np.where(side == "r", -d, 0)), 0, ink.shape[1] - 1)
        yy = np.clip(py + np.where(side == "t", d, np.where(side == "b", -d, 0)), 0, ink.shape[0] - 1)
        hit |= ink[yy, xx]
    # Runs of ink on the edge, joined over gaps under 2 line widths.
    idx = np.where(hit)[0]
    if len(idx) == 0:
        return np.zeros_like(ink), 0
    runs = []
    for i in idx:
        if runs and i - runs[-1][1] <= 2 * thick:
            runs[-1][1] = i
        else:
            runs.append([i, i])
    if len(runs) > 1 and runs[0][0] + n - runs[-1][1] <= 2 * thick:
        runs[0][0] = runs[-1][0] - n
        runs.pop()
    # A side is cut when 2 or more lines end on it.
    touched = [set(side[i % n] for i in range(r[0], r[1] + 1)) for r in runs]
    cut = {k: sum(1 for t in touched if k in t) >= 2 for k in "trbl"}
    added = np.zeros_like(ink)
    done = 0
    min_tap = max(min_tap, ink.size // 250)   # only a real part (a skirt), not a paw or a corner
    base = tappable_count(ink, min_tap)
    cur = ink
    for k, r in enumerate(runs):
        nxt = runs[(k + 1) % len(runs)]
        a_, b_ = r[1], nxt[0] + (n if k + 1 == len(runs) else 0)
        if b_ - a_ <= 2 * thick:
            continue
        walk = np.arange(a_, b_ + 1) % n
        if not all(cut[c] for c in set(side[walk])):
            continue
        line = np.zeros_like(ink)
        line[py[walk], px[walk]] = True
        line = ndimage.binary_dilation(line, structure=disk(max(1, thick // 2)))
        test = cur | line
        got = tappable_count(test, min_tap)
        if got > base:
            base, cur = got, test
            added |= line & ~ink
            done += 1
    return added, done


BRIDGE_REACH = 28             # px at 2048: a line end looks this far ahead for another line
BRIDGE_COS = 0.5              # 60 degrees off the line direction at most
BRIDGE_TRACE = 25             # px of the own line followed back from the end, for its direction
THIN_MAX = 1.0                # ink pixels this near the paper (distance map) are in a 1 to 2 px stroke
THIN_MIN_LEN = 15             # a thin piece shorter than this (px at 2048) is a speck, not a line
PROTECT_PX = 400              # closed areas under this (eyes, nostrils, shine) get no extra ink next to them


def bridge_gaps(ink: np.ndarray, s: float):
    """Closes gaps in lines the way a child would with a pencil: from every line end, look ahead along the
    line for the nearest other line (within BRIDGE_REACH, 60 degrees) and draw a stroke of the same width.
    Only adds ink. Returns (added pixels, count), or (None, 0) when scikit-image is missing."""
    try:
        from skimage.morphology import skeletonize
        from skimage.draw import line as skline
    except ImportError:
        return None, 0
    H, W = ink.shape
    reach = BRIDGE_REACH * s
    sk = skeletonize(ink)
    if not sk.any():
        return np.zeros_like(ink), 0
    nb = ndimage.convolve(sk.astype(int), np.ones((3, 3), int), mode="constant") - 1
    ends = np.argwhere(sk & (nb == 1))
    ys, xs = np.nonzero(sk)
    drawn = np.zeros_like(ink)
    count = 0
    r = int(np.ceil(reach))
    trace = max(10, int(round(BRIDGE_TRACE * s)))
    for (y, x) in ends:
        if y < 8 or x < 8 or y > H - 9 or x > W - 9:
            continue
        own = {(y, x)}
        cur = (y, x)
        path = [cur]
        for _ in range(trace):
            nxt = None
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1):
                    p = (cur[0] + dy, cur[1] + dx)
                    if (dy or dx) and 0 <= p[0] < H and 0 <= p[1] < W and sk[p] and p not in own:
                        nxt = p
                        break
                if nxt:
                    break
            if not nxt:
                break
            own.add(nxt)
            path.append(nxt)
            cur = nxt
        if len(path) < max(6, int(10 * s)):
            continue                       # a tiny spur, not a real line end
        d = np.array(path[0]) - np.array(path[-1])
        d = d / (np.linalg.norm(d) + 1e-9)
        y0, y1, x0, x1 = max(0, y - r), min(H, y + r + 1), max(0, x - r), min(W, x + r + 1)
        cand = np.argwhere(sk[y0:y1, x0:x1]) + [y0, x0]
        if not len(cand):
            continue
        pa = np.array(path)
        v = cand - np.array([y, x])
        dist = np.hypot(v[:, 0], v[:, 1])
        keep = (dist >= 2) & (dist <= reach)
        # not the own line (its wider neighbourhood)
        near_own = (np.abs(cand[:, None, 0] - pa[None, :, 0]) <= 3) & (np.abs(cand[:, None, 1] - pa[None, :, 1]) <= 3)
        keep &= ~near_own.any(1)
        cosang = (v @ d) / np.maximum(dist, 1e-9)
        keep &= cosang >= BRIDGE_COS
        if not keep.any():
            continue
        score = np.where(keep, dist * (2 - cosang), np.inf)
        b = cand[int(np.argmin(score))]
        rr, cc = skline(int(y), int(x), int(b[0]), int(b[1]))
        drawn[rr, cc] = True
        count += 1
    if not count:
        return np.zeros_like(ink), 0
    dt = ndimage.distance_transform_edt(ink)
    w = float(np.median(dt[sk]))
    grown = ndimage.binary_dilation(drawn & ~ink, iterations=max(1, int(round(w - 0.5))))
    return grown & ~ink, count


def thicken_thin(ink: np.ndarray, s: float):
    """Strokes of 1 to 2 px (a thin face line) are hard to see and let the fill leak: add one pixel of ink on
    each side. Careful: no ink next to a small closed area (eye, nostril, shine), and undone when it would lose
    a tappable area. Only adds ink. Returns (added pixels, thin pixel count)."""
    dt = ndimage.distance_transform_edt(ink)
    body = ndimage.binary_dilation(dt > THIN_MAX * s + 0.01, structure=EIGHT, iterations=2) & ink
    thin = ink & ~body
    lab, n = ndimage.label(thin, structure=EIGHT)
    if not n:
        return np.zeros_like(ink), 0
    sizes = np.bincount(lab.ravel(), minlength=n + 1)
    thin = np.isin(lab, np.where(sizes >= THIN_MIN_LEN * s)[0]) & thin & (lab > 0)
    if not thin.any():
        return np.zeros_like(ink), 0
    labels, count, _ = regions(ink)
    areas = np.bincount(labels.ravel(), minlength=count + 1)
    small = [i for i in range(1, count + 1) if areas[i] < PROTECT_PX * s * s]
    protect = ndimage.binary_dilation(np.isin(labels, small), structure=EIGHT, iterations=max(3, int(round(4 * s))))
    add = ndimage.binary_dilation(thin, structure=EIGHT) & ~ink & ~protect
    if not add.any():
        return np.zeros_like(ink), 0
    min_tap = max(1, ink.size // APP_MERGE_DIV)
    if big_regions(ink | add, min_tap) < big_regions(ink, min_tap):
        return np.zeros_like(ink), 0
    return add, int(thin.sum())


def tappable_count(ink: np.ndarray, min_tap: int) -> int:
    """Areas of at least min_tap px that do not touch the sheet border."""
    labels, count, _ = regions(ink)
    sizes = np.bincount(labels.ravel(), minlength=count + 1)
    border = np.unique(np.concatenate([labels[0], labels[-1], labels[:, 0], labels[:, -1]]))
    return sum(1 for i in range(1, count + 1) if sizes[i] >= min_tap and i not in border)


def process(img: Image.Image, target_line: float, fix: bool, colours: list | None, titles_fix: bool = False,
            max_removed: float = MAX_REMOVED, erase_boxes: list | None = None, barrier=None):
    """target_line is the stroke width in px at 2048. Returns (new image, notes, looks, boxes, transform, meta). notes = fixed items, looks = needs a human."""
    notes, looks, boxes = [], [], []
    a = np.array(img.convert("RGBA").split()[3])
    rgb = np.array(img.convert("RGBA"))[..., :3]
    size = img.size
    w, h = size
    s = scale_of(size)

    if rgb[a > 128].size and rgb[a > 128].max() > 40:
        notes.append("ink was not black")

    # faint watermarks: pale marks that are not part of the line art
    solid = a > 128
    faint = (a > 20) & (a <= 128)
    near = ndimage.binary_dilation(solid, structure=EIGHT, iterations=2)
    lab, n = ndimage.label(faint & ~near, structure=EIGHT)
    if n:
        sizes = np.bincount(lab.ravel(), minlength=n + 1)
        bad = np.where(sizes >= 300 * s * s)[0]
        bad = bad[bad != 0]
        if len(bad):
            mask = np.isin(lab, bad)
            a[mask] = 0
            notes.append(f"{len(bad)} faint watermark piece(s) " + ("removed" if fix else "found"))

    # solid black bars (a footer strip or caption box left from the source page): a flat rectangle, no drawing
    ink = a > 128
    lab_b, items_b = components(ink)
    bars = [c for c in items_b if c["area"] > 0.004 * w * h and c["area"] / max(1, c["w"] * c["h"]) > 0.95
            and max(c["w"], c["h"]) > 3 * min(c["w"], c["h"])]
    if bars:
        mask = np.isin(lab_b, [c["id"] for c in bars])
        if fix:
            a[mask] = 0
        notes.append(f"{len(bars)} solid bar(s) " + ("removed" if fix else "found"))
        boxes += [c["box"] for c in bars]

    ink = a > 128
    _, items = components(ink)
    if not items:
        return img, notes, ["empty sheet"], boxes, None, {"areas": 0, "colours": 0}
    biggest = max(c["area"] for c in items)
    bigs = [c["box"] for c in items if c["area"] >= 0.05 * biggest]

    # text and watermarks
    a_before, ink_before = a.copy(), ink.copy()
    lab_c0, _ = components(ink)
    for cl in text_rows(items, size):
        b = box_of(cl)
        if inside(b, bigs) and not in_band(b, size):
            if len(cl) >= 5:
                looks.append(f"{len(cl)} letter-like marks inside the figure")
                boxes.append(b)
        else:
            if fix:
                erase(a, ink, np.isin(lab_c0, [c["id"] for c in cl]))
            notes.append(f"text or watermark removed ({len(cl)} marks)" if fix else f"text or watermark found ({len(cl)} marks)")
            boxes.append(b)

    # boxes the user marked by hand: small ink pieces whose centre is inside are removed
    for (bx0, by0, bx1, by1, big) in (erase_boxes or []):
        lab_e, items_e = components(ink)
        hit = [c for c in items_e
               if bx0 * w <= (c["box"][0] + c["box"][2]) / 2 <= bx1 * w
               and by0 * h <= (c["box"][1] + c["box"][3]) / 2 <= by1 * h
               and (big or (c["w"] < 0.2 * w and c["h"] < 0.2 * h))]
        if hit and fix:
            erase(a, ink, np.isin(lab_e, [c["id"] for c in hit]))
        if hit:
            notes.append(f"{len(hit)} mark(s) in a hand-marked box " + ("erased" if fix else "found"))

    # title lettering (big letters in a row or a column): found always, removed only with --titles
    lab_t, items_t = components(ink)
    titles = text_rows(items_t, size, max_frac=0.14, min_marks=4, min_frac=0.035) + text_rows(
        items_t, size, max_frac=0.14, min_marks=4, vertical=True, min_frac=0.035)
    seen = set()
    for cl in titles:
        ids = {c["id"] for c in cl}
        b = box_of(cl)
        in_top = b[3] < TITLE_ZONE * h or b[1] > (1 - TITLE_ZONE) * h
        in_side = b[2] < TITLE_ZONE * w or b[0] > (1 - TITLE_ZONE) * w
        if ids & seen or not (in_top or in_side):  # face parts and buttons sit in the middle, titles at the edge zones
            continue
        seen |= ids
        boxes.append(b)
        if titles_fix and fix:
            erase(a, ink, np.isin(lab_t, list(ids)))
            notes.append(f"title lettering removed ({len(cl)} letters): check the contact sheet")
        else:
            looks.append(f"title lettering ({len(cl)} letters): run fix with --titles to remove")

    if fix and ink_before.sum() and (ink_before.sum() - ink.sum()) > max_removed * ink_before.sum():
        a, ink = a_before, ink_before
        notes = [n for n in notes if "removed" not in n or "faint" in n]
        looks.append("text removal would delete more than 30% of the ink: not done, look at the red boxes")

    # specks
    lab_c, items = components(ink)
    specks = [c for c in items if c["area"] < SPECK_PX * s * s]
    if specks:  # a nostril, a pupil or a dot in a pattern sits next to other ink: only lonely marks are specks
        others = ~np.isin(lab_c, [c["id"] for c in specks]) & ink
        far = ndimage.distance_transform_edt(~others)
        specks = [c for c in specks
                  if far[(c["box"][1] + c["box"][3]) // 2, (c["box"][0] + c["box"][2]) // 2] > SPECK_ALONE_PX * s]
    if specks:
        erase(a, ink, np.isin(lab_c, [c["id"] for c in specks]))
        notes.append(f"{len(specks)} speck(s) removed" if fix else f"{len(specks)} speck(s) found")

    # tiny holes ("too busy") and leaks
    labels, count, _ = regions(ink)
    sizes = np.bincount(labels.ravel(), minlength=count + 1)
    border = np.unique(np.concatenate([labels[0], labels[-1], labels[:, 0], labels[:, -1]]))
    holes = [i for i in range(1, count + 1) if sizes[i] < HOLE_FILL_PX * s * s and i not in border]
    if holes:
        fill = ndimage.binary_dilation(np.isin(labels, holes), structure=EIGHT, iterations=2)
        ink |= fill
        a[fill] = 255
        notes.append(f"{len(holes)} tiny hole(s) filled" if fix else f"{len(holes)} tiny hole(s) found")
    min_tap = max(1, (w * h) // APP_MERGE_DIV)
    add, nbridge = bridge_gaps(ink, s)
    if add is None:
        notes.append("bridge step skipped (scikit-image missing)")
    elif nbridge:
        ink |= add
        a[add] = 255
        notes.append(f"{nbridge} line gap(s) bridged (fill would leak)" if fix
                     else f"{nbridge} line gap(s) to bridge (fill would leak)")
    add, nthin = thicken_thin(ink, s)
    if add.any():
        ink |= add
        a[add] = 255
        notes.append("thin line(s) thickened" if fix else "thin line(s) found")
    closed = ndimage.binary_closing(ink, structure=disk(max(2, round(3 * s))))
    if big_regions(closed, min_tap) > big_regions(ink, min_tap):
        add = closed & ~ink
        ink |= add
        a[add] = 255
        notes.append("line gap(s) closed (fill would leak)" if fix else "line gap(s) found (fill would leak)")

    # frame left on the sheet
    long_rows = (ink.sum(axis=1) > 0.55 * w).sum()
    long_cols = (ink.sum(axis=0) > 0.55 * h).sum()
    if long_rows >= 2 and long_cols >= 2:
        looks.append("a page frame line may be left on the sheet")

    # canvas: size, margin, centre
    ys, xs = np.where(ink)
    transform = None
    want = (LONG, SHORT) if w >= h else (SHORT, LONG)
    x0, x1, y0, y1 = xs.min(), xs.max() + 1, ys.min(), ys.max() + 1
    m = MARGIN * s
    off_centre = abs((x0 + x1) / 2 - w / 2) > 0.03 * w or abs((y0 + y1) / 2 - h / 2) > 0.03 * h
    problems = []
    if size != want:
        problems.append(f"size {w}x{h}, want {want[0]}x{want[1]}")
    if min(x0, y0, w - x1, h - y1) < m * 0.9:
        problems.append("figure too near the edge")
    if off_centre:
        problems.append("figure off-centre")
    too_small = (x1 - x0) < SMALL_FIGURE * (w - 2 * m) and (y1 - y0) < SMALL_FIGURE * (h - 2 * m)
    if too_small:
        problems.append("figure too small")
    out_a = a
    if problems:
        cw, ch = x1 - x0, y1 - y0
        scale = min((want[0] - 2 * MARGIN) / cw, (want[1] - 2 * MARGIN) / ch)
        if size == want and not too_small:
            scale = min(scale, 1.0)
        scale = min(scale, MAX_ENLARGE)
        if fix:
            crop = Image.fromarray(a).crop((x0, y0, x1, y1))
            crop = crop.resize((max(1, round(cw * scale)), max(1, round(ch * scale))), Image.LANCZOS)
            canvas = Image.new("L", want, 0)
            ox, oy = (want[0] - crop.width) // 2, (want[1] - crop.height) // 2
            canvas.paste(crop, (ox, oy))
            out_a = np.array(canvas)
            transform = (x0, y0, scale, ox, oy, want)
            if barrier is not None:  # the barrier moves with the drawing
                moved = Image.new("L", want, 0)
                part = Image.fromarray(barrier.astype(np.uint8) * 255).crop((x0, y0, x1, y1))
                moved.paste(part.resize(crop.size, Image.LANCZOS), (ox, oy))
                barrier = np.array(moved) > 128
            ink = out_a > 128
            size = want
            w, h = size
            s = scale_of(size)
            notes.append("canvas refitted (" + ", ".join(problems) + ")")
        else:
            notes.append("canvas problem (" + ", ".join(problems) + ")")

    # line thickness against the theme
    width = line_width(ink)
    target_line = target_line * scale_of(size)
    if target_line and width and (width > target_line * (1 + LINE_TOLERANCE) or width < target_line * THIN_BELOW):
        if fix and width < target_line:
            out_a = ndimage.grey_dilation(out_a, footprint=disk(1))   # one step; thinning is never done: it erases fine face lines
            notes.append(f"lines {width:.1f} px -> {line_width(out_a > 128):.1f} px (theme {target_line:.1f} px)")
        else:
            notes.append(f"lines {width:.1f} px, theme {target_line:.1f} px")
        ink = out_a > 128

    # lines that run off the cut edge of the picture: close them, or the fill leaks into the paper
    if barrier is not None:
        ink = ink | barrier
    added, nclosed = cut_edges(ink, max(2, round(line_width(ink))), max(1, (w * h) // APP_MERGE_DIV))
    if nclosed:
        ink = ink | added
        notes.append(f"{nclosed} cut edge(s) closed in the barrier (fill would leak)" if fix
                     else f"{nclosed} cut edge(s) found (fill would leak)")

    # busy and tap size, on the final picture
    labels, count, _ = regions(ink)
    sizes = np.bincount(labels.ravel(), minlength=count + 1)
    border = np.unique(np.concatenate([labels[0], labels[-1], labels[:, 0], labels[:, -1]]))
    min_tap = max(1, (w * h) // APP_MERGE_DIV)
    tappable = [i for i in range(1, count + 1) if sizes[i] >= min_tap and i not in border]
    small = [i for i in range(1, count + 1) if HOLE_FILL_PX * s * s <= sizes[i] < min_tap and i not in border]
    if len(tappable) > MAX_AREAS:
        looks.append(f"{len(tappable)} areas: busy for a young child (limit {MAX_AREAS})")
    if len(tappable) < MIN_AREAS:
        looks.append("fewer than 2 tappable areas")
    if small:
        notes.append(f"{len(small)} small area(s) join a neighbour in the app (info)")

    # colour map
    meta = {"areas": len(tappable)}
    use = remap(colours, transform, img.size, size) if colours else colours
    if fix and use:
        on_ink = [c for c in use if not c.get("iris")   # an iris circle has its centre on the pupil
                  and ink[min(h - 1, int(c["at"][1] * h)), min(w - 1, int(c["at"][0] * w))]]
        use = [c for c in use if c not in on_ink]
        if on_ink:
            notes.append(f"{len(on_ink)} colour point(s) dropped (their area is now ink)")
    c_looks, c_infos = colour_looks(labels, tappable, [c for c in use or [] if not c.get("iris")], size, s)
    looks += c_looks
    notes += [i + " (info)" for i in c_infos]
    meta["colours"] = len(use or [])
    meta["kept"] = use
    if barrier is not None:
        added = added | barrier
    meta["barrier"] = added if added.any() else None

    rgba = np.zeros((h, w, 4), np.uint8)
    rgba[..., 3] = out_a
    return Image.fromarray(rgba, "RGBA"), notes, looks, boxes, transform, meta


def colour_looks(labels, tappable, colours, size, s):
    w, h = size
    out, infos = [], []
    if not colours:
        return ["no colour map yet: run tools/colour_map.py areas, then apply"], infos
    covered, on_line = set(), 0
    dist = ndimage.distance_transform_edt(labels > 0)
    for c in colours:
        fx, fy = c["at"]
        px, py = fx * w, fy * h
        if not (0 <= int(px) < w and 0 <= int(py) < h):
            continue
        lab = labels[int(py), int(px)]
        if lab == 0:
            on_line += 1
        else:
            covered.add(int(lab))
    missing = [i for i in tappable if i not in covered]
    if missing:
        out.append(f"{len(missing)} of {len(tappable)} areas have no colour")
    if on_line:
        out.append(f"{on_line} colour point(s) sit on a line")
    if tappable:
        radius = ndimage.maximum(dist, labels, tappable)
        tight = sum(1 for r in radius if r < BADGE_RADIUS * s)
        if tight:  # the app draws smaller badges there and fills tiny areas itself
            infos.append(f"{tight} area(s) get a small number badge")
        if len({c["hex"] for c in colours}) > 8:
            infos.append(f"{len({c['hex'] for c in colours})} distinct colours (the app numbers 8)")
    return out, infos


# ---------- theme level ----------

def remap(colours, transform, old_size, new_size):
    if not colours or transform is None:
        return colours
    x0, y0, scale, ox, oy, _ = transform
    out = []
    for c in colours:
        px, py = c["at"][0] * old_size[0], c["at"][1] * old_size[1]
        nx, ny = (px - x0) * scale + ox, (py - y0) * scale + oy
        extra = {"iris": round(c["iris"] * scale * old_size[0] / new_size[0], 5)} if c.get("iris") else {}
        out.append(c | extra | {"at": [round(nx / new_size[0], 4), round(ny / new_size[1], 4)]})
    return out


def file_checks(theme_id, sheet, folder):
    looks = []
    img_path = folder / sheet["image"]
    if img_path.stat().st_size > MAX_SHEET_BYTES:
        looks.append(f"sheet file is {img_path.stat().st_size / 1e6:.1f} MB (limit {MAX_SHEET_BYTES / 1e6:.1f})")
    thumb = folder / sheet.get("thumb", "")
    if not sheet.get("thumb") or not thumb.exists():
        looks.append("thumbnail missing")
    else:
        with Image.open(thumb) as t:
            if max(t.size) != THUMB_LONG:
                looks.append(f"thumbnail is {max(t.size)} px (want {THUMB_LONG})")
    import re
    if not re.fullmatch(re.escape(theme_id) + r"-\d\d(-[a-z0-9]+)?", sheet["id"]) or sheet["image"] != sheet["id"] + ".png":
        looks.append(f"id or file name does not follow {theme_id}-NN or {theme_id}-NN-name")
    return looks


def make_thumb(sheet: Image.Image) -> Image.Image:
    t = Image.new("RGB", sheet.size, "white")
    t.paste(sheet, mask=sheet.split()[3])
    t.thumbnail((THUMB_LONG, THUMB_LONG), Image.LANCZOS)
    return t


def font(size):
    for n in ("DejaVuSans.ttf", "arial.ttf"):
        try:
            return ImageFont.truetype(n, size)
        except OSError:
            pass
    return ImageFont.load_default()


def contact_sheet(results, path: Path):
    cols = 4
    cw, ch, bar = 300, 400, 26
    rows = (len(results) + cols - 1) // cols
    sheet = Image.new("RGB", (cols * cw, rows * (ch + bar)), "white")
    d = ImageDraw.Draw(sheet)
    f = font(15)
    colour = {"PASS": (60, 160, 80), "FIXED": (230, 160, 30), "FIXABLE": (230, 160, 30), "LOOK": (200, 50, 50)}
    for k, r in enumerate(results):
        x, y = (k % cols) * cw, (k // cols) * (ch + bar)
        d.rectangle([x, y, x + cw - 1, y + bar - 1], fill=colour[r["status"]])
        d.text((x + 6, y + 4), f"{r['id']}  {r['status']}", fill="white", font=f)
        img = r["image"]
        scale = min((cw - 8) / img.width, (ch - 8) / img.height)
        small = img.resize((max(1, int(img.width * scale)), max(1, int(img.height * scale))), Image.LANCZOS)
        flat = Image.new("RGB", small.size, "white")
        flat.paste(small, mask=small.split()[3])
        dd = ImageDraw.Draw(flat)
        for b in r["boxes"]:
            dd.rectangle([b[0] * scale, b[1] * scale, b[2] * scale, b[3] * scale], outline=(220, 0, 0), width=3)
        sheet.paste(flat, (x + (cw - flat.width) // 2, y + bar + (ch - flat.height) // 2))
        d.rectangle([x, y, x + cw - 1, y + ch + bar - 1], outline=(200, 200, 200))
    sheet.save(path)


def run(args):
    folder = Path(args.theme)
    data = json.loads((folder / "theme.json").read_text(encoding="utf-8"))
    out = Path(args.out)
    out.mkdir(parents=True, exist_ok=True)
    fix = args.cmd == "fix"
    theme_out = out / data["id"]
    if fix:
        theme_out.mkdir(parents=True, exist_ok=True)

    sheets = data["sheets"]
    imgs = {s["id"]: Image.open(folder / s["image"]).convert("RGBA") for s in sheets}
    widths = []
    for s in sheets:
        a = np.array(imgs[s["id"]].split()[3]) > 128
        widths.append(line_width(a) * LONG / max(imgs[s["id"]].size))
    target = args.line or float(np.median([x for x in widths if x] or [0]))

    results = []
    for s in sheets:
        img = imgs[s["id"]]
        res = process(img, target, fix, s.get("colours"), args.titles, args.max_removed,
                      args.erase.get(s["id"]),
                      np.array(Image.open(folder / s["barrier"]).convert("L")) < 128 if s.get("barrier") else None)
        new, notes, looks, boxes, transform, meta = res
        looks = looks + file_checks(data["id"], s, folder)
        changes = any("(info)" not in n for n in notes)
        status = "LOOK" if looks else (("FIXED" if fix else "FIXABLE") if changes else "PASS")
        results.append({"id": s["id"], "status": status, "fixed": notes, "look": looks,
                        "boxes": boxes, "image": new, "meta": {k: v for k, v in meta.items() if k not in ("kept", "barrier")}})
        if fix:
            new.save(theme_out / s["image"])
            make_thumb(new).save(theme_out / s["thumb"])
            if s.get("colours"):
                s["colours"] = meta["kept"]
            if meta["barrier"] is not None:
                s["barrier"] = save_barrier(theme_out, s["id"], meta["barrier"])
            print(f"{s['id']}: {status}")
    if fix:
        (theme_out / "theme.json").write_text(json.dumps(data, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")

    contact_sheet(results, out / "contact.png")
    lines = [f"# Sheet quality: {data['id']} ({'fix' if fix else 'check'})", "",
             f"Line width target: {target:.1f} px. Sheets: {len(results)}. "
             + ", ".join(f"{k} {sum(r['status'] == k for r in results)}" for k in ("PASS", "FIXED", "FIXABLE", "LOOK")), ""]
    for r in results:
        lines.append(f"- **{r['id']}** {r['status']} ({r['meta'].get('areas', '?')} areas, {r['meta'].get('colours', 0)} colours)")
        lines += [f"  - {'fixed' if fix else 'fixable'}: {n}" for n in r["fixed"]] + [f"  - look: {n}" for n in r["look"]]
    (out / "report.md").write_text("\n".join(lines) + "\n", encoding="utf-8")
    (out / "report.json").write_text(json.dumps(
        [{k: v for k, v in r.items() if k not in ("image", "boxes")} for r in results], indent=2, ensure_ascii=False),
        encoding="utf-8")
    print("\n".join(lines))
    return 0


def save_barrier(folder: Path, sheet_id: str, mask) -> str:
    """The sheet's invisible fill barrier: white, black where the fill must stop. The app never shows it."""
    name = f"{sheet_id}-barrier.png"
    Image.fromarray(np.where(mask, 0, 255).astype(np.uint8)).save(folder / name, optimize=True)
    return name


def close_edges(args):
    """Only the cut-edge step, on sheets that are already clean: writes a copy of the theme with the
    closing lines in an invisible barrier file (the drawing is not changed). Colour points that land on a new line are dropped."""
    folder = Path(args.theme)
    data = json.loads((folder / "theme.json").read_text(encoding="utf-8"))
    out = Path(args.out)
    theme_out = out / data["id"]
    theme_out.mkdir(parents=True, exist_ok=True)
    for f in folder.iterdir():
        if f.is_file() and f.name != "theme.json":
            (theme_out / f.name).write_bytes(f.read_bytes())
    changed = 0
    for sh in data["sheets"]:
        img = Image.open(folder / sh["image"]).convert("RGBA")
        w, h = img.size
        arr = np.array(img)
        ink = arr[..., 3] > 128
        if sh.get("barrier"):
            ink = ink | (np.array(Image.open(folder / sh["barrier"]).convert("L")) < 128)
        added, n = cut_edges(ink, max(2, round(line_width(ink))), max(1, (w * h) // APP_MERGE_DIV))
        print(f"{sh['id']}: {n} cut edge(s) closed")
        if not n:
            continue
        changed += 1
        if sh.get("barrier"):
            added = added | (np.array(Image.open(folder / sh["barrier"]).convert("L")) < 128)
        sh["barrier"] = save_barrier(theme_out, sh["id"], added)
        if sh.get("colours"):
            sh["colours"] = [c for c in sh["colours"]
                             if c.get("iris") or not added[min(h - 1, int(c["at"][1] * h)), min(w - 1, int(c["at"][0] * w))]]
    (theme_out / "theme.json").write_text(json.dumps(data, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"{changed} of {len(data['sheets'])} sheets changed")
    return 0


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("cmd", choices=["check", "fix", "edges"])
    p.add_argument("--theme", required=True)
    p.add_argument("--out", required=True)
    p.add_argument("--titles", action="store_true", help="fix: also remove big title lettering (check the contact sheet)")
    p.add_argument("--max-removed", type=float, default=MAX_REMOVED,
                   help="fix: most ink share text removal may take (default 0.30); raise it for big titles")
    p.add_argument("--erase", action="append", default=[], metavar="SHEET:X0,Y0,X1,Y1",
                   help="fix: erase small ink pieces centred in a box (fractions 0 to 1 of the sheet); add ,all after the four numbers to erase big pieces too; repeatable")
    p.add_argument("--line", type=float, default=0, help="line width in px at 2048; default: median of the theme")
    args = p.parse_args()
    boxes = {}
    for item in args.erase:
        sid, _, nums = item.partition(":")
        parts = nums.split(",")
        boxes.setdefault(sid, []).append(tuple(float(v) for v in parts[:4]) + (len(parts) > 4 and parts[4] == "all",))
    args.erase = boxes
    return close_edges(args) if args.cmd == "edges" else run(args)


if __name__ == "__main__":
    sys.exit(main())
