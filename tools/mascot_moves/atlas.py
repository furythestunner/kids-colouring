"""The app's picture sheets: python atlas.py inDir midDir Assets.xcassets. One sheet per mascot and move, cells read left to right:
drawing, 3 computed in-betweens, next drawing ... (dance, jump: 8 x 4 cells; turn: 16 drawings, no in-betweens)."""
import sys, os, json, numpy as np; from PIL import Image
I, M, A = sys.argv[1:4]; K = 440 / 620
def seq(w, s): return [f'{I}/{w}_turn{i}.png' for i in range(16)] if s == 'turn' else [f'{I}/{w}_{s}{i}.png' if q == 0 else f'{M}/{w}_{s}{i}_{(i + 1) % 8}_{q}.png' for i in range(8) for q in range(4)]
F = {(w, s): seq(w, s) for w in ('cat', 'girl') for s in ('dance', 'jump', 'turn')}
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
