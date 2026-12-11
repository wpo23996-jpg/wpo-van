#!/usr/bin/env python3
"""第四批用户出的图（2026-12-12）：开场徽章、中英文 logo、7 个模式六边形徽章，切成游戏用图。
用法：python3 -I tools/jelly_ui/cut_batch4.py <原图目录> <仓库根目录>
原图目录里要有：开场徽章.jpg、logo_英文.jpg、logo_中文.jpg、七个模式徽章.jpg（/mnt/project-files/zt_jelly_ui/第四批_新图/原图/）
- 白底去掉的做法同 cut_base.py：边缘连通的近白色是背景，贴边几圈按“混了多少白”反算透明度，
  画在白底上的浅色软影子换成半透明深色（放到深色/蓝色背景上不会变成一圈白光）。
- 开场徽章：背景统一成开机底色 #05061B（和 project.godot 的 boot_splash/bg_color 一致），
  放进 2600x1200 的画布（和原 splash_boot.png 同尺寸，iOS 启动图和开场都用这张）。
"""
import os
import sys
import numpy as np
from PIL import Image
from scipy import ndimage

src, root = sys.argv[1], sys.argv[2]


def cut_white(path):
    a = np.asarray(Image.open(path).convert("RGB")).astype(np.float32)
    dark = 765.0 - a.sum(2)
    lab, _ = ndimage.label(dark < 60)
    edge = set(np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))) - {0}
    bg = np.isin(lab, list(edge))
    near_bg = ndimage.binary_dilation(bg, iterations=4)
    _, (iy, ix) = ndimage.distance_transform_edt(near_bg, return_indices=True)
    ref = a[iy, ix]
    rgba = np.zeros(a.shape[:2] + (4,), np.float32)
    rgba[..., :3] = a
    rgba[..., 3] = 255
    alpha = np.clip(dark / np.maximum(765.0 - ref.sum(2), 30.0), 0, 1)
    rgba[near_bg, :3] = ref[near_bg]
    rgba[near_bg, 3] = alpha[near_bg] * 255
    return rgba, bg


def darken_shadow(crop):
    lum = crop[..., :3].sum(2) / 765.0
    fg = crop[..., 3] > 200
    if not fg.any():
        return crop
    thr = min(0.62, float(np.percentile(lum[fg], 4)) + 0.14)
    ring = (lum < thr) & fg
    body = ndimage.binary_fill_holes(ndimage.binary_closing(ring, iterations=2))
    shadow = (crop[..., 3] > 0) & ~ndimage.binary_dilation(body, iterations=1)
    if shadow.any():
        sd = np.clip((1.0 - lum) / 0.22, 0, 1)
        crop[shadow, :3] = crop[shadow, :3] * 0.25
        crop[shadow, 3] = np.minimum(crop[shadow, 3], sd[shadow] * 150)
    return crop


def bbox(mask):
    ys, xs = np.where(mask)
    return ys.min(), xs.min(), ys.max() + 1, xs.max() + 1


def fit(img, w, h):
    """等比缩进 w x h 透明画布，居中。"""
    t = img.copy()
    t.thumbnail((w, h), Image.LANCZOS)
    c = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    c.alpha_composite(t, ((w - t.width) // 2, (h - t.height) // 2))
    return c


# 1) logo：英文版是主 logo（外语界面都用它），中文版给简中/繁中界面
art = root + "/assets/zt/ui/art/"
for fn, name in (("logo_英文.jpg", "logo.png"), ("logo_中文.jpg", "logo_zh.png")):
    rgba, bg = cut_white(os.path.join(src, fn))
    y0, x0, y1, x1 = bbox(~bg)
    p = 6
    crop = darken_shadow(rgba[max(0, y0 - p):y1 + p, max(0, x0 - p):x1 + p].copy())
    img = Image.fromarray(crop.astype(np.uint8), "RGBA")
    fit(img, 1680, 840).save(art + name)
    print(name, img.size)

# 2) 7 个模式徽章：按列切开，顺序和提示词一致
rgba, bg = cut_white(os.path.join(src, "七个模式徽章.jpg"))
ol, n = ndimage.label(~bg)
objs = []
for i, s in enumerate(ndimage.find_objects(ol)):
    hh = s[0].stop - s[0].start
    ww = s[1].stop - s[1].start
    if hh * ww > 20000:
        objs.append((s[1].start, s[0].start, s[1].stop, s[0].stop))
objs.sort()
assert len(objs) == 7, "应该正好 7 个徽章，实际 %d 个" % len(objs)
ids = ["guard", "cheese", "soccer", "stew", "brew", "ratking", "swap"]   # 布丁/糖果/足球/盘子布丁/漩涡/王冠/箭头
ui = root + "/assets/zt/ui/"
for (x0, y0, x1, y1), mid in zip(objs, ids):
    p = 4
    crop = darken_shadow(rgba[max(0, y0 - p):y1 + p, max(0, x0 - p):x1 + p].copy())
    img = Image.fromarray(crop.astype(np.uint8), "RGBA")
    fit(img, 160, 160).save(ui + "hex_%s.png" % mid)
    fit(img, 320, 320).save(ui + "hex_%s@2x.png" % mid)
    print("hex_" + mid, img.size)

# 3) 开场徽章：背景压成开机底色，放进 2600x1200
BOOT = np.array([5, 6, 27], np.float32)
a = np.asarray(Image.open(os.path.join(src, "开场徽章.jpg")).convert("RGB")).astype(np.float32)
d = np.abs(a - BOOT).sum(2)
lab, _ = ndimage.label(d < 40)
edge = set(np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))) - {0}
bgm = np.isin(lab, list(edge))
soft = ndimage.gaussian_filter(bgm.astype(np.float32), 1.2)   # 徽章边缘柔一点过渡，不留硬锯齿
a = a * (1 - soft[..., None]) + BOOT * soft[..., None]
y0, x0, y1, x1 = bbox(~bgm)
badge = Image.fromarray(a.astype(np.uint8), "RGB").crop((x0 - 40, y0 - 40, x1 + 40, y1 + 40))
W, H = 2600, 1200
k = (H * 0.62) / badge.height   # 徽章约占画面高 6 成（原提示词要求一半左右，开场再放大一点更醒目）
badge = badge.resize((round(badge.width * k), round(badge.height * k)), Image.LANCZOS)
c = Image.new("RGB", (W, H), tuple(int(v) for v in BOOT))
c.paste(badge, ((W - badge.width) // 2, (H - badge.height) // 2))
c.save(root + "/assets/zt/shell/splash_boot.png")
print("splash_boot", c.size, badge.size)
