"""The 16 drawings of a full turn: python turns.py rawDir inDir. `rawDir` holds each sheet as 4 pictures of 2 figures:
catb0-3 and girlb0-3 (the angles in between), girla0-3 (the 8 main angles again). `inDir` holds the 8 main drawings of
prep.py as cat_turn0-7 and girl_turn0-7; they are replaced by cat_turn0-15 and girl_turn0-15."""
import sys
import numpy as np
from PIL import Image

from pairs import box, cut

RAW, IN = sys.argv[1:3]
STRETCH = {'catb': 1.013, 'girlb': 1.05, 'girla': 1.125}     # the image model changed the proportions a little
CREAM, SHADE, WANTED = np.array([254, 250, 238.]), np.array([230, 205, 205.]), np.array([241, 219, 208.])


def prep(sheet, i):
    """620 px high, feet on the line, the middle of its cell in the middle of the canvas."""
    im = cut(f'{RAW}/{sheet}{i // 2}.png', i % 2); b = box(im); s = 620 / (b[3] - b[1]); w = round(im.width * s * STRETCH[sheet])
    out = Image.new('RGBa', (800, 800), (0, 0, 0, 0))
    out.paste(im.convert('RGBa').resize((w, round(im.height * s)), Image.LANCZOS), (round(400 - w / 2), round(742 - b[3] * s)))
    return out.convert('RGBA')


def same_shade(im):
    """The new cat sheet has pinker shadows on the fur: move them to the shadow colour of the other drawings."""
    a = np.asarray(im).astype(float); r = a[..., :3]; v = SHADE - CREAM
    t = np.clip(((r - CREAM) @ v) / (v @ v), 0, 1.15)[..., None]
    w = np.clip((22 - np.linalg.norm(r - (CREAM + t * v), axis=2)) / 10, 0, 1)[..., None]
    a[..., :3] = (r + w * t * (WANTED - SHADE)).clip(0, 255)
    return Image.fromarray(a.round().astype('uint8'))


main = {w: [Image.open(f'{IN}/{w}_turn{i}.png').convert('RGBA') for i in range(8)] for w in ('cat', 'girl')}
for i in range(8):
    main['cat'][i].save(f'{IN}/cat_turn{2 * i}.png')
    same_shade(prep('catb', i)).save(f'{IN}/cat_turn{2 * i + 1}.png')
    im = prep('girla', i); b, o = box(im), box(main['girl'][i])
    moved = Image.new('RGBA', im.size, (0, 0, 0, 0)); moved.paste(im, (round((o[0] + o[2] - b[0] - b[2]) / 2), 0))
    moved.save(f'{IN}/girl_turn{2 * i}.png')
    prep('girlb', i).save(f'{IN}/girl_turn{2 * i + 1}.png')
