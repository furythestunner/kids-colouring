#!/usr/bin/env python3
"""Makes the pictures of the dress-up game (dress_*) and its garment table, Colouring/Model/DressClothes.swift.

  python3 tools/dress_up.py cut <raw folder>       garments and the girl (needs pillow, numpy, scipy)
  python3 tools/dress_up.py scenes <out folder>    six SVG backgrounds (1240 x 1240) and two weather icons; `scenes.js` there
                                                   renders them to PNG (Playwright), then copy them into the asset catalogue

The raw folder holds base_girl.png (1024 x 1024, white background) and one picture per garment: the same picture, edited
by Nano Banana with "add this garment, keep everything else exactly the same". The pose does not move, so what differs
from the base picture is the garment. The raw pictures are not in the repo (project files, dressup/raw/).

One garment has up to four pictures: _top (over the girl; the wings have none), _under (bare legs below a hem, under the shoes), _back (behind
the girl: cape, wings) and _thumb (in the tray). They are cropped; the table says where they lie on the 1024 x 1024 girl.
A new garment: one raw picture, one line in GARMENTS, run `cut`, then the skill picture-gate.
"""
import json
import math
import sys
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
CATALOGUE = REPO / "Colouring" / "Assets.xcassets"
TABLE = REPO / "Colouring" / "Model" / "DressClothes.swift"

# raw picture, slot, name for VoiceOver and the tests. The order is the order in the tray.
GARMENTS = [
    ("girl_dress_winter", "body", "Zöld ruha"), ("girl_dress_summer", "body", "Sárga ruha"),
    ("girl_gown", "body", "Báli ruha"), ("girl_tutu", "body", "Tütü"),
    ("girl_dungarees", "body", "Kertésznadrág"), ("girl_pyjamas", "body", "Pizsama"),
    ("girl_rain", "body", "Esőkabát"), ("girl_coat", "body", "Télikabát"),
    ("girl_hat_knit", "hat", "Bojtos sapka"), ("girl_hat_straw", "hat", "Szalmakalap"),
    ("girl_wreath", "hat", "Virágkoszorú"), ("girl_rainhat", "hat", "Esőkalap"), ("girl_bunny", "hat", "Nyuszifül"),
    ("girl_sunglasses", "face", "Napszemüveg"), ("girl_scarf", "neck", "Sál"),
    ("girl_cape", "back", "Köpeny"), ("girl_wings", "back", "Pillangószárny"),
    ("girl_boots", "feet", "Bundás csizma"), ("girl_wellies", "feet", "Gumicsizma"),
    ("girl_sneakers", "feet", "Tornacipő"), ("girl_ballet", "feet", "Balettcipő"), ("girl_sandals", "feet", "Szandál"),
]
BARE = {"girl_tutu"}  # leaves the shoulders bare: that skin belongs to the girl, not into the tray picture
SIZE = 1024
HAIR_SHADE = (196, 88, 68)
LINING = (210, 93, 112)  # the inside of the cape
BUTTERFLY = (150, 96, 72)
OUTLINE = (44, 27, 46)  # the line colour of the Nano Banana girl


def key_of(raw):
    return raw.removeprefix("girl_").replace("_", "")


# ---------- garments ----------

def cut(raw_folder):
    import numpy as np
    from PIL import Image, ImageDraw, ImageFilter
    from scipy import ndimage as nd

    raw_folder = Path(raw_folder)

    def load(name):
        return Image.open(raw_folder / f"{name}.png").convert("RGB").resize((SIZE, SIZE), Image.LANCZOS)

    def figure(im, ref=None):
        """Not background. The small white windows closed in by hair and arms are background too (in a garment picture
        only where the base picture has background there)."""
        white = np.asarray(im).min(2) > 244
        lab, _ = nd.label(white)
        out = set(np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))) - {0}
        for i, box in enumerate(nd.find_objects(lab), 1):
            if i in out or box is None:
                continue
            part = lab[box] == i
            y = (box[0].start + box[0].stop) / 2
            if part.sum() > 60 and 480 < y < 800 and (ref is None or (~ref[box])[part].mean() > 0.6):
                out.add(i)
        return nd.binary_erosion(~np.isin(lab, list(out)))

    def layer(im, mask):
        o = im.convert("RGBA")
        o.putalpha(Image.fromarray((mask * 255).astype("uint8")).filter(ImageFilter.GaussianBlur(0.8)))
        return o

    def biggest(mask, share, least=0):
        lab, n = nd.label(mask)
        if not n:
            return mask
        size = nd.sum(mask, lab, range(1, n + 1))
        return np.isin(lab, [i + 1 for i, v in enumerate(size) if v > max(least, share * size.max())])

    def skin_of(a):
        r, g, b = a[..., 0], a[..., 1], a[..., 2]
        return (r > 225) & (g > 140) & (g < 222) & (b > 110) & (b < 190) & (r - b > 45) & (r - b < 110) & (g > b + 6)  # not the pink of a dress

    base = load("base_girl")
    base_a = np.asarray(base).astype(int)
    girl = figure(base)

    def garment(name):
        im = load(name)
        a = np.asarray(im).astype(int)
        diff = nd.gaussian_filter(np.abs(a - base_a).max(2).astype(float), 1.2) > 26
        moved = (np.abs(a - base_a).max(2)[330:440, 440:560] > 60).mean()
        if moved > 0.03 and dict((g[0], g[1]) for g in GARMENTS)[name] != "face":
            sys.exit(f"{name}: the face moved, make the picture again")
        m = nd.binary_fill_holes(nd.binary_closing(diff, iterations=4))
        m = biggest(nd.binary_opening(m, iterations=5), 0.04, 500)
        return im, a, nd.binary_dilation(m, iterations=2) & figure(im, girl)

    def legs(a, m):
        """Below the hem of a dress: bare legs that belong under the shoes."""
        skin = skin_of(a) & m
        skin[:825] = False
        lab, n = nd.label(nd.binary_opening(skin, iterations=3))
        under = np.zeros_like(m)
        for i in range(1, n + 1):
            ys, xs = np.where(lab == i)
            if len(xs) < 150:
                continue
            top = {x: ys[xs == x].min() for x in np.unique(xs)}
            xs = sorted(top)
            for x in range(xs[0] - 12, xs[-1] + 13):
                near = min(xs, key=lambda q: abs(q - x))
                under[top[near] - 2:, x] = True
        return under

    def filled(mask):
        """Every row closed from its first to its last point."""
        out = mask.copy()
        for y in range(SIZE):
            xs = np.where(mask[y])[0]
            if len(xs):
                out[y, xs[0]:xs[-1] + 1] = True
        return out

    def closed_cape(a, back, top):
        """The lining goes on behind her, from side to side; the collar with its bow lies on it."""
        clear = back & ~nd.binary_dilation(girl, iterations=9)
        shape = Image.new("1", (SIZE, SIZE))
        ImageDraw.Draw(shape).polygon([(392, 530), (602, 530), (690, 630), (735, 740), (640, 855), (500, 880), (355, 855), (260, 740), (304, 630)], fill=1)
        hidden = np.asarray(shape) & (girl | nd.binary_dilation(girl, iterations=9) | (np.indices(girl.shape)[0] < 640))
        show = clear | top | hidden
        art = np.where(((clear | top) & show)[..., None], a, LINING)
        return art, show

    def closed_wings(a, back):
        """Both wings move to the middle, with the body of a butterfly between them; the nearest colour fills what she hid."""
        clear = back & ~nd.binary_dilation(girl, iterations=9)
        near = nd.distance_transform_edt(~(clear & (a.max(2) > 130)), return_distances=False, return_indices=True)
        full = np.where(clear[..., None], a, a[near[0], near[1]])
        y, x = np.indices(clear.shape)
        mid = SIZE // 2 - 16
        side = np.abs(x - mid)  # the upper and the lower edge of the wings go on to the middle
        show = clear | (filled(clear) & (y > 500 - 0.5 * side) & (y < np.minimum(720 + 0.55 * side, 792)))
        step = 120
        art = np.concatenate([np.roll(full[:, :mid], step, 1), np.roll(full[:, mid:], -step, 1)], 1)
        left, right = np.roll(show[:, :mid], step, 1), np.roll(show[:, mid:], -step, 1)
        left[:, :step] = False
        right[:, -step:] = False
        show = biggest(np.concatenate([left, right], 1), 0.2)
        for grow, colour in ((8, OUTLINE), (0, BUTTERFLY)):
            body = (side / (26 + grow)) ** 2 + ((y - 590) / (170 + grow)) ** 2 < 1
            art[body] = colour
            show = show | body
        return art, show

    def save(name, image):
        folder = CATALOGUE / f"{name}.imageset"
        folder.mkdir(exist_ok=True)
        image.save(folder / f"{name}@2x.png", optimize=True)
        (folder / "Contents.json").write_text(json.dumps(
            {"images": [{"idiom": "universal", "filename": f"{name}@2x.png", "scale": "2x"}],
             "info": {"author": "xcode", "version": 1}}, indent=1) + "\n")

    def cropped(name, image):
        box = image.getbbox()
        save(name, image.crop(box))
        x0, y0, x1, y1 = box
        return f"CGRect(x: {x0}, y: {y0}, width: {x1 - x0}, height: {y1 - y0})"

    lines = [f"    static let girl = {cropped('dress_girl', layer(base, girl))}", "    static let all: [DressGarment] = ["]
    for raw, slot, title in GARMENTS:
        if not (raw_folder / f"{raw}.png").exists():
            print("missing", raw)
            continue
        key, id_ = key_of(raw), f"dress_{key_of(raw)}"
        im, a, m = garment(raw)
        under = back = None
        top = m
        gap = None
        if slot == "body":
            if raw in BARE:
                # Bare arms are thinner than the sleeves of the base girl: what is now white beside a braid
                # gets the shade of hair.
                gap = nd.binary_dilation(nd.binary_opening(m & (a.min(2) > 243), iterations=1), iterations=3) & m & (a.min(2) > 120)
                gap[700:] = False
                im = Image.fromarray(np.where(gap[..., None], HAIR_SHADE, a).astype("uint8"))
            low = legs(a, m)
            top = m & ~low
            if low.any():
                under = m & nd.binary_dilation(low, iterations=5)
        elif slot == "back":
            cream = (a.max(2) > 185) & (a.max(2) - a.min(2) < 60)  # her shirt around the bow and the straps
            top = m & nd.binary_erosion(girl, iterations=2) & ~nd.binary_dilation(cream, iterations=2)
            top = biggest(nd.binary_opening(top, iterations=2), 0.1)
            if key == "wings":  # thin straps do not cut out well: the wings only stand behind her
                top = np.zeros_like(m)
            back = m & ~nd.binary_erosion(girl, iterations=5)
        elif slot == "hat":  # no hair on a cut-out hat
            r, g, b = a[..., 0], a[..., 1], a[..., 2]
            hair = (r > 150) & (r - g > 75) & (g < 130) & (b < 100) & (np.abs(a - base_a).max(2) < 90)
            hair[:200] = False
            top = nd.binary_opening(m & ~nd.binary_dilation(nd.binary_opening(hair, iterations=2), iterations=4), iterations=4)
            top = biggest(top, 0.05)
        if slot in ("hat", "neck", "face"):  # the shadow it throws on her lies outside its line: flood in up to the line
            light = nd.gaussian_filter(a.max(2).astype(float), 0.7) > 125
            lab, _ = nd.label((light & top) | ~top)
            tight = biggest(nd.binary_opening(top & (lab != lab[0, 0]), iterations=5 if slot == "neck" else 3), 0.05)
            if tight.sum() > 0.6 * top.sum():  # a thin line (the wreath) lets the flood in: then keep it as it was
                top = tight
        show = top
        if slot in ("feet", "body"):  # the leg over a shoe or under a hem stays on the girl, not in the tray
            skin = nd.binary_opening(skin_of(a) & m, iterations=2)
            lab, n = nd.label(skin)
            edge = nd.binary_dilation(~m, iterations=5)
            row = np.indices(m.shape)[0]
            ends = m & ((row < 900) if slot == "feet" else (row > 825))
            leg = skin if raw in BARE else np.isin(lab, [i for i in range(1, n + 1) if ((lab == i) & edge & ends).any()])
            # Hair and hands at the edge of a sleeve look the same as on the base picture.
            same = nd.gaussian_filter(np.abs(a - base_a).max(2).astype(float), 1.2) < 26
            r, g, b = base_a[..., 0], base_a[..., 1], base_a[..., 2]
            hers = same & (skin_of(base_a) | ((r > 150) & (r - g > 60) & (g < 150) & (b < 125)) | ((row > 900) & (slot == "body")))
            leg |= nd.binary_opening(hers & m, iterations=1)
            show = nd.binary_opening(m & ~nd.binary_dilation(leg, iterations=3), iterations=5)
            holes, n = nd.label(~show)
            small = nd.sum(~show, holes, range(1, n + 1))
            show |= np.isin(holes, [i + 1 for i, v in enumerate(small) if v < 500])
            if gap is not None:
                show &= ~nd.binary_dilation(gap, iterations=3)
            show = biggest(show, 0.2 if slot == "feet" else 0.05)
        art = a
        if slot == "back":  # what she hides is not in the picture: close it for the tray
            art, show = closed_cape(a, back, top) if key == "cape" else closed_wings(a, back)
        # Where the girl was cut away the garment has no outline: every tray picture gets a thin one all round.
        smooth = nd.gaussian_filter(show.astype(float), 2) > 0.5
        round_ = nd.binary_dilation(smooth, iterations=4)
        inked = np.where((smooth & show)[..., None], art, OUTLINE).astype("uint8")
        thumb = layer(Image.fromarray(inked), round_)
        thumb = thumb.crop(thumb.getbbox())
        thumb.thumbnail((200, 200), Image.LANCZOS)
        save(f"{id_}_thumb", thumb)
        entry = [f'id: "{key}"', f"slot: .{slot}", f'title: "{title}"']
        for part, mask in (("top", top if top.any() else None), ("under", under), ("back", back)):
            entry.append(f"{part}: {cropped(f'{id_}_{part}', layer(im, mask)) if mask is not None else 'nil'}")
        lines.append(f"        DressGarment({', '.join(entry)}),")
        print(key, "ok")
    lines.append("    ]")
    TABLE.write_text("""import Foundation

// Written by tools/dress_up.py: do not edit by hand.

/// One garment of the dress-up game (Öltöztető). The boxes say where its pictures lie on the 1024 x 1024 girl.
struct DressGarment: Identifiable {
    enum Slot: String, CaseIterable { case body, hat, face, neck, back, feet }

    let id: String
    let slot: Slot
    let title: String
    /// `dress_<id>_top` over the girl, `_under` the bare legs under the shoes, `_back` behind the girl.
    let top: CGRect?
    let under: CGRect?
    let back: CGRect?
}

enum DressClothes {
""" + "\n".join(lines) + "\n}\n", encoding="utf-8")


# ---------- backgrounds ----------

INK = "#4A2F3A"
W = 1240  # the middle is the middle of the screen; a lying iPad cuts the top and the bottom, a standing one the sides


def P(d, fill, w=3.5):
    return f'<path d="{d}" fill="{fill}" stroke="{INK}" stroke-width="{w}" stroke-linejoin="round" stroke-linecap="round"/>'


def L(d, c=INK, w=4):
    return f'<path d="{d}" fill="none" stroke="{c}" stroke-width="{w}" stroke-linejoin="round" stroke-linecap="round"/>'


def at(x, y, s, body):
    return f'<g transform="translate({x} {y}) scale({s})">{body}</g>'


def box(x, y, w, h, fill, r=0, line=3.5):
    return (f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{r}" fill="{fill}"'
            + (f' stroke="{INK}" stroke-width="{line}"' if line else "") + "/>")


def cloud(x, y, s, c="#fff"):
    return at(x, y, s, P("M-70 28C-104 28 -108 -14 -72 -16C-70 -52 -22 -62 -4 -36C18 -58 62 -42 58 -10C98 -12 98 28 66 28Z", c, 3.5 / s))


def sun(x, y, s):
    rays = "".join(f"M{50 * math.cos(a):.1f} {50 * math.sin(a):.1f}L{66 * math.cos(a):.1f} {66 * math.sin(a):.1f}"
                   for a in (i * math.pi / 4 for i in range(8)))
    return at(x, y, s, L(rays, "#F2B632", 9) + f'<circle r="36" fill="#FBD562" stroke="{INK}" stroke-width="{3.5 / s}"/>')


def drops(points):
    return "".join(L(f"M{x} {y}l-6 16", "#5F9BD6", 5) for x, y in points)


def flake(x, y, r):
    return L("".join(f"M{x - r * math.cos(a):.1f} {y - r * math.sin(a):.1f}L{x + r * math.cos(a):.1f} {y + r * math.sin(a):.1f}"
                     for a in (0, math.pi / 3, 2 * math.pi / 3)), "#fff", 4)


def window(weather):
    sky = {"sun": "#BFE1F8", "rain": "#B9C7D6", "snow": "#BFD3EC"}[weather]
    body = box(0, 0, 230, 230, sky, 0, 0)
    if weather == "sun":
        body += sun(62, 58, 0.62) + cloud(164, 172, 0.5)
    elif weather == "rain":
        body += cloud(66, 58, 0.52, "#DDE4EC") + cloud(168, 76, 0.52, "#DDE4EC")
        body += drops([(34, 140), (74, 160), (98, 132), (146, 146), (188, 132), (54, 194), (166, 188), (206, 176)])
    else:
        body += P("M-10 190Q110 160 240 186V240H-10Z", "#fff")
        body += "".join(flake(*q) for q in ((36, 40, 9), (88, 78, 7), (150, 46, 9), (196, 92, 7), (52, 144, 7), (156, 140, 8), (200, 34, 6)))
    return (f'<svg x="250" y="330" width="230" height="230" viewBox="0 0 230 230">{body}</svg>'
            + L("M365 330V560M250 445H480", "#FFFDF8", 12) + L("M244 324H486V566H244Z", "#FFFDF8", 14) + L("M236 316H494V574H236Z")
            + P("M222 300C246 396 242 480 208 556H188V300Z", "#F9B9CB") + P("M508 300C484 396 488 480 522 556H542V300Z", "#F9B9CB")
            + P("M172 288H558V306H172Z", "#C98F62"))


def room(weather):
    wall = 740
    s = box(0, 0, W, W, "#FBE6D3", 0, 0) + "".join(box(x, 0, 52, wall, "#F8DBC5", 0, 0) for x in range(24, W, 150))
    s += box(-10, wall, W + 20, 600, "#E3B98F") + box(-10, wall - 18, W + 20, 24, "#FFFDF8")
    s += L(f"M-10 {wall + 110}H1250M200 {wall + 8}V{wall + 108}M560 {wall + 8}V{wall + 108}M920 {wall + 8}V{wall + 108}", "#CFA175", 3)
    s += window(weather)
    # The wardrobe: it goes on past the right edge of a standing iPad.
    s += box(806, 372, 250, 400, "#C98F62", 18) + box(792, 356, 278, 30, "#DBA871", 12)
    s += box(824, 400, 102, 268, "#DBA871", 10) + box(936, 400, 102, 268, "#DBA871", 10) + box(824, 684, 214, 66, "#DBA871", 10)
    s += "".join(f'<circle cx="{x}" cy="{y}" r="7" fill="#FBD562" stroke="{INK}" stroke-width="3"/>' for x, y in ((912, 540), (950, 540), (931, 717)))
    s += at(875, 470, 0.34, P("M0 40C-60 0 -50 -50 -18 -50C-6 -50 0 -40 0 -34C0 -40 6 -50 18 -50C50 -50 60 0 0 40Z", "#F9B9CB", 9))
    s += at(987, 470, 0.34, P("M0 40C-60 0 -50 -50 -18 -50C-6 -50 0 -40 0 -34C0 -40 6 -50 18 -50C50 -50 60 0 0 40Z", "#F9B9CB", 9))
    s += f'<ellipse cx="620" cy="822" rx="330" ry="54" fill="#FFF3DC" stroke="{INK}" stroke-width="3.5"/><ellipse cx="620" cy="822" rx="278" ry="38" fill="#D8C6F2"/>'
    return s


def tree(x, y, s, c, snow):
    body = P("M-26 60C-22 130 -30 200 -52 250H52C30 200 22 130 26 60Z", "#C98F62", 4 / s)
    body += P("M-70 90C-150 110 -190 20 -130 -20C-160 -100 -70 -150 -20 -115C30 -170 130 -130 118 -50C190 -20 160 100 80 92C50 125 -30 125 -70 90Z", c, 4 / s)
    if snow:
        body += P("M-130 -20C-160 -100 -70 -150 -20 -115C30 -170 130 -130 118 -50C90 -30 70 -70 40 -52C10 -30 -20 -70 -50 -46C-80 -26 -100 -40 -130 -20Z", "#fff", 4 / s)
    return at(x, y, s, body)


def outside(weather):
    i = ("sun", "rain", "snow").index(weather)
    pale = ("#fff", "#E3E9EF", "#fff")[i]
    s = box(0, 0, W, W, ("#CFE8FB", "#C4D0DC", "#D3E1F2")[i], 0, 0)
    s += (sun(420, 300, 1.1) if i == 0 else cloud(400, 300, 1.1, pale)) + cloud(620, 200, 1, pale) + cloud(830, 310, 1, pale)
    s += P(f"M-10 660Q300 540 650 650T1250 610V{W + 10}H-10Z", ("#D3EEC6", "#BFDDBB", "#EEF4FA")[i])
    s += P(f"M-10 780Q520 690 1250 770V{W + 10}H-10Z", ("#B4E0AE", "#A3CFA3", "#FFFFFF")[i])
    s += tree(300, 560, 1, ("#9AD493", "#8CC48C", "#B9D6C4")[i], i == 2) + tree(950, 552, 0.95, ("#A8DCA0", "#98CC98", "#C4DDCB")[i], i == 2)
    if i == 0:
        for x, y, c in ((380, 880, "#F9B9CB"), (860, 900, "#FBD562"), (470, 960, "#B99AE6"), (780, 985, "#F9B9CB")):
            s += L(f"M{x} {y}v34", "#6FB07A", 5)
            s += "".join(f'<circle cx="{x + 11 * math.cos(a):.1f}" cy="{y + 11 * math.sin(a):.1f}" r="8" fill="{c}" stroke="{INK}" stroke-width="2.6"/>'
                         for a in (k * 2 * math.pi / 5 - 1.57 for k in range(5)))
            s += f'<circle cx="{x}" cy="{y}" r="6" fill="#FFF3C4" stroke="{INK}" stroke-width="2.6"/>'
    if i == 1:
        for x, y, w in ((400, 905, 120), (850, 930, 105)):
            s += f'<ellipse cx="{x}" cy="{y}" rx="{w}" ry="{w * .17:.0f}" fill="#9CC7EA" stroke="{INK}" stroke-width="3.5"/>'
    if i == 2:  # a snowman
        s += at(880, 850, 1, f'<circle cy="14" r="62" fill="#fff" stroke="{INK}" stroke-width="3.5"/><circle cy="-78" r="44" fill="#fff" stroke="{INK}" stroke-width="3.5"/>'
                + f'<circle cx="-15" cy="-86" r="5" fill="{INK}"/><circle cx="15" cy="-86" r="5" fill="{INK}"/>' + P("M0 -76L30 -68L0 -64Z", "#F9AE62", 3)
                + L("M-14 -56Q0 -46 14 -56") + L("M-34 -44Q0 -24 34 -44", INK, 17) + L("M-34 -44Q0 -24 34 -44", "#EF7C78", 10)
                + "".join(f'<circle cy="{y}" r="5" fill="{INK}"/>' for y in (-6, 16, 38)))
    return s


def icon(weather):
    if weather == "rain":
        return cloud(104, 76, 1, "#DDE4EC").replace('stroke-width="3.5"', 'stroke-width="7"') + "".join(L(f"M{x} {y}l-10 28", INK, 17) + L(f"M{x} {y}l-10 28", "#7DB4E8", 9) for x, y in ((62, 134), (106, 142), (150, 134)))
    return (f'<circle cx="100" cy="134" r="54" fill="#fff" stroke="{INK}" stroke-width="7"/><circle cx="100" cy="58" r="40" fill="#fff" stroke="{INK}" stroke-width="7"/>'
            f'<circle cx="86" cy="50" r="6" fill="{INK}"/><circle cx="114" cy="50" r="6" fill="{INK}"/>' + P("M100 60L128 68L100 74Z", "#F9AE62", 4)
            + L("M70 92Q100 110 130 92", INK, 21) + L("M70 92Q100 110 130 92", "#EF7C78", 11) + "".join(f'<circle cx="100" cy="{y}" r="6" fill="{INK}"/>' for y in (126, 150)))


def scenes(out):
    out = Path(out)
    out.mkdir(parents=True, exist_ok=True)
    names = []
    for weather in ("sun", "rain", "snow"):
        for kind, draw in (("room", room), ("out", outside)):
            name = f"dress_{kind}_{weather}"
            names.append(name)
            (out / f"{name}.svg").write_text(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W} {W}" width="{W}" height="{W}">{draw(weather)}</svg>', encoding="utf-8")
    for weather in ("rain", "snow"):
        (out / f"dress_icon_{weather}.svg").write_text(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 200 200" width="125" height="125">{icon(weather)}</svg>', encoding="utf-8")
    (out / "scenes.js").write_text("""const {chromium}=require('playwright');const d=__dirname+'/';
(async()=>{const b=await chromium.launch();const p=await b.newPage({viewport:{width:%d,height:%d},deviceScaleFactor:1.6});
for(const n of %s){await p.goto('file://'+d+n+'.svg');await p.screenshot({path:d+n+'.png'})}
for(const n of ['dress_icon_rain','dress_icon_snow']){await p.goto('file://'+d+n+'.svg');
await p.screenshot({path:d+n+'.png',omitBackground:true,clip:{x:0,y:0,width:125,height:125}})}await b.close()})()
""" % (W, W, json.dumps(names)))


if __name__ == "__main__":
    if len(sys.argv) != 3 or sys.argv[1] not in ("cut", "scenes"):
        sys.exit(__doc__)
    {"cut": cut, "scenes": scenes}[sys.argv[1]](sys.argv[2])
