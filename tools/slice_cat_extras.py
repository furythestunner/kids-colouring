#!/usr/bin/env python3
"""Cut the cat's legs and tail out of the existing cat layers (mascot_cat_body, mascot_cat_cape_l).

The cat layers were made before tools/slice_mascot.py existed, so this works on the layers themselves
(768 px canvas, the @3x files) and writes mascot_cat_leg_l, mascot_cat_leg_r and mascot_cat_tail.
The hole the tail leaves in the cape is filled with the cape blue, so a swinging tail shows no gap.
Run once; running again on the new layers finds nothing left to cut, so it stops with a message.
"""
import sys
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter

sys.path.insert(0, str(Path(__file__).resolve().parent))
from slice_mascot import ASSETS, write_imageset  # noqa: E402

SIZE = 768
CUTS = {  # layer to cut from -> {new layer: polygon in the 768 px canvas}
    "body": {
        "leg_l": [(235, 640), (300, 625), (345, 640), (335, 760), (235, 760)],
        "leg_r": [(522, 585), (632, 568), (636, 700), (522, 700)],
    },
    "cape_l": {
        "tail": [(180, 515), (290, 515), (290, 615), (205, 615), (175, 560)],
    },
}
PIVOTS = {"leg_l": (298, 640), "leg_r": (540, 598), "tail": (272, 590)}
CAPE_BLUE = (128, 164, 228)


def load(name):
    return Image.open(ASSETS / f"mascot_cat_{name}.imageset" / f"mascot_cat_{name}@3x.png").convert("RGBA")


def not_cape_blue(img):
    """255 where the pixel is not cape blue (blue much stronger than red)."""
    r, _, b, _ = img.split()
    return ImageChops.subtract(b, r).point(lambda v: 255 if v < 70 else 0)


def main():
    if (ASSETS / "mascot_cat_leg_l.imageset").exists():
        sys.exit("the cat legs and tail are already cut")
    for source, parts in CUTS.items():
        base = load(source)
        remaining = base.getchannel("A")
        for name, poly in parts.items():
            m = Image.new("L", (SIZE, SIZE), 0)
            ImageDraw.Draw(m).polygon(poly, fill=255)
            if name == "tail":
                # Only the tail's own pixels (purple, white, outline), not the blue cape around it.
                m = ImageChops.multiply(m, not_cape_blue(base))
            piece = base.copy()
            piece.putalpha(ImageChops.multiply(base.getchannel("A"), m))
            write_imageset(f"mascot_cat_{name}", piece)
            hole = ImageChops.multiply(base.getchannel("A"), m)
            if name == "tail":
                # Fill the place of the tail with the cape blue, so a swinging tail shows no gap.
                filler = Image.new("RGBA", (SIZE, SIZE), CAPE_BLUE + (255,))
                filler.putalpha(hole.filter(ImageFilter.MaxFilter(3)))
                rest = base.copy()
                rest.putalpha(ImageChops.multiply(base.getchannel("A"), ImageChops.invert(m)))
                rest = Image.alpha_composite(filler, rest)
                base = rest
            else:
                base.putalpha(ImageChops.multiply(base.getchannel("A"), ImageChops.invert(m)))
        remaining = base.getchannel("A")
        base.putalpha(remaining)
        write_imageset(f"mascot_cat_{source}", base)
    print("pivots (fractions of the 768 px picture):")
    for k, (x, y) in PIVOTS.items():
        print(f"  {k}: UnitPoint(x: {x}.0 / 768.0, y: {y}.0 / 768.0)")


if __name__ == "__main__":
    main()
