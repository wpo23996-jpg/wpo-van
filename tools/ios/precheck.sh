#!/usr/bin/env bash
# 出 iOS 包前的全面自检（Linux，Godot 4.3，Mobile 渲染器跑在软件 Vulkan 上）。
# 用法：tools/ios/precheck.sh <godot 可执行文件> <输出目录>
# 做的事：
#   1. 导入 + 所有脚本编译，收集 SCRIPT ERROR / Parse Error
#   2. 无界面跑：三个模式自动对战（守卫战 4 个难度）、联机服务器自测，收集报错
#   3. 有画面截图：每个页面和弹窗 × 4 种 iPhone/iPad 比例（带安全区）、三个模式开战后几帧
#   4. 导出 iOS 工程，检查资源包里有没有 GitHub 地址、hero.json 是否打进去
# 结果：<输出目录>/report.txt（汇总）、shots/*.png、logs/*.txt
set -u
G="$1"; OUT="$2"
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
mkdir -p "$OUT/logs" "$OUT/shots"
REP="$OUT/report.txt"; : > "$REP"
note() { echo "$*" | tee -a "$REP"; }
errs() { grep -a -n "SCRIPT ERROR\|Parse Error\|^ERROR\|Invalid call\|Invalid access\|Invalid get\|Invalid set\|Nonexistent function\|Cannot call\|Attempt to call" "$1" \
  | grep -a -v "leaked\|never freed\|still in use\|ObjectDB instances\|resources still in use\|Parameter \"m\" is null\|Cannot open file '/proc\|vulkan\|Vulkan\|lavapipe" || true; }

export VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json
cd "$ROOT"
note "== 自检 $(git rev-parse --short HEAD) $(git log -1 --format=%cI)"

# 1. import
timeout 1500 "$G" --headless --path . --import > "$OUT/logs/import.txt" 2>&1
E=$(errs "$OUT/logs/import.txt" | grep -v "res://tools/"); note "[导入] 报错行数: $(echo -n "$E" | grep -c .)"; [ -n "$E" ] && echo "$E" | head -40 | tee -a "$REP"

# 2. headless runs
run() { # name, args...
  local name=$1; shift
  timeout 400 "$G" --headless --path . --fixed-fps 30 "$@" > "$OUT/logs/$name.txt" 2>&1; local rc=$?
  local e; e=$(errs "$OUT/logs/$name.txt")
  note "[$name] 退出码 $rc，报错行数 $(echo -n "$e" | grep -c .)"
  [ -n "$e" ] && echo "$e" | sort | uniq -c | sort -rn | head -15 | tee -a "$REP"
}
run menu_boot --quit-after 600 res://zt_menu.tscn
for md in cheese soccer; do
  run "battle_$md" --quit-after 9000 res://zt_arena.tscn -- --demo --mode=$md --stage=1 --fast=4 --limit=300
done
for d in 1 2 3 4; do
  run "battle_guard_d$d" --quit-after 9000 res://zt_arena.tscn -- --demo --mode=guard --diff=$d --stage=1 --fast=4 --limit=300
done
for md in cheese soccer guard; do
  N=6; [ $md = guard ] && N=2
  GODOT="$G" timeout 900 bash tools/zt_net_test.sh "$OUT/net_$md" $md $N 150 30 3 > "$OUT/logs/net_$md.txt" 2>&1
  note "[联机 $md 本机服务器+${N}台机器人] 退出码 $?"
  python3 -I tools/zt_net_report.py "$OUT/net_$md" 2>&1 | tail -n 6 | tee -a "$REP"
  e=$(cat "$OUT/net_$md"/*.txt "$OUT/net_$md"/*.out 2>/dev/null | errs /dev/stdin); [ -n "$e" ] && echo "$e" | sort | uniq -c | sort -rn | head -8 | tee -a "$REP"
done

# 3. screenshots with the real renderer
shot_menu() { # tag res safe page frame
  xvfb-run -a -s "-screen 0 1700x1000x24" timeout 300 "$G" --path . --audio-driver Dummy --rendering-driver vulkan --resolution "$2" --fixed-fps 30 \
    --script res://tools/zt_menu_shot.gd -- --nosplash --safe="$3" --page="$4" --shot-dir="$OUT/shots" --shot="$1_$4:$5" > "$OUT/logs/shot_$1_$4.txt" 2>&1
  local e; e=$(errs "$OUT/logs/shot_$1_$4.txt"); [ -n "$e" ] && { note "[截图 $1 $4] 报错:"; echo "$e" | sort | uniq -c | head -8 | tee -a "$REP"; }
}
DEVICES="iphone12:1559x720:87,0,87,39 promax:1564x720:101,0,101,34 duo:1280x901:85,0,85,29 ipad:1280x960:0,0,0,25"
for dv in $DEVICES; do
  IFS=: read -r tag res safe <<< "$dv"
  for pg in home modes pass workshop shop settings lang team help wardrobe friends levels loading; do
    shot_menu "$tag" "$res" "$safe" "$pg" 45
  done
done
for md in cheese soccer guard; do
  xvfb-run -a -s "-screen 0 1700x1000x24" timeout 300 "$G" --path . --audio-driver Dummy --rendering-driver vulkan --resolution 1559x720 --fixed-fps 20 \
    --write-movie "$OUT/shots/raw_$md.avi" --quit-after 260 res://zt_arena.tscn -- --demo --mode=$md --stage=1 > "$OUT/logs/shot_battle_$md.txt" 2>&1
  for t in 6 10 13; do ffmpeg -loglevel error -y -ss $t -i "$OUT/shots/raw_$md.avi" -frames:v 1 "$OUT/shots/battle_${md}_${t}s.png" || true; done
  rm -f "$OUT/shots/raw_$md.avi"
  e=$(errs "$OUT/logs/shot_battle_$md.txt"); [ -n "$e" ] && { note "[战斗画面 $md] 报错:"; echo "$e" | sort | uniq -c | head -8 | tee -a "$REP"; }
done
note "[截图] $(ls "$OUT/shots" | wc -l) 张，在 shots/"

# 4. export + pack checks
rm -rf "$OUT/ios" && mkdir -p "$OUT/ios"
timeout 1200 "$G" --headless --path . --export-release "iOS" "$OUT/ios/zaotai.ipa" > "$OUT/logs/export.txt" 2>&1
note "[导出] $(grep -c '^ERROR' "$OUT/logs/export.txt") 个 ERROR"
python3 -I tools/ios/check_pck.py "$OUT/ios/zaotai.pck" | tee -a "$REP"
python3 -I - "$OUT/ios/zaotai.pck" <<'EOF' | tee -a "$REP"
import sys, re
d = open(sys.argv[1], 'rb').read().lower()
for p in (b'github', b'wpo-van', b'wpo23996', b'use3099'):
    print('[包内搜索] %s: %d 处' % (p.decode(), d.count(p) + d.count(p.decode().encode('utf-16-le'))))
print('[包内] hero.json 个数: %d' % len(re.findall(rb'res://assets/zt/heroes/[^\x00]*?hero\.json', d)))
EOF
note "== 完成"
