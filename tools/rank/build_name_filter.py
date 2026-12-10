# 生成昵称屏蔽词库 scripts/pvp/name_block.dat（游戏包、对战服、排位中心共用）。
# 来源（都可商用）：
#   censor-text/profanity-list（Unlicense，公共领域）：27 种语言的脏话/色情词
#   konsheng/Sensitive-lexicon（MIT）：中文政治、反动、色情、暴恐、涉枪涉爆、网易前端过滤词库
#   tools/rank/name_filter/extra.txt：自己补的（冒充官方、极端组织、印尼/马来/越南/希伯来语）
# 繁体用 OpenCC 自动从简体转出一份。所有词先做和游戏里一样的“归一化”（小写、全角转半角、数字/符号当成谐音字母或去掉）。
# 文件不是明文：每个字节和 KEY 异或后 base64，免得解包一眼看到满屏脏话；游戏界面上不会显示这些词。
# 用法：python3 build_name_filter.py <censor-text/profanity-list/list 目录> <Sensitive-lexicon/Vocabulary 目录> <输出 .dat>
import sys, os, base64, unicodedata
from opencc import OpenCC

KEY = b"zt-name-filter"
LEET = {"0": "o", "1": "i", "3": "e", "4": "a", "5": "s", "7": "t", "8": "b", "@": "a", "$": "s", "!": "i"}


def norm(s):
    s = unicodedata.normalize("NFKC", s).lower()
    out = []
    for ch in s:
        ch = LEET.get(ch, ch)
        o = ord(ch)
        if "a" <= ch <= "z":
            out.append(ch)
        elif o < 0x80:
            continue                      # 数字、空格、符号
        elif 0x2000 <= o <= 0x206F or 0x3000 <= o <= 0x303F or 0xFE30 <= o <= 0xFE4F or 0x2500 <= o <= 0x27BF or o >= 0x1F000 or o in (0xB7, 0xD7):
            continue                      # 标点、符号、表情
        elif unicodedata.category(ch)[0] in "LM":
            out.append(ch)
    return "".join(out)


ZH_FILES = ["政治类型.txt", "反动词库.txt", "色情类型.txt", "色情词库.txt", "暴恐词库.txt", "涉枪涉爆.txt", "网易前端过滤敏感词库.txt", "贪腐词库.txt"]
words = set()
src_list, src_zh, out = sys.argv[1], sys.argv[2], sys.argv[3]
for f in sorted(os.listdir(src_list)):
    if f.endswith(".txt"):
        for line in open(os.path.join(src_list, f), encoding="utf-8"):
            words.add(line.strip())
for f in ZH_FILES:
    for line in open(os.path.join(src_zh, f), encoding="utf-8", errors="ignore"):
        w = line.strip().split(",")[0].split("\t")[0]
        words.add(w)
extra = os.path.join(os.path.dirname(os.path.abspath(__file__)), "name_filter", "extra.txt")
for line in open(extra, encoding="utf-8"):
    if line.strip() and not line.startswith("#"):
        words.add(line.strip())
s2t = OpenCC("s2t")
final = set()
for w in words:
    for v in (w, s2t.convert(w)):
        n = norm(v)
        if len(n) >= 2:                   # 单个字误伤太多（“鸡”“操场”的“操”），不收
            final.add(n)
# 游戏自己会用到的名字不能被拦（补位人机、默认昵称）
SAFE = ["番茄小厨", "锅铲达人", "辣椒酱酱", "奶酪猎手", "蜂蜜罐罐", "煎蛋侠", "饺子王", "胡椒粉", "寿司卷卷", "炸鸡腿", "芝士球", "小笼包",
        "奶油泡芙", "锅巴", "小汤圆", "大胃王", "芝麻糊", "糖醋排骨", "麻辣烫", "酸菜鱼", "番茄炒蛋", "红烧肉", "厨神", "实习厨神", "玩家"]
hit = [w for w in final if any(w in norm(s) for s in SAFE)]
for w in hit:
    final.discard(w)
data = "\n".join(sorted(final)).encode("utf-8")
enc = bytes(b ^ KEY[i % len(KEY)] for i, b in enumerate(data))
open(out, "w").write(base64.b64encode(enc).decode())
print("words", len(final), "removed for safe names:", len(hit), "bytes", os.path.getsize(out))
