"""Split an image holding N separate objects on white into N tightly cropped transparent PNGs,
ordered left to right.   usage: cut_parts.py SRC N width OUT1 OUT2 ...
"""
import sys
from collections import deque
from PIL import Image, ImageFilter
import numpy as np

src, n, width = sys.argv[1], int(sys.argv[2]), int(sys.argv[3])
outs = sys.argv[4:4 + n]
im = Image.open(src).convert("RGB")
a = np.asarray(im).astype(int)
h, w = a.shape[:2]
near = (a.min(axis=2) > 232) & ((a.max(axis=2) - a.min(axis=2)) < 16)
bg = np.zeros((h, w), bool)
q = deque([(0, x) for x in range(w)] + [(h - 1, x) for x in range(w)] + [(y, 0) for y in range(h)] + [(y, w - 1) for y in range(h)])
while q:
    y, x = q.popleft()
    if y < 0 or x < 0 or y >= h or x >= w or bg[y, x] or not near[y, x]:
        continue
    bg[y, x] = True
    q.extend(((y + 1, x), (y - 1, x), (y, x + 1), (y, x - 1)))
fg = ~bg
lab = np.zeros((h, w), int)
comps = []
for y0 in range(0, h, 3):
    for x0 in range(0, w, 3):
        if fg[y0, x0] and lab[y0, x0] == 0:
            cur = len(comps) + 1
            pts = 0
            q = deque([(y0, x0)])
            lab[y0, x0] = cur
            while q:
                y, x = q.popleft()
                pts += 1
                for ny, nx in ((y + 1, x), (y - 1, x), (y, x + 1), (y, x - 1)):
                    if 0 <= ny < h and 0 <= nx < w and fg[ny, nx] and lab[ny, nx] == 0:
                        lab[ny, nx] = cur
                        q.append((ny, nx))
            comps.append((pts, cur))
keep = sorted(sorted(comps, reverse=True)[:n], key=lambda c: np.where(lab == c[1])[1].mean())
for (_, c), out in zip(keep, outs):
    m = lab == c
    ys, xs = np.where(m)
    y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
    alpha = Image.fromarray((m[y0:y1, x0:x1] * 255).astype("uint8")).filter(ImageFilter.MinFilter(3)).filter(ImageFilter.GaussianBlur(0.8))
    piece = im.crop((x0, y0, x1, y1)).convert("RGBA")
    piece.putalpha(alpha)
    k = width / piece.width
    piece.resize((width, max(1, round(piece.height * k))), Image.LANCZOS).save(out)
    print(out, piece.size)
