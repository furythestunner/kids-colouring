"""Cut the 8 figures of a Nano Banana pose sheet: python cut.py sheet.png outdir name. Cells become 960 px, the grey background transparent."""
import sys, numpy as np; from PIL import Image, ImageFilter; from scipy import ndimage as nd
def cut(path):
    im = Image.open(path).convert('RGB').resize((3840, 1920), Image.LANCZOS); a = np.asarray(im).astype(np.int16)
    bg = np.median(np.concatenate([a[:20].reshape(-1, 3), a[-20:].reshape(-1, 3)]), 0)
    grey = (np.abs(a - bg).max(2) < 20); lab, n = nd.label(grey); size = np.bincount(lab.ravel()); size[0] = 0
    ring = size > 1500                                     # the outside, and closed holes between arm and body
    back = ring[lab]; fig = ~back; fig = nd.binary_opening(fig, iterations=2); lab, n = nd.label(fig); size = np.bincount(lab.ravel()); size[0] = 0; fig = (size > 4000)[lab]
    inner = nd.binary_erosion(fig, iterations=3); idx = nd.distance_transform_edt(~inner, return_distances=False, return_indices=True)
    rgb = a[idx[0], idx[1]].astype(np.uint8)               # the edge pixels take the ink colour, no grey rim
    al = Image.fromarray((nd.binary_erosion(fig, iterations=1) * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.6)); out = Image.fromarray(rgb).convert('RGBA'); out.putalpha(al)
    return [out.crop((i % 4 * 960, i // 4 * 960, i % 4 * 960 + 960, i // 4 * 960 + 960)) for i in range(8)]
if __name__ == '__main__':
    for i, f in enumerate(cut(sys.argv[1])): f.save(f'{sys.argv[2]}/{sys.argv[3]}{i}.png')
