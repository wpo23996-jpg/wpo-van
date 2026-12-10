extends RefCounted
# 联机服务器上的新玩法 ②「大锅换规则 + 全球首创」（mode == "brew"），规则和单机 scripts/zt_brew.gd 一样，数字和菜谱共用 zt_brew_k.gd：
#   中间一口大锅；地上随机刷食材，走过去自动捡（一次 1 个），走到锅边自动扔进锅（自家的菜在煮时自家人扔不进去）；
#   锅里凑满 2 样煮 3 秒出菜，按最后两样查菜谱：有菜就改全场规则 30 秒、做菜那队 +1 分；没有就是黑暗料理。
#   煮的时候对手扔一样进去：最早那样挤出去、重新计时，菜归最后扔的一队。先做出 5 道菜赢；3 分钟到分高的赢，平分加时下一道定胜负。
#   被击倒掉下手里的食材。全球首创：真人做出一道菜就问排位中心（pvp_server 转发），是全世界第一个就发 EV_BREW kind 3。
# 状态都在 m.brew_st；画面由手机端 pvp_arena_link 按 EV_BREW 画（格式见 zt_brew_k.read_ev）。
# 走路的倍数（溜冰、变慢、变快）写进每个人的 bspd / bacc，pvp_rules.step_player 用它，手机预测也按同一个效果算。

const K = preload("res://scripts/pvp/zt_brew_k.gd")
const R = preload("res://scripts/pvp/pvp_rules.gd")
const W = preload("res://scripts/pvp/pvp_wire.gd")


static func setup(m: Object) -> void:
	m.brew_st = {"items": [], "item_t": 1.0, "next": 1, "pot": [], "cook": -1.0, "cook_team": 0, "cook_by": -1,
		"eff": "", "owner": 0, "eff_left": 0.0, "fire": [], "fire_t": 0.0, "dirty": true, "sync_t": 0.0, "dishes": 0, "dark": 0}
	for p in m.players:
		p["bing"] = 0
		p["bspd"] = 1.0
		p["bacc"] = 1.0
	m.time_left = K.TIME
	m.safe_r = 999.0   # 没有毒雾
	for i in 3:
		_spawn_item(m)


static func pot_pos(m: Object) -> Vector3:
	return R.cell_pos(m.lay, m.lay["pot"])


static func _free_cell(m: Object) -> Vector2i:
	var st: Dictionary = m.brew_st
	var solid: Dictionary = m.lay["solid"]
	var grass: Array = m.lay.get("grass", [])
	for tries in 40:
		var c := Vector2i(m.rng.randi_range(1, int(m.lay["cols"]) - 2), m.rng.randi_range(1, int(m.lay["rows"]) - 2))
		if solid.has(c) or grass.has(c):
			continue
		var p: Vector3 = R.cell_pos(m.lay, c)
		if p.distance_to(pot_pos(m)) < K.POT_CLEAR:
			continue
		var clash: bool = false
		for it in st["items"]:
			if (it["pos"] as Vector3).distance_to(p) < 3.0:
				clash = true
		if not clash:
			return c
	return Vector2i(-1, -1)


static func _spawn_item(m: Object, at: Vector3 = Vector3.INF, kind: int = 0) -> void:
	var st: Dictionary = m.brew_st
	var p: Vector3 = at
	if p == Vector3.INF:
		var c: Vector2i = _free_cell(m)
		if c.x < 0:
			return
		p = R.cell_pos(m.lay, c) + Vector3(m.rng.randf_range(-0.4, 0.4), 0, m.rng.randf_range(-0.4, 0.4))
	if kind <= 0:
		kind = m.rng.randi_range(1, K.ING.size() - 1)
	(st["items"] as Array).append({"id": int(st["next"]), "kind": kind, "pos": p})
	st["next"] = (int(st["next"]) + 1) % 65000
	st["dirty"] = true


static func can_toss(m: Object, team: int) -> bool:
	var st: Dictionary = m.brew_st
	return not (float(st["cook"]) >= 0.0 and int(st["cook_team"]) == team)


static func _ev(m: Object, fields: Array) -> void:
	m._ev_all(m._ev(W.EV_BREW, fields))


static func _send_state(m: Object) -> void:
	var st: Dictionary = m.brew_st
	var pot: Array = st["pot"]
	var f: Array = [["u8", 0], ["u8", K.eff_code(String(st["eff"]))], ["u8", int(st["owner"])], ["f", float(st["eff_left"])],
		["u8", int(pot[0]) if pot.size() > 0 else 0], ["u8", int(pot[1]) if pot.size() > 1 else 0], ["f", float(st["cook"])], ["u8", int(st["cook_team"])],
		["u8", m.players.size()]]
	for p in m.players:
		f.append(["u8", int(p.get("bing", 0))])
	var items: Array = st["items"]
	f.append(["u8", items.size()])
	for it in items:
		f.append(["u16", int(it["id"])])
		f.append(["u8", int(it["kind"])])
		f.append(["pos", it["pos"]])
	var fire: Array = st["fire"]
	f.append(["u8", fire.size()])
	for c in fire:
		f.append(["u8", (c as Vector2i).x])
		f.append(["u8", (c as Vector2i).y])
	_ev(m, f)
	st["dirty"] = false
	st["sync_t"] = 1.0


# 有人被击倒（pvp_match._ko 里调）：手里的食材掉在地上
static func ko(m: Object, v: Dictionary) -> void:
	var k: int = int(v.get("bing", 0))
	if k <= 0:
		return
	v["bing"] = 0
	_spawn_item(m, R.push_out(m.lay, (v["pos"] as Vector3) + Vector3(m.rng.randf_range(-0.8, 0.8), 0, m.rng.randf_range(-0.8, 0.8)), 0.5), k)


# 伤害倍数（pvp_match._damage_player 里调）：att 出手的人（空 = 着火）、v 挨打的人
static func dmg_k(m: Object, att: Dictionary, v: Dictionary) -> float:
	var st: Dictionary = m.brew_st
	return K.dmg_k(String(st["eff"]), int(st["owner"]), int(att["team"]) if not att.is_empty() else -1, int(v["team"]))


static func knock_k(m: Object) -> float:
	return K.knock_k(String(m.brew_st["eff"]))


# 每一步（所有人走完之后）：捡、扔、煮、出菜、效果、计分、时间
static func rules(m: Object) -> void:
	var st: Dictionary = m.brew_st
	m.time_left -= R.DT
	st["item_t"] = float(st["item_t"]) - R.DT
	if float(st["item_t"]) <= 0.0:
		st["item_t"] = K.ITEM_EVERY
		if (st["items"] as Array).size() < K.ITEM_MAX:
			_spawn_item(m)
	var pp: Vector3 = pot_pos(m)
	for p in m.players:
		if float(p["down"]) > 0.0:
			continue
		if int(p["bing"]) == 0:
			for it in st["items"]:
				if (it["pos"] as Vector3).distance_to(p["pos"]) < K.PICK_R:
					(st["items"] as Array).erase(it)
					p["bing"] = int(it["kind"])
					p["picks"] = int(p.get("picks", 0)) + 1
					st["dirty"] = true
					m.stats["brew_pick"] = int(m.stats.get("brew_pick", 0)) + 1
					break
		elif (p["pos"] as Vector3).distance_to(pp) < K.TOSS_R and can_toss(m, int(p["team"])):
			_toss(m, p)
	if float(st["cook"]) >= 0.0:
		st["cook"] = float(st["cook"]) - R.DT
		if float(st["cook"]) < 0.0:
			_serve(m)
	if String(st["eff"]) != "":
		st["eff_left"] = float(st["eff_left"]) - R.DT
		if String(st["eff"]) == "fire":
			st["fire_t"] = float(st["fire_t"]) - R.DT
			if float(st["fire_t"]) <= 0.0:
				_move_fire(m)
		_eff_tick(m)
		if float(st["eff_left"]) <= 0.0:
			st["eff"] = ""
			st["eff_left"] = 0.0
			st["fire"] = []
			st["dirty"] = true
	# 走路倍数（下一步 step_player 用；手机预测按 EV_BREW 的效果算同样的数）
	for p in m.players:
		p["bspd"] = K.spd_k(String(st["eff"]), int(st["owner"]), int(p["team"]))
		p["bacc"] = K.acc_k(String(st["eff"]))
	st["sync_t"] = float(st["sync_t"]) - R.DT
	if bool(st["dirty"]) or float(st["sync_t"]) <= 0.0:
		_send_state(m)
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


static func _toss(m: Object, p: Dictionary) -> void:
	var st: Dictionary = m.brew_st
	var kind: int = int(p["bing"])
	p["bing"] = 0
	var pot: Array = st["pot"]
	pot.append(kind)
	while pot.size() > 2:
		pot.pop_front()
	if float(st["cook"]) >= 0.0 and int(st["cook_team"]) != int(p["team"]):
		m.stats["brew_steal"] = int(m.stats.get("brew_steal", 0)) + 1
	if pot.size() == 2:
		st["cook"] = K.COOK_T
		st["cook_team"] = int(p["team"])
		st["cook_by"] = int(p["slot"])
	m.stats["brew_toss"] = int(m.stats.get("brew_toss", 0)) + 1
	_ev(m, [["u8", 1], ["u8", int(p["slot"])], ["u8", kind], ["pos", p["pos"]]])
	st["dirty"] = true


static func _serve(m: Object) -> void:
	var st: Dictionary = m.brew_st
	var pot: Array = st["pot"]
	var team: int = int(st["cook_team"])
	var by: int = int(st["cook_by"])
	var r: Dictionary = K.recipe_for(int(pot[0]), int(pot[1])) if pot.size() == 2 else {}
	st["pot"] = []
	st["cook"] = -1.0
	st["dirty"] = true
	var rid: int = int(r.get("id", 0))
	_ev(m, [["u8", 2], ["u8", rid], ["u8", by if by >= 0 else 255], ["u8", team], ["pos", pot_pos(m)]])
	if r.is_empty():
		st["dark"] = int(st["dark"]) + 1
		m.stats["brew_dark"] = int(m.stats.get("brew_dark", 0)) + 1
		return
	st["dishes"] = int(st["dishes"]) + 1
	m.stats["brew_dish"] = int(m.stats.get("brew_dish", 0)) + 1
	m.score[team] = int(m.score[team]) + K.DISH_PTS
	st["eff"] = String(r["eff"])
	st["owner"] = team
	st["eff_left"] = K.EFF_T
	st["fire"] = []
	if String(r["eff"]) == "fire":
		_move_fire(m)
	if by >= 0 and by < m.players.size():
		m._xp(m.players[by], 30.0)
		m.players[by]["dishes"] = int(m.players[by].get("dishes", 0)) + 1
		# 真人做出来的菜：交给 pvp_server 问排位中心是不是全世界第一个（人机做出的不算首创）
		if not m.controlled_by_ai(by):
			(m.brew_claims as Array).append({"recipe": rid, "slot": by})


# 排位中心说这是全世界第一个：告诉全场
static func announce_first(m: Object, recipe: int, slot: int) -> void:
	m.stats["brew_first"] = int(m.stats.get("brew_first", 0)) + 1
	_ev(m, [["u8", 3], ["u8", recipe], ["u8", slot]])


static func _move_fire(m: Object) -> void:
	var st: Dictionary = m.brew_st
	var solid: Dictionary = m.lay["solid"]
	var cells: Array = []
	var pp: Vector3 = pot_pos(m)
	for tries in 80:
		if cells.size() >= K.FIRE_CELLS:
			break
		var c := Vector2i(m.rng.randi_range(1, int(m.lay["cols"]) - 2), m.rng.randi_range(1, int(m.lay["rows"]) - 2))
		if solid.has(c) or cells.has(c) or R.cell_pos(m.lay, c).distance_to(pp) < 2.5:
			continue
		cells.append(c)
	st["fire"] = cells
	st["fire_t"] = K.FIRE_MOVE
	st["dirty"] = true


static func _eff_tick(m: Object) -> void:
	var st: Dictionary = m.brew_st
	var eff: String = String(st["eff"])
	for p in m.players:
		if float(p["down"]) > 0.0:
			continue
		if eff == "regen" and float(p["hp"]) < R.HP_MAX:
			p["hp"] = minf(R.HP_MAX, float(p["hp"]) + R.HP_MAX * K.REGEN_PS * R.DT)
		if eff == "fire" and (st["fire"] as Array).has(R.pos_cell(m.lay, p["pos"])):
			p["fire_t"] = float(p.get("fire_t", 0.0)) - R.DT
			if float(p["fire_t"]) <= 0.0:
				p["fire_t"] = 0.5
				m.stats["brew_fire"] = int(m.stats.get("brew_fire", 0)) + 1
				m._damage_player({}, p, K.FIRE_DPS * 0.5, 0.0)


# 人机：{goal, engage, chase, prey(可选)}，和单机 zt_brew.bot_plan 同一个思路
static func bot_plan(m: Object, me: Dictionary) -> Dictionary:
	var st: Dictionary = m.brew_st
	var team: int = int(me["team"])
	var pos: Vector3 = me["pos"]
	var pp: Vector3 = pot_pos(m)
	var idx: int = int(me["slot"]) % 3
	var pot: Array = st["pot"]
	var cooking: bool = float(st["cook"]) >= 0.0
	if int(me["bing"]) == 0:
		me["bing_t"] = 0.0
	if int(me["bing"]) > 0:
		var away: Vector3 = (pos - pp)
		away.y = 0.0
		away = away.normalized() if away.length() > 0.1 else Vector3(-1.0 if team == 0 else 1.0, 0, 0)
		if not can_toss(m, team):
			return {"goal": pp + away * 3.4, "engage": 4.5, "chase": true}
		me["bing_t"] = float(me.get("bing_t", 0.0)) + R.DT
		if pot.size() == 1 and not cooking and K.recipe_for(int(pot[0]), int(me["bing"])).is_empty() and float(me["bing_t"]) < 6.0:
			return {"goal": pp + away * 3.4, "engage": 4.5, "chase": true}
		return {"goal": pp, "engage": 2.2 if cooking else 3.5, "chase": false}
	# 挑食材：能和锅里那样凑成菜的优先；对手在煮时去抢菜/搅局
	var last: int = int(pot[pot.size() - 1]) if not pot.is_empty() else 0
	var best: Dictionary = {}
	var bd: float = 1e9
	for it in st["items"]:
		var d: float = pos.distance_to(it["pos"])
		if last > 0:
			var r: Dictionary = K.recipe_for(last, int(it["kind"]))
			if r.is_empty():
				d += 6.0
			elif cooking and int(st["cook_team"]) != team:
				d -= 4.0
		if d < bd:
			bd = d
			best = it
	var forager: bool = idx == 1 or (cooking and int(st["cook_team"]) != team)
	if not best.is_empty():
		var dd: float = pos.distance_to(best["pos"])
		if (forager and dd < 22.0) or dd < 5.0:
			return {"goal": best["pos"], "engage": 2.5, "chase": false}
	var prey: Dictionary = {}
	var sc_best: float = 1e9
	for o in m.players:
		if int(o["team"]) == team or float(o["down"]) > 0.0 or m._hid(o):
			continue
		var d2: float = pos.distance_to(o["pos"])
		if d2 > 14.0:
			continue
		var sc: float = float(o["hp"]) / R.HP_MAX * 10.0 + d2
		if sc < sc_best:
			sc_best = sc
			prey = o
	if not prey.is_empty():
		return {"goal": prey["pos"], "engage": 7.0, "chase": true, "prey": prey}
	var side: float = -1.0 if team == 0 else 1.0
	return {"goal": pp + Vector3(side * 3.2, 0, (float(idx) - 1.0) * 2.6), "engage": 6.0, "chase": true}
