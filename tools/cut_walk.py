"""Split a walk-cycle strip (N poses in a row on white) into N aligned transparent frames.

usage: cut_walk.py SHEET OUT_PREFIX N [height] [mass|base] [rows]
Frames share one canvas: feet on the bottom edge, centre of mass on the vertical midline,
one common scale, so the character does not jitter when the frames are played.
"""
import sys
from collections import deque
from PIL import Image, ImageFilter
import numpy as np

sheet, prefix, n = sys.argv[1], sys.argv[2], int(sys.argv[3])
target = int(sys.argv[4]) if len(sys.argv) > 4 else 260   # 0 keeps the source size
anchor = sys.argv[5] if len(sys.argv) > 5 else "mass"      # "base": line frames up on their lower third (machines whose top moves)
im = Image.open(sheet).convert("RGB")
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
# drawn ground shadows: pale grey smudges under the feet. The game casts its own shadow.
rows = np.where(fg.any(axis=1))[0]
if len(rows):
    cut = rows.max() - int((rows.max() - rows.min()) * 0.13)
    pale = (a.min(axis=2) > 150) & ((a.max(axis=2) - a.min(axis=2)) < 26)
    pale[:cut] = False
    fg &= ~pale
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
rows_n = int(sys.argv[6]) if len(sys.argv) > 6 else 1     # strips laid out on several rows read row by row
def _key(c):
    ys_, xs_ = np.where(lab == c[1])
    return (int(ys_.mean() / (h / rows_n)), xs_.mean())
keep = sorted(sorted(comps, reverse=True)[:n], key=_key)
parts = []
for _, c in keep:
    m = lab == c
    ys, xs = np.where(m)
    y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
    alpha = Image.fromarray((m[y0:y1, x0:x1] * 255).astype("uint8")).filter(ImageFilter.MinFilter(3)).filter(ImageFilter.GaussianBlur(0.8))
    piece = im.crop((x0, y0, x1, y1)).convert("RGBA")
    piece.putalpha(alpha)
    cx = xs.mean() - x0
    if anchor == "base":
        low = ys > y1 - (y1 - y0) * 0.33
        cx = xs[low].mean() - x0
    parts.append((piece, cx))
k = target / max(p.height for p, _ in parts) if target > 0 else 1.0
left = max(cx for _, cx in parts) * k
right = max(p.width - cx for p, cx in parts) * k
cw, ch = int(left + right) + 4, max(1, round(max(p.height for p, _ in parts) * k))
for i, (p, cx) in enumerate(parts):
    p2 = p.resize((max(1, round(p.width * k)), max(1, round(p.height * k))), Image.LANCZOS)
    canvas = Image.new("RGBA", (cw, ch), (0, 0, 0, 0))
    canvas.alpha_composite(p2, (int(left - cx * k) + 2, ch - p2.height))
    canvas.save("%s%d.png" % (prefix, i))
print(prefix, n, (cw, ch))
