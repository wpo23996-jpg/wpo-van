extends RefCounted
# 联机对局（服务器上的一局）。一台服务器可以同时跑很多局，每局一个 Match。
# 三个模式的规则都在这里，只在服务器上算：
#   cheese 奶酪争霸 3v3：金锅每 7 秒吐 1 块奶酪，走过去自动拾取；被击倒奶酪全部掉在原地；
#          一队手上合计 ≥10 块且领先，开始 15 秒倒计时，守住就赢；2 分 30 秒到时奶酪多的一方赢，平局加时 30 秒；
#          每 40 秒两侧鼠洞钻出 3 只老鼠，叼走地上的奶酪往回跑，打死老鼠奶酪掉出来。
#   soccer 奶酪足球 3v3：碰到球带球，挥锅射门、大招大力射门；先进 3 球或 2 分 30 秒到时进球多的一方赢，平局加时 30 秒金球。
#   guard  灶台守卫战 4 人合作：5 波老鼠沿路线冲向奶酪库，漏 1 只扣 1 条命（共 20 条）；打老鼠得金币，
#          站在炮塔位旁按建造花 50 金币造辣椒炮塔；守完 5 波赢，命扣光输。
# 空位和掉线玩家由服务器 AI 代打。

const R = preload("res://scripts/pvp/pvp_rules.gd")
const W = preload("res://scripts/pvp/pvp_wire.gd")
const L = preload("res://scripts/pvp/pvp_layout.gd")

const PH_WAIT: int = 0     # 等手机加载完（最多 12 秒）
const PH_COUNT: int = 1    # 开局倒数 3 秒
const PH_PLAY: int = 2
const PH_END: int = 3

const CHEESE_EVERY: float = 7.0
const CHEESE_WIN: int = 10
const HOLD_TIME: float = 15.0
const RAT_EVERY: float = 40.0
const MATCH_TIME: float = 150.0
const OVERTIME: float = 30.0
const GOALS_WIN: int = 3
const TURRET_COST: int = 50
const TURRET_RANGE: float = 5.5
const TURRET_CD: float = 0.7
const TURRET_DMG: float = 26.0
const WAVES: int = 5
const LIVES: int = 20

var id: int = 0
var mode: String = "cheese"
var stage: int = 1
var lay: Dictionary = {}
var size: int = 6
var players: Array = []
var names: Array = []
var is_ai: Array = []          # 这个座位是不是 AI（开局时定下：匹配时没人来就是 AI）
var away: Dictionary = {}      # slot -> true：真人掉线中，AI 临时代打
var tick: int = 0
var phase: int = PH_WAIT
var phase_t: float = 12.0
var time_left: float = MATCH_TIME
var overtime: bool = false
var rng := RandomNumberGenerator.new()
var next_id: int = 1
var rats: Array = []
var cheeses: Array = []
var ball_pos: Vector3 = Vector3.ZERO
var ball_vel: Vector3 = Vector3.ZERO
var turrets: Array = []        # [{pad, cd}]
var score: Array = [0, 0]      # 奶酪：两队手上奶酪合计；足球：进球数；守卫：未用
var hold_team: int = -1
var hold_left: float = 0.0
var pot_t: float = 3.0
var rat_t: float = 25.0
var reset_t: float = 0.0       # 足球进球后的停顿
var lives: int = LIVES
var wave: int = 0
var gold: int = 60
var to_spawn: int = 0
var spawn_t: float = 0.0
var gap_t: float = 3.0
var crate_hp: Dictionary = {}
var winner: int = -2           # -2 未结束，-1 平局，0/1 获胜队伍（守卫战 0 = 守住，1 = 失守）
var inq: Dictionary = {}
var last_seq: Dictionary = {}
var last_in: Dictionary = {}
var starved: Dictionary = {}
var skipped: Dictionary = {}
var ready: Dictionary = {}
var history: Array = []
var out_events: Array = []     # [slot 或 -1 表示全体, PackedByteArray]
var bot_state: Dictionary = {}
var stats: Dictionary = {"hits": 0, "kos": 0, "swings": 0, "goals": 0, "picks": 0, "rat_kills": 0, "leaks": 0, "crates": 0, "turrets": 0}


func setup(match_id: int, m: String, st: int, layout: Dictionary, seat_names: Array, seat_ai: Array, seed_v: int) -> void:
	id = match_id
	mode = m
	stage = st
	lay = L.copy(layout)
	size = 4 if mode == "guard" else 6
	names = seat_names
	is_ai = seat_ai
	rng.seed = seed_v
	var homes: Array = L.spawn_points(lay, mode)
	for i in size:
		var team: int = 0 if (mode == "guard" or i < 3) else 1
		players.append(R.new_player(i, team, homes[i]))
		inq[i] = {}
		last_seq[i] = 0
		last_in[i] = {"mx": 0.0, "mz": 0.0, "aim": 0.0, "atk": false, "ult": false, "build": false, "view": 0.0}
		starved[i] = 0
		skipped[i] = 0
		bot_state[i] = {"t": 0.0, "dir": Vector3.ZERO, "last": homes[i], "stuck": 0.0}
		if is_ai[i]:
			ready[i] = true
	for c in lay["crates"]:
		crate_hp[c] = 3
	if mode == "soccer":
		time_left = MATCH_TIME
	elif mode == "guard":
		time_left = 0.0
	ball_pos = Vector3.ZERO


func human_slots() -> Array:
	var out: Array = []
	for i in size:
		if not is_ai[i]:
			out.append(i)
	return out


func controlled_by_ai(slot: int) -> bool:
	return is_ai[slot] or away.has(slot)


func push_input(slot: int, inp: Dictionary) -> void:
	var q: Dictionary = inq[slot]
	var s: int = int(inp["seq"])
	if s > int(last_seq[slot]) and not q.has(s):
		q[s] = inp


func _next_input(slot: int) -> Dictionary:
	if controlled_by_ai(slot):
		return _bot_input(slot)
	var q: Dictionary = inq[slot]
	if q.size() > 5:
		var keys: Array = q.keys()
		keys.sort()
		var cut: int = int(keys[keys.size() - 3])
		for k in keys:
			if int(k) < cut:
				q.erase(k)
				skipped[slot] = int(skipped[slot]) + 1
		last_seq[slot] = cut - 1
	var want: int = int(last_seq[slot]) + 1
	if q.has(want):
		var inp: Dictionary = q[want]
		q.erase(want)
		last_seq[slot] = want
		last_in[slot] = inp
		return inp
	if int(last_seq[slot]) > 0:
		starved[slot] = int(starved[slot]) + 1
	var rep: Dictionary = (last_in[slot] as Dictionary).duplicate()
	rep["atk"] = false
	rep["ult"] = false
	rep["build"] = false
	return rep


# ---------------- 每一步 ----------------

func step() -> void:
	tick += 1
	if phase == PH_WAIT:
		phase_t -= R.DT
		var all_ready: bool = true
		for i in size:
			if not ready.has(i):
				all_ready = false
		if all_ready or phase_t <= 0.0:
			for i in size:
				if not ready.has(i):
					away[i] = true   # 加载太久还没进来：先由 AI 代打，进来后接管
			phase = PH_COUNT
			phase_t = 3.0
		return
	if phase == PH_COUNT:
		phase_t -= R.DT
		if phase_t <= 0.0:
			phase = PH_PLAY
			_ev_all(_ev(W.EV_START))
		return
	if phase == PH_END:
		phase_t += R.DT
		return
	if reset_t > 0.0:
		# 进球后的停顿：人照常能走（和手机端预测保持一致），但不结算攻击、球不动
		reset_t -= R.DT
		for p in players:
			R.step_player(lay, p, _next_input(int(p["slot"])))
		_record_history()
		return
	var swings: Array = []
	for p in players:
		var s: int = int(p["slot"])
		var inp: Dictionary = _next_input(s)
		var kind: int = R.step_player(lay, p, inp)
		if kind > 0:
			swings.append([p, inp, kind])
		if bool(inp.get("build", false)) and mode == "guard":
			_try_build(p)
	_record_history()
	for sw in swings:
		_resolve_swing(sw[0], sw[1], sw[2])
	match mode:
		"cheese":
			_cheese_rules()
		"soccer":
			_soccer_rules()
		"guard":
			_guard_rules()
	_rats_step()


func _record_history() -> void:
	var frame: Dictionary = {}
	for p in players:
		frame[int(p["slot"])] = [p["pos"], float(p["down"]) > 0.0]
	var rf: Dictionary = {}
	for r in rats:
		rf[int(r["id"])] = r["pos"]
	history.append([tick, frame, rf])
	if history.size() > R.REWIND_MAX + 4:
		history.pop_front()


func _hist_at(t: int) -> Array:
	for h in history:
		if int(h[0]) == t:
			return h
	return []


# ---------------- 出手判定 ----------------

func _resolve_swing(att: Dictionary, inp: Dictionary, kind: int) -> void:
	stats["swings"] = int(stats["swings"]) + 1
	var ult: bool = kind == 2
	var apos: Vector3 = att["pos"]
	var ayaw: float = float(att["yaw"])
	_ev_all(_ev(W.EV_SWING, [["u8", int(att["slot"])], ["u8", 1 if ult else 0], ["pos", apos], ["f", ayaw]]))
	# 倒回到出手玩家画面上看到的那一刻（AI 不需要倒回）
	var view_f: float = float(tick)
	if not controlled_by_ai(int(att["slot"])):
		view_f = clampf(float(inp.get("view", tick)), float(tick - R.REWIND_MAX), float(tick))
	var t0: int = int(floor(view_f))
	var fr: float = view_f - float(t0)
	var ha: Array = _hist_at(t0)
	var hb: Array = _hist_at(mini(t0 + 1, tick))
	var hit_comp: Array = []
	var hit_now: Array = []
	var any_hit: bool = false
	if mode != "guard":
		for v in players:
			if int(v["team"]) == int(att["team"]) or float(v["down"]) > 0.0:
				continue
			var vs: int = int(v["slot"])
			var then_pos: Vector3 = v["pos"]
			var then_down: bool = false
			if not ha.is_empty() and not hb.is_empty() and (ha[1] as Dictionary).has(vs) and (hb[1] as Dictionary).has(vs):
				then_pos = (ha[1][vs][0] as Vector3).lerp(hb[1][vs][0], fr)
				if (ha[1][vs][0] as Vector3).distance_to(hb[1][vs][0]) > 3.0:
					then_pos = hb[1][vs][0]
				then_down = ha[1][vs][1] or hb[1][vs][1]
			if not then_down and _hits(apos, ayaw, then_pos, ult):
				hit_comp.append(vs)
			if _hits(apos, ayaw, v["pos"], ult):
				hit_now.append(vs)
		for vs in hit_comp:
			_damage_player(att, players[vs], R.ULT_DAMAGE if ult else R.DAMAGE)
			any_hit = true
	for r in rats.duplicate():
		var rp: Vector3 = r["pos"]
		if not ha.is_empty() and not hb.is_empty() and (ha[2] as Dictionary).has(int(r["id"])) and (hb[2] as Dictionary).has(int(r["id"])):
			rp = (ha[2][int(r["id"])] as Vector3).lerp(hb[2][int(r["id"])], fr)
		if _hits(apos, ayaw, rp, ult):
			_damage_rat(att, r, R.ULT_DAMAGE if ult else R.DAMAGE)
			any_hit = true
	if any_hit:
		att["ult"] = minf(1.0, float(att["ult"]) + R.ULT_PER_HIT)
	# 木箱：扇形内的木箱掉 1 格耐久（大招 3 格），打碎后通行
	for c in crate_hp.keys():
		var cp: Vector3 = R.cell_pos(lay, c)
		if _hits(apos, ayaw, cp, ult, 0.9):
			crate_hp[c] = int(crate_hp[c]) - (3 if ult else 1)
			if int(crate_hp[c]) <= 0:
				crate_hp.erase(c)
				(lay["solid"] as Dictionary).erase(c)
				stats["crates"] = int(stats["crates"]) + 1
				_ev_all(_ev(W.EV_CRATE, [["u8", c.x], ["u8", c.y]]))
	if mode == "soccer":
		if _hits(apos, ayaw, ball_pos, ult, 0.7):
			var dir: Vector3 = Vector3(sin(ayaw), 0, cos(ayaw))
			ball_vel = dir * (24.0 if ult else 16.0)
			_ev_all(_ev(W.EV_KICK, [["u8", int(att["slot"])], ["u8", 1 if ult else 0]]))
	if not controlled_by_ai(int(att["slot"])):
		var e: StreamPeerBuffer = _ev_buf(W.EV_ATK)
		e.put_u32(int(inp.get("seq", 0)))
		e.put_u8(hit_comp.size())
		for vs in hit_comp:
			e.put_u8(vs)
		e.put_u8(hit_now.size())
		for vs in hit_now:
			e.put_u8(vs)
		out_events.append([int(att["slot"]), e.data_array])


func _hits(apos: Vector3, ayaw: float, target: Vector3, ult: bool, extra: float = R.RADIUS) -> bool:
	if ult:
		var d: Vector3 = target - apos
		d.y = 0.0
		return d.length() <= R.ULT_RADIUS + extra
	return R.in_arc(apos, ayaw, target, extra)


func _damage_player(att: Dictionary, v: Dictionary, dmg: float) -> void:
	v["hp"] = float(v["hp"]) - dmg
	var dir: Vector3 = (v["pos"] as Vector3) - (att["pos"] as Vector3)
	dir.y = 0.0
	dir = dir.normalized() if dir.length() > 0.01 else Vector3(sin(float(att["yaw"])), 0, cos(float(att["yaw"])))
	v["kv"] = dir * R.KNOCK
	stats["hits"] = int(stats["hits"]) + 1
	_ev_all(_ev(W.EV_HIT, [["u8", int(att["slot"])], ["u8", 0], ["u16", int(v["slot"])], ["f", dmg], ["f", maxf(0.0, float(v["hp"]))], ["pos", v["pos"]]]))
	if float(v["hp"]) <= 0.0:
		_ko(v, int(att["slot"]))


func _ko(v: Dictionary, by: int) -> void:
	v["hp"] = 0.0
	v["down"] = R.RESPAWN
	v["kv"] = Vector3.ZERO
	v["deaths"] = int(v["deaths"]) + 1
	if by >= 0 and by < players.size():
		players[by]["kos"] = int(players[by]["kos"]) + 1
	stats["kos"] = int(stats["kos"]) + 1
	_ev_all(_ev(W.EV_KO, [["u8", int(v["slot"])], ["u8", by if by >= 0 else 255]]))
	# 奶酪争霸：身上的奶酪全部撒在原地
	var n: int = int(v["carry"])
	v["carry"] = 0
	for i in n:
		var a: float = rng.randf() * TAU
		var to: Vector3 = R.push_out(lay, (v["pos"] as Vector3) + Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.6, 2.2), 0.4)
		_spawn_cheese(v["pos"], to)


func _damage_rat(att: Dictionary, r: Dictionary, dmg: float) -> void:
	r["hp"] = float(r["hp"]) - dmg
	var dir: Vector3 = Vector3.ZERO if att.is_empty() else (r["pos"] as Vector3) - (att["pos"] as Vector3)
	dir.y = 0.0
	if dir.length() > 0.01:
		r["pos"] = R.push_out(lay, (r["pos"] as Vector3) + dir.normalized() * 0.5, 0.45)
	_ev_all(_ev(W.EV_HIT, [["u8", int(att["slot"]) if not att.is_empty() else 255], ["u8", 1], ["u16", int(r["id"])], ["f", dmg], ["f", maxf(0.0, float(r["hp"]))], ["pos", r["pos"]]]))
	if float(r["hp"]) <= 0.0:
		_rat_die(r, att)


func _rat_die(r: Dictionary, att: Dictionary) -> void:
	rats.erase(r)
	stats["rat_kills"] = int(stats["rat_kills"]) + 1
	_ev_all(_ev(W.EV_RATDIE, [["u16", int(r["id"])], ["pos", r["pos"]]]))
	if mode == "guard":
		gold += 5
	if not att.is_empty() and att.has("ult"):
		att["ult"] = minf(1.0, float(att["ult"]) + R.ULT_PER_HIT)
	if bool(r["carry"]):
		_spawn_cheese(r["pos"], R.push_out(lay, (r["pos"] as Vector3) + Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)), 0.4))


# ---------------- 奶酪争霸 ----------------

func _spawn_cheese(from: Vector3, to: Vector3) -> void:
	cheeses.append({"id": next_id, "pos": to, "from": from, "fly": 0.5})
	next_id += 1


func _cheese_rules() -> void:
	time_left -= R.DT
	pot_t -= R.DT
	var on_floor: int = 0
	for ch in cheeses:
		if float(ch["fly"]) <= 0.0:
			on_floor += 1
	if pot_t <= 0.0:
		pot_t = CHEESE_EVERY
		if on_floor < 12:
			var pot: Vector2i = lay["pot"]
			for tries in 16:
				var c := Vector2i(pot.x + rng.randi_range(-3, 3), pot.y + rng.randi_range(-2, 2))
				if c.x >= 0 and c.y >= 0 and c.x < int(lay["cols"]) and c.y < int(lay["rows"]) and not (lay["solid"] as Dictionary).has(c):
					_spawn_cheese(R.cell_pos(lay, pot), R.cell_pos(lay, c) + Vector3(rng.randf_range(-0.4, 0.4), 0, rng.randf_range(-0.4, 0.4)))
					break
	for ch in cheeses.duplicate():
		if float(ch["fly"]) > 0.0:
			ch["fly"] = float(ch["fly"]) - R.DT
			continue
		for p in players:
			if float(p["down"]) <= 0.0 and (p["pos"] as Vector3).distance_to(ch["pos"]) < 1.1:
				p["carry"] = int(p["carry"]) + 1
				cheeses.erase(ch)
				stats["picks"] = int(stats["picks"]) + 1
				_ev_all(_ev(W.EV_PICK, [["u8", int(p["slot"])], ["u16", int(ch["id"])]]))
				break
	score = [0, 0]
	for p in players:
		score[int(p["team"])] += int(p["carry"])
	var lead: int = -1
	if score[0] >= CHEESE_WIN and score[0] > score[1]:
		lead = 0
	elif score[1] >= CHEESE_WIN and score[1] > score[0]:
		lead = 1
	if lead != hold_team:
		hold_team = lead
		hold_left = HOLD_TIME
	if hold_team >= 0:
		hold_left -= R.DT
		if hold_left <= 0.0:
			_finish(hold_team)
			return
	rat_t -= R.DT
	if rat_t <= 0.0:
		rat_t = RAT_EVERY
		for k in 3:
			var col: int = 0 if k % 2 == 0 else int(lay["cols"]) - 1
			var row: int = 0 if k < 2 else int(lay["rows"]) - 1
			_spawn_rat(R.cell_pos(lay, L._free_near(lay, Vector2i(col, row))), 70.0, 3.4)
	if time_left <= 0.0:
		if score[0] != score[1]:
			_finish(0 if score[0] > score[1] else 1)
		elif not overtime:
			overtime = true
			time_left = OVERTIME
			_ev_all(_ev(W.EV_OVERTIME))
		else:
			_finish(-1)


# ---------------- 足球 ----------------

func _soccer_rules() -> void:
	time_left -= R.DT
	ball_pos += ball_vel * R.DT
	ball_vel = ball_vel.lerp(Vector3.ZERO, minf(1.0, R.DT * 2.5))
	var lim_x: float = R.half_w(lay) - 0.8
	var lim_z: float = R.half_d(lay) - 0.8
	if absf(ball_pos.z) > lim_z:
		ball_pos.z = clampf(ball_pos.z, -lim_z, lim_z)
		ball_vel.z = -ball_vel.z * 0.82
	var scored: int = -1
	if ball_pos.x > lim_x and absf(ball_pos.z) < 2.8:
		scored = 0
	elif ball_pos.x < -lim_x and absf(ball_pos.z) < 2.8:
		scored = 1
	elif absf(ball_pos.x) > lim_x:
		ball_pos.x = clampf(ball_pos.x, -lim_x, lim_x)
		ball_vel.x = -ball_vel.x * 0.82
	# 球碰到实心格弹开
	var bc: Vector2i = R.pos_cell(lay, ball_pos)
	if (lay["solid"] as Dictionary).has(bc):
		var mid: Vector3 = R.cell_pos(lay, bc)
		var away_v: Vector3 = ball_pos - mid
		away_v.y = 0.0
		if absf(away_v.x) > absf(away_v.z):
			ball_vel.x = absf(ball_vel.x) * signf(away_v.x) * 0.8
		else:
			ball_vel.z = absf(ball_vel.z) * signf(away_v.z) * 0.8
		ball_pos = R.push_out(lay, ball_pos, 0.6)
	if scored >= 0:
		score[scored] += 1
		stats["goals"] = int(stats["goals"]) + 1
		_ev_all(_ev(W.EV_GOAL, [["u8", scored], ["u8", score[0]], ["u8", score[1]]]))
		if score[scored] >= GOALS_WIN or overtime:
			_finish(scored)
			return
		ball_pos = Vector3.ZERO
		ball_vel = Vector3.ZERO
		for p in players:
			p["pos"] = p["home"]
			p["kv"] = Vector3.ZERO
		reset_t = 2.0
		return
	for p in players:
		if float(p["down"]) <= 0.0 and (p["pos"] as Vector3).distance_to(ball_pos) < 1.25:
			var push: Vector3 = ball_pos - (p["pos"] as Vector3)
			push.y = 0.0
			if push.length() > 0.01 and ball_vel.length() < 8.0:
				ball_vel = push.normalized() * 8.0
	if time_left <= 0.0:
		if score[0] != score[1]:
			_finish(0 if score[0] > score[1] else 1)
		elif not overtime:
			overtime = true
			time_left = OVERTIME
			_ev_all(_ev(W.EV_OVERTIME))
		else:
			_finish(-1)


# ---------------- 守卫战 ----------------

func _try_build(p: Dictionary) -> void:
	if gold < TURRET_COST or float(p["down"]) > 0.0:
		return
	var pads: Array = lay["pads"]
	for i in pads.size():
		var used: bool = false
		for t in turrets:
			if int(t["pad"]) == i:
				used = true
		if not used and (pads[i] as Vector3).distance_to(p["pos"]) < 2.3:
			gold -= TURRET_COST
			turrets.append({"pad": i, "cd": 0.0})
			stats["turrets"] = int(stats["turrets"]) + 1
			_ev_all(_ev(W.EV_TURRET, [["u8", i], ["u8", int(p["slot"])]]))
			return


func _guard_rules() -> void:
	time_left += R.DT
	if to_spawn > 0:
		spawn_t -= R.DT
		if spawn_t <= 0.0:
			spawn_t = maxf(0.45, 1.1 - 0.08 * float(wave))
			to_spawn -= 1
			var path: Array = lay["path"]
			var at: Vector3 = path[0] if not path.is_empty() else R.cell_pos(lay, lay["spawns"][0])
			_spawn_rat(at + Vector3(0, 0, rng.randf_range(-0.4, 0.4)), 52.0 + 16.0 * float(wave) + 10.0 * float(stage), 2.3 + 0.12 * float(wave))
	elif rats.is_empty():
		if wave >= WAVES:
			_finish(0)
			return
		gap_t -= R.DT
		if gap_t <= 0.0:
			wave += 1
			to_spawn = 5 + wave * 2 + stage
			spawn_t = 0.3
			gap_t = 4.0
			if wave > 1:
				gold += 30
			_ev_all(_ev(W.EV_WAVE, [["u8", wave]]))
	for t in turrets:
		t["cd"] = float(t["cd"]) - R.DT
		if float(t["cd"]) > 0.0:
			continue
		var tp: Vector3 = lay["pads"][int(t["pad"])]
		var best: Dictionary = {}
		var bd: float = TURRET_RANGE
		for r in rats:
			var d: float = tp.distance_to(r["pos"])
			if d < bd:
				bd = d
				best = r
		if not best.is_empty():
			t["cd"] = TURRET_CD
			_ev_all(_ev(W.EV_SHOT, [["u8", int(t["pad"])], ["u16", int(best["id"])]]))
			_damage_rat({}, best, TURRET_DMG)
	if lives <= 0:
		_finish(1)


# ---------------- 老鼠 ----------------

func _spawn_rat(at: Vector3, hp: float, speed: float) -> void:
	rats.append({"id": next_id, "pos": at, "home": at, "yaw": 0.0, "hp": hp, "max": hp, "speed": speed, "carry": false, "wp": 1, "stuck": 0.0, "detour": Vector3.ZERO, "bite": 0.0})
	next_id += 1


func _rats_step() -> void:
	for r in rats.duplicate():
		var target: Vector3 = r["pos"]
		if mode == "guard":
			var path: Array = lay["path"]
			var wp: int = int(r["wp"])
			if wp >= path.size():
				rats.erase(r)
				lives -= 1
				stats["leaks"] = int(stats["leaks"]) + 1
				_ev_all(_ev(W.EV_LEAK, [["u16", int(r["id"])], ["u8", maxi(0, lives)]]))
				continue
			target = path[wp]
			if (r["pos"] as Vector3).distance_to(target) < 0.6:
				r["wp"] = wp + 1
		else:
			if bool(r["carry"]):
				target = r["home"]
				if (r["pos"] as Vector3).distance_to(target) < 0.8:
					rats.erase(r)   # 叼着奶酪钻回鼠洞：这块奶酪没了
					_ev_all(_ev(W.EV_RATGONE, [["u16", int(r["id"])]]))
					continue
			else:
				var best: Dictionary = {}
				var bd: float = 999.0
				for ch in cheeses:
					if float(ch["fly"]) > 0.0:
						continue
					var d: float = (r["pos"] as Vector3).distance_to(ch["pos"])
					if d < bd:
						bd = d
						best = ch
				if best.is_empty():
					target = R.cell_pos(lay, lay["pot"])
				else:
					target = best["pos"]
					if bd < 0.9:
						cheeses.erase(best)
						r["carry"] = true
						_ev_all(_ev(W.EV_RATGRAB, [["u16", int(r["id"])], ["u16", int(best["id"])]]))
		var dir: Vector3 = target - (r["pos"] as Vector3)
		dir.y = 0.0
		if (r["detour"] as Vector3) != Vector3.ZERO:
			dir = r["detour"]
			r["stuck"] = float(r["stuck"]) - R.DT
			if float(r["stuck"]) <= 0.0:
				r["detour"] = Vector3.ZERO
		if dir.length() > 0.05:
			var before: Vector3 = r["pos"]
			var step_v: Vector3 = dir.normalized() * float(r["speed"]) * R.DT
			r["pos"] = R.push_out(lay, before + step_v, 0.45)
			r["yaw"] = atan2(dir.x, dir.z)
			if (r["pos"] as Vector3).distance_to(before) < step_v.length() * 0.3 and (r["detour"] as Vector3) == Vector3.ZERO:
				var side: Vector3 = Vector3(-dir.z, 0, dir.x).normalized() * (1.0 if rng.randf() < 0.5 else -1.0)
				r["detour"] = side
				r["stuck"] = 0.6
		# 守卫战老鼠碰到人会咬（每秒 8 点）
		if mode == "guard":
			for p in players:
				if float(p["down"]) <= 0.0 and (p["pos"] as Vector3).distance_to(r["pos"]) < 1.0:
					p["hp"] = float(p["hp"]) - 8.0 * R.DT
					if float(p["hp"]) <= 0.0:
						_ko(p, -1)


# ---------------- AI 代打 ----------------

func _bot_input(slot: int) -> Dictionary:
	var me: Dictionary = players[slot]
	var bs: Dictionary = bot_state[slot]
	var pos: Vector3 = me["pos"]
	var target: Vector3 = pos
	var aim_at: Vector3 = Vector3.INF
	var atk: bool = false
	var build: bool = false
	var enemy: Dictionary = _nearest_enemy(me)
	var rat: Dictionary = _nearest_rat(pos)
	match mode:
		"cheese":
			var ch: Dictionary = _nearest_cheese(pos)
			if int(me["carry"]) >= 3 and hold_team == int(me["team"]):
				target = me["home"]
			elif not ch.is_empty() and (enemy.is_empty() or pos.distance_to(ch["pos"]) < pos.distance_to(enemy["pos"]) + 2.0):
				target = ch["pos"]
			elif not enemy.is_empty():
				target = enemy["pos"]
			if not rat.is_empty() and pos.distance_to(rat["pos"]) < R.REACH + 0.3:
				aim_at = rat["pos"]
		"soccer":
			var goal_x: float = R.half_w(lay) if int(me["team"]) == 0 else -R.half_w(lay)
			var to_goal: Vector3 = Vector3(goal_x, 0, 0) - ball_pos
			to_goal.y = 0.0
			target = ball_pos - to_goal.normalized() * 1.1
			# 每队一个守门（座位 2 / 5）：球不在自己半场时守在球门前
			var own_x: float = -goal_x
			if slot % 3 == 2 and signf(ball_pos.x) != signf(own_x):
				target = Vector3(own_x * 0.82, 0, clampf(ball_pos.z * 0.5, -2.4, 2.4))
			if pos.distance_to(ball_pos) < 2.4:
				var lined: bool = (ball_pos - pos).normalized().dot(to_goal.normalized()) > 0.6
				aim_at = Vector3(goal_x, 0, 0) if lined else ball_pos
				# 对准球门才大脚射门，否则多数时候带球调整
				atk = lined and rng.randf() < 0.25 or (not lined and rng.randf() < 0.05)
		"guard":
			var pads: Array = lay["pads"]
			if gold >= TURRET_COST and turrets.size() < pads.size() and slot % 2 == 0:
				for i in pads.size():
					var used: bool = false
					for t in turrets:
						if int(t["pad"]) == i:
							used = true
					if not used:
						target = pads[i]
						build = pos.distance_to(pads[i]) < 2.0
						break
			elif not rat.is_empty():
				target = rat["pos"]
	if aim_at == Vector3.INF and not enemy.is_empty() and pos.distance_to(enemy["pos"]) < R.REACH + 0.3:
		aim_at = enemy["pos"]
	if aim_at == Vector3.INF and mode == "guard" and not rat.is_empty() and pos.distance_to(rat["pos"]) < R.REACH + 0.3:
		aim_at = rat["pos"]
	var aim: float = float(me["yaw"])
	if aim_at != Vector3.INF:
		aim = atan2(aim_at.x - pos.x, aim_at.z - pos.z)
		if mode != "soccer":
			atk = rng.randf() < 0.35
	var mv: Vector3 = target - pos
	mv.y = 0.0
	# 卡住就往侧面绕一下
	bs["t"] = float(bs["t"]) - R.DT
	if float(bs["t"]) <= 0.0:
		bs["t"] = 0.5
		if (bs["last"] as Vector3).distance_to(pos) < 0.4 and mv.length() > 1.0:
			bs["dir"] = Vector3(-mv.z, 0, mv.x).normalized() * (1.0 if rng.randf() < 0.5 else -1.0)
			bs["stuck"] = 0.6
		bs["last"] = pos
	bs["stuck"] = float(bs["stuck"]) - R.DT
	if float(bs["stuck"]) > 0.0:
		mv = bs["dir"]
	if mv.length() < 0.6:
		mv = Vector3.ZERO
	elif mv.length() > 1.0:
		mv = mv.normalized()
	return {"mx": R.quant_axis(mv.x), "mz": R.quant_axis(mv.z), "aim": R.quant_yaw(aim), "atk": atk, "ult": float(me["ult"]) >= 1.0 and aim_at != Vector3.INF, "build": build, "view": float(tick)}


func _nearest_enemy(me: Dictionary) -> Dictionary:
	var best: Dictionary = {}
	var bd: float = 999.0
	if mode == "guard":
		return best
	for p in players:
		if int(p["team"]) == int(me["team"]) or float(p["down"]) > 0.0:
			continue
		var d: float = (me["pos"] as Vector3).distance_to(p["pos"])
		if d < bd:
			bd = d
			best = p
	return best


func _nearest_rat(pos: Vector3) -> Dictionary:
	var best: Dictionary = {}
	var bd: float = 999.0
	for r in rats:
		var d: float = pos.distance_to(r["pos"])
		if d < bd:
			bd = d
			best = r
	return best


func _nearest_cheese(pos: Vector3) -> Dictionary:
	var best: Dictionary = {}
	var bd: float = 999.0
	for ch in cheeses:
		if float(ch["fly"]) > 0.0:
			continue
		var d: float = pos.distance_to(ch["pos"])
		if d < bd:
			bd = d
			best = ch
	return best


# ---------------- 结束 ----------------

func _finish(win: int) -> void:
	if phase == PH_END:
		return
	phase = PH_END
	phase_t = 0.0
	winner = win
	var e: StreamPeerBuffer = _ev_buf(W.EV_END)
	e.put_8(win)
	e.put_16(score[0] if mode != "guard" else lives)
	e.put_16(score[1] if mode != "guard" else wave)
	e.put_u8(players.size())
	for p in players:
		W.put_player(e, p)
	_ev_all(e.data_array)


func board() -> Dictionary:
	var arr: Array = []
	for p in players:
		arr.append({"slot": p["slot"], "kos": p["kos"], "deaths": p["deaths"], "carry": p["carry"]})
	return {"winner": winner, "score": score.duplicate(), "lives": lives, "wave": wave, "players": arr}


# ---------------- 编码 ----------------

func _ev_buf(kind: int) -> StreamPeerBuffer:
	var b := W.buf()
	b.put_u8(W.T_EVENT)
	b.put_u32(tick)
	b.put_u8(kind)
	return b


func _ev(kind: int, fields: Array = []) -> PackedByteArray:
	var b: StreamPeerBuffer = _ev_buf(kind)
	for f in fields:
		match String(f[0]):
			"u8":
				b.put_u8(int(f[1]))
			"u16":
				b.put_u16(int(f[1]))
			"f":
				b.put_float(float(f[1]))
			"pos":
				W.put_pos(b, f[1])
	return b.data_array


func _ev_all(bytes: PackedByteArray) -> void:
	out_events.append([-1, bytes])


func snapshot_body() -> PackedByteArray:
	var b := W.buf()
	b.put_u8(phase)
	b.put_float(phase_t if phase != PH_PLAY else time_left)
	b.put_float(time_left)
	b.put_8(hold_team)
	b.put_float(hold_left)
	b.put_16(score[0])
	b.put_16(score[1])
	b.put_16(lives)
	b.put_16(wave)
	b.put_16(gold)
	b.put_u8(1 if overtime else 0)
	b.put_u8(players.size())
	for p in players:
		W.put_player(b, p)
		b.put_u8(1 if controlled_by_ai(int(p["slot"])) else 0)
	b.put_u8(mini(255, rats.size()))
	for i in mini(255, rats.size()):
		var r: Dictionary = rats[i]
		b.put_u16(int(r["id"]))
		W.put_pos(b, r["pos"])
		b.put_u8(posmod(roundi(float(r["yaw"]) / TAU * 256.0), 256))
		b.put_u8(clampi(roundi(float(r["hp"]) / maxf(1.0, float(r["max"])) * 255.0), 0, 255))
		b.put_u8(1 if bool(r["carry"]) else 0)
	b.put_u8(mini(255, cheeses.size()))
	for i in mini(255, cheeses.size()):
		var ch: Dictionary = cheeses[i]
		b.put_u16(int(ch["id"]))
		W.put_pos(b, ch["pos"])
		W.put_pos(b, ch["from"])
		b.put_u8(clampi(roundi(float(ch["fly"]) * 100.0), 0, 255))
	W.put_pos(b, ball_pos)
	W.put_pos(b, ball_vel)
	b.put_u8(turrets.size())
	for t in turrets:
		b.put_u8(int(t["pad"]))
	return b.data_array
