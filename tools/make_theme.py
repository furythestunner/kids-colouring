"""Turns downloaded colouring sheets (PNG, JPG, WEBP, PDF) into a theme folder for the app.

Run:
  uv run --with pillow --with pymupdf python -I tools/make_theme.py --src <folder> --id bluey --name Bluey --out <themes folder>

For each sheet it:
  1. rasterises PDFs (every page becomes a sheet),
  2. turns the page into black line art on a transparent background,
  3. crops to the drawing and fits it into 2048x1536 (landscape) or 1536x2048 (portrait),
  4. writes the sheet, a 480 px thumbnail and theme.json.
"""
import argparse
import json
from pathlib import Path

from PIL import Image, ImageFilter, ImageOps

MAX_LANDSCAPE = (2048, 1536)
MAX_PORTRAIT = (1536, 2048)
MARGIN = 60
IMAGE_EXT = {".png", ".jpg", ".jpeg", ".webp", ".gif", ".bmp"}


def load_pages(path: Path):
    if path.suffix.lower() == ".pdf":
        import fitz  # PyMuPDF

        with fitz.open(path) as doc:
            for page in doc:
                pix = page.get_pixmap(dpi=200, alpha=False)
                yield Image.frombytes("RGB", (pix.width, pix.height), pix.samples)
    elif path.suffix.lower() in IMAGE_EXT:
        with Image.open(path) as img:
            img.load()
            if img.mode in ("RGBA", "LA", "P"):
                rgba = img.convert("RGBA")
                flat = Image.new("RGB", rgba.size, "white")
                flat.paste(rgba, mask=rgba.split()[3])
                yield flat
            else:
                yield img.convert("RGB")


def to_line_art(page: Image.Image) -> Image.Image | None:
    gray = ImageOps.autocontrast(page.convert("L"), cutoff=1)
    # Dark pixels become ink. Soft edge between 120 and 220 keeps lines smooth.
    alpha = gray.point(lambda v: 255 if v < 120 else (0 if v > 220 else int((220 - v) * 255 / 100)))
    alpha = alpha.filter(ImageFilter.MedianFilter(3))
    box = alpha.point(lambda v: 255 if v > 60 else 0).getbbox()
    if not box:
        return None
    alpha = alpha.crop(box)
    w, h = alpha.size
    target = MAX_LANDSCAPE if w >= h else MAX_PORTRAIT
    scale = min((target[0] - 2 * MARGIN) / w, (target[1] - 2 * MARGIN) / h)
    alpha = alpha.resize((max(1, int(w * scale)), max(1, int(h * scale))), Image.LANCZOS)
    sheet = Image.new("RGBA", target, (0, 0, 0, 0))
    ink = Image.new("RGBA", alpha.size, (0, 0, 0, 255))
    ink.putalpha(alpha)
    sheet.paste(ink, ((target[0] - alpha.width) // 2, (target[1] - alpha.height) // 2))
    return sheet


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--src", required=True, type=Path)
    ap.add_argument("--id", required=True)
    ap.add_argument("--name", required=True)
    ap.add_argument("--out", required=True, type=Path)
    args = ap.parse_args()

    out = args.out / args.id
    out.mkdir(parents=True, exist_ok=True)
    sheets = []
    for src in sorted(p for p in args.src.iterdir() if p.is_file()):
        try:
            pages = list(load_pages(src))
        except Exception as exc:  # unreadable file: report and go on
            print(f"skip {src.name}: {exc}")
            continue
        for page in pages:
            sheet = to_line_art(page)
            if sheet is None:
                print(f"skip {src.name}: empty page")
                continue
            sid = f"{args.id}-{len(sheets) + 1:02d}"
            sheet.save(out / f"{sid}.png", optimize=True)
            thumb = Image.new("RGB", sheet.size, "white")
            thumb.paste(sheet, mask=sheet.split()[3])
            thumb.thumbnail((480, 480), Image.LANCZOS)
            thumb.save(out / f"{sid}-thumb.png", optimize=True)
            sheets.append({"id": sid, "image": f"{sid}.png", "thumb": f"{sid}-thumb.png", "source": src.name})
            print(f"{sid} <- {src.name}")
    manifest = {"id": args.id, "name": args.name, "cover": sheets[0]["thumb"] if sheets else "", "sheets": sheets}
    (out / "theme.json").write_text(json.dumps(manifest, indent=2, ensure_ascii=False), encoding="utf-8")
    print(f"{len(sheets)} sheets -> {out}")


if __name__ == "__main__":
    main()
