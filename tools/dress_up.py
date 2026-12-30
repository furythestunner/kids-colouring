#!/usr/bin/env python3
"""Makes the pictures of the dress-up game (dress_*) and its garment table, Colouring/Model/DressClothes.swift.

  python3 tools/dress_up.py cut <raw folder>       garments and the girl (needs pillow, numpy, scipy)
  python3 tools/dress_up.py looks                  the other girls, from the pictures `cut` made (needs imagequant too)
  python3 tools/dress_up.py scenes <out folder>    four SVG backgrounds (1240 x 1240) and two weather icons; `scenes.js` there
                                                   renders them to PNG (Playwright), then copy them into the asset catalogue

The raw folder holds base_girl.png (1024 x 1024, white background) and one picture per garment: the same picture, edited
by Nano Banana with "add this garment, keep everything else exactly the same". The pose does not move, so what differs
from the base picture is the garment. The raw pictures are not in the repo (project files, dressup/raw/).

Hats, glasses, scarf, socks and shoes have one picture, _top. A garment for the body is a whole girl who wears it
(dress_girl_<id>), and _top is only its hem, over the shoes; the end of trousers (_hem) lies over socks. The cape and the wings lie behind her (_back). The garments for
the body and the back have a tray picture of their own (_tray), from a raw picture of the garment alone (alone_<id>.png).
All are cropped; the table says where they lie on the 1024 x 1024 girl.
Her hair is a layer of its own (HAIRS), from pictures of the base girl with another hairstyle (hair_<id>.png): _front over
her head, _back behind her, and _tie, the ribbons. Hair is grey in the pictures; the app multiplies it with the colour.
So a girl who wears something is drawn from a second raw picture, bald_<id>.png: the same as girl_<id>.png, but with two
buns, so that nothing hangs over her shoulders. The girl with darker skin has pictures of her own: dress_girl_<id>_3, and
dress_<id>_top_3 for shoes that show the foot.
A new garment: one raw picture (three for the body, two for the back), one line in GARMENTS, run `cut` and `looks`, then the skill
picture-gate.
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
    ("girl_dotdress", "body", "Pöttyös ruha"), ("girl_rainbowdress", "body", "Szivárványos ruha"),
    ("girl_dungarees", "body", "Kertésznadrág"), ("girl_pyjamas", "body", "Pizsama"),
    ("girl_jeans", "legs", "Farmernadrág"), ("girl_leggings", "legs", "Leggings"), ("girl_redpants", "legs", "Piros nadrág"),
    ("girl_denimskirt", "legs", "Farmerszoknya"), ("girl_tartanskirt", "legs", "Kockás szoknya"),
    ("girl_tulleskirt", "legs", "Tüllszoknya"), ("girl_starskirt", "legs", "Csillagos szoknya"),
    ("girl_sweater", "shirt", "Pulóver"), ("girl_tshirt", "shirt", "Csíkos póló"), ("girl_hoodie", "shirt", "Kapucnis felső"),
    ("girl_starsweater", "shirt", "Csillagos pulóver"), ("girl_rainbowsweater", "shirt", "Szivárványos pulóver"),
    ("girl_bearsweater", "shirt", "Macis pulóver"), ("girl_snowsweater", "shirt", "Hópelyhes pulóver"),
    ("girl_rain", "body", "Esőkabát"), ("girl_coat", "body", "Télikabát"), ("girl_pinkcoat", "body", "Rózsaszín kabát"),
    ("girl_hat_knit", "hat", "Bojtos sapka"), ("girl_hat_straw", "hat", "Szalmakalap"),
    ("girl_wreath", "hat", "Virágkoszorú"), ("girl_rainhat", "hat", "Esőkalap"), ("girl_bunny", "hat", "Nyuszifül"),
    ("girl_crown", "hat", "Korona"), ("girl_cap", "hat", "Baseballsapka"), ("girl_cowboy", "hat", "Cowboykalap"),
    ("girl_catears", "hat", "Cicafül"), ("girl_hairband", "band", "Hajpánt"),
    ("girl_sunglasses", "face", "Napszemüveg"), ("girl_roundglasses", "face", "Kerek szemüveg"),
    ("girl_starglasses", "face", "Csillagos szemüveg"), ("girl_cateyeglasses", "face", "Lila szemüveg"),
    ("girl_scarf", "neck", "Sál"),
    ("girl_beads", "jewel", "Gyöngysor"), ("girl_pendant", "jewel", "Szíves nyaklánc"), ("girl_starneck", "jewel", "Csillagos nyaklánc"),
    ("girl_bracelet", "wrist", "Karkötő"), ("girl_bangles", "wrist", "Arany karkötők"),
    ("girl_cape", "back", "Köpeny"), ("girl_bluecape", "back", "Csillagos köpeny"), ("girl_wings", "back", "Pillangószárny"),
    ("girl_fairywings", "back", "Tündérszárny"), ("girl_backpack", "back", "Hátizsák"),
    ("girl_stripesocks", "socks", "Szivárványos zokni"), ("girl_starsocks", "socks", "Csillagos zokni"),
    ("girl_heartsocks", "socks", "Szíves zokni"), ("girl_frogsocks", "socks", "Békás zokni"),
    ("girl_boots", "feet", "Bundás csizma"), ("girl_wellies", "feet", "Gumicsizma"),
    ("girl_sneakers", "feet", "Tornacipő"), ("girl_ballet", "feet", "Balettcipő"), ("girl_sandals", "feet", "Szandál"),
    ("girl_maryjanes", "feet", "Piros cipő"), ("girl_skates", "feet", "Görkorcsolya"),
    ("girl_bunnyslippers", "feet", "Nyuszis papucs"), ("girl_partyshoes", "feet", "Csillogó cipő"),
    ("girl_handbag", "bag", "Szíves táska"), ("girl_basket", "bag", "Kosár"), ("girl_starbag", "bag", "Csillagos táska"),
    ("girl_suitcase", "bag", "Bőrönd"),
    ("girl_balloon", "held", "Lufi"), ("girl_wand", "held", "Varázspálca"), ("girl_teddy", "held", "Maci"),
    ("girl_bouquet", "held", "Virágcsokor"),
]
BARE = {"girl_tutu"}  # leaves her arms and legs bare
OPEN = {"girl_rainhat": 7, "girl_sunglasses": 5}  # points of her fringe and eyelashes that touch the edge
STRIPED = {"girl_dungarees", "girl_tshirt"}  # white stripes look like the white shirt of the base girl
WHITE = STRIPED | {"girl_leggings"}  # white parts that are no windows
SNOW = {"girl_snowsweater"}  # white snowflakes, which are no windows in the picture for the tray
FINE = ("band", "jewel", "wrist")  # thin things with a line of their own
CLEAR = {"girl_roundglasses", "girl_cateyeglasses"}  # glasses to see through: only the frame, thin too
TROUSERS = {"girl_dungarees", "girl_pyjamas"}  # boots go over them; a skirt or a coat goes over the boots
SKIRTS = {"girl_denimskirt", "girl_tartanskirt", "girl_tulleskirt", "girl_starskirt"}  # in the slot of the trousers, with a hem over the shoes
FOOT = {"girl_ballet", "girl_sandals"}  # shoes that show the bare foot
WORN = ("body", "legs", "shirt")  # the whole girl who wears it is a picture
BALD = {"girl_scarf", "girl_cape", "girl_bluecape", "girl_backpack", "girl_bouquet"}  # her braids hid a part of them
COATS = {"girl_rain", "girl_coat", "girl_pinkcoat"}  # go over a dress or trousers: a slot of their own in the app
TONGUE = {"girl_sneakers", "girl_skates", "girl_bunnyslippers"}  # shoes with a tongue or ears above the opening
SIZE = 1024
HEM = 800  # above this line a skirt or a coat never meets the shoes
WAIST = 690  # above this line a top never meets the trousers
# Half flowers of the green dress: columns, rows, and a point on the line between light and shade (slope 0.45).
EDGE_FLOWERS = {
    "girl_dress_winter": (((315, 360), (636, 682)), (700, 830), (643, 743)),
    "alone_dresswinter": (((215, 280), (745, 800)), (625, 710), (753, 657)),
}
WREATH_HAIR = ((341, 218), (357, 247), (361, 255), (413, 229), (539, 218), (636, 245))  # her hair between the flowers
OUTLINE = (44, 27, 46)  # the line colour of the Nano Banana girl
HAIR, SKIN = (224, 112, 88), (254, 214, 184)  # her colours on the raw pictures
DARK = (205, 148, 112)  # the skin of girl number 3
# Hairstyles: raw picture (the braids from the garment that hides least of them; None: no more than the short hair of the base girl), name for VoiceOver.
HAIRS = [("braids", "girl_tutu", "Copfok"), ("bob", "hair_bob", "Félhosszú haj"), ("loose", "hair_loose", "Hosszú haj"),
         ("curly", "hair_curly", "Göndör haj"), ("buns", "hair_buns", "Kontyok"), ("pigtails", "hair_pigtails", "Két lófarok"),
         ("short", None, "Rövid haj")]
# Hair colours: name for VoiceOver.
TINTS = [("red", HAIR, "Vörös haj"), ("brown", (134, 84, 58), "Barna haj"), ("blonde", (246, 203, 108), "Szőke haj"),
         ("black", (78, 58, 66), "Fekete haj"), ("pink", (244, 132, 184), "Rózsaszín haj"), ("purple", (160, 116, 214), "Lila haj"),
         ("blue", (92, 160, 226), "Kék haj")]
EARS = 365  # above this line her hair lies on her head, below it behind her
GREY = 238  # her hair colour in the grey pictures; the shine is lighter


def key_of(raw):
    return raw.removeprefix("girl_").replace("_", "")


# ---------- garments ----------

def cut(raw_folder):
    import numpy as np
    from PIL import Image, ImageFilter
    from scipy import ndimage as nd

    raw_folder = Path(raw_folder)

    def load(name):
        return Image.open(raw_folder / f"{name}.png").convert("RGB").resize((SIZE, SIZE), Image.LANCZOS)

    def figure(im, ref=None, everywhere=False, top=480):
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
            if part.sum() > 60 and (everywhere or top < y < 800) and (ref is None or (~ref[box])[part].mean() > 0.6):
                out.add(i)
        return nd.binary_erosion(~np.isin(lab, list(out)))

    def layer(im, mask):
        o = im.convert("RGBA")
        o.putalpha(Image.fromarray((mask * 255).astype("uint8")).filter(ImageFilter.GaussianBlur(0.8)))
        return o

    def bald(raw):
        """She wears it (None: only her underwear), with short hair: the buns come off, nothing hangs on her shoulders."""
        im = np.asarray(repaired(raw, load(raw.replace("girl_", "bald_"))) if raw else load("hair_buns")).copy()
        im[:430] = np.asarray(base)[:430]
        return Image.fromarray(im)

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
    braids_a = np.asarray(base).astype(int)
    girl = braids_girl = figure(base)

    def repaired(name, im):
        """Two mistakes of the raw pictures: her hair between the flowers of the wreath becomes a leaf, and the half
        flowers at the edge of the green dress, which look like patches on her hands, get the colour of the skirt."""
        a = np.asarray(im).copy()
        r, g, b = (a[..., i].astype(int) for i in range(3))
        row, col = np.indices(r.shape)
        if name == "girl_wreath":
            for x, y in WREATH_HAIR:
                near = (row - y) ** 2 + (col - x) ** 2 < 170
                a[near & (r > 95) & (r - g > 28) & (b < 155) & (b < g + 25)] = (143, 184, 125)
        elif name == "alone_redpants":  # as dark as the trousers she wears
            worn_, cloth = np.asarray(load("girl_redpants")).astype(int), (r - g > 60)
            legs = worn_[760:900, 390:600]
            legs = np.median(legs[legs[..., 0] - legs[..., 1] > 60], axis=0)
            a[cloth] = np.clip(a[cloth] * (legs / np.median(a[cloth], axis=0)), 0, 255)
        elif name in EDGE_FLOWERS:
            columns, (y0, y1), (sx, sy) = EDGE_FLOWERS[name]
            lab, _ = nd.label((r > g - 12) & (a.max(2) > 150))
            for (x0, x1), light in zip(columns, (col > 0, col < sx + (row - sy) * 0.45)):  # the shade is on the right
                spots = np.zeros(r.shape, bool)
                for i, box in enumerate(nd.find_objects(lab), 1):
                    if box[0].start > y0 and box[0].stop < y1 and box[1].start >= x0 and box[1].stop <= x1:
                        spots[box] |= lab[box] == i
                spots = nd.binary_dilation(spots, iterations=4) & (a.max(2) > 105)
                ring = nd.binary_dilation(spots, iterations=10) & ~nd.binary_dilation(spots, iterations=2) & (g > r + 20) & (g > 130)
                for part in (light, ~light):
                    if (spots & part).any():
                        a[spots & part] = np.median(a[ring & part], axis=0)
        return Image.fromarray(a)

    def garment(name, slot):
        """The mask of what differs from the base picture, without the rim of hair, skin, sock and shadow around it."""
        base_a, girl = (bare_a, bare_girl) if name in BALD else (braids_a, braids_girl)
        im = bald(name) if name in BALD else repaired(name, load(name))
        a = np.asarray(im).astype(int)
        raw = np.abs(a - base_a).max(2)
        if (raw[330:440, 440:560] > 60).mean() > 0.03 and slot != "face":
            sys.exit(f"{name}: the face moved, make the picture again")
        diff = nd.gaussian_filter(raw.astype(float), 1.2)
        m = nd.binary_fill_holes(nd.binary_closing(diff > 26, iterations=14 if name in STRIPED else 4))
        m = nd.binary_dilation(biggest(nd.binary_opening(m, iterations=5), 0.04, 500), iterations=2) & figure(im, girl)
        if slot == "back":
            return a, m
        if slot == "socks":  # her feet, up to the line over the cuff
            row, col = np.indices(m.shape)
            m, dark = figure(im, girl) & (row > 874), a.max(2) < 110
            for side in (col < 496, col >= 496):
                span = np.flatnonzero((m & side)[880])
                inner = np.arange(span[0] + 14, span[-1] - 13)
                edge = np.round(np.polyval(np.polyfit(inner, 876 + dark[876:, inner].argmax(0), 2), np.clip(col, inner[0] - 4, inner[-1] + 4)))
                m &= ~side | (row >= edge)
                a[side & (row >= edge - 2) & (row < edge + 5)] = OUTLINE  # an even line over the cuff
            return a, biggest(m, 0.2)
        if slot in ("held", "bag"):  # beside her, with a line all around; her hand stays on top of it
            m = nd.binary_closing((raw > 24) & figure(im, girl), iterations=2) & ~nd.binary_erosion(girl, iterations=2)
            spots, _ = nd.label(nd.binary_opening(skin_of(a) & m))  # her fingers, which moved a little
            close = nd.binary_dilation(girl, iterations=14)
            for i, box in enumerate(nd.find_objects(spots), 1):
                part = spots[box] == i
                if part.sum() < 700 and close[box][part].all():
                    m &= ~nd.binary_dilation(spots == i, iterations=2)
            holes, _ = nd.label(~m)
            for i, box in enumerate(nd.find_objects(holes), 1):  # small white parts of the thing itself
                part = holes[box] == i
                if part.sum() < 400 and a[box][part].min(1).mean() < 246:
                    m[box] |= part
            if name in ("girl_bouquet", "girl_basket"):  # background between the stems and beside her hand
                gap = (a.min(2) > 232) & (np.indices(m.shape)[0] < (768 if name == "girl_basket" else SIZE))
                m &= ~nd.binary_dilation(gap)
            m |= nd.binary_dilation(m, iterations=3) & figure(im, girl) & ~nd.binary_erosion(girl, iterations=4) & (a.max(2) < 130)
            return a, biggest(m, 0.03, 200)
        if slot in FINE or name in CLEAR:
            # Its colours, without the shadow it throws; then its line around them, drawn again where it lay on a line of hers.
            bright = a.max(2) - a.min(2)
            m = (raw > 40) & (bright > 55) & (a.max(2) > 130)
            if slot == "band":  # pink, not her hair, whose shine moved
                m = (a[..., 2] > a[..., 1] - 4) & (a[..., 0] - a[..., 1] > 40) & (a[..., 0] > 185) & (raw > 25)
            row, col = np.indices(m.shape)
            if name in CLEAR:  # blue or purple, not her nose
                m = (raw > 25) & (a[..., 2] - a[..., 1] > 24) & (a[..., 2] > a[..., 0] - 5) & (a[..., 2] > 110)
            if name == "girl_bangles":  # gold, with the light on it, not her skin
                m = (a[..., 0] - a[..., 2] > 88) & (a[..., 0] - a[..., 1] < 75) & (raw > 18)
                m |= (raw > 14) & (a[..., 1] > 224) & (a[..., 0] - a[..., 2] > 18) & nd.binary_dilation(m, iterations=7)
                m = nd.binary_closing(m, iterations=3) & (a.max(2) > 150)
            if name == "girl_beads":  # the two half beads behind her neck
                m &= ~((row < 527) & (abs(col - 497) < 60) & (a[..., 2] > 130))
            m = biggest(m if name in CLEAR else nd.binary_opening(m), 0, 12)
            pale = nd.binary_closing(m, iterations=4) & (a.max(2) > 175) & ~m  # the light on a bead
            m |= nd.binary_opening(pale)
            holes, _ = nd.label(~m)
            for i, box in enumerate(nd.find_objects(holes), 1):
                if (holes[box] == i).sum() < 200:
                    m[box] |= holes[box] == i
            core = m
            if name == "girl_starneck":  # the silver chain has no colour of its own
                chain = biggest(nd.binary_closing((raw > 48) & (a.min(2) < 228) & (row < 612) & (row > 512) & (abs(col - 497) < 62), iterations=2), 0.05, 40)
            ball = np.hypot(*np.ogrid[-5:6, -5:6]) <= {"girl_pendant": 3.4, "girl_bracelet": 3.2, "girl_bangles": 3.2}.get(name, 4.6)
            m = nd.binary_dilation(core, ball)
            if name == "girl_starneck":
                return a, m | chain
            line = (74, 45, 20) if name == "girl_pendant" else OUTLINE
            a = np.where((m & ~nd.binary_dilation(core) & ((a.max(2) > 95) | (raw < 40)))[..., None], line, a)
            return a, m
        row, col = np.indices(m.shape)
        r, g, b = base_a[..., 0], base_a[..., 1], base_a[..., 2]
        hair = (r > 140) & (r - g > 60) & (g < 170) & (b < 140)
        rim = m & (diff < 16) & (hair | skin_of(base_a) | ((row > 880) & (r > 120)))  # as on the base picture
        r, g, b = a[..., 0], a[..., 1], a[..., 2]
        rim |= m & hair & (r > 140) & (r - g > 60) & (g < 130) & (b < 110) & (slot != "feet")  # hair in the shade
        if slot == "shirt":  # its shadow on her shorts
            rim |= m & (row > 730) & (r >= g) & (g > 150) & (r - b > 12) & (r - g < 40)
        skin = nd.binary_opening(skin_of(a) & m, iterations=2)
        if slot in WORN and name not in WHITE:
            rim |= m & (a.min(2) > 246)  # the gap between arm and waist
        if name in BARE:
            rim |= skin | (m & (r > 150) & (r - b > 22))
        elif slot in WORN:  # below the hem and in the neck
            rim |= skin & ((row > 825) | ((row < 600) & (abs(col - 496) < 60)))
        elif name == "girl_bunnyslippers":  # her sock shows in them
            foot = nd.binary_closing(m & (g > b + 3) & (r > 130), iterations=2)
            rim |= nd.binary_dilation(nd.binary_opening(foot, iterations=2), iterations=3) & m & (b <= g + 3)
        elif slot == "feet" and name not in FOOT:
            rim |= skin & (row < 900)
        # From the outside in, up to the line of the garment.
        lab, _ = nd.label(nd.binary_dilation(rim, iterations=2) | ~m)
        cut = m & (lab != lab[0, 0])
        if slot in ("hat", "neck", "face"):  # the shadow it throws on her
            light = nd.gaussian_filter(a.max(2).astype(float), 0.7) > 125
            lab, _ = nd.label((light & cut) | ~cut)
            tight = biggest(nd.binary_opening(cut & (lab != lab[0, 0]), iterations=7 if slot == "neck" else 3), 0.05)
            if tight.sum() > 0.6 * cut.sum():  # a thin line (the wreath) lets the flood in: then keep it as it was
                cut = tight
        cut = biggest(nd.binary_opening(cut, iterations=OPEN.get(name, {"body": 7, "shirt": 7, "legs": 7, "neck": 5, "feet": 5}.get(slot, 2))), 0.2 if slot == "feet" else 0.05)
        if name == "girl_tshirt":  # white stripes on the white shirt at its sides
            cut |= nd.binary_closing(np.pad(cut, 25), np.ones((45, 1)))[25:-25, 25:-25] & girl
        if slot == "feet" and name not in TONGUE:  # a level opening
            lab, n = nd.label(cut)
            for k, part in enumerate(nd.find_objects(lab), 1):
                width = (lab[part] == k).sum(1)
                top = np.argmax(width > 0.8 * np.median(width[:40]))
                cut[: part[0].start + top, part[1]] = False
        return a, cut

    def outlined(a, mask):
        """The picture with an even line along its edge, also where the girl was cut away."""
        smooth = nd.gaussian_filter(mask.astype(float), 3.5 if mask.sum() > 30000 else 2) > 0.5
        near = nd.distance_transform_edt(~mask, return_distances=False, return_indices=True)
        art = np.where(mask[..., None], a, a[near[0], near[1]])
        line = smooth & ~nd.binary_erosion(smooth, iterations=5)
        return layer(Image.fromarray(np.where(line[..., None], OUTLINE, art).astype("uint8")), smooth)

    def bead_ring():
        from PIL import ImageDraw
        k, colours = 4, ("#EF4E57", "#4C9FEA", "#FBE04F", "#F973B0", "#F2623C", "#9FDB6C", "#A866E8", "#5ADCEB", "#F6A040")
        ring = Image.new("RGBA", (200 * k, 170 * k))
        pen = ImageDraw.Draw(ring)

        def dot(x, y, radius, fill):
            pen.ellipse([(x - radius) * k, (y - radius) * k, (x + radius) * k, (y + radius) * k], fill=fill)

        spots = [(100 + 72 * math.cos(w), 85 + 56 * math.sin(w)) for w in (2 * math.pi * i / 12 for i in range(12))]
        for i, (x, y) in sorted(enumerate(spots), key=lambda s: s[1][1]):  # the front beads last
            dot(x, y, 23, OUTLINE)
            dot(x, y, 18.5, colours[i % 9])
            dot(x - 6, y - 7, 4.5, "#FFFFFFD0")
        return ring.resize((200, 170), Image.LANCZOS)

    def bangle():
        from PIL import ImageDraw
        k = 4
        ring = Image.new("RGBA", (200 * k, 190 * k))
        pen = ImageDraw.Draw(ring)
        for y in (62, 0):  # two gold rings, the upper one last
            for grow, colour in ((0, OUTLINE), (5, (251, 211, 92)), (17, (224, 168, 60)), (22, OUTLINE), (27, (0, 0, 0, 0))):
                pen.ellipse([(6 + grow) * k, (y + 6 + grow) * k, (194 - grow) * k, (y + 122 - grow) * k], fill=colour)
            pen.arc([(6 + 11) * k, (y + 6 + 11) * k, (194 - 11) * k, (y + 122 - 11) * k], 105, 150, fill=(255, 245, 205), width=5 * k)
        return ring.resize((200, 190), Image.LANCZOS)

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

    def hair_of(im):
        """Her hair with its line, and the ribbons in it."""
        a = np.asarray(im).astype(int)
        r, g, b = a[..., 0], a[..., 1], a[..., 2]
        row, col = np.indices(r.shape)
        face = (row > 330) & np.where(row < 430, abs(col - 496) < 142, figure(bare))
        # What the dark lines close in is hair or not as a whole: so the shade of the fringe on her skin stays out.
        lab, _ = nd.label((a.max(2) > 118) & figure(im))
        red = np.zeros(r.shape, bool)
        for i, box in enumerate(nd.find_objects(lab), 1):
            part = lab[box] == i
            if part.sum() < 25 or box[0].start > 690:
                continue
            red_, green, blue = np.median(a[box][part], axis=0)
            if red_ - green > 62 and green < 160 and green > blue + 5 and not face[box][part].mean() > 0.5:
                red[box] |= part
        tie = (b > r + 40) & (b > 130) & (row < 300)  # blue
        tie |= (r > 215) & (r - g > 70) & (abs(g - b) < 28) & (g > 125) & (row > 570) & (row < 640) & nd.binary_dilation(red, iterations=16)  # pink
        tie = biggest(nd.binary_opening(tie), 0.3, 60)
        dark = a.max(2) < 150
        m = red | tie
        m |= nd.binary_dilation(m, iterations=22) & dark & (np.abs(a - np.asarray(bare).astype(int)).max(2) > 40) & figure(im)
        m = biggest(m, 0, 100)
        m |= nd.binary_dilation(m, iterations=7) & dark & figure(im)
        holes, _ = nd.label(~m)
        for i, box in enumerate(nd.find_objects(holes), 1):
            if (holes[box] == i).sum() < 160:
                m[box] |= holes[box] == i
        return a, m, nd.binary_dilation(tie, iterations=2)

    def grey(a, mask):
        """Hair without its colour: the app multiplies it with one."""
        ink, way = np.array(OUTLINE, float), np.array(HAIR, float) - OUTLINE
        share = np.clip(((a - ink) @ way) / (way @ way), 0, 1.35)[..., None]
        low = np.array([58, 44, 56], float)
        return layer(Image.fromarray(np.clip(low + share * (GREY - low), 0, 255).astype("uint8")), mask)

    def turned_up(im, mask):
        """The ends of the trousers she wears, down to the line over her feet."""
        a = np.asarray(im).astype(int)
        row, col = np.indices(mask.shape)
        areas, _ = nd.label((a.max(2) > 118) & (a[..., 0] - a[..., 2] < 90) & (a[..., 0] >= a[..., 2]) & mask & (row > 900))
        for side, x in ((col < 496, 415), (col >= 496, 577)):
            foot = areas == areas[958, x]
            under = np.flatnonzero(foot.any(0))
            top = foot.argmax(0)[under]
            ankle = top < top.min() + 9
            line = np.polyval(np.polyfit(under[ankle], top[ankle], 2), col)
            mask = mask & (~side | (row < line - 3))
        # Without the stubs of the line around her feet.
        return layer(im, nd.binary_opening(mask & (row > 840), iterations=6) & (row >= 870))

    bare = bald(None)
    bare_a, bare_girl = np.asarray(bare).astype(int), figure(bare)
    hairs, ties, hems = [], [], []
    cap = hair_of(bare)[1]
    for id_, raw, title in HAIRS:
        a, m, tie = hair_of(load(raw) if raw else bare)
        row = np.indices(m.shape)[0]
        front, back = grey(a, m & ((row < EARS) | cap)), None
        if raw and raw != "hair_buns" and raw != "hair_pigtails":
            # Without the line of her shoulders; under her body it goes on, for a garment with narrower shoulders.
            body = figure(bald("girl_tutu") if id_ == "braids" else bare) & (row > 505)
            low = biggest(nd.binary_opening(m & (row > 300) & ~nd.binary_dilation(body, iterations=5 if id_ in ("braids", "loose") else 1)), 0, 80)
            more = nd.binary_dilation(low, iterations=50 if id_ == "loose" else 8) & ((nd.binary_erosion(figure(bare), iterations=5) & (id_ == "loose")) | (m & (id_ == "braids"))) & (row > 380) & ~low
            if id_ == "loose":  # no window between her hair and her shoulders or arms
                near_both = nd.binary_dilation(figure(bare) & (row > 480), iterations=16) & nd.binary_dilation(low, iterations=12)
                gap = nd.binary_closing(low | figure(bare), iterations=9) & near_both & ~figure(bare) & ~low & (row > 480)
                more |= gap | (nd.binary_dilation(gap, iterations=9) & figure(bare) & (row > 380))
            more |= low & (a.min(2) > 150)  # white specks between the lines
            inside = nd.binary_erosion(low, iterations=2) & (a.max(2) > 130)
            near = nd.distance_transform_edt(~inside, return_distances=False, return_indices=True)
            a[more] = a[near[0], near[1]][more]
            back = grey(a, low | more)
        name = f"dress_hair{id_}"
        boxes = [cropped(f"{name}_front", front), cropped(f"{name}_back", back) if back else "nil"]
        if tie.any():
            ties.append(f'"hair{id_}": {cropped(f"{name}_tie", layer(Image.fromarray(a.astype("uint8")), tie))}')
        hairs.append(f'        DressGarment(id: "hair{id_}", slot: .hair, title: "{title}", top: {boxes[0]}, back: {boxes[1]}, girl: nil),')
        print("hair", id_, "ok")

    lines = [f"    static let girl = {cropped('dress_girl', layer(bare, figure(bare)))}",
             "    /// The ribbons of a hairstyle, `dress_<id>_tie`.", f"    static let ties: [String: CGRect] = [{', '.join(ties)}]",
             "    /// The turned-up ends of trousers, `dress_<id>_hem`: they lie over socks.", "    static let hems: [String: CGRect] = [HEMS]",
             "    static let all: [DressGarment] = ["]
    for raw, slot, title in GARMENTS:
        if not (raw_folder / f"{raw}.png").exists():
            print("missing", raw)
            continue
        key, id_ = key_of(raw), f"dress_{key_of(raw)}"
        a, m = garment(raw, slot)
        back = girl_box = None
        girl = bare_girl if raw in BALD else braids_girl
        top = m
        if slot in WORN:
            im = bald(raw)
            seen = figure(im, girl if raw in WHITE else None, top=630)  # white stripes and sleeves are no windows
            girl_box = cropped(f"dress_girl_{key}", layer(im, seen))
            if (slot == "legs" and raw not in SKIRTS) or raw in TROUSERS:
                hems.append(f'"{key}": {cropped(f"{id_}_hem", turned_up(im, seen))}')
        if slot == "back":
            cream = (a.max(2) > 185) & (a.max(2) - a.min(2) < 60)  # her shirt around the bow
            top = m & nd.binary_erosion(girl, iterations=2) & ~nd.binary_dilation(cream, iterations=2)
            if raw == "girl_backpack":  # with the grey buckles
                top = nd.binary_closing(m & nd.binary_erosion(girl, iterations=2) & ((a[..., 0] - a[..., 2] > 60) | (a.max(2) < 215)), iterations=2)
            top = biggest(nd.binary_opening(top, iterations=2), 0.1)
            if raw == "girl_bluecape":  # with its stars
                top = nd.binary_fill_holes(nd.binary_closing(top, iterations=5))
            back = m & ~nd.binary_erosion(girl, iterations=5)
            back = layer(Image.fromarray(a.astype("uint8")), back)
        if slot in WORN + ("back", "held", "bag"):
            alone = f"alone_{key}"
            if (raw_folder / f"{alone}.png").exists():  # the same garment without her, for the tray
                im = repaired(alone, load(alone))
                whole = layer(im, figure(im, np.ones_like(girl) if raw in WHITE | SNOW else None, everywhere=slot in ("back", "held", "bag")))
                small = whole.crop(whole.getbbox())
                save(f"{id_}_tray", small.resize((small.width // 2, small.height // 2), Image.LANCZOS))
                if key.endswith("wings"):  # drawn where she wears them, so they serve behind her too
                    back = whole
            else:
                print("missing", alone)
        if slot == "body" or raw in SKIRTS:  # only the hem lies over her shoes, the rest is on the picture of the girl who wears it
            y, x = np.ogrid[-12:13, -12:13]
            top = nd.binary_opening(m, x * x + y * y <= 150)  # no stubs of her legs under the hem
        if key.endswith("wings") or raw in TROUSERS or (slot == "legs" and raw not in SKIRTS):
            front = None
        elif raw in BARE or raw in CLEAR or slot in FINE + ("held", "bag", "socks"):  # its own line, lilac for the tutu
            front = layer(Image.fromarray(a.astype("uint8")), top)
        else:
            front = outlined(a, top)
        if slot in WORN and front:
            front.paste((0, 0, 0, 0), (0, 0, SIZE, WAIST if slot == "shirt" else HEM))
        if slot == "wrist":  # both hands are too far apart for a small picture
            save(f"{id_}_tray", bead_ring() if key == "bracelet" else bangle())
        pictures = {"top": front, "back": back}
        entry = [f'id: "{key}"', f"slot: .{'coat' if raw in COATS else slot}", f'title: "{title}"']
        for part, picture in pictures.items():
            entry.append(f"{part}: {cropped(f'{id_}_{part}', picture) if picture else 'nil'}")
        entry.append(f"girl: {girl_box or 'nil'}")
        lines.append(f"        DressGarment({', '.join(entry)}),")
        print(key, "ok")
    lines += hairs + [f'        DressGarment(id: "tint{id_}", slot: .tint, title: "{title}", top: nil, back: nil, girl: nil),' for id_, _, title in TINTS] + ["    ]"]
    paint = ", ".join(f'"tint{id_}": 0x{sum(min(255, round(v * 255 / GREY)) << s for v, s in zip(colour, (16, 8, 0))):06X}' for id_, colour, _ in TINTS)
    lines += ["    /// What the grey hair is multiplied with.", f"    static let tints: [String: UInt32] = [{paint}]"]
    TABLE.write_text("""import Foundation

// Written by tools/dress_up.py: do not edit by hand.

/// One garment of the dress-up game (Öltöztető). The boxes say where its pictures lie on the 1024 x 1024 girl.
struct DressGarment: Identifiable {
    enum Slot: String, CaseIterable { case body, coat, legs, shirt, hat, band, face, neck, jewel, wrist, back, feet, socks, held, bag, hair, tint }

    let id: String
    let slot: Slot
    let title: String
    /// `dress_<id>_top` over the girl and her shoes (of a skirt or a coat only the hem, of trousers nothing), `_back`
    /// behind her. The tray shows `_top`; for a garment for the body, a coat or the back it shows `_tray`.
    let top: CGRect?
    let back: CGRect?
    /// A hairstyle: `dress_<id>_front` over her head (top) and `_back` behind her.
    /// `dress_girl_<id>` in place of the girl: she already wears it. Then the shoes, then `top`.
    let girl: CGRect?
}

enum DressClothes {
""" + "\n".join(lines).replace("HEMS", ", ".join(hems)) + "\n}\n", encoding="utf-8")


# ---------- the other girls ----------

def looks():
    import re

    import imagequant
    import numpy as np
    from PIL import Image
    from scipy import ndimage as nd

    LOOKS = [(3, None, DARK)]
    ink = np.array(OUTLINE, float)

    def along(p, colour):
        """How far each point is on the way from the line colour to this colour, and how far beside that way."""
        way = np.array(colour) - ink
        share = ((p - ink) @ way) / (way @ way)
        return share, np.linalg.norm(p - ink - share[..., None] * way, axis=-1)

    def recoloured(name, x0, y0, hair, skin):
        a = np.asarray(Image.open(CATALOGUE / f"{name}.imageset" / f"{name}@2x.png").convert("RGBA")).astype(float)
        p, seen = a[..., :3].copy(), a[..., 3] > 60
        r, g, b = p[..., 0], p[..., 1], p[..., 2]
        row, col = np.indices(seen.shape)
        row, col = row + y0, col + x0
        areas, _ = nd.label((p.max(2) > 118) & seen)  # what the dark lines close in
        masks = {}
        for key, colour in (("hair", HAIR), ("skin", SKIN)):
            share, off = along(p, colour)
            core = (off < (26 if key == "hair" else 16)) & (share > 0.6)
            if key == "skin":
                core |= (off < 60) & (r > 235) & (r - g > 30) & (g > 140) & (r - b > 45) & (g > b + 5) & (abs(col - 496) < 70) & (row > 490) & (row < 600)  # neck
                core |= (off < 45) & (r > 235) & (r - g > 50) & (g > 120) & (row > 380) & (row < 470)  # cheeks
            mask = np.zeros(seen.shape, bool)
            for i, box in enumerate(nd.find_objects(areas), 1):
                part = areas[box] == i
                if part.sum() < 12:
                    continue
                y, x = row[box][part].mean(), col[box][part].mean()
                mouth = abs(x - 496) < 60 and 400 < y < 500
                if not mouth and core[box][part].mean() > 0.45 and (key == "skin" or y < 700):
                    mask[box] |= part
            masks[key] = mask
        if name == "dress_girl_tutu":  # no line between her legs and the thin skirt
            masks["skin"] |= (row > 822) & (row < 899) & (abs(col - 496) < 120) & (r > 225) & (r - b > 32) & (g > b)
        elif not name.startswith("dress_girl"):  # the small parts of the foot between the straps
            for i in range(1, areas.max() + 1):
                part = areas == i
                red, green, blue = np.median(p[part], axis=0)
                if red > 205 and blue + 4 < green < blue + 45 and red > blue + 18:
                    masks["skin"] |= part
        white = (p.max(2) - p.min(2) < 26) & (p.max(2) > 200)  # of her eyes
        masks["skin"] &= ~nd.binary_dilation(nd.binary_opening(white, iterations=2), iterations=3) | (r - b > 50)
        away = {key: nd.distance_transform_edt(~m) if m.any() else np.full(seen.shape, 99.0) for key, m in masks.items()}
        for key, other, old, new in (("hair", "skin", HAIR, hair), ("skin", "hair", SKIN, skin)):
            if new is None:
                continue
            new, mask = np.array(new, float), masks[key]
            share, off = along(p, old)
            soft = ~mask & (away[key] < 4) & (away[key] <= away[other]) & (off < 40) & (share > 0)  # the edge of the line
            painted = new * p / old
            if key == "hair":  # the shine is a little lighter, not another colour
                shine = (p - old).mean(-1)[..., None]
                painted = np.where(shine > 12, new + np.clip(shine, 0, 70) * 0.55, new * np.minimum(p / old, 1.02))
            a[..., :3][mask] = painted[mask]
            a[..., :3][soft] = (ink + share[..., None] * (new - ink))[soft]
        return Image.fromarray(np.clip(a, 0, 255).astype("uint8"))

    table = TABLE.read_text(encoding="utf-8")
    places = {"dress_girl": re.search(r"girl = CGRect\(x: (\d+), y: (\d+)", table).groups()}
    for id_, x, y in re.findall(r'id: "(\w+)".*girl: CGRect\(x: (\d+), y: (\d+)', table):
        places[f"dress_girl_{id_}"] = (x, y)
    for raw in sorted(FOOT):
        id_ = key_of(raw)
        places[f"dress_{id_}_top"] = re.search(rf'id: "{id_}".*?top: CGRect\(x: (\d+), y: (\d+)', table).groups()
    for name, (x, y) in places.items():
        for i, hair, skin in LOOKS:
            image = recoloured(name, int(x), int(y), hair, skin)
            new = f"{name}_{i}"
            folder = CATALOGUE / f"{new}.imageset"
            folder.mkdir(exist_ok=True)
            imagequant.quantize_pil_image(image, dithering_level=0.5, max_colors=256).save(folder / f"{new}@2x.png", optimize=True)
            (folder / "Contents.json").write_text(json.dumps(
                {"images": [{"idiom": "universal", "filename": f"{new}@2x.png", "scale": "2x"}],
                 "info": {"author": "xcode", "version": 1}}, indent=1) + "\n")
        print(name, "ok")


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


def window():
    body = box(0, 0, 230, 230, "#BFE1F8", 0, 0) + sun(62, 58, 0.62) + cloud(174, 178, 0.42)
    return (f'<svg x="250" y="330" width="230" height="230" viewBox="0 0 230 230">{body}</svg>'
            + L("M365 330V560M250 445H480", INK, 15) + L("M365 330V560M250 445H480", "#F3D9B4", 9) + L("M244 324H486V566H244Z", "#F3D9B4", 14) + L("M251 331H479V559H251Z", INK, 3) + L("M236 316H494V574H236Z")
            + P("M222 300C246 396 242 480 208 556H188V300Z", "#F9B9CB") + P("M508 300C484 396 488 480 522 556H542V300Z", "#F9B9CB")
            + P("M172 288H558V306H172Z", "#C98F62"))


def room():
    wall = 740
    s = box(0, 0, W, W, "#FBE6D3", 0, 0) + "".join(box(x, 0, 52, wall, "#F8DBC5", 0, 0) for x in range(24, W, 150))
    s += box(-10, wall, W + 20, 600, "#E3B98F") + box(-10, wall - 18, W + 20, 24, "#FFFDF8")
    s += L(f"M-10 {wall + 110}H1250M200 {wall + 8}V{wall + 108}M560 {wall + 8}V{wall + 108}M920 {wall + 8}V{wall + 108}", "#CFA175", 3)
    s += f'<g transform="translate(0 40)">{window()}</g>'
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
    if i == 2:  # a snowman, below the feet of the girls in the background
        s += at(880, 940, 1, f'<circle cy="14" r="62" fill="#fff" stroke="{INK}" stroke-width="3.5"/><circle cy="-78" r="44" fill="#fff" stroke="{INK}" stroke-width="3.5"/>'
                + f'<circle cx="-15" cy="-86" r="5" fill="{INK}"/><circle cx="15" cy="-86" r="5" fill="{INK}"/>' + P("M0 -76L30 -68L0 -64Z", "#F9AE62", 3)
                + L("M-22 -62Q0 -44 22 -62") + L("M-60 0L-96 -34M-84 -24L-100 -20M60 0L96 -34M84 -24L100 -20", INK, 6) + L("M-34 -44Q0 -24 34 -44", INK, 17) + L("M-34 -44Q0 -24 34 -44", "#EF7C78", 10)
                + "".join(f'<circle cy="{y}" r="5" fill="{INK}"/>' for y in (-6, 16, 38)))
    return s


def icon(weather):
    if weather == "rain":
        return cloud(104, 76, 1, "#DDE4EC").replace('stroke-width="3.5"', 'stroke-width="7"') + "".join(L(f"M{x} {y}l-10 28", INK, 17) + L(f"M{x} {y}l-10 28", "#7DB4E8", 9) for x, y in ((62, 134), (106, 142), (150, 134)))
    return (f'<circle cx="100" cy="134" r="54" fill="#fff" stroke="{INK}" stroke-width="7"/><circle cx="100" cy="58" r="40" fill="#fff" stroke="{INK}" stroke-width="7"/>'
            f'<circle cx="86" cy="50" r="6" fill="{INK}"/><circle cx="114" cy="50" r="6" fill="{INK}"/>' + P("M100 56L126 62L100 68Z", "#F9AE62", 4) + L("M82 76Q100 88 118 76", INK, 5)
            + L("M70 98Q100 114 130 98", INK, 21) + L("M70 98Q100 114 130 98", "#EF7C78", 11) + L("M50 118L14 90M150 118L186 90", INK, 8) + "".join(f'<circle cx="100" cy="{y}" r="6" fill="{INK}"/>' for y in (126, 150)))


def scenes(out):
    out = Path(out)
    out.mkdir(parents=True, exist_ok=True)
    names = ["dress_room_sun"] + [f"dress_out_{weather}" for weather in ("sun", "rain", "snow")]
    for name, drawing in zip(names, [room()] + [outside(weather) for weather in ("sun", "rain", "snow")]):
        (out / f"{name}.svg").write_text(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W} {W}" width="{W}" height="{W}">{drawing}</svg>', encoding="utf-8")
    for weather in ("rain", "snow"):
        (out / f"dress_icon_{weather}.svg").write_text(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 200 200" width="125" height="125">{icon(weather)}</svg>', encoding="utf-8")
    (out / "scenes.js").write_text("""const {chromium}=require('playwright');const d=__dirname+'/';
(async()=>{const b=await chromium.launch();const p=await b.newPage({viewport:{width:%d,height:%d},deviceScaleFactor:1.6});
for(const n of %s){await p.goto('file://'+d+n+'.svg');await p.screenshot({path:d+n+'.png'})}
for(const n of ['dress_icon_rain','dress_icon_snow']){await p.goto('file://'+d+n+'.svg');
await p.screenshot({path:d+n+'.png',omitBackground:true,clip:{x:0,y:0,width:125,height:125}})}await b.close()})()
""" % (W, W, json.dumps(names)))


if __name__ == "__main__":
    if sys.argv[1:] == ["looks"]:
        looks()
    elif len(sys.argv) == 3 and sys.argv[1] in ("cut", "scenes"):
        {"cut": cut, "scenes": scenes}[sys.argv[1]](sys.argv[2])
    else:
        sys.exit(__doc__)
