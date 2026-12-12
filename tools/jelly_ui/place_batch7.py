#!/usr/bin/env python3
"""第七批切好的图（cut_batch7.py 输出）按“同名同尺寸”换进游戏：旧图是多大，新图就等比放进同样大小的透明画布居中，
另存一张两倍的 @2x（手机上自动用高清的，见 scripts/zt_gfx.gd）。这样界面代码里的位置和大小都不用动。
用法：python3 -I tools/jelly_ui/place_batch7.py <切图目录> <原图目录> <仓库根目录>
"""
import os
import sys
import numpy as np
from PIL import Image
from scipy import ndimage

cut, raw, root = sys.argv[1], sys.argv[2], sys.argv[3]
UI = os.path.join(root, "assets/zt/ui/")

MAP = {
    # 大厅左右两列、顶栏
    "lobby_c/chef_hat.png": "09/heroes", "lobby_c/shop_stall.png": "09/shop", "lobby_c/tools.png": "09/workshop",
    "lobby_c/trophy.png": "09/rank", "lobby_c/gear.png": "09/settings", "lobby_c/chest_pink.png": "09/gift",
    "icons/friends.png": "09/friends", "icons/club.png": "09/club", "icons/chat.png": "09/chat",
    "lobby_c/person.png": "09/friends", "lobby_c/row_badge.png": "09/club",
    "lobby_c/red_dot.png": "08/alert", "lobby_c/coin.png": "08/coins3", "lobby_c/gem.png": "08/gems3",
    "lobby_c/gem_b.png": "08/gems3", "lobby_c/plus_green.png": "08/plus_small", "lobby_c/coin_stack.png": "17/coins_stack",
    "lobby_c/trophy_small.png": "08/trophy", "lobby_c/lv_hex.png": "08/level_hex",
    "lobby_c/medal.png": "11/pass_shield", "lobby_c/pass_badge.png": "11/pass_shield", "lobby_c/rank_badge.png": "11/pass_shield",
    # 通行证奖励格
    "lobby_c/cheese.png": "08/coins3", "lobby_c/chest.png": "11/gift_gold", "lobby_c/chest_gray.png": "11/gift_purple",
    "lobby_c/gems_pink.png": "17/gems_small", "lobby_c/gift.png": "11/gift_pink", "lobby_c/sack.png": "17/gems_bag",
    "lobby_c/hat_white.png": "09/heroes", "lobby_c/hat_cream.png": "09/heroes",
    # 货币小图标、商店
    "art/icon_cheese.png": "08/coins3", "art/icon_gem.png": "08/gems3", "art/icon_hat.png": "09/heroes",
    "art/cheese_1.png": "17/coins_stack", "art/cheese_2.png": "17/coins_pile",
    "art/gem_1.png": "17/gems_small", "art/gem_2.png": "17/gems_bag", "art/gem_3.png": "17/gems_tray",
    "art/mystery_box.png": "17/blind_box", "art/shop_chest.png": "17/gift_daily",
    # 工坊炮塔
    "art/art_chili.png": "18/turret_chili", "art/art_honey.png": "18/turret_honey", "art/art_meat.png": "18/turret_catapult",
    "art/combo_chili.png": "18/icon_chili", "art/combo_honey.png": "18/icon_honey",
    "opt_chili.png": "18/turret_chili", "opt_honey.png": "18/turret_honey", "opt_meat.png": "18/turret_catapult",
    # 战斗
    "btn_joy_bg.png": "14/joy_base", "btn_joy_knob.png": "14/joy_knob", "btn_atk_bg.png": "14/atk_ring",
    "btn_atk_knob.png": "14/atk_btn", "btn_ult_bg.png": "14/ult_ring", "btn_ult_knob.png": "14/ult_btn",
    "heart.png": "15/heart", "cheese.png": "15/candy",
    # 大锅食材（奶酪 -> 棉花糖）
    "brew/ing_carrot.png": "19/carrot", "brew/ing_cheese.png": "19/marshmallow", "brew/ing_chili.png": "19/chili",
    "brew/ing_garlic.png": "19/garlic", "brew/ing_honey.png": "19/honey", "brew/ing_ice.png": "19/ice",
    "brew/ing_lettuce.png": "19/lettuce", "brew/ing_mushroom.png": "19/mushroom",
    # 回放
    "replay/play.png": "20/play", "replay/pause.png": "20/pause", "replay/back.png": "20/back", "replay/replay.png": "20/replay",
}
# 新文件（旧版没有）：[切图, 宽, 高]
NEW = {"art/icon_candy.png": ["15/candy", 128, 110]}


def fit(img, w, h):
    t = img.copy()
    k = min(w / t.width, h / t.height)
    t = t.resize((max(1, round(t.width * k)), max(1, round(t.height * k))), Image.LANCZOS)
    c = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    c.paste(t, ((w - t.width) // 2, (h - t.height) // 2))
    return c


def place(dst, src, w, h):
    img = Image.open(os.path.join(cut, src + ".png")).convert("RGBA")
    fit(img, w, h).save(dst)
    base, ext = os.path.splitext(dst)
    hp = base + "@2x" + ext
    if img.width >= w * 1.2 or img.height >= h * 1.2:
        fit(img, w * 2, h * 2).save(hp)
    elif os.path.exists(hp):
        os.remove(hp)


for t, s in MAP.items():
    p = UI + t
    w, h = Image.open(p).size
    place(p, s, w, h)
for t, (s, w, h) in NEW.items():
    place(UI + t, s, w, h)
place(UI + "evo/news_icon.png", "09/news", 320, 320)

# 紫色、灰色按钮：以前是蓝按钮换色顶替，现在有正式图（两头圆的胶囊），按 48/72/96 三档高度存
for kind, src in {"purple": "06/btn_purple", "slate": "06/btn_grey"}.items():
    img = Image.open(os.path.join(cut, src + ".png")).convert("RGBA")
    for hgt in (48, 72, 96):
        w = round(img.width * hgt / img.height)
        place(UI + "jelly/btn_%s_%d.png" % (kind, hgt), src, w, hgt)
# 大厅左右小块（情报/厨师/商店/工坊/排行/好友/战队/聊天）的深紫果冻底：九宫格用
img = Image.open(os.path.join(cut, "06/sq_dark.png"))
for nm, src, hh in (("row_dark", "07/row_dark", 72), ("input_box", "07/input_box", 64)):   # 列表行、输入框九宫格
    img = Image.open(os.path.join(cut, src + ".png"))
    place(UI + "jelly/%s.png" % nm, src, round(img.width * hh / img.height), hh)
img = Image.open(os.path.join(cut, "06/sq_dark.png"))
place(UI + "jelly/tile_dark.png", "06/sq_dark", round(img.width * 84 / img.height), 84)

# VS 底图：蓝/红放射线，按旧图尺寸铺满裁切
for t, s in {"art/vs_rays_blue.jpg": "16a_VS底图_蓝", "art/vs_rays_red.jpg": "16b_VS底图_红"}.items():
    p = UI + t
    w, h = Image.open(p).size
    im = Image.open(os.path.join(raw, s + ".png")).convert("RGB")
    k = max(w / im.width, h / im.height)
    im = im.resize((round(im.width * k), round(im.height * k)), Image.LANCZOS)
    x0, y0 = (im.width - w) // 2, (im.height - h) // 2
    im.crop((x0, y0, x0 + w, y0 + h)).save(p, quality=90)

# 鼠王情报本弹窗底图（2560x1440）：⑳ 的粉色果冻封皮书。书是 1.3:1，弹窗是 16:9，
# 只把左右两页中间的空白纸横向拉宽（封皮边、书脊、页角不拉），放在深葡萄紫底上。
bk = Image.open(os.path.join(cut, "20/book.png")).convert("RGBA")
W0 = bk.width
cuts = [0, int(W0 * 0.19), int(W0 * 0.38), int(W0 * 0.62), int(W0 * 0.81), W0]
need = int(bk.height * 1180 / 664) - W0
parts = []
for i in range(5):
    seg = bk.crop((cuts[i], 0, cuts[i + 1], bk.height))
    if i in (1, 3):
        seg = seg.resize((seg.width + need // 2, seg.height), Image.LANCZOS)
    parts.append(seg)
wide = Image.new("RGBA", (sum(p.width for p in parts), bk.height), (0, 0, 0, 0))
x = 0
for sp in parts:
    wide.paste(sp, (x, 0))
    x += sp.width
canvas = Image.new("RGBA", (2560, 1440), (42, 24, 56, 255))
k = min(2560 * 0.98 / wide.width, 1440 * 0.98 / wide.height)
wide = wide.resize((round(wide.width * k), round(wide.height * k)), Image.LANCZOS)
canvas.alpha_composite(wide, ((2560 - wide.width) // 2, (1440 - wide.height) // 2))
canvas.convert("RGB").save(UI + "evo/news_bg.jpg", quality=90)

# 大厅滚动暗纹：黑底白剪影 -> 白色+透明度；原图不是无缝的，所以把完整的剪影一个个取出来，
# 错位排进 480x480 的无缝小图（越界的部分绕回另一边）。
pat = np.asarray(Image.open(os.path.join(raw, "10_背景暗纹.png")).convert("L")).astype(np.float32) / 255.0
lab, n = ndimage.label(pat > 0.5)
shapes = []
for i, s in enumerate(ndimage.find_objects(lab)):
    if s[0].start == 0 or s[1].start == 0 or s[0].stop >= pat.shape[0] or s[1].stop >= pat.shape[1]:
        continue
    hh, ww = s[0].stop - s[0].start, s[1].stop - s[1].start
    if hh * ww < 2500:
        continue
    g = 6
    sub = pat[max(0, s[0].start - g):s[0].stop + g, max(0, s[1].start - g):s[1].stop + g]
    shapes.append(sub)
# 按形状面积去重挑 12 个不同的
shapes.sort(key=lambda a: -a.sum())
pick, seen = [], []
for a in shapes:
    key = (round(a.sum() / 300), round(a.shape[0] / a.shape[1], 1))
    if key in seen:
        continue
    seen.append(key)
    pick.append(a)
    if len(pick) == 12:
        break
T = 480
tile = np.zeros((T, T), np.float32)
cols, rows = 4, 3
for i, a in enumerate(pick):
    r, c = divmod(i, cols)
    im = Image.fromarray((a * 255).astype(np.uint8))
    k = 62.0 / max(im.size)
    im = im.resize((max(1, round(im.width * k)), max(1, round(im.height * k))), Image.LANCZOS)
    b = np.asarray(im).astype(np.float32) / 255.0
    cx = (c + 0.5 + r / 3.0) * T / cols   # 每行错开 1/3 格，斜着排
    cy = (r + 0.5) * T / rows
    y0, x0 = int(cy - b.shape[0] / 2), int(cx - b.shape[1] / 2)
    for yy in range(b.shape[0]):
        for xx in range(b.shape[1]):
            Y, X = (y0 + yy) % T, (x0 + xx) % T
            tile[Y, X] = max(tile[Y, X], b[yy, xx])
out = np.zeros((T, T, 4), np.uint8)
out[..., :3] = 255
out[..., 3] = (tile * 255).astype(np.uint8)
Image.fromarray(out, "RGBA").save(UI + "lobby_c/pattern_kitchen.png")
print("ok", len(MAP) + len(NEW), "张图 + VS 底图 2 + 暗纹（%d 个剪影）" % len(pick))

# 模式卡 ⑬-1 布丁保卫战（手绘海报版，2026-12-12 先放进游戏给用户看方向，不满意就 git 还原这两张）
if False:  # 用户 2026-12-12 不喜欢这版，已撤回，等干净版
  mc = Image.open(os.path.join(raw, "13-1_模式卡_布丁保卫战.png")).convert("RGB")
  for t, (w, h) in {"banner_guard.jpg": (1024, 576), "lobby/thumb_guard.jpg": (512, 288)}.items():
      mc.resize((w, h), Image.LANCZOS).save(UI + t, quality=90)

# 大厅英雄两边的邀请空位：深紫果冻方块上放绿色果冻加号 / 放大镜（用户 2026-12-12：加号和搜索也要果冻）
def on_tile(top_img, scale):
    base = Image.open(os.path.join(cut, "06/sq_dark.png")).convert("RGBA")
    base = fit(base, 320, 320)
    t = fit(top_img, int(320 * scale), int(320 * scale))
    base.alpha_composite(t, ((320 - t.width) // 2, (320 - t.height) // 2 - 10))
    return base
for nm, top, k in (("invite_plus", Image.open(os.path.join(cut, "06/btn_plus.png")).convert("RGBA"), 0.62),
                   ("invite_search", Image.open(os.path.join(root, "assets/zt/ui/icons/search.png")).convert("RGBA"), 0.58)):
    big = on_tile(top, k)
    big.resize((80, 80), Image.LANCZOS).save(UI + "lobby_c/%s.png" % nm)
    big.resize((160, 160), Image.LANCZOS).save(UI + "lobby_c/%s@2x.png" % nm)
