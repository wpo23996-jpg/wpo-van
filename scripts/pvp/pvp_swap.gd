extends RefCounted
# 联机服务器上的新玩法 ④「换身汤」（模式 id "swap"；服务器里 mode 仍是 "soccer"，rule == "swap"），
# 规则和单机 scripts/zt_swap.gd 一样，数字共用 scripts/pvp/zt_swap_k.gd：
#   奶酪足球照常（先进 2 球赢）。中圈附近偶尔出一碗换身汤，走过去就捡到；拿着汤（没持球）时按攻击 = 朝瞄准方向泼。
#   泼中对方的人：两人交换控制 8 秒——身体 A 吃灵魂 B 的输入、身体 B 吃灵魂 A 的输入，两个身体的 team 也互换
#   （控制跟着灵魂走：开着对手身体的人照自己队打、往对方门踢）。任何一个倒下、有人进球、时间到就换回。
# 状态在 match.swap：on、pos、next、holder、shots[{pos, dir, team, src, left}]、pairs[{a, b, t}]、sc。
# 手机端画面：快照末尾（put_snap）+ EV_SWAP 事件（k a b，k 见 zt_swap_k.gd 的 EV_*），由 pvp_arena_link 调 zt_swap 的 net_view 画。

const K = preload("res://scripts/pvp/zt_swap_k.gd")
const R = preload("res://scripts/pvp/pvp_rules.gd")
const W = preload("res://scripts/pvp/pvp_wire.gd")


static func setup(m: Object) -> void:
	m.swap = {"on": false, "pos": Vector3.ZERO, "next": K.FIRST_T, "holder": -1, "shots": [], "pairs": [], "sc": [0, 0]}


static func _ev(m: Object, kind: int, a: int, b: int = -1) -> void:
	m.stats["swap_%d" % kind] = int(m.stats.get("swap_%d" % kind, 0)) + 1
	m._ev_all(m._ev(W.EV_SWAP, [["u8", kind], ["u8", a if a >= 0 else 255], ["u8", b if b >= 0 else 255]]))


static func partner(m: Object, s: int) -> int:
	for p in m.swap["pairs"]:
		if int(p["a"]) == s:
			return int(p["b"])
		if int(p["b"]) == s:
			return int(p["a"])
	return -1


static func swapped(m: Object, s: int) -> bool:
	return partner(m, s) >= 0


# 身体 s 这一步吃谁的输入：没换身 = 自己；换身中 = 对面那个人的灵魂（真人发来的操作，或人机按这个身体现在的队伍算）
static func input_for(m: Object, s: int) -> Dictionary:
	var src: int = partner(m, s)
	if src < 0:
		return m._next_input(s)
	if m.controlled_by_ai(src):
		return m._bot_input(s)
	return m._next_input(src)


static func _alive(p: Dictionary) -> bool:
	return float(p["down"]) <= 0.0


# 拿着汤、没持球时按攻击 = 泼汤（不挥锅）。瞄准方向 ±0.45 弧度内 9 米有人就对准他（手机点一下也会自动瞄）
static func filter_input(m: Object, p: Dictionary, inp: Dictionary) -> Dictionary:
	var s: int = int(p["slot"])
	if int(m.swap["holder"]) != s or not bool(inp.get("atk", false)) or m.ball_holder == s or not _alive(p) or swapped(m, s):
		return inp
	var yaw: float = float(inp.get("aim", 0.0))
	var best_d: float = K.AUTO_R
	for o in m.players:
		if int(o["team"]) == int(p["team"]) or not _alive(o) or swapped(m, int(o["slot"])) or bool(o.get("hid", false)):
			continue
		var d: Vector3 = (o["pos"] as Vector3) - (p["pos"] as Vector3)
		d.y = 0.0
		if d.length() < best_d and absf(angle_difference(yaw, atan2(d.x, d.z))) < 0.45:
			best_d = d.length()
			yaw = atan2(d.x, d.z)
	throw(m, p, yaw)
	var o2: Dictionary = inp.duplicate()
	o2["atk"] = false
	o2["ult"] = false
	return o2


static func throw(m: Object, p: Dictionary, yaw: float) -> void:
	var dir := Vector3(sin(yaw), 0.0, cos(yaw))
	m.swap["holder"] = -1
	m.swap["next"] = K.EVERY
	p["yaw"] = yaw
	p["calm"] = 0.0
	(m.swap["shots"] as Array).append({"pos": (p["pos"] as Vector3) + dir * 0.6, "dir": dir, "team": int(p["team"]), "src": int(p["slot"]), "left": K.RANGE})
	_ev(m, K.EV_THROW, int(p["slot"]), posmod(roundi(yaw / TAU * 256.0), 256))


# 每一步（在 _soccer_rules 之后）
static func rules(m: Object) -> void:
	var sw: Dictionary = m.swap
	var sc: Array = sw["sc"]
	if int(m.score[0]) != int(sc[0]) or int(m.score[1]) != int(sc[1]):
		sw["sc"] = [int(m.score[0]), int(m.score[1])]
		end_all(m)   # 进球：全场回开球位，换身全部提前结束
		(sw["shots"] as Array).clear()
	if int(m.phase) != 2 or float(m.reset_t) > 0.0:
		return
	if not bool(sw["on"]) and int(sw["holder"]) < 0 and (sw["shots"] as Array).is_empty():
		sw["next"] = float(sw["next"]) - R.DT
		if float(sw["next"]) <= 0.0:
			var p0 := Vector3(m.rng.randf_range(-K.SPOT_R, K.SPOT_R), 0.0, m.rng.randf_range(-K.SPOT_R * 0.6, K.SPOT_R * 0.6))
			var pp: Vector3 = R.push_out(m.lay, p0, 0.7)
			pp.y = 0.0
			sw["pos"] = pp
			sw["on"] = true
	if bool(sw["on"]):
		for p in m.players:
			if not _alive(p) or swapped(m, int(p["slot"])):
				continue
			var d: Vector3 = (p["pos"] as Vector3) - (sw["pos"] as Vector3)
			d.y = 0.0
			if d.length() < K.PICK_R:
				sw["on"] = false
				sw["holder"] = int(p["slot"])
				_ev(m, K.EV_PICK, int(p["slot"]))
				break
	var h: int = int(sw["holder"])
	if h >= 0 and not _alive(m.players[h]):
		_drop(m, (m.players[h]["pos"] as Vector3))
	for s in (sw["shots"] as Array).duplicate():
		var np: Vector3 = (s["pos"] as Vector3) + (s["dir"] as Vector3) * K.SPEED * R.DT
		s["left"] = float(s["left"]) - K.SPEED * R.DT
		s["pos"] = np
		var hit: int = -1
		for o in m.players:
			if int(o["team"]) == int(s["team"]) or not _alive(o) or swapped(m, int(o["slot"])) or float(o.get("safe", 0.0)) > 0.0:
				continue
			if Vector2(o["pos"].x - np.x, o["pos"].z - np.z).length() < K.HIT_R:
				hit = int(o["slot"])
				break
		var wall: bool = R.push_out(m.lay, Vector3(np.x, 0.0, np.z), 0.2).distance_to(Vector3(np.x, 0.0, np.z)) > 0.01
		if hit < 0 and not wall and float(s["left"]) > 0.0:
			continue
		(sw["shots"] as Array).erase(s)
		var src: int = int(s["src"])
		var sp: Dictionary = m.players[src]
		if hit >= 0 and _alive(sp) and not swapped(m, src) and int(sp["team"]) == int(s["team"]):
			start(m, src, hit)
		else:
			_ev(m, K.EV_MISS, src, -1)
	for pr in (sw["pairs"] as Array).duplicate():
		pr["t"] = float(pr["t"]) - R.DT
		if float(pr["t"]) <= 0.0 or not _alive(m.players[int(pr["a"])]) or not _alive(m.players[int(pr["b"])]):
			_end(m, pr)


static func _drop(m: Object, at: Vector3) -> void:
	m.swap["holder"] = -1
	m.swap["pos"] = R.push_out(m.lay, Vector3(at.x, 0.0, at.z), 0.7)
	m.swap["on"] = true


static func start(m: Object, a: int, b: int) -> void:
	var h: int = int(m.swap["holder"])
	if h == a or h == b:
		_drop(m, m.players[h]["pos"])
	(m.swap["pairs"] as Array).append({"a": a, "b": b, "t": K.SWAP_T})
	for s in [a, b]:
		var p: Dictionary = m.players[s]
		p["team"] = 1 - int(p["team"])
		p["kv"] = Vector3.ZERO
	_ev(m, K.EV_START, a, b)


static func _end(m: Object, pr: Dictionary) -> void:
	(m.swap["pairs"] as Array).erase(pr)
	for s in [int(pr["a"]), int(pr["b"])]:
		var p: Dictionary = m.players[s]
		p["team"] = 1 - int(p["team"])
	_ev(m, K.EV_END, int(pr["a"]), int(pr["b"]))


# 结束对局前、进球时：全部换回（队伍还原，结算和排位按原队伍算）
static func end_all(m: Object) -> void:
	if m.swap.is_empty():
		return
	for pr in (m.swap["pairs"] as Array).duplicate():
		_end(m, pr)


# 人机看汤（_bot_input 算完以后改它的输出）：拿着汤、对方 7 米内有人就泼（优先持球人），否则别乱按攻击；
# 没汤时每队离汤碗最近、没持球的那个人去捡
static func bot_mod(m: Object, me: Dictionary, out: Dictionary) -> Dictionary:
	var s: int = int(me["slot"])
	var sw: Dictionary = m.swap
	if swapped(m, s):
		return out
	var pos: Vector3 = me["pos"]
	if int(sw["holder"]) == s:
		if m.ball_holder == s:
			return out
		var best: Dictionary = {}
		var bs: float = K.BOT_THROW_R
		for o in m.players:
			if int(o["team"]) == int(me["team"]) or not _alive(o) or swapped(m, int(o["slot"])) or bool(o.get("hid", false)):
				continue
			var d: float = pos.distance_to(o["pos"]) - (3.0 if m.ball_holder == int(o["slot"]) else 0.0)
			if d < bs:
				bs = d
				best = o
		var o2: Dictionary = out.duplicate()
		o2["atk"] = false
		if not best.is_empty():
			o2["atk"] = true
			o2["aim"] = R.quant_yaw(atan2(best["pos"].x - pos.x, best["pos"].z - pos.z))
		return o2
	if not bool(sw["on"]) or m.ball_holder == s:
		return out
	var bp: Vector3 = sw["pos"]
	var dd: float = pos.distance_to(bp)
	if dd > K.BOT_SEEK_R:
		return out
	for o in m.players:
		if int(o["slot"]) == s or int(o["team"]) != int(me["team"]) or not _alive(o) or swapped(m, int(o["slot"])):
			continue
		if (o["pos"] as Vector3).distance_to(bp) < dd - 0.01:
			return out
	var v: Vector3 = bp - pos
	v.y = 0.0
	var o3: Dictionary = out.duplicate()
	if v.length() > 0.05:
		v = v.normalized()
		o3["mx"] = R.quant_axis(v.x)
		o3["mz"] = R.quant_axis(v.z)
	return o3


# 快照末尾（只在换身汤模式写）：汤碗在不在 + 位置、谁拿着汤、飞行中的汤、换身中的两人和剩余时间
static func put_snap(m: Object, b: StreamPeerBuffer) -> void:
	var sw: Dictionary = m.swap
	b.put_u8(1 if bool(sw["on"]) else 0)
	W.put_pos(b, sw["pos"])
	b.put_u8(255 if int(sw["holder"]) < 0 else int(sw["holder"]))
	var shots: Array = sw["shots"]
	b.put_u8(mini(8, shots.size()))
	for i in mini(8, shots.size()):
		W.put_pos(b, shots[i]["pos"])
	var pairs: Array = sw["pairs"]
	b.put_u8(mini(3, pairs.size()))
	for i in mini(3, pairs.size()):
		b.put_u8(int(pairs[i]["a"]))
		b.put_u8(int(pairs[i]["b"]))
		b.put_u8(clampi(roundi(float(pairs[i]["t"]) * 10.0), 0, 255))


static func get_snap(b: StreamPeerBuffer) -> Dictionary:
	var on: bool = b.get_u8() == 1
	var pos: Vector3 = W.get_pos(b)
	var h: int = b.get_u8()
	var shots: Array = []
	for i in b.get_u8():
		shots.append(W.get_pos(b))
	var pairs: Array = []
	for i in b.get_u8():
		var pa: int = b.get_u8()
		var pb: int = b.get_u8()
		pairs.append({"a": pa, "b": pb, "t": float(b.get_u8()) / 10.0})
	return {"on": on, "pos": pos, "holder": -1 if h == 255 else h, "shots": shots, "pairs": pairs}
