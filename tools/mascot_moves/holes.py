"""Background left in small gaps (braid, whiskers, brush handle) becomes transparent: python holes.py cellsDir. The brush ferrule is grey too, so the gaps are named by hand."""
import sys, numpy as np; from PIL import Image, ImageFilter; from scipy import ndimage as nd
H = {'cat_dance0': [(667, 605)], 'cat_dance4': [(668, 589)], 'cat_dance6': [(617, 425)], 'cat_dance_v25': [(657, 335)], 'cat_jump2': [(682, 440)], 'cat_jump3': [(671, 272)], 'cat_jump7': [(673, 441)], 'cat_turn0': [(658, 588)],
     'girl_dance5': [(639, 614)], 'girl_dance7': [(640, 612)], 'girl_jump4': [(623, 458), (331, 461)], 'girl_jump5': [(378, 477), (646, 542), (306, 545)], 'girl_jump6': [(688, 710)], 'girl_turn3': [(379, 463), (590, 507)]}
for n, pts in H.items():
    f = f'{sys.argv[1]}/{n}.png'; im = Image.open(f); a = np.asarray(im).astype(int); r = a[..., :3]; g = (r.max(2) - r.min(2) < 16) & (r.mean(2) > 178); lab, _ = nd.label(g); m = np.zeros(g.shape, bool)
    for x, y in pts:
        w = lab[y - 25:y + 26, x - 25:x + 26]; k = np.bincount(w[w > 0]).argmax(); c = lab == k; assert c.sum() < 6000, (n, c.sum()); m |= c
    m = nd.binary_dilation(m, iterations=3); hole = np.asarray(Image.fromarray((m * 255).astype('uint8')).filter(ImageFilter.GaussianBlur(1.4))) / 255
    ink = nd.binary_dilation(m, iterations=4) & ~nd.binary_erosion(m, iterations=2); r = r.copy(); r[ink & (r.mean(2) > 110)] = (62, 42, 60)       # no grey rim
    im = Image.fromarray(np.dstack([r, a[..., 3] * (1 - hole)]).round().astype('uint8')); im.save(f)
