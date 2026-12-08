"""Cut a parts sheet (one assembled figure on the left, loose body parts on the right, white background)
into one transparent PNG per part.   usage: rig_parts.py SHEET OUT_PREFIX [rat|cat]
Parts are named by where they sit on the sheet; sizes are printed in sheet pixels.
"""
import sys
from collections import deque
from PIL import Image, ImageFilter
import numpy as np

# rough centre of each part on the sheet, as a fraction of its width and height
LAYOUTS = {
    "rat": {"ref": (0.17, 0.5), "torso": (0.51, 0.27), "head": (0.79, 0.22), "arm_f": (0.43, 0.59), "arm_b": (0.59, 0.59),
            "tail": (0.80, 0.61), "leg_f": (0.43, 0.85), "leg_b": (0.57, 0.85), "spear": (0.81, 0.85)},
    "rat2": {"ref": (0.17, 0.55), "head": (0.52, 0.20), "arm_f": (0.75, 0.24), "arm_b": (0.90, 0.24), "torso": (0.47, 0.58),
             "leg_f": (0.71, 0.60), "leg_b": (0.88, 0.60), "tail": (0.48, 0.88), "spear": (0.80, 0.89)},
    "cat2": {"ref": (0.14, 0.45), "head": (0.49, 0.20), "arm_f": (0.73, 0.24), "arm_b": (0.89, 0.23), "torso": (0.47, 0.60),
             "leg_f": (0.68, 0.60), "leg_b": (0.85, 0.60), "tail": (0.36, 0.87), "pin": (0.63, 0.90), "lid": (0.88, 0.87)},
    "rat3": {"ref": (0.17, 0.50), "head": (0.50, 0.20), "arm_f": (0.75, 0.24), "arm_b": (0.90, 0.23), "torso": (0.47, 0.57),
             "leg_f": (0.69, 0.58), "leg_b": (0.87, 0.58), "tail": (0.37, 0.88), "knife": (0.64, 0.87), "board": (0.88, 0.87)},
    "rat4": {"ref": (0.2, 0.52), "head": (0.57, 0.19), "arm_f": (0.775, 0.25), "arm_b": (0.915, 0.25), "torso": (0.56, 0.58),
             "leg_f": (0.775, 0.57), "leg_b": (0.915, 0.57), "tail": (0.54, 0.88), "pan": (0.83, 0.86)},
    "rat5": {"ref": (0.2, 0.5), "head": (0.57, 0.17), "arm_f": (0.775, 0.2), "arm_b": (0.915, 0.2), "torso": (0.55, 0.56),
             "leg_f": (0.77, 0.52), "leg_b": (0.91, 0.52), "tail": (0.51, 0.87), "bomb": (0.83, 0.82)},
    "cat": {"ref": (0.14, 0.52), "head": (0.39, 0.30), "torso": (0.63, 0.36), "arm_f": (0.795, 0.36), "arm_b": (0.92, 0.36),
            "leg_f": (0.34, 0.75), "leg_b": (0.46, 0.75), "tail": (0.59, 0.75), "pin": (0.75, 0.77), "lid": (0.91, 0.77)},
}
WHERE = LAYOUTS[sys.argv[3] if len(sys.argv) > 3 else "rat"]
sheet, prefix = sys.argv[1], sys.argv[2]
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
lab = np.zeros((h, w), int)
comps = []
for y0 in range(0, h, 3):
    for x0 in range(0, w, 3):
        if fg[y0, x0] and lab[y0, x0] == 0:
            cur = len(comps) + 1
            n = 0
            q = deque([(y0, x0)])
            lab[y0, x0] = cur
            while q:
                y, x = q.popleft()
                n += 1
                for ny, nx in ((y + 1, x), (y - 1, x), (y, x + 1), (y, x - 1)):
                    if 0 <= ny < h and 0 <= nx < w and fg[ny, nx] and lab[ny, nx] == 0:
                        lab[ny, nx] = cur
                        q.append((ny, nx))
            comps.append((n, cur))
big = [c for n, c in sorted(comps, reverse=True)[:len(WHERE)]]
boxes = {}
for c in big:
    ys, xs = np.where(lab == c)
    boxes[c] = (xs.min(), ys.min(), xs.max() + 1, ys.max() + 1)
used = set()
for name, (fx, fy) in WHERE.items():
    best = min((c for c in big if c not in used), key=lambda c: ((boxes[c][0] + boxes[c][2]) / 2 - fx * w) ** 2 + ((boxes[c][1] + boxes[c][3]) / 2 - fy * h) ** 2)
    used.add(best)
    x0, y0, x1, y1 = boxes[best]
    m = lab[y0:y1, x0:x1] == best
    alpha = Image.fromarray((m * 255).astype("uint8")).filter(ImageFilter.MinFilter(3)).filter(ImageFilter.GaussianBlur(0.8))
    piece = im.crop((x0, y0, x1, y1)).convert("RGBA")
    piece.putalpha(alpha)
    piece = piece.resize((piece.width // 2, piece.height // 2), Image.LANCZOS)
    piece.save("%s%s.png" % (prefix, name))
    print(name, "bbox", (x0, y0, x1, y1), "size", (x1 - x0, y1 - y0))
