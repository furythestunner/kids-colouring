"""The brush toss: python toss.py rawDir inDir. `rawDir` holds cat0-3 and girl0-3 (2 figures each, 8 poses of the toss) and
brushes.png. Writes {cat,girl}_toss0-7 (800 px, one scale for all 8, feet on the line) and brush_{cat,girl}.png, and prints
where the paw is in every pose (for `MascotStep` in MascotDancer.swift)."""
import sys
from PIL import Image

from pairs import box, cut

RAW, IN = sys.argv[1:3]
# The middle of the throwing paw in the raw pictures (pixels of the half that holds the figure).
PAW = {'cat': [(355, 230), (356, 355), (358, 160), (358, 205), (364, 172), (361, 222), (378, 232), (364, 273)],
       'girl': [(407, 185), (356, 322), (320, 128), (283, 145), (400, 130), (364, 210), (333, 188), (301, 193)]}
LENGTH = {'cat': 329, 'girl': 263}      # of the brush, as it is drawn in the paw

for who in ('cat', 'girl'):
    figures = [cut(f'{RAW}/{who}{i // 2}.png', i % 2) for i in range(8)]
    first = box(figures[0]); s = 620 / (first[3] - first[1])
    for i, im in enumerate(figures):
        b = box(im); f = box(im.crop((0, b[3] - round(45 / s), im.width, b[3])))         # the feet stay in the middle
        left = round(400 - (f[0] + f[2]) / 2 * s); top = round(742 - b[3] * s)
        out = Image.new('RGBa', (800, 800), (0, 0, 0, 0))
        out.paste(im.convert('RGBa').resize((round(im.width * s), round(im.height * s)), Image.LANCZOS), (left, top))
        out.convert('RGBA').save(f'{IN}/{who}_toss{i}.png')
        x, y = PAW[who][i]
        print(who, i, 'paw', round(left + x * 3 * s), round(top + y * 3 * s), 'box', box(out.convert('RGBA')))
    im = cut(f'{RAW}/brushes.png', 0 if who == 'girl' else 1); b = box(im); im = im.crop((b[0] - 6, b[1] - 6, b[2] + 6, b[3] + 6))
    k = LENGTH[who] / (b[3] - b[1])
    im.convert('RGBa').resize((round(im.width * k), round(im.height * k)), Image.LANCZOS).convert('RGBA').save(f'{IN}/brush_{who}.png')
