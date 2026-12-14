"""Draws the generic themes: original line art, no characters, no copyright.

Run: uv run python -I tools/draw_themes.py
Writes SVG files into tools/art/<theme>/. Then tools/make_theme.py turns each folder
into a theme (same cleaner as the downloaded sheets).

Rules for every sheet: thick black lines, closed shapes (so tap fill works),
open lines only where a leak does not matter.
"""
import math
from pathlib import Path

OUT = Path(__file__).resolve().parent / "art"
W, H = 1024, 768


def f(p):
    return f"{p[0]:.1f} {p[1]:.1f}"


def on_circle(cx, cy, r, deg, inset=4):
    a = math.radians(deg)
    return (cx + (r - inset) * math.cos(a), cy + (r - inset) * math.sin(a))


class Sheet:
    def __init__(self):
        self.parts = []

    def raw(self, s):
        self.parts.append(s)

    def circle(self, cx, cy, r, fill=False):
        self.raw(f'<circle cx="{cx}" cy="{cy}" r="{r}"{self._fill(fill)}/>')

    def ellipse(self, cx, cy, rx, ry, fill=False):
        self.raw(f'<ellipse cx="{cx}" cy="{cy}" rx="{rx}" ry="{ry}"{self._fill(fill)}/>')

    def rect(self, x, y, w, h, rx=0):
        self.raw(f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{rx}"{self._fill(False)}/>')

    def path(self, d, fill=False):
        closed = fill or "Z" in d
        self.raw(f'<path d="{d}"{self._fill(fill) if closed else ""}/>')

    def poly(self, pts, closed=True, fill=False):
        d = "M " + " L ".join(f(p) for p in pts) + (" Z" if closed else "")
        self.path(d, fill)

    def line(self, a, b):
        self.path(f"M {f(a)} L {f(b)}")

    def star(self, cx, cy, r_out, r_in=None, points=5, rot=-90):
        r_in = r_in or r_out * 0.45
        pts = []
        for i in range(points * 2):
            r = r_out if i % 2 == 0 else r_in
            a = math.radians(rot + i * 180 / points)
            pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
        self.poly(pts)

    def sparkle(self, cx, cy, r):
        """Four-point twinkle star."""
        self.star(cx, cy, r, r * 0.28, points=4)

    def cloud(self, cx, cy, s=1.0):
        """One outline with three bumps, so it is a single area to fill."""
        def pt(x, y):
            return f"{cx + x * s:.1f} {cy + y * s:.1f}"
        self.path(f"M {pt(-80, 34)} A {30 * s:.1f} {30 * s:.1f} 0 0 1 {pt(-52, -12)} "
                  f"A {46 * s:.1f} {46 * s:.1f} 0 0 1 {pt(38, -20)} "
                  f"A {32 * s:.1f} {32 * s:.1f} 0 0 1 {pt(80, 34)} Z")

    def flower(self, cx, cy, r=14, stem_to=None):
        for k in range(5):
            a = math.radians(-90 + k * 72)
            self.circle(round(cx + r * 1.3 * math.cos(a), 1), round(cy + r * 1.3 * math.sin(a), 1), r)
        self.circle(cx, cy, r * 0.8)
        if stem_to:
            self.line((cx, cy + r * 2.2), (cx, stem_to))

    def waves(self, y, x0=90, x1=934, step=70, amp=22):
        d = f"M {x0} {y}"
        x = x0
        up = True
        while x + step <= x1:
            d += f" Q {x + step / 2} {y - amp if up else y + amp} {x + step} {y}"
            x += step
            up = not up
        self.path(d)

    def eyes(self, x1, x2, y, r=11):
        self.ellipse(x1, y, r, r * 1.3, fill=True)
        self.ellipse(x2, y, r, r * 1.3, fill=True)

    def smile(self, cx, cy, w=30, depth=16):
        self.path(f"M {cx - w} {cy} Q {cx} {cy + depth * 2} {cx + w} {cy}")

    @staticmethod
    def _fill(fill):
        # Closed shapes are filled white: a shape drawn later hides the lines of one drawn earlier,
        # so overlaps never show. Draw back to front.
        return ' fill="#000" stroke="none"' if fill else ' fill="#fff"'

    def svg(self):
        body = "\n  ".join(self.parts)
        return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W} {H}" width="{W}" height="{H}">\n'
                f'<g fill="none" stroke="#000" stroke-width="9" stroke-linecap="round" stroke-linejoin="round">\n'
                f"  {body}\n</g>\n</svg>\n")


# ---------------------------------------------------------------- Állatok

def cat(s):
    hx, hy, hr = 512, 280, 120
    s.circle(hx, hy, hr)
    s.poly([on_circle(hx, hy, hr, -150), (408, 128), on_circle(hx, hy, hr, -112)], closed=False)
    s.poly([on_circle(hx, hy, hr, -68), (616, 128), on_circle(hx, hy, hr, -30)], closed=False)
    s.poly([(432, 190), (420, 150), (458, 175)], closed=False)
    s.poly([(592, 190), (604, 150), (566, 175)], closed=False)
    s.eyes(468, 556, 262, 13)
    s.poly([(498, 300), (526, 300), (512, 316)], fill=True)
    s.path("M 512 316 Q 500 340 480 330 M 512 316 Q 524 340 544 330")
    for y1, y2 in ((298, 285), (312, 318)):
        s.line((452, y1), (386, y2))
        s.line((572, y1), (638, y2))
    a, b = on_circle(hx, hy, hr, 124), on_circle(hx, hy, hr, 56)
    s.path(f"M {f(a)} C 375 460 368 640 420 690 L 604 690 C 656 640 649 460 {f(b)}")
    s.line((482, 590), (482, 690))
    s.line((542, 590), (542, 690))
    s.path("M 630 650 C 730 660 768 580 722 520 C 708 503 684 514 694 532 C 724 580 700 618 628 612 Z")


def dog(s):
    hx, hy, hr = 512, 300, 115
    s.circle(hx, hy, hr)
    s.path(f"M {f(on_circle(hx, hy, hr, -145))} C 330 210 318 380 380 402 C 404 410 414 392 {f(on_circle(hx, hy, hr, 165))}")
    s.path(f"M {f(on_circle(hx, hy, hr, -35))} C 694 210 706 380 644 402 C 620 410 610 392 {f(on_circle(hx, hy, hr, 15))}")
    s.eyes(470, 554, 278, 12)
    s.ellipse(512, 350, 56, 40)
    s.ellipse(512, 330, 21, 14, fill=True)
    s.path("M 512 344 L 512 362 M 488 364 Q 512 384 536 364")
    a, b = on_circle(hx, hy, hr, 120), on_circle(hx, hy, hr, 60)
    s.path(f"M {f(a)} C 392 470 398 680 440 690 L 584 690 C 626 680 632 470 {f(b)}")
    s.line((484, 600), (484, 690))
    s.line((540, 600), (540, 690))
    s.circle(512, 432, 17)
    s.path("M 596 640 C 690 630 712 560 700 536 C 686 560 650 600 598 608 Z")


def bunny(s):
    s.ellipse(462, 150, 34, 98)
    s.ellipse(562, 150, 34, 98)
    s.ellipse(462, 157, 15, 66)
    s.ellipse(562, 157, 15, 66)
    s.ellipse(512, 330, 108, 96)
    s.eyes(474, 550, 318, 12)
    s.poly([(500, 346), (524, 346), (512, 360)], fill=True)
    s.path("M 512 360 Q 500 382 486 374 M 512 360 Q 524 382 538 374")
    for y1, y2 in ((352, 340), (364, 370)):
        s.line((470, y1), (404, y2))
        s.line((554, y1), (620, y2))
    s.ellipse(512, 562, 138, 130)
    s.ellipse(512, 596, 72, 76)
    s.ellipse(446, 694, 54, 26)
    s.ellipse(578, 694, 54, 26)
    s.circle(674, 612, 30)


def elephant(s):
    hx, hy, hr = 330, 330, 95
    a, b = on_circle(hx, hy, hr, -20, 0), on_circle(hx, hy, hr, 60, 0)
    body = [a, (520, 230), (800, 250), (810, 420), (815, 580), (520, 580), b]
    s.circle(hx, hy, hr)
    s.path(f"M {f(a)} C {f(body[1])} {f(body[2])} {f(body[3])} C {f(body[4])} {f(body[5])} {f(b)} "
           f"A {hr} {hr} 0 0 0 {f(a)} Z")
    s.ellipse(360, 340, 46, 66)
    s.ellipse(290, 312, 10, 13, fill=True)
    t0, t1 = on_circle(hx, hy, hr, 160, 0), on_circle(hx, hy, hr, 118, 0)
    s.path(f"M {f(t0)} C 214 420 214 540 250 590 C 262 608 292 600 282 584 C 256 540 262 470 {f(t1)} "
           f"A {hr} {hr} 0 0 1 {f(t0)} Z")

    def bottom(x):
        # y of the body's lower curve at x (sampled cubic)
        p0, p1, p2, p3 = body[3], body[4], body[5], body[6]
        best = None
        for i in range(401):
            t = i / 400
            bx = (1-t)**3*p0[0] + 3*(1-t)**2*t*p1[0] + 3*(1-t)*t*t*p2[0] + t**3*p3[0]
            by = (1-t)**3*p0[1] + 3*(1-t)**2*t*p1[1] + 3*(1-t)*t*t*p2[1] + t**3*p3[1]
            if best is None or abs(bx - x) < abs(best[0] - x):
                best = (bx, by)
        return best[1] - 3

    for x in (440, 520, 650, 730):
        s.path(f"M {x} {bottom(x):.1f} L {x} 650 Q {x + 30} 668 {x + 60} 650 L {x + 60} {bottom(x + 60):.1f}")
    s.path("M 810 420 C 840 440 850 480 842 512")
    s.path("M 842 512 L 830 540 M 842 512 L 856 540")


def lion(s):
    cx, cy = 512, 370
    d = ""
    n = 14
    for i in range(n):
        a0 = math.radians(i * 360 / n)
        a1 = math.radians((i + 1) * 360 / n)
        am = (a0 + a1) / 2
        p0 = (cx + 160 * math.cos(a0), cy + 160 * math.sin(a0))
        c = (cx + 205 * math.cos(am), cy + 205 * math.sin(am))
        p1 = (cx + 160 * math.cos(a1), cy + 160 * math.sin(a1))
        d += (f"M {f(p0)} " if i == 0 else "") + f"Q {f(c)} {f(p1)} "
    s.path(d + "Z")
    s.circle(cx, cy, 112)
    s.circle(422, 263, 24)
    s.circle(602, 263, 24)
    s.eyes(470, 554, 350, 12)
    s.ellipse(512, 418, 62, 36)
    s.poly([(494, 394), (530, 394), (512, 412)], fill=True)
    s.line((512, 412), (512, 428))
    s.path("M 482 428 Q 497 444 512 428 Q 527 444 542 428")


def owl(s):
    s.rect(240, 628, 544, 40, 20)
    s.ellipse(512, 420, 172, 222)
    s.poly([(398, 268), (384, 168), (468, 228)])
    s.poly([(626, 268), (640, 168), (556, 228)])
    s.circle(448, 330, 62)
    s.circle(576, 330, 62)
    s.circle(456, 336, 24, fill=True)
    s.circle(568, 336, 24, fill=True)
    s.poly([(496, 372), (528, 372), (512, 408)])
    s.path("M 356 380 C 296 452 306 566 384 604 C 372 522 380 452 404 404 Z")
    s.path("M 668 380 C 728 452 718 566 640 604 C 652 522 644 452 620 404 Z")
    s.ellipse(512, 526, 92, 96)
    for (x, y) in ((482, 486), (542, 486), (512, 526), (482, 566), (542, 566)):
        s.path(f"M {x - 14} {y} Q {x} {y + 16} {x + 14} {y}")
    for x in (468, 556):
        s.path(f"M {x - 22} 640 Q {x - 11} 616 {x} 640 Q {x + 11} 616 {x + 22} 640")


# ---------------------------------------------------------------- Tenger

def whale(s):
    s.path("M 200 420 C 200 280 420 232 562 262 C 702 292 760 380 760 432 C 760 502 640 542 480 542 "
           "C 330 542 200 522 200 420 Z")
    s.path("M 740 420 C 800 380 840 330 884 318 C 874 380 842 412 830 432 C 852 452 884 492 884 544 "
           "C 832 522 790 482 744 452 Z")
    s.ellipse(330, 398, 11, 14, fill=True)
    s.path("M 232 462 Q 300 504 382 480")
    s.path("M 262 500 C 362 532 522 532 642 498")
    s.path("M 452 252 C 442 202 420 182 390 176 M 452 252 C 456 196 472 176 502 166")
    s.circle(378, 164, 12)
    s.circle(514, 150, 12)
    s.waves(650)


def octopus(s):
    cx, cy, rx, ry = 512, 280, 150, 130

    def head_y(x):
        return cy + ry * math.sqrt(max(0.0, 1 - ((x - cx) / rx) ** 2)) - 2

    s.ellipse(cx, cy, rx, ry)
    for xc in (400, 445, 490, 535, 580, 625):
        half = 17
        left, right = [], []
        for k in range(0, 41):
            y = 400 + k * 5.5
            off = 12 * math.sin((y - 400) / 210 * 2 * math.pi)
            left.append((xc - half + off, y))
            right.append((xc + half + off, y))
        left[0] = (left[0][0], head_y(left[0][0]))
        right[0] = (right[0][0], head_y(right[0][0]))
        end_l, end_r = left[-1], right[-1]
        d = "M " + " L ".join(f(p) for p in left)
        d += f" A {half} {half} 0 0 0 {f(end_r)} "
        d += "L " + " L ".join(f(p) for p in reversed(right))
        s.path(d)
    s.circle(456, 270, 32)
    s.circle(568, 270, 32)
    s.circle(462, 276, 13, fill=True)
    s.circle(562, 276, 13, fill=True)
    s.smile(512, 330, 34, 12)
    for (x, y, r) in ((440, 200, 16), (590, 190, 20), (520, 172, 12)):
        s.circle(x, y, r)


def crab(s):
    s.line((458, 330), (448, 262))
    s.line((566, 330), (576, 262))
    s.circle(446, 240, 24)
    s.circle(578, 240, 24)
    s.circle(450, 244, 9, fill=True)
    s.circle(574, 244, 9, fill=True)
    s.ellipse(512, 430, 172, 112)
    s.smile(512, 450, 40, 14)
    s.path("M 360 380 C 320 350 296 330 280 312")
    s.path("M 664 380 C 704 350 728 330 744 312")
    s.circle(252, 270, 58)
    s.circle(772, 270, 58)
    s.poly([(204, 236), (254, 270), (198, 290)], closed=False)
    s.poly([(820, 236), (770, 270), (826, 290)], closed=False)
    for i, y in enumerate((440, 480, 516)):
        s.path(f"M {362 - i * 4} {y} L {300 - i * 10} {y + 30} L {286 - i * 10} {y + 80}")
        s.path(f"M {662 + i * 4} {y} L {724 + i * 10} {y + 30} L {738 + i * 10} {y + 80}")
    s.waves(660)


def jellyfish(s):
    d = "M 352 380 C 352 214 672 214 672 380"
    x = 672
    for i in range(6):
        nx = x - 320 / 6
        d += f" Q {x - 320 / 12:.1f} 408 {nx:.1f} 380"
        x = nx
    s.path(d + " Z")
    s.eyes(470, 554, 320, 11)
    s.smile(512, 344, 26, 10)
    for x in (404, 458, 512, 566, 620):
        s.path(f"M {x} 396 C {x - 26} 452 {x + 26} 512 {x} 562 S {x - 22} 626 {x + 6} 664")
    for (x, y, r) in ((250, 200, 20), (290, 140, 12), (770, 220, 24), (740, 150, 12), (820, 470, 16)):
        s.circle(x, y, r)


def starfish(s):
    s.star(380, 420, 180, 82)
    s.eyes(350, 410, 400, 11)
    s.smile(380, 442, 26, 10)
    s.path("M 630 540 C 592 420 654 330 720 330 C 786 330 848 420 810 540 Z")
    for p in ((660, 392), (690, 350), (720, 340), (750, 350), (780, 392)):
        s.line((720, 540), p)
    s.rect(692, 538, 56, 28, 8)
    s.waves(640, step=90, amp=18)


def sailboat(s):
    s.circle(170, 150, 56)
    for k in range(8):
        a = math.radians(k * 45)
        s.line((170 + 74 * math.cos(a), 150 + 74 * math.sin(a)), (170 + 100 * math.cos(a), 150 + 100 * math.sin(a)))
    s.line((512, 482), (512, 178))
    s.poly([(512, 178), (572, 194), (512, 210)])
    s.poly([(522, 196), (522, 460), (708, 460)])
    s.poly([(502, 226), (502, 460), (356, 460)])
    s.poly([(296, 480), (728, 480), (664, 564), (360, 564)])
    s.circle(430, 522, 16)
    s.circle(512, 522, 16)
    s.circle(594, 522, 16)
    s.waves(600, step=80)
    s.waves(660, step=80)
    s.cloud(800, 160, 0.9)


# ---------------------------------------------------------------- Járművek

def bus(s):
    s.rect(196, 250, 628, 300, 40)
    for x in (236, 346, 456, 566):
        s.rect(x, 290, 92, 100, 12)
    s.rect(690, 290, 92, 228, 12)
    s.line((736, 290), (736, 518))
    s.line((196, 430), (690, 430))
    s.rect(800, 470, 24, 40, 8)
    s.rect(180, 500, 30, 40, 8)
    for x in (330, 690):
        s.circle(x, 560, 62)
        s.circle(x, 560, 24)
    s.line((100, 624), (924, 624))


def train(s):
    s.circle(330, 190, 30)
    s.circle(384, 150, 40)
    s.circle(454, 118, 48)
    s.rect(286, 232, 90, 26, 8)
    s.rect(302, 256, 58, 80, 6)
    s.rect(244, 330, 330, 160, 30)
    s.rect(540, 210, 244, 32, 10)
    s.rect(560, 240, 204, 250, 14)
    s.rect(598, 272, 128, 90, 10)
    s.poly([(246, 448), (196, 524), (246, 524)])
    s.circle(220, 380, 22)
    for (x, r) in ((330, 56), (470, 56), (664, 70)):
        s.circle(x, 530 - (r - 56), r)
        s.circle(x, 530 - (r - 56), r * 0.4)
    s.line((310, 530), (664, 516))
    s.line((110, 604), (914, 604))


def airplane(s):
    s.poly([(212, 352), (160, 210), (254, 210), (330, 346)])
    s.path("M 180 400 C 180 362 222 342 280 342 L 760 342 C 832 342 872 372 884 400 C 872 428 832 452 760 452 "
           "L 280 452 C 222 452 180 434 180 400 Z")
    s.poly([(420, 420), (566, 420), (476, 610), (392, 610)])
    s.rect(436, 520, 96, 42, 20)
    for x in range(360, 700, 60):
        s.circle(x, 388, 17)
    s.path("M 786 360 C 820 362 846 376 858 394 L 790 394 Z")
    s.cloud(830, 600, 0.9)
    s.cloud(220, 620, 0.8)


def tractor(s):
    s.rect(286, 204, 232, 26, 10)
    s.rect(302, 228, 200, 220, 14)
    s.rect(330, 254, 144, 110, 10)
    s.rect(500, 372, 290, 116, 16)
    s.rect(650, 292, 22, 82, 6)
    s.rect(640, 278, 42, 18, 6)
    for y in (396, 420, 444, 468):
        s.line((790, y), (760, y))
    s.circle(360, 512, 122)
    s.circle(360, 512, 46)
    s.circle(724, 556, 72)
    s.circle(724, 556, 26)
    s.line((90, 630), (934, 630))


def firetruck(s):
    s.line((180, 268), (690, 268))
    s.line((180, 290), (690, 290))
    for x in range(200, 690, 52):
        s.line((x, 268), (x, 290))
    s.rect(150, 302, 562, 200, 20)
    s.rect(706, 242, 176, 260, 26)
    s.rect(738, 272, 112, 92, 12)
    s.rect(770, 214, 52, 28, 12)
    s.circle(320, 402, 46)
    s.circle(320, 402, 16)
    s.rect(420, 332, 120, 132, 10)
    s.rect(562, 332, 120, 132, 10)
    s.rect(860, 440, 30, 40, 8)
    for x in (282, 764):
        s.circle(x, 522, 62)
        s.circle(x, 522, 24)
    s.line((90, 586), (934, 586))


def balloon(s):
    s.path("M 512 118 C 702 118 762 300 640 430 L 572 500 L 452 500 L 384 430 C 262 300 322 118 512 118 Z")
    s.path("M 512 118 C 446 200 446 400 486 500")
    s.path("M 512 118 C 578 200 578 400 538 500")
    s.path("M 332 300 C 420 330 604 330 692 300")
    s.line((460, 500), (470, 590))
    s.line((564, 500), (554, 590))
    s.rect(446, 588, 132, 92, 12)
    s.line((446, 620), (578, 620))
    s.line((446, 650), (578, 650))
    s.cloud(190, 250)
    s.cloud(840, 330, 0.9)


# ---------------------------------------------------------------- Mesevilág

def castle(s):
    s.rect(312, 330, 400, 330)
    for x in (352, 432, 512, 592):
        s.rect(x, 294, 50, 40, 4)
    s.rect(232, 250, 112, 410)
    s.rect(680, 250, 112, 410)
    s.poly([(220, 252), (288, 116), (356, 252)])
    s.poly([(668, 252), (736, 116), (804, 252)])
    s.line((288, 116), (288, 70))
    s.poly([(288, 70), (334, 84), (288, 98)])
    s.line((736, 116), (736, 70))
    s.poly([(736, 70), (782, 84), (736, 98)])
    s.path("M 452 660 L 452 540 A 60 60 0 0 1 572 540 L 572 660")
    s.circle(552, 600, 7, fill=True)
    for x in (288, 736):
        s.path(f"M {x - 22} 380 L {x - 22} 340 A 22 22 0 0 1 {x + 22} 340 L {x + 22} 380 Z")
    s.circle(412, 440, 30)
    s.circle(612, 440, 30)
    s.line((120, 660), (904, 660))


def crown(s):
    s.path("M 312 470 L 288 256 L 400 362 L 512 204 L 624 362 L 736 256 L 712 470 Z")
    s.rect(312, 470, 400, 92, 14)
    s.circle(288, 240, 22)
    s.circle(512, 186, 26)
    s.circle(736, 240, 22)
    s.ellipse(410, 516, 28, 22)
    s.poly([(512, 488), (544, 516), (512, 544), (480, 516)])
    s.ellipse(614, 516, 28, 22)
    s.circle(512, 380, 30)
    for (x, y, r) in ((170, 190, 40), (860, 200, 36), (850, 540, 30), (170, 520, 34)):
        s.sparkle(x, y, r)


def unicorn(s):
    s.path("M 472 268 C 404 256 334 318 344 400 C 304 440 304 510 338 546 C 312 590 332 634 384 646 "
           "L 410 646 C 388 560 394 420 472 268 Z")
    s.path("M 400 450 C 380 420 382 380 410 350 M 386 560 C 366 530 372 500 392 482")
    s.path("M 384 646 C 366 520 372 384 442 302 C 502 242 592 242 642 282 C 692 322 742 382 772 422 "
           "C 792 452 776 488 740 490 C 700 494 660 482 630 480 C 602 502 592 562 602 646 Z")
    s.poly([(470, 296), (488, 196), (532, 272)])
    s.poly([(560, 262), (604, 104), (618, 270)])
    for y in (236, 200, 164):
        s.line((574 + (262 - y) * 0.12, y + 12), (606 + (262 - y) * 0.02, y - 2))
    s.path("M 600 352 Q 622 370 646 352")
    s.line((606, 358), (596, 372))
    s.line((622, 364), (620, 380))
    s.line((638, 358), (644, 372))
    s.ellipse(744, 456, 7, 5, fill=True)
    s.path("M 700 486 Q 714 474 728 482")
    s.star(820, 190, 40, 18)
    s.sparkle(230, 230, 34)
    s.line((300, 646), (840, 646))


def mushroom_house(s):
    s.path("M 360 396 L 342 640 L 682 640 L 664 396 Z")
    s.path("M 276 384 C 276 196 748 196 748 384 C 748 418 276 418 276 384 Z")
    for (x, y, r) in ((398, 302, 30), (530, 256, 38), (644, 318, 28), (476, 354, 18)):
        s.circle(x, y, r)
    s.path("M 468 640 L 468 542 A 44 44 0 0 1 556 542 L 556 640")
    s.circle(540, 596, 6, fill=True)
    for x in (418, 606):
        s.circle(x, 484, 32)
        s.line((x - 32, 484), (x + 32, 484))
        s.line((x, 452), (x, 516))
    s.line((150, 640), (874, 640))
    s.flower(220, 560, 14, stem_to=640)
    s.flower(810, 570, 14, stem_to=640)


def princess(s):
    s.path("M 452 200 C 420 260 414 330 436 372 C 458 350 464 300 458 236 Z")
    s.path("M 572 200 C 604 260 610 330 588 372 C 566 350 560 300 566 236 Z")
    s.circle(512, 222, 72)
    s.path("M 446 196 Q 512 148 578 196")
    s.poly([(462, 162), (462, 112), (487, 140), (512, 100), (537, 140), (562, 112), (562, 162)])
    s.eyes(488, 536, 226, 9)
    s.smile(512, 252, 16, 8)
    s.circle(470, 252, 9)
    s.circle(554, 252, 9)
    s.line((498, 292), (498, 306))
    s.line((526, 292), (526, 306))
    s.poly([(470, 304), (554, 304), (570, 400), (454, 400)])
    s.circle(460, 318, 24)
    s.circle(564, 318, 24)
    s.path("M 454 400 C 400 480 352 580 320 662 L 704 662 C 672 580 624 480 570 400 Z")
    s.waves(636, x0=340, x1=684, step=48, amp=14)
    s.path("M 446 334 C 420 370 406 410 404 440")
    s.path("M 578 334 C 604 370 618 410 620 440")
    s.circle(404, 452, 14)
    s.circle(620, 452, 14)
    s.line((626, 440), (690, 352))
    s.star(700, 334, 32, 14)
    for (x, y, r) in ((800, 220, 30), (240, 300, 26), (790, 520, 24)):
        s.sparkle(x, y, r)


def cake(s):
    s.ellipse(512, 626, 262, 40)
    s.rect(322, 470, 380, 150, 16)
    s.rect(402, 350, 220, 122, 14)
    d = "M 322 506"
    x = 322
    while x < 702:
        d += f" Q {x + 19} {540} {min(x + 38, 702)} 506"
        x += 38
    s.path(d)
    d = "M 402 384"
    x = 402
    while x < 622:
        d += f" Q {x + 22} {414} {min(x + 44, 622)} 384"
        x += 44
    s.path(d)
    for (x, top) in ((450, 272), (500, 262), (550, 272)):
        s.rect(x, top, 24, 352 - top, 6)
        cx = x + 12
        s.path(f"M {cx} {top - 6} C {cx - 16} {top - 22} {cx - 8} {top - 44} {cx} {top - 58} "
               f"C {cx + 8} {top - 44} {cx + 16} {top - 22} {cx} {top - 6} Z")
    for (x, y) in ((360, 570), (420, 590), (480, 560), (560, 586), (620, 562), (668, 590)):
        s.line((x, y), (x + 14, y - 10))
    s.sparkle(220, 240, 36)
    s.sparkle(810, 260, 30)


THEMES = {
    "allatok": [("macska", cat), ("kutya", dog), ("nyuszi", bunny), ("elefant", elephant),
                ("oroszlan", lion), ("bagoly", owl)],
    "tenger": [("balna", whale), ("polip", octopus), ("rak", crab), ("medusza", jellyfish),
               ("tengericsillag", starfish), ("vitorlas", sailboat)],
    "jarmuvek": [("busz", bus), ("vonat", train), ("repulo", airplane), ("traktor", tractor),
                 ("tuzolto", firetruck), ("holeg-ballon", balloon)],
    "mesevilag": [("kastely", castle), ("korona", crown), ("unikornis", unicorn), ("gombahaz", mushroom_house),
                  ("hercegno", princess), ("torta", cake)],
}

if __name__ == "__main__":
    for theme, sheets in THEMES.items():
        folder = OUT / theme
        folder.mkdir(parents=True, exist_ok=True)
        for old in folder.glob("*.svg"):
            old.unlink()
        for i, (name, draw) in enumerate(sheets, 1):
            s = Sheet()
            draw(s)
            (folder / f"{i:02d}-{name}.svg").write_text(s.svg(), encoding="utf-8")
        print(f"{theme}: {len(sheets)} sheets")
