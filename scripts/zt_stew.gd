extends RefCounted
# 新玩法 ①「把对手下锅」（2026-12-11 用户选定，规则以图解页 https://claude.ai/artifact/9vB1Bh3pX9RoWvfLert23U 为准）：
#   3v3。对手血打空后不立刻倒下，变成躺在地上的“汤圆”，5 秒内没人管就原地复活；
#   敌人走到汤圆旁边按住攻击键把他扛起来（扛着走得慢、不能出手），往自家大锅跑；
#   被扛的人狂点屏幕可以挣脱，他的队友也能打扛人的人，打够了就把人掉下；扔进锅里得 1 分，锅冒泡。
#   先到 5 分赢；时间到分高的赢，平分就加时，下一个下锅的赢。
# 战斗场景 zt_arena 里 mode 仍是 "cheese"（共用 3v3 的人机、出生点、HUD、结算），rule == "stew" 时由这里接管规则。
# 具体数字在 scripts/pvp/zt_stew_k.gd（和联机服务器共用），是我定的（图解页没写数字），交付时已告诉用户。

const K = preload("res://scripts/pvp/zt_stew_k.gd")   # 数字和联机服务器共用
const WIN: int = K.WIN
const TIME: float = K.TIME
const DUMP_T: float = K.DUMP_T
const REVIVE_HP: float = K.REVIVE_HP
const LIFT_T: float = K.LIFT_T
const LIFT_R: float = K.LIFT_R
const CARRY_SPD: float = K.CARRY_SPD
const ESC_TAPS: int = K.ESC_TAPS
const BOT_TAP_RATE: float = K.BOT_TAP_RATE
const DROP_DMG: float = K.DROP_DMG
# 果冻大乱炖的挣扎（用户 2026-12-12：不能太容易也不能太难；队友打抱布丁的人也能帮着挣）。
# 依据：3 局人机实测抱着布丁走到盘子要 2~3 秒（就在盘边打倒）到 6~6.6 秒（从对面抱过来）。
#   自己狂点（约 7 下/秒）要 5.5 秒左右才挣满：远路一直狂点刚好能挣脱，近路一个人挣不掉，要队友帮。
#   队友打抱的人：打掉他 10% 的血 = 帮挣 25%（两三下就能帮上大忙）；打掉 45% 血他直接手一松布丁掉地上（不算挣脱，还能被再抱起）。
# 只在单机果冻局用；联机仍用 zt_stew_k.gd 的 40 下 / 30%（服务器没改）。
const PUD_ESC: float = 38.0          # 挣满要点几下
const PUD_BOT_RATE: float = 4.5      # 人机每秒挣几下（约 8.4 秒，比真人狂点慢一点）
const PUD_HELP: float = 95.0         # 队友打掉抱的人 100% 血 = 帮挣几下（10% 血 ≈ 9.5 下 = 25%）
const PUD_DROP: float = 0.45         # 抱的人被打掉 45% 血就手松掉布丁
const DROP_DUMP_T: float = K.DROP_DUMP_T
const COOK_R: float = K.COOK_R
const COOK_DOWN: float = K.COOK_DOWN
const POT_CELLS: Array = K.POT_CELLS
const POT_FILE: String = "kk/stew_pot.gltf"            # 先用 KayKit（CC0）的炖菜锅；用户出了正式锅模型放 assets/zt/stew_pot.glb 自动替换
const POT_GLB: String = "stew_pot.glb"
const DUMP_FILE: String = "kk/food_ingredient_bun.gltf" # 先用 KayKit 的面包团顶替汤圆壳；正式模型放 assets/zt/stew_dumpling.glb 自动替换
const DUMP_GLB: String = "stew_dumpling.glb"
# 果冻大乱炖（用户 2026-12-12：布丁不可能扔进锅里）：锅换成自家的大布丁盘，做好的布丁一个个摆在盘子上（盘上的布丁数 = 比分）。
# 先用 KayKit（CC0）的盘子放大；正式模型放 assets/zt/pudding_plate.glb 自动替换
const PLATE_FILE: String = "kk/plate.gltf"
const PLATE_GLB: String = "pudding_plate.glb"
const CARRY_POSE = preload("res://scripts/zt_carry_pose.gd")

var a: Node = null
var pots: Array = []          # [{pos, node, team}]
var stat: Dictionary = {"dump": 0, "lift": 0, "cook": 0, "esc": 0, "drop": 0, "revive": 0}
var overtime: bool = false
var win_wait: float = 0.0
# 联机：pvp_arena_link 每帧把被扛着的人的挣扎进度写进来（座位 -> {sh, f, me}），HUD 照这个画挣扎条
var net_bars: Dictionary = {}
var tap_flash: float = 0.0    # 自己被扛着点了一下：屏幕下方挣扎条闪一下


func _init(arena: Node) -> void:
	a = arena


# 果冻大乱炖（用户 2026-12-12 选为主推，单机人机局先做）：果冻身体开着时，
# 不再变汤圆壳——被打空血或被打瘫的人软趴趴地躺在地上，扛起来是整个人软在头顶上晃，扔进锅里做成果冻布丁
func jel() -> bool:
	return a.jelly != null


# 地图搭好以后：放两口锅（占格挡路），金锅那格空出来
func setup() -> void:
	for t in 2:
		var c: Vector2i = POT_CELLS[t]
		var p: Vector3 = a._cell_pos(c)
		a.solid[c] = "pot"
		var node: Node3D = null
		if ResourceLoader.exists(a.A + POT_GLB):
			node = a._prop3(POT_GLB, p, 1.5, 0.0, 1.6)
		else:
			node = a._prop3(POT_FILE, p, 1.35, 0.0, 1.6)
		# 锅下面一圈队伍色（蓝 / 红），一眼看出是谁家的锅
		var ring: MeshInstance3D = a._ring(Color(0.30, 0.62, 1.0, 0.9) if t == 0 else Color(1.0, 0.30, 0.28, 0.9), 1.9, 0.16)
		ring.position = p + Vector3(0, 0.05, 0)
		a.add_child(ring)
		pots.append({"pos": p, "node": node, "team": t, "ring": ring, "puds": []})
	a.match_t = TIME


# 果冻开了以后（arena 在 setup 之后才建果冻）：两口锅换成布丁盘
func jel_setup() -> void:
	for pot in pots:
		var old: Variant = pot["node"]
		if old is Node3D and is_instance_valid(old):
			(old as Node3D).queue_free()
		pot["node"] = a._prop3(PLATE_GLB if ResourceLoader.exists(a.A + PLATE_GLB) else PLATE_FILE, pot["pos"], 0.24, 0.0, 0.0)


# 联机里自己在服务器的红队（右边）：自家锅（右边那口）也要显示成蓝色
func recolor(my_team: int) -> void:
	for t in pots.size():
		var blue: bool = (t == my_team)
		(pots[t]["ring"] as MeshInstance3D).material_override = a._fx_mat(Color(0.30, 0.62, 1.0, 0.9) if blue else Color(1.0, 0.30, 0.28, 0.9), false)


func units() -> Array:
	var out: Array = [a.chef]
	out.append_array(a.bots)
	return out


func team_of(u: Dictionary) -> int:
	return a._fat_team(u)


func is_dump(u: Dictionary) -> bool:
	return float(u.get("dump", 0.0)) > 0.0 or not (u.get("carried_by", {}) as Dictionary).is_empty()


func carrying(u: Dictionary) -> bool:
	return not (u.get("carry_v", {}) as Dictionary).is_empty()


func mv(u: Dictionary) -> float:
	return CARRY_SPD if carrying(u) else 1.0


# 血打空：变成汤圆（返回 true 表示已经接管，不走原来的倒地流程）
func zero(u: Dictionary) -> bool:
	if is_dump(u):
		return true
	u["hp"] = 0.0
	u["dump"] = DUMP_T
	u["safe"] = 99.0          # 汤圆不会再被打、也不会被当成目标
	u["esc"] = 0.0
	_drop_carry(u)            # 自己正扛着人：先把人掉下
	stat["dump"] += 1
	if jel():
		# 果冻大乱炖（用户 2026-12-12 改）：被打倒的人整个消失，原地变成一块会晃的布丁；
		# 5 秒内没人扛就复活，被扛走时狂点屏幕挣扎
		a.jelly.reset(u)
		(u["node"] as Node3D).visible = false
		u["shell"] = _shell(u["pos"])
		a._pop((u["pos"] as Vector3) + Vector3(0, 2.0, 0), "变成布丁了！", Color(1.0, 0.86, 0.5), true)
		a._sfx("boom")
		if is_same(u, a.chef):
			a._say("你变成布丁了！5 秒内被扛走就会被下锅，狂点屏幕挣脱")
		return true
	var node: Node3D = u["node"]
	node.visible = false
	var shell: Node3D = _shell(u["pos"])
	u["shell"] = shell
	a._fx_parts("smoke", (u["pos"] as Vector3) + Vector3(0, 0.6, 0), 6, 3.0, 1.1, 0.45, 1.0, 180.0, 0.3)
	a._pop((u["pos"] as Vector3) + Vector3(0, 2.0, 0), "变成汤圆了！", Color(1.0, 0.95, 0.85), true)
	a._sfx("boom")
	if team_of(u) == 0 and is_same(u, a.chef):
		a._say("你被打成汤圆了！5 秒内被扛走就会被下锅，狂点屏幕挣脱")
	return true


func _shell(at: Vector3) -> Node3D:
	if jel():
		return a.jelly.pud_spawn(at)   # 果冻大乱炖：布丁（会像果冻一样晃）
	var n: Node3D = null
	if ResourceLoader.exists(a.A + DUMP_GLB):
		n = a._prop3(DUMP_GLB, at, 1.2, randf() * 360.0, 1.0)
	else:
		n = a._prop3(DUMP_FILE, at, 0.75, randf() * 360.0, 1.0)
	if n != null:
		var tw: Tween = n.create_tween()
		n.scale = Vector3(0.3, 1.5, 0.3)
		tw.tween_property(n, "scale", Vector3.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return n


func _revive(u: Dictionary, hp_k: float) -> void:
	var sh: Variant = u.get("shell")
	if sh is Node3D and is_instance_valid(sh):
		(sh as Node3D).queue_free()
	u["shell"] = null
	u["dump"] = 0.0
	u["carried_by"] = {}
	u["safe"] = 1.0
	var hp0: float = float(u.get("hp", 0.0))
	u["hp"] = (100.0 if is_same(u, a.chef) else a.BOT_HP) * hp_k
	if jel():
		u["hp"] = maxf(hp0, float(u["hp"]))   # 只是被打瘫（血没空）被扛的人，挣脱后血不会变少
		a.jelly.stew_up(u)
	u["pos"] = a._push_out(u["pos"], 0.6)
	(u["node"] as Node3D).visible = true
	(u["node"] as Node3D).position = u["pos"]
	stat["revive"] += 1


# 扛着的人被放下（挣脱、扛的人被打或被放倒）
func _drop_carry(carrier: Dictionary, escaped: bool = false) -> void:
	var v: Dictionary = carrier.get("carry_v", {})
	if v.is_empty():
		return
	carrier["carry_v"] = {}
	v["carried_by"] = {}
	if jel():
		_carry_pose(carrier, false)
	var land: Vector3 = a._push_out((carrier["pos"] as Vector3) + Vector3(randf_range(-1.0, 1.0), 0, randf_range(-1.0, 1.0)), 0.6)
	v["pos"] = land
	if escaped:
		stat["esc"] += 1
		carrier["push"] = ((carrier["pos"] as Vector3) - land).normalized() * 6.0
		if jel() and v.get("shell") is Node3D:
			_pud_escape(v, carrier, land)   # 果冻：布丁从怀里蹦出去，落地 Q 弹一下再"啵"地变回人
			return
		_revive(v, REVIVE_HP)
		a._pop(land + Vector3(0, 2.2, 0), "挣脱了！", Color(0.6, 1.0, 0.6), true)
	else:
		stat["drop"] += 1
		v["dump"] = DROP_DUMP_T
		if jel():
			a.jelly.stew_drop(v, land)   # 从头顶摔下来，软趴趴地弹两下躺着
		var sh: Variant = v.get("shell")
		if sh is Node3D and is_instance_valid(sh):
			var tw: Tween = (sh as Node3D).create_tween()
			tw.tween_property(sh, "position", land, 0.25).set_ease(Tween.EASE_IN)
			if jel():
				tw.parallel().tween_property(sh, "scale", Vector3.ONE, 0.25)
				tw.tween_callback(a.jelly.pud_kick.bind(sh))   # 摔到地上 Q 弹一下
		a._pop(land + Vector3(0, 2.0, 0), "掉下来了！", Color(1.0, 0.86, 0.3), true)


# 果冻大乱炖：挣脱成功的演出（用户 2026-12-12：挣脱以后是什么场景没做）
#   1. 布丁从扛人的人怀里猛地蹦出去，画一道弧落到 1 米多外，落地压扁 Q 弹（扛人的人被弹开、压扁一下）
#   2. 在地上鼓两下，"啵"地一声炸开一团奶油色的果冻屑，人从里面弹出来（先拉长再回弹），短暂无敌
func _pud_escape(v: Dictionary, carrier: Dictionary, land: Vector3) -> void:
	var sh: Node3D = v["shell"]
	if a.demo:
		print("ZTESC t=", snappedf(float(a.clock), 0.1), " f=", Engine.get_process_frames(), " scr=", a.cam.unproject_position(land) if a.cam != null else Vector2.ZERO)
	v["dump"] = 99.0          # 演出期间还算"布丁"：不能被扛、不动；不走 5 秒复活倒计时
	v["pud_pop"] = true
	v["pos"] = land
	carrier["jqv"] = float(carrier.get("jqv", 0.0)) - 6.0   # 扛人的人被蹬开：整个人压扁一下
	var m = a.jelly._mod(carrier)
	if m != null:
		m.wobble(5.0)
	a._sfx_k("jellyBoing", -4.0)
	var from: Vector3 = sh.position
	var mid: Vector3 = (from + land) * 0.5 + Vector3(0, 1.6, 0)
	var tw: Tween = sh.create_tween()
	tw.tween_property(sh, "position", mid, 0.2).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.parallel().tween_property(sh, "scale", Vector3.ONE, 0.3)
	tw.parallel().tween_property(sh, "rotation:y", sh.rotation.y + TAU, 0.42)
	tw.tween_property(sh, "position", land, 0.2).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(func():
		a.jelly.pud_kick(sh)
		a._sfx_k("impactSoft_heavy", -8.0)
		a._fx_parts("smoke", land + Vector3(0, 0.2, 0), 4, 2.0, 0.8, 0.35, 0.5, 180.0, 0.3))
	tw.tween_interval(0.35)
	tw.tween_callback(_pud_burst.bind(v, "挣脱了！"))


# 布丁"啵"地变回人（挣脱落地后、在地上 5 秒没人抱走时都走这里）
func _pud_burst(v: Dictionary, txt: String) -> void:
	v.erase("pud_pop")
	var at: Vector3 = v["pos"]
	var sh: Variant = v.get("shell")
	if sh is Node3D and is_instance_valid(sh):
		at = (sh as Node3D).global_position
		v["pos"] = Vector3(at.x, 0.0, at.z)
	a._burst(at + Vector3(0, 0.5, 0), Color(1.0, 0.86, 0.55), 22, 6.5)
	a._burst(at + Vector3(0, 0.6, 0), Color(0.62, 0.32, 0.18), 10, 5.0)
	a._fx_parts("smoke", at + Vector3(0, 0.5, 0), 7, 3.2, 1.2, 0.5, 1.0, 180.0, 0.3)
	a._sfx_k("jellySquish", -3.0)
	a._sfx_k("jellyBoing", -6.0)
	_revive(v, REVIVE_HP)
	v["safe"] = 1.2
	v["jqv"] = 7.0   # 从布丁里弹出来：先拉长再 Q 弹回去
	var m = a.jelly._mod(v)
	if m != null:
		m.wobble(6.0)
	a._pop(at + Vector3(0, 2.2, 0), txt, Color(0.6, 1.0, 0.6), true)


func _lift(carrier: Dictionary, v: Dictionary) -> void:
	carrier["carry_v"] = v
	carrier["lift_t"] = 0.0
	v["lift_clock"] = float(a.clock)
	v["carried_by"] = carrier
	v["safe"] = 99.0   # 被扛着的人不会再挨打（果冻：只是被打瘫、血没空的人也能扛）
	v["esc"] = 0.0
	carrier["carry_hurt"] = 0.0
	stat["lift"] += 1
	stat["lift%d" % team_of(carrier)] = int(stat.get("lift%d" % team_of(carrier), 0)) + 1
	a._pop((carrier["pos"] as Vector3) + Vector3(0, 2.6, 0), ("抱起来了！" if jel() else "扛起来了！"), Color(1.0, 0.9, 0.4), true)
	if is_same(v, a.chef):
		a._say("你被扛走了！狂点屏幕挣脱")


# 离 u 最近、能扛的敌方汤圆
func near_dump(u: Dictionary, reach: float) -> Dictionary:
	var best: Dictionary = {}
	var bd: float = reach
	for o in units():
		if team_of(o) == team_of(u) or not (o.get("carried_by", {}) as Dictionary).is_empty():
			continue
		if bool(o.get("pud_pop", false)):
			continue   # 正在挣脱演出
		if float(o.get("dump", 0.0)) <= 0.0 and not (jel() and a.jelly.liftable(o)):
			continue   # 果冻大乱炖：被打瘫躺在地上的对手也能扛（不用打空血）
		var d: float = (o["pos"] as Vector3).distance_to(u["pos"])
		if d < bd:
			bd = d
			best = o
	return best


# 玩家按攻击键：旁边有敌方汤圆就开始扛（按住 0.5 秒），返回 true 表示这一下不挥锅
func chef_lift(dt: float, pressed: bool) -> bool:
	var c: Dictionary = a.chef
	if carrying(c) or is_dump(c):
		return true
	var v: Dictionary = near_dump(c, LIFT_R)
	if v.is_empty() or not pressed:
		c["lift_t"] = 0.0
		return false
	c["lift_t"] = float(c.get("lift_t", 0.0)) + dt
	if float(c["lift_t"]) >= LIFT_T:
		_lift(c, v)
	return true


# 被扛的人点屏幕
var taps: int = 0             # 联机：点屏幕次数，pvp_arena_link 读走发给服务器


func tap() -> void:
	taps += 1
	var c: Dictionary = a.chef
	if (c.get("carried_by", {}) as Dictionary).is_empty():
		return
	c["esc"] = float(c.get("esc", 0.0)) + 1.0
	a._pop((c["pos"] as Vector3) + Vector3(randf_range(-0.6, 0.6), 2.8, 0), "挣！", Color(1, 1, 1), false)
	punch(c.get("shell"))
	if jel():
		a.jelly.squirm(c)
		if c.get("shell") is Node3D:
			a.jelly.pud_kick(c["shell"])
	tap_flash = 1.0


# 有人挨打（_chef_hurt / _bot_hurt 里调）：扛人的人被打够了就把人掉下
func esc_need() -> float:
	return PUD_ESC if jel() else float(ESC_TAPS)


func hurt(u: Dictionary, dmg: float) -> void:
	if not carrying(u):
		return
	u["carry_hurt"] = float(u.get("carry_hurt", 0.0)) + dmg
	var full: float = 100.0 if is_same(u, a.chef) else a.BOT_HP
	if jel():
		# 队友打抱布丁的人：帮被抱的人挣扎
		var v: Dictionary = u.get("carry_v", {})
		v["esc"] = float(v.get("esc", 0.0)) + dmg / full * PUD_HELP
		var sh: Variant = v.get("shell")
		if sh is Node3D and is_instance_valid(sh):
			a.jelly.pud_kick(sh)
			a._pop((sh as Node3D).global_position + Vector3(randf_range(-0.4, 0.4), 1.4, 0), "帮挣！", Color(0.6, 1.0, 0.6), false)
		if float(v["esc"]) >= esc_need():
			_drop_carry(u, true)
			return
	if float(u["carry_hurt"]) >= full * (PUD_DROP if jel() else DROP_DMG):
		_drop_carry(u)


# 每帧：汤圆计时、被扛着跟着走、挣脱、下锅、计分、时间
func rules(dt: float) -> void:
	a.match_t -= dt
	if jel():
		for pot in pots:
			var pa: Array = pot.get("puds", [])
			for i in pa.size():
				a.jelly.pud_wobble(pa[i], a.clock, 0.0, float(i) * 0.9 + float(pot["team"]) * 0.4)   # 盘子上的布丁也一直 Q 弹
	for u in units():
		var v: Dictionary = u.get("carry_v", {})
		if not v.is_empty():
			# 扛着的人：在头顶上，跟着走
			v["pos"] = u["pos"]
			var sh: Variant = v.get("shell")
			if sh is Node3D and is_instance_valid(sh):
				var top: float = a._hero_h() * 0.72
				var hold: Vector3 = (u["pos"] as Vector3) + Vector3(0, top + sin(a.clock * 18.0) * 0.06, 0)
				if jel():
					# 扛的人两手在胸前抱住布丁，布丁夹在两臂之间（用户：布丁挂在头顶上不自然）
					var cp = _carry_pose(u, true)
					var hw: Vector3 = cp.hands if cp != null else Vector3.ZERO
					var fw: Vector3 = Vector3(sin(float(u.get("yaw_show", u.get("yaw", 0.0)))), 0.0, cos(float(u.get("yaw_show", u.get("yaw", 0.0)))))
					if hw != Vector3.ZERO and float(cp.amount) > 0.5:
						hold = Vector3(hw.x, (u["pos"] as Vector3).y + maxf(0.15, hw.y - (u["pos"] as Vector3).y - 0.38), hw.z) + fw * 0.12
					else:
						hold = (u["pos"] as Vector3) + fw * 0.55 + Vector3(0, float(u.get("jh", a._hero_h() * 0.75)) * 0.3, 0)
					(sh as Node3D).scale = Vector3.ONE * 0.72   # 抱在怀里比地上那块小一点，别把人整个挡住
				(sh as Node3D).position = hold
				if not jel():
					wobble(sh, true, a.clock)   # 果冻：两手托着，不再左右甩，只是自己 Q 弹
				if jel():
					a.jelly.pud_wobble(sh, a.clock, 0.6)
			# 被扛的人挣扎（人机每点一下汤圆也扭一下，看得出在挣）
			if not is_same(v, a.chef):
				if randf() < (PUD_BOT_RATE if jel() else BOT_TAP_RATE) * dt * (6.0 if a.demo and OS.get_cmdline_user_args().has("--jesc") else 1.0):   # --jesc：录挣脱演出用，人机挣得快
					v["esc"] = float(v.get("esc", 0.0)) + 1.0
					punch(sh)
					if jel():
						a.jelly.squirm(v)
						if sh is Node3D and is_instance_valid(sh):
							a.jelly.pud_kick(sh)
			if float(v.get("esc", 0.0)) >= esc_need():
				_drop_carry(u, true)
				continue
			# 到自家锅边：下锅
			var pot: Dictionary = pots[team_of(u)]
			if (u["pos"] as Vector3).distance_to(pot["pos"]) < COOK_R:
				_cook(u, v, pot)
			continue
		if bool(u.get("pud_pop", false)):
			continue   # 正在演挣脱（布丁飞出去、落地、变回人）
		if float(u.get("dump", 0.0)) > 0.0 and (u.get("carried_by", {}) as Dictionary).is_empty():
			u["dump"] = float(u["dump"]) - dt
			var sh2: Variant = u.get("shell")
			if sh2 is Node3D and is_instance_valid(sh2):
				wobble(sh2, false, a.clock + float(a.bots.find(u)) * 0.7)
				if jel():
					a.jelly.pud_wobble(sh2, a.clock, 0.0, float(a.bots.find(u)) * 0.7)
			if float(u["dump"]) <= 0.0:
				if jel():
					_pud_burst(u, "复活了！")   # 布丁"啵"地变回人
				else:
					_revive(u, REVIVE_HP)
					a._pop((u["pos"] as Vector3) + Vector3(0, 2.2, 0), "复活了！", Color(0.6, 1.0, 0.6), true)
	var s0: int = a.held
	var s1: int = a.held_e
	if s0 >= WIN or s1 >= WIN or (a.match_t <= 0.0 and s0 != s1):
		# 等 0.8 秒让最后一个汤圆落进锅、锅冒完泡再结算（否则结算画面会定格在汤圆还举在头顶上）
		win_wait += dt
		if win_wait >= 0.8:
			end_clean()
			a._finish(s0 > s1)
		return
	if a.match_t <= 0.0:
		if not overtime:
			overtime = true
			a._say("平分！加时：下一个下锅的队赢")


# 汤圆在扭：被扛着时左右甩得厉害，躺在地上时一阵一阵地拱（想爬起来）。联机 pvp_arena_link 也用
static func wobble(sh: Variant, carried: bool, t: float) -> void:
	if not (sh is Node3D and is_instance_valid(sh)):
		return
	var n: Node3D = sh
	if carried:
		n.rotation.z = sin(t * 21.0) * 0.22
		n.rotation.x = sin(t * 15.0 + 1.3) * 0.14
	else:
		var burst: float = maxf(0.0, sin(t * 3.2))          # 拱一下、歇一下
		n.rotation.z = sin(t * 17.0) * 0.20 * burst
		n.rotation.x = sin(t * 11.0) * 0.08 * burst


# 挣一下：汤圆压扁再弹回（点屏幕 / 人机挣扎时）
static func punch(sh: Variant) -> void:
	if not (sh is Node3D and is_instance_valid(sh)):
		return
	if (sh as Node3D).has_meta("pud"):
		return   # 布丁：挣一下由 jelly.pud_kick 猛弹（缩放在里面那层模型上，不动外层）
	var n: Node3D = sh
	var tw: Tween = n.create_tween()
	tw.tween_property(n, "scale", Vector3(1.22, 0.78, 1.22), 0.05)
	tw.tween_property(n, "scale", Vector3.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# 头顶挣扎条要画的东西：[{at 汤圆位置, f 进度 0~1, me 是不是我自己}]
func bars() -> Array:
	var out: Array = []
	if not net_bars.is_empty() or a.get("net") != null:
		for s in net_bars:
			var e: Dictionary = net_bars[s]
			var sh: Variant = e.get("sh")
			if sh is Node3D and is_instance_valid(sh):
				out.append({"at": (sh as Node3D).global_position, "f": float(e["f"]), "me": bool(e["me"])})
		return out
	for u in units():
		var c: Dictionary = u.get("carried_by", {})
		if c.is_empty():
			continue
		var sh2: Variant = u.get("shell")
		if sh2 is Node3D and is_instance_valid(sh2):
			out.append({"at": (sh2 as Node3D).global_position, "f": clampf(float(u.get("esc", 0.0)) / esc_need(), 0.0, 1.0), "me": is_same(u, a.chef)})
		elif jel():
			out.append({"at": (u["node"] as Node3D).global_position + Vector3(0, 0.6, 0), "f": clampf(float(u.get("esc", 0.0)) / esc_need(), 0.0, 1.0), "me": is_same(u, a.chef)})
	return out


# 结算前：还举在头顶上的汤圆收掉（结算镜头拉近主厨，头上顶个汤圆很怪）
func end_clean() -> void:
	for u in units():
		var v: Dictionary = u.get("carry_v", {})
		if v.is_empty():
			continue
		var sh: Variant = v.get("shell")
		if sh is Node3D and is_instance_valid(sh):
			(sh as Node3D).queue_free()
		v["shell"] = null


func _cook(carrier: Dictionary, v: Dictionary, pot: Dictionary) -> void:
	if a.demo:
		print("ZTCARRY cook dur=", snappedf(float(a.clock) - float(v.get("lift_clock", a.clock)), 0.1), " esc=", snappedf(float(v.get("esc", 0.0)), 0.1))
	if jel():
		_carry_pose(carrier, false)
	carrier["carry_v"] = {}
	v["carried_by"] = {}
	v["dump"] = 0.0
	stat["cook"] += 1
	var sh: Variant = v.get("shell")
	var pp: Vector3 = pot["pos"]
	if jel() and not (sh is Node3D and is_instance_valid(sh)):
		# 果冻：头顶上软趴趴的人变成一坨果冻布丁抛进锅（布丁暂借面包团模型罩一层粉色果冻皮，缺正式布丁模型）
		sh = _shell((v["node"] as Node3D).global_position)
		if sh != null:
			var pud := ShaderMaterial.new()
			pud.shader = a.jelly.SKIN
			pud.set_shader_parameter("hp", 0.0)
			pud.set_shader_parameter("heat", 0.35)
			for mn in (sh as Node3D).find_children("*", "MeshInstance3D", true, false):
				(mn as MeshInstance3D).material_overlay = pud
		a.jelly.reset(v)
		a._sfx_k("jellySquish", -4.0)
	cook_fx(sh, pot)
	v["shell"] = null
	_cook_score(carrier, v, team_of(carrier), pp)


# 果冻大乱炖：布丁抛到自家布丁盘上，摆好留着（第 1 个放中间，后面围一圈）
func _plate_land(sh: Node3D, pot: Dictionary) -> void:
	var pp: Vector3 = pot["pos"]
	var arr: Array = pot.get("puds", [])
	var k: int = arr.size()
	var off := Vector3.ZERO
	if k > 0:
		var ang: float = TAU * float(k - 1) / 6.0 + 0.4
		off = Vector3(cos(ang), 0.0, sin(ang)) * 0.62
	var land: Vector3 = pp + off + Vector3(0, 0.2, 0)
	arr.append(sh)
	pot["puds"] = arr
	var tw: Tween = sh.create_tween()
	tw.tween_property(sh, "position", (sh.position + land) * 0.5 + Vector3(0, 2.4, 0), 0.2).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(sh, "scale", Vector3.ONE * 0.62, 0.42)
	tw.tween_property(sh, "position", land, 0.22).set_ease(Tween.EASE_IN)
	tw.tween_callback(func():
		a.jelly.pud_kick(sh)   # 落到盘子上 Q 弹一下
		a._sfx_k("jellyBoing", -6.0)
		a._fx_parts("smoke", land + Vector3(0, 0.3, 0), 5, 2.4, 0.9, 0.4, 0.6, 180.0, 0.3)
		a._burst(land + Vector3(0, 0.6, 0), Color(1.0, 0.85, 0.5), 14, 5.0))
	var pn: Variant = pot["node"]
	if pn is Node3D and is_instance_valid(pn):
		var t2: Tween = (pn as Node3D).create_tween()
		t2.tween_interval(0.42)
		t2.tween_property(pn, "scale", Vector3(1.12, 0.8, 1.12), 0.08)
		t2.tween_property(pn, "scale", Vector3.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# 扛布丁的人两手举过头顶托住（zt_carry_pose.gd）；放下时手慢慢落回
func _carry_pose(u: Dictionary, on: bool) -> Variant:
	var inst = u.get("inst")
	if inst == null or not is_instance_valid(inst):
		return null
	var sks: Array = (inst as Node).find_children("*", "Skeleton3D", true, false)
	if sks.is_empty():
		return null
	var sk: Skeleton3D = sks[0]
	var m: Node = sk.get_node_or_null("ZtCarry")
	if m == null and on:
		m = CARRY_POSE.new()
		m.name = "ZtCarry"
		m.ref = u.get("turn")
		sk.add_child(m)
	if m != null:
		m.target = 1.0 if on else 0.0
	return m


# 下锅的画面：汤圆抛进锅、锅身一弹、冒白汽水花（联机 pvp_arena_link 也用）
func cook_fx(sh: Variant, pot: Dictionary) -> void:
	var pp: Vector3 = pot["pos"]
	if jel() and sh is Node3D and is_instance_valid(sh):
		_plate_land(sh, pot)
		return
	if sh is Node3D and is_instance_valid(sh):
		var tw: Tween = (sh as Node3D).create_tween()
		tw.tween_property(sh, "position", pp + Vector3(0, 2.6, 0), 0.18).set_ease(Tween.EASE_OUT)
		tw.tween_property(sh, "position", pp + Vector3(0, 0.6, 0), 0.22).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(sh, "scale", Vector3.ONE * 0.3, 0.22)
		tw.tween_callback((sh as Node3D).queue_free)
	# 锅冒泡：锅身一弹、冒白汽和水花
	var pn: Variant = pot["node"]
	if pn is Node3D and is_instance_valid(pn):
		var t2: Tween = (pn as Node3D).create_tween()
		t2.tween_interval(0.4)
		t2.tween_property(pn, "scale", Vector3(1.18, 0.86, 1.18), 0.08)
		t2.tween_property(pn, "scale", Vector3.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var fx_t: Tween = a.create_tween()
	fx_t.tween_interval(0.4)
	fx_t.tween_callback(a._fx_parts.bind("smoke", pp + Vector3(0, 1.3, 0), 10, 3.6, 1.4, 0.9, -1.5, 40.0, 0.5))
	fx_t.tween_callback(a._burst.bind(pp + Vector3(0, 1.2, 0), Color(1.0, 0.85, 0.5), 18, 6.0))
	fx_t.tween_callback(a._sfx.bind("boom"))


func _cook_score(carrier: Dictionary, v: Dictionary, team: int, pp: Vector3) -> void:
	stat["cook%d" % team] = int(stat.get("cook%d" % team, 0)) + 1
	if team == 0:
		a.held += 1
	else:
		a.held_e += 1
	a._pop(pp + Vector3(0, 3.0, 0), ("做成布丁！+1" if jel() else "下锅！+1"), Color(1.0, 0.86, 0.3) if team == 0 else Color(1.0, 0.5, 0.45), true)
	a._say("%s 把 %s 下锅了！" % [_name(carrier), _name(v)])   # 显示名在译文里：简中「X 把 Y 摆上了盘子！」、英文 plated；用同一句才有 21 语言译文和人名翻译
	if not carrier.has("cooks"):
		carrier["cooks"] = 0
	carrier["cooks"] = int(carrier["cooks"]) + 1
	# 被煮的人：4 秒后在自家出生点回场（走原来的倒地流程）
	v["hp"] = 0.0
	v["safe"] = 0.0
	(v["node"] as Node3D).visible = false
	if is_same(v, a.chef):
		a.chef["down"] = COOK_DOWN
		a.chef["pos"] = a._cell_pos(a.start_cell)
		a.me_d += 1
	else:
		v["down"] = COOK_DOWN
		v["d"] = int(v.get("d", 0)) + 1
		v["pos"] = v["home"]
	if is_same(carrier, a.chef):
		a.me_k += 1
		a.kills += 1
		a._ko_badge(pp)
	else:
		carrier["k"] = int(carrier.get("k", 0)) + 1


func _name(u: Dictionary) -> String:
	return "你" if is_same(u, a.chef) else String(u.get("name", "?"))


# 主厨这一帧是不是在当汤圆（是的话 _chef 直接返回，不走移动和出手）
func chef_frame(_dt: float) -> bool:
	var c: Dictionary = a.chef
	if not is_dump(c):
		return false
	a.joy = Vector2.ZERO
	(c["node"] as Node3D).position = c["pos"]
	return true


func bot_frame(b: Dictionary, _dt: float) -> bool:
	if not is_dump(b):
		return false
	(b["node"] as Node3D).position = b["pos"]
	return true


# 人机的打法：{goal, stop, engage, chase}
func bot_plan(b: Dictionary, dt: float, allow_lift: bool = true) -> Dictionary:
	var team: int = team_of(b)
	var pos: Vector3 = b["pos"]
	if carrying(b):
		# 扛着人：直奔自家锅，不打架
		return {"goal": pots[team]["pos"], "stop": 0.3, "engage": 0.0, "chase": false}
	# 队友被扛走：追上去打扛人的人
	for o in units():
		if team_of(o) == team:
			var cb: Dictionary = o.get("carried_by", {})
			if not cb.is_empty() and pos.distance_to(cb["pos"]) < 18.0:
				return {"goal": cb["pos"], "stop": 1.4, "engage": 7.0, "chase": true}
	# 附近有敌方汤圆：去扛（最近的那个人机去，别全队都去）
	var v: Dictionary = near_dump(b, 16.0)
	if not v.is_empty():
		var nearest: bool = true
		for o in a.bots:
			if not is_same(o, b) and int(o["team"]) == team and not is_dump(o) and not carrying(o) and (o["pos"] as Vector3).distance_to(v["pos"]) < pos.distance_to(v["pos"]) - 0.5:
				nearest = false
				break
		if a.demo and team == 0 and not is_same(b, a.chef) and not carrying(a.chef) and not is_dump(a.chef) and (a.chef["pos"] as Vector3).distance_to(v["pos"]) < pos.distance_to(v["pos"]):
			nearest = false   # 演示录屏：主厨更近就让主厨去扛
		if nearest:
			if allow_lift and pos.distance_to(v["pos"]) < LIFT_R:
				b["lift_t"] = float(b.get("lift_t", 0.0)) + dt
				if float(b["lift_t"]) >= LIFT_T:
					_lift(b, v)
			return {"goal": v["pos"], "stop": 0.6, "engage": 1.5, "chase": false, "lift": true}
	b["lift_t"] = 0.0
	# 平时：集火——挑 14 米内血最少、离得近的敌人打（打成汤圆才有分）
	var prey: Dictionary = {}
	var score: float = 1e9
	for o in units():
		if team_of(o) == team or is_dump(o) or float(o.get("down", 0.0)) > 0.0 or a._hid(o):
			continue
		var d: float = pos.distance_to(o["pos"])
		if d > 14.0:
			continue
		var full: float = 100.0 if is_same(o, a.chef) else a.BOT_HP
		var sc: float = float(o["hp"]) / full * 10.0 + d
		if sc < score:
			score = sc
			prey = o
	if not prey.is_empty():
		return {"goal": prey["pos"], "stop": 1.6, "engage": 7.0, "chase": true}
	var idx: int = int(b["idx"])
	var foe_x: float = 6.0 if team == 0 else -6.0
	var goal: Vector3 = Vector3(foe_x * (0.2 if idx == 2 else 0.6), 0.0, (float(idx) - 1.0) * 4.0)
	return {"goal": goal, "stop": 1.0, "engage": 6.0, "chase": true}


# 演示（--demo）里替玩家开：和人机同一套打法
var show_forced: bool = false


func demo(dt: float) -> void:
	var c: Dictionary = a.chef
	# 录屏演示（--show=stew）：主厨自己下锅一个人之后，故意让主厨被打成汤圆，拍对面把他扛走的样子
	if a.fat_show >= 0.0 and not show_forced and int(stat.get("cook0", 0)) >= 1 and not carrying(c) and not is_dump(c):
		var close: bool = false
		for b in a.bots:
			if int(b["team"]) == 1 and not is_dump(b) and float(b["down"]) <= 0.0 and (b["pos"] as Vector3).distance_to(c["pos"]) < 5.0:
				close = true
		if close:
			show_forced = true
			zero(c)
	if is_dump(c):
		if randf() < (7.0 if a.fat_show >= 0.0 else 4.0) * dt:   # 演示：按真人狂点的速度（约 7 下/秒），看得到挣扎条涨
			tap()
		return
	var plan: Dictionary = bot_plan({"team": 0, "pos": c["pos"], "idx": 1, "carry_v": c.get("carry_v", {})}, dt, false)
	var goal: Vector3 = plan["goal"]
	var v: Dictionary = near_dump(c, LIFT_R)
	var pressed: bool = not v.is_empty() and not carrying(c)
	if pressed:
		a.atk_buf = 0.12   # 和真人一样：按住攻击键（_chef 里的 chef_lift 计时）
	if not carrying(c) and not pressed and not bool(plan.get("lift", false)):
		var foe: Dictionary = {}
		var fd: float = 7.0
		for b in a.bots:
			if int(b["team"]) == 1 and float(b["down"]) <= 0.0 and not is_dump(b):
				var d: float = (b["pos"] as Vector3).distance_to(c["pos"])
				if d < fd:
					fd = d
					foe = b
		if not foe.is_empty():
			goal = foe["pos"]
			if fd < 3.2:
				a.atk_buf = 0.12
	var to: Vector3 = goal - (c["pos"] as Vector3)
	to.y = 0.0
	a.joy = Vector2(to.x, to.z).normalized() if to.length() > 0.5 else Vector2.ZERO
