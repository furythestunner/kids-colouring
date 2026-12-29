"""Cuts a figure out of a picture that holds two of them side by side on flat grey (turns.py, toss.py)."""
import numpy as np
from PIL import Image, ImageFilter
from scipy import ndimage as nd


def box(im):
    return im.getchannel('A').point(lambda v: 255 * (v > 128)).getbbox()


def cut(path, i):
    """Figure `i` (0 left, 1 right) of a picture with two figures on grey: 3 times larger, transparent around it."""
    im = Image.open(path).convert('RGB')
    w = im.width // 2
    im = im.crop((i * w, 0, i * w + w, im.height)).resize((w * 3, im.height * 3), Image.LANCZOS)
    a = np.asarray(im).astype(np.int16)
    side = a[30:-30, 30:90] if i == 0 else a[30:-30, -90:-30]
    far = np.abs(a - np.median(side.reshape(-1, 3), 0)).max(2)
    lab, n = nd.label(far < 18)
    size = np.bincount(lab.ravel()); size[0] = 0
    back = size > 1200
    edge = np.unique(np.r_[lab[0], lab[-1], lab[:, 0], lab[:, -1]])
    for k in np.flatnonzero(back):                      # a closed gap has exactly the background colour, a fur shadow does not
        if k not in edge and np.median(far[lab == k]) > 5: back[k] = False
    fig = nd.binary_opening(~back[lab], iterations=2)
    lab, _ = nd.label(fig); size = np.bincount(lab.ravel()); size[0] = 0
    fig = lab == size.argmax()
    idx = nd.distance_transform_edt(~nd.binary_erosion(fig, iterations=3), return_distances=False, return_indices=True)
    out = Image.fromarray(a[idx[0], idx[1]].astype(np.uint8)).convert('RGBA')      # no grey rim
    out.putalpha(Image.fromarray((nd.binary_erosion(fig) * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.6)))
    return out
