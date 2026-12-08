"""Split a one-piece tower sprite into a fixed base and a barrel that can swivel.

usage: split_turret.py SOURCE CUT_SPRITE KIND
SOURCE is the original art on white, CUT_SPRITE the transparent crop made from it (tw_<kind>.png).
Writes tb_<kind>.png (base, same frame as the crop) and tt_<kind>.png (barrel turned to point right),
and prints the numbers the game needs: barrel length / sprite height, pivot and muzzle inside the
barrel image, pivot inside the base image, and the angle the barrel had in the original art.
"""
import math, os, sys
from PIL import Image, ImageDraw
import numpy as np

# barrel outline, pivot and muzzle in SOURCE pixels
SPEC = {
    "fire": {"poly": [(631, 344), (725, 294), (900, 125), (975, 112), (1069, 188), (1075, 262), (1000, 350), (838, 475), (750, 531), (688, 519), (650, 425)],
             "pivot": (725, 425), "muzzle": (985, 190)},
    "spike": {"poly": [(150, 525), (175, 462), (238, 425), (262, 325), (350, 269), (512, 262), (600, 275), (850, 238), (900, 188), (1000, 175), (1088, 238), (1112, 375),
                       (1100, 462), (1062, 575), (975, 606), (900, 588), (850, 562), (700, 612), (575, 600), (550, 575), (475, 544), (388, 562), (369, 612), (325, 662), (262, 638), (175, 600)],
              "pivot": (600, 462), "muzzle": (1088, 381)},
}
src, cut, kind = sys.argv[1], sys.argv[2], sys.argv[3]
sp = SPEC[kind]
a = np.asarray(Image.open(src).convert("RGB")).astype(int)
ys, xs = np.where(a.min(axis=2) < 200)
x0, y0, x1, y1 = xs.min(), ys.min(), xs.max() + 1, ys.max() + 1
spr = Image.open(cut).convert("RGBA")
k = spr.width / float(x1 - x0)
to = lambda p: ((p[0] - x0) * k, (p[1] - y0) * k)
poly = [to(p) for p in sp["poly"]]
pv, mz = to(sp["pivot"]), to(sp["muzzle"])
mask = Image.new("L", spr.size, 0)
ImageDraw.Draw(mask).polygon(poly, fill=255)
m = np.asarray(mask) > 0
arr = np.asarray(spr).copy()
base = arr.copy()
base[m, 3] = 0
barrel = arr.copy()
barrel[~m, 3] = 0
out = os.path.dirname(cut)
# drop the slivers of outline left outside the barrel outline: keep only the biggest piece of the base
from collections import deque
al = base[..., 3] > 40
lab = np.zeros(al.shape, int)
best, bestn, cur = 0, 0, 0
H, W = al.shape
for yy in range(H):
    for xx in range(W):
        if al[yy, xx] and lab[yy, xx] == 0:
            cur += 1
            n = 0
            q = deque([(yy, xx)])
            lab[yy, xx] = cur
            while q:
                cy, cx = q.popleft()
                n += 1
                for ny, nx in ((cy + 1, cx), (cy - 1, cx), (cy, cx + 1), (cy, cx - 1)):
                    if 0 <= ny < H and 0 <= nx < W and al[ny, nx] and lab[ny, nx] == 0:
                        lab[ny, nx] = cur
                        q.append((ny, nx))
            if n > bestn:
                best, bestn = cur, n
base[lab != best, 3] = 0
Image.fromarray(base).save(os.path.join(out, "tb_%s.png" % kind))
ang = math.degrees(math.atan2(mz[1] - pv[1], mz[0] - pv[0]))
R = int(max(spr.size) * 1.2)
canvas = Image.new("RGBA", (2 * R, 2 * R), (0, 0, 0, 0))
canvas.alpha_composite(Image.fromarray(barrel), (int(R - pv[0]), int(R - pv[1])))
rot = canvas.rotate(ang, resample=Image.BICUBIC, center=(R, R))   # turn the art's aim to +x
bb = rot.getbbox()
tt = rot.crop(bb)
tt.save(os.path.join(out, "tt_%s.png" % kind))
dist = math.hypot(mz[0] - pv[0], mz[1] - pv[1])
print(kind, "len/height %.3f" % (tt.width / spr.height), "tt_pivot (%.3f, %.3f)" % ((R - bb[0]) / tt.width, (R - bb[1]) / tt.height),
      "tt_muzzle (%.3f, %.3f)" % ((R + dist - bb[0]) / tt.width, (R - bb[1]) / tt.height),
      "base_pivot (%.3f, %.3f)" % (pv[0] / spr.width, pv[1] / spr.height), "art_angle %.3f rad" % math.radians(ang), tt.size)
