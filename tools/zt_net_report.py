#!/usr/bin/env python3
"""汇总 tools/zt_net_test.sh 的日志：每个客户端一行，最后检查 6 个客户端和服务器的最终比分是否完全一致。"""
import json, sys, os

def load(path, key):
    for line in open(path, encoding="utf-8"):
        if line.startswith(key + " "):
            return json.loads(line.split(" ", 1)[1])
    return None

d = sys.argv[1]
srv = load(os.path.join(d, "server.txt"), "PVP_MATCH_FINAL") or load(os.path.join(d, "server.txt"), "PVP_SERVER_FINAL")
rows = []
for i in range(6):
    if not os.path.exists(os.path.join(d, f"c{i}.txt")):
        continue   # 守卫战只有 4 个手机端
    c = load(os.path.join(d, f"c{i}.txt"), "PVP_CLIENT_FINAL")
    if c: rows.append(c)
print(f"# {d}")
print("| 座位 | 往返延迟 ms | 自己角色预测偏差 >10cm 次数 | 别人角色：停顿帧 / 瞬移帧 / 总帧 | 旧做法同一时刻：停顿帧 / 瞬移帧 | 命中判定一致（倒回 / 不倒回 / 总次数） | 最终比分与服务器一致 |")
print("|---|---|---|---|---|---|---|")
same_all = True


def _pl(ps):
    # 结算里每人只比客户端也收到的字段（服务器多记的 picks 等不算差异）
    return [{k: p.get(k) for k in ("slot", "kos", "deaths", "carry")} for p in (ps or [])]


for c in rows:
    if "end" in c:   # 第二阶段起的格式：比分、每人击倒/阵亡/携带、胜方、击倒和拾取事件数
        b = srv["board"] if srv else {}
        e = c["end"]
        want_ab = [b.get("lives"), b.get("wave")] if srv and srv.get("mode") == "guard" else b.get("score")   # 守卫战结算发的是剩余奶酪血和波数
        same = srv is not None and [e.get("a"), e.get("b")] == want_ab and _pl(e.get("players")) == _pl(b.get("players")) \
            and e.get("winner") == b.get("winner") and (c.get("reconnects", 0) > 0 or (c["events"].get("2", 0) == srv["stats"]["kos"] and c["events"].get("9", 0) == srv["stats"]["picks"]))
        # 中途断线的人：断线那几秒的击倒/拾取播报收不到，只比最终比分和每人数据
    else:
        same = srv is not None and c["end_board"] == srv["board"] and c["events_ko"] == srv["stats"]["kos"] and c["events_hit"] == srv["stats"]["hits"]
    same_all = same_all and same
    print(f"| {c['slot']} | {c['rtt_ms_avg']:.0f} | {c['pred_err_over_10cm']} / {c['pred_err_n']} | {c['freeze']} / {c['jump']} / {c['remote_frames']} | "
          f"{c['naive_freeze']} / {c['naive_jump']} | {c['agree_lagcomp']} / {c['agree_nocomp']} / {c['atk_results']} | {'是' if same else '否'} |" + (f" 重连 {c['reconnects']} 次" if c.get("reconnects") else ""))
if srv:
    st = srv["stats"]
    print(f"\n服务器：{st['tick']} 步，命中 {st['hits']}，击倒 {st['kos']}，比分 {srv['board']['score']}，单步最长 {st['max_tick_ms']} ms，缺操作 {st['starved']}，跳过 {st['skipped']}")
print("全部客户端最终比分、命中数、击倒数与服务器一致：" + ("是" if same_all and len(rows) == len([f for f in os.listdir(d) if f.startswith("c") and f.endswith(".txt")]) else "否"))
