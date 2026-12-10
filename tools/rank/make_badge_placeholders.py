# 段位牌占位图（等用户用 Gemini 出正式图后直接覆盖 assets/zt/ui/rank/badge_*.png）。
# 底座用大厅的 lv_hex.png（取自参考影片的六边形宝石）按段位换色，上面压 Lilita One 大字母。
import sys, colorsys
from PIL import Image, ImageDraw, ImageFont, ImageFilter
root = sys.argv[1]
base = Image.open(root + '/assets/zt/ui/lobby_c/lv_hex.png').convert('RGBA').resize((180, 192), Image.LANCZOS)
font = ImageFont.truetype(root + '/assets/fonts/LilitaOne-Regular.ttf', 88)
# 段位：色相（0~1）、饱和倍数、亮度倍数
tiers = {'S': (0.80, 1.4, 1.05), 'A': (0.08, 1.5, 1.0), 'B': (0.58, 1.3, 1.0), 'C': (0.36, 1.2, 0.95), 'D': (0.07, 0.35, 0.8)}
for k, (hue, sat, val) in tiers.items():
    im = base.copy()
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            h, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
            if k != 'A':
                h = hue
            r2, g2, b2 = colorsys.hsv_to_rgb(h, min(1, s * sat), min(1, v * val))
            px[x, y] = (int(r2 * 255), int(g2 * 255), int(b2 * 255), a)
    d = ImageDraw.Draw(im)
    bb = d.textbbox((0, 0), k, font=font)
    tx = (im.width - (bb[2] - bb[0])) / 2 - bb[0]
    ty = (im.height - (bb[3] - bb[1])) / 2 - bb[1] - 4
    sh = Image.new('RGBA', im.size, (0, 0, 0, 0))
    ImageDraw.Draw(sh).text((tx, ty + 7), k, font=font, fill=(20, 10, 30, 200), stroke_width=8, stroke_fill=(20, 10, 30, 200))
    im = Image.alpha_composite(im, sh.filter(ImageFilter.GaussianBlur(1)))
    d = ImageDraw.Draw(im)
    d.text((tx, ty), k, font=font, fill=(255, 255, 255, 255), stroke_width=7, stroke_fill=(30, 18, 40, 255))
    im.save(root + '/assets/zt/ui/rank/badge_%s.png' % k, optimize=True)
print('ok')
