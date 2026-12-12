#!/usr/bin/env python3
"""第七批（Muse 指挥 Gemini 出的 15 张，2026-12-12）切图：白底整张 -> 每件一张透明 PNG。
用法：python3 -I tools/jelly_ui/cut_batch7.py <原图目录> <输出目录>
- 每张原图按“行”从左到右数件，件数和下面 NAMES 对不上就报错（防止 Gemini 多画/少画一件时切错名字）。
- 去白底、贴边反算透明度、浅色软影子压成半透明深色，做法同 cut_base.py / cut_batch4.py
  （Muse 自己切的版本把浅影子留成不透明浅色，放到深色界面上是一圈白光，所以不用它的，重切）。
- 圆环（攻击/大招外圈、头像框）中间的白洞也挖空。
"""
import os
import sys
import numpy as np
from PIL import Image
from scipy import ndimage

NAMES = {
    "06_按钮补全": ["btn_purple", "btn_grey", "sq_cream", "sq_dark", "btn_left", "btn_right", "btn_home", "btn_plus"],
    "07_面板零件": ["ribbon_yellow", "tab_on", "tab_off", "switch_on", "switch_off", "bar_track", "bar_fill_pink", "input_box", "row_cream", "row_dark"],
    "08_顶栏和货币": ["coins3", "gems3", "trophy", "level_hex", "avatar_frame", "plus_small", "alert", "signal"],
    "09_大厅10个图标": ["news", "heroes", "shop", "workshop", "gift", "rank", "friends", "club", "chat", "settings"],
    "11_通行证": ["pass_shield", "pass_pill", "pass_slot", "gift_purple", "gift_pink", "gift_gold", "lock"],
    "14_战斗按键": ["joy_base", "joy_knob", "atk_ring", "atk_btn", "ult_ring", "ult_btn"],
    "15_战斗顶部和结算牌": ["score_board", "hp_frame", "heart", "candy", "ribbon_win", "ribbon_draw", "ribbon_lose"],
    "17_商店": ["gems_small", "gems_bag", "gems_tray", "coins_stack", "coins_pile", "coins_pot", "gift_daily", "blind_box"],
    "18_工坊炮塔": ["turret_chili", "turret_catapult", "turret_honey", "icon_honey", "icon_chili"],
    "19_大锅食材": ["carrot", "marshmallow", "chili", "garlic", "honey", "ice", "lettuce", "mushroom"],
    "20_回放按钮和情报本": ["play", "pause", "back", "replay", "book"],
}
HOLES = {"atk_ring", "ult_ring", "avatar_frame"}


def cut_white(a, holes=False):
    dark = 765.0 - a.sum(2)
    lab, n = ndimage.label(dark < 60)
    edge = set(np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))) - {0}
    if holes:   # 中间的大白洞也算背景
        sizes = ndimage.sum(np.ones_like(dark), lab, range(1, n + 1))
        for i, s in enumerate(sizes):
            if s > 0.03 * dark.size:
                edge.add(i + 1)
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
    rgba[bg & (alpha < 0.02)] = 0
    return rgba


def darken_shadow(crop):
    """白底上的浅色软影子（灰/淡紫、不饱和）从背景一路连过来；按连通找，不碰物体本身
    （白色图标的身体被描边隔开，不会被当成影子）。找到的影子换成半透明深色。"""
    rgb = crop[..., :3]
    lum = rgb.sum(2) / 765.0
    chroma = rgb.max(2) - rgb.min(2)
    pale = (((lum > 0.66) & (chroma < 48)) | ((lum > 0.76) & (chroma < 95))) & (crop[..., 3] > 0)
    seed = crop[..., 3] < 250
    lab, n = ndimage.label(pale | (crop[..., 3] == 0))
    keep = set(np.unique(lab[seed])) - {0}
    shadow = np.isin(lab, list(keep)) & (crop[..., 3] > 0)
    if shadow.any():
        sd = np.clip((1.0 - lum) / 0.22, 0, 1)
        crop[shadow, :3] = rgb[shadow] * 0.25
        crop[shadow, 3] = np.minimum(crop[shadow, 3], sd[shadow] * 150)
    return crop


def main(src, dst):
    for sheet, names in NAMES.items():
        p = os.path.join(src, sheet + ".png")
        a = np.asarray(Image.open(p).convert("RGB")).astype(np.float32)
        fgm = (765.0 - a.sum(2)) > 24
        lab, _ = ndimage.label(ndimage.binary_dilation(fgm, iterations=18))
        boxes = []
        for s in ndimage.find_objects(lab):
            h, w = s[0].stop - s[0].start, s[1].stop - s[1].start
            if h * w > 12000 and h > 60 and w > 60:
                boxes.append([s[0].start, s[1].start, s[0].stop, s[1].stop])
        boxes.sort(key=lambda b: (b[0] + b[2]) / 2)
        rows, cur = [], []
        for b in boxes:
            if cur and (b[0] + b[2]) / 2 - (cur[-1][0] + cur[-1][2]) / 2 > a.shape[0] * 0.15:
                rows.append(cur)
                cur = []
            cur.append(b)
        rows.append(cur)
        order = [b for r in rows for b in sorted(r, key=lambda b: b[1])]
        assert len(order) == len(names), "%s 应 %d 件，实际 %d" % (sheet, len(names), len(order))
        od = os.path.join(dst, sheet[:2])
        os.makedirs(od, exist_ok=True)
        for (y0, x0, y1, x1), n in zip(order, names):
            pad = 6
            sub = a[max(0, y0 - pad):y1 + pad, max(0, x0 - pad):x1 + pad]
            crop = darken_shadow(cut_white(sub, n in HOLES))
            al = crop[..., 3] > 8
            ys, xs = np.where(al)
            crop = crop[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
            Image.fromarray(crop.astype(np.uint8), "RGBA").save(os.path.join(od, n + ".png"))
        print(sheet, "ok", len(order))


main(sys.argv[1], sys.argv[2])
