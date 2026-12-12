#!/usr/bin/env python3
"""第十一批：果冻豆货币图标替换金币图（同名同尺寸，另出 @2x）。
用法：python3 -I tools/jelly_ui/place_batch11.py <cut_batch11 输出目录>
"""
import os
import sys
from PIL import Image

src = sys.argv[1]
UI = "assets/zt/ui/"
MAP = {
    "lobby_c/coin.png": "bean_trio",        # 顶栏货币
    "lobby_c/cheese.png": "bean_trio",      # 排行榜/玩家主页本周榜图标
    "art/icon_cheese.png": "bean_trio",     # 结算奖励、商店飞入、通行证
    "jelly/coin.png": "bean_trio",          # 战斗结算
    "lobby_c/coin_stack.png": "bean_small", # 大厅左上名牌旁
    "art/cheese_1.png": "bean_large",       # 商店 1000、每日免费、通行证小奖励
    "art/cheese_2.png": "bean_box",         # 商店 3000、奖励弹窗
}


def fit(im, w, h):
    c = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    k = min(w / im.width, h / im.height)
    r = im.resize((max(1, round(im.width * k)), max(1, round(im.height * k))), Image.LANCZOS)
    c.alpha_composite(r, ((w - r.width) // 2, (h - r.height) // 2))
    return c


for dst, n in MAP.items():
    im = Image.open(os.path.join(src, "果冻豆", n + ".png")).convert("RGBA")
    old = Image.open(UI + dst)
    w, h = old.size
    fit(im, w, h).save(UI + dst)
    d2 = UI + dst.replace(".png", "@2x.png")
    fit(im, w * 2, h * 2).save(d2)
    print(dst, (w, h), "->", n)

# 通行证里“厨师帽（通行证经验 +100）”的格子：换成第七批 ⑨ 的两块果冻方块（果冻块经验），需第二个参数 = 第七批切图目录
if len(sys.argv) > 2:
    cube = Image.open(os.path.join(sys.argv[2], "09", "friends.png")).convert("RGBA")
    for dst in ("lobby_c/hat_white.png", "lobby_c/hat_cream.png"):
        w, h = Image.open(UI + dst).size
        fit(cube, w, h).save(UI + dst)
        fit(cube, w * 2, h * 2).save(UI + dst.replace(".png", "@2x.png"))
        print(dst, "-> jelly cubes")
