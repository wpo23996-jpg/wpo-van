extends Node
# 3v3 联机：手机端。
#  · 自己的角色：按下就在本机先动（预测），同时把操作发给服务器；服务器结果回来后对账，有偏差就在几帧内平滑拉回。
#  · 别人的角色：比服务器晚 INTERP_TICKS 步显示，永远在两个已收到的位置之间平滑过渡，包到得快慢都看不出来。
#  · 顿帧、震屏、命中火花只在本机画面上做，不影响计算。
# 同时记录实测数据（预测偏差、别人角色的停顿/瞬移帧、命中判定一致率、最终比分是否和服务器一致），测试时写进日志。

const R = preload("res://scripts/pvp/pvp_rules.gd")
const W = preload("res://scripts/pvp/pvp_wire.gd")
const INTERP_TICKS: float = 3.0
const SEND_REDUNDANT: int = 6

var host: String = "127.0.0.1"
var port: int = 24680
var bot: bool = false
var want_slot: int = -1
var log_path: String = ""
var seed_v: int = 7
var quit_after_end: bool = false
var wire: W
var view: Node = null              # 画面（无界面运行时为空）

var slot: int = -1
var connected: bool = false
var seq: int = 0
var me: Dictionary = {}
var prev_pos: Vector3 = Vector3.ZERO
var vis_off: Vector3 = Vector3.ZERO
var pending: Array = []
var pred_hist: Dictionary = {}     # seq -> 预测位置
var knock_seqs: Dictionary = {}    # 被击退期间的 seq（这段的偏差是服务器判定命中造成的，不算预测错误）
var acc: float = 0.0
var last_t: float = 0.0
var tick_scale: float = 1.0
var snaps: Array = []              # [{tick, players{slot: p}, time_left, score}]
var last_snap_tick: int = -1
var clock_off: float = 0.0
var clock_set: bool = false
var last_rt: float = 0.0
var render_off: float = 0.0        # 画面用的时钟：最多以 ±8% 的速度追服务器时钟，避免时快时慢
var server_buf: int = 0
var time_left: float = 0.0
var score: Array = [0, 0]
var ended: bool = false
var end_board: Dictionary = {}
var rng := RandomNumberGenerator.new()
var bot_dir: Vector3 = Vector3.ZERO
var bot_t: float = 0.0
var manual: Dictionary = {"mx": 0.0, "mz": 0.0, "aim": 0.0, "atk": false}
var render: Dictionary = {}        # slot -> 当前显示状态
var naive: Dictionary = {}         # slot -> “收到就直接摆过去”的对照显示位置
var ping_t: float = 0.0
var trace: FileAccess = null       # --trace=文件：逐帧记下本机画面上每个角色的显示位置（离线渲染录屏用）
var rtts: Array = []

# ---- 实测数据 ----
var m_pred_err: Array = []
var m_knock_err: Array = []
var m_vis_max: float = 0.0
var m_frames: int = 0
var m_remote_frames: int = 0
var m_freeze: int = 0
var m_jump: int = 0
var m_naive_freeze: int = 0
var m_naive_jump: int = 0
var m_max_step: float = 0.0
var m_naive_max_step: float = 0.0
var m_extrap: int = 0
var m_swings: int = 0
var m_seen: Dictionary = {}        # seq -> 本机画面上看到被扫中的敌人
var m_agree_comp: int = 0
var m_agree_now: int = 0
var m_atk_results: int = 0
var m_events_hit: int = 0
var m_events_ko: int = 0
var m_snaps: int = 0
var m_snaps_late: int = 0
var m_start: float = 0.0
var m_fps_frames: int = 0


func _ready() -> void:
	var lag: float = 0.0
	var jit: float = 0.0
	var loss: float = 0.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--host="):
			host = a.substr(7)
		elif a.begins_with("--port="):
			port = int(a.substr(7))
		elif a == "--bot":
			bot = true
		elif a.begins_with("--slot="):
			want_slot = int(a.substr(7))
		elif a.begins_with("--lag="):
			lag = float(a.substr(6))
		elif a.begins_with("--jitter="):
			jit = float(a.substr(9))
		elif a.begins_with("--loss="):
			loss = float(a.substr(7)) / 100.0
		elif a.begins_with("--log="):
			log_path = a.substr(6)
		elif a.begins_with("--seed="):
			seed_v = int(a.substr(7))
		elif a == "--quit-after-end":
			quit_after_end = true
		elif a.begins_with("--trace="):
			trace = FileAccess.open(a.substr(8), FileAccess.WRITE)
	rng.seed = seed_v * 7919 + 13
	var peer := ENetMultiplayerPeer.new()
	var err: int = peer.create_client(host, port)
	if err != OK:
		_out("PVP_CLIENT error create_client %d" % err)
		get_tree().quit(1)
		return
	(multiplayer as SceneMultiplayer).server_relay = false
	multiplayer.multiplayer_peer = peer
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(func(): _out("PVP_CLIENT connection failed"))
	wire = W.new(multiplayer as SceneMultiplayer, seed_v)
	wire.lag_ms = lag
	wire.jitter_ms = jit
	wire.loss = loss
	last_t = W.now()
	if DisplayServer.get_name() != "headless":
		view = preload("res://scripts/pvp/pvp_view.gd").new()
		add_child(view)
	else:
		Engine.max_fps = 60   # 无界面测试时按手机 60 帧刷新
	_out("PVP_CLIENT start bot=%s lag=%.0fms jitter=±%.0fms loss=%.1f%%" % [bot, lag, jit, loss * 100.0])


func _out(s: String) -> void:
	print(s)
	if log_path != "":
		var f := FileAccess.open(log_path, FileAccess.READ_WRITE if FileAccess.file_exists(log_path) else FileAccess.WRITE)
		if f != null:
			f.seek_end()
			f.store_line(s)


func _on_connected() -> void:
	var o := W.buf()
	o.put_u8(W.T_HELLO)
	o.put_8(want_slot)
	wire.send(1, o.data_array, true)


func server_tick_now() -> float:
	return W.now() * float(R.TICK_RATE) + clock_off


func _process(dt: float) -> void:
	for m in wire.pump():
		_handle(m[1])
	if not connected:
		return
	m_frames += 1
	var t: float = W.now()
	acc += t - last_t
	last_t = t
	# 服务器那边排队的操作太少就稍微发快一点，太多就稍微发慢一点（相差 5% 以内，人感觉不到）
	tick_scale = 0.95 if server_buf < 1 else (1.05 if server_buf > 3 else 1.0)
	var step_dt: float = R.DT * tick_scale
	var guard: int = 0
	while acc >= step_dt and guard < 4:
		acc -= step_dt
		guard += 1
		_local_tick()
	if acc > step_dt * 4.0:
		acc = 0.0
	ping_t -= dt
	if ping_t <= 0.0 and not ended:
		ping_t = 0.5
		var o := W.buf()
		o.put_u8(W.T_PING)
		o.put_double(W.now())
		wire.send(1, o.data_array, false)
	_render(dt, clampf(acc / step_dt, 0.0, 1.0))


func _make_input() -> Dictionary:
	var inp: Dictionary
	if bot:
		inp = _bot_input()
	elif view != null:
		inp = view.read_input(me)
	else:
		inp = manual
	return {"mx": R.quant_axis(float(inp["mx"])), "mz": R.quant_axis(float(inp["mz"])), "aim": R.quant_yaw(float(inp["aim"])), "atk": bool(inp["atk"])}


func _local_tick() -> void:
	if me.is_empty() or ended:
		return
	seq += 1
	var inp: Dictionary = _make_input()
	inp["seq"] = seq
	inp["view"] = last_rt   # 画面上别人角色所处的服务器时间，服务器按这个时间倒回判定命中
	prev_pos = me["pos"]
	var swung: bool = R.step_player(me, inp)
	pending.append(inp)
	pred_hist[seq] = me["pos"]
	if (me["kv"] as Vector3).length() > 0.01:
		knock_seqs[seq] = true
	if swung:
		m_swings += 1
		_trace_ev(["swing", slot, snappedf(me["pos"].x, 0.001), snappedf(me["pos"].z, 0.001), snappedf(float(me["yaw"]), 0.001)])
		var seen: Array = []
		for s in render:
			var rs: Dictionary = render[s]
			if int(rs["team"]) != int(me["team"]) and not bool(rs["down"]) and R.in_arc(me["pos"], float(me["yaw"]), rs["pos"]):
				seen.append(int(s))
		m_seen[seq] = seen
		if view != null:
			view.local_swing(slot, me["pos"], float(me["yaw"]))
	var o := W.buf()
	o.put_u8(W.T_INPUT)
	var n: int = mini(SEND_REDUNDANT, pending.size())
	o.put_u8(n)
	for i in range(pending.size() - n, pending.size()):
		W.put_input(o, pending[i])
	wire.send(1, o.data_array, false)
	if pending.size() > 90:
		pending = pending.slice(pending.size() - 90)


func _bot_input() -> Dictionary:
	# 测试用机器人：找最近的敌人靠过去打，时不时绕一下，保证移动、转向、出手、被击退都会发生
	bot_t -= R.DT
	var mypos: Vector3 = me["pos"]
	var best: Dictionary = {}
	var bd: float = 999.0
	for s in render:
		var rs: Dictionary = render[s]
		if int(rs["team"]) == int(me["team"]) or bool(rs["down"]):
			continue
		var d: float = mypos.distance_to(rs["pos"])
		if d < bd:
			bd = d
			best = rs
	if bot_t <= 0.0:
		bot_t = rng.randf_range(0.35, 1.0)
		var a: float = rng.randf() * TAU
		bot_dir = Vector3(sin(a), 0, cos(a))
	var mv: Vector3 = bot_dir
	var aim: float = float(me["yaw"])
	var atk: bool = false
	if not best.is_empty():
		var to: Vector3 = (best["pos"] as Vector3) - mypos
		to.y = 0.0
		aim = atan2(to.x, to.z)
		if bd > 2.0:
			mv = (to.normalized() * 0.8 + bot_dir * 0.5).normalized()
		else:
			mv = Vector3(-to.z, 0, to.x).normalized() * (1.0 if int(me["slot"]) % 2 == 0 else -1.0) * 0.6
		atk = bd < R.REACH + 0.2 and rng.randf() < 0.5
	return {"mx": mv.x, "mz": mv.z, "aim": aim, "atk": atk}


func _handle(bytes: PackedByteArray) -> void:
	if bytes.is_empty():
		return
	var b := W.rd(bytes)
	var typ: int = b.get_u8()
	if typ == W.T_WELCOME:
		slot = b.get_u8()
		var st: int = b.get_u32()
		time_left = b.get_float()
		me = R.new_player(slot)
		prev_pos = me["pos"]
		connected = true
		m_start = W.now()
		last_t = W.now()
		acc = 0.0
		clock_off = float(st) - W.now() * float(R.TICK_RATE)
		render_off = clock_off
		_out("PVP_CLIENT joined slot=%d team=%s" % [slot, "blue" if R.team_of(slot) == 0 else "red"])
		if trace != null:
			trace.store_line(JSON.stringify({"hdr": {"slot": slot, "lag": wire.lag_ms, "jitter": wire.jitter_ms, "loss": wire.loss}}))
		if view != null:
			view.setup(slot)
	elif typ == W.T_SNAP:
		_on_snap(b)
	elif typ == W.T_EVENT:
		_on_event(b)
	elif typ == W.T_PONG:
		var sent: float = b.get_double()
		rtts.append((W.now() - sent) * 1000.0)


func _on_snap(b: StreamPeerBuffer) -> void:
	var tick: int = b.get_u32()
	var ack: int = b.get_u32()
	server_buf = b.get_u8()
	m_snaps += 1
	if tick <= last_snap_tick:
		m_snaps_late += 1   # 晚到的旧快照直接丢掉
		return
	last_snap_tick = tick
	var tl: float = b.get_float()
	var s0: int = b.get_u8()
	var s1: int = b.get_u8()
	var n: int = b.get_u8()
	var ps: Dictionary = {}
	for i in n:
		var p: Dictionary = W.get_player(b)
		ps[int(p["slot"])] = p
	time_left = tl
	score = [s0, s1]
	snaps.append({"tick": tick, "players": ps})
	while snaps.size() > 40:
		snaps.pop_front()
	# 服务器时钟估计：早到的包快速跟上，晚到的包慢慢跟，保证显示时间总在已收到的数据范围里
	var sample: float = float(tick) - W.now() * float(R.TICK_RATE)
	if not clock_set:
		clock_off = sample
		render_off = sample
		clock_set = true
	elif sample > clock_off:
		clock_off = lerpf(clock_off, sample, 0.3)
	else:
		clock_off = lerpf(clock_off, sample, 0.02)
	if slot < 0 or not ps.has(slot) or me.is_empty():
		return
	# ---- 对账：服务器说的自己 + 还没被确认的操作重放一遍 ----
	var srv: Dictionary = ps[slot]
	if pred_hist.has(ack) and float(srv["down"]) <= 0.0:
		var e: float = (pred_hist[ack] as Vector3).distance_to(srv["pos"])
		if knock_seqs.has(ack) or (srv["kv"] as Vector3).length() > 0.01:
			m_knock_err.append(e)
		else:
			m_pred_err.append(e)
			if e > 0.1 and OS.get_environment("PVP_DEBUG") != "":
				_out("DBG pred_err %.3f ack=%d tick=%d buf=%d pending=%d" % [e, ack, tick, server_buf, pending.size()])
	var old_pos: Vector3 = me["pos"]
	var keep_cd: float = float(me["cd"])
	me = R.copy_player(srv)
	me["cd"] = srv["cd"]
	var still: Array = []
	for inp in pending:
		if int(inp["seq"]) > ack:
			still.append(inp)
			R.step_player(me, inp)
			pred_hist[int(inp["seq"])] = me["pos"]
	pending = still
	for k in pred_hist.keys():
		if int(k) <= ack:
			pred_hist.erase(k)
			knock_seqs.erase(k)
	var shift: Vector3 = (me["pos"] as Vector3) - old_pos
	if shift.length() > 3.0:
		vis_off = Vector3.ZERO   # 复活传送：直接到位
	else:
		vis_off -= shift
	prev_pos += shift
	m_vis_max = maxf(m_vis_max, vis_off.length())
	keep_cd = keep_cd


func _on_event(b: StreamPeerBuffer) -> void:
	var _tick: int = b.get_u32()
	var kind: int = b.get_u8()
	if kind == W.EV_HIT:
		var att: int = b.get_u8()
		var vic: int = b.get_u8()
		var dmg: float = b.get_float()
		var hp: float = b.get_float()
		m_events_hit += 1
		_trace_ev(["hit", att, vic, dmg, hp])
		if view != null:
			view.on_hit(att, vic, dmg, hp, vic == slot or att == slot)
	elif kind == W.EV_KO:
		var vic2: int = b.get_u8()
		var by: int = b.get_u8()
		m_events_ko += 1
		_trace_ev(["ko", vic2, by])
		if view != null:
			view.on_ko(vic2, by)
	elif kind == W.EV_ATK:
		var sq: int = b.get_u32()
		var nc: int = b.get_u8()
		var comp: Array = []
		for i in nc:
			comp.append(b.get_u8())
		var nn: int = b.get_u8()
		var now_l: Array = []
		for i in nn:
			now_l.append(b.get_u8())
		if m_seen.has(sq):
			var seen: Array = m_seen[sq]
			m_atk_results += 1
			if _same(seen, comp):
				m_agree_comp += 1
			if _same(seen, now_l):
				m_agree_now += 1
			m_seen.erase(sq)
	elif kind == W.EV_END:
		var a: int = b.get_u8()
		var c: int = b.get_u8()
		var arr: Array = []
		for i in 6:
			var p: Dictionary = W.get_player(b)
			arr.append({"slot": p["slot"], "hp": snappedf(float(p["hp"]), 0.01), "kos": p["kos"], "deaths": p["deaths"], "down": float(p["down"]) > 0.0})
		end_board = {"score": [a, c], "players": arr}
		ended = true
		_trace_ev(["end", end_board])
		_report()
		if view != null:
			view.on_end(end_board, slot)
		if quit_after_end:
			get_tree().create_timer(1.0).timeout.connect(func(): get_tree().quit(0))


func _trace_ev(e: Array) -> void:
	if trace != null:
		trace.store_line(JSON.stringify({"t": snappedf(W.now() - m_start, 0.0001), "ev": e}))
		trace.flush()


func _same(a: Array, b: Array) -> bool:
	if a.size() != b.size():
		return false
	for x in a:
		if not b.has(x):
			return false
	return true


func _snap_pair(rt: float) -> Array:
	# 找到显示时间两侧的两张快照
	for i in range(snaps.size() - 1, 0, -1):
		if float(snaps[i - 1]["tick"]) <= rt:
			return [snaps[i - 1], snaps[i]]
	return []


func _render(dt: float, alpha: float) -> void:
	if me.is_empty():
		return
	vis_off = vis_off * exp(-dt * 14.0)
	var my_pos: Vector3 = prev_pos.lerp(me["pos"], alpha) + vis_off
	render[slot] = {"slot": slot, "team": me["team"], "pos": my_pos, "yaw": me["yaw"], "hp": me["hp"], "down": float(me["down"]) > 0.0,
		"moving": me["moving"], "atk_n": me["atk_n"], "ammo": me["ammo"]}
	if snaps.is_empty():
		return
	if absf(clock_off - render_off) > 3.0:
		render_off = clock_off
	else:
		render_off = move_toward(render_off, clock_off, dt * float(R.TICK_RATE) * 0.08)
	var rt: float = W.now() * float(R.TICK_RATE) + render_off - INTERP_TICKS
	last_rt = rt
	var pair: Array = _snap_pair(rt)
	var newest: Dictionary = snaps[snaps.size() - 1]
	if rt > float(newest["tick"]):
		m_extrap += 1   # 显示时间追上了最新快照：只能停在最后位置（停顿的来源）
	var a: Dictionary
	var b: Dictionary
	var f: float = 0.0
	if pair.is_empty():
		a = newest
		b = newest
	else:
		a = pair[0]
		b = pair[1]
		f = clampf((rt - float(a["tick"])) / maxf(1.0, float(b["tick"]) - float(a["tick"])), 0.0, 1.0)
	for s in (b["players"] as Dictionary):
		if int(s) == slot:
			continue
		var pb: Dictionary = b["players"][s]
		var pa: Dictionary = (a["players"] as Dictionary).get(s, pb)
		var pos: Vector3 = (pa["pos"] as Vector3).lerp(pb["pos"], f)
		if (pa["pos"] as Vector3).distance_to(pb["pos"]) > 3.0:
			pos = pb["pos"]
		var old: Dictionary = render.get(s, {})
		var yaw: float = lerp_angle(float(pa["yaw"]), float(pb["yaw"]), f)
		render[s] = {"slot": s, "team": pb["team"], "pos": pos, "yaw": yaw, "hp": pb["hp"], "down": float(pb["down"]) > 0.0,
			"moving": pb["moving"], "atk_n": pb["atk_n"], "ammo": pb["ammo"]}
		# ---- 平滑度实测：和“收到就直接摆过去”的做法同时算，对比停顿帧和瞬移帧 ----
		var true_speed: float = 0.0
		if not pair.is_empty():
			true_speed = (pa["pos"] as Vector3).distance_to(pb["pos"]) / (maxf(1.0, float(b["tick"]) - float(a["tick"])) * R.DT)
		var alive: bool = float(pa["down"]) <= 0.0 and float(pb["down"]) <= 0.0
		if not old.is_empty() and alive and true_speed < 20.0:
			var step: float = (old["pos"] as Vector3).distance_to(pos)
			var nv: Vector3 = (newest["players"] as Dictionary).get(s, pb)["pos"]
			var nstep: float = (naive.get(s, nv) as Vector3).distance_to(nv)
			if true_speed > 1.5 and dt > 0.0:
				m_remote_frames += 1
				m_max_step = maxf(m_max_step, step)
				m_naive_max_step = maxf(m_naive_max_step, nstep)
				var expect: float = true_speed * dt
				if step < expect * 0.25:
					m_freeze += 1
				elif step > expect * 2.5 + 0.02:
					m_jump += 1
				if nstep < expect * 0.25:
					m_naive_freeze += 1
				elif nstep > expect * 2.5 + 0.02:
					m_naive_jump += 1
		naive[s] = (newest["players"] as Dictionary).get(s, pb)["pos"]
	if trace != null:
		var rows: Array = []
		for s2 in render:
			var r2: Dictionary = render[s2]
			var nv2: Vector3 = naive.get(s2, r2["pos"]) if int(s2) != slot else (newest["players"] as Dictionary).get(slot, r2)["pos"]
			rows.append([int(s2), snappedf(r2["pos"].x, 0.001), snappedf(r2["pos"].z, 0.001), snappedf(float(r2["yaw"]), 0.001), 1 if r2["down"] else 0, 1 if r2["moving"] else 0, int(r2["atk_n"]), snappedf(float(r2["hp"]), 0.1),
				snappedf(nv2.x, 0.001), snappedf(nv2.z, 0.001)])
		trace.store_line(JSON.stringify({"t": snappedf(W.now() - m_start, 0.0001), "f": rows, "tl": snappedf(time_left, 0.01), "sc": score, "ping": snappedf(_ping(), 0.1), "ammo": snappedf(float(me["ammo"]), 0.01)}))
	if view != null:
		view.frame(dt, render, slot, {"time": time_left, "score": score, "ping": _ping(), "loss": wire.loss, "ammo": me["ammo"], "hp": me["hp"]})


func _ping() -> float:
	if rtts.is_empty():
		return 0.0
	var s: float = 0.0
	var k: int = mini(8, rtts.size())
	for i in range(rtts.size() - k, rtts.size()):
		s += float(rtts[i])
	return s / float(k)


static func _pct(arr: Array, q: float) -> float:
	if arr.is_empty():
		return 0.0
	var c: Array = arr.duplicate()
	c.sort()
	return float(c[clampi(int(float(c.size() - 1) * q), 0, c.size() - 1)])


func _report() -> void:
	var last_board: Dictionary = {}
	if not snaps.is_empty():
		var arr: Array = []
		var ps: Dictionary = snaps[snaps.size() - 1]["players"]
		for i in 6:
			var p: Dictionary = ps.get(i, {})
			if not p.is_empty():
				arr.append({"slot": p["slot"], "kos": p["kos"], "deaths": p["deaths"]})
		last_board = {"score": score.duplicate(), "players": arr}
	var rt_sorted: Array = rtts.duplicate()
	var secs: float = maxf(0.001, W.now() - m_start)
	var rep: Dictionary = {
		"slot": slot, "secs": snappedf(secs, 0.1), "fps": snappedf(float(m_frames) / secs, 0.1),
		"rtt_ms_avg": snappedf(_avg(rt_sorted), 0.1), "rtt_ms_p95": snappedf(_pct(rt_sorted, 0.95), 0.1),
		"snaps": m_snaps, "snaps_late_dropped": m_snaps_late, "packets_dropped_by_sim": wire.dropped,
		"pred_err_n": m_pred_err.size(), "pred_err_p50": snappedf(_pct(m_pred_err, 0.5), 0.0001), "pred_err_p95": snappedf(_pct(m_pred_err, 0.95), 0.0001),
		"pred_err_max": snappedf(_pct(m_pred_err, 1.0), 0.0001), "pred_err_over_10cm": m_pred_err.filter(func(x): return x > 0.1).size(),
		"knock_err_n": m_knock_err.size(), "knock_err_p95": snappedf(_pct(m_knock_err, 0.95), 0.001), "vis_offset_max": snappedf(m_vis_max, 0.001),
		"remote_frames": m_remote_frames, "freeze": m_freeze, "jump": m_jump, "max_step": snappedf(m_max_step, 0.001),
		"naive_freeze": m_naive_freeze, "naive_jump": m_naive_jump, "naive_max_step": snappedf(m_naive_max_step, 0.001), "extrap_frames": m_extrap,
		"swings": m_swings, "atk_results": m_atk_results, "agree_lagcomp": m_agree_comp, "agree_nocomp": m_agree_now,
		"events_hit": m_events_hit, "events_ko": m_events_ko, "end_board": end_board, "last_snap_board": last_board,
		"sent_kb": snappedf(float(wire.sent_bytes) / 1024.0, 0.1), "recv_kb": snappedf(float(wire.recv_bytes) / 1024.0, 0.1)}
	_out("PVP_CLIENT_FINAL " + JSON.stringify(rep))


static func _avg(arr: Array) -> float:
	if arr.is_empty():
		return 0.0
	var s: float = 0.0
	for x in arr:
		s += float(x)
	return s / float(arr.size())
