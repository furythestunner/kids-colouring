"""Draws the built-in starter theme: simple original line art with thick, closed outlines.

Run: uv run --with pillow python tools/starter_theme.py
Writes Resources/Themes/starter/ (sheets, thumbs, theme.json).
"""
import json
import math
from pathlib import Path

from PIL import Image, ImageDraw

W, H = 2048, 1536
LINE = 14
INK = (0, 0, 0, 255)
OUT = Path(__file__).resolve().parent.parent / "Resources" / "Themes" / "starter"


def canvas():
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    return img, ImageDraw.Draw(img)


def ell(d, cx, cy, rx, ry, w=LINE):
    d.ellipse([cx - rx, cy - ry, cx + rx, cy + ry], outline=INK, width=w)


def poly(d, pts, w=LINE):
    d.line(list(pts) + [pts[0]], fill=INK, width=w, joint="curve")
    for x, y in pts:
        d.ellipse([x - w / 2, y - w / 2, x + w / 2, y + w / 2], fill=INK)


def line(d, pts, w=LINE):
    d.line(pts, fill=INK, width=w, joint="curve")
    for x, y in (pts[0], pts[-1]):
        d.ellipse([x - w / 2, y - w / 2, x + w / 2, y + w / 2], fill=INK)


def arc(d, cx, cy, r, a0, a1, w=LINE):
    d.arc([cx - r, cy - r, cx + r, cy + r], a0, a1, fill=INK, width=w)


def ground(d, y=1330):
    line(d, [(60, y), (W - 60, y)])


def smile(d, cx, cy, r):
    arc(d, cx, cy, r, 20, 160, w=LINE - 2)


def eyes(d, cx, cy, gap, r):
    for s in (-1, 1):
        d.ellipse([cx + s * gap - r, cy - r, cx + s * gap + r, cy + r], fill=INK)


# --- sheets -------------------------------------------------------------

def sun_and_clouds():
    img, d = canvas()
    cx, cy, r = 1024, 700, 300
    ell(d, cx, cy, r, r)
    for i in range(12):
        a = math.radians(i * 30)
        p1 = (cx + math.cos(a) * (r + 40), cy + math.sin(a) * (r + 40))
        a1, a2 = a - math.radians(9), a + math.radians(9)
        tip = (cx + math.cos(a) * (r + 190), cy + math.sin(a) * (r + 190))
        b1 = (cx + math.cos(a1) * (r + 40), cy + math.sin(a1) * (r + 40))
        b2 = (cx + math.cos(a2) * (r + 40), cy + math.sin(a2) * (r + 40))
        poly(d, [b1, tip, b2])
    eyes(d, cx, cy - 60, 100, 28)
    smile(d, cx, cy + 20, 140)
    for ox, oy, s in ((300, 260, 1.0), (1700, 1180, 1.1)):
        for dx, dy, rr in ((-120, 20, 90), (0, -30, 120), (130, 20, 95)):
            ell(d, ox + dx * s, oy + dy * s, rr * s, rr * s * 0.8)
    return img


def house():
    img, d = canvas()
    ground(d)
    poly(d, [(620, 760), (1260, 760), (1260, 1330), (620, 1330)])
    poly(d, [(560, 780), (940, 420), (1320, 780)])
    poly(d, [(860, 1050), (1020, 1050), (1020, 1330), (860, 1330)])
    poly(d, [(680, 850), (820, 850), (820, 980), (680, 980)])
    poly(d, [(1080, 850), (1220, 850), (1220, 980), (1080, 980)])
    line(d, [(750, 850), (750, 980)], w=10)
    line(d, [(1150, 850), (1150, 980)], w=10)
    poly(d, [(1100, 470), (1180, 470), (1180, 600), (1100, 600)])
    # tree
    poly(d, [(1560, 1000), (1640, 1000), (1640, 1330), (1560, 1330)])
    for dx, dy, r in ((0, -40, 170), (-150, 80, 120), (150, 80, 120)):
        ell(d, 1600 + dx, 860 + dy, r, r)
    ell(d, 1650, 380, 110, 110)
    return img


def flower_pot():
    img, d = canvas()
    poly(d, [(780, 1080), (1268, 1080), (1200, 1420), (848, 1420)])
    poly(d, [(740, 1000), (1308, 1000), (1308, 1080), (740, 1080)])
    for cx, cy, stem_x in ((1024, 430, 1024), (700, 620, 860), (1350, 620, 1190)):
        line(d, [(stem_x, 1000), (cx, cy + 90)])
        for i in range(6):
            a = math.radians(i * 60)
            ell(d, cx + math.cos(a) * 110, cy + math.sin(a) * 110, 75, 75)
        ell(d, cx, cy, 70, 70)
    poly(d, [(1024, 820), (1140, 760), (1100, 860)])
    poly(d, [(1024, 900), (900, 840), (940, 940)])
    return img


def fish():
    img, d = canvas()
    ell(d, 950, 760, 470, 300)
    poly(d, [(1400, 760), (1760, 500), (1760, 1020)])
    poly(d, [(850, 470), (1050, 300), (1150, 490)])
    poly(d, [(880, 1050), (1050, 1220), (1080, 1040)])
    ell(d, 680, 700, 60, 60)
    d.ellipse([665, 685, 705, 725], fill=INK)
    arc(d, 600, 830, 70, 300, 60)
    for sx in (900, 1080, 1250):
        arc(d, sx - 120, 760, 220, -35, 35, w=10)
    for bx, by, r in ((420, 380, 45), (330, 240, 32), (460, 150, 25)):
        ell(d, bx, by, r, r, w=10)
    return img


def car():
    img, d = canvas()
    ground(d, 1300)
    body = [(360, 1080), (360, 860), (620, 840), (800, 600), (1300, 600), (1500, 840),
            (1700, 870), (1700, 1080)]
    poly(d, body)
    poly(d, [(840, 640), (1040, 640), (1040, 840), (700, 840)])
    poly(d, [(1090, 640), (1280, 640), (1440, 840), (1090, 840)])
    for wx in (640, 1420):
        ell(d, wx, 1100, 150, 150)
        ell(d, wx, 1100, 60, 60)
    ell(d, 1660, 930, 40, 30)
    line(d, [(1060, 900), (1140, 900)], w=10)
    return img


def butterfly():
    img, d = canvas()
    ell(d, 1024, 760, 60, 330)
    ell(d, 1024, 380, 85, 85)
    line(d, [(990, 310), (900, 140)])
    line(d, [(1058, 310), (1148, 140)])
    ell(d, 895, 130, 30, 30)
    ell(d, 1153, 130, 30, 30)
    for s in (-1, 1):
        ell(d, 1024 + s * 330, 560, 260, 230)
        ell(d, 1024 + s * 300, 1010, 210, 190)
        ell(d, 1024 + s * 330, 560, 90, 80)
        ell(d, 1024 + s * 300, 1010, 70, 60)
    eyes(d, 1024, 370, 35, 14)
    return img


def cat():
    img, d = canvas()
    cx, cy = 1024, 820
    ell(d, cx, cy, 460, 400)
    for s in (-1, 1):
        poly(d, [(cx + s * 380, cy - 230), (cx + s * 420, cy - 600), (cx + s * 150, cy - 380)])
        poly(d, [(cx + s * 350, cy - 280), (cx + s * 380, cy - 500), (cx + s * 200, cy - 370)], w=10)
        ell(d, cx + s * 170, cy - 60, 70, 90)
        for dy in (-30, 40):
            line(d, [(cx + s * 120, cy + 120 + dy * 0.3), (cx + s * 470, cy + 80 + dy)], w=9)
    poly(d, [(cx - 45, cy + 70), (cx + 45, cy + 70), (cx, cy + 120)])
    arc(d, cx - 60, cy + 120, 60, 0, 150, w=10)
    arc(d, cx + 60, cy + 120, 60, 30, 180, w=10)
    return img


def balloons():
    img, d = canvas()
    knot = (1024, 1240)
    for bx, by, r in ((760, 520, 190), (1024, 380, 210), (1290, 540, 190), (900, 800, 170), (1160, 820, 170)):
        ell(d, bx, by, r * 0.85, r)
        poly(d, [(bx - 25, by + r + 5), (bx + 25, by + r + 5), (bx, by + r + 40)], w=8)
        line(d, [(bx, by + r + 40), knot], w=8)
    poly(d, [(984, 1240), (1064, 1240), (1100, 1420), (948, 1420)])
    return img


def rocket():
    img, d = canvas()
    poly(d, [(1024, 200), (1200, 520), (1200, 1080), (848, 1080), (848, 520)])
    ell(d, 1024, 640, 100, 100)
    ell(d, 1024, 640, 60, 60, w=10)
    poly(d, [(848, 820), (660, 1100), (848, 1060)])
    poly(d, [(1200, 820), (1388, 1100), (1200, 1060)])
    poly(d, [(900, 1080), (1148, 1080), (1100, 1180), (948, 1180)])
    poly(d, [(960, 1180), (1088, 1180), (1024, 1430)])
    for sx, sy in ((400, 300), (1650, 400), (450, 1100), (1600, 1150), (1500, 160)):
        star(d, sx, sy, 70)
    return img


def star(d, cx, cy, r):
    pts = []
    for i in range(10):
        rr = r if i % 2 == 0 else r * 0.45
        a = math.radians(-90 + i * 36)
        pts.append((cx + math.cos(a) * rr, cy + math.sin(a) * rr))
    poly(d, pts, w=10)


def snail():
    img, d = canvas()
    ground(d, 1240)
    poly(d, [(420, 1240), (420, 1140), (1500, 1140), (1640, 1000), (1700, 1060), (1600, 1240)])
    ell(d, 950, 820, 330, 330)
    for r in (230, 140, 60):
        ell(d, 950 + (330 - r) * 0.15, 820 + (330 - r) * 0.1, r, r, w=11)
    line(d, [(1610, 1010), (1580, 800)])
    line(d, [(1660, 1030), (1720, 830)])
    ell(d, 1575, 790, 28, 28)
    ell(d, 1725, 820, 28, 28)
    for fx in (300, 1850):
        for i in range(5):
            a = math.radians(i * 72)
            ell(d, fx + math.cos(a) * 55, 1080 + math.sin(a) * 55, 40, 40, w=10)
        ell(d, fx, 1080, 35, 35, w=10)
        line(d, [(fx, 1120), (fx, 1240)], w=10)
    return img


def ice_cream():
    img, d = canvas()
    poly(d, [(820, 820), (1228, 820), (1024, 1440)])
    for y in (950, 1080, 1210):
        frac = (y - 820) / 620
        half = 204 * (1 - frac)
        line(d, [(1024 - half, y), (1024 + half, y)], w=9)
    ell(d, 1024, 720, 250, 170)
    ell(d, 1024, 480, 200, 150)
    ell(d, 1024, 290, 140, 110)
    ell(d, 1024, 140, 55, 55)
    line(d, [(1024, 85), (1070, 20)], w=10)
    return img


def rainbow_scene():
    img, d = canvas()
    cx, cy = 1024, 1150
    for r in (820, 720, 620, 520, 420):
        arc(d, cx, cy, r, 180, 360)
    for ox in (260, 1788):
        for dx, dy, rr in ((-110, 30, 100), (0, -20, 130), (120, 30, 105)):
            ell(d, ox + dx, cy + dy, rr, rr * 0.8)
    line(d, [(cx - 820, cy), (cx - 420, cy)])
    line(d, [(cx + 420, cy), (cx + 820, cy)])
    return img


SHEETS = [
    ("sun", sun_and_clouds), ("house", house), ("flowers", flower_pot), ("fish", fish),
    ("car", car), ("butterfly", butterfly), ("cat", cat), ("balloons", balloons),
    ("rocket", rocket), ("snail", snail), ("icecream", ice_cream), ("rainbow", rainbow_scene),
]


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    sheets = []
    for i, (name, fn) in enumerate(SHEETS, start=1):
        sid = f"starter-{i:02d}-{name}"
        img = fn()
        img.save(OUT / f"{sid}.png", optimize=True)
        thumb = Image.new("RGB", img.size, "white")
        thumb.paste(img, mask=img.split()[3])
        thumb.thumbnail((480, 360), Image.LANCZOS)
        thumb.save(OUT / f"{sid}-thumb.png", optimize=True)
        sheets.append({"id": sid, "image": f"{sid}.png", "thumb": f"{sid}-thumb.png"})
    manifest = {"id": "starter", "name": "Starter", "cover": sheets[0]["thumb"], "sheets": sheets}
    (OUT / "theme.json").write_text(json.dumps(manifest, indent=2), encoding="utf-8")
    print(f"{len(sheets)} sheets -> {OUT}")


if __name__ == "__main__":
    main()
