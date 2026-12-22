"""Quick self-test for sheet_quality.py: a made-up sheet with known faults.

Run: uv run --with pillow --with numpy --with scipy --with scikit-image python -I tools/test_sheet_quality.py
"""
import json
import sys
import tempfile
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, str(Path(__file__).resolve().parent))
import sheet_quality as sq  # noqa: E402


def font(size):
    try:
        return ImageFont.truetype("DejaVuSans.ttf", size)
    except OSError:
        return ImageFont.load_default(size)


def fake_sheet() -> Image.Image:
    """Landscape figure, wrong size (1000x700), near the edge, with text, specks, a pinhole and a line gap."""
    im = Image.new("L", (1000, 700), 0)
    d = ImageDraw.Draw(im)
    d.ellipse([20, 40, 480, 520], outline=255, width=6)            # head: too near the edge
    d.ellipse([520, 120, 900, 480], outline=255, width=6)           # body
    d.line([480, 280, 520, 280], fill=255, width=6)
    d.ellipse([200, 200, 250, 250], outline=255, width=5)           # eye
    d.rectangle([300, 300, 308, 308], fill=255)                     # pinhole-sized blob
    d.arc([560, 160, 860, 440], 0, 340, fill=255, width=6)          # inner shape 
    d.line([600, 330, 600, 300, 680, 300, 680, 360, 600, 360, 600, 334], fill=255, width=4)  # box, 3 px gap
    for x, y in ((700, 600), (730, 640), (60, 600)):
        d.rectangle([x, y, x + 1, y + 1], fill=255)                 # specks
    d.text((300, 610), "WWW.EXAMPLE.COM", fill=255, font=font(40))  # watermark under the figure
    a = np.array(im)
    rgba = np.zeros((700, 1000, 4), np.uint8)
    rgba[..., 3] = a
    return Image.fromarray(rgba, "RGBA")


def main():
    with tempfile.TemporaryDirectory() as tmp:
        tmp = Path(tmp)
        theme = tmp / "t" / "demo"
        theme.mkdir(parents=True)
        sheet = fake_sheet()
        sheet.save(theme / "demo-01.png")
        sq.make_thumb(sheet).save(theme / "demo-01-thumb.png")
        (theme / "theme.json").write_text(json.dumps({"id": "demo", "name": "Demo", "cover": "demo-01-thumb.png",
            "sheets": [{"id": "demo-01", "image": "demo-01.png", "thumb": "demo-01-thumb.png"}]}))
        for cmd in ("check", "fix"):
            sys.argv = ["x", cmd, "--theme", str(theme), "--out", str(tmp / cmd), "--line", "12"]
            assert sq.main() == 0
        report = json.loads((tmp / "check" / "report.json").read_text())[0]
        said = " ".join(report["fixed"] + report["look"])
        for word in ("text or watermark", "speck", "canvas", "gap"):
            assert word in said, (word, said)
        fixed = Image.open(tmp / "fix" / "demo" / "demo-01.png")
        assert fixed.size == (2048, 1536), fixed.size
        a = np.array(fixed.split()[3]) > 128
        ys, xs = np.where(a)
        assert min(xs.min(), ys.min(), 2048 - xs.max(), 1536 - ys.max()) >= 55, "margin"
        # the text is gone: nothing left in the bottom band below the figure's lowest circle
        sys.argv = ["x", "check", "--theme", str(tmp / "fix" / "demo"), "--out", str(tmp / "again"), "--line", "12"]
        sq.main()
        second = json.loads((tmp / "again" / "report.json").read_text())[0]
        assert not any("watermark" in n or "speck" in n or "canvas" in n for n in second["fixed"]), second
        print("OK: self-test passed")


def test_cut_edges():
    """A dress cut off at the bottom of the picture: two walls and a middle line run down and stop on the edge.
    The edge line must close the two panels."""
    im = Image.new("L", (2048, 1536), 0)
    d = ImageDraw.Draw(im)
    d.line([900, 300, 1100, 300], fill=255, width=8)               # top of the dress
    for x0, x1 in ((900, 780), (1000, 1000), (1100, 1220)):
        d.line([x0, 300, x1, 1200], fill=255, width=8)             # two sides and a middle line
    ink = np.array(im) > 128
    ink[1201:, :] = False
    before = sq.tappable_count(ink, 1000)
    added, n = sq.cut_edges(ink, 8, 1000)
    after = sq.tappable_count(ink | added, 1000)
    assert n >= 1 and after > before, (n, before, after)
    # A closed drawing gets no line.
    closed = np.zeros_like(ink)
    closed[200:400, 200:400] = True
    closed[210:390, 210:390] = False
    assert sq.cut_edges(closed, 10, 1000)[1] == 0
    print("OK: cut-edge test passed")


def test_colours_and_bar():
    """A solid footer bar is removed; a sheet with one named area and two unnamed ones ends with every area coloured."""
    import sheet_colours as sc
    im = Image.new("L", (2048, 1536), 0)
    d = ImageDraw.Draw(im)
    d.rectangle([300, 200, 1700, 1000], outline=255, width=10)     # outer shape
    d.line([1000, 200, 1000, 1000], fill=255, width=10)            # splits it into two areas
    d.ellipse([500, 450, 700, 650], outline=255, width=10)         # an area inside the left one
    d.rectangle([300, 1250, 1700, 1330], fill=255)                 # solid bar
    rgba = np.zeros((1536, 2048, 4), np.uint8)
    rgba[..., 3] = np.array(im)
    with tempfile.TemporaryDirectory() as tmp:
        theme = Path(tmp) / "t" / "demo"
        theme.mkdir(parents=True)
        Image.fromarray(rgba, "RGBA").save(theme / "demo-01.png")
        sheet = {"id": "demo-01", "image": "demo-01.png", "thumb": "x.png",
                 "colours": [{"at": [0.6, 0.4], "hex": "FF0000"}]}
        (theme / "theme.json").write_text(json.dumps({"id": "demo", "name": "Demo", "sheets": [sheet]}))
        sys.argv = ["x", "fix", "--theme", str(theme), "--out", str(Path(tmp) / "fix"), "--line", "10"]
        sq.main()
        fixed = Image.open(Path(tmp) / "fix" / "demo" / "demo-01.png")
        a = np.array(fixed.split()[3]) > 128
        assert a[int(0.9 * a.shape[0]):].sum() < 0.002 * a.size, "bar not removed"
        sys.argv = ["x", "--theme", str(Path(tmp) / "fix" / "demo"), "--out", str(Path(tmp) / "col")]
        sc.main()
        out = json.loads((Path(tmp) / "col" / "demo" / "theme.json").read_text())["sheets"][0]["colours"]
        assert len(out) >= 3, out
        assert all(c["hex"] == "FF0000" for c in out), out   # unnamed areas take the nearest named colour
    print("OK: colours and bar test passed")


def test_eyes_white():
    """Two round patches, each with a solid pupil, are eyes: white. A single mark (a nose) is not."""
    import sheet_colours as sc
    import colour_map as cm
    im = Image.new("L", (2048, 1536), 0)
    d = ImageDraw.Draw(im)
    d.ellipse([400, 300, 900, 800], outline=255, width=10)       # head
    for cx in (550, 750):
        d.ellipse([cx - 60, 450 - 60, cx + 60, 450 + 60], outline=255, width=8)   # eye patch
        d.ellipse([cx - 25, 450 - 25, cx + 25, 450 + 25], fill=255)               # pupil
    d.ellipse([625, 650, 675, 700], fill=255)                                      # nose
    rgba = np.zeros((1536, 2048, 4), np.uint8)
    rgba[..., 3] = np.array(im)
    art = Image.fromarray(rgba, "RGBA")
    r = cm.compute(art)
    eyes = sc.find_eyes(art, r, np.array(im) > 128)
    assert len(eyes) == 2, eyes
    print("OK: eye test passed")


def test_small_eye_keeps_white():
    """A very small eye joins the face, unless its map point has the "eye" mark. In a finished picture a small area
    without a point takes one colour, and the theme tools keep the mark."""
    import sheet_colours as sc
    import colour_map as cm
    im = Image.new("L", (2048, 1536), 0)
    d = ImageDraw.Draw(im)
    d.ellipse([400, 300, 900, 800], outline=255, width=10)       # head
    d.ellipse([540, 440, 565, 465], outline=255, width=5)        # small eye
    d.ellipse([740, 440, 765, 465], outline=255, width=5)        # a small area without a point
    rgba = np.zeros((1536, 2048, 4), np.uint8)
    rgba[..., 3] = np.array(im)
    art = Image.fromarray(rgba, "RGBA")
    head = {"at": [650 / 2048, 600 / 1536], "hex": "FFE0C4"}
    eye = {"at": [552 / 2048, 452 / 1536], "hex": "FFFFFF", "eye": True}
    spot = lambda r, x, y: int(r["labels"][y, x])
    r = cm.compute(art, None, [head])
    assert spot(r, 552, 452) == spot(r, 650, 600), "a small area joins the face"
    r = cm.compute(art, None, [head, eye])
    assert spot(r, 552, 452) != spot(r, 650, 600), "a marked eye keeps its own area"
    r = cm.compute(art, None, [head, eye], for_picture=True)
    colours = cm.picture_colours(r, [head, eye])
    assert colours[spot(r, 552, 452)] == "FFFFFF" and colours[spot(r, 752, 452)] == "FFE0C4", colours
    with tempfile.TemporaryDirectory() as tmp:
        art.save(Path(tmp) / "a.png")
        sheet = {"id": "demo-01", "image": "a.png", "colours": [head, eye]}
        sc.process_sheet(Path(tmp), sheet)
        kept = [c for c in sheet["colours"] if c.get("eye")]
        assert len(kept) == 1 and kept[0]["hex"] == "FFFFFF", sheet["colours"]
    assert sq.remap([eye], (0, 0, 1, 0, 0, None), (2048, 1536), (2048, 1536))[0]["eye"], "remap drops the mark"
    iris = {"at": [552 / 2048, 452 / 1536], "hex": "42A5F5", "iris": 30 / 2048}
    rgb = np.full((1536, 2048, 3), 255, np.uint8)
    cm.paint_irises(rgb, r, [head, eye, iris])
    assert tuple(rgb[452, 552]) == (0x42, 0xA5, 0xF5), "the circle paints the iris"
    assert tuple(rgb[452, 580]) == (255, 255, 255), "the circle stays inside the eye, off the face"
    assert cm.picture_colours(r, [head, eye, iris]) == colours, "an iris circle names no area"
    blue = {**eye, "hex": "42A5F5"}
    with tempfile.TemporaryDirectory() as tmp:
        art.save(Path(tmp) / "a.png")
        sheet = {"id": "demo-01", "image": "a.png", "colours": [head, blue, iris]}
        sc.process_sheet(Path(tmp), sheet)
        assert [c["hex"] for c in sheet["colours"] if c.get("eye")] == ["42A5F5"], "the eye colour is lost"
        assert iris in sheet["colours"], "the iris circle is lost"
    print("OK: small eye test passed")


def test_bridge_and_thin():
    """A 16 px gap in a line is bridged (inside no longer joins outside); a small eye and its thin brow are untouched."""
    ink = Image.new("L", (600, 600), 0)
    d = ImageDraw.Draw(ink)
    d.line([100, 100, 292, 100], fill=255, width=6)              # top edge, gap from 292 to 308
    d.line([308, 100, 500, 100], fill=255, width=6)
    d.rectangle([100, 100, 500, 500], outline=255, width=6)
    d.rectangle([292, 95, 308, 108], fill=0)                      # the gap (rectangle outline drew over it)
    d.ellipse([200, 250, 232, 282], outline=255, width=3)         # eye
    d.ellipse([210, 260, 222, 272], fill=255)                     # pupil
    d.line([190, 235, 245, 235], fill=255, width=1)               # thin brow just above the eye
    d.line([350, 350, 450, 350], fill=255, width=2)               # thin line away from any eye
    a = np.array(ink) > 128
    before = sq.big_regions(a, 2000)
    added, n = sq.bridge_gaps(a, 1.0)
    if added is None:
        print("SKIP: bridge test (scikit-image missing)")
        return
    assert n >= 1, n
    assert sq.big_regions(a | added, 2000) > before, "gap not closed"
    assert not added[240:295, 195:240].any(), "bridge touched the eye"
    b = a | added
    thick, nthin = sq.thicken_thin(b, 1.0)
    assert nthin > 0 and thick[345:355, 350:450].any(), "thin line not thickened"
    assert not thick[243:295, 190:245].any(), "thin step touched the eye"
    assert thick[230:240, 190:245].any(), "thin brow not thickened"
    assert not (thick & b).any(), "only ink may be added"
    print("OK: bridge and thin-line test passed")


if __name__ == "__main__":
    main()
    test_cut_edges()
    test_colours_and_bar()
    test_eyes_white()
    test_small_eye_keeps_white()
    test_bridge_and_thin()
