extends Node
# 联机服务器（裁判 + 大厅）。在海外云服务器上以无界面方式运行同一个 Godot 工程：
#   godot --headless --path . res://zt_pvp.tscn -- --pvp=server [--port=24680] [--fill-wait=8]
# 大厅：手机按模式排队；凑满（3v3 6 人、守卫战 4 人）立刻开局，等了 --fill-wait 秒还不满就用 AI 补齐开局。
# 一台服务器同时跑多局，每局固定每秒算 30 步。伤害、比分、随机数只在这里算；没有任何一台手机当房主。
# 掉线：座位一直保留到这局结束，期间 AI 代打；手机重新连上并带上令牌就回到原座位继续打。

const R = preload("res://scripts/pvp/pvp_rules.gd")
const W = preload("res://scripts/pvp/pvp_wire.gd")
const L = preload("res://scripts/pvp/pvp_layout.gd")
const M = preload("res://scripts/pvp/pvp_match.gd")
const AI_NAMES: Array = ["番茄小厨", "锅铲达人", "辣椒酱酱", "奶酪猎手", "蜂蜜罐罐", "煎蛋侠", "饺子王", "胡椒粉", "寿司卷卷", "炸鸡腿", "芝士球", "小笼包"]
const MODES: Array = ["cheese", "soccer", "guard"]

var port: int = 24680
var fill_wait: float = 8.0
var quit_after: int = 0           # 测试用：结束这么多局后退出
var log_path: String = ""
var wire: W
var acc: float = 0.0
var last_t: float = 0.0
var layouts_ready: bool = false
var peers: Dictionary = {}        # peer -> {name, mode, at, match, slot}
var queues: Dictionary = {"cheese": [], "soccer": [], "guard": []}
var matches: Dictionary = {}      # id -> Match
var match_peers: Dictionary = {}  # id -> {slot: peer}
var tokens: Dictionary = {}       # token -> [match id, slot]
var match_tokens: Dictionary = {} # id -> {slot: token}
var ended_at: Dictionary = {}     # id -> 结束后经过的秒数
var next_match: int = 1
var finished: int = 0
var rng := RandomNumberGenerator.new()
var max_tick_ms: float = 0.0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--port="):
			port = int(a.substr(7))
		elif a.begins_with("--fill-wait="):
			fill_wait = float(a.substr(12))
		elif a.begins_with("--quit-after-matches="):
			quit_after = int(a.substr(21))
		elif a.begins_with("--log="):
			log_path = a.substr(6)
	rng.randomize()
	Engine.max_fps = 240
	var peer := ENetMultiplayerPeer.new()
	var err: int = peer.create_server(port, 64)
	if err != OK:
		_out("PVP_SERVER error create_server %d" % err)
		get_tree().quit(1)
		return
	# 不让服务器替手机互相转发，也不广播谁进谁出：手机之间不直接通信，只和裁判说话
	(multiplayer as SceneMultiplayer).server_relay = false
	multiplayer.multiplayer_peer = peer
	multiplayer.peer_disconnected.connect(_on_left)
	wire = W.new(multiplayer as SceneMultiplayer, 1)
	last_t = W.now()
	_out("PVP_SERVER listening port=%d fill_wait=%.0fs" % [port, fill_wait])
	# 预先读好所有地图（从 zt_arena 场景读，和画面同一张图）
	for m in MODES:
		for st in range(1, int(L.STAGES[m]) + 1):
			var lay: Dictionary = await L.extract(get_tree(), m, st)
			_out("PVP_SERVER layout %s:%d solid=%d crates=%d pads=%d path=%d" % [m, st, (lay["solid"] as Dictionary).size(), (lay["crates"] as Array).size(), (lay["pads"] as Array).size(), (lay["path"] as Array).size()])
	layouts_ready = true
	last_t = W.now()
	acc = 0.0
	_out("PVP_SERVER ready")


func _out(s: String) -> void:
	print(s)
	if log_path != "":
		var f := FileAccess.open(log_path, FileAccess.READ_WRITE if FileAccess.file_exists(log_path) else FileAccess.WRITE)
		if f != null:
			f.seek_end()
			f.store_line(s)


func _on_left(id: int) -> void:
	if not peers.has(id):
		return
	var info: Dictionary = peers[id]
	peers.erase(id)
	for m in queues:
		(queues[m] as Array).erase(id)
	_lobby_updates()
	if info.has("match") and matches.has(int(info["match"])):
		var mid: int = int(info["match"])
		var slot: int = int(info["slot"])
		var mt: M = matches[mid]
		if (match_peers[mid] as Dictionary).get(slot, -1) == id:
			(match_peers[mid] as Dictionary).erase(slot)
			if mt.phase != M.PH_END:
				mt.away[slot] = true
				mt._ev_all(mt._ev(W.EV_AWAY, [["u8", slot], ["u8", 1]]))
				_out("PVP_SERVER match %d slot %d disconnected -> AI takes over" % [mid, slot])


func _process(_dt: float) -> void:
	if wire == null:
		return
	for m in wire.pump():
		_handle(int(m[0]), m[1])
	var t: float = W.now()
	acc += t - last_t
	last_t = t
	var guard: int = 0
	while acc >= R.DT and guard < 5:
		acc -= R.DT
		guard += 1
		var t0: int = Time.get_ticks_usec()
		_tick()
		if layouts_ready:
			max_tick_ms = maxf(max_tick_ms, float(Time.get_ticks_usec() - t0) / 1000.0)
	if acc > R.DT * 5.0:
		acc = 0.0


func _handle(from: int, bytes: PackedByteArray) -> void:
	if bytes.is_empty():
		return
	var b := W.rd(bytes)
	var typ: int = b.get_u8()
	match typ:
		W.T_QUEUE:
			var mode: String = W.get_str(b)
			var nm: String = W.get_str(b)
			var tok: int = b.get_u64()
			if tok != 0 and _resume(from, tok, nm):
				return
			if tok != 0:
				var g := W.buf()
				g.put_u8(W.T_GONE)
				wire.send(from, g.data_array, true)
			if not MODES.has(mode):
				return
			for m in queues:
				(queues[m] as Array).erase(from)
			peers[from] = {"name": nm if nm != "" else "玩家", "mode": mode, "at": W.now()}
			(queues[mode] as Array).append(from)
			_out("PVP_SERVER queue %s peer=%d name=%s size=%d" % [mode, from, nm, (queues[mode] as Array).size()])
			_lobby_updates()
		W.T_CANCEL:
			for m in queues:
				(queues[m] as Array).erase(from)
			_lobby_updates()
		W.T_READY:
			if peers.has(from) and peers[from].has("match"):
				var mt: M = matches.get(int(peers[from]["match"]))
				if mt != null:
					var s: int = int(peers[from]["slot"])
					mt.ready[s] = true
					if mt.phase != M.PH_WAIT and mt.away.has(s):
						mt.away.erase(s)
						mt._ev_all(mt._ev(W.EV_AWAY, [["u8", s], ["u8", 0]]))
		W.T_INPUT:
			if not peers.has(from) or not peers[from].has("match"):
				return
			var mt2: M = matches.get(int(peers[from]["match"]))
			if mt2 == null:
				return
			var slot2: int = int(peers[from]["slot"])
			var n: int = b.get_u8()
			for i in n:
				mt2.push_input(slot2, W.get_input(b))
		W.T_PING:
			var o2 := W.buf()
			o2.put_u8(W.T_PONG)
			o2.put_double(b.get_double())
			wire.send(from, o2.data_array, false)


func _resume(from: int, tok: int, nm: String) -> bool:
	if not tokens.has(tok):
		return false
	var mid: int = int(tokens[tok][0])
	var slot: int = int(tokens[tok][1])
	var mt: M = matches.get(mid)
	if mt == null or mt.phase == M.PH_END:
		return false
	var old: int = (match_peers[mid] as Dictionary).get(slot, -1)
	if old != -1 and old != from and peers.has(old):
		peers[old].erase("match")
	match_peers[mid][slot] = from
	peers[from] = {"name": nm, "mode": mt.mode, "at": W.now(), "match": mid, "slot": slot}
	# 新连接的操作序号从 1 重新开始；手机重新加载完场景发 READY 后才收回 AI 的控制
	mt.last_seq[slot] = 0
	mt.inq[slot] = {}
	_send_matched(from, mt, slot, tok)
	_out("PVP_SERVER match %d slot %d resumed (peer %d)" % [mid, slot, from])
	return true


func _lobby_updates() -> void:
	for mode in queues:
		var q: Array = queues[mode]
		var cap: int = 4 if mode == "guard" else 6
		var oldest: float = W.now()
		for pid in q:
			oldest = minf(oldest, float(peers[pid]["at"]))
		for pid in q:
			var o := W.buf()
			o.put_u8(W.T_LOBBY)
			o.put_u8(mini(cap, q.size()))
			o.put_u8(cap)
			o.put_float(maxf(0.0, fill_wait - (W.now() - oldest)))
			wire.send(pid, o.data_array, true)


func _tick() -> void:
	if layouts_ready:
		_form_matches()
	for mid in matches.keys():
		var mt: M = matches[mid]
		mt.step()
		for ev in mt.out_events:
			var to: int = int(ev[0])
			var mp: Dictionary = match_peers[mid]
			if to < 0:
				for s in mp:
					wire.send(int(mp[s]), ev[1], true)
			elif mp.has(to):
				wire.send(int(mp[to]), ev[1], true)
		mt.out_events.clear()
		if mt.phase == M.PH_END:
			if not ended_at.has(mid):
				ended_at[mid] = 0.0
				finished += 1
				var st: Dictionary = mt.stats.duplicate()
				st["tick"] = mt.tick
				st["starved"] = mt.starved.duplicate()
				st["skipped"] = mt.skipped.duplicate()
				st["max_tick_ms"] = snappedf(max_tick_ms, 0.01)
				_out("PVP_MATCH_FINAL " + JSON.stringify({"id": mid, "mode": mt.mode, "stage": mt.stage, "names": mt.names, "ai": mt.is_ai, "away": mt.away.keys(), "board": mt.board(), "stats": st}))
			ended_at[mid] = float(ended_at[mid]) + R.DT
			if float(ended_at[mid]) > 0.5:
				if float(ended_at[mid]) > 8.0:
					_close_match(mid)
				continue
		_send_snaps(mid, mt)
	if quit_after > 0 and finished >= quit_after and matches.is_empty():
		_out("PVP_SERVER done")
		get_tree().quit(0)


func _close_match(mid: int) -> void:
	for s in (match_tokens.get(mid, {}) as Dictionary):
		tokens.erase(match_tokens[mid][s])
	for s in (match_peers.get(mid, {}) as Dictionary):
		var pid: int = match_peers[mid][s]
		if peers.has(pid):
			peers[pid].erase("match")
	matches.erase(mid)
	match_peers.erase(mid)
	match_tokens.erase(mid)
	ended_at.erase(mid)


func _form_matches() -> void:
	var changed: bool = false
	for mode in queues:
		var q: Array = queues[mode]
		if q.is_empty():
			continue
		var cap: int = 4 if mode == "guard" else 6
		var oldest: float = W.now()
		for pid in q:
			oldest = minf(oldest, float(peers[pid]["at"]))
		if q.size() < cap and W.now() - oldest < fill_wait:
			continue
		var humans: Array = q.slice(0, mini(cap, q.size()))
		for pid in humans:
			q.erase(pid)
		_start_match(mode, humans)
		changed = true
	if changed:
		_lobby_updates()


func _start_match(mode: String, humans: Array) -> void:
	var cap: int = 4 if mode == "guard" else 6
	var stage: int = rng.randi_range(1, int(L.STAGES[mode]))
	var lay: Dictionary = L.cache[L.key(mode, stage)]
	# 3v3 真人交替分到两队（蓝 0、红 3、蓝 1、红 4…），人少时两边尽量平均
	var order: Array = [0, 3, 1, 4, 2, 5] if cap == 6 else [0, 1, 2, 3]
	var seat_names: Array = []
	var seat_ai: Array = []
	var seat_peer: Dictionary = {}
	var ai_names: Array = AI_NAMES.duplicate()
	for i in cap:
		seat_names.append("")
		seat_ai.append(true)
	for k in humans.size():
		var s: int = order[k]
		seat_ai[s] = false
		seat_names[s] = String(peers[humans[k]]["name"])
		seat_peer[s] = humans[k]
	for i in cap:
		if seat_ai[i]:
			seat_names[i] = String(ai_names[rng.randi() % ai_names.size()])
			ai_names.erase(seat_names[i])
	var mid: int = next_match
	next_match += 1
	var mt := M.new()
	mt.setup(mid, mode, stage, lay, seat_names, seat_ai, rng.randi())
	matches[mid] = mt
	match_peers[mid] = seat_peer
	match_tokens[mid] = {}
	for s in seat_peer:
		var tok: int = absi((rng.randi() << 31) ^ rng.randi() ^ (mid << 8) ^ s) + 1
		tokens[tok] = [mid, s]
		match_tokens[mid][s] = tok
		var pid: int = seat_peer[s]
		peers[pid]["match"] = mid
		peers[pid]["slot"] = s
		_send_matched(pid, mt, s, tok)
	_out("PVP_SERVER match %d start mode=%s stage=%d humans=%d names=%s ai=%s" % [mid, mode, stage, humans.size(), str(seat_names), str(seat_ai)])


func _send_matched(pid: int, mt: M, slot: int, tok: int) -> void:
	var o := W.buf()
	o.put_u8(W.T_MATCHED)
	o.put_u32(mt.id)
	W.put_str(o, mt.mode)
	o.put_u8(mt.stage)
	o.put_u8(slot)
	o.put_u64(tok)
	o.put_u32(mt.tick)
	o.put_u8(mt.size)
	for i in mt.size:
		W.put_str(o, String(mt.names[i]))
		o.put_u8(1 if mt.is_ai[i] else 0)
	# 已经打碎的木箱（重连时用）
	var gone: Array = []
	for c in mt.lay["crates"]:
		if not mt.crate_hp.has(c):
			gone.append(c)
	o.put_u8(gone.size())
	for c in gone:
		o.put_u8(c.x)
		o.put_u8(c.y)
	wire.send(pid, o.data_array, true)


func _send_snaps(mid: int, mt: M) -> void:
	var mp: Dictionary = match_peers[mid]
	if mp.is_empty():
		return
	var tail: PackedByteArray = mt.snapshot_body()
	for s in mp:
		var o := W.buf()
		o.put_u8(W.T_SNAP)
		o.put_u32(mt.tick)
		o.put_u32(int(mt.last_seq[s]))
		o.put_u8(mini(255, (mt.inq[s] as Dictionary).size()))
		o.put_data(tail)
		wire.send(int(mp[s]), o.data_array, false)
