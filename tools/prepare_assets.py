#!/usr/bin/env python3
"""Turn the downloaded packs into small game-ready sprites under assets/dl/game/:
monster walk/die cycles (every 2nd frame, half size, cropped to a shared box),
tower/projectile/effect images, plus a monster line-up image for review."""
import os, re, shutil, sys
from PIL import Image, ImageDraw

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
DL = os.path.join(ROOT, "assets", "dl")
GAME = os.path.join(DL, "game")
PREV = os.path.join(ROOT, "preview")
PACKS = {"A": "monster-enemy-game-sprites-png_4/PNG", "B": "2d-monster-sprites-png-files/PNG"}
RX = re.compile(r"_(attack|die|hurt|idle|jump|run|walk)_(\d+)\.png$", re.I)


def export(name, groups, sub, lineup, scale=2, step=2):
    """groups: {anim: [paths]} -> cropped, downscaled frames under game/<sub>/<name>/"""
    imgs = {k: [Image.open(p).convert("RGBA") for p in v[::step]] for k, v in groups.items() if v}
    box = None
    for v in imgs.values():
        for im in v:
            b = im.getbbox()
            if b:
                box = b if box is None else (min(box[0], b[0]), min(box[1], b[1]), max(box[2], b[2]), max(box[3], b[3]))
    if box is None:
        return
    out = os.path.join(GAME, sub, name)
    os.makedirs(out, exist_ok=True)
    first = None
    for k, v in imgs.items():
        for i, im in enumerate(v):
            c = im.crop(box)
            c = c.resize((max(1, c.width // scale), max(1, c.height // scale)), Image.LANCZOS)
            c.save(os.path.join(out, "%s_%d.png" % (k, i)))
            if first is None or (k == "walk" and i == 0):
                first = c
    # where the body's centre sits inside the shared crop box (weapons can widen one side)
    ref = (imgs.get("idle") or imgs.get("walk") or [None])[0]
    if ref is not None:
        bb = ref.getbbox()
        if bb:
            with open(os.path.join(out, "cx.txt"), "w") as f:
                f.write("%.4f" % (((bb[0] + bb[2]) / 2.0 - box[0]) / max(1, box[2] - box[0])))
    lineup.append((name, first, ",".join(sorted(groups.keys()))))


def numkey(p):
    m = re.findall(r"(\d+)", os.path.basename(p))
    return int(m[-1]) if m else 0


def main():
    os.makedirs(GAME, exist_ok=True)
    os.makedirs(PREV, exist_ok=True)
    lineup = []
    for tag, rel in PACKS.items():
        for n in range(1, 11):
            d = os.path.join(DL, rel, str(n))
            if not os.path.isdir(d):
                continue
            anims = {}
            for f in sorted(os.listdir(d)):
                m = RX.search(f)
                if m:
                    anims.setdefault(m.group(1).lower(), []).append(os.path.join(d, f))
            walk = anims.get("walk") or anims.get("run") or anims.get("idle") or []
            export("%s%d" % (tag, n), {"walk": walk, "die": anims.get("die") or []}, "mon", lineup)
    # zombies: files like Walk1.png, Dead3.png
    zroot = os.path.join(DL, "Free-Zombie-Character-Sprite_2", "Free-Zombie-Character-Sprite")
    for n in range(1, 4):
        d = os.path.join(zroot, "Zombie%d" % n, "animation")
        if not os.path.isdir(d):
            continue
        anims = {}
        for f in os.listdir(d):
            m = re.match(r"([A-Za-z]+)_?(\d+)\.png$", f)
            if m:
                anims.setdefault(m.group(1).lower(), []).append(os.path.join(d, f))
        for k in anims:
            anims[k].sort(key=numkey)
        walk = anims.get("walk") or anims.get("run") or anims.get("idle") or []
        die = anims.get("dead") or anims.get("die") or []
        export("Z%d" % n, {"walk": walk, "die": die}, "mon", lineup, scale=3, step=1)
    # elf heroes: files like 1_animation_attack_000.png
    heroes = []
    for n in range(1, 8):
        d = os.path.join(DL, "Elf", str(n))
        if not os.path.isdir(d):
            continue
        anims = {}
        for f in sorted(os.listdir(d)):
            m = re.search(r"_animation_([a-z]+)_(\d+)\.png$", f, re.I)
            if m:
                anims.setdefault(m.group(1).lower(), []).append(os.path.join(d, f))
        groups = {"idle": anims.get("idle") or [], "walk": anims.get("walk") or anims.get("run") or [], "attack": anims.get("attack") or []}
        export("E%d" % n, groups, "hero", heroes, scale=3)
        print("elf", n, {k: len(v) for k, v in anims.items()})
    # ready-made hand-painted maps from the purchased kit (if it was downloaded)
    bgs = []
    for d, _, fs in os.walk(os.path.join(DL, "kit", "td-tilesets")):
        for f in fs:
            if re.match(r"game_background_\d+\.png$", f):
                bgs.append(os.path.join(d, f))
    bgs.sort()
    if bgs:
        os.makedirs(os.path.join(GAME, "bg"), exist_ok=True)
        for i, pth in enumerate(bgs):
            shutil.copy(pth, os.path.join(GAME, "bg", "%d.png" % (i + 1)))
        print("backgrounds:", len(bgs))
    src = os.path.join(DL, "stone-tower-game-assets", "PNG")
    if os.path.isdir(src):
        os.makedirs(os.path.join(GAME, "tw"), exist_ok=True)
        for f in os.listdir(src):
            if f.lower().endswith(".png"):
                shutil.copy(os.path.join(src, f), os.path.join(GAME, "tw", f))
    for name in os.listdir(DL):
        p = os.path.join(DL, name)
        if os.path.isdir(p) and name != "game":
            shutil.rmtree(p, ignore_errors=True)
    if lineup:
        sheet = Image.new("RGB", (len(lineup) * 190, 250), (70, 110, 70))
        dr = ImageDraw.Draw(sheet)
        for i, (name, im, an) in enumerate(lineup):
            t = im.copy()
            t.thumbnail((180, 200))
            sheet.paste(t, (i * 190 + 5 + (180 - t.width) // 2, 210 - t.height), t)
            dr.text((i * 190 + 8, 214), "%s %dx%d" % (name, im.width, im.height), fill=(255, 255, 255))
            dr.text((i * 190 + 8, 230), an[:30], fill=(220, 240, 200))
        sheet.save(os.path.join(PREV, "lineup.jpg"), quality=85)
    if heroes:
        sheet = Image.new("RGB", (len(heroes) * 190, 250), (70, 110, 70))
        dr = ImageDraw.Draw(sheet)
        for i, (name, im, an) in enumerate(heroes):
            t = im.copy()
            t.thumbnail((180, 200))
            sheet.paste(t, (i * 190 + 5 + (180 - t.width) // 2, 210 - t.height), t)
            dr.text((i * 190 + 8, 214), "%s %dx%d" % (name, im.width, im.height), fill=(255, 255, 255))
            dr.text((i * 190 + 8, 230), an[:30], fill=(220, 240, 200))
        sheet.save(os.path.join(PREV, "lineup_hero.jpg"), quality=85)
    print("prepared", len(lineup), "monsters")


if __name__ == "__main__":
    main()
    sys.exit(0)
