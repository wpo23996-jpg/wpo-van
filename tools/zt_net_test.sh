#!/bin/bash
# 3v3 联机实测：本机同时启动 1 个服务器 + 6 个机器人客户端（无界面），按设定的弱网条件打一局，日志写到 OUT 目录。
# 用法：GODOT=~/godot/godot tools/zt_net_test.sh OUT 秒数 往返延迟ms 单向抖动ms 丢包%
#   例：tools/zt_net_test.sh /tmp/runA 150 150 30 3
#   让某一个玩家网很差：BAD_SLOT=5 BAD_LAG=350 BAD_JIT=60 BAD_LOSS=10 tools/zt_net_test.sh /tmp/runB 90 150 30 3
#   看结果：python3 tools/zt_net_report.py OUT
O=$1; T=$2; L=$3; J=$4; LS=$5
G=${GODOT:-godot}
P=$(cd "$(dirname "$0")/.." && pwd)
mkdir -p "$O"; rm -f "$O"/*.txt "$O"/*.out "$O"/*.trace
"$G" --headless --path "$P" res://zt_pvp.tscn -- --pvp=server --time="$T" --quit-after-end --log="$O/server.txt" > "$O/server.out" 2>&1 &
sleep 2
for i in 0 1 2 3 4 5; do
  LL=$L; JJ=$J; SS=$LS
  if [ -n "$BAD_SLOT" ] && [ "$i" = "$BAD_SLOT" ]; then LL=$BAD_LAG; JJ=$BAD_JIT; SS=$BAD_LOSS; fi
  "$G" --headless --path "$P" res://zt_pvp.tscn -- --pvp=client --bot --slot=$i --seed=$((i+1)) --lag="$LL" --jitter="$JJ" --loss="$SS" \
    --quit-after-end --log="$O/c$i.txt" --trace="$O/c$i.trace" > "$O/c$i.out" 2>&1 &
done
wait
