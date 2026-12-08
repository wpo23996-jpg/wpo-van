"""Split a one-piece rig leg into thigh / shin / foot so the knee and ankle can bend.
Each piece keeps the full canvas of the source (same pixel coordinates), with a round overlap at every joint.
usage: split_legs.py   (edits SPEC below)"""
import numpy as np
from PIL import Image
D = "assets/kitchen/s/"
# part: (hip, knee, ankle, toe) in image pixels
SPEC = {"rig2_leg_f": ((57, 30), (80, 75), (30, 148), (115, 158)),
        "rig2_leg_b": ((41, 28), (62, 65), (22, 140), (98, 152))}
R = 20.0


def seg_d(px, py, a, b):
    ax, ay = a; bx, by = b
    dx, dy = bx - ax, by - ay
    t = np.clip(((px - ax) * dx + (py - ay) * dy) / (dx * dx + dy * dy), 0, 1)
    return np.hypot(px - ax - t * dx, py - ay - t * dy)


for name, (H, K, A, T) in SPEC.items():
    im = Image.open(D + name + ".png").convert("RGBA")
    a = np.asarray(im).copy()
    yy, xx = np.mgrid[0:a.shape[0], 0:a.shape[1]].astype(float)
    d = np.stack([seg_d(xx, yy, H, K), seg_d(xx, yy, K, A), seg_d(xx, yy, A, T)])
    own = d.argmin(0)
    near = [np.hypot(xx - K[0], yy - K[1]) < R, (np.hypot(xx - K[0], yy - K[1]) < R) | (np.hypot(xx - A[0], yy - A[1]) < R), np.hypot(xx - A[0], yy - A[1]) < R]
    for i, suf in enumerate(["_t", "_s", "_p"]):
        m = (own == i) | near[i]
        o = a.copy(); o[..., 3] = np.where(m, o[..., 3], 0)
        Image.fromarray(o).save(D + name + suf + ".png")
