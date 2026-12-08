"""Download candidate free sound packs from OpenGameArt into assets/dl/sfx and list what they hold.

Only the listing is produced here; which files the game uses (and only CC0 ones) is decided afterwards.
Writes preview/sfx_list.txt: page, licence found on the page, then every audio file with its size.
"""
import io, os, re, sys, urllib.request, zipfile

UA = {"User-Agent": "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126 Safari/537.36"}
PAGES = [
    "100-cc0-sfx", "100-cc0-sfx-2", "80-cc0-rpg-sfx", "cc0-explosion-sfx", "fire-crackling", "9-explosion-sounds",
    "cheerful-1-choro-bavario-happy-loop", "menu-music", "happy-adventure-loop", "cooking-theme", "town-theme-rpg",
]
OUT = "assets/dl/sfx"
os.makedirs(OUT, exist_ok=True)
os.makedirs("preview", exist_ok=True)
lines = []


def get(url, binary=False):
    with urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=120) as r:
        d = r.read()
    return d if binary else d.decode("utf-8", "replace")


for pg in PAGES:
    try:
        html = get("https://opengameart.org/content/" + pg)
    except Exception as ex:
        lines.append("== %s  FAILED %s" % (pg, ex))
        continue
    lic = sorted(set(re.findall(r">(CC0|OGA-BY 3\.0|CC-BY 3\.0|CC-BY 4\.0|CC-BY-SA 3\.0|CC-BY-SA 4\.0|GPL [23]\.0)<", html)))
    title = re.search(r"<title>(.*?)\|", html)
    lines.append("== %s  [%s]  licence: %s" % (pg, title.group(1).strip() if title else "?", ", ".join(lic) or "?"))
    files = sorted(set(re.findall(r'href="(https?://opengameart\.org/sites/default/files/[^"]+\.(?:zip|ogg|wav|mp3))"', html)))
    dest = os.path.join(OUT, pg)
    os.makedirs(dest, exist_ok=True)
    for u in files:
        try:
            data = get(u, True)
        except Exception as ex:
            lines.append("   %s FAILED %s" % (u, ex))
            continue
        if len(data) > 60_000_000:
            lines.append("   %s skipped (%d MB)" % (u, len(data) // 1_000_000))
            continue
        name = os.path.basename(u)
        if name.lower().endswith(".zip"):
            try:
                z = zipfile.ZipFile(io.BytesIO(data))
                for zi in z.infolist():
                    if zi.filename.lower().endswith((".ogg", ".wav", ".mp3")):
                        tgt = os.path.join(dest, os.path.basename(zi.filename))
                        with open(tgt, "wb") as f:
                            f.write(z.read(zi))
                        lines.append("   %s  %d KB  (in %s)" % (os.path.basename(zi.filename), zi.file_size // 1024, name))
            except Exception as ex:
                lines.append("   %s bad zip %s" % (name, ex))
        else:
            with open(os.path.join(dest, name), "wb") as f:
                f.write(data)
            lines.append("   %s  %d KB" % (name, len(data) // 1024))
# the CC0 files the game uses, under stable names
PICK = {
    "boom": "100-cc0-sfx/explosion.ogg", "spring": "100-cc0-sfx/spring_03.ogg", "shot": "100-cc0-sfx/shot_02.ogg",
    "fire": "80-cc0-rpg-sfx/spell_fire_01.ogg", "steam": "100-cc0-sfx-2/sfx100v2_air_02.ogg",
    "hit1": "100-cc0-sfx/hit_01.ogg", "hit2": "100-cc0-sfx/hit_02.ogg", "hit3": "100-cc0-sfx/hit_03.ogg",
    "die1": "80-cc0-rpg-sfx/creature_die_01.ogg", "die2": "80-cc0-rpg-sfx/creature_hurt_01.ogg", "die3": "80-cc0-rpg-sfx/creature_hurt_02.ogg",
    "coin": "80-cc0-rpg-sfx/item_coins_01.ogg", "build": "80-cc0-rpg-sfx/item_wood_01.ogg", "up": "80-cc0-rpg-sfx/item_gem_01.ogg",
    "gong": "100-cc0-sfx/gong_01.ogg", "leak": "100-cc0-sfx/glass_01.ogg", "plop": "100-cc0-sfx/plop_01.ogg",
    "music": "happy-adventure-loop/happy_adveture.mp3",
}
import shutil
os.makedirs("assets/dl/ksfx", exist_ok=True)
for k, v in PICK.items():
    src = os.path.join(OUT, v)
    if os.path.exists(src):
        shutil.copy(src, "assets/dl/ksfx/%s%s" % (k, os.path.splitext(v)[1]))
    else:
        lines.append("MISSING pick %s -> %s" % (k, v))
open("preview/sfx_list.txt", "w").write("\n".join(lines) + "\n")
print("\n".join(lines[:40]))
