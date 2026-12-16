"""Removes everything that is not the figure from the sheets of a theme: titles, logos, frames, flourishes,
arrows, floating lines, sparkles far from the figure, and the small caption on the bottom edge.

  uv run --with pillow --with numpy --with scipy python -I tools/sheet_declutter.py --theme <theme folder> --out <folder> [--only <sheet id> ...]

Rule: the ink is grouped into blobs (lines closer than 2 x RAD px join). The biggest blob is the figure. A smaller
blob stays when its box lies inside the figure's box, and goes when less than 70% of it lies inside the figure's outline (the outline is the figure, grown by SIL px,
holes filled). So Meeko, Flounder and the horse stay; the title, the flourishes above the head and the arrows go.
Caption: a small piece of ink on the bottom 4.5% of the sheet, even when it touches the figure.
MANUAL lists boxes for what the rule cannot split (an ornament that touches the crown): every ink piece that lies
completely inside the box goes.
<out>/<theme id>/  the new theme (sheets, thumbnails, barrier files, colour map without points on removed parts)
<out>/removed.png  contact sheet: kept ink black, removed ink red (look at it before you publish)
The source folder is never changed. Then run tools/sheet_floodcheck.py on <out>/<theme id>.
"""
import argparse
import json
import shutil
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage as ndi

RAD = 8      # lines closer than 2 x RAD join into one blob (1536 x 2048 sheet)
SIL = 14     # the figure's outline: figure grown by this much, holes filled
INSIDE = 0.7  # a blob with less than this share inside the outline goes
THUMB_LONG = 480
MANUAL = {   # sheet id -> boxes (x0, y0, x1, y1) in sheet pixels
    "hercegnok-01": [(240, 420, 1190, 550)],
    "hercegnok-12": [(290, 440, 1240, 538)],  # the line floating above the head
    "jegvarazs-09": [(170, 1620, 1330, 2000)],  # the flourish at the bottom
}


def removal(ink: np.ndarray, boxes) -> np.ndarray:
    """Mask of the ink to remove."""
    h, w = ink.shape
    grown = ndi.maximum_filter(ink.astype(np.uint8), size=2 * RAD + 1) > 0
    lab, n = ndi.label(grown)
    area = np.array(ndi.sum(ink, lab, range(1, n + 1)))
    boxes_of = ndi.find_objects(lab)
    figure = np.isin(lab, [i + 1 for i in range(n) if area[i] >= 0.9 * area.max()])
    fy, fx = np.where(figure)
    fbox = (fx.min(), fy.min(), fx.max(), fy.max())
    outline = ndi.binary_fill_holes(ndi.maximum_filter(figure.astype(np.uint8), size=2 * SIL + 1) > 0)
    gone = np.zeros(ink.shape, bool)
    for i in range(n):
        blob = (lab == i + 1) & ink
        if area[i] >= 0.9 * area.max() or not blob.any():
            continue
        by0, bx0 = boxes_of[i][0].start, boxes_of[i][1].start
        by1, bx1 = boxes_of[i][0].stop, boxes_of[i][1].stop
        if by0 == 0 or bx0 == 0 or by1 == h or bx1 == w:
            continue  # touches the sheet edge: a cut-off part of the figure (hem, hair), never a title
        if bx0 >= fbox[0] - 3 and by0 >= fbox[1] - 3 and bx1 <= fbox[2] + 3 and by1 <= fbox[3] + 3:
            continue  # inside the figure's box (a seam, a hair strand, a companion's part): stays
        if (outline & blob).sum() / blob.sum() < INSIDE:
            gone |= blob
    pieces, m = ndi.label(ink, structure=np.ones((3, 3)))
    found = ndi.find_objects(pieces)
    band = [j for j, b in enumerate(found, 1) if b[0].start >= 0.955 * h and b[0].stop - b[0].start < 25]
    if len(band) >= 5:  # a line of small marks on the bottom edge is the caption text
        for j in band:
            gone |= pieces == j
    for j, b in enumerate(found, 1):
        y0, y1, x0, x1 = b[0].start, b[0].stop, b[1].start, b[1].stop
        for bx0, by0, bx1, by1 in boxes:
            if x0 >= bx0 and y0 >= by0 and x1 <= bx1 and y1 <= by1:
                gone |= pieces == j
    return gone


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--theme", required=True)
    p.add_argument("--out", required=True)
    p.add_argument("--only", nargs="*", help="only these sheet ids")
    a = p.parse_args()
    src = Path(a.theme)
    man = json.loads((src / "theme.json").read_text(encoding="utf-8"))
    dest = Path(a.out) / man["id"]
    shutil.rmtree(dest, ignore_errors=True)
    shutil.copytree(src, dest)
    tiles = []
    for sh in man["sheets"]:
        if a.only and sh["id"] not in a.only:
            continue
        img = Image.open(src / sh["image"]).convert("RGBA")
        arr = np.array(img)
        ink = arr[..., 3] > 128
        gone = removal(ink, MANUAL.get(sh["id"], []))
        near = ndi.maximum_filter(gone.astype(np.uint8), size=7) > 0  # the soft edge of the lines goes too
        arr[near, 3] = 0
        out = Image.fromarray(arr)
        out.save(dest / sh["image"])
        t = Image.new("RGB", out.size, "white")
        t.paste(out, mask=out.split()[3])
        t.thumbnail((THUMB_LONG, THUMB_LONG), Image.LANCZOS)
        t.save(dest / sh["thumb"])
        if sh.get("barrier") and (src / sh["barrier"]).exists():
            b = np.array(Image.open(src / sh["barrier"]).convert("L"))
            region = ndi.binary_fill_holes(ndi.maximum_filter(near.astype(np.uint8), size=21) > 0)
            b[region] = 255
            Image.fromarray(b).save(dest / sh["barrier"])
        else:
            region = ndi.binary_fill_holes(ndi.maximum_filter(near.astype(np.uint8), size=21) > 0)
        h, w = ink.shape
        keep = []
        for c in sh.get("colours", []):
            x, y = int(c["at"][0] * w), int(c["at"][1] * h)
            if not region[min(y, h - 1), min(x, w - 1)]:
                keep.append(c)
        print(f"{sh['id']}: removed {int(gone.sum())} ink px, colour points {len(sh.get('colours', []))} -> {len(keep)}")
        sh["colours"] = keep
        rgb = np.full(ink.shape + (3,), 255, np.uint8)
        rgb[ink] = 0
        rgb[gone] = (255, 0, 0)
        tiles.append(Image.fromarray(rgb).resize((300, 400), Image.BOX))
    (dest / "theme.json").write_text(json.dumps(man, indent=2, ensure_ascii=False), encoding="utf-8")
    cols = 6
    sheet = Image.new("RGB", (cols * 306, ((len(tiles) + cols - 1) // cols) * 406), "white")
    for i, t in enumerate(tiles):
        sheet.paste(t, ((i % cols) * 306 + 3, (i // cols) * 406 + 3))
    sheet.save(Path(a.out) / "removed.png")


if __name__ == "__main__":
    main()
