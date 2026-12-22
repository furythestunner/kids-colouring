"""Checks the colour maps of a theme the way the app uses them (scratch picture, colour by number).

  uv run --with pillow --with numpy --with scipy python -I tools/sheet_mapcheck.py --theme <theme folder> --out <report folder>

Per sheet it finds the areas as the app does (tools/colour_map.py) and reports
  bg      a colour point sits on the paper (the whole background would be painted)
  pocket  a big area on the sheet edge (3% of the sheet or more) has no colour: the app gives it the colour of the nearest
          named point, so paper between hair strands or under a skirt gets hair or dress colour
  eyes    an area with a pupil carries a colour other than white and has no "eye" point (an "eye" point may give an iris
          the character's eye colour, Balázs 2026-12-22)
Also writes filled.png: every sheet painted the way the app paints it, so a human sees the streaks at once.
Changes nothing. Exit code 0.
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
import sheet_colours as sc  # noqa: E402

POCKET = 0.03


def paint_like_app(r, colours):
    """Points -> label colours; big unnamed areas take the nearest named colour (Colouring/Canvas/CanvasView.swift)."""
    w, h = r["width"], r["height"]
    named, pts = {}, []
    for c in cm.area_points(colours):
        x, y = min(w - 1, int(c["at"][0] * w)), min(h - 1, int(c["at"][1] * h))
        lab = int(r["labels"][y, x])
        if lab and lab != r["background"]:
            named.setdefault(lab, c["hex"].upper())
            pts.append(((x, y), c["hex"].upper()))
    full = dict(named)
    if pts:
        for i, a in r["areas"].items():
            if i != r["background"] and i not in full and a["pixels"] >= w * h // 100:
                x, y = a["px"]
                full[i] = min(pts, key=lambda p: (p[0][0] - x) ** 2 + (p[0][1] - y) ** 2)[1]
    return named, full


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--theme", required=True)
    p.add_argument("--out", required=True)
    a = p.parse_args()
    folder, out = Path(a.theme), Path(a.out)
    out.mkdir(parents=True, exist_ok=True)
    data = json.loads((folder / "theme.json").read_text(encoding="utf-8"))
    rows, tiles = [], []
    for sh in data["sheets"]:
        art = cm.load_art(folder / sh["image"])
        r = cm.compute(art, cm.load_barrier(folder, sh), sh.get("colours"), for_picture=True)
        w, h = r["width"], r["height"]
        named, full = paint_like_app(r, sh.get("colours"))
        bg_pts = 0
        for c in cm.area_points(sh.get("colours")):
            x, y = min(w - 1, int(c["at"][0] * w)), min(h - 1, int(c["at"][1] * h))
            bg_pts += int(r["labels"][y, x] == r["background"])
        edge = set(np.unique(np.concatenate([r["labels"][0], r["labels"][-1], r["labels"][:, 0], r["labels"][:, -1]])).tolist())
        pockets = [(i, x["pixels"]) for i, x in r["areas"].items()
                   if i != r["background"] and i in edge and x["pixels"] >= POCKET * w * h
                   and (i not in named or named[i] not in ("FFFFFF",)) and (i not in named)]
        pocket_colour = [(i, px) for i, px in pockets if i in full]
        ink = np.array(art.split()[3]) > 128
        eyes = sc.find_eyes(art, r, ink)
        for c in sh.get("colours") or []:
            if c.get("eye"):   # marked by hand: the white, or an iris in the character's eye colour
                eyes = eyes - {int(r["labels"][int(c["at"][1] * h), int(c["at"][0] * w)])}
        eye_col = [i for i in eyes if named.get(i, "FFFFFF") != "FFFFFF"]
        bad = []
        if bg_pts:
            bad.append(f"{bg_pts} colour point(s) on the paper")
        if pocket_colour:
            bad.append(f"{len(pocket_colour)} big unnamed edge area(s) ({sum(px for _, px in pocket_colour) / (w * h):.0%} of the sheet) painted by the nearest-colour rule")
        if eye_col:
            bad.append(f"{len(eye_col)} eye area(s) with a colour")
        rows.append(f"- **{sh['id']}** {'WRONG: ' + '; '.join(bad) if bad else 'ok'}")
        tbl = np.full((int(r["labels"].max()) + 1, 3), 255, np.uint8)
        for i, hx in full.items():
            tbl[i] = tuple(int(hx[k:k + 2], 16) for k in (0, 2, 4))
        rgb = tbl[r["labels"]]
        cm.paint_irises(rgb, r, sh.get("colours"))
        img = Image.fromarray(rgb, "RGB").convert("RGBA")
        img.alpha_composite(art)
        tiles.append((sh["id"], img.convert("RGB"), bool(bad)))
    (out / "report.md").write_text(f"# Map check: {data['id']}\n\n" + "\n".join(rows) + "\n", encoding="utf-8")
    print("\n".join(rows))
    cols, tw = 4, 360
    th = int(tw * max(i.height / i.width for _, i, _ in tiles))
    sheet = Image.new("RGB", (cols * tw, (-(-len(tiles) // cols)) * (th + 18)), "white")
    d = ImageDraw.Draw(sheet)
    for n, (sid, im, bad) in enumerate(tiles):
        x, y = (n % cols) * tw, (n // cols) * (th + 18)
        d.rectangle([x, y, x + tw, y + 16], fill=(200, 50, 50) if bad else (40, 120, 60))
        d.text((x + 4, y + 2), sid + (" WRONG" if bad else ""), fill="white")
        im = im.copy()
        im.thumbnail((tw, th))
        sheet.paste(im, (x, y + 18))
    sheet.save(out / "filled.png")


if __name__ == "__main__":
    main()
