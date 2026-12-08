"""Key a green-screen GIF into frames scaled to match a reference sprite.
usage: cut_gif.py in.gif out_prefix ref.png [frames]   -> out_prefix_w0.png ...; prints the frame size"""
import sys
import numpy as np
from PIL import Image, ImageFilter
from scipy import ndimage
src, pre, ref = sys.argv[1:4]
im = Image.open(src); n = im.n_frames
fr = []; raw = []
for i in range(n):
    im.seek(i); a = np.asarray(im.convert("RGB")).astype(np.float32); raw.append(a)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    k = g - np.maximum(r, b); alpha = np.clip(1.0 - (k - 30) / 50.0, 0, 1)
    m = alpha > 0.5; lab, nn = ndimage.label(m); sz = ndimage.sum(m, lab, range(1, nn + 1))
    alpha *= np.isin(lab, [j + 1 for j, s in enumerate(sz) if s > 80])
    rgb = Image.fromarray(np.stack([r, np.minimum(g, np.maximum(r, b) + 6), b], -1).clip(0, 255).astype(np.uint8))
    o = rgb.convert("RGBA"); o.putalpha(Image.fromarray((alpha * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(0.5))); fr.append(o)
print("size", im.size, "frames", n, "ms", im.info.get("duration"))
print("diffs", [round(float(np.abs(raw[i] - raw[i - 1]).mean()), 1) for i in range(1, n)], "loop", round(float(np.abs(raw[-1] - raw[0]).mean()), 1))
al = np.max([np.asarray(x)[..., 3] for x in fr], 0) > 40; ys, xs = np.where(al)
box = (max(0, xs.min() - 2), max(0, ys.min() - 2), xs.max() + 3, ys.max() + 3)
a0 = np.asarray(fr[0])[..., 3] > 100; y0 = np.where(a0.any(1))[0]; body = y0.max() - y0.min() + 1
sc = Image.open(ref).height / body
keep = fr[: int(sys.argv[4])] if len(sys.argv) > 4 else fr
out = []
for i, x in enumerate(keep):
    c = x.crop(box); c = c.resize((round(c.width * sc), round(c.height * sc)), Image.LANCZOS); c.save("%s_w%d.png" % (pre, i)); out.append(c)
print("frame", out[0].size, "scale", round(sc, 3))
sheet = Image.new("RGBA", (out[0].width * 6, out[0].height * ((len(out) + 5) // 6)), (120, 150, 190, 255))
for i, c in enumerate(out): sheet.alpha_composite(c, ((i % 6) * c.width, (i // 6) * c.height))
sheet.convert("RGB").save(pre + "_sheet.jpg")
