extends RefCounted
# 联机服务器上的新玩法 ⑤「收买鼠王」（模式 id "ratking"；服务器里 mode 仍是 "cheese"，rule == "ratking"），
# 规则和单机 scripts/zt_ratking.gd 一样，数字共用 scripts/pvp/zt_king_k.gd：
#   奶酪争霸照常（攒够 10 块守住就赢），地图中间多一只大鼠王。站在鼠王 2.8 米内点「喂鼠王」（输入 tap 位）喂 1 块；
#   累计喂得多的一队雇到它，它追咬另一队最近的人；对面累计喂得更多，它当场倒戈。喂掉的奶酪不再算分。
# 鼠王的状态存在 match.king：pos、yaw、owner(-1/0/1)、fed[2]、bite、flip_at[2]、mv。
# 手机端画面：快照末尾的鼠王数据（put_snap）+ EV_KING 事件（0 喂 1 倒戈 2 咬人），由 pvp_arena_link 调 zt_ratking 的 view_* 画。

const K = preload("res://scripts/pvp/zt_king_k.gd")
const R = preload("res://scripts/pvp/pvp_rules.gd")
const W = preload("res://scripts/pvp/pvp_wire.gd")

const EV_FEED: int = 0
const EV_FLIP: int = 1
const EV_BITE: int = 2


static func setup(m: Object) -> void:
	m.king = {"pos": R.cell_pos(m.lay, K.NEST), "yaw": 0.0, "owner": -1, "fed": [0, 0], "bite": 0.0, "flip_at": [-99.0, -99.0], "mv": 0.0}


static func _ev(m: Object, kind: int, a: int, b: int) -> void:
	m.stats["king_%d" % kind] = int(m.stats.get("king_%d" % kind, 0)) + 1
	m._ev_all(m._ev(W.EV_KING, [["u8", kind], ["u8", a], ["u8", b if b >= 0 else 255]]))


# 某人这一步点了「喂鼠王」：够近、身上有奶酪、过了冷却就喂 1 块
static func feed(m: Object, p: Dictionary) -> void:
	var k: Dictionary = m.king
	if float(p["down"]) > 0.0 or int(p["carry"]) <= 0 or (p["pos"] as Vector3).distance_to(k["pos"]) >= K.FEED_R:
		return
	if float(p.get("feed_t", -9.0)) > float(m.clock) - K.FEED_CD:
		return
	p["feed_t"] = m.clock
	p["carry"] = int(p["carry"]) - 1
	var t: int = int(p["team"])
	var fed: Array = k["fed"]
	fed[t] = int(fed[t]) + 1
	m.stats["king_feed_t%d" % t] = int(m.stats.get("king_feed_t%d" % t, 0)) + 1
	_ev(m, EV_FEED, int(p["slot"]), t)
	var was: int = int(k["owner"])
	if int(fed[t]) > int(fed[1 - t]):
		k["owner"] = t
	if int(k["owner"]) != was:
		(k["flip_at"] as Array)[t] = m.clock
		_ev(m, EV_FLIP, int(k["owner"]), was)


# 每一步（在 _cheese_rules 之后）：鼠王追最近的对手、咬人
static func rules(m: Object) -> void:
	var k: Dictionary = m.king
	k["bite"] = maxf(0.0, float(k["bite"]) - R.DT)
	var pos: Vector3 = k["pos"]
	var target: Vector3 = R.cell_pos(m.lay, K.NEST)
	var prey: Dictionary = {}
	var own: int = int(k["owner"])
	if own >= 0:
		var bd: float = K.CHASE_R
		for p in m.players:
			if int(p["team"]) == own or float(p["down"]) > 0.0 or m._hid(p):
				continue
			var d: float = (p["pos"] as Vector3).distance_to(pos)
			if d < bd:
				bd = d
				prey = p
		if not prey.is_empty():
			target = prey["pos"]
	var to: Vector3 = target - pos
	to.y = 0.0
	var stop: float = K.BITE_R - 0.4 if not prey.is_empty() else 0.3
	k["mv"] = 0.0
	if to.length() > stop:
		var step: float = minf(K.SPEED * R.DT, to.length() - stop)
		pos = R.push_out(m.lay, pos + to.normalized() * step, 0.9)
		k["mv"] = K.SPEED
	if to.length() > 0.1:
		k["yaw"] = lerp_angle(float(k["yaw"]), atan2(to.x, to.z), 1.0 - exp(-R.DT * 8.0))
	k["pos"] = pos
	if not prey.is_empty() and (prey["pos"] as Vector3).distance_to(pos) < K.BITE_R and float(k["bite"]) <= 0.0:
		k["bite"] = K.BITE_CD
		_ev(m, EV_BITE, int(prey["slot"]), -1)
		m._damage_player({}, prey, K.BITE_DMG, K.BITE_KNOCK, (prey["pos"] as Vector3) - pos)


# 人机：要不要去喂（和单机 zt_ratking.bot_plan 一样）。返回空 = 照奶酪争霸原来的打法；否则 {goal, tap}
static func bot_plan(m: Object, me: Dictionary) -> Dictionary:
	var k: Dictionary = m.king
	var t: int = int(me["team"])
	var own: int = int(k["owner"])
	var kpos: Vector3 = k["pos"]
	if int(me["carry"]) <= 0 or float(me["down"]) > 0.0 or own == t:
		return {}
	if float(m.clock) - float((k["flip_at"] as Array)[t]) < 15.0:
		return {}
	var team_carry: int = 0
	var threat: bool = false
	var richest: bool = true
	for p in m.players:
		if int(p["team"]) != t:
			continue
		team_carry += int(p["carry"])
		if own == 1 - t and float(p["down"]) <= 0.0 and (p["pos"] as Vector3).distance_to(kpos) < 10.0:
			threat = true
		if not is_same(p, me) and m.controlled_by_ai(int(p["slot"])) and int(p["carry"]) > int(me["carry"]):
			richest = false
	var fed: Array = k["fed"]
	var need: int = int(fed[1 - t]) - int(fed[t]) + 1
	var want: bool = false
	if own == 1 - t:
		want = (threat or team_carry >= need + 2) and need <= 4 and team_carry >= need
		# 让离鼠王更近、身上有奶酪的人机队友去
		for p in m.players:
			if not is_same(p, me) and int(p["team"]) == t and m.controlled_by_ai(int(p["slot"])) and int(p["carry"]) > 0 and float(p["down"]) <= 0.0 \
					and (p["pos"] as Vector3).distance_to(kpos) < (me["pos"] as Vector3).distance_to(kpos) - 0.5:
				want = false
				break
	elif own < 0:
		want = richest and team_carry >= 3
	if not want:
		return {}
	return {"goal": kpos, "tap": (me["pos"] as Vector3).distance_to(kpos) < K.FEED_R - 0.3}


# 快照末尾（只在收买鼠王模式写）：位置、朝向、走动、雇主、两队累计喂数
static func put_snap(m: Object, b: StreamPeerBuffer) -> void:
	var k: Dictionary = m.king
	W.put_pos(b, k["pos"])
	b.put_u8(posmod(roundi(float(k["yaw"]) / TAU * 256.0), 256))
	b.put_u8(1 if float(k["mv"]) > 0.0 else 0)
	b.put_u8(255 if int(k["owner"]) < 0 else int(k["owner"]))
	b.put_u8(mini(255, int(k["fed"][0])))
	b.put_u8(mini(255, int(k["fed"][1])))


static func get_snap(b: StreamPeerBuffer) -> Dictionary:
	var pos: Vector3 = W.get_pos(b)
	var yaw: float = float(b.get_u8()) / 256.0 * TAU
	var mv: bool = b.get_u8() == 1
	var ow: int = b.get_u8()
	var f0: int = b.get_u8()
	var f1: int = b.get_u8()
	return {"pos": pos, "yaw": yaw, "mv": mv, "owner": -1 if ow == 255 else ow, "fed": [f0, f1]}
