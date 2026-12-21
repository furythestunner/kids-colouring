import sys, numpy as np
from PIL import Image, ImageFilter
def mask(im, s):
    g = im.convert('L').filter(ImageFilter.GaussianBlur(1.2))
    g = g.resize((max(1,round(g.width*s)), max(1,round(g.height*s))), Image.BILINEAR)
    return (np.asarray(g, dtype=np.float32) < 110).astype(np.float32)
def corr(A, B):
    # best shift of B inside A (A big canvas): returns score,(dy,dx) where B placed at (dy,dx) in A
    H = A.shape[0]+B.shape[0]; W = A.shape[1]+B.shape[1]
    fa = np.fft.rfft2(A, (H, W)); fb = np.fft.rfft2(B[::-1, ::-1], (H, W))
    c = np.fft.irfft2(fa*fb, (H, W))
    # normalise by B energy overlap not needed (same B per call)
    y, x = np.unravel_index(np.argmax(c), c.shape)
    return c[y, x], (y-(B.shape[0]-1), x-(B.shape[1]-1))
def register(O, C, s=0.25, scales=(0.9, 1.2, 0.02)):
    """find a,b,tx,ty so that O(x,y) ~ C(a*x+tx, b*y+ty); returns C resampled into O frame."""
    mo = mask(O, s)
    best = None
    for a in np.arange(scales[0], scales[1], scales[2]):
        for b in np.arange(scales[0], scales[1], scales[2]):
            Cs = C.resize((round(C.width/a), round(C.height/b)), Image.BILINEAR)
            mc = mask(Cs, s)
            # place Cs mask on canvas same size as O, allow shifts: pad O mask
            pad = 40
            A = np.pad(mo, pad)
            # compare overlap: score = sum(A*B)/sqrt(sum(B region)) approx -> use plain correlation with B cropped
            B = mc
            sc, (dy, dx) = corr(A, B)
            # normalise by size of B to avoid favouring big
            sc = sc/ (B.sum()**0.5 + 1e-6)
            if best is None or sc > best[0]:
                best = (sc, a, b, round((dy-pad)/s), round((dx-pad)/s))
    return best
if __name__ == '__main__':
    O = Image.open(sys.argv[1]).convert('RGB'); C = Image.open(sys.argv[2]).convert('RGB')
    lo, hi, st = float(sys.argv[3]), float(sys.argv[4]), float(sys.argv[5])
    r = register(O, C, 0.25, (lo, hi, st)); print(r)
