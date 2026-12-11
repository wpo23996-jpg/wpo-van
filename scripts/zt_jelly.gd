extends RefCounted
# 果冻身体玩法（试做 2026-12-11，只在单机人机局；联机局不开，见 net）
# 用户原意：只要挨打身体就像果冻一样弹；连着挨几下或挨一记重击就被打瘫、身体软掉，过一会儿再爬起来，轻飘飘的。
# 规则（数字都是暂定，集中在 K 里）：
#   1. 每次挨打：骨头往挨打方向甩、整个人压扁再弹回，来回晃几下（zt_jelly_bones.gd + 身体弹簧）
#   2. 软化：1.8 秒内连着挨打攒层数，攒满 4 层 → 被打瘫（瘫软弹飞）
#      一下打掉 40% 以上血量（重击，比如主厨大招）→ 直接打瘫，飞得更远还会空翻
#   3. 打瘫：被弹飞、落地弹两下，撞到墙会反弹（果冻拍墙，额外掉一点血）；躺 1.1 秒，手脚头软软垂着，然后弹起来
#      弹飞途中撞到自己的队友，队友也挨一下、被撞得晃（果冻保龄球）
#      躺着时再挨打会被打得弹起来（最多 2 次），受到的伤害 ×1.25
#      玩家被打瘫时狂点攻击键能早点爬起来（每下少躺 0.18 秒）
#   4. 爬起来后 2 秒内不会再被打瘫（还会晃、还会掉血），免得一直被连控
# 血量打空（击倒）时也用同样的弹飞代替原来的倒地动作，最后照旧缩小消失、回场。

const K: Dictionary = {
	"WINDOW": 1.8,        # 连击窗口（秒）
	"STACKS": 4,          # 攒满几层被打瘫
	"HEAVY": 0.40,        # 一下打掉最大血量的多少算重击
	"GUARD": 2.0,         # 爬起来后几秒内不会再被打瘫
	"LIE": 1.1,           # 躺多久
	"MASH": 0.18,         # 玩家每点一下攻击少躺多久
	"UP": 0.42,           # 爬起来用多久
	"V": 4.6,             # 被打瘫时水平飞出速度（米/秒）
	"V_HEAVY": 7.2,
	"VY": 5.2,            # 往上弹的速度
	"VY_HEAVY": 7.0,
	"G": 15.0,            # 重力（比真实小，飘一点）
	"BOUNCE": 0.42,       # 落地反弹保留的竖直速度
	"JUGGLE": 2,          # 躺着时最多被打得弹起几次
	"DMG_K": 1.25,        # 瘫着挨打的伤害倍数
	"WALL_DMG": 0.08,     # 撞墙掉最大血量的比例（速度够快才算）
	"BOWL_DMG": 0.10,     # 撞到队友，队友掉最大血量的比例
	"RAT_STACKS": 3,      # 老鼠攒几层被打瘫（老鼠血少，不用重击规则，不然一碰就飞）
	# 混战不乱（用户 2026-12-11：一堆人打起来会很乱）
	"CAP": 2,             # 一个人周围 CAP_R 米内最多同时有几个"被打瘫"的身体；满了就只晃不瘫（玩家打出来的和击倒不受限）
	"CAP_R": 6.0,
	"CROWD_N": 4,         # 身边 CROWD_R 米内站着这么多人算混战
	"CROWD_R": 4.0,
	"CROWD_K": 0.5,       # 混战里和玩家无关的挨打，晃动幅度乘这个
}

const BONES = preload("res://scripts/zt_jelly_bones.gd")

var a   # zt_arena


func _init(arena) -> void:
	a = arena


func _mod(u: Dictionary):
	if u.has("jb"):
		return u["jb"] if is_instance_valid(u["jb"]) else null
	u["jb"] = null
	var inst: Node3D = u.get("inst")
	if inst == null or not is_instance_valid(inst):
		return null
	var sks: Array = inst.find_children("*", "Skeleton3D", true, false)
	if sks.is_empty():
		return null
	# 站着时的身高（躺下时把身体中心摆回原位，免得头伸进墙里）
	var top: float = 0.0
	var bot: float = 0.0
	var first := true
	for mn in inst.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = mn
		if not mi.is_inside_tree() or mi.get_parent() is BoneAttachment3D:
			continue
		var bb: AABB = mi.global_transform * mi.get_aabb()
		top = bb.end.y if first else maxf(top, bb.end.y)
		bot = bb.position.y if first else minf(bot, bb.position.y)
		first = false
	u["jh"] = clampf(top - bot, 0.8, 3.5) if not first else 1.6
	var m = BONES.new()
	m.name = "ZtJelly"
	(sks[0] as Skeleton3D).add_child(m)
	u["jb"] = m
	return m


var crowd_on: bool = not OS.get_cmdline_user_args().has("--jellyraw")   # 测试用：--jellyraw 关掉"混战不乱"那几条，录对比
var dead: Array = []   # 打死的老鼠：已经离开 rats 列表，还要把弹飞演完


func is_rat(u: Dictionary) -> bool:
	return u.has("max") and not u.has("team")


func _maxhp(u: Dictionary) -> float:
	if is_rat(u):
		return float(u["max"])
	return 100.0 if is_same(u, a.chef) else float(a.BOT_HP)


func _team(u: Dictionary) -> int:
	if is_rat(u):
		return 9
	return 0 if is_same(u, a.chef) else int(u.get("team", 0))


func _all() -> Array:
	var out: Array = []
	if not a.chef.is_empty():
		out.append(a.chef)
	out.append_array(a.bots)
	if "rats" in a:
		out.append_array(a.rats)
	return out


func _crowd(pos: Vector3) -> int:
	var n: int = 0
	for o in _all():
		if float(o.get("down", 0.0)) <= 0.0 and not bool(o.get("dead", false)) and not o.has("fl") and (o["pos"] as Vector3).distance_to(pos) < float(K["CROWD_R"]):
			n += 1
	return n


func _flops_near(pos: Vector3) -> int:
	var n: int = 0
	for o in _all():
		if o.has("fl") and (o["pos"] as Vector3).distance_to(pos) < float(K["CAP_R"]):
			n += 1
	for o in dead:
		if o.has("fl") and (o["pos"] as Vector3).distance_to(pos) < float(K["CAP_R"]):
			n += 1
	return n


func tick_dead(dt: float) -> void:
	for u in dead.duplicate():
		var node = u.get("node")
		if node == null or not is_instance_valid(node) or not u.has("fl"):
			dead.erase(u)
			continue
		if not bool(u.get("dead", false)):
			continue   # 没真死（进化鼠复活之类）：还在 rats 列表里，由那边每帧调
		frame(u, dt)


func flopping(u: Dictionary) -> bool:
	return u.has("fl")


func dmg_k(u: Dictionary) -> float:
	return float(K["DMG_K"]) if u.has("fl") else 1.0


# 挨打：dmg 是实际扣的血，push 是被推的方向（世界空间）。ko=这一下把血打空了
func hit(u: Dictionary, dmg: float, push: Vector3, by_chef: bool, ko: bool = false) -> void:
	var m = _mod(u)
	var frac: float = clampf(dmg / maxf(1.0, _maxhp(u)), 0.0, 1.0)
	push.y = 0.0
	if push.length() < 0.01:
		push = Vector3(randf_range(-1, 1), 0.0, randf_range(-1, 1))
	var pd: Vector3 = push.normalized()
	# 混战不乱：身边挤着一堆人时，和玩家无关的挨打（不是玩家打的、挨打的也不是玩家）晃小一点，玩家打出来的照样晃满
	var mine: bool = by_chef or is_same(u, a.chef)
	var amp: float = 1.0 if mine or not crowd_on or _crowd(u["pos"]) < int(K["CROWD_N"]) else float(K["CROWD_K"])
	if m != null:
		m.kick(pd, (4.0 + 14.0 * frac) * amp)
	u["jqv"] = float(u.get("jqv", 0.0)) - (2.6 + 9.0 * frac) * amp   # 整个人压扁一下
	var now: float = float(a.clock)
	if ko and is_rat(u) and not dead.has(u):
		dead.append(u)
	if is_rat(u) and String(u.get("evo", "")) != "" and not ko:
		return   # 进化鼠（结茧、钻地、叠罗汉）有自己的状态，只晃不瘫，免得打乱它们的计时
	if u.has("fl"):
		var fl: Dictionary = u["fl"]
		if String(fl["ph"]) == "lie" and int(fl["jug"]) < int(K["JUGGLE"]):
			# 躺着被打：又被打得弹起来
			fl["jug"] = int(fl["jug"]) + 1
			fl["ph"] = "fly"
			fl["vy"] = 3.4 + 4.0 * frac
			fl["v"] = (fl["v"] as Vector3) + pd * 1.8
			fl["bn"] = 1
		return
	var rat: bool = is_rat(u)
	var heavy: bool = frac >= float(K["HEAVY"]) and not rat
	if not ko and not heavy and float(u.get("jguard", 0.0)) > 0.0:
		return
	if now - float(u.get("jlast", -99.0)) <= float(K["WINDOW"]):
		u["jst"] = int(u.get("jst", 0)) + 1
	else:
		u["jst"] = 1
	u["jlast"] = now
	var need: int = int(K["RAT_STACKS"] if rat else K["STACKS"])
	if ko or heavy or int(u["jst"]) >= need:
		if crowd_on and not ko and not mine and _flops_near(u["pos"]) >= int(K["CAP"]):
			# 名额满了：这一下只晃不瘫，层数停在差一下的位置
			u["jst"] = need - 1
			if m != null:
				m.wobble(4.0)
			return
		flop(u, pd, heavy or ko, by_chef)


func stacks(u: Dictionary) -> int:
	if float(a.clock) - float(u.get("jlast", -99.0)) > float(K["WINDOW"]):
		return 0
	return int(u.get("jst", 0))


func flop(u: Dictionary, pd: Vector3, heavy: bool, by_chef: bool) -> void:
	u["jst"] = 0
	var yaw: float = atan2(-pd.x, -pd.z)   # 脸朝打来的方向，往后仰着飞出去
	if is_rat(u):
		yaw = float(u.get("yaw", yaw))   # 老鼠四脚着地：不转身，侧翻成肚皮朝天
	u["fl"] = {"ph": "fly", "t": 0.0, "v": pd * float(K["V_HEAVY"] if heavy else K["V"]), "vy": float(K["VY_HEAVY"] if heavy else K["VY"]),
		"y": 0.0, "bn": 0, "jug": 0, "yaw": yaw, "pitch": 0.0, "spin": -11.0 if heavy else 0.0, "lie": float(K["LIE"]),
		"by_chef": by_chef, "src": a.atk_src, "bowled": [], "wall_t": 0.0, "quad": is_rat(u)}
	if is_rat(u):
		u["fl"]["v"] = (u["fl"]["v"] as Vector3) * 0.75
		u["fl"]["vy"] = float(u["fl"]["vy"]) * 0.8
	var m = _mod(u)
	if m != null:
		m.kick(pd, 9.0 if heavy else 6.0)
	u["push"] = Vector3.ZERO
	if String(a.mode) == "soccer" and is_same(a.ball_holder, u):
		a._ball_drop()   # 足球：被打瘫，球脱手
	_pop_cheese(u, pd)
	if is_same(u, a.chef):
		u["vel"] = Vector3.ZERO
		u["state"] = "idle"
	var an: AnimationPlayer = u.get("anim")
	if an != null and an.has_animation("hit"):
		an.speed_scale = 0.6
		an.play("hit", 0.08)
	elif an != null and an.has_animation("idle"):
		an.speed_scale = 0.5
		an.play("idle", 0.1)
	a._sfx_k("impactSoft_heavy", -6.0 if by_chef or is_same(u, a.chef) else -11.0)
	if a.demo:
		print("ZTJELLY flop who=", "chef" if is_same(u, a.chef) else String(u.get("name", "?")), " heavy=", heavy, " t=", snappedf(float(a.clock), 0.1), " f=", Engine.get_process_frames(), " bones=", m.bone_count() if m != null else -1)


func _pop_cheese(u: Dictionary, pd: Vector3) -> void:
	# 奶酪争霸：被打瘫（没被打空血）时身上弹出 1 块奶酪，往飞出去的方向落（调研建议：弹飞要服务于抢目标）
	if String(a.mode) != "cheese" or a.bots.is_empty() or is_rat(u) or a.stew != null or a.brew != null:
		return
	if int(u.get("carry", 0)) <= 0 or float(u.get("hp", 1.0)) <= 0.0:
		return
	u["carry"] = int(u["carry"]) - 1
	if is_same(u, a.chef) or _team(u) == 0:
		a.held = maxi(0, int(a.held) - 1)
	else:
		a.held_e = maxi(0, int(a.held_e) - 1)
	var at: Vector3 = u["pos"]
	a._drop_cheese(at, a._push_out(at + pd * 2.2 + Vector3(randf_range(-0.6, 0.6), 0.0, randf_range(-0.6, 0.6)), 0.5))


func reset(u: Dictionary) -> void:
	u.erase("fl")
	u["jst"] = 0
	u["jq"] = 0.0
	u["jqv"] = 0.0
	var m = _mod(u)
	if m != null:
		m.limp = 0.0
	var node: Node3D = u.get("node")
	if node != null:
		node.position.y = 0.0


# 身体整体的压扁拉伸弹簧（_lively 里乘到 scale 上）
func body_scale(u: Dictionary, dt: float) -> Vector3:
	var q: float = float(u.get("jq", 0.0))
	var qv: float = float(u.get("jqv", 0.0))
	var steps: int = maxi(1, int(ceil(dt / 0.005)))
	var h: float = dt / float(steps)
	for _i in steps:
		qv += (-q * 260.0 - qv * 7.0) * h
		q += qv * h
	q = clampf(q, -0.30, 0.30)
	u["jq"] = q
	u["jqv"] = qv
	return Vector3(1.0 - q * 0.55, 1.0 + q, 1.0 - q * 0.55)


# 每帧：被打瘫时接管这个角色的移动和姿势，返回 true 表示这帧别的逻辑不要动它
func frame(u: Dictionary, dt: float) -> bool:
	_mod(u)
	u["jguard"] = maxf(0.0, float(u.get("jguard", 0.0)) - dt)
	if not u.has("fl"):
		return false
	var fl: Dictionary = u["fl"]
	var m = _mod(u)
	var node: Node3D = u["node"]
	var turn: Node3D = u["turn"]
	var pos: Vector3 = u["pos"]
	fl["t"] = float(fl["t"]) + dt
	var ph: String = fl["ph"]
	var lie_p: float = -1.42   # 躺平（往后仰）
	if bool(fl.get("quad", false)):
		lie_p = 2.9   # 四脚的老鼠：侧翻成肚皮朝天，四脚朝天
	if ph == "fly":
		var v: Vector3 = fl["v"]
		fl["vy"] = float(fl["vy"]) - float(K["G"]) * dt
		fl["y"] = float(fl["y"]) + float(fl["vy"]) * dt
		var np: Vector3 = pos + v * dt
		var fixed: Vector3 = a._push_out(np, _lie_r(u, fl))
		fl["wall_t"] = maxf(0.0, float(fl["wall_t"]) - dt)
		if fixed.distance_to(np) > 0.01 and float(fl["wall_t"]) <= 0.0:
			# 撞墙：像果冻一样拍上去再弹回来
			var n: Vector3 = (fixed - np)
			n.y = 0.0
			n = n.normalized()
			var vin: float = -v.dot(n)
			if vin > 0.0:
				v = (v + n * vin * 2.0) * 0.72
				fl["wall_t"] = 0.15
				if m != null:
					m.kick(n, 3.0)   # 躺着撞墙甩太大，上半身会被甩得坐起来（侧面逐帧看到），收小
				u["jqv"] = float(u.get("jqv", 0.0)) - 3.5
				if vin > 3.5 and not bool(fl.get("walled", false)):
					fl["walled"] = true
					_side_hurt(u, _maxhp(u) * float(K["WALL_DMG"]), n, fl)
				a._sfx_k("impactSoft_medium", -8.0)
				a._fx_parts("smoke", fixed + Vector3(0.0, 0.7, 0.0) - n * 0.4, 4, 2.0, 0.8, 0.35, 0.5, 180.0, 0.2)
		pos = fixed
		fl["v"] = v
		if float(fl["spin"]) != 0.0 and int(fl["bn"]) == 0:
			fl["pitch"] = float(fl["pitch"]) + float(fl["spin"]) * dt
		else:
			fl["pitch"] = lerp_angle(float(fl["pitch"]), lie_p, 1.0 - exp(-dt * 10.0))
		if m != null:
			m.limp = minf(1.0, m.limp + dt * 4.0)
		_bowl(u, fl, pos)
		if float(fl["y"]) <= 0.0 and float(fl["vy"]) < 0.0:
			fl["y"] = 0.0
			fl["bn"] = int(fl["bn"]) + 1
			fl["vy"] = -float(fl["vy"]) * float(K["BOUNCE"])
			fl["v"] = (fl["v"] as Vector3) * 0.55
			u["jqv"] = float(u.get("jqv", 0.0)) - 4.5
			if m != null:
				m.wobble(6.0)
			a._sfx_k("impactSoft_heavy", -10.0 - 3.0 * float(fl["bn"]))
			a._fx_parts("smoke", pos + Vector3(0.0, 0.2, 0.0), 3, 1.6, 0.7, 0.35, 0.5, 180.0, 0.3)
			if float(fl["vy"]) < 1.6 or int(fl["bn"]) >= 3:
				fl["ph"] = "lie"
				fl["vy"] = 0.0
				fl["t"] = 0.0
	elif ph == "lie":
		var v2: Vector3 = (fl["v"] as Vector3).lerp(Vector3.ZERO, 1.0 - exp(-dt * 5.0))
		fl["v"] = v2
		pos = a._push_out(pos + v2 * dt, _lie_r(u, fl))
		fl["pitch"] = lerp_angle(float(fl["pitch"]), lie_p, 1.0 - exp(-dt * 10.0))
		if m != null:
			m.limp = minf(1.0, m.limp + dt * 4.0)
		if is_same(u, a.chef) and float(a.atk_buf) > 0.0:
			a.atk_buf = 0.0
			fl["lie"] = float(fl["lie"]) - float(K["MASH"])
			if m != null:
				m.wobble(3.0)
			u["jqv"] = float(u.get("jqv", 0.0)) + 2.0
		if float(u.get("down", 0.0)) <= 0.0 and not bool(u.get("dead", false)) and float(fl["t"]) >= float(fl["lie"]):
			fl["ph"] = "up"
			fl["t"] = 0.0
			fl["p0"] = float(fl["pitch"])
			var an: AnimationPlayer = u.get("anim")
			if an != null and an.has_animation("idle"):
				an.speed_scale = 1.0
				an.play("idle", 0.15)
	elif ph == "up":
		var k: float = clampf(float(fl["t"]) / float(K["UP"]), 0.0, 1.0)
		fl["pitch"] = lerpf(float(fl["p0"]), 0.0, _back_out(k))
		fl["y"] = sin(k * PI) * 0.35
		if m != null:
			m.limp = maxf(0.0, 1.0 - k * 2.0)
		if k >= 1.0:
			u.erase("fl")
			u["jguard"] = float(K["GUARD"])
			u["jqv"] = float(u.get("jqv", 0.0)) + 3.2   # 弹起来时拉长一下
			if m != null:
				m.limp = 0.0
				m.wobble(4.0)
			fl["y"] = 0.0
			fl["pitch"] = 0.0
	u["pos"] = pos
	var yaw: float = float(fl["yaw"])
	u["yaw"] = yaw
	u["yaw_show"] = yaw
	var quad: bool = bool(fl.get("quad", false))
	var lift: float = float(u.get("jh", 1.6)) * 0.17 * absf(sin(float(fl["pitch"])))   # 躺下时身体厚度的一半，别陷进地里
	if quad:
		lift = float(u.get("jh", 0.8)) * 0.5 * (1.0 - cos(float(fl["pitch"])))   # 翻过来时整个身子在脚上面
	# 躺下时转轴在脚底，头会伸到身后一个身长远：把转轴往脚那边挪半个身长，让身体中心落在原位置
	var off: Vector3 = Vector3.ZERO if quad else _body_off(u, fl)
	node.position = Vector3(pos.x + off.x, float(fl["y"]) + lift, pos.z + off.z)
	var sc: Vector3 = body_scale(u, dt) * (a._fat_size(u, dt) if not is_rat(u) else Vector3.ONE) * (a.brew.size_k(u) if a.brew != null and not is_rat(u) else 1.0)
	turn.rotation = Vector3(0.0, yaw, float(fl["pitch"])) if quad else Vector3(float(fl["pitch"]), yaw, 0.0)
	turn.scale = sc
	turn.position = Vector3.ZERO
	return true


func _lie_r(u: Dictionary, fl: Dictionary) -> float:
	# 撞墙判定半径：站着 0.55 米；躺平时身体中心离墙至少半个身长
	if bool(fl.get("quad", false)):
		return 0.55
	return maxf(0.55, float(u.get("jh", 1.6)) * 0.48 * absf(sin(float(fl["pitch"]))))


func _body_off(u: Dictionary, fl: Dictionary) -> Vector3:
	# 躺倒时从脚底指向身体中心的反方向（世界空间水平），长度半个身高 × 躺平程度
	var yaw: float = float(fl["yaw"])
	var back: Vector3 = Vector3(sin(yaw), 0.0, cos(yaw))   # 角色面朝的方向；往后仰时头在相反方向
	return back * float(u.get("jh", 1.6)) * 0.45 * absf(sin(float(fl["pitch"])))


func _back_out(x: float) -> float:
	var c1: float = 1.70158
	var c3: float = c1 + 1.0
	return 1.0 + c3 * pow(x - 1.0, 3.0) + c1 * pow(x - 1.0, 2.0)


func _side_hurt(u: Dictionary, dmg: float, push: Vector3, fl: Dictionary) -> void:
	# 撞墙 / 撞人带来的伤害，记在把它打瘫的人头上
	var keep: Dictionary = a.atk_src
	a.atk_src = fl["src"] if fl["src"] is Dictionary else {}
	if is_same(u, a.chef):
		a._chef_hurt(dmg)
	elif is_rat(u):
		if not bool(u.get("dead", false)):
			a._hurt(u, dmg, push * 2.0, bool(fl["by_chef"]), true)
	elif float(u.get("down", 0.0)) <= 0.0:
		a._bot_hurt(u, dmg, push * 2.0, bool(fl["by_chef"]))
	a.atk_src = keep


func _bowl(u: Dictionary, fl: Dictionary, pos: Vector3) -> void:
	var v: Vector3 = fl["v"]
	if v.length() < 2.6:
		return
	var team: int = _team(u)
	if crowd_on and not (fl["bowled"] as Array).is_empty():
		return   # 混战不乱：一次弹飞最多撞倒一个，不连环撞
	var others: Array = []
	for o in _all():
		if not is_same(o, u) and _team(o) == team:
			others.append(o)
	for o in others:
		if (fl["bowled"] as Array).has(o) or o.has("fl") or float(o.get("down", 0.0)) > 0.0 or bool(o.get("dead", false)):
			continue
		var d: Vector3 = (o["pos"] as Vector3) - pos
		d.y = 0.0
		if d.length() < 1.3:
			(fl["bowled"] as Array).append(o)
			var dir: Vector3 = d.normalized() if d.length() > 0.01 else v.normalized()
			o["push"] = (o.get("push", Vector3.ZERO) as Vector3) + dir * 5.0
			_side_hurt(o, _maxhp(o) * float(K["BOWL_DMG"]), dir, fl)
			fl["v"] = v * 0.6
			a._sfx_k("impactSoft_heavy", -6.0)
			if crowd_on:
				break
