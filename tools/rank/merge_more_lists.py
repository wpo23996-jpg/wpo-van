# 往昵称屏蔽词库 scripts/pvp/name_block.dat 里再并几份公开词库（2026-12-11，用户嫌词库不够）。
# 在已有的 .dat 上做加法（不需要原来那两份来源），新词先过“误伤检查”再收：
#   - 和 build_name_filter.py 一样归一化、单字不收、简体自动转一份繁体
#   - 会被当成“子串”去拦的词（中文/泰文等、或 5 个字母以上的拉丁词），如果在大量正常词里出现（jieba 常用词、英语词表），
#     说明拦了会误伤正常昵称，就不收；这类词打印出来留档
#   - 游戏自己的人机名、默认昵称一律放行
# 来源（都可商用）：
#   houbb/sensitive-word         Apache-2.0  src/test/resources/dict_v20240407.txt（约 6.5 万中文为主）
#   toolgood/ToolGood.Words      Apache-2.0  java/sensi_words.txt、csharp/ToolGood.Words.Benchmark/BadWord.txt
#   LDNOOBW/List-of-Dirty-...    CC-BY-4.0   各语言文件（署名写进 assets/zt/licenses/LICENSES.txt）
#   dsojevic/profanity-list      MIT         en.txt
#   zacanger/profane-words       WTFPL       words.json
# 误伤检查用的词表（只拿来比对，不进游戏）：fxsjy/jieba dict.txt（MIT）、dwyl/english-words words_alpha.txt（Unlicense）
# 用法：python3 merge_more_lists.py <克隆这些仓库的目录> [--dry]
import base64, json, os, sys, unicodedata
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from opencc import OpenCC

KEY = b"zt-name-filter"
LEET = {"0": "o", "1": "i", "3": "e", "4": "a", "5": "s", "7": "t", "8": "b", "@": "a", "$": "s", "!": "i"}
HERE = os.path.dirname(os.path.abspath(__file__))
DAT = os.path.join(HERE, "..", "..", "scripts", "pvp", "name_block.dat")


def norm(s):
    s = unicodedata.normalize("NFKC", s).lower()
    out = []
    for ch in s:
        ch = LEET.get(ch, ch)
        o = ord(ch)
        if "a" <= ch <= "z":
            out.append(ch)
        elif o < 0x80:
            continue
        elif 0x2000 <= o <= 0x206F or 0x3000 <= o <= 0x303F or 0xFE30 <= o <= 0xFE4F or 0x2500 <= o <= 0x27BF or o >= 0x1F000 or o in (0xB7, 0xD7):
            continue
        elif unicodedata.category(ch)[0] in "LM":
            out.append(ch)
    return "".join(out)


def spaced(w):   # 和 pvp_name_filter._spaced_script 一样：这些文字不用空格分词，整串里找
    return any(ord(c) >= 0x2E80 or 0x0E00 <= ord(c) <= 0x0EFF or 0x1000 <= ord(c) <= 0x109F or 0x1780 <= ord(c) <= 0x17FF for c in w)


def substring_rule(w):
    return spaced(w) or len(w) >= 5


src = sys.argv[1]
dry = "--dry" in sys.argv
import zlib
blob = open(DAT, "rb").read()
if blob[:4] == b"ZTN1":
    raw = zlib.decompress(bytes(b ^ KEY[i % len(KEY)] for i, b in enumerate(blob[4:])))
else:
    raw = bytes(b ^ KEY[i % len(KEY)] for i, b in enumerate(base64.b64decode(blob.strip())))
old = set(w for w in raw.decode().split("\n") if w)

cand = set()
def add_file(p, json_list=False):
    if not os.path.exists(p):
        print("missing", p)
        return
    if json_list:
        for w in json.load(open(p, encoding="utf-8")):
            cand.add(str(w))
        return
    for line in open(p, encoding="utf-8-sig", errors="ignore"):
        cand.add(line.strip().split("\t")[0])

add_file(os.path.join(src, "houbb_sensitive-word/src/test/resources/dict_v20240407.txt"))
add_file(os.path.join(src, "toolgood_ToolGood.Words/java/sensi_words.txt"))
add_file(os.path.join(src, "toolgood_ToolGood.Words/csharp/ToolGood.Words.Benchmark/BadWord.txt"))
ld = [d for d in os.listdir(src) if d.startswith("LDNOOBW")]
if ld:
    for f in os.listdir(os.path.join(src, ld[0])):
        if f not in ("LICENSE", "README.md", "USERS.md", "tlh") and not f.startswith("."):
            add_file(os.path.join(src, ld[0], f))
add_file(os.path.join(src, "dsojevic_profanity-list/en.txt"))
add_file(os.path.join(src, "zacanger_profane-words/words.json"), json_list=True)

s2t = OpenCC("s2t")
# 自己补的词（extra.txt）不过误伤检查，直接收
forced = set()
for line in open(os.path.join(HERE, "name_filter", "extra.txt"), encoding="utf-8"):
    if line.strip() and not line.startswith("#"):
        forced.add(norm(line.strip()))
new = set()
for w in cand:
    if not w or w.isdigit():
        continue
    for v in (w, s2t.convert(w)):
        n = norm(v)
        if len(n) >= 2 and n not in old:
            new.add(n)
print("old", len(old), "candidates", len(cand), "new after norm", len(new))

# ---- 误伤检查 ----
# 正常词：jieba 词频前 8 万（去掉本身就含老词库词的），英语词表
jb = []
for line in open(os.path.join(src, "jieba/jieba/dict.txt"), encoding="utf-8"):
    p = line.split()
    if len(p) >= 2:
        jb.append((int(p[1]), p[0]))
jb.sort(reverse=True)
normal_zh = [norm(w) for f, w in jb[:80000]]
normal_en = [l.strip() for l in open(os.path.join(src, "engw/words_alpha.txt")) if len(l.strip()) >= 3]
SAFE = ["番茄小厨", "锅铲达人", "辣椒酱酱", "奶酪猎手", "蜂蜜罐罐", "煎蛋侠", "饺子王", "胡椒粉", "寿司卷卷", "炸鸡腿", "芝士球", "小笼包",
        "奶油泡芙", "锅巴", "小汤圆", "大胃王", "芝麻糊", "糖醋排骨", "麻辣烫", "酸菜鱼", "番茄炒蛋", "红烧肉", "厨神", "实习厨神", "玩家",
        "奶酪大魔王", "奶酪争霸", "奶酪足球", "灶台守卫战", "排位赛", "厨神通行证"]
safe_n = [norm(s) for s in SAFE]

# 先建索引：每个两字片段 -> 正常词，加快“这个词出现在多少正常词里”
from collections import defaultdict
def build_index(words, k):
    idx = defaultdict(list)
    for w in set(words):
        for i in range(len(w) - k + 1):
            idx[w[i:i + k]].append(w)
    return idx
idx_zh = build_index(normal_zh, 2)
idx_en = build_index(normal_en, 4)

# 本身就是常用汉语词、又不带脏字的不收（这些来源里混了很多“举行”“丁香”“优惠”“侦探”“倚天”之类，会误伤正常昵称）
STRONG = set("屄逼屌肏淫婊妓嫖屎艹媾肛撸擼舔睾")           # 正常词里几乎不出现的脏字
MID = set("阴陰茎莖乳裸骚騷贱賤奸姦操尻穴卵屁精射插鸡雞枪槍药藥赌賭妈媽娘贼賊")   # 有脏义、但也常出现在正常词里
jb_all = set()
for line in open(os.path.join(src, "jieba/jieba/dict.txt"), encoding="utf-8"):
    p2 = line.split()
    if len(p2) >= 2 and int(p2[1]) >= 3:
        jb_all.add(norm(p2[0]))
t2s = OpenCC("t2s")
def common_clean(w):   # 本身是常用汉语词（“举行”“丁香”“精神”“射击”，繁体先转简体再查），除非带极脏的字
    return (w in jb_all or t2s.convert(w) in jb_all) and not any(c in STRONG for c in w)
def two_clean(w):      # 新来源的两字中文词：不带脏字就不收（两字子串匹配最容易误伤）
    return spaced(w) and len(w) == 2 and not any(c in STRONG or c in MID for c in w)

# 老词库里也有一些“宝宝”“第一”“美国”这种常用词（会拦掉“花园宝宝”“天下第一”“美国队长”）：
# 两三个字、本身是常用词、不带脏字、又出现在很多正常词里（>5 个）的，从老词库里拿掉
def productive(w):
    if not spaced(w) or len(w) > 3 or not common_clean(w) or any(c in MID for c in w):
        return 0
    return len([x for x in idx_zh.get(w[:2], []) if w in x and x != w])
KEEP_POLITICAL = set("共产党 共产 中共 主席 常委 西藏 解放军 国务院 中央 政府 起义 民主".split())   # 政治敏感照拦
ALSO_DROP = set("宝宝 操王 测试员 fan".split())
FORCE_KEEP = set("杂种 雜種 女优 女優 阳具 陽具 龟头 龜頭 乱交 亂交 荡妇 蕩婦 淫荡 欲火 慾火 应召 應召".split())   # 实测误伤：体操王子、测试员、Pikachu Fan
# 政治类来源（konsheng/Sensitive-lexicon 的政治、反动、暴恐、涉枪涉爆）：这些里的两字常用词照拦
political = set(KEEP_POLITICAL)
voc = os.path.join(src, "konsheng_Sensitive-lexicon", "Vocabulary")
for f in ["政治类型.txt", "反动词库.txt", "暴恐词库.txt", "涉枪涉爆.txt", "贪腐词库.txt", "色情类型.txt", "色情词库.txt"]:   # 政治和色情类都照拦
    fp = os.path.join(voc, f)
    if os.path.exists(fp):
        for line in open(fp, encoding="utf-8", errors="ignore"):
            w = line.strip().split(",")[0].split("\t")[0]
            political.add(norm(w))
            political.add(norm(s2t.convert(w)))
# 老词库里两字的常用词（“杭州”“女儿”“打开”“土豆”），不带脏字、又不是政治类的，拿掉
def old_two_clean(w):
    return spaced(w) and len(w) == 2 and common_clean(w) and not any(c in MID for c in w) and w not in political
# 英语核心脏话（LDNOOBW en、dsojevic、zacanger）照拦；老词库里其他 5 个字母以上、在很多英语正常词里出现的拉丁词
# （“perse”“tanke”“please”“stake”“freestyle”，多半是别的语言的词）拿掉
core_en = set()
for fp in [os.path.join(src, ld[0], "en") if ld else "", os.path.join(src, "dsojevic_profanity-list/en.txt")]:
    if fp and os.path.exists(fp):
        for line in open(fp, encoding="utf-8", errors="ignore"):
            core_en.add(norm(line.split("\t")[0]))
zp = os.path.join(src, "zacanger_profane-words/words.json")
if os.path.exists(zp):
    core_en |= set(norm(w) for w in json.load(open(zp)))
def old_latin_noisy(w):
    if spaced(w) or len(w) < 5 or not w.isascii() or w in core_en:
        return False
    return len([x for x in idx_en.get(w[:4], []) if w in x and x != w]) > 6
old_drop = [w for w in old if ((productive(w) > 5 and w not in KEEP_POLITICAL) or w in ALSO_DROP or old_two_clean(w) or old_latin_noisy(w)) and w not in FORCE_KEEP]
for w in old_drop:
    old.discard(w)
print("old list pruned", len(old_drop))
open("/tmp/lex/old_dropped.txt", "w").write("\n".join(sorted(old_drop)))

kept, dropped = [], []
for w in sorted(new):
    if common_clean(w):
        dropped.append((w, "common"))
        continue
    if two_clean(w):
        dropped.append((w, "two"))
        continue
    if any(w in s for s in safe_n):
        dropped.append((w, "safe"))
        continue
    if not substring_rule(w):
        kept.append(w)          # 只整词比较的短拉丁词，不会误伤别的词
        continue
    if spaced(w):
        pool = idx_zh.get(w[:2], [])
        hits = [x for x in pool if w in x and x != w]
        limit = 2
    else:
        pool = idx_en.get(w[:4], [])
        hits = [x for x in pool if w in x and x != w]
        limit = 6
    if len(hits) > limit:
        dropped.append((w, "x%d %s" % (len(hits), ",".join(hits[:4]))))
    else:
        kept.append(w)
print("kept", len(kept), "dropped", len(dropped))
open("/tmp/lex/dropped.txt", "w").write("\n".join("%s\t%s" % d for d in dropped))
open("/tmp/lex/kept.txt", "w").write("\n".join(kept))
if not dry:
    final = (old | set(kept) | set(w for w in forced if len(w) >= 2)) - ALSO_DROP
    # 去冗余：整串里找的词，如果里面已经含有另一个整串里找的词，它永远不会单独起作用，删掉（省一大半空间）
    sub = set(w for w in final if substring_rule(w))
    def redundant(w):
        if w not in sub:
            return False
        L = len(w)
        for i in range(L):
            for j in range(i + 2, L + 1):
                if (i, j) != (0, L) and w[i:j] in sub:
                    return True
        return False
    red = [w for w in final if redundant(w)]
    final = sorted(final - set(red))
    print("redundant removed", len(red))
    # 新格式（省空间）：文件头 ZTN1 + 异或过的 zlib 压缩数据，二进制不再 base64（pvp_name_filter.gd 两种格式都认）
    data = zlib.compress("\n".join(final).encode("utf-8"), 9)
    enc = bytes(b ^ KEY[i % len(KEY)] for i, b in enumerate(data))
    open(DAT, "wb").write(b"ZTN1" + enc)
    print("words", len(final), "bytes", os.path.getsize(DAT))
