"""Regression check: compares a finished theme with its original source files (PDF or image).

  uv run --with pillow --with pymupdf --with numpy --with scipy python -I tools/sheet_compare.py --theme <theme folder> --src <folder with the originals> --out <report folder>

The baseline is what tools/make_theme.py makes from the original (same crop, same size). Per sheet it measures
  ink     ink pixels now / baseline. Under 0.45: detail lost. Over 1.15: heavier than the original.
  line    stroke width now / baseline. Over 1.25: lines thickened.
  blobs   share of ink in thick solid areas (eyes, faces, hair turned black): now minus baseline, over 3 points.
--restore <folder> also writes a copy of the theme with each flagged sheet put back to its baseline.
Sources: the sheet's "source" in theme.json, searched in --src (sub folders too). A PDF with several pages gives its
sheets in order. Sheets without a findable source, or drawn ones (.svg), are skipped. Writes report.md and compare.png
(original left, now right, regressions in red). Changes nothing.
"""
import argparse
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

sys.path.insert(0, str(Path(__file__).resolve().parent))
import make_theme as mt  # noqa: E402
import sheet_quality as q  # noqa: E402
import json  # noqa: E402

INK_LOW, INK_HIGH, LINE_HIGH, BLOB_RISE = 0.45, 1.15, 1.25, 3.0


def blob_share(a: np.ndarray) -> float:
    lw = q.line_width(a)
    if not lw or not a.sum():
        return 0.0
    r = max(3, int(round(1.6 * lw)))
    core = ndimage.distance_transform_edt(a) > r
    thick = ndimage.distance_transform_edt(~core) <= r if core.any() else core
    return 100.0 * thick.sum() / a.sum()


def baseline_pages(src: Path, name: str):
    found = next(iter(src.rglob(name)), None)
    if found is None:
        return None
    return [mt.to_line_art(p) for p in mt.load_pages(found)]


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--theme", required=True)
    p.add_argument("--src", required=True)
    p.add_argument("--out", required=True)
    p.add_argument("--restore", metavar="THEME_COPY",
                   help="also write a copy of the theme there, where every flagged sheet is replaced by its baseline "
                        "(the original lines; colour points and barrier files stay), ready for sheet_quality fix")
    a = p.parse_args()
    folder, src, out = Path(a.theme), Path(a.src), Path(a.out)
    out.mkdir(parents=True, exist_ok=True)
    data = json.loads((folder / "theme.json").read_text(encoding="utf-8"))
    pages, used, rows, tiles = {}, {}, [], []
    restore = {}
    for sh in data["sheets"]:
        name = sh.get("source")
        if not name or name.lower().endswith(".svg"):
            continue
        if name not in pages:
            pages[name] = [x for x in (baseline_pages(src, name) or []) if x is not None]
        n = used.get(name, 0)
        used[name] = n + 1
        if n >= len(pages[name]):
            rows.append(f"- **{sh['id']}** skipped (source {name} not found)")
            continue
        base = pages[name][n]
        now = Image.open(folder / sh["image"]).convert("RGBA")
        if base.size != now.size:
            rows.append(f"- **{sh['id']}** skipped (size {now.size} differs from baseline {base.size}: refitted)")
            continue
        b, c = np.array(base.split()[3]) > 128, np.array(now.split()[3]) > 128
        ink = c.sum() / max(1, b.sum())
        line = q.line_width(c) / max(0.1, q.line_width(b))
        blobs = blob_share(c) - blob_share(b)
        bad = []
        if ink < INK_LOW:
            bad.append(f"detail lost (ink {ink:.2f})")
        if ink > INK_HIGH:
            bad.append(f"heavier than original (ink {ink:.2f})")
        if line > LINE_HIGH:
            bad.append(f"lines thickened ({line:.2f}x)")
        if blobs > BLOB_RISE:
            bad.append(f"solid blobs +{blobs:.1f} points")
        rows.append(f"- **{sh['id']}** {'REGRESSION: ' + ', '.join(bad) if bad else 'ok'} (ink {ink:.2f}, line {line:.2f}x, blobs {blobs:+.1f})")
        tiles.append((sh["id"], base, now, bool(bad)))
        if bad:
            restore[sh["id"]] = base
    if a.restore:
        copy = Path(a.restore) / data["id"]
        copy.mkdir(parents=True, exist_ok=True)
        for f in folder.iterdir():
            if f.is_file():
                (copy / f.name).write_bytes(f.read_bytes())
        for sh in data["sheets"]:
            if sh["id"] in restore:
                restore[sh["id"]].save(copy / sh["image"])
        rows.append(f"\nRestored {len(restore)} sheet(s) to the original lines in {copy}: {', '.join(restore)}")
    (out / "report.md").write_text(f"# Compare with originals: {data['id']}\n\n" + "\n".join(rows) + "\n", encoding="utf-8")
    print("\n".join(rows))
    if tiles:
        tw = 360
        th = int(tw * max(max(i.height / i.width for _, i, _, _ in tiles), 1))
        sheet = Image.new("RGB", (2 * tw, len(tiles) * (th + 18)), "white")
        d = ImageDraw.Draw(sheet)
        for r, (sid, bi, ni, bad) in enumerate(tiles):
            y = r * (th + 18)
            d.rectangle([0, y, 2 * tw, y + 16], fill=(200, 50, 50) if bad else (40, 120, 60))
            d.text((4, y + 2), sid + (" REGRESSION" if bad else ""), fill="white")
            for k, im in enumerate((bi, ni)):
                bg = Image.new("RGBA", im.size, "white")
                bg.alpha_composite(im)
                t = bg.convert("RGB")
                t.thumbnail((tw, th))
                sheet.paste(t, (k * tw, y + 18))
        sheet.save(out / "compare.png")


if __name__ == "__main__":
    main()
