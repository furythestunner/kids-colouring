"""Builds the simple themes (allatok, tenger, jarmuvek, mesevilag) with colour maps, from tools/draw_themes.py.

Each shape of a drawing gets a real colour from the COLOURS table below (part index -> hex; DEFAULT for the rest).
The coloured drawing is rendered the same way as the line art, so each area of the sheet can read its colour.

Run:
  uv run --with pillow --with pymupdf --with numpy --with scipy python -I tools/colour_simple.py \
      --themes <folder with the current theme folders> --out <new folder>
Writes <out>/<theme>/ with new sheet PNGs, thumbnails and theme.json (names and ids kept, "colours" added), and
<out>/preview/<sheet>.png (the coloured sheets) for a look before publishing.
"""
import argparse
import io
import json
import re
import sys
from pathlib import Path

import fitz
import numpy as np
from PIL import Image, ImageOps

sys.path.insert(0, str(Path(__file__).resolve().parent))
import colour_map  # noqa: E402
import draw_themes  # noqa: E402
import make_theme  # noqa: E402

DEFAULT = {
    "macska": "E8833A", "kutya": "C68642", "nyuszi": "BDBDBD", "elefant": "90A4AE", "oroszlan": "F4C26B",
    "bagoly": "A1887F", "balna": "4FC3F7", "polip": "BA68C8", "rak": "E53935", "medusza": "F48FB1",
    "tengericsillag": "FFB74D", "vitorlas": "E53935", "busz": "FFC107", "vonat": "E53935", "repulo": "ECEFF1",
    "traktor": "43A047", "tuzolto": "E53935", "holeg-ballon": "E53935", "kastely": "BDBDBD", "korona": "FFC107",
    "unikornis": "F3E5F5", "gombahaz": "FFF3E0", "hercegno": "F48FB1", "torta": "F8BBD0",
}
SKY, DARK, GREY, YELLOW, BROWN = "81D4FA", "37474F", "BDBDBD", "FFEB3B", "795548"
COLOURS = {
    "macska": {3: "F4A6B8", 4: "F4A6B8", 13: "E8833A"},
    "kutya": {8: "C68642", 1: "8B5A2B", 2: "8B5A2B", 5: "F3D9A4", 11: "E53935", 12: "8B5A2B"},
    "nyuszi": {2: "F8BBD0", 3: "F8BBD0", 14: "FFF3E0", 17: "F5F5F5"},
    "elefant": {2: "B0BEC5", 5: "90A4AE", 6: "90A4AE", 7: "90A4AE", 8: "90A4AE"},
    "oroszlan": {0: "B5651D", 6: "FFE0B2"},
    "bagoly": {0: "8D6E63", 4: "FFF8E1", 5: "FFF8E1", 8: "FFB300", 9: "795548", 10: "795548", 11: "D7CCC8"},
    "balna": {1: "29B6F6", 6: "B3E5FC", 7: "B3E5FC"},
    "polip": {7: "FFF9C4", 8: "FFF9C4", 12: "CE93D8", 13: "CE93D8", 14: "CE93D8"},
    "rak": {2: "FFF9C4", 3: "FFF9C4"},
    "medusza": {9: "B3E5FC", 10: "B3E5FC", 11: "B3E5FC", 12: "B3E5FC", 13: "B3E5FC"},
    "tengericsillag": {4: "F8BBD0", 10: "F48FB1"},
    "vitorlas": {0: "FFD54F", 10: "E53935", 11: "E53935", 12: "FFF8E1", 13: BROWN, 14: SKY, 15: SKY, 16: SKY,
                 19: "E1F5FE"},
    "busz": {1: SKY, 2: SKY, 3: SKY, 4: SKY, 5: SKY, 8: "FFF59D", 9: "FFF59D", 10: "424242", 11: GREY,
             12: "424242", 13: GREY},
    "vonat": {0: "CFD8DC", 1: "CFD8DC", 2: "CFD8DC", 3: DARK, 4: DARK, 6: DARK, 8: SKY, 9: DARK, 10: YELLOW,
              11: DARK, 12: GREY, 13: DARK, 14: GREY, 15: DARK, 16: GREY},
    "repulo": {0: "E53935", 2: "E53935", 3: "90A4AE", 4: SKY, 5: SKY, 6: SKY, 7: SKY, 8: SKY, 9: SKY, 10: SKY,
               11: "E1F5FE", 12: "E1F5FE"},
    "traktor": {0: "2E7D32", 1: "2E7D32", 2: SKY, 4: "424242", 5: "424242", 10: "424242", 11: "FFC107",
                12: "424242", 13: "FFC107"},
    "tuzolto": {14: SKY, 15: "2196F3", 16: "FFC107", 17: GREY, 18: "FFCDD2", 19: "FFCDD2", 20: "FFC107",
                21: "424242", 22: GREY, 23: "424242", 24: GREY},
    "holeg-ballon": {6: BROWN, 9: "E1F5FE", 10: "E1F5FE"},
    "kastely": {1: "9E9E9E", 2: "9E9E9E", 3: "9E9E9E", 4: "9E9E9E", 7: "E53935", 8: "E53935", 10: YELLOW,
                12: YELLOW, 13: BROWN, 15: SKY, 16: SKY, 17: SKY, 18: SKY},
    "korona": {1: "FFB300", 2: "E53935", 3: "E53935", 4: "E53935", 5: "2196F3", 6: "4CAF50", 7: "2196F3",
               8: "E53935", 9: YELLOW, 10: YELLOW, 11: YELLOW, 12: YELLOW},
    "unikornis": {0: "BA68C8", 4: "FFD54F", 14: YELLOW, 15: YELLOW},
    "gombahaz": {1: "E53935", 6: BROWN, 8: SKY, 11: SKY, 15: "F48FB1", 16: "F48FB1", 17: "F48FB1", 18: "F48FB1",
                 19: "F48FB1", 20: YELLOW, 22: "F48FB1", 23: "F48FB1", 24: "F48FB1", 25: "F48FB1", 26: "F48FB1",
                 27: YELLOW},
    "hercegno": {0: "FFC107", 1: "FFC107", 2: "FFE0B2", 4: YELLOW, 13: "FFE0B2", 14: "FFE0B2", 19: "FFE0B2",
                 20: "FFE0B2", 22: YELLOW, 23: YELLOW, 24: YELLOW, 25: YELLOW},
    "torta": {0: "ECEFF1", 2: "FFF9C4", 5: "2196F3", 6: "FFC107", 7: "2196F3", 8: "FFC107", 9: "2196F3",
              10: "FFC107", 17: YELLOW, 18: YELLOW},
}


def coloured_svg(svg: str, name: str, parts: list) -> str:
    """The same drawing with each white shape in its own colour (black lines stay black)."""
    table = COLOURS.get(name, {})
    out = svg
    for k, p in enumerate(parts):
        if ' fill="#fff"' in p:
            colour = table.get(k, DEFAULT[name])
            out = out.replace(p, p.replace(' fill="#fff"', f' fill="#{colour}"'), 1)
        elif k in table and p.startswith("<path") and "fill=" not in p:  # an open outline that still holds a colour
            out = out.replace(p, p.replace("/>", f' fill="#{table[k]}"/>'), 1)
    return out


def render(svg: str) -> Image.Image:
    with fitz.open(stream=svg.encode(), filetype="svg") as doc:
        page = doc[0]
        zoom = 2200 / max(page.rect.width, page.rect.height)
        pix = page.get_pixmap(matrix=fitz.Matrix(zoom, zoom), alpha=False)
        return Image.frombytes("RGB", (pix.width, pix.height), pix.samples)


def place_like_line_art(plain: Image.Image, other: Image.Image) -> Image.Image:
    """Puts `other` on the sheet exactly as make_theme.to_line_art puts `plain`."""
    gray = ImageOps.autocontrast(plain.convert("L"), cutoff=1)
    alpha = gray.point(lambda v: 255 if v < 120 else (0 if v > 220 else int((220 - v) * 255 / 100)))
    box = alpha.point(lambda v: 255 if v > 60 else 0).getbbox()
    w, h = box[2] - box[0], box[3] - box[1]
    target = make_theme.MAX_LANDSCAPE if w >= h else make_theme.MAX_PORTRAIT
    m = make_theme.MARGIN
    scale = min((target[0] - 2 * m) / w, (target[1] - 2 * m) / h)
    size = (max(1, int(w * scale)), max(1, int(h * scale)))
    crop = other.crop(box).resize(size, Image.LANCZOS)
    sheet = Image.new("RGB", target, "white")
    sheet.paste(crop, ((target[0] - size[0]) // 2, (target[1] - size[1]) // 2))
    return sheet


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--themes", required=True, type=Path)
    ap.add_argument("--out", required=True, type=Path)
    args = ap.parse_args()
    (args.out / "preview").mkdir(parents=True, exist_ok=True)
    for theme, sheets in draw_themes.THEMES.items():
        folder = args.out / theme
        folder.mkdir(parents=True, exist_ok=True)
        data = json.loads((args.themes / theme / "theme.json").read_text(encoding="utf-8"))
        for i, (name, draw) in enumerate(sheets):
            s = draw_themes.Sheet()
            draw(s)
            svg = s.svg()
            plain = render(svg)
            sheet_png = make_theme.to_line_art(plain)
            colour = place_like_line_art(plain, render(coloured_svg(svg, name, s.parts)))
            entry = data["sheets"][i]
            sheet_png.save(folder / entry["image"])
            thumb = Image.new("RGB", sheet_png.size, "white")
            thumb.paste(sheet_png, mask=sheet_png.split()[3])
            thumb.thumbnail((480, 480), Image.LANCZOS)
            thumb.save(folder / entry["thumb"])
            r = colour_map.compute(sheet_png)
            pix = np.asarray(colour)
            found, seen = [], set()
            for label, a in r["areas"].items():
                if label == r["background"]:
                    continue
                x, y = a["px"]
                rgb = tuple(int(v) for v in pix[y, x])
                if rgb == (255, 255, 255) or sum(rgb) < 90:  # paper or a line
                    continue
                found.append({"at": a["at"], "hex": "%02X%02X%02X" % rgb})
            entry["colours"] = found
            colour.resize((colour.width // 2, colour.height // 2)).save(args.out / "preview" / f"{entry['id']}.png")
            print(f"{entry['id']}: {len(found)} coloured areas")
        (folder / "theme.json").write_text(json.dumps(data, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
