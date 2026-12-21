#!/usr/bin/env python3
"""Make the closed-eyes head layer (mascot_<name>_head_blink) from a closed-eyes picture drawn by Nano Banana.

Nano Banana redraws the whole head, so only the eye patch is taken from its picture: the closed eyes are
registered onto the open-eyes head (tools/blink_register.py) and pasted with a soft edge. The rest of the head
stays pixel-identical to the normal head layer, so the blink does not jump.

Usage:
  python tools/make_blink.py cat      open_head.png closed.png     (open_head.png: head layer on cream, cropped)
  python tools/make_blink.py princess open_head.png closed.png     (crop of winter_princess_C.jpg, see CROPS)
Search range for the scale is passed with --scale lo hi step (default 0.9 1.2 0.02).
"""
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, str(Path(__file__).resolve().parent))
from blink_register import register  # noqa: E402
from slice_mascot import SCALES, write_imageset  # noqa: E402

ASSETS = Path(__file__).resolve().parent.parent / "Colouring" / "Assets.xcassets"

# Eye patches in the coordinates of the open-eyes crop (ellipses: x0, y0, x1, y1).
PATCHES = {
    "cat": [(100, 185, 230, 330), (275, 155, 390, 305)],
    "princess": [(225, 565, 500, 800), (500, 565, 765, 800)],
}


def patched(open_img, closed_reg, name):
    mask = Image.new("L", open_img.size, 0)
    d = ImageDraw.Draw(mask)
    for box in PATCHES[name]:
        d.ellipse(box, fill=255)
    mask = mask.filter(ImageFilter.GaussianBlur(9))
    return Image.composite(closed_reg, open_img, mask)


def main():
    name, open_p, closed_p = sys.argv[1:4]
    lo, hi, st = (0.9, 1.2, 0.02)
    if "--scale" in sys.argv:
        i = sys.argv.index("--scale")
        lo, hi, st = map(float, sys.argv[i + 1:i + 4])
    open_img = Image.open(open_p).convert("RGB")
    closed = Image.open(closed_p).convert("RGB")
    _, a, b, dy, dx = register(open_img, closed, 0.25, (lo, hi, st))
    print("registered: scale", a, b, "shift", dx, dy)
    cs = closed.resize((round(closed.width / a), round(closed.height / b)), Image.LANCZOS)
    reg = Image.new("RGB", open_img.size, (255, 244, 220))
    reg.paste(cs, (int(dx), int(dy)))
    out = patched(open_img, reg, name)
    out.save(Path(open_p).with_name(f"{name}_head_blink_crop.png"))
    install(name, out, sys.argv[sys.argv.index("--full") + 1] if "--full" in sys.argv else None)


def install(name, crop, full_path):
    """Write the imageset mascot_<name>_head_blink with the same cut and transparency as the normal head."""
    if name == "cat":
        # The cat head layer is a 768 px canvas; the open crop is its bounding box plus 20 px.
        head = Image.open(ASSETS / "mascot_cat_head.imageset" / "mascot_cat_head@3x.png").convert("RGBA")
        l, t, _, _ = head.getbbox()
        rgb = head.convert("RGB")
        rgb.paste(crop, (l - 20, t - 20))
        blink = rgb.convert("RGBA")
        blink.putalpha(head.getchannel("A"))
        write_imageset("mascot_cat_head_blink", blink)
    else:
        # The princess crop is picture x 250..720, y 20..520 at 2x.
        from slice_mascot import CUTS, cut_background, region_mask
        from PIL import ImageChops
        if full_path is None:
            sys.exit("the princess needs --full <winter_princess_C.jpg>")
        full = Image.open(full_path).convert("RGB")
        full.paste(crop.resize((470, 500), Image.LANCZOS), (250, 20))
        rgba = cut_background(full)
        mask = region_mask(rgba.size, CUTS["princess"]["head"])
        rgba.putalpha(ImageChops.multiply(rgba.getchannel("A"), mask))
        write_imageset("mascot_princess_head_blink", rgba)
    print("wrote mascot_%s_head_blink.imageset" % name)


if __name__ == "__main__":
    main()
