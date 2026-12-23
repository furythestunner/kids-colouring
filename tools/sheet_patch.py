"""Repairs a drawing mistake on a finished sheet (a second tail, a stray line, a missing arm) without redrawing the sheet.

The rest of the sheet keeps its exact curves, its id and its colour map, so finished drawings still open.

Run:
  uv run --with pillow --with numpy --with scipy --with potracer --with pymupdf python tools/sheet_patch.py <theme folder> <patches.json> [--from <theme folder with the untouched sheets>]

patches.json: {"<sheet id>": [step, ...]}. Coordinates are sheet pixels, y down. The steps run in order:
  ["erase", [[x, y], ...]]            removes the ink inside the polygon
  ["line", width, [[x, y], ...]]      draws a smooth line through the points
  ["shape", width, [[x, y], ...]]     a closed smooth outline; the ink inside it goes first, so it covers what is behind
  ["poly", width, [[x, y], ...]]      the same with straight sides
  ["blob", [[x, y], ...]]             a closed smooth black spot
  ["colour", x, y, "RRGGBB"]          adds a colour point (for a new area)
  ["uncolour", [[x, y], ...]]         drops the colour points inside the polygon
Colour points inside an "erase", "shape" or "poly" are dropped too, and so is the barrier
(the invisible wall) there. Theme sheets are private: keep their patches out of git.
"""
import argparse
import json
from pathlib import Path

import fitz  # PyMuPDF
from PIL import Image, ImageDraw

from vectorize import pdf_bytes, render


def beziers(pts, closed):
    """Catmull-Rom through the points, as cubic Bezier segments."""
    n = len(pts)
    at = (lambda i: pts[i % n]) if closed else (lambda i: pts[min(max(i, 0), n - 1)])
    out = []
    for i in range(n if closed else n - 1):
        a, b, c, d = at(i - 1), at(i), at(i + 1), at(i + 2)
        out.append(((b[0] + (c[0] - a[0]) / 6, b[1] + (c[1] - a[1]) / 6), (c[0] - (d[0] - b[0]) / 6, c[1] - (d[1] - b[1]) / 6), c))
    return out


def path(pts, h, closed, smooth):
    def p(q):
        return f"{q[0]:.2f} {h - q[1]:.2f}"
    ops = [f"{p(pts[0])} m"]
    if smooth and len(pts) > 2:
        ops += [f"{p(a)} {p(b)} {p(c)} c" for a, b, c in beziers(pts, closed)]
    else:
        ops += [f"{p(q)} l" for q in pts[1:]]
    return "\n".join(ops + (["h"] if closed else []))


def inside(x, y, poly):
    hit = False
    for (x0, y0), (x1, y1) in zip(poly, poly[1:] + poly[:1]):
        if (y0 > y) != (y1 > y) and x < (x1 - x0) * (y - y0) / (y1 - y0) + x0:
            hit = not hit
    return hit


def patch(pdf: bytes, colours: list, steps: list) -> tuple[bytes, list]:
    with fitz.open(stream=pdf, filetype="pdf") as doc:
        w, h = round(doc[0].rect.width), round(doc[0].rect.height)
        ops = doc[0].read_contents().decode("ascii")

    def without(area):   # everything drawn so far, clipped to the page minus the area
        return f"q\n0 0 {w} {h} re\n{area}\nW* n\n{ops}\nQ"

    def drop(poly):
        return [c for c in colours if not inside(c["at"][0] * w, c["at"][1] * h, poly)]

    for kind, *a in steps:
        if kind == "erase":
            ops, colours = without(path(a[0], h, True, False)), drop(a[0])
        elif kind == "line":
            ops += f"\n0 G 1 j 1 J {a[0]} w\n{path(a[1], h, False, True)}\nS"
        elif kind in ("shape", "poly"):
            outline = path(a[1], h, True, kind == "shape")
            ops, colours = without(outline) + f"\n0 G 1 j 1 J {a[0]} w\n{outline}\nS", drop(a[1])
        elif kind == "blob":
            ops += f"\n0 g\n{path(a[0], h, True, True)}\nf"
        elif kind == "colour":
            colours = colours + [{"at": [round(a[0] / w, 4), round(a[1] / h, 4)], "hex": a[2]}]
        elif kind == "uncolour":
            colours = drop(a[0])
        else:
            raise SystemExit(f"unknown step {kind}")
    return pdf_bytes(w, h, ops), colours


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("theme", type=Path)
    ap.add_argument("patches", type=Path)
    ap.add_argument("--from", dest="source", type=Path, help="read the untouched sheets here (default: the theme itself)")
    a = ap.parse_args()
    src = a.source or a.theme
    old = {s["id"]: s for s in json.loads((src / "theme.json").read_text(encoding="utf-8"))["sheets"]}
    target = a.theme / "theme.json"
    manifest = json.loads(target.read_text(encoding="utf-8"))
    patches = json.loads(a.patches.read_text(encoding="utf-8"))
    unknown = set(patches) - {s["id"] for s in manifest["sheets"]}
    if unknown:
        raise SystemExit(f"not in {target}: {', '.join(sorted(unknown))}")
    for sheet in manifest["sheets"]:
        steps = patches.get(sheet["id"])
        if not steps:
            continue
        pdf, sheet["colours"] = patch((src / sheet["vector"]).read_bytes(), old[sheet["id"]].get("colours", []), steps)
        areas = [step[-1] for step in steps if step[0] in ("erase", "shape", "poly")]
        if sheet.get("barrier") and areas:   # the ink goes, so the invisible wall on it goes too
            wall = Image.open(src / sheet["barrier"]).convert("L")
            for area in areas:
                ImageDraw.Draw(wall).polygon([tuple(q) for q in area], fill=255)
            wall.save(a.theme / sheet["barrier"], optimize=True)
        art = render(pdf)
        art.save(a.theme / sheet["image"], optimize=True)
        thumb = Image.new("RGB", art.size, "white")
        thumb.paste(art, mask=art.getchannel("A"))
        thumb.thumbnail((480, 480), Image.LANCZOS)
        thumb.save(a.theme / sheet["thumb"], optimize=True)
        (a.theme / sheet["vector"]).write_bytes(pdf)   # last: tools/vectorize.py traces a sheet again when its picture is newer
        print(sheet["id"], "patched")
    target.write_text(json.dumps(manifest, indent=2, ensure_ascii=False) + "\n", encoding="utf-8", newline="\n")


if __name__ == "__main__":
    main()
