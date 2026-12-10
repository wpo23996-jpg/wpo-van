#!/usr/bin/env python3
"""繁中/日/韩字体是按「译文用到的字 + 常用字」裁剪过的。
  python3 tools/i18n/subset_fonts.py --check          看译文里有没有裁剪字体缺的字
  python3 tools/i18n/subset_fonts.py --orig DIR       用 DIR 里的原版字体重新裁剪（原版取自 github.com/google/fonts：
                                                      ofl/huninn、ofl/jua、ofl/mplusrounded1c）
需要 fonttools（pyftsubset）和 opencc-python-reimplemented。"""
import os, subprocess, sys
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
TR = os.path.join(ROOT, "tools/i18n/tr")
FONTS = os.path.join(ROOT, "assets/fonts")
JOBS = [("Huninn-Regular.ttf", "zh_TW"), ("Jua-Regular.ttf", "ko"), ("MPLUSRounded1c-ExtraBold.ttf", "ja")]
BASE = set(chr(c) for c in range(0x20, 0x7F)) | set(chr(c) for c in range(0xA0, 0x180)) | set("　、。，．・：；？！「」『』（）【】〈〉《》…—–～％＋－×÷·“”‘’★☆♪→←↑↓○●◎△▲□■◇◆")


def rows(enc, r0, r1):
    s = set()
    for a in range(r0, r1 + 1):
        for b in range(0xA1, 0xFF):
            try:
                s.add(bytes([a, b]).decode(enc))
            except UnicodeDecodeError:
                pass
    return s


def used(lang):
    return set(open(os.path.join(TR, lang + ".txt"), encoding="utf-8").read())


def charset(lang):
    if lang == "zh_TW":
        import opencc
        extra = set(opencc.OpenCC("s2twp").convert("".join(sorted(rows("gb2312", 0xB0, 0xD7)))))   # 常用 3755 字的繁体
    elif lang == "ko":
        extra = rows("euc_kr", 0xA1, 0xA1) | rows("euc_kr", 0xB0, 0xC8)   # KS X 1001 的 2350 个韩文音节
    else:
        extra = rows("euc_jp", 0xA1, 0xA1) | rows("euc_jp", 0xA4, 0xA5) | rows("euc_jp", 0xB0, 0xCF)   # 假名 + JIS 第一水准汉字
    return {c for c in BASE | used(lang) | extra if c not in "\n\r\t"}


def check():
    from fontTools.ttLib import TTFont
    bad = False
    for f, lang in JOBS:
        cmap = TTFont(os.path.join(FONTS, f)).getBestCmap()
        miss = sorted(c for c in used(lang) if ord(c) >= 0x3000 and ord(c) not in cmap and not c.isspace())
        print(f, "缺：" + "".join(miss) if miss else "齐全")
        bad = bad or bool(miss)
    return 1 if bad else 0


def subset(orig):
    for f, lang in JOBS:
        txt = "/tmp/zt_subset_%s.txt" % lang
        open(txt, "w", encoding="utf-8").write("".join(sorted(charset(lang))))
        subprocess.check_call(["pyftsubset", os.path.join(orig, f), "--text-file=" + txt, "--layout-features=*", "--name-IDs=*", "--output-file=" + os.path.join(FONTS, f)])
        print(f, os.path.getsize(os.path.join(FONTS, f)), "bytes")


if __name__ == "__main__":
    if "--orig" in sys.argv:
        subset(sys.argv[sys.argv.index("--orig") + 1])
    sys.exit(check())
