extends RefCounted
# 新玩法 ②「大锅换规则 + 全球首创」（2026-12-11 用户选定，规则以图解页 https://claude.ai/artifact/9vB1Bh3pX9RoWvfLert23U 第 ② 条为准）。
#   3v3。地图中间一口大锅；场上随机刷 8 种食材，走过去自动捡（一次 1 个），走到锅边自动扔进锅。
#   锅里凑满 2 样煮 3 秒出菜，按“最后两样”查菜谱：有这道菜就改变全场规则 30 秒，没有就是黑暗料理。
#   煮的时候再扔一样进去：最早那样被挤出去、重新计时，菜归最后扔的那一队（对手可以搅黄或抢走你的菜）。
#   每出一道菜 1 分（黑暗料理不算），先做出 5 道菜的队赢；自家菜在煮时自家人扔不进去。联机对局里全世界第一个做出某道菜的玩家名字永久记在菜谱上。
# 战斗场景 zt_arena 里 mode 仍是 "cheese"（共用 3v3 的人机、出生点、HUD、结算），rule == "brew" 时由这里接管规则。
# 联机时规则由服务器 scripts/pvp/pvp_brew.gd 算，这里只按 EV_BREW 事件画（net_ev / vis）。数字和菜谱在 scripts/pvp/zt_brew_k.gd。

const K = preload("res://scripts/pvp/zt_brew_k.gd")
const EV_BREW: int = 28   # = pvp_wire.EV_BREW（人机局录回放时发和联机服务器同格式的事件）
# 食材先用项目里已有的素材顶替：有 3D 模型的用模型（奶酪、蘑菇、胡萝卜、生菜，蜂蜜用 KayKit 罐子染成琥珀色）；
# 没有 3D 模型的（辣椒、冰块、大蒜）用项目里已有的 2D 食材图做成朝向镜头的立牌。全部是临时的：
# 用户出了正式模型放 assets/zt/brew/ing_<英文名>.glb 自动替换（缺图清单 tools/brew_art/缺图清单.md）
const ING_MODEL: Array = ["", "res://assets/kitchen/ui3/ic_chili.png", "res://assets/kitchen/ui3/ic_ice.png", "cc/w/kitchen_honey_jar.glb", "cheese.glb", "cc/w/Mushroom.glb", "cc/w/carrot.glb", "cc/w/lettuce.glb", "res://assets/kitchen/ui3/ic_garlic.png"]
const ING_H: Array = [0.0, 0.85, 0.75, 0.7, 0.6, 0.7, 0.8, 0.7, 0.8]
const POT_GLB: String = "brew/brew_cauldron.glb"   # 正式大锅（缺，等用户 TRELLIS 出模型）
const POT_FALLBACK: String = "soup_pot.glb"        # 现有的汤锅模型顶替
const ICON_DIR: String = "res://assets/zt/ui/brew/" # 食材图标 ing_<英文名>.png、菜图标 dish_<编号>.png
const SAVE: String = "user://zt_save.cfg"

var a: Node = null
var net_mode: bool = false
var pot_pos: Vector3 = Vector3.ZERO
var pot_node: Node3D = null
var items: Array = []            # [{id, kind, pos, node}]
var item_t: float = 1.0
var next_id: int = 1
var slots: Array = []            # 锅里的食材（最多 2 样）
var slot_nodes: Array = []
var cook_t: float = -1.0
var cook_team: int = 0
var cook_by: Dictionary = {}
var eff: String = ""
var owner: int = 0
var eff_left: float = 0.0
var eff_rid: int = 0             # 现在生效的是哪道菜（效果牌显示菜名；几道菜可能同一种效果）
var fire: Array = []             # 着火的格子
var fire_nodes: Array = []
var fire_t: float = 0.0
var fx_t: float = 0.0
var fire_hit: bool = false       # 着火伤害（不是人打的）：_chef_hurt / _bot_hurt 里不算出手方倍数
var overtime: bool = false
var win_wait: float = 0.0
var stat: Dictionary = {"pick": 0, "toss": 0, "dish": 0, "dark": 0, "ko": 0, "steal": 0, "fire": 0}
var dish_log: Array = []         # [菜谱编号...] 测试日志
var icons: Dictionary = {}
var banner_t: float = 0.0        # 刚出菜：HUD 上的效果牌放大一下
var first_t: float = 0.0
var net_hold: Dictionary = {}    # 联机：座位 -> 手里的食材
var known: Dictionary = {}       # 本机菜谱：编号 -> 2 = 自己队做过 / 1 = 见过
var rp_dirty: bool = true        # 人机局录回放：状态变了要补一条 EV_BREW kind 0
var rp_t: float = 0.0


func _init(arena: Node) -> void:
	a = arena


func setup() -> void:
	pot_pos = a._cell_pos(a.pot_cell)
	a.solid[a.pot_cell] = "pot"
	if ResourceLoader.exists(a.A + POT_GLB):
		pot_node = a._prop3(POT_GLB, pot_pos, 1.9, 0.0, 2.4)
	else:
		pot_node = a._prop3(POT_FALLBACK, pot_pos, 1.7, 0.0, 2.4)
	a.match_t = K.TIME
	var cfg := ConfigFile.new()
	if cfg.load(SAVE) == OK:
		for r in K.RECIPES:
			known[int(r["id"])] = int(cfg.get_value("brew", "r%d" % int(r["id"]), 0))
	if not net_mode:
		for i in 3:
			_spawn_item()


func units() -> Array:
	var out: Array = [a.chef]
	out.append_array(a.bots)
	return out


func team_of(u: Dictionary) -> int:
	return a._fat_team(u)


func _down(u: Dictionary) -> bool:
	return float(u.get("down", 0.0)) > 0.0


# ---------------- 效果倍数（zt_arena 的挂钩调用） ----------------

func spd(u: Dictionary) -> float:
	return K.spd_k(eff, owner, team_of(u))


func acc() -> float:
	return K.acc_k(eff)


func size_k(u: Dictionary) -> float:
	var want: float = K.size_k(eff, owner, team_of(u))
	var cur: float = float(u.get("brew_sz", 1.0))
	cur = lerpf(cur, want, 0.12)   # 变大变小有个过程，不是一帧跳过去
	u["brew_sz"] = cur
	return cur


# 挨打的倍数：vic_team 挨打的一队；不是着火就当是对面打的（3v3 只有对手会打你）
func hurt_k(vic_team: int) -> float:
	return K.dmg_k(eff, owner, -1 if fire_hit else 1 - vic_team, vic_team)


func knock() -> float:
	return K.knock_k(eff)


# ---------------- 食材 ----------------

func _ing_name(kind: int) -> String:
	return String(K.ING[kind]) if kind > 0 and kind < K.ING.size() else ""


func _model(kind: int, at: Vector3, h_k: float = 1.0) -> Node3D:
	var formal: String = "brew/ing_%s.glb" % _ing_name(kind)
	var n: Node3D = null
	if ResourceLoader.exists(a.A + formal):
		n = a._prop3(formal, at, ING_H[kind] * h_k, randf() * 360.0, 0.0)
	elif String(ING_MODEL[kind]).ends_with(".png"):
		# 没有 3D 模型的食材：现有 2D 食材图做成立牌（始终朝镜头）
		var sp := Sprite3D.new()
		sp.texture = load(String(ING_MODEL[kind]))
		sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		sp.shaded = false
		sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
		sp.pixel_size = ING_H[kind] * h_k / float(maxi(1, sp.texture.get_height()))
		sp.offset = Vector2(0, sp.texture.get_height() * 0.5)
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n = Node3D.new()
		n.position = at
		n.add_child(sp)
		a.add_child(n)
	else:
		n = a._prop3(String(ING_MODEL[kind]), at, ING_H[kind] * h_k, randf() * 360.0, 0.0)
		if n != null and kind == 3:
			# 蜂蜜：KayKit 的罐子染成琥珀色（临时，正式蜂蜜罐模型见缺图清单）
			var m := StandardMaterial3D.new()
			m.albedo_color = Color(1.0, 0.68, 0.12)
			m.roughness = 0.25
			for mi in n.find_children("*", "MeshInstance3D", true, false):
				(mi as MeshInstance3D).material_override = m
	return n


func icon(kind: int) -> Texture2D:
	if not icons.has(kind):
		var p: String = ICON_DIR + "ing_%s.png" % _ing_name(kind)
		icons[kind] = load(p) if ResourceLoader.exists(p) else null
	return icons[kind]


func _free_cell() -> Vector2i:
	for tries in 40:
		var c := Vector2i(randi_range(1, a.COLS - 2), randi_range(1, a.ROWS - 2))
		if a.solid.has(c) or a.grass.has(c):
			continue
		var p: Vector3 = a._cell_pos(c)
		if p.distance_to(pot_pos) < K.POT_CLEAR:
			continue
		var clash: bool = false
		for it in items:
			if (it["pos"] as Vector3).distance_to(p) < 3.0:
				clash = true
		if not clash:
			return c
	return Vector2i(-1, -1)


func _spawn_item(at: Vector3 = Vector3.INF, kind: int = 0) -> void:
	var p: Vector3 = at
	if p == Vector3.INF:
		var c: Vector2i = _free_cell()
		if c.x < 0:
			return
		p = a._cell_pos(c) + Vector3(randf_range(-0.4, 0.4), 0, randf_range(-0.4, 0.4))
	if kind <= 0:
		kind = randi_range(1, K.ING.size() - 1)
	var it: Dictionary = {"id": next_id, "kind": kind, "pos": p, "node": _model(kind, p)}
	next_id += 1
	items.append(it)
	rp_dirty = true
	var n: Node3D = it["node"]
	if n != null:
		n.scale = Vector3.ONE * 0.2
		var tw: Tween = n.create_tween()
		tw.tween_property(n, "scale", Vector3.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _hold(u: Dictionary, kind: int) -> void:
	var old: Variant = u.get("bing_node")
	if old is Node3D and is_instance_valid(old):
		(old as Node3D).queue_free()
	u["bing"] = kind
	u["bing_node"] = _model(kind, u["pos"], 0.8) if kind > 0 else null


func _pick(u: Dictionary, it: Dictionary) -> void:
	items.erase(it)
	if is_instance_valid(it["node"]):
		(it["node"] as Node3D).queue_free()
	_hold(u, int(it["kind"]))
	stat["pick"] += 1
	rp_dirty = true
	a._sfx("coin")
	if is_same(u, a.chef):
		a._pop((u["pos"] as Vector3) + Vector3(0, 2.4, 0), ZtLang.t(String(K.ING_NAME[int(it["kind"])])), Color(1.0, 0.95, 0.6), false)


# 扔进锅（单机：u 是人；联机：只画）
func _toss_fx(from: Vector3, kind: int) -> void:
	var n: Node3D = _model(kind, from + Vector3(0, 1.6, 0), 0.8)
	if n == null:
		return
	var tw: Tween = n.create_tween()
	var mid: Vector3 = from.lerp(pot_pos, 0.5) + Vector3(0, 3.2, 0)
	tw.tween_property(n, "position", mid, 0.18).set_ease(Tween.EASE_OUT)
	tw.tween_property(n, "position", pot_pos + Vector3(0, 1.2, 0), 0.18).set_ease(Tween.EASE_IN)
	tw.tween_callback(n.queue_free)
	var t2: Tween = a.create_tween()
	t2.tween_interval(0.36)
	t2.tween_callback(_splash)


func _splash() -> void:
	a._fx_parts("smoke", pot_pos + Vector3(0, 1.5, 0), 5, 2.6, 0.9, 0.5, -1.0, 40.0, 0.4)
	a._sfx("swing")
	if pot_node != null and is_instance_valid(pot_node):
		var tw: Tween = pot_node.create_tween()
		tw.tween_property(pot_node, "scale", Vector3(1.12, 0.9, 1.12), 0.06)
		tw.tween_property(pot_node, "scale", Vector3.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _toss(u: Dictionary) -> void:
	var kind: int = int(u.get("bing", 0))
	_hold(u, 0)
	stat["toss"] += 1
	_toss_fx(u["pos"], kind)
	_rp({"k": 1, "slot": _rp_slot(u), "kind": kind, "pos": u["pos"]})
	rp_dirty = true
	if cook_t >= 0.0 and cook_team != team_of(u):
		stat["steal"] += 1   # 对手在煮：扔一样进去搅局
	slots.append(kind)
	while slots.size() > 2:
		slots.pop_front()
	_sync_slot_nodes()
	if slots.size() == 2:
		cook_t = K.COOK_T
		cook_team = team_of(u)
		cook_by = u


# 自家的菜正在煮：自家人扔不进去（等出锅）；对手可以扔进来搅局
func can_toss(team: int) -> bool:
	return not (cook_t >= 0.0 and cook_team == team)


func _sync_slot_nodes() -> void:
	for n in slot_nodes:
		if is_instance_valid(n):
			(n as Node3D).queue_free()
	slot_nodes.clear()
	for k in slots:
		slot_nodes.append(_model(int(k), pot_pos + Vector3(0, 2.6, 0), 0.7))


# 出菜（单机由 rules 调；联机由 net_ev 调，只画）
func _serve(recipe: int, team: int, by_me: bool) -> void:
	var r: Dictionary = K.recipe_by_id(recipe)
	slots.clear()
	_sync_slot_nodes()
	cook_t = -1.0
	banner_t = 1.0
	if r.is_empty():
		a._fx_parts("smoke", pot_pos + Vector3(0, 1.4, 0), 12, 3.4, 1.6, 1.1, -1.4, 50.0, 0.6)
		a._pop(pot_pos + Vector3(0, 3.2, 0), ZtLang.t(K.DARK_NAME) + "！", Color(0.75, 0.6, 0.9), true)
		a._say(ZtLang.t("黑暗料理！这两样凑不成菜"))
		a._sfx("hit")
		return
	var col: Color = Color(0.45, 0.75, 1.0) if team == 0 else Color(1.0, 0.5, 0.45)
	a._burst(pot_pos + Vector3(0, 1.6, 0), Color(1.0, 0.85, 0.4), 22, 7.0)
	a._fx_parts("star", pot_pos + Vector3(0, 2.0, 0), 10, 6.0, 0.8, 0.7, 2.0, 180.0, 0.4)
	a._sfx("upgrade")
	a._big_banner(String(r["name"]), Color(1.0, 0.86, 0.22) if team == 0 else Color(1.0, 0.55, 0.45), 120.0, 84)
	a._say("%s + %s = %s！%s" % [ZtLang.t(String(K.ING_NAME[int(r["a"])])), ZtLang.t(String(K.ING_NAME[int(r["b"])])), ZtLang.t(String(r["name"])), ZtLang.t(String(r["desc"]))])
	a._pop(pot_pos + Vector3(0, 3.4, 0), "+%d" % K.DISH_PTS, col, true)
	_learn(recipe, 2 if by_me or team == 0 else 1)


func _start_eff(recipe: int, team: int) -> void:
	var r: Dictionary = K.recipe_by_id(recipe)
	if r.is_empty():
		return
	_set_fire([])
	eff = String(r["eff"])
	eff_rid = recipe
	owner = team
	eff_left = K.EFF_T
	if eff == "fire" and not net_mode:
		_move_fire()


func _learn(recipe: int, how: int) -> void:
	if int(known.get(recipe, 0)) >= how:
		return
	known[recipe] = how
	var cfg := ConfigFile.new()
	cfg.load(SAVE)
	cfg.set_value("brew", "r%d" % recipe, how)
	cfg.save(SAVE)


# 全球首创（联机时排位中心确认后服务器发来）
func first(recipe: int, who: String) -> void:
	var r: Dictionary = K.recipe_by_id(recipe)
	if r.is_empty():
		return
	first_t = 4.0
	a._big_banner("全球首创！", Color(1.0, 0.92, 0.3), 250.0, 96)
	a._say("%s：%s %s" % [ZtLang.t("全世界第一个做出"), ZtLang.t(String(r["name"])), who])
	a._sfx("win")


# ---------------- 着火 ----------------

func _move_fire() -> void:
	var cells: Array = []
	for tries in 80:
		if cells.size() >= K.FIRE_CELLS:
			break
		var c := Vector2i(randi_range(1, a.COLS - 2), randi_range(1, a.ROWS - 2))
		if a.solid.has(c) or cells.has(c) or a._cell_pos(c).distance_to(pot_pos) < 2.5:
			continue
		cells.append(c)
	_set_fire(cells)
	fire_t = K.FIRE_MOVE


func _set_fire(cells: Array) -> void:
	for n in fire_nodes:
		if is_instance_valid(n):
			(n as Node3D).queue_free()
	fire_nodes.clear()
	fire = cells
	rp_dirty = true
	for c in cells:
		var q: MeshInstance3D = a._fx_quad("flame", Vector2(1.9, 1.9), true)
		if q != null:
			q.position = a._cell_pos(c) + Vector3(0, 0.06, 0)
			fire_nodes.append(q)


func on_fire(p: Vector3) -> bool:
	return fire.has(a._pos_cell(p))


# ---------------- 每帧（单机） ----------------

func rules(dt: float) -> void:
	a.match_t -= dt
	item_t -= dt
	if item_t <= 0.0:
		item_t = K.ITEM_EVERY
		if items.size() < K.ITEM_MAX:
			_spawn_item()
	for u in units():
		if _down(u):
			continue
		if int(u.get("bing", 0)) == 0:
			for it in items:
				if (it["pos"] as Vector3).distance_to(u["pos"]) < K.PICK_R:
					_pick(u, it)
					break
		elif (u["pos"] as Vector3).distance_to(pot_pos) < K.TOSS_R and can_toss(team_of(u)):
			_toss(u)
	if cook_t >= 0.0:
		cook_t -= dt
		if cook_t < 0.0:
			var r: Dictionary = K.recipe_for(int(slots[0]), int(slots[1]))
			var team: int = cook_team
			dish_log.append(int(r.get("id", 0)))
			_rp({"k": 2, "recipe": int(r.get("id", 0)), "slot": _rp_slot(cook_by), "team": team, "pos": pot_pos})
			rp_dirty = true
			if r.is_empty():
				stat["dark"] += 1
				_serve(0, team, is_same(cook_by, a.chef))
			else:
				stat["dish"] += 1
				_serve(int(r["id"]), team, is_same(cook_by, a.chef))
				_start_eff(int(r["id"]), team)
				_score(team, K.DISH_PTS)
	if eff != "":
		eff_left -= dt
		if eff == "fire":
			fire_t -= dt
			if fire_t <= 0.0:
				_move_fire()
		_eff_tick(dt)
		if eff_left <= 0.0:
			_end_eff()
	vis(dt)
	_rp_state(dt)
	var s0: int = a.held
	var s1: int = a.held_e
	if s0 >= K.WIN or s1 >= K.WIN or (a.match_t <= 0.0 and s0 != s1):
		win_wait += dt
		if win_wait >= 0.8:
			a._finish(s0 > s1)
		return
	if a.match_t <= 0.0 and not overtime:
		overtime = true
		a._say(ZtLang.t("平分！加时：下一道菜定胜负"))


# ---------------- 人机局录回放（scripts/zt_replay_rec.gd）：发和服务器 pvp_brew 同格式的 EV_BREW，回放用联机画面层的同一套代码画 ----------------

func _rp(d: Dictionary) -> void:
	var rec: Variant = a.get("rec")
	if rec != null and is_instance_valid(rec) and not net_mode:
		rec.call("ev", EV_BREW, d)


func _rp_slot(u: Variant) -> int:
	var rec: Variant = a.get("rec")
	if rec == null or not is_instance_valid(rec):
		return 255
	var s: int = int(rec.call("_slot_of", u))
	return s if s >= 0 else 255


func _rp_state(dt: float) -> void:
	var rec: Variant = a.get("rec")
	if rec == null or not is_instance_valid(rec) or net_mode:
		return
	rp_t -= dt
	if not rp_dirty and rp_t > 0.0:
		return
	rp_dirty = false
	rp_t = 1.0
	var hold: Array = []
	for d in rec.get("slots"):
		hold.append(int((d as Dictionary).get("bing", 0)) if d is Dictionary else 0)
	var its: Array = []
	for it in items:
		its.append({"id": int(it["id"]), "kind": int(it["kind"]), "pos": it["pos"]})
	_rp({"k": 0, "eff": eff, "owner": owner, "eff_left": eff_left,
		"pot": [int(slots[0]) if slots.size() > 0 else 0, int(slots[1]) if slots.size() > 1 else 0],
		"cook": cook_t, "cook_team": cook_team, "hold": hold, "items": its, "fire": fire.duplicate()})


func _end_eff() -> void:
	eff = ""
	eff_left = 0.0
	_set_fire([])
	a._say(ZtLang.t("规则恢复正常"))


func _eff_tick(dt: float) -> void:
	for u in units():
		if _down(u):
			continue
		var full: float = 100.0 if is_same(u, a.chef) else float(a.BOT_HP)
		if eff == "regen" and float(u["hp"]) < full:
			u["hp"] = minf(full, float(u["hp"]) + full * K.REGEN_PS * dt)
		if eff == "fire" and on_fire(u["pos"]):
			u["fire_t"] = float(u.get("fire_t", 0.0)) - dt
			if float(u["fire_t"]) <= 0.0:
				u["fire_t"] = 0.5
				stat["fire"] += 1
				fire_hit = true
				if is_same(u, a.chef):
					a.atk_src = {}
					a._chef_hurt(K.FIRE_DPS * 0.5)
				else:
					a._bot_hurt(u, K.FIRE_DPS * 0.5 * float(a.BOT_HP) / 100.0, Vector3.ZERO, false)
				fire_hit = false


# 有人被放倒（_chef_hurt / _bot_hurt 里调）：对面得 1 分，手里的食材掉在地上
func ko(u: Dictionary) -> void:
	stat["ko"] += 1
	var k: int = int(u.get("bing", 0))
	if k > 0:
		_hold(u, 0)
		if not net_mode:
			_spawn_item(a._push_out((u["pos"] as Vector3) + Vector3(randf_range(-0.8, 0.8), 0, randf_range(-0.8, 0.8)), 0.5), k)
	if not net_mode and K.KO_PTS > 0:
		_score(1 - team_of(u), K.KO_PTS)


func _score(team: int, n: int) -> void:
	if team == 0:
		a.held += n
	else:
		a.held_e += n


# ---------------- 画面（单机、联机都跑） ----------------

func vis(dt: float) -> void:
	var clock: float = float(a.clock)
	for it in items:
		var n: Variant = it["node"]
		if n is Node3D and is_instance_valid(n):
			(n as Node3D).position = (it["pos"] as Vector3) + Vector3(0, 0.35 + sin(clock * 3.0 + float(it["id"])) * 0.12, 0)
			(n as Node3D).rotation.y += dt * 1.6
	for u in units():
		var bn: Variant = u.get("bing_node")
		if bn is Node3D and is_instance_valid(bn):
			var vis_on: bool = (u["node"] as Node3D).visible and not _down(u)
			(bn as Node3D).visible = vis_on
			(bn as Node3D).position = (u["pos"] as Vector3) + Vector3(0, a._hero_h() * size_k_peek(u) + 0.45 + sin(clock * 5.0) * 0.06, 0)
			(bn as Node3D).rotation.y += dt * 2.0
	for i in slot_nodes.size():
		var sn: Variant = slot_nodes[i]
		if sn is Node3D and is_instance_valid(sn):
			var ang: float = clock * 2.2 + PI * float(i)
			(sn as Node3D).position = pot_pos + Vector3(cos(ang) * 0.7, 2.5 + sin(clock * 4.0 + float(i)) * 0.1, sin(ang) * 0.5)
	fx_t -= dt
	if fx_t <= 0.0:
		fx_t = 0.3
		if cook_t >= 0.0:
			a._fx_parts("smoke", pot_pos + Vector3(randf_range(-0.4, 0.4), 1.5, randf_range(-0.3, 0.3)), 2, 1.6, 0.7, 0.7, -1.2, 25.0, 0.3)
		for c in fire:
			a._fx_parts("flame", a._cell_pos(c) + Vector3(randf_range(-0.5, 0.5), 0.3, randf_range(-0.5, 0.5)), 2, 2.2, 0.8, 0.45, -1.5, 20.0, 0.4)
		if eff == "slide":
			for u in units():
				if not _down(u) and (u["node"] as Node3D).visible and _speed_of(u) > 2.5:
					a._fx_parts("spark", (u["pos"] as Vector3) + Vector3(0, 0.1, 0), 2, 1.5, 0.35, 0.3, 0.0, 60.0, 0.2)
	if cook_t >= 0.0 and pot_node != null and is_instance_valid(pot_node):
		pot_node.rotation.z = sin(clock * 24.0) * 0.03   # 咕嘟咕嘟
	elif pot_node != null and is_instance_valid(pot_node):
		pot_node.rotation.z = 0.0
	banner_t = maxf(0.0, banner_t - dt * 2.0)
	first_t = maxf(0.0, first_t - dt)


func size_k_peek(u: Dictionary) -> float:
	return float(u.get("brew_sz", 1.0))


func _speed_of(u: Dictionary) -> float:
	if is_same(u, a.chef):
		return (a.chef["vel"] as Vector3).length()
	return float(u.get("v", 0.0))


# HUD（zt_arena._draw_hud 里调）：顶部比分下面的效果牌、锅上面两格食材和煮的进度
func draw_hud(hud: Control, ins: Vector4) -> void:
	var vs: Vector2 = a.get_viewport().get_visible_rect().size
	var k: float = vs.y / 720.0
	var font: Font = a.font
	# 锅上方：两格 + 煮的进度条
	var pp: Vector2 = a.cam.unproject_position(pot_pos + Vector3(0, 3.3, 0))
	var cell: float = 40.0 * k
	for i in 2:
		var r := Rect2(pp.x - cell - 3.0 * k + float(i) * (cell + 6.0 * k), pp.y - cell * 0.5, cell, cell)
		hud.draw_style_box(a._flat(Color(0.10, 0.12, 0.22, 0.82), int(9.0 * k), Color(1, 1, 1, 0.75), int(2.0 * k)), r)
		if i < slots.size():
			var tex: Texture2D = icon(int(slots[i]))
			if tex != null:
				hud.draw_texture_rect(tex, r.grow(-3.0 * k), false)
			else:
				var nm: String = ZtLang.t(String(K.ING_NAME[int(slots[i])]))
				hud.draw_string_outline(font, Vector2(r.position.x, r.position.y + cell * 0.64), nm, HORIZONTAL_ALIGNMENT_CENTER, cell, int(13.0 * k), int(4.0 * k), Color(0.05, 0.05, 0.12))
				hud.draw_string(font, Vector2(r.position.x, r.position.y + cell * 0.64), nm, HORIZONTAL_ALIGNMENT_CENTER, cell, int(13.0 * k), Color(1, 1, 1))
	if cook_t >= 0.0:
		var f: float = 1.0 - clampf(cook_t / K.COOK_T, 0.0, 1.0)
		var br := Rect2(pp.x - cell - 3.0 * k, pp.y + cell * 0.5 + 6.0 * k, cell * 2.0 + 6.0 * k, 9.0 * k)
		hud.draw_style_box(a._flat(Color(0.06, 0.07, 0.15, 0.9), int(4.0 * k), Color(0, 0, 0, 0), 0), br.grow(2.0 * k))
		var tc: Color = Color(0.35, 0.65, 1.0) if cook_team == 0 else Color(1.0, 0.38, 0.32)
		hud.draw_style_box(a._flat(tc, int(4.0 * k), Color(0, 0, 0, 0), 0), Rect2(br.position, Vector2(br.size.x * f, br.size.y)))
	# 效果牌：左上角血条下面（顶部中间是比分和倒计时，出菜时还有大字横幅和一行说明，放那里会挡住）
	if eff != "":
		var r2: Dictionary = K.recipe_by_id(eff_rid)
		if r2.is_empty() or String(r2["eff"]) != eff:
			for rr in K.RECIPES:
				if String(rr["eff"]) == eff:
					r2 = rr
					break
		var title: String = "%s  %d" % [ZtLang.t(String(r2.get("name", ""))), int(ceil(eff_left))]
		var sub: String = ZtLang.t(String(r2.get("desc", "")))
		var fs1: int = 22
		var fs2: int = 14
		var w: float = 300.0
		# 外语长：先加宽（最多 420），再缩字
		var need: float = maxf(font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs1).x, font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2).x) + 24.0
		w = clampf(need, 300.0, 420.0)
		while fs2 > 9 and font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2).x > w - 20.0:
			fs2 -= 1
		while fs1 > 12 and font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs1).x > w - 20.0:
			fs1 -= 1
		var sc: float = 1.0 + 0.08 * banner_t
		var h: float = 56.0
		var col: Color = Color(0.95, 0.72, 0.18)
		if String(r2.get("who", "all")) != "all":
			col = Color(0.25, 0.55, 1.0) if owner == 0 else Color(0.92, 0.28, 0.24)
		var pr := Rect2(14.0 + ins.x, 70.0 + ins.y, w * sc, h * sc)
		hud.draw_style_box(a._flat(Color(col.r, col.g, col.b, 0.95), 14, Color(0.06, 0.05, 0.12), 3), pr)
		# 剩余时间条
		var lf: float = clampf(eff_left / K.EFF_T, 0.0, 1.0)
		hud.draw_style_box(a._flat(Color(1, 1, 1, 0.55), 3, Color(0, 0, 0, 0), 0), Rect2(pr.position + Vector2(10, pr.size.y - 9), Vector2((pr.size.x - 20.0) * lf, 4)))
		var tp := Vector2(pr.position.x, pr.position.y + 25.0 * sc)
		hud.draw_string_outline(font, tp, title, HORIZONTAL_ALIGNMENT_CENTER, pr.size.x, fs1, 6, Color(0.08, 0.05, 0.10))
		hud.draw_string(font, tp, title, HORIZONTAL_ALIGNMENT_CENTER, pr.size.x, fs1, Color(1, 1, 1))
		var sp := Vector2(pr.position.x, pr.position.y + 43.0 * sc)
		hud.draw_string_outline(font, sp, sub, HORIZONTAL_ALIGNMENT_CENTER, pr.size.x, fs2, 4, Color(0.08, 0.05, 0.10))
		hud.draw_string(font, sp, sub, HORIZONTAL_ALIGNMENT_CENTER, pr.size.x, fs2, Color(1, 1, 0.92))


func end_clean() -> void:
	for u in units():
		_hold(u, 0)


# ---------------- 人机 ----------------

# 人机的打法：{goal, stop, engage, chase}
func bot_plan(b: Dictionary, dt: float) -> Dictionary:
	var team: int = team_of(b)
	var pos: Vector3 = b["pos"]
	var idx: int = int(b.get("idx", 0))
	# 拿着食材：送进锅（对手在煮时更要冲过去搅局）
	if int(b.get("bing", 0)) == 0:
		b["bing_t"] = 0.0
	if int(b.get("bing", 0)) > 0:
		if not can_toss(team):
			# 自家的菜在煮：拿着食材守在锅边，等出锅再扔，顺手打来搅局的人
			return {"goal": pot_pos + (pos - pot_pos).normalized() * 3.4, "stop": 0.8, "engage": 4.5, "chase": true}
		# 锅里已有一样、手里这样和它凑不成菜：先在锅边等一会（等别人凑或对面来抢），等太久就扔
		b["bing_t"] = float(b.get("bing_t", 0.0)) + dt
		if slots.size() == 1 and cook_t < 0.0 and K.recipe_for(int(slots[0]), int(b["bing"])).is_empty() and float(b["bing_t"]) < 6.0:
			return {"goal": pot_pos + (pos - pot_pos).normalized() * 3.4, "stop": 0.8, "engage": 4.5, "chase": true}
		return {"goal": pot_pos, "stop": 0.8, "engage": 2.2 if cook_t >= 0.0 and cook_team != team else 3.5, "chase": false}
	# 对手正在煮：离锅最近、空手的人去捡最近的食材搅局
	var it: Dictionary = _best_item(b, team)
	var forager: bool = idx == 1 or (cook_t >= 0.0 and cook_team != team)
	if not it.is_empty():
		var d: float = pos.distance_to(it["pos"])
		if forager and d < 22.0 or d < 5.0:
			return {"goal": it["pos"], "stop": 0.3, "engage": 2.5, "chase": false}
	# 平时：集火 14 米内血最少的敌人（击倒也得分）
	var prey: Dictionary = {}
	var best: float = 1e9
	for o in units():
		if team_of(o) == team or _down(o) or a._hid(o):
			continue
		var dd: float = pos.distance_to(o["pos"])
		if dd > 14.0:
			continue
		var full: float = 100.0 if is_same(o, a.chef) else float(a.BOT_HP)
		var sc: float = float(o["hp"]) / full * 10.0 + dd
		if sc < best:
			best = sc
			prey = o
	if not prey.is_empty():
		return {"goal": prey["pos"], "stop": 1.6, "engage": 7.0, "chase": true}
	# 没人可打：守在锅边（锅是必争之地）
	var side: float = -1.0 if team == 0 else 1.0
	return {"goal": pot_pos + Vector3(side * 3.2, 0, (float(idx) - 1.0) * 2.6), "stop": 1.0, "engage": 6.0, "chase": true}


# 挑食材：锅里已有一样时，优先挑能和它凑成菜的（人机认得菜谱，但不会故意凑对面得益的菜）
func _best_item(b: Dictionary, team: int) -> Dictionary:
	var pos: Vector3 = b["pos"]
	var best: Dictionary = {}
	var bd: float = 1e9
	var last: int = int(slots[slots.size() - 1]) if not slots.is_empty() else 0
	for it in items:
		var d: float = pos.distance_to(it["pos"])
		if last > 0:
			var r: Dictionary = K.recipe_for(last, int(it["kind"]))
			if r.is_empty():
				d += 6.0   # 能和锅里那样凑成菜的优先（对手在煮时这就是“抢菜”：菜归最后扔的一队）
			elif cook_t >= 0.0 and cook_team != team:
				d -= 4.0
		if d < bd:
			bd = d
			best = it
	return best


# 演示（--show=brew）：主厨用人机同一套打法，看得到捡食材、扔锅、出菜
func demo(dt: float) -> void:
	var c: Dictionary = a.chef
	if _down(c):
		return
	var plan: Dictionary = bot_plan(c, dt)
	var goal: Vector3 = plan["goal"]
	if int(c.get("bing", 0)) == 0:
		var foe: Dictionary = {}
		var fd: float = 4.0
		for b in a.bots:
			if int(b["team"]) == 1 and not _down(b):
				var d: float = (b["pos"] as Vector3).distance_to(c["pos"])
				if d < fd:
					fd = d
					foe = b
		if not foe.is_empty():
			goal = foe["pos"]
			if fd < 3.0:
				a.atk_buf = 0.12
	var to: Vector3 = goal - (c["pos"] as Vector3)
	to.y = 0.0
	a.joy = Vector2(to.x, to.z).normalized() if to.length() > 0.4 else Vector2.ZERO


# ---------------- 联机（服务器算，这里按事件画） ----------------

# slot_unit: Callable(座位) -> 场景里那个人（Dictionary）；local_team: Callable(服务器队) -> 本机队（自己队 = 0）
func net_ev(d: Dictionary, slot_unit: Callable, local_team: Callable, slot_name: Callable, my_slot: int) -> void:
	match int(d["k"]):
		0:
			var e: String = String(d["eff"])
			if e != eff:
				_set_fire([])
			eff = e
			owner = int(local_team.call(int(d["owner"])))
			eff_left = float(d["eff_left"])
			var ns: Array = []
			for k in d["pot"]:
				if int(k) > 0:
					ns.append(int(k))
			if ns != slots:
				slots = ns
				_sync_slot_nodes()
			cook_t = float(d["cook"])
			cook_team = int(local_team.call(int(d["cook_team"])))
			var hold: Array = d["hold"]
			for s in hold.size():
				var u: Dictionary = slot_unit.call(s)
				if not u.is_empty() and int(u.get("bing", 0)) != int(hold[s]):
					_hold(u, int(hold[s]))
			# 地上的食材按编号对齐
			var want: Dictionary = {}
			for it in d["items"]:
				want[int(it["id"])] = it
			for it in items.duplicate():
				if not want.has(int(it["id"])):
					items.erase(it)
					if is_instance_valid(it["node"]):
						(it["node"] as Node3D).queue_free()
			var have: Dictionary = {}
			for it in items:
				have[int(it["id"])] = true
			for id in want:
				if not have.has(id):
					var w: Dictionary = want[id]
					items.append({"id": id, "kind": int(w["kind"]), "pos": w["pos"], "node": _model(int(w["kind"]), w["pos"])})
			if d["fire"] != fire:
				_set_fire(d["fire"])
		1:
			_toss_fx(d["pos"], int(d["kind"]))
		2:
			var team: int = int(local_team.call(int(d["team"])))
			if int(d["recipe"]) > 0:
				eff_rid = int(d["recipe"])
			_serve(int(d["recipe"]), team, int(d["slot"]) == my_slot)
		3:
			first(int(d["recipe"]), String(slot_name.call(int(d["slot"]))))


# 联机每帧：效果和煮的倒计时在两次状态之间本机自己数（服务器每秒校正一次）
func net_frame(dt: float) -> void:
	if eff != "":
		eff_left = maxf(0.0, eff_left - dt)
	if cook_t >= 0.0:
		cook_t = maxf(0.0, cook_t - dt)
	vis(dt)
