#!/usr/bin/env python3
"""Cut the UI paintings in tools/ui_src into game textures under assets/zt/ui/art.

The paintings are flat pictures, so nothing here is a layer export: outlined objects on plain grounds are keyed by flood
filling the ground from the edge of the crop, backdrops are the painting blurred and darkened so its lettering is gone."""
import os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
SRC = os.path.join(ROOT, "tools", "ui_src")
OUT = os.path.join(ROOT, "assets", "zt", "ui", "art")
os.makedirs(OUT, exist_ok=True)


def key(im, thresh, erase=(), step=10, keep=0.02):
    """RGBA copy of im with the ground reachable from its border made transparent; erase = boxes cleared first."""
    im = im.convert("RGBA")
    d = ImageDraw.Draw(im)
    for box in erase:
        d.rectangle(box, fill=(0, 0, 0, 0))
    w, h = im.size
    seeds = [(x, 0) for x in range(0, w, step)] + [(x, h - 1) for x in range(0, w, step)]
    seeds += [(0, y) for y in range(0, h, step)] + [(w - 1, y) for y in range(0, h, step)]
    px = im.load()
    for s in seeds:
        if px[s][3] != 0:
            ImageDraw.floodfill(im, s, (0, 0, 0, 0), thresh=thresh)
    return finish(im, keep)


def finish(im, keep=0.02):
    """Drop loose specks (anything under `keep` of the biggest piece), soften the edge, trim."""
    a = np.array(im.getchannel("A")) > 0
    lab, n = ndimage.label(a)
    if n > 1:
        sizes = ndimage.sum(a, lab, range(1, n + 1))
        ok = np.concatenate([[False], sizes >= sizes.max() * keep])
        a = ok[lab]
    alpha = Image.fromarray((a * 255).astype(np.uint8)).filter(ImageFilter.MinFilter(3)).filter(ImageFilter.GaussianBlur(1.1))
    im.putalpha(alpha)
    box = im.getbbox()
    return im.crop(box) if box else im


def key_colour(im, is_ground, erase=(), keep=0.02, border_only=True):
    """Key by a colour rule: ground pixels (all of them, or only those joined to the border) go transparent."""
    im = im.convert("RGBA")
    d = ImageDraw.Draw(im)
    for box in erase:
        d.rectangle(box, fill=(0, 0, 0, 0))
    rgb = np.array(im)[..., :3].astype(np.float32)
    g = is_ground(rgb[..., 0], rgb[..., 1], rgb[..., 2]) | (np.array(im.getchannel("A")) == 0)
    if border_only:
        lab, n = ndimage.label(g)
        edge = np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))
        g = np.isin(lab, edge[edge > 0])
    im.putalpha(Image.fromarray(((~g) * 255).astype(np.uint8)))
    return finish(im, keep)


def save(im, name, scale=1.0):
    if scale != 1.0:
        im = im.resize((max(1, int(im.width * scale)), max(1, int(im.height * scale))), Image.LANCZOS)
    im.save(os.path.join(OUT, name), optimize=True)
    print(name, im.size)


def backdrop(im, blur, dark, name):
    b = im.convert("RGB").resize((1288, 719), Image.LANCZOS).filter(ImageFilter.GaussianBlur(blur))
    b = Image.eval(b, lambda v: int(v * dark))
    b.save(os.path.join(OUT, name), quality=88)
    print(name, b.size)


shop = Image.open(os.path.join(SRC, "shop.jpg")).convert("RGB")
work = Image.open(os.path.join(SRC, "workshop.jpg")).convert("RGB")
vict = Image.open(os.path.join(SRC, "victory.jpg")).convert("RGB")
load = Image.open(os.path.join(SRC, "loading_hotpot.jpg")).convert("RGB")

# --- shop
save(shop.crop((158, 372, 872, 940)), "shop_chest.png", 0.6)
save(shop.crop((628, 708, 842, 922)), "avatar_chef.png", 0.6)
save(key(shop.crop((1100, 430, 1372, 640)), 60), "gem_1.png", 0.6)
save(key(shop.crop((1585, 385, 1885, 640)), 60, erase=[(213, 0, 300, 92)]), "gem_2.png", 0.6)
save(key(shop.crop((2060, 378, 2422, 642)), 60), "gem_3.png", 0.6)
save(key(shop.crop((1108, 1008, 1362, 1232)), 60), "cheese_1.png", 0.6)
save(key(shop.crop((1578, 998, 1892, 1242)), 60), "cheese_2.png", 0.6)
save(key(shop.crop((2078, 990, 2402, 1252)), 60), "mystery_box.png", 0.6)
save(key(shop.crop((1686, 10, 1802, 110)), 70), "icon_cheese.png", 0.7)
save(key(shop.crop((2052, 8, 2156, 112)), 70), "icon_gem.png", 0.7)
save(key(shop.crop((262, 18, 390, 116)), 70), "icon_hat.png", 0.7)
save(key(shop.crop((2424, 6, 2544, 108)), 90), "icon_home.png", 0.7)
save(key(shop.crop((56, 6, 140, 108)), 90), "icon_back.png", 0.7)

# --- workshop
purple = lambda r, g, b: (b > r * 1.12) & (b > g * 1.12) & (r < 150)
save(key_colour(work.crop((1040, 262, 1870, 1004)), purple, keep=0.3), "art_chili.png", 0.7)
save(key(work.crop((132, 622, 484, 928)), 46, keep=0.3), "art_meat.png", 1.0)
save(key(work.crop((138, 1006, 474, 1302)), 46, keep=0.3), "art_honey.png", 1.0)
save(key(work.crop((1924, 892, 2068, 1028)), 46), "combo_chili.png", 0.7)
save(key(work.crop((2122, 900, 2262, 1028)), 46), "combo_honey.png", 0.7)
save(key(work.crop((2322, 886, 2504, 1034)), 46), "combo_burst.png", 0.7)

# --- victory
hero_box = (462, 236, 2086, 1284)
teal = lambda r, g, b: ((g > r * 1.35) & (b > r * 1.15) & (b > g * 0.6)) | ((r < 60) & (g > r + 5) & (b > r + 5))
hero = key_colour(vict.crop(hero_box), teal, erase=[(1990 - 462, 600 - 236, 2086 - 462, 905 - 236), (1570 - 462, 1218 - 236, 2086 - 462, 1284 - 236), (0, 340 - 236, 660 - 462, 500 - 236), (1880 - 462, 0, 2086 - 462, 620 - 236)], keep=0.05, border_only=False)
save(hero, "hero_victory_group.png", 0.62)
# the green ground is rebuilt as a plain radial fade in the painting's own colours: its lettering cannot be lifted off
yy, xx = np.mgrid[0:719, 0:1288].astype(np.float32)
r = np.clip(np.hypot((xx - 560) / 900.0, (yy - 330) / 620.0), 0, 1)[..., None]
inner = np.array([58, 130, 112], np.float32)
outer = np.array([16, 26, 30], np.float32)
Image.fromarray((inner * (1 - r) ** 1.6 + outer * (1 - (1 - r) ** 1.6)).astype(np.uint8)).save(os.path.join(OUT, "bg_victory.jpg"), quality=90)

# --- loading: the pot painting with its own caption and bar smeared out, the game draws its own over that band
l = load.resize((1288, 719), Image.LANCZOS)
band = l.crop((0, 462, 1288, 719)).filter(ImageFilter.GaussianBlur(34))
band = Image.eval(band, lambda v: int(v * 0.5))
mask = Image.new("L", (1288, 257), 255)
ImageDraw.Draw(mask).rectangle((0, 0, 1288, 22), fill=0)
mask = mask.filter(ImageFilter.GaussianBlur(10))
l.paste(band, (0, 462), mask)
l.save(os.path.join(OUT, "bg_loading_1.jpg"), quality=88)
# the shop and workshop grounds: the same kitchen, out of focus, tinted warm and violet as in the paintings
soft = np.array(l.filter(ImageFilter.GaussianBlur(9))).astype(np.float32)
for name, tint in [("bg_shop.jpg", (0.62, 0.5, 0.42)), ("bg_workshop.jpg", (0.5, 0.42, 0.95))]:
    Image.fromarray(np.clip(soft * np.array(tint, np.float32), 0, 255).astype(np.uint8)).save(os.path.join(OUT, name), quality=86)
# --- game modes: each card is kept whole, lettering and badge included, keyed off the violet ground around it
modes = Image.open(os.path.join(SRC, "modes.png")).convert("RGB")
violet = lambda r, g, b: (b > r * 1.1) & (b > g * 1.1) & (r < 140) & (g < 120)
for name, box in [("mode_campaign.png", (84, 134, 876, 520)), ("mode_boss.png", (846, 134, 1640, 512))]:
    save(key_colour(modes.crop(box), violet, keep=0.35), name)
# the three lower cards are violet themselves, so the colour rule may only eat a thin band around a hand-placed outline
for name, quad, badge in [("mode_steal.png", [(6, 902), (532, 906), (580, 526), (46, 554)], (110, 590)),
                          ("mode_chef.png", [(542, 902), (1066, 898), (1112, 528), (586, 554)], (652, 590)),
                          ("mode_endless.png", [(1084, 900), (1616, 894), (1656, 530), (1124, 554)], (1192, 588))]:
    shape = Image.new("L", modes.size, 0)
    d = ImageDraw.Draw(shape)
    d.polygon(quad, fill=255)
    d.ellipse((badge[0] - 84, badge[1] - 84, badge[0] + 84, badge[1] + 84), fill=255)
    box = shape.getbbox()
    box = (max(0, box[0] - 4), max(0, box[1] - 4), min(modes.width, box[2] + 4), min(modes.height, box[3] + 4))
    outer = np.array(shape.crop(box)) > 0
    inner = np.array(shape.crop(box).filter(ImageFilter.MinFilter(31))) > 0
    im = modes.crop(box).convert("RGBA")
    rgb = np.array(im)[..., :3].astype(np.float32)
    ground = violet(rgb[..., 0], rgb[..., 1], rgb[..., 2]) & ~inner | ~outer
    lab, n = ndimage.label(ground)
    edge = np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))
    ground = np.isin(lab, edge[edge > 0])
    im.putalpha(Image.fromarray(((~ground) * 255).astype(np.uint8)))
    save(finish(im, 0.35), name)
print("done")
