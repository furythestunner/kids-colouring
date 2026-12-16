"""Turns sheet line art into smooth vector curves (potrace): a one-page PDF the app draws when zoomed,
and the sheet picture drawn from that same PDF, so both match exactly.

Run:
  uv run --with pillow --with numpy --with scipy --with potracer --with pymupdf python -I tools/vectorize.py <theme folder> [...]

For each sheet of each theme it rewrites <id>.png, writes <id>.pdf and adds "vector" to theme.json.
Specks and white slivers too small to colour are filled black first.
"""
import json
import sys
import zlib
from pathlib import Path

import fitz  # PyMuPDF
import numpy as np
import potrace
from PIL import Image, ImageFilter
from scipy import ndimage

# Sizes in sheet pixels (a sheet is 2048 on its long side).
MIN_AREA = 500    # a white area smaller than this cannot be coloured
MIN_HALF = 5      # nor can one whose widest spot is thinner than twice this
MIN_SPECK = 60    # black dots smaller than this are noise


def clean(ink: np.ndarray, k: int) -> np.ndarray:
    """Fills the white areas a child cannot colour and drops black specks. k: mask pixels per sheet pixel."""
    ink = ink.copy()
    labels, n = ndimage.label(~ink)
    if n:
        index = np.arange(1, n + 1)
        areas = ndimage.sum_labels(np.ones_like(labels, dtype=np.int32), labels, index)
        width = ndimage.maximum(ndimage.distance_transform_edt(~ink), labels, index)
        bad = index[(areas < MIN_AREA * k * k) | (width < MIN_HALF * k)]
        ink[np.isin(labels, bad)] = True
    labels, n = ndimage.label(ink)
    if n:
        sizes = np.bincount(labels.ravel())
        small = sizes < MIN_SPECK * k * k
        small[0] = False
        ink[small[labels]] = False
    return ink


def trace(alpha: Image.Image, size: tuple[int, int], thicken: float = 0.0, k: int = 2) -> bytes:
    """alpha: the ink of a drawing (255 = line) laid out like the sheet, any resolution. size: the sheet's
    (width, height). thicken: sheet pixels added to every line's width. Returns the PDF."""
    w, h = size
    big = alpha.resize((w * k, h * k), Image.BICUBIC)
    # The blur grows with the enlargement, so a small source loses its stair steps.
    big = big.filter(ImageFilter.GaussianBlur(max(5.0, 0.8 * w * k / alpha.width)))
    ink = clean(np.asarray(big) > 115, k)
    paths = potrace.Bitmap(~ink).trace(turdsize=20, alphamax=1.25, opticurve=True, opttolerance=0.6)

    def p(pt) -> str:
        x, y = (pt.x, pt.y) if hasattr(pt, "x") else pt
        return f"{x / k:.2f} {h - y / k:.2f}"

    ops = ["0 g 0 G 1 j 1 J", f"{thicken:.2f} w"]
    for curve in paths:
        ops.append(f"{p(curve.start_point)} m")
        for s in curve.segments:
            if s.is_corner:
                ops.append(f"{p(s.c)} l {p(s.end_point)} l")
            else:
                ops.append(f"{p(s.c1)} {p(s.c2)} {p(s.end_point)} c")
        ops.append("h")
    ops.append("B*" if thicken > 0 else "f*")
    return pdf_bytes(w, h, "\n".join(ops))


def pdf_bytes(w: int, h: int, ops: str) -> bytes:
    data = zlib.compress(ops.encode("ascii"), 9)
    objects = [
        b"<</Type/Catalog/Pages 2 0 R>>",
        b"<</Type/Pages/Kids[3 0 R]/Count 1>>",
        f"<</Type/Page/Parent 2 0 R/MediaBox[0 0 {w} {h}]/Contents 4 0 R>>".encode(),
        f"<</Length {len(data)}/Filter/FlateDecode>>\nstream\n".encode() + data + b"\nendstream",
    ]
    out = bytearray(b"%PDF-1.4\n")
    offsets = []
    for i, body in enumerate(objects, 1):
        offsets.append(len(out))
        out += f"{i} 0 obj\n".encode() + body + b"\nendobj\n"
    xref = len(out)
    out += f"xref\n0 {len(objects) + 1}\n0000000000 65535 f \n".encode()
    out += "".join(f"{o:010d} 00000 n \n" for o in offsets).encode()
    out += f"trailer\n<</Size {len(objects) + 1}/Root 1 0 R>>\nstartxref\n{xref}\n%%EOF\n".encode()
    return bytes(out)


def render(pdf: bytes) -> Image.Image:
    """The sheet picture: black line art on a transparent background, at the PDF's own size."""
    with fitz.open(stream=pdf, filetype="pdf") as doc:
        pix = doc[0].get_pixmap(alpha=True)
        a = Image.frombytes("RGBA", (pix.width, pix.height), pix.samples).getchannel("A")
    sheet = Image.new("RGBA", a.size, (0, 0, 0, 0))
    sheet.putalpha(a)
    return sheet


def vectorize_theme(folder: Path, thicken: float = 0.0, only: set[str] | None = None) -> None:
    path = folder / "theme.json"
    manifest = json.loads(path.read_text(encoding="utf-8"))
    for sheet in manifest["sheets"]:
        image = folder / sheet["image"]
        pdf_path = folder / f"{sheet['id']}.pdf"
        if (only and sheet["id"] not in only) or (
                sheet.get("vector") and pdf_path.exists() and pdf_path.stat().st_mtime >= image.stat().st_mtime):
            continue
        with Image.open(image) as img:
            alpha = img.convert("RGBA").getchannel("A")
        pdf = trace(alpha, alpha.size, thicken)
        render(pdf).save(image, optimize=True)
        sheet["vector"] = f"{sheet['id']}.pdf"
        (folder / sheet["vector"]).write_bytes(pdf)
        print(sheet["id"], len(pdf) // 1024, "kB", flush=True)
    path.write_text(json.dumps(manifest, indent=2, ensure_ascii=False) + "\n", encoding="utf-8", newline="\n")


if __name__ == "__main__":
    for arg in sys.argv[1:]:
        vectorize_theme(Path(arg))
