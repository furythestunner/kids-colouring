"""Put the cut figures on one canvas: same height, feet at (400, 740), 800 x 800 px: python prep.py cellsDir inDir"""
import os, sys
import numpy as np
from PIL import Image

C, O = sys.argv[1:3]
# The sheets came out in different sizes: this brings every figure to the same height.
SCALE = {('girl', 'turn'): 1, ('girl', 'dance'): 1, ('girl', 'jump'): 1.11, ('cat', 'turn'): 1.02, ('cat', 'dance'): .995, ('cat', 'jump'): 1.175}
os.makedirs(O, exist_ok=True)
for (who, move), k in SCALE.items():
    for i in range(8):
        sheet, j, s = move, i, k
        if (who, move, i) == ('cat', 'dance', 5): sheet, s = 'dance_v2', k * 1.07    # the first sheet drew another pose here
        if (who, move, i) == ('cat', 'jump', 5): j = 2                               # same: drawing 3 stands in
        im = Image.open(f'{C}/{who}_{sheet}{j}.png')
        a = np.asarray(im)[..., 3] > 128
        foot = np.where(a[100:].sum(1) > 40)[0][-1] + 100                            # small scraps of the next row do not count
        s *= 620 / 822
        im = im.crop((0, 0, 960, foot + 6)).convert('RGBa').resize((round(960 * s), round((foot + 6) * s)), Image.LANCZOS)
        c = Image.new('RGBa', (800, 800), (0, 0, 0, 0))
        c.paste(im, (round(400 - 480 * s), round(740 - foot * s)))
        c.convert('RGBA').save(f'{O}/{who}_{move}{i}.png')
