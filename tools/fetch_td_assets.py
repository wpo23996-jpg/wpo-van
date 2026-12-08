#!/usr/bin/env python3
"""Download CraftPix's free tower-defense art from OpenGameArt (OGA-BY 3.0) into
assets/dl/ and write a file listing plus contact sheets to preview/ so the art
can be reviewed. Not committed: fetched at build time."""
import io, json, os, re, sys, urllib.request, zipfile

UA = {"User-Agent": "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126 Safari/537.36"}
BASE = "https://opengameart.org"
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
OUT = os.path.join(ROOT, "assets", "dl")
PREV = os.path.join(ROOT, "preview")
LOG = []


def log(*a):
    s = " ".join(str(x) for x in a)
    LOG.append(s)
    print(s, flush=True)


def get(url, binary=False):
    with urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=120) as r:
        b = r.read()
    return b if binary else b.decode("utf-8", "replace")


def zips(html):
    return sorted(set(re.findall(r'href="(https?://opengameart\.org/sites/default/files/[^"]+\.zip)"', html)))


def main():
    os.makedirs(OUT, exist_ok=True)
    os.makedirs(os.path.join(PREV, "sheets"), exist_ok=True)
    pages = {}
    try:
        first = get(BASE + "/node/82029")
        pages["stone-tower"] = first
        m = re.search(r'href="(/content/[^"]+)"[^>]*>\s*CraftPix Tower Defense', first)
        log("collection link:", m.group(1) if m else None)
        if m:
            col = get(BASE + m.group(1))
            links = []
            for l in re.findall(r'href="(/content/[^"#?]+)"', col):
                if l not in links and l != m.group(1):
                    links.append(l)
            log("collection items:", len(links))
            for l in links[:45]:
                try:
                    pages[l.split("/")[-1]] = get(BASE + l)
                except Exception as e:  # noqa
                    log("page failed", l, repr(e))
    except Exception as e:  # noqa
        log("scrape failed:", repr(e))
    packs = []
    for name, html in pages.items():
        if "craftpix" not in html.lower():
            continue
        lic = sorted(set(re.findall(r'license-icon[^>]*alt="([^"]*)"', html))) or sorted(set(re.findall(r'>(OGA-BY 3\.0|CC0|CC-BY 3\.0|CC-BY 4\.0|CC-BY-SA 3\.0|GPL [23]\.0)<', html)))
        for z in zips(html):
            packs.append((name, z, lic))
    log("zip files:", len(packs))
    listing = {}
    for name, url, lic in packs:
        fn = os.path.basename(url)
        key = fn[:-4]
        dest = os.path.join(OUT, key)
        try:
            data = get(url, binary=True)
            if len(data) > 120 << 20:
                log("skip (too big)", fn)
                continue
            with zipfile.ZipFile(io.BytesIO(data)) as zf:
                zf.extractall(dest)
            log("pack", key, "%d KB" % (len(data) >> 10), "license:", ",".join(lic), "page:", name)
            listing[key] = {"page": name, "license": lic, "files": []}
        except Exception as e:  # noqa
            log("download failed", fn, repr(e))
    try:
        from PIL import Image, ImageDraw
    except Exception as e:  # noqa
        log("no PIL:", repr(e))
        Image = None
    for key in listing:
        base = os.path.join(OUT, key)
        pngs = []
        for d, _, fs in os.walk(base):
            for f in sorted(fs):
                if f.lower().endswith(".png"):
                    pngs.append(os.path.join(d, f))
        pngs.sort()
        thumbs = []
        for p in pngs:
            rel = os.path.relpath(p, base).replace("\\", "/")
            size = None
            if Image:
                try:
                    with Image.open(p) as im:
                        size = im.size
                        if len(thumbs) < 80:
                            t = im.convert("RGBA")
                            t.thumbnail((150, 150))
                            thumbs.append((rel, size, t))
                except Exception:
                    pass
            listing[key]["files"].append([rel, size])
        if Image and thumbs:
            cols = 8
            rows = (len(thumbs) + cols - 1) // cols
            sheet = Image.new("RGB", (cols * 170, rows * 190), (58, 66, 74))
            dr = ImageDraw.Draw(sheet)
            for i, (rel, size, t) in enumerate(thumbs):
                x, y = (i % cols) * 170 + 10, (i // cols) * 190 + 6
                sheet.paste(t, (x + (150 - t.width) // 2, y + (150 - t.height) // 2), t)
                dr.text((x, y + 152), os.path.basename(rel)[:26], fill=(235, 235, 235))
                dr.text((x, y + 166), "%dx%d" % size, fill=(170, 200, 170))
            sheet.save(os.path.join(PREV, "sheets", key + ".jpg"), quality=82)
    with open(os.path.join(PREV, "assets_listing.json"), "w") as f:
        json.dump(listing, f, indent=0)
    with open(os.path.join(PREV, "assets_log.txt"), "w") as f:
        f.write("\n".join(LOG) + "\n")


if __name__ == "__main__":
    main()
    sys.exit(0)
