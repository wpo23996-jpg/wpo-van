#!/bin/bash
# 灶台乱斗 联机服务器自动更新（install.sh 装到 /usr/local/sbin/zt-update，systemd 定时器每 5 分钟跑一次）
#
# 跟的是“发布版本”，不是分支最新提交：分支上 tools/pvp_server/release.txt 写着一个完整的提交号，
# 只有它变了才更新，文件按那个提交号下载（内容固定，别的线程推了一半的改动不会被拉下来）。
# 发布新服务器版本 = 在本机测好后把 release.txt 改成那个提交号并推上去。
#
# 一次更新的步骤：
#   1. 下载那个提交的清单（tools/pvp_server/files.txt）里的文件到新目录 /opt/zt-pvp-rel/<提交号>
#   2. 等这台服务器空闲（没有正在打的局；30 分钟还等不到连着的人全走，就只要求没有在打的局）
#   3. 自检：用新文件在本机另开一个端口起服务器，等它读完地图；内存够就再起一个机器人手机端真打几秒；
#      悉尼还会拿排行榜数据的副本起一次排位中心。任何一项不过 = 这个版本记为坏版本，不切换，旧版照常跑
#   4. 备份排行榜数据，把 /opt/zt-pvp 指向新目录，重启对战服（排位中心只在它的脚本变了时才重启，先存盘再退）
#   5. 重启后 2 分钟内没看到启动成功就退回上一版并重启
# 日志：/var/log/zt-update.log（也在 journalctl -u zt-update）
# 手动立刻更新（不等空闲）：zt-update --now
set -u
# 路径都可以用 ZT_* 环境变量改（只为在别的机器上模拟测试）
REPO=wpo23996-jpg/wpo-van
BR=${BR:-p0-v3-development}
RAW=${ZT_RAW:-https://raw.githubusercontent.com/$REPO}
LINK=${ZT_LINK:-/opt/zt-pvp}
REL_DIR=${ZT_REL_DIR:-/opt/zt-pvp-rel}
STATE=${ZT_STATE:-/var/lib/zt-update}
LOG=${ZT_LOG:-/var/log/zt-update.log}
STATUS=${ZT_STATUS:-/var/lib/ztpvp/status}
RANK_DIR=${ZT_RANK_DIR:-/var/lib/ztrank}
BACKUP=${ZT_BACKUP:-/var/lib/zt-backup}
GODOT=${ZT_GODOT:-/usr/local/bin/godot}
NOW=0
[ "${1:-}" = "--now" ] && NOW=1

mkdir -p "$STATE" "$REL_DIR" "$BACKUP"
exec 9>"$STATE/lock"
flock -n 9 || exit 0   # 上一次还没跑完

log() { echo "$(date -u '+%F %T') $*" | tee -a "$LOG"; }
# 日志只留最近 3000 行
if [ -f "$LOG" ] && [ "$(wc -l < "$LOG")" -gt 4000 ]; then tail -n 3000 "$LOG" > "$LOG.tmp" && mv "$LOG.tmp" "$LOG"; fi

REL=$(curl -fsSL --max-time 20 "$RAW/$BR/tools/pvp_server/release.txt?$(date +%s)" | tr -d ' \r\n')
if ! echo "$REL" | grep -Eq '^[0-9a-f]{40}$'; then
  [ "$NOW" = 1 ] && log "读不到发布版本号（release.txt），这次不更新"
  exit 0
fi
CUR=$(basename "$(readlink "$LINK" 2>/dev/null)" 2>/dev/null)
if [ "$REL" = "$CUR" ]; then
  [ "$NOW" = 1 ] && log "已经是发布版本 ${REL:0:7}，不用更新"
  exit 0
fi
if [ -f "$STATE/bad-$REL" ] && [ "$NOW" = 0 ]; then
  exit 0   # 这个版本自检没过，等下一个版本号（手动 --now 会再试一次）
fi

# ---- 1. 下载 ----
STAGE=$REL_DIR/$REL
if [ ! -f "$STAGE/.complete" ]; then
  log "发现新版本 ${REL:0:7}（当前 ${CUR:0:7}），开始下载"
  rm -rf "$STAGE.part"; mkdir -p "$STAGE.part"
  if ! curl -fsSL --max-time 30 -o "$STAGE.part/files.txt" "$RAW/$REL/tools/pvp_server/files.txt"; then
    log "下载文件清单失败，下次再试"; rm -rf "$STAGE.part"; exit 1
  fi
  ok=1
  while read -r f; do
    f=${f%%#*}; f=$(echo "$f" | tr -d ' \r')
    [ -z "$f" ] && continue
    case "$f" in *..*|/*) log "清单里有不安全的路径：$f"; ok=0; break;; esac
    mkdir -p "$STAGE.part/$(dirname "$f")"
    if ! curl -fsSL --max-time 60 -o "$STAGE.part/$f" "$RAW/$REL/$f" || [ ! -s "$STAGE.part/$f" ]; then
      log "下载失败：$f"; ok=0; break
    fi
  done < "$STAGE.part/files.txt"
  if [ "$ok" != 1 ]; then rm -rf "$STAGE.part"; exit 1; fi
  printf 'config_version=5\n\n[application]\n\nconfig/name="zt-pvp-server"\nrun/main_scene="res://zt_pvp.tscn"\nconfig/features=PackedStringArray("4.3")\n' > "$STAGE.part/project.godot"
  touch "$STAGE.part/.complete"
  rm -rf "$STAGE"; mv "$STAGE.part" "$STAGE"
  chown -R ztpvp "$STAGE"
  log "下载完成 ${REL:0:7}"
fi

# ---- 2. 等空闲 ----
if [ "$NOW" = 0 ] && systemctl is-active -q zt-pvp && [ -f "$STATUS" ]; then
  M=$(grep -o '^matches=[0-9]*' "$STATUS" | cut -d= -f2); P=$(grep -o '^peers=[0-9]*' "$STATUS" | cut -d= -f2)
  T=$(grep -o '^t=[0-9]*' "$STATUS" | cut -d= -f2)
  if [ -n "$T" ] && [ $(( $(date +%s) - T )) -lt 60 ]; then
    [ -f "$STATE/wait-$REL" ] || date +%s > "$STATE/wait-$REL"
    W=$(( $(date +%s) - $(cat "$STATE/wait-$REL") ))
    if [ "${M:-0}" -gt 0 ] || { [ "${P:-0}" -gt 0 ] && [ "$W" -lt 1800 ]; }; then
      [ $(( W % 1800 )) -lt 300 ] && log "等空闲再更新：正在打 ${M:-0} 局，连着 ${P:-0} 人（已等 $((W/60)) 分钟）"
      exit 0
    fi
  fi
fi

# ---- 3. 自检 ----
T_DIR=$(mktemp -d /tmp/zt-selftest.XXXX); chown ztpvp "$T_DIR"
run_as() { runuser -u ztpvp -- env HOME="$T_DIR" "$@"; }
# 测试进程是 runuser→timeout→godot 一串，kill 外层杀不到 godot：按测试端口把整串都停掉
stop_tests() { pkill -f -- "--port=24697" 2>/dev/null; pkill -f -- "--rank-port=24696" 2>/dev/null; sleep 1; }
stop_tests
fail() {
  log "自检没过：$1（版本 ${REL:0:7} 不切换，旧版照常运行）"
  tail -n 15 "$T_DIR"/*.out 2>/dev/null | sed 's/^/    /' >> "$LOG"
  touch "$STATE/bad-$REL"
  stop_tests
  rm -rf "$T_DIR"
  exit 1
}
SP=""; CP=""; RP=""
log "自检 ${REL:0:7}：起测试服务器"
run_as timeout 200 "$GODOT" --headless --path "$STAGE" res://zt_pvp.tscn -- --pvp=server --port=24697 --fill-wait=1 --quit-after-matches=1 > "$T_DIR/server.out" 2>&1 &
SP=$!
for i in $(seq 1 150); do grep -q "PVP_SERVER ready" "$T_DIR/server.out" && break; grep -Eq "SCRIPT ERROR|Parse Error" "$T_DIR/server.out" && break; kill -0 $SP 2>/dev/null || break; sleep 1; done
grep -q "PVP_SERVER ready" "$T_DIR/server.out" || fail "测试服务器没启动成功"
if grep -Eq "SCRIPT ERROR|Parse Error|Failed to load script" "$T_DIR/server.out"; then fail "服务器脚本报错"; fi
AV=$(awk '/MemAvailable/ {print int($2/1024)}' /proc/meminfo)
if [ "${AV:-0}" -gt 350 ]; then
  run_as timeout 60 "$GODOT" --headless --path "$STAGE" res://zt_pvp.tscn -- --pvp=client --host=127.0.0.1 --port=24697 --bot --queue=cheese --name=自检 > "$T_DIR/client.out" 2>&1 &
  CP=$!
  for i in $(seq 1 50); do grep -q "PVP_CLIENT playing" "$T_DIR/client.out" && break; sleep 1; done
  grep -q "PVP_CLIENT playing" "$T_DIR/client.out" || fail "机器人手机端没能进局开打"
  sleep 8
  if grep -Eq "SCRIPT ERROR" "$T_DIR/server.out" "$T_DIR/client.out"; then fail "对局中脚本报错"; fi
  kill -0 $SP 2>/dev/null || fail "测试服务器打着打着退出了"
  log "自检：机器人手机端进局正常"
else
  log "自检：内存只剩 ${AV} MB，跳过机器人对局，只查启动"
fi
stop_tests

RANK_ON=0; RANK_CHANGED=0
if systemctl is-enabled -q zt-rank 2>/dev/null; then
  RANK_ON=1
  for f in scripts/pvp/pvp_rank_server.gd scripts/pvp/pvp_rank_wire.gd scripts/pvp/pvp_name_filter.gd scripts/pvp/name_block.dat scripts/pvp/pvp_main.gd zt_pvp.tscn; do
    cmp -s "$STAGE/$f" "$LINK/$f" || RANK_CHANGED=1
  done
  if [ "$RANK_CHANGED" = 1 ]; then
    mkdir -p "$T_DIR/rank"; cp "$RANK_DIR/rank.json" "$T_DIR/rank/" 2>/dev/null; chown -R ztpvp "$T_DIR/rank"
    run_as timeout 90 "$GODOT" --headless --path "$STAGE" res://zt_pvp.tscn -- --pvp=rank --rank-port=24696 --rank-dir="$T_DIR/rank" --geo="$RANK_DIR/geo.csv" > "$T_DIR/rank.out" 2>&1 &
    RP=$!
    for i in $(seq 1 60); do grep -q "RANK_SERVER ready" "$T_DIR/rank.out" && break; kill -0 $RP 2>/dev/null || break; sleep 1; done
    grep -q "RANK_SERVER ready" "$T_DIR/rank.out" || fail "排位中心用现有数据没启动成功"
    log "自检：排位中心读现有数据正常（$(grep -o 'players=[0-9]*' "$T_DIR/rank.out" | head -1)）"
    stop_tests
  fi
fi
rm -rf "$T_DIR"

# ---- 4. 切换 ----
if [ "$RANK_ON" = 1 ] && [ -d "$RANK_DIR" ]; then
  tar czf "$BACKUP/rank-$(date -u +%Y%m%d-%H%M%S).tgz" -C "$RANK_DIR" --exclude=geo.csv . 2>/dev/null
  ls -1t "$BACKUP"/rank-*.tgz 2>/dev/null | tail -n +21 | xargs -r rm -f   # 留最近 20 份
fi
PREV=$(readlink "$LINK")
swap_to() { ln -sfn "$1" "$LINK.new" && mv -Tf "$LINK.new" "$LINK"; }
wait_ready() {   # 服务名 关键字 开始时间
  for i in $(seq 1 120); do
    journalctl -u "$1" --since "@$3" --no-pager 2>/dev/null | grep -q "$2" && return 0
    sleep 1
  done
  return 1
}
restart_rank() {
  touch "$RANK_DIR/.quit"; chown ztpvp "$RANK_DIR/.quit"
  for i in $(seq 1 20); do [ -f "$RANK_DIR/.quit" ] || break; sleep 1; done
  sleep 2
  rm -f "$RANK_DIR/.quit"
  systemctl restart zt-rank
}
swap_to "$STAGE"
T0=$(date +%s)
systemctl restart zt-pvp
if ! wait_ready zt-pvp "PVP_SERVER ready" "$T0"; then
  log "新版本 ${REL:0:7} 重启后没启动成功，退回 $(basename "$PREV" | cut -c1-7)"
  touch "$STATE/bad-$REL"
  [ -n "$PREV" ] && swap_to "$PREV"; systemctl restart zt-pvp
  exit 1
fi
if [ "$RANK_ON" = 1 ] && [ "$RANK_CHANGED" = 1 ]; then
  T1=$(date +%s)
  restart_rank
  if ! wait_ready zt-rank "RANK_SERVER ready" "$T1"; then
    log "排位中心新版本没启动成功，整体退回上一版"
    touch "$STATE/bad-$REL"
    [ -n "$PREV" ] && swap_to "$PREV"; systemctl restart zt-pvp; systemctl restart zt-rank
    exit 1
  fi
fi
rm -f "$STATE/wait-$REL"
log "已更新到 ${REL:0:7}（上一版 $(basename "$PREV" | cut -c1-7)）$( [ "$RANK_CHANGED" = 1 ] && echo '，排位中心也已重启')"

# 只留当前、上一版和最近一个，别的旧目录删掉
ls -1dt "$REL_DIR"/*/ 2>/dev/null | sed 's#/$##' | while read -r d; do
  [ "$d" = "$STAGE" ] || [ "$d" = "$PREV" ] && continue
  echo "$d"
done | tail -n +2 | xargs -r rm -rf
exit 0
