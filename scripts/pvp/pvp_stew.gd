extends RefCounted
# 联机服务器上的新玩法 ①「把对手下锅」（mode == "stew"），规则和单机 scripts/zt_stew.gd 一样，数字共用 zt_stew_k.gd：
#   血打空不倒地，变成汤圆（5 秒没人扛就原地复活 40% 血）；敌人在汤圆 1.7 米内点攻击键开始扛，站旁边 0.5 秒扛起来；
#   扛着走速 ×0.6、不能出手；被扛的人点屏幕 20 下挣脱（人机每秒约 2.6 下）；扛人的人被打掉 30% 血就把人掉下（再躺 3 秒）；
#   走到自家锅 2.3 米内下锅 +1 分，被煮的人 4 秒后在出生点回场。先到 5 分赢；3 分钟到分高的赢，平分加时，下一个下锅的赢。
# 和单机唯一的区别：联机的攻击键是“点一下”（网络里没有按住），所以点一下就开始扛，站在旁边 0.5 秒扛起来。
# 每个玩家身上的字段：dump 汤圆剩余秒、cb 扛着我的人的座位(-1)、cv 我扛着的人的座位(-1)、carrying、esc 挣扎次数、
# lift_v 正在扛的目标座位、lift_t、chit 扛人期间挨的伤害、cooks。
# 画面上的汤圆、锅、飘字由手机端 pvp_arena_link 按快照位和 EV_STEW 事件画。

const K = preload("res://scripts/pvp/zt_stew_k.gd")
const R = preload("res://scripts/pvp/pvp_rules.gd")
const W = preload("res://scripts/pvp/pvp_wire.gd")

const EV_DUMP: int = 0
const EV_LIFT: int = 1
const EV_ESC: int = 2
const EV_DROP: int = 3
const EV_COOK: int = 4
const EV_REVIVE: int = 5


static func setup(m: Object) -> void:
	for p in m.players:
		p["dump"] = 0.0
		p["cb"] = -1
		p["cv"] = -1
		p["carrying"] = false
		p["lift_v"] = -1
	m.time_left = K.TIME
	m.safe_r = 999.0   # 没有毒雾（手机端按它设雾的半径，999 = 整屏都不画紫雾）


static func pot_pos(m: Object, team: int) -> Vector3:
	return R.cell_pos(m.lay, K.POT_CELLS[team])


static func is_dump(p: Dictionary) -> bool:
	return float(p.get("dump", 0.0)) > 0.0 or int(p.get("cb", -1)) >= 0


static func _ev(m: Object, kind: int, a: int, b: int, at: Vector3) -> void:
	m.stats["stew_%d" % kind] = int(m.stats.get("stew_%d" % kind, 0)) + 1
	var tk: String = "stew_%d_t%d" % [kind, int(m.players[a]["team"])]   # 测试统计：按 a 的队伍分
	m.stats[tk] = int(m.stats.get(tk, 0)) + 1
	m._ev_all(m._ev(W.EV_STEW, [["u8", kind], ["u8", a], ["u8", b if b >= 0 else 255], ["pos", at]]))


# 这一步的操作过滤：汤圆不能动，被扛的人点屏幕挣扎，扛人的人不能出手，旁边有敌方汤圆时点攻击 = 扛
static func filter_input(m: Object, p: Dictionary, inp: Dictionary) -> Dictionary:
	var ai: bool = m.controlled_by_ai(int(p["slot"]))
	if int(p["cb"]) >= 0:
		p["calm"] = 0.0
		if bool(inp.get("tap", false)) or bool(inp.get("atk", false)) or (ai and m.rng.randf() < K.BOT_TAP_RATE * R.DT):
			p["esc"] = float(p.get("esc", 0.0)) + 1.0
		return _still(inp)
	if float(p["dump"]) > 0.0:
		p["calm"] = 0.0
		return _still(inp)
	if bool(p["carrying"]):
		var o: Dictionary = inp.duplicate()
		o["atk"] = false
		o["ult"] = false
		return o
	var want: bool = bool(inp.get("tap", false)) or bool(inp.get("atk", false))
	var lv: int = int(p["lift_v"])
	if lv >= 0:
		var v0: Dictionary = m.players[lv]
		if float(v0["dump"]) <= 0.0 or int(v0["cb"]) >= 0 or (v0["pos"] as Vector3).distance_to(p["pos"]) > K.LIFT_R + 0.3 or float(p["down"]) > 0.0:
			p["lift_v"] = -1
			p["lift_t"] = 0.0
			lv = -1
	if lv < 0 and want and float(p["down"]) <= 0.0:
		var v: Dictionary = near_dump(m, p, K.LIFT_R)
		if not v.is_empty():
			p["lift_v"] = int(v["slot"])
			p["lift_t"] = 0.0
			lv = int(v["slot"])
	if lv < 0:
		return inp
	p["lift_t"] = float(p.get("lift_t", 0.0)) + R.DT
	if float(p["lift_t"]) >= K.LIFT_T:
		_lift(m, p, m.players[lv])
	var o2: Dictionary = inp.duplicate()
	o2["atk"] = false   # 这一下是扛，不挥锅
	return o2


static func _still(inp: Dictionary) -> Dictionary:
	var o: Dictionary = inp.duplicate()
	o["mx"] = 0.0
	o["mz"] = 0.0
	o["atk"] = false
	o["ult"] = false
	return o


static func near_dump(m: Object, u: Dictionary, reach: float) -> Dictionary:
	var best: Dictionary = {}
	var bd: float = reach
	for o in m.players:
		if int(o["team"]) == int(u["team"]) or float(o["dump"]) <= 0.0 or int(o["cb"]) >= 0:
			continue
		var d: float = (o["pos"] as Vector3).distance_to(u["pos"])
		if d < bd:
			bd = d
			best = o
	return best


# 血打空：变汤圆（代替原来的击倒）
static func zero(m: Object, v: Dictionary, by: int) -> void:
	if is_dump(v):
		return
	drop(m, v, false)
	v["hp"] = 0.0
	v["dump"] = K.DUMP_T
	v["safe"] = 99.0
	v["esc"] = 0.0
	v["kv"] = Vector3.ZERO
	v["vel"] = Vector3.ZERO
	v["lift_v"] = -1
	v["dump_by"] = by
	_ev(m, EV_DUMP, int(v["slot"]), by, v["pos"])


static func _lift(m: Object, c: Dictionary, v: Dictionary) -> void:
	c["cv"] = int(v["slot"])
	c["carrying"] = true
	c["lift_v"] = -1
	c["lift_t"] = 0.0
	c["chit"] = 0.0
	v["cb"] = int(c["slot"])
	v["esc"] = 0.0
	_ev(m, EV_LIFT, int(c["slot"]), int(v["slot"]), c["pos"])


# 扛着的人被放下（挣脱、扛的人被打够了、扛的人自己被打成汤圆）
static func drop(m: Object, c: Dictionary, escaped: bool) -> void:
	var vs: int = int(c.get("cv", -1))
	if vs < 0:
		return
	var v: Dictionary = m.players[vs]
	c["cv"] = -1
	c["carrying"] = false
	v["cb"] = -1
	var land: Vector3 = R.push_out(m.lay, (c["pos"] as Vector3) + Vector3(m.rng.randf_range(-1.0, 1.0), 0, m.rng.randf_range(-1.0, 1.0)), R.RADIUS)
	v["pos"] = land
	if escaped:
		_revive(m, v)
		var away: Vector3 = (c["pos"] as Vector3) - land
		away.y = 0.0
		c["kv"] = (away.normalized() if away.length() > 0.01 else Vector3(1, 0, 0)) * 6.0
		_ev(m, EV_ESC, vs, int(c["slot"]), land)
	else:
		v["dump"] = K.DROP_DUMP_T
		_ev(m, EV_DROP, vs, int(c["slot"]), land)


static func _revive(m: Object, v: Dictionary) -> void:
	v["dump"] = 0.0
	v["cb"] = -1
	v["safe"] = 1.0
	v["hp"] = R.HP_MAX * K.REVIVE_HP
	v["calm"] = 0.0
	v["pos"] = R.push_out(m.lay, v["pos"], R.RADIUS)


# 有人挨打：扛人的人挨够了就把人掉下
static func hurt(m: Object, v: Dictionary, dmg: float) -> void:
	if not bool(v.get("carrying", false)):
		return
	v["chit"] = float(v.get("chit", 0.0)) + dmg
	if float(v["chit"]) >= R.HP_MAX * K.DROP_DMG:
		drop(m, v, false)


# 每一步（在所有人走完之后）：被扛的人跟着走、挣脱、下锅、汤圆计时、计分、时间
static func rules(m: Object) -> void:
	m.time_left -= R.DT
	for c in m.players:
		var vs: int = int(c["cv"])
		if vs < 0:
			continue
		var v: Dictionary = m.players[vs]
		v["pos"] = c["pos"]
		v["kv"] = Vector3.ZERO
		if float(v.get("esc", 0.0)) >= float(K.ESC_TAPS):
			drop(m, c, true)
			continue
		var team: int = int(c["team"])
		if (c["pos"] as Vector3).distance_to(pot_pos(m, team)) < K.COOK_R:
			_cook(m, c, v)
	for p in m.players:
		if float(p["dump"]) > 0.0 and int(p["cb"]) < 0:
			p["dump"] = float(p["dump"]) - R.DT
			if float(p["dump"]) <= 0.0:
				_revive(m, p)
				_ev(m, EV_REVIVE, int(p["slot"]), -1, p["pos"])
	if int(m.score[0]) >= K.WIN or int(m.score[1]) >= K.WIN:
		m._finish(0 if int(m.score[0]) > int(m.score[1]) else 1)
		return
	if m.time_left <= 0.0:
		m.time_left = 0.0
		if int(m.score[0]) != int(m.score[1]):
			m._finish(0 if int(m.score[0]) > int(m.score[1]) else 1)
		elif not m.overtime:
			m.overtime = true
			m._ev_all(m._ev(W.EV_OVERTIME))


static func _cook(m: Object, c: Dictionary, v: Dictionary) -> void:
	var team: int = int(c["team"])
	c["cv"] = -1
	c["carrying"] = false
	v["cb"] = -1
	v["dump"] = 0.0
	v["safe"] = 0.0
	v["hp"] = 0.0
	v["down"] = K.COOK_DOWN   # pvp_rules.step_player 倒计时结束就在出生点满血回场
	v["kv"] = Vector3.ZERO
	v["deaths"] = int(v["deaths"]) + 1
	c["kos"] = int(c["kos"]) + 1
	c["cooks"] = int(c.get("cooks", 0)) + 1
	m.score[team] = int(m.score[team]) + 1
	m._xp(c, 25.0)
	_ev(m, EV_COOK, int(c["slot"]), int(v["slot"]), pot_pos(m, team))


# 人机：{goal, engage, chase, prey(可选), tap(要扛)}，和单机 zt_stew.bot_plan 同一个思路
static func bot_plan(m: Object, me: Dictionary) -> Dictionary:
	var team: int = int(me["team"])
	var pos: Vector3 = me["pos"]
	if bool(me["carrying"]):
		return {"goal": pot_pos(m, team), "engage": 0.0, "chase": false}
	# 队友被扛走：追上去打扛人的人
	for o in m.players:
		if int(o["team"]) == team and int(o["cb"]) >= 0:
			var cb: Dictionary = m.players[int(o["cb"])]
			if pos.distance_to(cb["pos"]) < 18.0:
				return {"goal": cb["pos"], "engage": 7.0, "chase": true, "prey": cb}
	# 附近有敌方汤圆：离它最近的那个人去扛
	var v: Dictionary = near_dump(m, me, 16.0)
	if not v.is_empty():
		var nearest: bool = true
		for o in m.players:
			if not is_same(o, me) and int(o["team"]) == team and not is_dump(o) and not bool(o["carrying"]) and float(o["down"]) <= 0.0 \
					and (o["pos"] as Vector3).distance_to(v["pos"]) < pos.distance_to(v["pos"]) - 0.5:
				nearest = false
				break
		if nearest:
			return {"goal": v["pos"], "engage": 1.5, "chase": false, "tap": pos.distance_to(v["pos"]) < K.LIFT_R}
	# 平时：集火 14 米内血最少、离得近的敌人
	var prey: Dictionary = {}
	var best: float = 1e9
	for o in m.players:
		if int(o["team"]) == team or is_dump(o) or float(o["down"]) > 0.0 or m._hid(o):
			continue
		var d: float = pos.distance_to(o["pos"])
		if d > 14.0:
			continue
		var sc: float = float(o["hp"]) / R.HP_MAX * 10.0 + d
		if sc < best:
			best = sc
			prey = o
	if not prey.is_empty():
		return {"goal": prey["pos"], "engage": 7.0, "chase": true, "prey": prey}
	var idx: int = int(me["slot"]) % 3
	var foe_x: float = 6.0 if team == 0 else -6.0
	return {"goal": Vector3(foe_x * (0.2 if idx == 2 else 0.6), 0.0, (float(idx) - 1.0) * 4.0), "engage": 6.0, "chase": true}
