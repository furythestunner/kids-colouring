"""Completes the colour map of every sheet of a theme, with fixed rules (no AI, same answer every run).

  uv run --with pillow --with numpy --with scipy python -I tools/sheet_colours.py --theme <theme folder> --out <new folder>

Writes a copy of the theme to <new folder>/<theme id>/ and <new folder>/colours.png (every sheet painted with its
colour map, so a human sees at once whether the colours are right).

Per sheet:
  - Sheet with a colour map: every area without a colour takes the colour of the nearest named
    area. The app does the same at run time for big areas; this makes it complete in the file, for every size.
  - Sheet without a colour map and a subject in SUBJECTS (the word after the number in the id, e.g. hazi-01-kutya):
    body colour for big areas, accent colour for small areas that touch the paper (ears, hooves, beak),
    spot colour for medium areas inside the body (spots, patches), near black for tiny areas inside the body
    (eyes, nostrils). A subject that is not listed: LOOK, a human gives the colours.
  - Eyes: a pair of similar areas, each with a compact ink mark (pupil, iris) in the upper part of the figure, is
    coloured white (FFFFFF) and never gets another colour, also not from the nearest-colour rule.
  - A colour point that sits on a line is moved to the area's best spot.
The sheet's barrier file is respected (same areas as the app).
"""
import argparse
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

sys.path.insert(0, str(Path(__file__).resolve().parent))
import colour_map as cm  # noqa: E402
import sheet_quality as sq  # noqa: E402
import sheet_characters as sch  # noqa: E402

DARK = "3B2F2F"
# subject: (body, accent, spot). accent = ears, hooves, beak, comb; spot = patches inside the body.
SUBJECTS = {
    "kutya": ("C98B4F", "8A5A2B", "8A5A2B"), "cica": ("E8A04A", "C9792B", "C9792B"),
    "nyuszi": ("D9D2C7", "F2A7B8", "F2A7B8"), "malac": ("F4B6C2", "E58CA0", "E58CA0"),
    "tehen": ("F2EFE9", "3B2F2F", "3B2F2F"), "lo": ("A8643A", "3B2F2F", "5C3A21"),
    "birka": ("F2EFE9", "6E5A4A", "6E5A4A"), "barany": ("F2EFE9", "6E5A4A", "6E5A4A"),
    "kecske": ("E9E1D3", "8A7A66", "8A7A66"), "kacsa": ("F6D84A", "F28C28", "F6D84A"),
    "tyuk": ("C9783A", "E53935", "E8B06A"), "kakas": ("C9783A", "E53935", "2E7D6B"),
    "szamar": ("9A9A9A", "6B6B6B", "6B6B6B"), "pulyka": ("8A5A2B", "E53935", "D9A441"),
    "horcsog": ("E3B06A", "F2A7B8", "F2EFE9"), "tengerimalac": ("C98B4F", "F2A7B8", "F2EFE9"),
    "csibe": ("F6D84A", "F28C28", "F6D84A"), "poni": ("C98B4F", "3B2F2F", "F2EFE9"),
    "aranyhal": ("CDE8F5", "F28C28", "F28C28"),
    "elefant": ("9AA5B1", "7C8794", "F2A7B8"), "oroszlan": ("E3A93C", "A8641F", "A8641F"),
    "zsiraf": ("F2C94C", "A8641F", "A8641F"), "majom": ("A8703F", "E3B58A", "E3B58A"),
    "medve": ("8A5A2B", "5C3A21", "E3B58A"), "zebra": ("F2EFE9", "3B3B3B", "3B3B3B"),
    "vizilo": ("8E7FA8", "6F6288", "F2A7B8"), "orrszarvu": ("9AA5B1", "7C8794", "7C8794"),
    "tigris": ("F28C28", "3B2F2F", "3B2F2F"), "farkas": ("8F9AA6", "5E6A76", "F2EFE9"),
    "szarvas": ("B07A45", "6B4A2B", "F2EFE9"), "koala": ("A9B2BC", "6B7480", "6B7480"),
    "kenguru": ("C98B4F", "8A5A2B", "E3B58A"), "bagoly": ("A8703F", "F2A42E", "E3B58A"),
    "teve": ("D9B26A", "A8803F", "A8803F"), "mosomedve": ("9A9A9A", "3B2F2F", "3B2F2F"),
    "beka": ("6FBF4A", "3F8F2A", "F6D84A"),
    # Járművek (jarmu): body, wheels and small parts, windows and details
    "auto": ("E53935", "3B3B3B", "9FD3F0"), "vonat": ("2E86DE", "3B3B3B", "9FD3F0"),
    "repulo": ("DDE3EA", "E53935", "9FD3F0"), "hajo": ("E53935", "2E86DE", "F6D84A"),
    "traktor": ("2E9E4A", "3B3B3B", "F6D84A"), "tuzolto": ("E53935", "3B3B3B", "DDE3EA"),
    "busz": ("F6C928", "3B3B3B", "9FD3F0"), "bicikli": ("2E86DE", "3B3B3B", "E53935"),
    "helikopter": ("E53935", "3B3B3B", "9FD3F0"), "raketa": ("DDE3EA", "E53935", "2E86DE"),
    "teherauto": ("2E86DE", "3B3B3B", "F6C928"), "mento": ("F2EFE9", "E53935", "9FD3F0"),
    "motor": ("E53935", "3B3B3B", "9AA5B1"), "ballon": ("E53935", "8A5A2B", "F6C928"),
    "tengeralattjaro": ("F6C928", "3B3B3B", "9FD3F0"), "kotro": ("9AA5B1", "F6C928", "3B3B3B"),
    "villamos": ("F6C928", "3B3B3B", "9FD3F0"), "roller": ("2E9E4A", "3B3B3B", "E53935"),
    "billenos": ("F28C28", "3B3B3B", "9AA5B1"), "gozmozdony": ("3B3B3B", "E53935", "F6C928"),
    "iskolabusz": ("F6C928", "3B3B3B", "9FD3F0"),
    # Tenger (viz)
    "hal": ("4DA6E8", "F28C28", "F6D84A"), "teknos": ("6FBF4A", "A8803F", "F6D84A"),
    "rak": ("E53935", "F28C28", "F28C28"), "tengericsillag": ("F28C28", "E53935", "F6D84A"),
    "polip": ("8E7FA8", "6F6288", "F2A7B8"), "csikohal": ("F6C928", "F28C28", "F28C28"),
    "medusza": ("C9A8E8", "F2A7B8", "F2A7B8"), "kagylo": ("F2C9B8", "F2A7B8", "F2EFE9"),
    "vilagitoto": ("F2EFE9", "E53935", "F6C928"), "gombahal": ("F6C928", "F28C28", "F6D84A"),
    "bohochal": ("F28C28", "F2EFE9", "3B2F2F"), "siraly": ("F2EFE9", "F28C28", "9AA5B1"),
    "kalozhajo": ("8A5A2B", "F2EFE9", "3B3B3B"), "hattyu": ("F2EFE9", "F28C28", "F2EFE9"),
    "capa": ("9AA5B1", "F2EFE9", "F2EFE9"),
    # Gyümölcs, Otthon, Kert
    "alma": ("E2413C", "3FB35C", "8A5A3B"),
    "korte": ("8CCF3F", "3FB35C", "8A5A3B"),
    "repa": ("F39A1E", "3FB35C", "F39A1E"),
    "eper": ("E2413C", "3FB35C", "F7CD2E"),
    "szolo": ("8C55D6", "3FB35C", "8C55D6"),
    "cseresznye": ("E2413C", "3FB35C", "8A5A3B"),
    "ananasz": ("F7CD2E", "3FB35C", "F39A1E"),
    "dinnye": ("E2413C", "3FB35C", "E2413C"),
    "paradicsom": ("E2413C", "3FB35C", "E2413C"),
    "tok": ("F39A1E", "3FB35C", "F39A1E"),
    "kukorica": ("F7CD2E", "3FB35C", "F7CD2E"),
    "paprika": ("E2413C", "3FB35C", "E2413C"),
    "gomba": ("E2413C", "E0AC69", "FFFFFF"),
    "uborka": ("3FB35C", "8CCF3F", "8CCF3F"),
    "krumpli": ("E0AC69", "8A5A3B", "8A5A3B"),
    "hagyma": ("E0AC69", "8A5A3B", "F7CD2E"),
    "retek": ("E2413C", "3FB35C", "FFFFFF"),
    "kosar": ("E0AC69", "3FB35C", "E2413C"),
    "brokkoli": ("3FB35C", "8CCF3F", "8CCF3F"),
    "haz": ("F7CD2E", "E2413C", "81D4FA"),
    "maci": ("8A5A3B", "E0AC69", "E0AC69"),
    "baba": ("F8BBD0", "F7CD2E", "FFFFFF"),
    "lufi": ("E2413C", "8A5A3B", "E2413C"),
    "sarkany": ("3D6FE0", "E2413C", "F7CD2E"),
    "torony": ("E2413C", "3D6FE0", "F7CD2E"),
    "hinta": ("E2413C", "8A5A3B", "F7CD2E"),
    "agy": ("81D4FA", "8A5A3B", "FFFFFF"),
    "szek": ("3FB35C", "8A5A3B", "F7CD2E"),
    "bogre": ("3D6FE0", "3D6FE0", "FFFFFF"),
    "lampa": ("F7CD2E", "E2413C", "F39A1E"),
    "esernyo": ("E2413C", "8A5A3B", "F7CD2E"),
    "csizma": ("F7CD2E", "8A5A3B", "F39A1E"),
    "kalap": ("E0AC69", "8A5A3B", "E2413C"),
    "ajandek": ("E2413C", "F7CD2E", "F7CD2E"),
    "torta": ("F8BBD0", "F7CD2E", "E2413C"),
    "hintalo": ("E0AC69", "8A5A3B", "E2413C"),
    "vodor": ("E2413C", "F7CD2E", "81D4FA"),
    "robot": ("9E9E9E", "E2413C", "81D4FA"),
    "virag": ("F8BBD0", "3FB35C", "F7CD2E"),
    "fa": ("3FB35C", "8A5A3B", "E2413C"),
    "katica": ("E2413C", "3B2F2F", "3B2F2F"),
    "meh": ("F7CD2E", "81D4FA", "3B2F2F"),
    "csiga": ("E0AC69", "8CCF3F", "8A5A3B"),
    "pillango": ("F39A1E", "8C55D6", "F7CD2E"),
    "napraforgo": ("F7CD2E", "3FB35C", "8A5A3B"),
    "tulipan": ("E2413C", "3FB35C", "E2413C"),
    "hernyo": ("8CCF3F", "3FB35C", "F7CD2E"),
    "szitakoto": ("81D4FA", "3D6FE0", "3D6FE0"),
    "hangya": ("8A5A3B", "3B2F2F", "8A5A3B"),
    "kanna": ("3D6FE0", "9E9E9E", "F7CD2E"),
    "feszek": ("8A5A3B", "3FB35C", "F7CD2E"),
    "madar": ("3D6FE0", "8A5A3B", "F7CD2E"),
    "szivarvany": ("81D4FA", "FFFFFF", "F7CD2E"),
    "nap": ("F7CD2E", "F39A1E", "F39A1E"),
    "level": ("3FB35C", "8A5A3B", "8CCF3F"),
    "pok": ("9E9E9E", "9E9E9E", "FFFFFF"),
    "saska": ("8CCF3F", "3FB35C", "3FB35C"),
    "talicska": ("3FB35C", "8A5A3B", "9E9E9E"),
    "torpe": ("3D6FE0", "E2413C", "F8BBD0"),
}

# Muddy tones become the app's cartoon palette (Palette.swift), so the colour-by-number colours look cheerful (2026-12-16).
SNAP = {
 "F2EFE9": "FFFFFF",
 "D9D2C7": "E0AC69",
 "E9E1D3": "FFFFFF",
 "DDE3EA": "81D4FA",
 "CDE8F5": "81D4FA",
 "9FD3F0": "81D4FA",
 "F6C928": "F7CD2E",
 "F6D84A": "F7CD2E",
 "F2C94C": "F7CD2E",
 "F28C28": "F39A1E",
 "E53935": "E2413C",
 "2E86DE": "3D6FE0",
 "4DA6E8": "3EC1D3",
 "2E9E4A": "3FB35C",
 "6FBF4A": "8CCF3F",
 "3F8F2A": "1B5E20",
 "2E7D6B": "3FB35C",
 "8A5A2B": "8A5A3B",
 "6B4A2B": "8A5A3B",
 "A8641F": "8A5A3B",
 "A8643A": "8A5A3B",
 "A8703F": "8A5A3B",
 "A8803F": "8A5A3B",
 "C9783A": "8A5A3B",
 "C98B4F": "E0AC69",
 "B07A45": "E0AC69",
 "D9B26A": "E0AC69",
 "E3B06A": "E0AC69",
 "D9A441": "E0AC69",
 "E3B58A": "E0AC69",
 "E3A93C": "F39A1E",
 "E8A04A": "F39A1E",
 "C9792B": "F39A1E",
 "9AA5B1": "9E9E9E",
 "8F9AA6": "9E9E9E",
 "A9B2BC": "9E9E9E",
 "9A9A9A": "9E9E9E",
 "8A7A66": "8A5A3B",
 "6E5A4A": "8A5A3B",
 "8E7FA8": "8C55D6",
 "6F6288": "8C55D6",
 "C9A8E8": "CE93D8",
 "F2A7B8": "F8BBD0",
 "F4B6C2": "F8BBD0",
 "E58CA0": "F07BB5",
 "F2C9B8": "F8BBD0"
}
SUBJECTS = {k: tuple(SNAP.get(c, c) for c in v) for k, v in SUBJECTS.items()}
PAPER_POCKET = 0.015   # share of the sheet: an unnamed area this big on the sheet edge is paper
TINY_ENCLOSED = 0.004   # share of the sheet: smaller and inside the body = eye or nostril
BIG = 0.012             # share of the sheet: bigger = body


def subject_of(sheet_id: str):
    parts = sheet_id.split("-")
    return parts[2] if len(parts) > 2 else None


def barrier_of(folder: Path, sheet: dict):
    return cm.load_barrier(folder, sheet)


def neighbours(labels: np.ndarray, background: int):
    """label -> set of touching labels (through the walls, 3 px reach)."""
    near = {}
    for dx, dy in ((3, 0), (0, 3), (3, 3), (3, -3)):
        a = labels[max(0, -dy):labels.shape[0] - max(0, dy), :labels.shape[1] - dx]
        b = labels[max(0, dy):, dx:][:a.shape[0]]
        m = (a != b) & (a != 0) & (b != 0)
        for p, q in set(zip(a[m].tolist(), b[m].tolist())):
            near.setdefault(p, set()).add(q)
            near.setdefault(q, set()).add(p)
    return near


def subject_map(r: dict, palette) -> dict:
    body, accent, spot = palette
    total = r["width"] * r["height"]
    bg = r["background"]
    near = neighbours(r["labels"], bg)
    out = {}
    for i, a in r["areas"].items():
        if i == bg:
            continue
        share = a["pixels"] / total
        touches_bg = bg in near.get(i, set())
        if share >= BIG:
            out[i] = body
        elif touches_bg:
            out[i] = accent
        elif share < TINY_ENCLOSED:
            out[i] = DARK
        else:
            out[i] = spot
    return out


def complete(r: dict, named: dict) -> dict:
    """Every area without a colour takes the colour of the nearest named area (by sample point)."""
    bg = r["background"]
    pts = [(r["areas"][i]["px"], h) for i, h in named.items() if i in r["areas"] and i != bg]
    out = dict(named)
    if not pts:
        return out
    h, w = r["labels"].shape
    edge = set(np.unique(np.concatenate([r["labels"][0], r["labels"][-1], r["labels"][:, 0], r["labels"][:, -1]])).tolist())
    for i, a in r["areas"].items():
        if i == bg or i in out:
            continue
        if i in edge and a["pixels"] >= PAPER_POCKET * w * h:
            out[i] = "FFFFFF"       # a big unnamed area on the sheet edge is paper cut off by lines (hair strands, a skirt edge), not figure
            continue
        x, y = a["px"]
        out[i] = min(pts, key=lambda p: (p[0][0] - x) ** 2 + (p[0][1] - y) ** 2)[1]
    return out


def existing_named(r: dict, colours: list) -> dict:
    """Existing colour points -> label (a point on a line is looked up in its neighbourhood)."""
    w, h = r["width"], r["height"]
    named = {}
    for c in cm.area_points(colours):
        x, y = int(c["at"][0] * w), int(c["at"][1] * h)
        x, y = min(max(x, 0), w - 1), min(max(y, 0), h - 1)
        lab = int(r["labels"][y, x])
        if lab == 0:
            win = r["labels"][max(0, y - 6):y + 7, max(0, x - 6):x + 7]
            vals = win[win != 0]
            lab = int(np.bincount(vals).argmax()) if vals.size else 0
        if lab and lab != r["background"]:
            named.setdefault(lab, c["hex"].upper())
    return named


def paint(r: dict, art: Image.Image, colours: dict) -> Image.Image:
    table = np.full((int(r["labels"].max()) + 1, 3), 255, np.uint8)
    for k, v in colours.items():
        table[k] = tuple(int(v[j:j + 2], 16) for j in (0, 2, 4))
    img = Image.fromarray(table[r["labels"]], "RGB").convert("RGBA")
    img.alpha_composite(art)
    return img.convert("RGB")


def find_eyes(art: Image.Image, r: dict, ink: np.ndarray):
    """Labels of the two areas that hold the eyes: a pair of similar areas, each with a compact ink mark inside
    (pupil, iris ring), in the upper part of the figure. A single mark (a nose) is not an eye. Returns a set of labels."""
    h, w = ink.shape
    if not ink.any():
        return set()
    ys, xs = np.nonzero(ink)
    top, bottom = ys.min(), ys.max()
    # solid marks (pupils, noses) = the thick parts of the ink; thin lines are cut away, so a pupil that touches a line still counts
    rt = max(4, int(round(1.8 * sq.line_width(ink))))
    core = ndimage.distance_transform_edt(ink) > rt
    ink = ink & (ndimage.distance_transform_edt(~core) <= rt + 1)
    lab_i, n = ndimage.label(ink, structure=np.ones((3, 3), bool))
    boxes = ndimage.find_objects(lab_i)
    cands = {}
    for i, sl in enumerate(boxes, start=1):
        bh, bw = sl[0].stop - sl[0].start, sl[1].stop - sl[1].start
        if not (0.004 * w <= max(bh, bw) <= 0.12 * w) or max(bh, bw) > 2.2 * min(bh, bw):
            continue
        y0, y1, x0, x1 = max(0, sl[0].start - 6), min(h, sl[0].stop + 6), max(0, sl[1].start - 6), min(w, sl[1].stop + 6)
        comp = lab_i[y0:y1, x0:x1] == i
        ring = ndimage.binary_dilation(comp, iterations=4) & ~comp
        around = r["labels"][y0:y1, x0:x1][ring]
        around = around[around != 0]
        if around.size < 0.5 * ring.sum():
            continue
        vals, cnt = np.unique(around, return_counts=True)
        region = int(vals[cnt.argmax()])
        if cnt.max() < 0.5 * around.size or region == r["background"]:
            continue
        cy = (sl[0].start + sl[0].stop) / 2
        if cy > top + 0.7 * (bottom - top):
            continue
        a = r["areas"].get(region)
        if not a or a["pixels"] > 0.08 * w * h or a["pixels"] < 1.2 * comp.sum():
            continue
        cands.setdefault(region, []).append((int(comp.sum()), (sl[1].start + sl[1].stop) / 2, cy))
    best = {k: max(v) for k, v in cands.items()}
    eyes = set()
    keys = sorted(best)
    for x in range(len(keys)):
        for y in range(x + 1, len(keys)):
            a, b = keys[x], keys[y]
            pa, pb = r["areas"][a]["pixels"], r["areas"][b]["pixels"]
            ma, mb = best[a], best[b]
            if 0.35 <= pa / pb <= 2.8 and 0.4 <= ma[0] / mb[0] <= 2.5 and abs(ma[2] - mb[2]) < 0.6 * max(1, abs(ma[1] - mb[1])):
                eyes |= {a, b}
    # A single eye (a profile, a half-hidden face): a candidate on about the same height as the highest one, when
    # that one is not part of a pair. The nose sits lower than the eyes, so it is left out.
    if not eyes and best:
        first = min(v[2] for v in best.values())
        span = bottom - top
        for k, v in best.items():
            if v[2] <= first + 0.04 * span and r["areas"][k]["pixels"] > 2.5 * v[0]:
                eyes.add(k)
    return eyes


def process_sheet(folder: Path, sheet: dict):
    art = cm.load_art(folder / sheet["image"])
    r = cm.compute(art, barrier_of(folder, sheet), sheet.get("colours"))
    named = existing_named(r, sheet.get("colours"))
    marked = {}                                                    # areas with an "eye" point keep mark and colour
    for c in sheet.get("colours") or []:
        x, y = int(c["at"][0] * r["width"]), int(c["at"][1] * r["height"])
        if c.get("eye") and 0 <= x < r["width"] and 0 <= y < r["height"]:
            marked.setdefault(int(r["labels"][y, x]), c["hex"].upper())
    marked = {i: hx for i, hx in marked.items() if i in r["areas"] and i != r["background"]}
    irises = [c for c in sheet.get("colours") or [] if c.get("iris")]   # circles, no areas: kept as they are
    look = None
    if not named:
        sub = subject_of(sheet["id"])
        if sub in SUBJECTS:
            named = subject_map(r, SUBJECTS[sub])
        else:
            look = f"no colour map and subject '{sub}' is not in SUBJECTS: add its colours"
    ink = np.array(art.split()[3]) > 128
    eyes = find_eyes(art, r, ink)
    near = neighbours(r["labels"], r["background"])
    # the other eye of the pair: same colour as a found eye, same height, next to it (closed or half-hidden eye: no pupil)
    for e in list(eyes):
        ex, ey = r["areas"][e]["px"]
        size = r["areas"][e]["pixels"] ** 0.5
        for j, a in r["areas"].items():
            if j in eyes or j == r["background"] or named.get(j) is None or named.get(j) != named.get(e):
                continue
            jx, jy = a["px"]
            size2 = max(size, a["pixels"] ** 0.5)
            if abs(jy - ey) < 0.5 * size2 and abs(jx - ex) < 2.0 * size2 and 0.25 <= a["pixels"] / r["areas"][e]["pixels"] <= 1.5 \
                    and r["background"] not in near.get(j, set()):
                eyes.add(j)
    eyes = {i for i in eyes if named.get(i) in (None, "FFFFFF")} | set(marked)
    named = {i: hx for i, hx in named.items() if i not in eyes}   # an eye never gets a colour
    full = complete(r, named) if named else {}
    for i in eyes:                                                 # ... it stays white (the pupil is ink, black),
        full[i] = marked.get(i, "FFFFFF")                          # only a marked iris has its eye colour
    sheet["eyes"] = len(eyes)
    added = len(full) - len(existing_named(r, sheet.get("colours")))
    points = [{"at": r["areas"][i]["at"], "hex": h} | ({"eye": True} if i in marked else {})
              for i, h in sorted(full.items())] if full else sheet.get("colours", [])
    if full:
        points = align_to_checker(folder, sheet, art, r, full, points) + irises
    sheet["colours"] = points
    sheet.pop("eyes", None)
    face = None
    if eyes:
        near = neighbours(r["labels"], r["background"])
        cand = {n for e in eyes for n in near.get(e, set())} - eyes - {r["background"]}
        cand = [c for c in cand if c in full]
        if cand:
            face = full[max(cand, key=lambda c: r["areas"][c]["pixels"])]
    areas = [(hx, r["areas"][i]["pixels"]) for i, hx in full.items() if i in r["areas"]]
    return art, r, full, added, look, len(eyes), face, areas


def align_to_checker(folder, sheet, art, r, full, points):
    """The quality check counts areas a little differently from the app (it has no growth step). Make both agree:
    a point on a line moves into the nearest open area, and every area the check counts gets a point."""
    w, h = r["width"], r["height"]
    ink = np.array(art.split()[3]) > 128
    if sheet.get("barrier"):
        ink = ink | (np.array(Image.open(folder / sheet["barrier"]).convert("L")) < 128)
    labels, count, _ = sq.regions(ink)
    out, covered = [], set()
    for pt in points:
        x = min(w - 1, max(0, int(pt["at"][0] * w)))
        y = min(h - 1, max(0, int(pt["at"][1] * h)))
        if labels[y, x] == 0:
            win = labels[max(0, y - 8):y + 9, max(0, x - 8):x + 9]
            ys, xs = np.nonzero(win)
            if len(ys):
                k = int(np.argmin((ys - min(y, 8)) ** 2 + (xs - min(x, 8)) ** 2))
                y, x = max(0, y - 8) + int(ys[k]), max(0, x - 8) + int(xs[k])
        lab = int(labels[y, x])
        if lab:
            covered.add(lab)
        out.append(pt | {"at": [round((x + 0.5) / w, 4), round((y + 0.5) / h, 4)]})
    sizes = np.bincount(labels.ravel(), minlength=count + 1)
    border = set(np.unique(np.concatenate([labels[0], labels[-1], labels[:, 0], labels[:, -1]])).tolist())
    min_tap = max(1, (w * h) // sq.APP_MERGE_DIV)
    todo = [i for i in range(1, count + 1) if sizes[i] >= min_tap and i not in border and i not in covered]
    if todo:
        dist = ndimage.distance_transform_edt(labels > 0)
        spots = ndimage.maximum_position(dist, labels, todo)
        for i, (y, x) in zip(todo, spots):
            nearest = min(out, key=lambda c: (c["at"][0] * w - x) ** 2 + (c["at"][1] * h - y) ** 2)
            out.append({"at": [round((x + 0.5) / w, 4), round((y + 0.5) / h, 4)], "hex": nearest["hex"]})
    return out


def run(args):
    folder = Path(args.theme)
    data = json.loads((folder / "theme.json").read_text(encoding="utf-8"))
    out = Path(args.out)
    tout = out / data["id"]
    tout.mkdir(parents=True, exist_ok=True)
    for f in folder.iterdir():
        if f.is_file() and f.name != "theme.json":
            (tout / f.name).write_bytes(f.read_bytes())
    tiles, report, chars = [], [], []
    for sh in data["sheets"]:
        art, r, full, added, look, eyes, face, areas = process_sheet(folder, sh)
        status, clines = sch.check(sh["id"], areas, face)
        if eyes < 2:
            clines.append(f"LOOK eyes found: {eyes} (want 2): check colours.png that no eye area has a colour")
        chars.append(f"## {sh['id']}: {status}\n" + "\n".join("- " + c for c in clines))
        tiles.append((sh["id"], paint(r, art, full), look))
        report.append(f"{sh['id']}: {len(full)} colours, {added} added, {eyes} eye area(s) white" + (f", LOOK: {look}" if look else ""))
        print(report[-1])
    (tout / "theme.json").write_text(json.dumps(data, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    (out / "characters.md").write_text("# Character colour check\n\n" + "\n\n".join(chars) + "\n", encoding="utf-8")
    cols = 4
    tw = 360
    th = int(tw * max(i.height / i.width for _, i, _ in tiles))
    rows = -(-len(tiles) // cols)
    sheet = Image.new("RGB", (cols * tw, rows * (th + 20)), "white")
    d = ImageDraw.Draw(sheet)
    for n, (sid, img, look) in enumerate(tiles):
        img = img.copy()
        img.thumbnail((tw, th))
        x, y = (n % cols) * tw, (n // cols) * (th + 20)
        d.rectangle([x, y, x + tw, y + 18], fill=(200, 50, 50) if look else (40, 120, 60))
        d.text((x + 4, y + 3), sid, fill="white")
        sheet.paste(img, (x, y + 20))
    sheet.save(out / "colours.png")
    return 0


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--theme", required=True)
    p.add_argument("--out", required=True)
    return run(p.parse_args())


if __name__ == "__main__":
    sys.exit(main())
