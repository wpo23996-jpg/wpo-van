#!/usr/bin/env python3
"""8 个甜品英雄的头像：从定稿立绘（/mnt/project-files/zt_dessert/ref_v4/）切出头部，放在 ⑥ 的奶油色果冻方块上。
用法：python3 -I tools/jelly_ui/make_avatars.py <ref_v4 目录> <第七批切图目录> <仓库根目录>
输出 assets/zt/ui/art/avatars/<英雄id>.png（256），并替换旧的人类厨师头像 art/avatar_chef.png、lobby/avatar.png（用 Captain Wobble）。
"""
import os, sys, glob
import numpy as np
from PIL import Image
from scipy import ndimage

ref, cut, root = sys.argv[1:4]
IDS = {"CaptainWobble": "captain_wobble", "Fizzy": "fizzy", "MadameBrulee": "madame_brulee", "JellyJab": "jelly_jab",
       "GrandpaFruitcake": "grandpa_fruitcake", "BrainFreeze": "brain_freeze", "Molten": "molten", "Floss": "floss"}
out = os.path.join(root, "assets/zt/ui/art/avatars")
os.makedirs(out, exist_ok=True)
tile = Image.open(os.path.join(cut, "06/sq_cream.png")).convert("RGBA").resize((256, 256), Image.LANCZOS)


def cut_white(a):
    dark = 765.0 - a.sum(2)
    lab, _ = ndimage.label(dark < 40)
    edge = set(np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))) - {0}
    bg = np.isin(lab, list(edge))
    al = np.where(bg, 0, 255).astype(np.float32)
    al = ndimage.gaussian_filter(al, 1.0)
    rgba = np.dstack([a, al]).astype(np.uint8)
    return rgba, ~bg


for key, hid in IDS.items():
    f = glob.glob(os.path.join(ref, key + "_IMG_*.jpeg"))[0]
    a = np.asarray(Image.open(f).convert("RGB")).astype(np.float32)
    rgba, fg = cut_white(a)
    ys, xs = np.where(fg)
    y0, y1 = ys.min(), ys.max()
    h = y1 - y0
    side = int(h * 0.52)
    top_rows = fg[y0:y0 + int(h * 0.35)]
    cx = int(np.mean(np.where(top_rows)[1]))
    x0 = max(0, cx - side // 2)
    ty = max(0, y0 - int(side * 0.06) + (int(side * 0.16) if hid == "floss" else 0))   # Floss 的脸长在棉花糖下半截
    crop = Image.fromarray(rgba).crop((x0, ty, x0 + side, ty + side))
    head = crop.resize((206, 206), Image.LANCZOS)
    av = tile.copy()
    # 方块的面（不含底边厚度）大约在 16..226，头放在里面偏下，下巴/肩膀被方块底边截住
    mask = Image.new("L", (256, 256), 0)
    inner = Image.new("L", (212, 206), 255)
    mask.paste(inner, (22, 14))
    layer = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    layer.paste(head, (25, 16), head)
    layer.putalpha(Image.fromarray(np.minimum(np.asarray(layer)[..., 3], np.asarray(mask))))
    av.alpha_composite(layer)
    av.save(os.path.join(out, hid + ".png"))
    if hid == "captain_wobble":
        for t, s in (("assets/zt/ui/art/avatar_chef.png", 128), ("assets/zt/ui/lobby/avatar.png", 193)):
            av.resize((s, s), Image.LANCZOS).save(os.path.join(root, t))
            av.save(os.path.join(root, t.replace(".png", "@2x.png")))
print("ok")
