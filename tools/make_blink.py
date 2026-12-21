#!/usr/bin/env python3
"""Make the closed-eyes head layer (mascot_<name>_head_blink) from a closed-eyes picture drawn by Nano Banana.

Nano Banana redraws the whole head, so only the eye patch is taken from its picture: the closed eyes are
registered onto the open-eyes head (tools/blink_register.py) and pasted with a soft edge. The rest of the head
stays pixel-identical to the normal head layer, so the blink does not jump.

Usage:
  python tools/make_blink.py cat      open_head.png closed.png --full cat_full.png
  python tools/make_blink.py princess open_head.png closed.png --full winter_princess_C.jpg
(open_head.png: the head cut out of the full picture, on cream; see the crops in the thread notes.)
Search range for the scale is passed with --scale lo hi step (default 0.9 1.2 0.02).
"""
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, str(Path(__file__).resolve().parent))
from blink_register import register  # noqa: E402
from slice_mascot import write_imageset  # noqa: E402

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
    """Write mascot_<name>_head_blink: the normal picture with the closed-eyes patch, cut like the normal head."""
    from slice_mascot import RIGS, load_picture, slice_picture
    rig = RIGS[name]
    if full_path is None:
        sys.exit("give --full <the picture the layers were cut from: winter_princess_C.jpg or the cat's full png>")
    full = load_picture(name, full_path, rig["size"])
    blink = full.copy()
    mask = Image.new("L", crop.size, 0)
    d = ImageDraw.Draw(mask)
    for box in PATCHES[name]:
        d.ellipse(box, fill=255)
    mask = mask.filter(ImageFilter.GaussianBlur(9))
    if name == "cat":
        origin = (159, 4)  # the open crop is the old head's bounding box plus 20 px, in the 768 px picture
        blink.paste(crop.convert("RGBA"), origin, mask)
    else:
        # The princess crop is picture x 250..720, y 20..520 at 2x.
        blink.paste(crop.resize((470, 500), Image.LANCZOS).convert("RGBA"), (250, 20),
                    mask.resize((470, 500), Image.LANCZOS))
    blink.putalpha(full.getchannel("A"))
    write_imageset(f"mascot_{name}_head_blink", slice_picture(blink, rig, only_head=True)["head"])
    print("wrote mascot_%s_head_blink.imageset" % name)


if __name__ == "__main__":
    main()
