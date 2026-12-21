#!/usr/bin/env python3
"""Draw a mascot puppet in a pose the way Celebration.swift does, to look for cuts between layers.

Usage: python tools/render_puppet.py cat|princess out.png  armL=34 armR=-14 cape=8 head=5 legL=6 legR=-6 tail=9 braidL=6 braidR=-6 blink=1
Several poses on one sheet: give --poses "armL=34;armL=-18,armR=14" (semicolon between poses).
Layers and pivots are the ones in Celebration.swift (keep both in step).
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageChops

A = Path(__file__).resolve().parent.parent / "Colouring" / "Assets.xcassets"
# name, pose key, pivot (x, y, denominator)
RIG = {
    "cat": [
        ("cape_l", "cape", 1, (258, 444, 768)), ("tail", "tail", 1, (272, 590, 768)),
        ("leg_l", "legL", 1, (298, 640, 768)), ("leg_r", "legR", 1, (540, 598, 768)), ("body", None, 1, None),
        ("arm_l", "armL", 1, (275, 470, 768)), ("arm_r", "armR", 1, (525, 415, 768)),
        ("head", "head", 1, (385, 405, 768)),
    ],
    "princess": [
        ("leg_l", "legL", 1, (415, 870, 1024)), ("leg_r", "legR", 1, (580, 870, 1024)),
        ("cape_l", "cape", 1, (335, 640, 1024)), ("cape_r", "cape", -1, (690, 640, 1024)), ("body", None, 1, None),
        ("braid_l", "braidL", 1, (365, 505, 1024)), ("braid_r", "braidR", 1, (645, 505, 1024)),
        ("arm_l", "armL", 1, (312, 600, 1024)), ("arm_r", "armR", 1, (702, 520, 1024)),
        ("head", "head", 1, (512, 490, 1024)),
    ],
}


def premultiplied_rotate(img, angle, center):
    """Rotate like Core Graphics does: colour is weighted by alpha, so no dark fringe appears."""
    r, g, b, a = img.split()
    pre = Image.merge("RGBA", (ImageChops.multiply(r, a), ImageChops.multiply(g, a), ImageChops.multiply(b, a), a))
    rot = pre.rotate(angle, center=center, resample=Image.BICUBIC)
    r, g, b, a = rot.split()
    unpre = [c.point(lambda v: v) for c in (r, g, b)]
    ar = np.asarray(a).astype(np.float32)
    out = [Image.fromarray((np.asarray(c).astype(np.float32) * 255 / np.maximum(ar, 1)).clip(0, 255).astype(np.uint8))
           for c in unpre]
    return Image.merge("RGBA", (*out, a))


def layer(mascot, name, blink):
    n = "head_blink" if (name == "head" and blink) else name
    return Image.open(A / f"mascot_{mascot}_{n}.imageset" / f"mascot_{mascot}_{n}@3x.png").convert("RGBA")


def render(mascot, pose, bg=(255, 244, 220)):
    canvas = Image.new("RGBA", (768, 768), bg + (255,))
    for name, key, sign, pivot in RIG[mascot]:
        img = layer(mascot, name, pose.get("blink"))
        if key and pose.get(key):
            x, y, den = pivot
            img = premultiplied_rotate(img, -sign * pose[key], (x / den * 768, y / den * 768))
        canvas.alpha_composite(img)
    return canvas.convert("RGB")


def parse(text):
    return {k: float(v) for k, v in (p.split("=") for p in text.split(",") if p)}


def main():
    mascot, out = sys.argv[1], sys.argv[2]
    poses = [parse(p) for p in sys.argv[sys.argv.index("--poses") + 1].split(";")] if "--poses" in sys.argv else [
        parse(",".join(a for a in sys.argv[3:] if "=" in a))]
    sheet = Image.new("RGB", (768 * len(poses), 768))
    for i, p in enumerate(poses):
        sheet.paste(render(mascot, p), (768 * i, 0))
    sheet.save(out)


if __name__ == "__main__":
    main()
