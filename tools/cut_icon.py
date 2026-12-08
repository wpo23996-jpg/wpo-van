"""Cut one object off a white background into a 256px card icon. usage: cut_icon.py in.png out.png"""
import sys
import numpy as np
from PIL import Image, ImageFilter
from scipy import ndimage
im = Image.open(sys.argv[1]).convert("RGB"); a = np.asarray(im).astype(int)
bg = a.min(axis=2) > 236
lab, n = ndimage.label(bg)
edge = set(lab[0]) | set(lab[-1]) | set(lab[:, 0]) | set(lab[:, -1]); edge.discard(0)
m = ndimage.binary_opening(~np.isin(lab, list(edge)), iterations=1)
l2, n2 = ndimage.label(m); sz = ndimage.sum(m, l2, range(1, n2 + 1))
m = np.isin(l2, [i + 1 for i, v in enumerate(sz) if v > 300])
o = im.convert("RGBA"); o.putalpha(Image.fromarray((m * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(0.8)))
ys, xs = np.where(m); o = o.crop((xs.min(), ys.min(), xs.max() + 1, ys.max() + 1))
o.thumbnail((256, 256), Image.LANCZOS); o.save(sys.argv[2]); print(o.size)
