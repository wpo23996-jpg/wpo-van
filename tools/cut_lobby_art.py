#!/usr/bin/env python3
"""Cuts the lobby painting into the pieces the menu uses: the three side tiles, the portrait, the pass banner,
the mode thumbnail and the two currency icons. The blue wall behind each piece is removed by colour, starting
from the edge of the crop, so anything blue inside a piece is kept."""
import os, sys
import numpy as np
from PIL import Image
from scipy import ndimage

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "ui_src", "lobby.jpg")
OUT = os.path.join(HERE, "..", "assets", "zt", "ui", "lobby")
os.makedirs(OUT, exist_ok=True)
im = np.asarray(Image.open(SRC).convert("RGB")).astype(np.int32)
H, W, _ = im.shape
sx, sy = W / 2576.0, H / 1449.0

def cut(name, box, grow=1):
    x0, y0, x1, y1 = [int(round(v * (sx if i % 2 == 0 else sy))) for i, v in enumerate(box)]
    c = im[y0:y1, x0:x1]
    r, g, b = c[..., 0], c[..., 1], c[..., 2]
    wall = (b > 150) & (b - r > 75) & (b - g > 28) & (r < 150)
    lab, n = ndimage.label(wall)
    edge = set(lab[0, :]) | set(lab[-1, :]) | set(lab[:, 0]) | set(lab[:, -1])
    edge.discard(0)
    gone = np.isin(lab, list(edge))
    keep = ~gone
    keep = ndimage.binary_opening(keep, iterations=1)
    lab2, n2 = ndimage.label(keep)
    if n2 > 1:
        sizes = ndimage.sum(keep, lab2, range(1, n2 + 1))
        keep = np.isin(lab2, [i + 1 for i, s in enumerate(sizes) if s > 0.02 * sizes.max()])
    keep = ndimage.binary_fill_holes(keep)
    alpha = ndimage.gaussian_filter(keep.astype(float), 0.8)
    alpha = np.clip((alpha - 0.35) / 0.4, 0, 1)
    out = np.dstack([c, (alpha * 255)]).astype(np.uint8)
    ys, xs = np.nonzero(alpha > 0.05)
    out = out[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    Image.fromarray(out, "RGBA").save(os.path.join(OUT, name))
    print(name, out.shape[1], "x", out.shape[0])

cut("tile_chef.png", (40, 395, 290, 600))
cut("tile_shop.png", (40, 615, 290, 820))
cut("tile_workshop.png", (40, 830, 290, 1035))
cut("avatar.png", (50, 50, 250, 250))
cut("pass_banner.png", (45, 1195, 660, 1410))
cut("mode_thumb.png", (1585, 1205, 2030, 1400))
cut("icon_gear.png", (2385, 60, 2525, 170))

# Mode thumbnails: the middle of each battle target picture, away from the sticks and counters.
for name, src, box in [("thumb_guard.jpg", "target_guard.jpg", (0.2, 0.2, 0.86, 0.7)), ("thumb_cheese.jpg", "target_cheese.jpg", (0.2, 0.16, 0.86, 0.66))]:
    t = Image.open(os.path.join(HERE, "ui_src", src)).convert("RGB")
    w, h = t.size
    t = t.crop((int(box[0] * w), int(box[1] * h), int(box[2] * w), int(box[3] * h))).resize((528, 400), Image.LANCZOS)
    t.save(os.path.join(OUT, name), quality=90)
    print(name, t.size)

# The faint wallpaper that drifts behind the lobby: a pan, a wedge of cheese and a chef's hat, white on clear,
# drawn at four times size and shrunk so the edges are smooth. It tiles in both directions.
from PIL import ImageDraw
S = 4
tile = Image.new("L", (256 * S, 256 * S), 0)
d = ImageDraw.Draw(tile)
def pan(cx, cy, r):
    d.line([(cx + r * 0.6, cy + r * 0.6), (cx + r * 1.9, cy + r * 1.9)], fill=255, width=int(r * 0.42))
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=255)
    d.ellipse([cx - r * 0.7, cy - r * 0.7, cx + r * 0.7, cy + r * 0.7], fill=110)
def cheese(cx, cy, r):
    d.polygon([(cx - r, cy + r * 0.6), (cx + r, cy + r * 0.6), (cx + r, cy - r * 0.1), (cx - r * 0.2, cy - r * 0.75)], fill=255)
    for hx, hy, hr in [(-0.3, 0.2, 0.2), (0.45, 0.25, 0.16), (0.3, -0.15, 0.12)]:
        d.ellipse([cx + (hx - hr) * r, cy + (hy - hr) * r, cx + (hx + hr) * r, cy + (hy + hr) * r], fill=90)
def hat(cx, cy, r):
    for ox, oy, rr in [(-0.6, -0.25, 0.55), (0.0, -0.55, 0.65), (0.6, -0.25, 0.55)]:
        d.ellipse([cx + (ox - rr) * r, cy + (oy - rr) * r, cx + (ox + rr) * r, cy + (oy + rr) * r], fill=255)
    d.rounded_rectangle([cx - r * 0.65, cy - r * 0.1, cx + r * 0.65, cy + r * 0.85], radius=int(r * 0.12), fill=255)
    d.line([(cx - r * 0.6, cy + r * 0.5), (cx + r * 0.6, cy + r * 0.5)], fill=120, width=int(r * 0.1))
pan(62 * S, 58 * S, 26 * S)
cheese(190 * S, 70 * S, 34 * S)
hat(70 * S, 190 * S, 34 * S)
pan(186 * S, 182 * S, 22 * S)
tile = tile.resize((256, 256), Image.LANCZOS)
rgba = Image.merge("RGBA", [Image.new("L", (256, 256), 255)] * 3 + [tile])
rgba.save(os.path.join(OUT, "pattern.png"))
print("pattern.png", rgba.size)
