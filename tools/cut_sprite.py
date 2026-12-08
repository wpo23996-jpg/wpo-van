"""Cut a character drawn on a plain white background into a transparent, cropped PNG.

usage: cut_sprite.py SRC DST [max_side] [min_hole_fraction]
The background is removed by flood fill from the image border, so white areas
enclosed by the character's outline (eyes, teeth, labels) are kept; only large
pure-white pockets are treated as see-through holes.
"""
import sys
from collections import deque
from PIL import Image, ImageFilter
import numpy as np

src, dst = sys.argv[1], sys.argv[2]
side = int(sys.argv[3]) if len(sys.argv) > 3 else 320
hole = float(sys.argv[4]) if len(sys.argv) > 4 else 0.003
im = Image.open(src).convert("RGB")
a = np.asarray(im).astype(int)
h, w = a.shape[:2]
near = (a.min(axis=2) > 232) & ((a.max(axis=2) - a.min(axis=2)) < 16)
bg = np.zeros((h, w), bool)
q = deque()
for x in range(w):
    q.append((0, x)); q.append((h - 1, x))
for y in range(h):
    q.append((y, 0)); q.append((y, w - 1))
while q:
    y, x = q.popleft()
    if y < 0 or x < 0 or y >= h or x >= w or bg[y, x] or not near[y, x]:
        continue
    bg[y, x] = True
    q.extend(((y + 1, x), (y - 1, x), (y, x + 1), (y, x - 1)))
# holes: big, pure-white pockets the outline encloses (between legs, inside a handle)
pure = (a.min(axis=2) > 246) & ~bg
seen = np.zeros((h, w), bool)
for y0 in range(0, h, 4):
    for x0 in range(0, w, 4):
        if pure[y0, x0] and not seen[y0, x0]:
            comp = []
            q = deque([(y0, x0)])
            seen[y0, x0] = True
            while q:
                y, x = q.popleft()
                comp.append((y, x))
                for ny, nx in ((y + 1, x), (y - 1, x), (y, x + 1), (y, x - 1)):
                    if 0 <= ny < h and 0 <= nx < w and pure[ny, nx] and not seen[ny, nx]:
                        seen[ny, nx] = True
                        q.append((ny, nx))
            if len(comp) > h * w * hole:
                for y, x in comp:
                    bg[y, x] = True
# keep only the biggest connected piece: crops from a sheet carry bits of their neighbours
fgm = ~bg
lab = np.zeros((h, w), int)
best, best_n, cur = 0, 0, 0
for y0 in range(0, h, 3):
    for x0 in range(0, w, 3):
        if fgm[y0, x0] and lab[y0, x0] == 0:
            cur += 1
            n = 0
            q = deque([(y0, x0)])
            lab[y0, x0] = cur
            while q:
                y, x = q.popleft()
                n += 1
                for ny, nx in ((y + 1, x), (y - 1, x), (y, x + 1), (y, x - 1)):
                    if 0 <= ny < h and 0 <= nx < w and fgm[ny, nx] and lab[ny, nx] == 0:
                        lab[ny, nx] = cur
                        q.append((ny, nx))
            if n > best_n:
                best, best_n = cur, n
bg = lab != best
alpha = Image.fromarray(((~bg) * 255).astype("uint8")).filter(ImageFilter.MinFilter(3)).filter(ImageFilter.GaussianBlur(0.8))
out = im.convert("RGBA")
out.putalpha(alpha)
box = alpha.point(lambda v: 255 if v > 40 else 0).getbbox()
out = out.crop(box)
k = side / max(out.size)
out = out.resize((max(1, round(out.width * k)), max(1, round(out.height * k))), Image.LANCZOS)
out.save(dst)
print(dst, out.size)
