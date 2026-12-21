#!/usr/bin/env python3
"""Cut a mascot illustration (cream background) into the puppet layers used by Celebration.swift.

Usage: python tools/slice_mascot.py princess <illustration.jpg> [--preview out.png]

Writes Colouring/Assets.xcassets/mascot_princess{,_head,_body,_arm_l,_arm_r,_cape_l,_cape_r}.imageset
(@1x 256, @2x 512, @3x 768, transparent). The cut lines below are in the 1024 px picture.
Pivot points for the code (fractions of the picture) are printed at the end.
"""
import json
import sys
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter

ASSETS = Path(__file__).resolve().parent.parent / "Colouring" / "Assets.xcassets"
SCALES = {1: 256, 2: 512, 3: 768}

# Cut regions per mascot, as polygons in the 1024 px picture. Order matters: first match wins.
# Everything left over is the body.
CUTS = {
    "princess": {
        "head": [[(270, 0), (700, 0), (700, 500), (270, 500)]],
        "arm_r": [[(700, 0), (1024, 0), (1024, 520), (700, 520)]],
        "arm_l": [[(0, 535), (312, 535), (312, 665), (0, 665)]],
        "cape_l": [[(0, 665), (345, 665), (345, 1024), (0, 1024)]],
        "cape_r": [[(690, 520), (1024, 520), (1024, 1024), (690, 1024)]],
        "braid_l": [[(316, 500), (405, 500), (405, 685), (316, 685)]],
        "braid_r": [[(600, 500), (690, 500), (690, 685), (600, 685)]],
        "leg_l": [[(345, 865), (485, 865), (485, 1010), (345, 1010)]],
        "leg_r": [[(510, 865), (650, 865), (650, 1010), (510, 1010)]],
    },
}
PIVOTS = {
    "princess": {
        "head": (512, 490), "arm_l": (312, 600), "arm_r": (702, 520),
        "cape_l": (335, 640), "cape_r": (690, 640),
        "braid_l": (365, 505), "braid_r": (645, 505), "leg_l": (415, 870), "leg_r": (580, 870),
    },
}


def cut_background(img):
    """Transparent background: flood fill from the corners, then soften the edge."""
    rgb = img.convert("RGB")
    marker = (255, 0, 255)
    work = rgb.copy()
    for corner in [(0, 0), (rgb.width - 1, 0), (0, rgb.height - 1), (rgb.width - 1, rgb.height - 1)]:
        ImageDraw.floodfill(work, corner, marker, thresh=38)
    bg = Image.new("L", rgb.size, 0)
    px_w, px_b = work.load(), bg.load()
    for y in range(rgb.height):
        for x in range(rgb.width):
            if px_w[x, y] == marker:
                px_b[x, y] = 255
    # Light halo left from the cream: shrink the character mask by about 1 px, then blur the edge.
    alpha = ImageChops.invert(bg).filter(ImageFilter.MinFilter(3)).filter(ImageFilter.GaussianBlur(0.8))
    out = rgb.convert("RGBA")
    out.putalpha(alpha)
    return out


def region_mask(size, polys):
    m = Image.new("L", size, 0)
    d = ImageDraw.Draw(m)
    for p in polys:
        d.polygon(p, fill=255)
    return m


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


def main():
    mascot, src = sys.argv[1], sys.argv[2]
    preview = sys.argv[sys.argv.index("--preview") + 1] if "--preview" in sys.argv else None
    full = cut_background(Image.open(src))
    size = full.size
    taken = Image.new("L", size, 0)
    layers = {}
    for layer, polys in CUTS[mascot].items():
        mask = ImageChops.multiply(region_mask(size, polys), ImageChops.invert(taken))
        taken = ImageChops.lighter(taken, mask)
        piece = full.copy()
        piece.putalpha(ImageChops.multiply(full.getchannel("A"), mask))
        layers[layer] = piece
    body = full.copy()
    body.putalpha(ImageChops.multiply(full.getchannel("A"), ImageChops.invert(taken)))
    layers["body"] = body

    write_imageset(f"mascot_{mascot}", full)
    for layer, img in layers.items():
        write_imageset(f"mascot_{mascot}_{layer}", img)

    if preview:
        sheet = Image.new("RGBA", (size[0] * 4, size[1] * 2), (255, 244, 220, 255))
        for i, (layer, img) in enumerate([("full", full)] + list(layers.items())):
            sheet.alpha_composite(img, ((i % 4) * size[0], (i // 4) * size[1]))
        sheet.convert("RGB").resize((sheet.width // 4, sheet.height // 4)).save(preview)
    print("pivots (fractions of the picture):")
    for k, (x, y) in PIVOTS[mascot].items():
        print(f"  {k}: UnitPoint(x: {x}.0 / 1024.0, y: {y}.0 / 1024.0)  = ({x / 1024:.3f}, {y / 1024:.3f})")


if __name__ == "__main__":
    main()
