"""Flood-fill gate: does a tap fill leak through a narrow gap? Run it before a theme is published.

  uv run --with pillow --with numpy --with scipy python -I tools/sheet_floodcheck.py <theme folder> [<theme folder> ...]
  uv run --with pillow --with numpy --with scipy python -I tools/sheet_floodcheck.py --self-test

It finds the areas the way the app does (tools/colour_map.py, invisible barrier included). Then it thickens every
line by GAP_SHARE of the sheet's short side: a gap up to about twice that closes. An area that falls apart into big
pieces then was joined only through such a gap, so one tap fills through it:
  LEAK    the paper (the area on the sheet edge) loses pieces of LEAK_SHARE of the sheet or more: one tap on the
          paper paints part of the figure (the face, the dress). This fails the sheet.
  CHECK   a warning, a person looks at the picture (--out):
          - a smaller paper piece falls off: often paper between legs that nearly touch, sometimes a real leak;
          - an area inside the figure falls apart (face and dress as one area), or a real narrow part (a thin neck).
Wide openings (paper between the legs) stay open, so they are no alarm. publish_themes.py runs this check and
refuses a theme with a LEAK sheet. Exit code: 0 no LEAK, 1 at least one LEAK, 2 bad input.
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

GAP_SHARE = 0.01     # line thickening as a share of the short side (1536 px sheet: 15 px, closes gaps up to ~30 px)
PIECE_SHARE = 0.002  # a piece counts from 0.2% of the sheet (1536x2048: about 6300 px)
LEAK_SHARE = 0.015   # leaked paper from 1.5% of the sheet fails it (built-in art: paper between legs 0.2 to 0.7%)


def disk(r: int) -> np.ndarray:
    y, x = np.ogrid[-r:r + 1, -r:r + 1]
    return x * x + y * y <= r * r


def check_sheet(art: Image.Image, barrier: Image.Image | None) -> dict:
    r = cm.compute(art, barrier)
    labels, bg = r["labels"], r["background"]
    h, w = labels.shape
    paper = Image.new("RGBA", art.size, (255, 255, 255, 255))
    wall = np.asarray(Image.alpha_composite(paper, art).convert("L")) < 160
    if barrier is not None:
        wall = wall | (np.asarray(barrier) < 160)
    k = max(2, round(GAP_SHARE * min(w, h)))
    thick = ndimage.binary_dilation(wall, structure=disk(k))
    pieces, _ = ndimage.label(~thick)
    min_px = max(200, int(PIECE_SHARE * w * h))
    # Pieces per area: count (area, piece) pixel pairs.
    keep = (pieces > 0) & (labels > 0)
    key = labels[keep].astype(np.int64) * (int(pieces.max()) + 1) + pieces[keep]
    uniq, cnt = np.unique(key, return_counts=True)
    lab_of, piece_of = uniq // (int(pieces.max()) + 1), uniq % (int(pieces.max()) + 1)
    big = cnt >= min_px
    leak_mask = np.zeros((h, w), bool)
    leak_px, split = 0, 0
    for lab in np.unique(lab_of[big]):
        sel = big & (lab_of == lab)
        if sel.sum() < 2:
            continue
        if lab == bg:
            # The main paper piece touches the edge most; the other big pieces leaked in.
            edge = np.concatenate([pieces[0], pieces[-1], pieces[:, 0], pieces[:, -1]])
            ids = piece_of[sel]
            on_edge = [int((edge == i).sum()) for i in ids]
            main = ids[int(np.argmax(on_edge))]
            for i, c in zip(ids, cnt[sel]):
                if i != main:
                    leak_px += int(c)
                    leak_mask |= (pieces == i) & (labels == bg)
        else:
            split += 1
    leak = leak_px / (w * h)
    status = "LEAK" if leak >= LEAK_SHARE else ("CHECK" if leak_px or split else "ok")
    return {"leak": leak, "split": split, "status": status, "leak_mask": leak_mask}


def black_reason(art: Image.Image) -> str | None:
    """Why a sheet or thumbnail is broken: mostly black, or no white paper (a black rectangle on the iPad)."""
    paper = Image.new("RGBA", art.size, (255, 255, 255, 255))
    g = np.asarray(Image.alpha_composite(paper, art.convert("RGBA")).convert("L"))
    dark, white = float((g < 128).mean()), float((g > 230).mean())
    return f"{dark:.0%} dark, {white:.0%} white" if dark > 0.35 or white < 0.4 else None


def check_theme(folder: Path, out: Path | None = None) -> list[tuple[str, dict]]:
    data = json.loads((folder / "theme.json").read_text(encoding="utf-8"))
    results = []
    for sh in data.get("sheets", []):
        res = check_sheet(cm.load_art(folder / sh["image"]), cm.load_barrier(folder, sh))
        for key in ("image", "thumb"):
            why = sh.get(key) and black_reason(Image.open(folder / sh[key]))
            if why:
                res["status"] = "LEAK"
                print(f"{sh['id']}: BLACK {key}, {why}")
        results.append((sh["id"], res))
        if out is not None and res["status"] != "ok":
            out.mkdir(parents=True, exist_ok=True)
            img = cm.load_art(folder / sh["image"])
            red = Image.new("RGBA", img.size, (255, 255, 255, 255))
            red.paste((230, 40, 40, 255), mask=Image.fromarray(res["leak_mask"].astype(np.uint8) * 255))
            red.alpha_composite(img)
            red.convert("RGB").save(out / f"{sh['id']}-leak.png")
    return results


def report(theme: str, results) -> bool:
    bad = False
    for sid, r in results:
        bad |= r["status"] == "LEAK"
        print(f"{theme}/{sid}: {r['status']:5} paper leaking in {r['leak']:.1%} of the sheet, "
              f"{r['split']} inner area(s) joined through a gap")
    return bad


def self_test() -> int:
    """Three made-up sheets: closed figure (ok), a gap in the outline (LEAK), head and body joined by a gap (SPLIT)."""
    def sheet(gap: bool, merged: bool) -> Image.Image:
        im = Image.new("RGBA", (1024, 1024), (0, 0, 0, 0))
        d = ImageDraw.Draw(im)
        ink, clear = (0, 0, 0, 255), (0, 0, 0, 0)
        d.ellipse([350, 100, 670, 420], outline=ink, width=8)                # head
        d.ellipse([420, 200, 470, 250], outline=ink, width=6)                # eyes
        d.ellipse([550, 200, 600, 250], outline=ink, width=6)
        d.rounded_rectangle([300, 440, 720, 940], 40, outline=ink, width=8)  # body
        d.line([300, 700, 720, 700], fill=ink, width=8)                      # belt
        d.line([380, 700, 380, 940], fill=ink, width=8)                      # legs, wide apart
        d.line([640, 700, 640, 940], fill=ink, width=8)
        if merged:                                                           # a 14 px neck joins head and body
            d.rectangle([503, 410, 517, 450], fill=clear)
            d.line([499, 418, 499, 444], fill=ink, width=4)
            d.line([521, 418, 521, 444], fill=ink, width=4)
        if gap:
            d.rectangle([296, 600, 312, 614], fill=clear)                    # 14 px gap in the body outline
        return im

    cases = {"closed": (False, False, "ok"), "gap": (True, False, "LEAK"), "merged": (False, True, "CHECK")}
    fails = 0
    for name, (gap, merged, want) in cases.items():
        got = check_sheet(sheet(gap, merged), None)
        ok = got["status"] == want
        fails += not ok
        print(f"self-test {name}: want {want}, got {got['status']} {'PASS' if ok else 'FAIL'}")
    for name, col, want in (("black", "black", True), ("white", "white", False)):
        ok = bool(black_reason(Image.new("RGBA", (100, 100), col))) == want
        fails += not ok
        print(f"self-test {name} thumbnail: {'PASS' if ok else 'FAIL'}")
    return 1 if fails else 0


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("themes", nargs="*", help="theme folders (each with theme.json)")
    p.add_argument("--out", help="folder for pictures of LEAK and CHECK sheets (leaked paper in red)")
    p.add_argument("--self-test", action="store_true")
    a = p.parse_args()
    if a.self_test:
        sys.exit(self_test())
    if not a.themes:
        p.print_usage()
        sys.exit(2)
    bad = False
    for t in a.themes:
        folder = Path(t)
        bad |= report(folder.name, check_theme(folder, Path(a.out) / folder.name if a.out else None))
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
