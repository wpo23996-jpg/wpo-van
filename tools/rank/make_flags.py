# 把 flag-icons（MIT，github.com/lipis/flag-icons）的 4x3 国旗 SVG 转成排行榜用的小国旗 PNG：
# 72x54、圆角、细深色描边，和服务器列表的 flag_s_*.png 同一个样式。
# 用法：python3 make_flags.py <flag-icons/flags/4x3 目录> <输出目录>
import sys, os, io
import resvg_py
from PIL import Image, ImageDraw
src, out = sys.argv[1], sys.argv[2]
os.makedirs(out, exist_ok=True)
W, H, R = 72, 54, 7
S = 4  # 超采样
n = 0
for f in sorted(os.listdir(src)):
    if not f.endswith('.svg'):
        continue
    cc = f[:-4]
    if len(cc) != 2:
        continue   # 跳过 eu、un、gb-eng 这类非国家
    png = resvg_py.svg_to_bytes(svg_path=os.path.join(src, f), width=W * S, height=H * S)
    im = Image.open(io.BytesIO(bytes(png))).convert('RGBA').resize((W * S, H * S), Image.LANCZOS)
    mask = Image.new('L', (W * S, H * S), 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, W * S - 1, H * S - 1], R * S, fill=255)
    im.putalpha(mask)
    edge = Image.new('RGBA', (W * S, H * S), (0, 0, 0, 0))
    ImageDraw.Draw(edge).rounded_rectangle([S, S, W * S - 1 - S, H * S - 1 - S], R * S, outline=(20, 24, 40, 150), width=2 * S)
    im = Image.alpha_composite(im, edge).resize((W, H), Image.LANCZOS)
    im.save(os.path.join(out, cc + '.png'), optimize=True)
    n += 1
print('flags', n)
