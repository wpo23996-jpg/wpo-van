#!/usr/bin/env python3
# 多语言译文打包：tools/i18n/keys.json（中文原文，顺序固定）+ tools/i18n/tr/<语言>.txt（每行「序号|译文」，\n 表示换行）
# -> assets/i18n/<语言>.json（游戏里 scripts/zt_lang.gd 读取）。
# 原文里每个 %d/%s/%02d… 在译文里要有对应的 {0}{1}…，少了会报错。
# 用法：python3 tools/i18n/build.py          打包并检查
#       python3 tools/i18n/build.py --scan   另外列出代码里新出现、还没进 keys.json 的中文（需要补译）
import json, os, re, sys, glob
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
HERE = os.path.join(ROOT, 'tools', 'i18n')
keys = json.load(open(os.path.join(HERE, 'keys.json'), encoding='utf8'))
PH = re.compile(r'%[-+0-9.]*[dsfi]')
def nph(k):
    return len(PH.findall(k.replace('%%', '')))
bad = 0
os.makedirs(os.path.join(ROOT, 'assets', 'i18n'), exist_ok=True)
for path in sorted(glob.glob(os.path.join(HERE, 'tr', '*.txt'))):
    code = os.path.basename(path)[:-4]
    got = {}
    for ln, line in enumerate(open(path, encoding='utf8'), 1):
        line = line.rstrip('\n')
        if not line.strip():
            continue
        i, _, t = line.partition('|')
        got[int(i)] = t.replace('\\n', '\n')
    table = {}
    for i, k in enumerate(keys):
        if i not in got:
            print(f'[{code}] 缺第 {i} 条：{k!r}'); bad += 1; continue
        t = got[i]
        for j in range(nph(k)):
            if '{%d}' % j not in t:
                print(f'[{code}] 第 {i} 条少了 {{{j}}}：{k!r} -> {t!r}'); bad += 1
        if k.count('\n') != t.count('\n') and k.count('\n') > 0 and code not in ('ar', 'he'):
            pass
        table[k] = t
    extra = set(got) - set(range(len(keys)))
    if extra:
        print(f'[{code}] 多出序号 {sorted(extra)[:10]}'); bad += 1
    json.dump({'t': table}, open(os.path.join(ROOT, 'assets', 'i18n', code + '.json'), 'w', encoding='utf8'), ensure_ascii=False, indent=0, sort_keys=True)
    print(f'{code}: {len(table)} 条')
# 简体中文是原文，不需要整套译文；zh_CN_override.txt 只放改了显示的几条（2026-12-12 模式按果冻主题改名），
# 打成 assets/i18n/zh_CN.json，游戏里简体中文时也装上（没列的照原文显示）。
ovp = os.path.join(HERE, 'zh_CN_override.txt')
if os.path.exists(ovp):
    table = {}
    for line in open(ovp, encoding='utf8'):
        line = line.rstrip('\n')
        if not line.strip():
            continue
        i, _, t = line.partition('|')
        k = keys[int(i)]
        t = t.replace('\\n', '\n')
        for j in range(nph(k)):
            if '{%d}' % j not in t:
                print(f'[zh_CN] 第 {i} 条少了 {{{j}}}'); bad += 1
        table[k] = t
    json.dump({'t': table}, open(os.path.join(ROOT, 'assets', 'i18n', 'zh_CN.json'), 'w', encoding='utf8'), ensure_ascii=False, indent=0, sort_keys=True)
    print(f'zh_CN（只改显示的）: {len(table)} 条')
if '--scan' in sys.argv:
    legacy = {'game.gd', 'kitchen3d.gd', 'front.gd', 'walk3d.gd', 'zt_game.gd'}   # 旧原型，游戏里走不到
    files = [f for f in glob.glob(os.path.join(ROOT, 'scripts', '*.gd')) if os.path.basename(f) not in legacy] + glob.glob(os.path.join(ROOT, 'scripts', 'pvp', '*.gd'))
    ks = set(keys) | set(json.load(open(os.path.join(HERE, 'ignore.json'), encoding='utf8')))  # ignore.json：只是拼接用的半截字，整句已有模板
    for f in files:
        for i, line in enumerate(open(f, encoding='utf8'), 1):
            if line.strip().startswith('#'):
                continue
            code = re.sub(r'#[^"]*$', '', line)
            for m in re.finditer(r'"((?:[^"\\]|\\.)*)"', code):
                try:
                    s = json.loads('"' + m.group(1) + '"')
                except Exception:
                    s = m.group(1)
                if re.search(r'[　-鿿＀-￯]', s) and s not in ks:
                    print(f'未收录 {os.path.basename(f)}:{i}  {s!r}')
sys.exit(1 if bad else 0)
