#!/usr/bin/env python3
"""Cut a mascot illustration into the puppet layers used by Celebration.swift.

Usage:
  python tools/slice_mascot.py princess winter_princess_C.jpg   (cream background, cut out here)
  python tools/slice_mascot.py cat      cat_full.png            (already transparent)
  add  --blink <picture with closed eyes>  to write only the closed-eyes head layer (tools/make_blink.py)
  add  --preview out.png  for a contact sheet

Writes Colouring/Assets.xcassets/mascot_<name>{,_head,_body,...}.imageset (@1x 256, @2x 512, @3x 768).

How the layers avoid cuts when they move:
 - Every moving layer carries OVERLAP extra pixels beyond its cut line, copied from the picture. At rest the
   copies lie exactly on the original pixels, so nothing shows. When the layer turns, the joint stays covered.
 - A layer drawn IN FRONT of the body (arms, braids, head) leaves a hole in the body where it was. The hole is
   filled from the pixels around it, so a turning arm shows sleeve or fur behind it, never the background.
 - A layer drawn BEHIND the body (legs, capes, tail) leaves the body open there. A layer behind the body that is
   covered by another moving layer (the tail over the cape) gets its hole filled the same way.
Cut lines are polygons in the picture; the first layer in the rig that holds a pixel owns it.
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

ASSETS = Path(__file__).resolve().parent.parent / "Colouring" / "Assets.xcassets"
SCALES = {1: 256, 2: 512, 3: 768}
OVERLAP = 12  # px in a 768 px canvas
REACH = 14  # how far a hole in the body is filled from its edge, px in a 768 px canvas

STATIC = ("arm_l", "arm_r")  # the arms do not turn: a turning arm tore at its cut (iPad, 2026-12-22)

# layer -> (mode, polygons[, "tail"]). Coordinates are in the picture: 1024 px for the princess, 768 px for the cat.
PRINCESS = {
    "size": 1024,
    "layers": {
        "head": ("front", [[(270, 0), (722, 0), (722, 400), (700, 400), (700, 500), (270, 500)]]),
        "arm_r": ("front", [[(700, 0), (1024, 0), (1024, 520), (700, 520)]]),
        "arm_l": ("front", [[(0, 535), (312, 535), (312, 665), (0, 665)]]),
        "braid_l": ("front", [[(316, 500), (405, 500), (405, 685), (316, 685)]]),
        "braid_r": ("front", [[(600, 500), (690, 500), (690, 685), (600, 685)]]),
        "cape_l": ("behind", [[(0, 665), (335, 665), (318, 705), (303, 760), (300, 812), (250, 832), (0, 905)]]),
        "cape_r": ("behind", [[(690, 520), (1024, 520), (1024, 905), (775, 832), (722, 812), (712, 760), (700, 705)]]),
        "leg_l": ("behind", [[(345, 865), (485, 865), (485, 1010), (345, 1010)]]),
        "leg_r": ("behind", [[(510, 865), (650, 865), (650, 1010), (510, 1010)]]),
    },
    "overlap_clip": {"head": [[(330, 465), (690, 465), (690, 520), (330, 520)]]},
    "pivots": {
        "head": (512, 490), "arm_l": (312, 600), "arm_r": (702, 520),
        "cape_l": (335, 640), "cape_r": (690, 640),
        "braid_l": (365, 505), "braid_r": (645, 505), "leg_l": (415, 870), "leg_r": (580, 870),
    },
}
CAT = {
    "size": 768,
    "layers": {
        "head": ("front", [[(150, 10), (610, 10), (610, 285), (595, 305), (578, 330), (556, 352), (530, 372),
                           (500, 392), (480, 425), (400, 418), (320, 408), (250, 388), (215, 352), (150, 345)]]),
        "arm_r": ("front", [[(610, 10), (768, 10), (768, 470), (600, 470), (555, 432), (520, 412), (520, 385),
                            (530, 372), (556, 352), (578, 330), (595, 305), (610, 285)]]),
        "arm_l": ("front", [[(130, 335), (225, 335), (262, 372), (300, 440), (300, 505), (255, 508), (215, 458),
                            (148, 418)]]),
        "tail": ("behind", [[(180, 515), (290, 515), (290, 615), (205, 615), (175, 560)]], "tail"),
        "leg_l": ("behind", [[(235, 640), (300, 625), (345, 640), (335, 760), (235, 760)]]),
        "leg_r": ("behind", [[(522, 585), (632, 568), (636, 700), (522, 700)]]),
        "cape_l": ("behind", [[(20, 430), (235, 430), (300, 480), (300, 700), (20, 700)]]),
    },
    "overlap_clip": {"head": [[(150, 385), (520, 385), (520, 440), (150, 440)]]},
    "pivots": {
        "head": (385, 405), "arm_l": (275, 470), "arm_r": (525, 415), "cape_l": (258, 444),
        "tail": (272, 590), "leg_l": (298, 640), "leg_r": (540, 598),
    },
}
RIGS = {"princess": PRINCESS, "cat": CAT}


def cut_background(img):
    """Transparent background: flood fill from the corners, then soften the edge."""
    rgb = img.convert("RGB")
    marker = (255, 0, 255)
    work = rgb.copy()
    for corner in [(0, 0), (rgb.width - 1, 0), (0, rgb.height - 1), (rgb.width - 1, rgb.height - 1)]:
        ImageDraw.floodfill(work, corner, marker, thresh=38)
    bg = np.all(np.asarray(work) == np.array(marker), axis=2)
    mask = Image.fromarray((~bg * 255).astype(np.uint8))
    alpha = mask.filter(ImageFilter.MinFilter(3)).filter(ImageFilter.GaussianBlur(0.8))
    out = rgb.convert("RGBA")
    out.putalpha(alpha)
    return out


def poly_mask(size, polys):
    m = Image.new("L", (size, size), 0)
    d = ImageDraw.Draw(m)
    for p in polys:
        d.polygon(p, fill=255)
    return m


def inpaint(rgba, hole, reach, known_alpha_min=128):
    """Fill the 'hole' pixels up to 'reach' px from the opaque pixels around it (repeated 3x3 averaging).
    Hole pixels the fill does not reach become transparent: they were an arm or a brush outside the body."""
    a = np.asarray(rgba).astype(np.float32)
    rgb, alpha = a[..., :3].copy(), a[..., 3].copy()
    hole = np.asarray(hole) > 127
    known = (alpha >= known_alpha_min) & ~hole
    todo = hole & (alpha > 0)
    for _ in range(reach):
        if not (todo & ~known).any():
            break
        k = known.astype(np.float32)
        s = np.zeros_like(rgb)
        n = np.zeros_like(k)
        for dy in (-1, 0, 1):
            for dx in (-1, 0, 1):
                if dy == 0 and dx == 0:
                    continue
                kk = np.roll(k, (dy, dx), (0, 1))
                s += np.roll(rgb, (dy, dx), (0, 1)) * kk[..., None]
                n += kk
        new = todo & ~known & (n > 0)
        rgb[new] = s[new] / n[new][:, None]
        alpha[new] = 255
        known = known | new
    alpha[todo & ~known] = 0
    out = np.concatenate([rgb, alpha[..., None]], axis=2)
    return Image.fromarray(out.clip(0, 255).astype(np.uint8), "RGBA")


def write_imageset(name, img):
    folder = ASSETS / f"{name}.imageset"
    folder.mkdir(parents=True, exist_ok=True)
    images = []
    for scale, px in SCALES.items():
        fn = f"{name}@{scale}x.png"
        img.resize((px, px), Image.LANCZOS).save(folder / fn, optimize=True)
        images.append({"idiom": "universal", "filename": fn, "scale": f"{scale}x"})
    (folder / "Contents.json").write_text(
        json.dumps({"images": images, "info": {"author": "xcode", "version": 1}}, indent=1) + "\n"
    )


def not_cape_blue(img):
    """255 where the pixel is not cape blue (blue much stronger than red)."""
    r, _, b, _ = img.split()
    return ImageChops.subtract(b, r).point(lambda v: 255 if v < 70 else 0)


def slice_picture(full, rig, only_head=False):
    """Returns {layer name: RGBA image on a canvas of the picture's size}."""
    size = rig["size"]
    overlap = max(1, round(OVERLAP * size / 768))
    taken = Image.new("L", (size, size), 0)
    static_mask = Image.new("L", (size, size), 0)
    for sname in STATIC:
        if sname in rig["layers"]:
            static_mask = ImageChops.lighter(static_mask, poly_mask(size, rig["layers"][sname][1]))
    pieces, exact, modes = {}, {}, {}
    alpha_full = full.getchannel("A")
    for name, spec in rig["layers"].items():
        if only_head and name != "head":
            continue
        mode, polys = spec[0], spec[1]
        own = ImageChops.multiply(poly_mask(size, polys), ImageChops.invert(taken))
        if len(spec) > 2 and spec[2] == "tail":
            own = ImageChops.multiply(own, not_cape_blue(full))
        taken = ImageChops.lighter(taken, own)
        exact[name], modes[name] = own, mode
        ext = own.filter(ImageFilter.MaxFilter(2 * overlap + 1)).filter(ImageFilter.GaussianBlur(1.0))
        clip = rig.get("overlap_clip", {}).get(name)
        if clip:
            # The extra copy may only reach where the layer meets the body, never into a neighbour (an arm).
            ext = ImageChops.lighter(own, ImageChops.multiply(ext, poly_mask(size, clip)))
        elif name not in STATIC:
            # A moving layer must not carry copies of a static arm: they would shift next to the arm.
            ext = ImageChops.lighter(own, ImageChops.multiply(ext, ImageChops.invert(static_mask)))
        piece = full.copy()
        piece.putalpha(ImageChops.multiply(alpha_full, ext))
        pieces[name] = piece
    if only_head:
        return pieces

    # Body: the picture minus the layers behind it (left open) and in front of it (hole filled).
    front_hole = Image.new("L", (size, size), 0)
    behind_hole = Image.new("L", (size, size), 0)
    for name, own in exact.items():
        if modes[name] == "front":
            front_hole = ImageChops.lighter(front_hole, own)
        else:
            behind_hole = ImageChops.lighter(behind_hole, own)
    body = full.copy()
    body.putalpha(ImageChops.multiply(alpha_full, ImageChops.invert(behind_hole)))
    reach = round(REACH * size / 768)
    pieces["body"] = inpaint(body, front_hole, reach)

    # A layer behind the body that another moving layer covers (the tail over the cape) fills that hole.
    for name, spec in rig["layers"].items():
        if len(spec) > 2 and spec[2] == "tail":
            for under, under_spec in rig["layers"].items():
                if under_spec[0] == "behind" and under != name:
                    hole = ImageChops.multiply(exact[name], exact[under].filter(ImageFilter.MaxFilter(3)))
                    if hole.getbbox():
                        under_img = full.copy()
                        under_img.putalpha(ImageChops.multiply(alpha_full, pieces[under].getchannel("A")))
                        pieces[under] = inpaint(under_img, hole, reach)
    return pieces


def load_picture(mascot, path, size):
    picture = Image.open(path)
    full = cut_background(picture) if mascot == "princess" else picture.convert("RGBA")
    if full.size != (size, size):
        full = full.resize((size, size), Image.LANCZOS)
    return full


def main():
    mascot, src = sys.argv[1], sys.argv[2]
    rig = RIGS[mascot]
    only = sys.argv[sys.argv.index("--blink") + 1] if "--blink" in sys.argv else None
    preview = sys.argv[sys.argv.index("--preview") + 1] if "--preview" in sys.argv else None
    full = load_picture(mascot, src, rig["size"])
    if only:
        # Closed-eyes picture: same alpha as the normal one, only the eyes differ.
        blink = load_picture(mascot, only, rig["size"])
        blink.putalpha(full.getchannel("A"))
        write_imageset(f"mascot_{mascot}_head_blink", slice_picture(blink, rig, only_head=True)["head"])
        print(f"wrote mascot_{mascot}_head_blink")
        return
    pieces = slice_picture(full, rig)
    write_imageset(f"mascot_{mascot}", full)
    for name, img in pieces.items():
        write_imageset(f"mascot_{mascot}_{name}", img)
    if preview:
        cols, s = 4, full.size[0]
        sheet = Image.new("RGBA", (s * cols, s * ((len(pieces) + cols) // cols)), (255, 244, 220, 255))
        for i, img in enumerate([full] + list(pieces.values())):
            sheet.alpha_composite(img, ((i % cols) * s, (i // cols) * s))
        sheet.convert("RGB").resize((sheet.width // 4, sheet.height // 4)).save(preview)
    print("pivots (x, y in the picture; the code uses fractions of it):")
    for k, (x, y) in rig["pivots"].items():
        print(f"  {k}: UnitPoint(x: {x}.0 / {rig['size']}.0, y: {y}.0 / {rig['size']}.0)")


if __name__ == "__main__":
    main()
