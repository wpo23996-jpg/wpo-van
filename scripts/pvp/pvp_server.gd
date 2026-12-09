extends Node
# 3v3 联机：服务器（裁判）。在云端以无界面方式运行同一个 Godot 工程，固定每秒算 30 次。
# 伤害、击倒、比分、随机数只在这里算；手机只发操作、收结果。没有任何一台手机当房主。

const R = preload("res://scripts/pvp/pvp_rules.gd")
const W = preload("res://scripts/pvp/pvp_wire.gd")

var port: int = 24680
var match_time: float = R.MATCH_TIME
var quit_after_end: bool = false
var wire: W
var tick: int = 0
var acc: float = 0.0
var last_t: float = 0.0
var players: Array = []          # 6 个座位
var peer_of_slot: Dictionary = {}  # slot -> peer id
var slot_of_peer: Dictionary = {}
var inq: Dictionary = {}          # slot -> {seq: input}
var last_seq: Dictionary = {}     # slot -> 最后处理的操作序号
var last_in: Dictionary = {}      # slot -> 最后一次操作（缺包时沿用移动）
var starved: Dictionary = {}
var skipped: Dictionary = {}
var history: Array = []           # 最近若干步每个角色的位置（命中倒回用）
var score: Array = [0, 0]
var time_left: float = 0.0
var started: bool = false
var ended: bool = false
var end_hold: float = 0.0
var stats: Dictionary = {"hits": 0, "kos": 0, "swings": 0, "comp_only": 0, "nocomp_only": 0}
var log_path: String = ""
var max_tick_ms: float = 0.0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--port="):
			port = int(a.substr(7))
		elif a.begins_with("--time="):
			match_time = float(a.substr(7))
		elif a == "--quit-after-end":
			quit_after_end = true
		elif a.begins_with("--log="):
			log_path = a.substr(6)
	Engine.max_fps = 240
	for i in 6:
		players.append(R.new_player(i))
		inq[i] = {}
		last_seq[i] = 0
		last_in[i] = {"mx": 0.0, "mz": 0.0, "aim": 0.0, "atk": false, "view": 0.0}
		starved[i] = 0
		skipped[i] = 0
	var peer := ENetMultiplayerPeer.new()
	var err: int = peer.create_server(port, 8)
	if err != OK:
		_out("PVP_SERVER error create_server %d" % err)
		get_tree().quit(1)
		return
	# 不让服务器替客户端互相转发（也不广播谁进谁出）：客户端之间不直接通信，只和裁判说话
	(multiplayer as SceneMultiplayer).server_relay = false
	multiplayer.multiplayer_peer = peer
	multiplayer.peer_disconnected.connect(_on_left)
	wire = W.new(multiplayer as SceneMultiplayer, 1)
	time_left = match_time
	last_t = W.now()
	_out("PVP_SERVER listening port=%d tick_rate=%d match=%.0fs" % [port, R.TICK_RATE, match_time])


func _out(s: String) -> void:
	print(s)
	if log_path != "":
		var f := FileAccess.open(log_path, FileAccess.READ_WRITE if FileAccess.file_exists(log_path) else FileAccess.WRITE)
		if f != null:
			f.seek_end()
			f.store_line(s)


func _on_left(id: int) -> void:
	if slot_of_peer.has(id):
		var s: int = slot_of_peer[id]
		slot_of_peer.erase(id)
		peer_of_slot.erase(s)
		_out("PVP_SERVER slot %d left (peer %d)" % [s, id])


func _process(_dt: float) -> void:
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
		_step()
		max_tick_ms = maxf(max_tick_ms, float(Time.get_ticks_usec() - t0) / 1000.0)
	if acc > R.DT * 5.0:
		acc = 0.0


func _handle(from: int, bytes: PackedByteArray) -> void:
	if bytes.is_empty():
		return
	var b := W.rd(bytes)
	var typ: int = b.get_u8()
	if typ == W.T_HELLO:
		var want: int = b.get_8()
		var slot: int = -1
		if want >= 0 and want < 6 and not peer_of_slot.has(want):
			slot = want
		else:
			for i in 6:
				if not peer_of_slot.has(i):
					slot = i
					break
		if slot < 0:
			return
		peer_of_slot[slot] = from
		slot_of_peer[from] = slot
		inq[slot] = {}
		last_seq[slot] = 0
		var o := W.buf()
		o.put_u8(W.T_WELCOME)
		o.put_u8(slot)
		o.put_u32(tick)
		o.put_float(match_time)
		wire.send(from, o.data_array, true)
		_out("PVP_SERVER slot %d joined (peer %d) team=%s" % [slot, from, "blue" if R.team_of(slot) == 0 else "red"])
		if peer_of_slot.size() >= 1:
			started = true
	elif typ == W.T_INPUT:
		if not slot_of_peer.has(from):
			return
		var slot2: int = slot_of_peer[from]
		var n: int = b.get_u8()
		var q: Dictionary = inq[slot2]
		for i in n:
			var inp: Dictionary = W.get_input(b)
			if int(inp["seq"]) > int(last_seq[slot2]) and not q.has(int(inp["seq"])):
				q[int(inp["seq"])] = inp
	elif typ == W.T_PING:
		var o2 := W.buf()
		o2.put_u8(W.T_PONG)
		o2.put_double(b.get_double())
		wire.send(from, o2.data_array, false)


func _next_input(slot: int) -> Dictionary:
	var q: Dictionary = inq[slot]
	# 手机发得比服务器快时积压，超过 5 个就跳到最新的 3 个，避免延迟越积越大
	if q.size() > 5:
		var keys: Array = q.keys()
		keys.sort()
		var cut: int = int(keys[keys.size() - 3])
		for k in keys:
			if int(k) < cut:
				q.erase(k)
				skipped[slot] = int(skipped[slot]) + 1
		if OS.get_environment("PVP_DEBUG") != "":
			_out("DBG skip slot=%d tick=%d to=%d" % [slot, tick, cut])
		last_seq[slot] = cut - 1
	var want: int = int(last_seq[slot]) + 1
	if q.has(want):
		var inp: Dictionary = q[want]
		q.erase(want)
		last_seq[slot] = want
		last_in[slot] = inp
		return inp
	if peer_of_slot.has(slot) and int(last_seq[slot]) > 0:
		starved[slot] = int(starved[slot]) + 1
		if OS.get_environment("PVP_DEBUG") != "":
			_out("DBG starve slot=%d tick=%d want=%d" % [slot, tick, want])
	var rep: Dictionary = (last_in[slot] as Dictionary).duplicate()
	rep["atk"] = false
	return rep


func _step() -> void:
	tick += 1
	if not started or ended:
		if ended:
			end_hold += R.DT
			if quit_after_end and end_hold > 3.0:
				get_tree().quit(0)
			if end_hold > 0.5:
				return   # 结算后停止发快照，让手机安静退出
		_send_snaps()
		return
	var swings: Array = []
	for p in players:
		var s: int = int(p["slot"])
		var inp: Dictionary = _next_input(s)
		if R.step_player(p, inp):
			swings.append([p, inp])
	var frame: Dictionary = {}
	for p in players:
		frame[int(p["slot"])] = [p["pos"], float(p["down"]) > 0.0]
	history.append([tick, frame])
	if history.size() > R.REWIND_MAX + 4:
		history.pop_front()
	for sw in swings:
		_resolve_swing(sw[0], sw[1])
	time_left -= R.DT
	if time_left <= 0.0:
		_finish()
	_send_snaps()


func _hist_at(t: int) -> Dictionary:
	for h in history:
		if int(h[0]) == t:
			return h[1]
	return {}


func _resolve_swing(att: Dictionary, inp: Dictionary) -> void:
	stats["swings"] = int(stats["swings"]) + 1
	# 倒回到出手玩家画面上看到的那一刻（最多 REWIND_MAX 步）再判定
	var want_back: float = float(tick) - float(inp["view"])
	if want_back > float(R.REWIND_MAX):
		stats["rewind_clamped"] = int(stats.get("rewind_clamped", 0)) + 1
	stats["rewind_sum"] = float(stats.get("rewind_sum", 0.0)) + want_back
	var view_f: float = clampf(float(inp["view"]), float(tick - R.REWIND_MAX), float(tick))
	var t0: int = int(floor(view_f))
	var fr: float = view_f - float(t0)
	var pa: Dictionary = _hist_at(t0)
	var pb: Dictionary = _hist_at(mini(t0 + 1, tick))
	var hit_comp: Array = []
	var hit_now: Array = []
	for v in players:
		if int(v["team"]) == int(att["team"]) or float(v["down"]) > 0.0:
			continue
		var vs: int = int(v["slot"])
		var then_pos: Vector3 = v["pos"]
		var then_down: bool = false
		if pa.has(vs) and pb.has(vs):
			then_pos = (pa[vs][0] as Vector3).lerp(pb[vs][0], fr)
			then_down = pa[vs][1] or pb[vs][1]
			if (pa[vs][0] as Vector3).distance_to(pb[vs][0]) > 3.0:
				then_pos = pb[vs][0]
		if not then_down and R.in_arc(att["pos"], float(att["yaw"]), then_pos):
			hit_comp.append(vs)
		if R.in_arc(att["pos"], float(att["yaw"]), v["pos"]):
			hit_now.append(vs)
	for vs in hit_comp:
		if not hit_now.has(vs):
			stats["comp_only"] = int(stats["comp_only"]) + 1
	for vs in hit_now:
		if not hit_comp.has(vs):
			stats["nocomp_only"] = int(stats["nocomp_only"]) + 1
	for vs in hit_comp:
		var v: Dictionary = players[vs]
		v["hp"] = float(v["hp"]) - R.DAMAGE
		var dir: Vector3 = (v["pos"] as Vector3) - (att["pos"] as Vector3)
		dir.y = 0.0
		dir = dir.normalized() if dir.length() > 0.01 else Vector3(sin(float(att["yaw"])), 0, cos(float(att["yaw"])))
		v["kv"] = dir * R.KNOCK
		stats["hits"] = int(stats["hits"]) + 1
		var e := W.buf()
		e.put_u8(W.T_EVENT)
		e.put_u32(tick)
		e.put_u8(W.EV_HIT)
		e.put_u8(int(att["slot"]))
		e.put_u8(vs)
		e.put_float(R.DAMAGE)
		e.put_float(maxf(0.0, float(v["hp"])))
		_broadcast(e.data_array, true)
		if float(v["hp"]) <= 0.0:
			v["hp"] = 0.0
			v["down"] = R.RESPAWN
			v["kv"] = Vector3.ZERO
			v["deaths"] = int(v["deaths"]) + 1
			att["kos"] = int(att["kos"]) + 1
			score[int(att["team"])] += 1
			stats["kos"] = int(stats["kos"]) + 1
			var k := W.buf()
			k.put_u8(W.T_EVENT)
			k.put_u32(tick)
			k.put_u8(W.EV_KO)
			k.put_u8(vs)
			k.put_u8(int(att["slot"]))
			_broadcast(k.data_array, true)
	if peer_of_slot.has(int(att["slot"])):
		var r := W.buf()
		r.put_u8(W.T_EVENT)
		r.put_u32(tick)
		r.put_u8(W.EV_ATK)
		r.put_u32(int(inp["seq"]))
		r.put_u8(hit_comp.size())
		for vs in hit_comp:
			r.put_u8(vs)
		r.put_u8(hit_now.size())
		for vs in hit_now:
			r.put_u8(vs)
		wire.send(int(peer_of_slot[int(att["slot"])]), r.data_array, true)


func _board() -> Dictionary:
	var arr: Array = []
	for p in players:
		arr.append({"slot": p["slot"], "hp": snappedf(float(p["hp"]), 0.01), "kos": p["kos"], "deaths": p["deaths"], "down": float(p["down"]) > 0.0})
	return {"score": score.duplicate(), "players": arr}


func _finish() -> void:
	ended = true
	var e := W.buf()
	e.put_u8(W.T_EVENT)
	e.put_u32(tick)
	e.put_u8(W.EV_END)
	e.put_u8(score[0])
	e.put_u8(score[1])
	for p in players:
		W.put_player(e, p)
	_broadcast(e.data_array, true)
	var st: Dictionary = stats.duplicate()
	st["tick"] = tick
	st["starved"] = starved.duplicate()
	st["skipped"] = skipped.duplicate()
	st["max_tick_ms"] = snappedf(max_tick_ms, 0.01)
	st["sent_kb"] = snappedf(float(wire.sent_bytes) / 1024.0, 0.1)
	_out("PVP_SERVER_FINAL " + JSON.stringify({"board": _board(), "stats": st}))


func _broadcast(bytes: PackedByteArray, reliable: bool) -> void:
	for s in peer_of_slot:
		wire.send(int(peer_of_slot[s]), bytes, reliable)


func _send_snaps() -> void:
	if peer_of_slot.is_empty():
		return
	var body := W.buf()
	body.put_float(time_left)
	body.put_u8(score[0])
	body.put_u8(score[1])
	body.put_u8(players.size())
	for p in players:
		W.put_player(body, p)
	var tail: PackedByteArray = body.data_array
	for s in peer_of_slot:
		var o := W.buf()
		o.put_u8(W.T_SNAP)
		o.put_u32(tick)
		o.put_u32(int(last_seq[s]))
		o.put_u8(mini(255, (inq[s] as Dictionary).size()))
		o.put_data(tail)
		wire.send(int(peer_of_slot[s]), o.data_array, false)
