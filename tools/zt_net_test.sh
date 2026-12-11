#!/bin/bash
# 联机实测：本机启动 1 个服务器 + N 个机器人手机端（无界面），排同一个模式，打完一整局，日志写到 OUT 目录。
# 用法：GODOT=~/godot/godot tools/zt_net_test.sh OUT 模式 人数 往返延迟ms 单向抖动ms 丢包%
#   模式：cheese（奶酪争霸 3v3）/ soccer（足球 3v3）/ guard（守卫战 4 人合作）；人数不满时服务器用 AI 补齐
#   例：tools/zt_net_test.sh /tmp/runA cheese 6 150 30 3
#   某一个玩家网很差：BAD_SLOT=5 BAD_LAG=350 BAD_JIT=60 BAD_LOSS=10
#   掉线重连：DROP_SLOT=2 DROP_AT=40 DROP_FOR=8（第 2 个手机端开打 40 秒后断网 8 秒再回来）
#   守卫战难度：DIFF=3
#   组队：PARTY=3（前 3 个手机端组一队，由第 1 个开队、其余输入队伍码进队，队长凑齐后一起排）
#   英雄打法：HERO=res://assets/zt/heroes/wine_cannon/hero.json（第 0 个手机端）；旧包混排：OLD=1（第 1 个手机端不带版本号）
#   看结果：python3 tools/zt_net_report.py OUT
O=$1; M=$2; N=$3; L=$4; J=$5; LS=$6
G=${GODOT:-godot}
P=$(cd "$(dirname "$0")/.." && pwd)
mkdir -p "$O"; rm -f "$O"/*.txt "$O"/*.out "$O"/*.trace "$O"/party.code
"$G" --headless --path "$P" res://zt_pvp.tscn -- --pvp=server --port=${PORT:-24680} --quit-after-matches=1 --fill-wait=${FILL_WAIT:-8} --rtt-extra=$(( ${BAD_LAG:-$L} + 2 * ${BAD_JIT:-$J} )) --log="$O/server.txt" > "$O/server.out" 2>&1 &
SP=$!
for k in $(seq 1 60); do grep -q "PVP_SERVER ready" "$O/server.out" 2>/dev/null && break; sleep 0.5; done
for i in $(seq 0 $((N-1))); do
  LL=$L; JJ=$J; SS=$LS; EX=""
  if [ -n "$BAD_SLOT" ] && [ "$i" = "$BAD_SLOT" ]; then LL=$BAD_LAG; JJ=$BAD_JIT; SS=$BAD_LOSS; fi
  if [ -n "$DROP_SLOT" ] && [ "$i" = "$DROP_SLOT" ]; then EX="--drop-at=$DROP_AT --drop-for=$DROP_FOR"; fi
  if [ -n "$PARTY" ] && [ "$i" -lt "$PARTY" ]; then EX="$EX --party-file=$O/party.code --party-size=$PARTY"; fi
  if [ -n "$HERO" ] && [ "$i" = "0" ]; then EX="$EX --hero-json=$HERO"; fi   # 第 0 个手机端用这个英雄的打法（hero.json 路径）
  if [ -n "$OLD" ] && [ "$i" = "1" ]; then EX="$EX --proto=0"; fi   # 第 1 个手机端装成旧包（不带版本号）
  "$G" --headless --path "$P" res://zt_pvp.tscn -- --pvp=client --port=${PORT:-24680} --bot --queue="$M" --diff=${DIFF:-1} --name="测试$i" --seed=$((i+1)) --lag="$LL" --jitter="$JJ" --loss="$SS" $EX \
    --quit-after-end --log="$O/c$i.txt" --trace="$O/c$i.trace" > "$O/c$i.out" 2>&1 &
  sleep 0.4
done
wait
