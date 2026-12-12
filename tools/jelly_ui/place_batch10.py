#!/usr/bin/env python3
"""第十批（排位赛和剩余零件，2026-12-12）切好的图放进游戏。
用法：python3 -I tools/jelly_ui/place_batch10.py <cut_batch10 输出目录>
- 段位牌 S–D 同名同尺寸（512 方）替换 assets/zt/ui/rank/badge_*.png，另加 badge_none.png（未定级）。
- 进度条：jelly/bar_track、bar_yellow/green/red/blue，高 32（九宫格两头各 15）。
- 排行榜奖牌 jelly/medal_1..3（高 96）。
- 大厅：lobby_c/clipboard.png 同尺寸替换 + @2x；邀请气泡按 5 段横拉（圆角和尖角不拉）做成 lobby_c/invite_bubble.png；
  lobby_c/clock.png（模式框剩余时间）；jelly/sq_purple.png（模式框右边小方块）。
"""
import os
import sys
from PIL import Image

src = sys.argv[1]
UI = "assets/zt/ui/"


def fit(im, w, h):
    c = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    k = min(w / im.width, h / im.height)
    r = im.resize((max(1, round(im.width * k)), max(1, round(im.height * k))), Image.LANCZOS)
    c.alpha_composite(r, ((w - r.width) // 2, (h - r.height) // 2))
    return c


def by_h(im, h):
    return im.resize((max(1, round(im.width * h / im.height)), h), Image.LANCZOS)


def get(sheet, n):
    return Image.open(os.path.join(src, sheet, n + ".png")).convert("RGBA")


for L in "SABCD":
    fit(get("段位牌", "badge_" + L), 512, 512).save(UI + "rank/badge_%s.png" % L)
fit(get("段位牌", "badge_none"), 512, 512).save(UI + "rank/badge_none.png")

for n in ["bar_track", "bar_yellow", "bar_green", "bar_red", "bar_blue"]:
    by_h(get("进度条", n), 32).save(UI + "jelly/%s.png" % n)

for i in (1, 2, 3):
    by_h(get("排行榜奖牌", "medal_%d" % i), 96).save(UI + "jelly/medal_%d.png" % i)

cb = get("大厅小零件", "clipboard")
fit(cb, 69, 71).save(UI + "lobby_c/clipboard.png")
fit(cb, 138, 142).save(UI + "lobby_c/clipboard@2x.png")
by_h(get("大厅小零件", "clock"), 44).save(UI + "lobby_c/clock.png")
sq = get("大厅小零件", "sq_purple")
fit(sq, 160, 160).save(UI + "jelly/sq_purple.png")

# 邀请气泡：原图接近正方形，游戏里要 158x53 的扁气泡 + 下面尖角。按列切 5 段：左圆角、左中（拉）、尖角、右中（拉）、右圆角
b = get("大厅小零件", "bubble")
W, H = b.size
xs = [0, int(W * 0.22), int(W * 0.38), int(W * 0.62), int(W * 0.78), W]
parts = [b.crop((xs[i], 0, xs[i + 1], H)) for i in range(5)]
# 目标：气泡身体宽高比约 3:1。身体高约是整图的 0.84（下面是尖角）
body_h = H * 0.84
need_w = int(body_h * 3.0)
fixed = sum(p.width for k, p in enumerate(parts) if k in (0, 2, 4))
st = max(1, (need_w - fixed) // 2)
out = Image.new("RGBA", (fixed + st * 2, H), (0, 0, 0, 0))
x = 0
for k, p in enumerate(parts):
    if k in (1, 3):
        p = p.resize((st, H), Image.LANCZOS)
    out.alpha_composite(p, (x, 0))
    x += p.width
by_h(out, 74).save(UI + "lobby_c/invite_bubble.png")
by_h(out, 148).save(UI + "lobby_c/invite_bubble@2x.png")
print("ok", out.size)

# 排行榜前三名和“我”的长条：把 ⑦ 的深紫长条按亮度重新上色成金/银/铜/蓝（形状、高光、厚度带都不变）
import numpy as np
for suf in ("", "@2x"):
    rd = Image.open(UI + "jelly/row_dark%s.png" % suf).convert("RGBA")
    a = np.asarray(rd).astype(np.float32) / 255.0
    lum = (a[..., 0] * 0.3 + a[..., 1] * 0.59 + a[..., 2] * 0.11)
    lo, hi = np.percentile(lum[a[..., 3] > 0.5], [5, 98])
    t = np.clip((lum - lo) / max(hi - lo, 1e-3), 0, 1)[..., None]
    for name, dark, light in [("gold", (0.55, 0.30, 0.02), (1.0, 0.86, 0.30)),
                              ("silver", (0.30, 0.36, 0.48), (0.86, 0.92, 1.0)),
                              ("bronze", (0.42, 0.18, 0.06), (0.96, 0.62, 0.34)),
                              ("blue", (0.08, 0.20, 0.55), (0.45, 0.75, 1.0))]:
        rgb = np.array(dark)[None, None] * (1 - t) + np.array(light)[None, None] * t
        o = np.concatenate([rgb, a[..., 3:4]], 2)
        Image.fromarray((o * 255).astype(np.uint8), "RGBA").save(UI + "jelly/row_%s%s.png" % (name, suf))
print("rows ok")
