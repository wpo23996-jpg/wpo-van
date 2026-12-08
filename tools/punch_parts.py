"""Make rig parts read at small size: richer, darker colour and a bold dark outline that survives downscaling.
usage: punch_parts.py PREFIX COLOR CONTRAST BRIGHTNESS   (pads every part by PAD px on each side; run once)
"""
import glob, os, sys
from PIL import Image, ImageEnhance, ImageFilter
PAD = 8
prefix, col, con, bri = sys.argv[1], float(sys.argv[2]), float(sys.argv[3]), float(sys.argv[4])
if os.path.exists(prefix + "punched"):
    sys.exit("already punched")
for f in sorted(glob.glob(prefix + "*.png")):
    im = Image.open(f).convert("RGBA")
    a = im.getchannel("A")
    rgb = im.convert("RGB")
    rgb = ImageEnhance.Color(rgb).enhance(col)
    rgb = ImageEnhance.Contrast(rgb).enhance(con)
    rgb = ImageEnhance.Brightness(rgb).enhance(bri)
    im = rgb.convert("RGBA")
    im.putalpha(a)
    big = Image.new("RGBA", (im.width + 2 * PAD, im.height + 2 * PAD), (0, 0, 0, 0))
    big.alpha_composite(im, (PAD, PAD))
    grown = big.getchannel("A").filter(ImageFilter.MaxFilter(2 * PAD - 1)).filter(ImageFilter.GaussianBlur(1))
    out = Image.new("RGBA", big.size, (38, 22, 14, 0))
    out.putalpha(grown)
    out.alpha_composite(big)
    out.save(f)
open(prefix + "punched", "w").write("1")
