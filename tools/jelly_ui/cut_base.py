#!/usr/bin/env python3
"""把用户用 Gemini 出的「UI 基准图」（9 件：黄/蓝按钮、红叉、深紫/奶油面板、绿按钮、粉六边、币、宝石）
切成游戏用的透明 PNG，放到 assets/zt/ui/jelly/。
用法：python3 -I tools/jelly_ui/cut_base.py <基准图.jpg> <仓库根目录>
- 白底去掉：从图边缘连通的近白色算背景；描边外沿的半白像素按“梅子色描边 + 白底”反算透明度，边缘不会留白边。
- 按钮按 3 种高度（48/72/96 像素）各存一份，游戏按按钮实际高度挑，九宫格圆角不会被压坏。
- 红、紫、灰按钮基准图里没有：先用蓝按钮换色顶着（只动颜色，不动形状和高光），等用户出 ⑥ 再换成正式图。
"""
import sys, colorsys
import numpy as np
from PIL import Image
from scipy import ndimage

src, root = sys.argv[1], sys.argv[2]
out = root + "/assets/zt/ui/jelly/"
import os
os.makedirs(out, exist_ok=True)
im = Image.open(src).convert("RGB")
a = np.asarray(im).astype(np.float32)
dark = 765.0 - a.sum(2)
near = dark < 60
lab, _ = ndimage.label(near)
edge = set(np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))) - {0}
bg = np.isin(lab, list(edge))
ol, _ = ndimage.label(~bg)
boxes = []
for i, s in enumerate(ndimage.find_objects(ol)):
    h = s[0].stop - s[0].start
    w = s[1].stop - s[1].start
    if h * w > 20000:
        boxes.append((s[0].start, s[1].start, s[0].stop, s[1].stop, i + 1))
boxes.sort(key=lambda t: (round(t[0] / (a.shape[0] / 5.0)), t[1]))
assert len(boxes) == 9, "基准图应该正好 9 件，实际 %d 件" % len(boxes)
names = ["btn_yellow", "btn_blue", "btn_close", "panel_dark", "panel_cream", "btn_green", "hex_pink", "coin", "gem"]
# 边缘（贴着白底的几圈像素）：颜色取离它最近的“实心”像素（第二版起描边是各自同色系深色，影子是浅色，
# 不能再统一当梅子色），透明度按“这个颜色混了多少白”反算，描边外沿和软影子边都不会留白边。
near_bg = ndimage.binary_dilation(bg, iterations=4)
solid = ~near_bg
_, (iy, ix) = ndimage.distance_transform_edt(~solid, return_indices=True)
ref = a[iy, ix]
rgba = np.zeros((a.shape[0], a.shape[1], 4), np.float32)
rgba[..., :3] = a
rgba[..., 3] = 255
edge_px = near_bg
ref_dark = np.maximum(765.0 - ref.sum(2), 30.0)
alpha = np.clip(dark / ref_dark, 0, 1)
rgba[edge_px, :3] = ref[edge_px]
rgba[edge_px, 3] = alpha[edge_px] * 255
pieces = {}
for (y0, x0, y1, x1, _), n in zip(boxes, names):
    pad = 4
    crop = rgba[max(0, y0 - pad):y1 + pad, max(0, x0 - pad):x1 + pad].copy()
    # 第二版起每件下面有一块浅色软影子（画在白底上所以是浅的）。放到蓝色大厅上浅影子像一圈白光，
    # 所以把描边外面的影子换成半透明的深色（同色系压暗），深浅按原来混了多少白来定。
    lum = crop[..., :3].sum(2) / 765.0
    fg = crop[..., 3] > 200
    thr = min(0.62, float(np.percentile(lum[fg], 4)) + 0.14)   # 描边是每件最深的一圈（亮色件的描边也比较亮）
    ring = (lum < thr) & fg
    body = ndimage.binary_fill_holes(ndimage.binary_closing(ring, iterations=2))
    shadow = (crop[..., 3] > 0) & ~ndimage.binary_dilation(body, iterations=1)
    if shadow.any():
        sd = np.clip((1.0 - lum) / 0.22, 0, 1)   # 越接近白越透明
        crop[shadow, :3] = crop[shadow, :3] * 0.25
        crop[shadow, 3] = np.minimum(crop[shadow, 3], sd[shadow] * 150)
    pieces[n] = Image.fromarray(crop.astype(np.uint8), "RGBA")


def recolor(img, hue, sat_mul=1.0, val_mul=1.0):
    arr = np.asarray(img).astype(np.float32) / 255.0
    out_a = arr.copy()
    h, w = arr.shape[:2]
    for y in range(h):
        for x in range(w):
            r, g, b, al = arr[y, x]
            if al < 0.05:
                continue
            hh, ss, vv = colorsys.rgb_to_hsv(r, g, b)
            if vv < 0.35:   # 描边不动
                continue
            if ss < 0.12:   # 白色高光不动
                continue
            nr, ng, nb = colorsys.hsv_to_rgb(hue, min(1, ss * sat_mul), min(1, vv * val_mul))
            out_a[y, x, :3] = (nr, ng, nb)
    return Image.fromarray((out_a * 255).astype(np.uint8), "RGBA")


blue_small = pieces["btn_blue"]   # 用原尺寸换色（以前缩一半是为了快；现在要出 @2x 高清图，缩一半就不够清楚了）
pieces["btn_red"] = recolor(blue_small, 352 / 360.0, 1.0, 1.0)
pieces["btn_purple"] = recolor(blue_small, 262 / 360.0, 0.85, 1.0)
pieces["btn_slate"] = recolor(blue_small, 268 / 360.0, 0.45, 0.62)

# 高清：手机上界面是按 1280x720 设计再放大的（iPhone 12 约 1.6 倍，Pro Max/iPad 约 2 倍），
# 所以每张图再存一份两倍像素的「名字@2x.png」。游戏里 ZtGfx 会自动换成 @2x，按原尺寸显示（scripts/zt_gfx.gd）。
# 原图不够大（不到目标的 1.2 倍）就不出 @2x，免得假高清；够大但不到两倍时按原图能给的最大尺寸存。
def save2(img, w, h, path):
    img.resize((max(1, w), h), Image.LANCZOS).save(path + ".png")
    if img.width >= w * 1.2 and img.height >= h * 1.2:
        w2, h2 = min(img.width, w * 2), min(img.height, h * 2)
        img.resize((w2, h2), Image.LANCZOS).save(path + "@2x.png")
    elif os.path.exists(path + "@2x.png"):
        os.remove(path + "@2x.png")


for n, img in pieces.items():
    if n.startswith("btn_") and n != "btn_close":
        for hgt in (48, 72, 96):
            k = hgt / img.height
            save2(img, round(img.width * k), hgt, out + "%s_%d" % (n, hgt))
    elif n.startswith("panel_"):
        k = 0.8
        save2(img, round(img.width * k), round(img.height * k), out + n)
    else:
        t = img.copy()
        t.thumbnail((160, 160), Image.LANCZOS)
        save2(img, t.width, t.height, out + n)
print("ok", sorted(os.listdir(out)))
