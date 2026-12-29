"""The app's picture sheets: python atlas.py inDir midDir Assets.xcassets. One sheet per mascot and move, cells read left to right:
drawing, computed in-betweens, next drawing ... (dance: 8 drawings x 8 cells; jump, toss: 8 x 4; turn: 16 x 2)."""
import sys, os, json, numpy as np; from PIL import Image
I, M, A = sys.argv[1:4]; K = 440 / 620
TOSS = (1, None, 3, 4, None, 0, 7, None)      # the drawing that comes next; None: the drawing stays for 4 cells
SUB = {'dance': 8, 'jump': 4, 'turn': 2, 'toss': 4}      # cells from one drawing to the next; the in-betweens count in eighths
def cell(w, s, i, k):
    if s == 'toss': n = TOSS[i]; q = 2 if k == 1 else 6
    else: n = (i + 1) % (16 if s == 'turn' else 8); q = k * 8 // SUB[s]
    return f'{I}/{w}_{s}{i}.png' if k == 0 or n is None else f'{M}/{w}_{s}{i}_{n}_{q}.png'
def seq(w, s): return [cell(w, s, i, k) for i in range(16 if s == 'turn' else 8) for k in range(SUB[s])]
F = {(w, s): seq(w, s) for w in ('cat', 'girl') for s in ('dance', 'jump', 'turn', 'toss')}
B = [np.array(Image.open(f).getchannel('A').point(lambda v: 255 * (v > 8)).getbbox()) for fs in F.values() for f in fs]
half, top, foot = 346, 96, 752      # the box all moves share, so the feet stay in place from sheet to sheet
assert all(b[0] >= 400 - half and b[2] <= 400 + half and b[1] >= top and b[3] <= foot for b in B)
c = round(2 * half * K), round((foot - top) * K); print('cell', c, 'feet at', (746 - top) * K / c[1], 'box', half, top, foot)
for (w, s), fs in F.items():
    sheet = Image.new('RGBA', (8 * c[0], len(fs) // 8 * c[1]))
    for i, f in enumerate(fs):
        t = Image.open(f).convert('RGBa').crop((400 - half, top, 400 + half, foot)).resize(c, Image.LANCZOS).convert('RGBA'); sheet.paste(t, (i % 8 * c[0], i // 8 * c[1]))
    n = f"mascot_{'princess' if w == 'girl' else 'cat'}_{s}"; d = f'{A}/{n}.imageset'; os.makedirs(d, exist_ok=True)
    a = np.asarray(sheet).copy(); a[a[..., 3] < 6] = 0; sheet = Image.fromarray(a).quantize(256, Image.FASTOCTREE, dither=0); sheet.save(f'{d}/{n}.png', optimize=True)
    json.dump({'images': [{'idiom': 'universal', 'filename': n + '.png'}], 'info': {'author': 'xcode', 'version': 1}}, open(d + '/Contents.json', 'w'), indent=1); print(n, sheet.size, os.path.getsize(f'{d}/{n}.png') // 1000, 'kB')
for w in ('cat', 'girl'):       # the brush in the air, at 1 px of the 800 px drawings
    n = f"mascot_{'princess' if w == 'girl' else 'cat'}_brush"; d = f'{A}/{n}.imageset'; os.makedirs(d, exist_ok=True); Image.open(f'{I}/brush_{w}.png').save(f'{d}/{n}.png', optimize=True)
    json.dump({'images': [{'idiom': 'universal', 'filename': n + '.png'}], 'info': {'author': 'xcode', 'version': 1}}, open(d + '/Contents.json', 'w'), indent=1)
