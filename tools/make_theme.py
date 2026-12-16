"""Turns downloaded colouring sheets (PNG, JPG, WEBP, PDF) into a theme folder for the app.

Run:
  uv run --with pillow --with pymupdf --with numpy python -I tools/make_theme.py --src <folder> --id bluey --name Bluey --out <themes folder>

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
    elif path.suffix.lower() == ".svg":
        import fitz  # PyMuPDF renders SVG too

        with fitz.open(path) as doc:
            page = doc[0]
            zoom = 2200 / max(page.rect.width, page.rect.height)
            pix = page.get_pixmap(matrix=fitz.Matrix(zoom, zoom), alpha=False)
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


def inside_frame(alpha: Image.Image) -> Image.Image:
    """If the page has a printed border frame, keep only what is inside it.
    This drops logos and footer text that sit outside the frame."""
    import numpy as np

    ink = np.asarray(alpha) > 100
    h, w = ink.shape
    rows = np.where(ink.sum(axis=1) > 0.55 * w)[0]
    cols = np.where(ink.sum(axis=0) > 0.55 * h)[0]
    if len(rows) < 2 or len(cols) < 2:
        return alpha
    top, bottom, left, right = rows.min(), rows.max(), cols.min(), cols.max()
    if bottom - top < 0.4 * h or right - left < 0.4 * w:
        return alpha
    # Step past the frame line itself.
    def past(lines, start, step):
        i = start
        while 0 <= i < len(lines) and lines[i]:
            i += step
        return i
    row_full = ink.sum(axis=1) > 0.55 * w
    col_full = ink.sum(axis=0) > 0.55 * h
    t = past(row_full, top, 1) + 6
    b = past(row_full, bottom, -1) - 6
    l = past(col_full, left, 1) + 6
    r = past(col_full, right, -1) - 6
    if b - t < 50 or r - l < 50:
        return alpha
    return drop_edge_bits(alpha.crop((l, t, r, b)))


def drop_edge_bits(alpha: Image.Image, max_share: float = 0.03) -> Image.Image:
    """Removes small ink pieces cut by the frame crop (e.g. the bottom of a logo).
    Only pieces touching the edge whose bounding box is smaller than max_share of the page area go.
    The box is measured, not the ink pixels: line art is sparse, so a whole figure can have few
    ink pixels but a big box (issue #6)."""
    from collections import deque

    import numpy as np

    a = np.array(alpha)
    ink = a > 60
    h, w = ink.shape
    seen = np.zeros_like(ink)
    limit = max_share * h * w
    border = [(0, x) for x in range(w)] + [(h - 1, x) for x in range(w)] + \
             [(y, 0) for y in range(h)] + [(y, w - 1) for y in range(h)]
    for sy, sx in border:
        if not ink[sy, sx] or seen[sy, sx]:
            continue
        piece, queue = [], deque([(sy, sx)])
        seen[sy, sx] = True
        y0 = y1 = sy
        x0 = x1 = sx
        while queue:
            y, x = queue.popleft()
            piece.append((y, x))
            y0, y1, x0, x1 = min(y0, y), max(y1, y), min(x0, x), max(x1, x)
            for ny, nx in ((y + 1, x), (y - 1, x), (y, x + 1), (y, x - 1)):
                if 0 <= ny < h and 0 <= nx < w and ink[ny, nx] and not seen[ny, nx]:
                    seen[ny, nx] = True
                    queue.append((ny, nx))
        if (y1 - y0 + 1) * (x1 - x0 + 1) <= limit:
            ys, xs = zip(*piece)
            a[list(ys), list(xs)] = 0
    return Image.fromarray(a)


def to_line_art(page: Image.Image) -> Image.Image | None:
    gray = ImageOps.autocontrast(page.convert("L"), cutoff=1)
    # Dark pixels become ink. Soft edge between 120 and 220 keeps lines smooth.
    alpha = gray.point(lambda v: 255 if v < 120 else (0 if v > 220 else int((220 - v) * 255 / 100)))
    alpha = alpha.filter(ImageFilter.MedianFilter(3))
    alpha = inside_frame(alpha)
    box = alpha.point(lambda v: 255 if v > 60 else 0).getbbox()
    if not box:
        return None
    alpha = alpha.crop(box)
    w, h = alpha.size
    target = MAX_LANDSCAPE if w >= h else MAX_PORTRAIT
    scale = min((target[0] - 2 * MARGIN) / w, (target[1] - 2 * MARGIN) / h)
    alpha = alpha.resize((max(1, int(w * scale)), max(1, int(h * scale))), Image.LANCZOS)
    if scale > 1.3:  # a small source (FLUX, 768 px) would show stair steps: blur the edge, then make it crisp again
        alpha = alpha.filter(ImageFilter.GaussianBlur(scale * 0.6))
        alpha = alpha.point(lambda v: 0 if v <= 96 else (255 if v >= 160 else (v - 96) * 255 // 64))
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
