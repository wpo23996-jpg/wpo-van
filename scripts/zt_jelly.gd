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
	# 第三轮（用户 2026-12-12 选的三个新玩法）
	# ③ 血量写在身上：血越少越软（晃得越大）、越发白发透；混战时别人头顶只留一根细条
	"LOW_AMP": 0.8,       # 空血时挨打晃动幅度最多再加多少倍
	"LOW_HP": 0.35,       # 低于这个血量，站着也会自己发抖
	# ① 冷热：地图上刷辣椒和冰沙，捡到后 ELEM_T 秒内打人带热 / 带冷
	"ELEM_T": 9.0,
	"PICK_RE": 10.0,      # 被捡走后几秒在别处再刷
	"HEAT_MAX": 3,        # 热最多叠几层；每层移动慢 HEAT_SPD；2 层以上少挨一下就被打瘫
	"HEAT_T": 4.0,        # 热多久散掉
	"HEAT_SPD": 0.12,
	"PUDDLE_R": 1.4,      # 带着 2 层以上热被打瘫，原地化成一滩黏地：半径、持续、踩上去的速度
	"PUDDLE_T": 5.0,
	"PUDDLE_SPD": 0.55,
	"COLD_N": 2,          # 冷叠到几层冻住（冻住：不能动不能打，不会被打瘫）
	"COLD_T": 4.5,
	"ICE_T": 2.2,         # 冻多久
	"SHATTER": 0.15,      # 冻住时挨一下不带冷的打 → 碎冰：额外掉最大血量的这么多，并直接被打瘫
	# ② 弹床：踩到躺着的人（队友或对手）弹起来，空中能越过岛台，落地砸一下周围的对手
	"HOP_VY": 9.0,
	"HOP_G": 21.0,
	"HOP_SPD": 1.2,       # 弹起来时水平移动快一点
	"HOP_R": 0.95,        # 离躺着的人多近算踩上
	"HOP_CD": 0.6,
	"HOP_BOT_CD": 3.0,    # 人机踩完多久才会再踩（免得一群人机在尸体上蹦个不停）
	"POUND_R": 2.0,       # 落地砸地范围和伤害（最大血量比例）
	"POUND_DMG": 0.05,
	"STEP_DMG": 0.04,     # 踩对手的身体：对手掉的血
	"WAKE": 0.35,         # 踩队友的身体：队友早起来多久
	# 果冻大乱炖（下锅升级，用户 2026-12-12 选为主推）
	"STEW_LIE": 2.4,
	"MELT_ON": false,     # 倒下化成一滩果冻（ebbae29）：用户 2026-12-12 说不是要这个，要整个人消失变成一块布丁 → 关掉
	"STEW_FLOP_LIFT": false,   # 下锅模式被打瘫（没空血）也能扛：用户要"被击败才变布丁"，关掉
	"PUD_H": 0.9,         # 布丁高度（米）
	"PUD_TAPS": 18,       # 足球：变成布丁后点多少下屏幕复活
	"PUD_AUTO": 9.0,      # 足球：一下不点也会在这么多秒后复活（新手不知道要点）
	"PUD_BOT_RATE": 4.0,  # 足球：人机变布丁后每秒挣几下
	"MELT_W": 0.45,       # 化成一滩：往两边摊开多少
	"MELT_FLAT": 0.6,     # 化成一滩：压薄多少（0.6 = 只剩 40% 厚）
	"BLOB_D": 1.0,        # 罩在身上那滩果冻的直径（× 身高；身体方向再 ×1.35）
	"BLOB_H": 0.42,       # 那滩果冻的高度（× 身高）      # 被打瘫（没空血）躺多久：这段时间里对手站旁边按住攻击 0.5 秒就能扛走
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
	if mix_on:
		amp *= 1.0 + float(K["LOW_AMP"]) * (1.0 - hp_frac(u))   # 血量写在身上：越没血越软
	if m != null:
		m.kick(pd, (4.0 + 14.0 * frac) * amp)
	u["jqv"] = float(u.get("jqv", 0.0)) - (2.6 + 9.0 * frac) * amp   # 整个人压扁一下
	if mix_on:
		a._sfx_k("jellySquish", -9.0 if mine else -17.0)   # 果冻"啵唧"声（freesound CC0）
	var now: float = float(a.clock)
	if ko and is_rat(u) and not dead.has(u):
		dead.append(u)
	if ko and u.has("ice"):
		u.erase("ice")
		if m != null:
			m.influence = 1.0
	var el: String = _elem_of(by_chef) if mix_on else ""
	if u.has("ice"):
		if el != "cold":
			_shatter(u, pd, by_chef)   # 冻住时挨一下不带冷的打：碎冰
		return
	if el != "":
		_apply_elem(u, el, ko)
		if u.has("ice"):
			return   # 这一下把人冻住了：冻住时不会被打瘫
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
	var need: int = need_stacks(u)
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


func need_stacks(u: Dictionary) -> int:
	var n: int = int(K["RAT_STACKS"] if is_rat(u) else K["STACKS"])
	if heat(u) >= 2:
		n -= 1   # 热了身体变软：少挨一下就瘫
	return n


func flop(u: Dictionary, pd: Vector3, heavy: bool, by_chef: bool) -> void:
	u["jst"] = 0
	if mix_on and heat(u) >= 2 and not is_rat(u):
		_puddle(u["pos"])   # 带着热被打瘫：化成一滩黏地
	var yaw: float = atan2(-pd.x, -pd.z)   # 脸朝打来的方向，往后仰着飞出去
	if is_rat(u):
		yaw = float(u.get("yaw", yaw))   # 老鼠四脚着地：不转身，侧翻成肚皮朝天
	u["fl"] = {"ph": "fly", "t": 0.0, "v": pd * float(K["V_HEAVY"] if heavy else K["V"]), "vy": float(K["VY_HEAVY"] if heavy else K["VY"]),
		"y": 0.0, "bn": 0, "jug": 0, "yaw": yaw, "pitch": 0.0, "spin": -11.0 if heavy else 0.0, "lie": float(K["LIE"]),
		"by_chef": by_chef, "src": a.atk_src, "bowled": [], "wall_t": 0.0, "quad": is_rat(u)}
	if a.stew != null and bool(K["STEW_FLOP_LIFT"]):
		u["fl"]["lie"] = float(K["STEW_LIE"])   # 果冻大乱炖：打瘫后躺久一点，对手来得及扛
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
	if mix_on:
		a._sfx_k("jellyBoing", -10.0 if by_chef or is_same(u, a.chef) else -16.0)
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
	u.erase("ice")
	u.erase("hop")
	u["heat"] = 0
	u["cold"] = 0
	u["jst"] = 0
	u["jq"] = 0.0
	u["jqv"] = 0.0
	u["jmelt"] = 0.0
	var m = _mod(u)
	if m != null:
		m.limp = 0.0
		m.influence = 1.0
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
	if a.stew != null and not (u.get("carried_by", {}) as Dictionary).is_empty() and not (u.get("shell") is Node3D):
		if mix_on:
			_skin_tick(u, dt)
		return _carried_frame(u, dt)   # 果冻大乱炖：被扛在头顶上
	if mix_on:
		_skin_tick(u, dt)
		if u.has("ice"):
			return _ice_frame(u, dt)
		if not u.has("fl"):
			_low_quiver(u, dt)
	if not u.has("fl"):
		if float(u.get("jmelt", 0.0)) > 0.0 or u.has("jblob"):
			u["jmelt"] = 0.0
			_blob(u, Vector3.ZERO)   # 起身 / 重置后把那滩果冻收起来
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
				jiggle(block_at(fixed - n * 1.0), 2.0 + vin * 0.5, -n)   # 撞到的岛台 / 木箱也 Q 弹一下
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
		if float(u.get("down", 0.0)) <= 0.0 and not bool(u.get("dead", false)) and float(fl["t"]) >= float(fl["lie"]) and not (a.stew != null and float(u.get("dump", 0.0)) > 0.0):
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
	var mz: Vector3 = _melt_scale(u, fl, dt)   # 果冻大乱炖：躺下化成一滩晃动的果冻
	var lift: float = float(u.get("jh", 1.6)) * 0.17 * absf(sin(float(fl["pitch"]))) * mz.z   # 躺下时身体厚度的一半，别陷进地里
	if quad:
		lift = float(u.get("jh", 0.8)) * 0.5 * (1.0 - cos(float(fl["pitch"])))   # 翻过来时整个身子在脚上面
	# 躺下时转轴在脚底，头会伸到身后一个身长远：把转轴往脚那边挪半个身长，让身体中心落在原位置
	var off: Vector3 = Vector3.ZERO if quad else _body_off(u, fl)
	node.position = Vector3(pos.x + off.x, float(fl["y"]) + lift, pos.z + off.z)
	var sc: Vector3 = body_scale(u, dt) * (a._fat_size(u, dt) if not is_rat(u) else Vector3.ONE) * (a.brew.size_k(u) if a.brew != null and not is_rat(u) else 1.0)
	turn.rotation = Vector3(0.0, yaw, float(fl["pitch"])) if quad else Vector3(float(fl["pitch"]), yaw, 0.0)
	turn.scale = sc * mz
	_blob(u, Vector3(pos.x, float(fl["y"]), pos.z))
	turn.position = Vector3.ZERO
	return true


func _melt_scale(u: Dictionary, fl: Dictionary, dt: float) -> Vector3:
	# 果冻大乱炖（用户 2026-12-12）：自己或对手被打倒后化成一滩摇摇晃晃的果冻，起身时再弹回人形。
	# 不换模型：躺平的身体（模型本地 Z 是胸口朝向，躺下后朝天）压薄、往两边摊开，再一直慢慢晃；果冻皮加一层透粉光泽
	var want: float = 0.0
	if a.stew != null and mix_on and bool(K["MELT_ON"]) and not bool(fl.get("quad", false)):
		var ph: String = fl["ph"]
		if ph == "lie" or (ph == "fly" and int(fl["bn"]) >= 1) or not (u.get("carried_by", {}) as Dictionary).is_empty():
			want = 1.0
	var mk: float = float(u.get("jmelt", 0.0))
	mk = lerpf(mk, want, 1.0 - exp(-dt * (5.0 if want > mk else 9.0)))
	if mk < 0.002 and want == 0.0:
		mk = 0.0
	u["jmelt"] = mk
	if mk <= 0.0:
		return Vector3.ONE
	var t: float = float(a.clock) + float(u.get("slot", 0)) * 0.7
	var w: float = (sin(t * 6.3) * 0.07 + sin(t * 10.1 + 1.3) * 0.035) * mk   # 一直慢慢晃，两个频率叠起来不像机器
	u["jml"] = float(u.get("jml", 0.0)) - dt
	if float(u["jml"]) <= 0.0 and want > 0.0:
		u["jml"] = 0.7
		var m = _mod(u)
		if m != null:
			m.wobble(1.6)   # 骨骼也跟着晃
	u["jmw"] = w
	return Vector3(1.0 + float(K["MELT_W"]) * mk + w, 1.0 - 0.12 * mk - w * 0.5, 1.0 - float(K["MELT_FLAT"]) * mk - w * 1.2)


func _blob(u: Dictionary, center: Vector3) -> void:
	# 身体外面罩一滩半透明果冻（扁扁的、跟着晃），一眼看出"化成果冻了"；光压扁身体看着只是个躺平的人（逐帧看到）
	var mk: float = melt(u)
	var b: MeshInstance3D = u.get("jblob")
	if mk < 0.04:
		if b != null and is_instance_valid(b):
			b.visible = false
		return
	if b == null or not is_instance_valid(b):
		b = MeshInstance3D.new()
		var sp := SphereMesh.new()
		sp.radius = 0.5
		sp.height = 1.0
		sp.radial_segments = 24
		sp.rings = 12
		b.mesh = sp
		var sm := ShaderMaterial.new()
		sm.shader = BLOB
		b.material_override = sm
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		b.top_level = true
		(u["node"] as Node3D).add_child(b)
		u["jblob"] = b
	b.visible = true
	var jh: float = float(u.get("jh", 1.6))
	var w: float = float(u.get("jmw", 0.0))
	var d: float = jh * float(K["BLOB_D"]) * (0.55 + 0.45 * mk)
	b.global_position = center
	b.global_rotation = Vector3(0.0, float(u.get("yaw_show", 0.0)), 0.0)
	b.scale = Vector3(d * (1.0 + w), jh * float(K["BLOB_H"]) * mk * (1.0 - w * 1.5), d * 1.35 * (1.0 - w * 0.6))
	(b.material_override as ShaderMaterial).set_shader_parameter("amount", mk)


func melt(u: Dictionary) -> float:
	return float(u.get("jmelt", 0.0))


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


# ================= 第三轮：血量写在身上 / 冷热 / 弹床（用户 2026-12-12 选的三个新玩法） =================
# --nomix 关掉这一轮的三样（录对比用）

const SKIN = preload("res://assets/shaders/zt_jelly_skin.gdshader")
const BLOB = preload("res://assets/shaders/zt_jelly_blob.gdshader")
const PICK_FILES: Dictionary = {"hot": "chili_a.glb", "cold": "cc/w/Gem_Small.glb"}   # 冰沙暂时借宝石模型罩一层冰（缺正式的冰块道具模型，已列给用户）

var mix_on: bool = not OS.get_cmdline_user_args().has("--nomix")
var picks: Array = []        # {"el", "node", "ring", "pos", "re"(>0 = 等着重刷)}
var puddles: Array = []      # {"pos", "t", "node"}
var mix_t: float = 0.0


func hp_frac(u: Dictionary) -> float:
	return clampf(float(u.get("hp", 1.0)) / maxf(1.0, _maxhp(u)), 0.0, 1.0)


func heat(u: Dictionary) -> int:
	if float(a.clock) > float(u.get("heat_t", -99.0)):
		return 0
	return int(u.get("heat", 0))


func cold(u: Dictionary) -> int:
	if float(a.clock) > float(u.get("cold_t", -99.0)):
		return 0
	return int(u.get("cold", 0))


func frozen(u: Dictionary) -> bool:
	return u.has("ice")


func elem(u: Dictionary) -> String:
	# 这个人手上带着什么：辣椒（hot）/ 冰沙（cold）/ 没有
	if float(a.clock) > float(u.get("el_t", -99.0)):
		return ""
	return String(u.get("el", ""))


func _elem_of(by_chef: bool) -> String:
	var att = a.chef if by_chef else a.atk_src
	if not (att is Dictionary) or (att as Dictionary).is_empty():
		return ""
	return elem(att)


func _apply_elem(u: Dictionary, el: String, ko: bool) -> void:
	var now: float = float(a.clock)
	var at: Vector3 = (u["pos"] as Vector3) + Vector3(0.0, 1.1, 0.0)
	if el == "hot":
		if cold(u) > 0:
			u["cold"] = 0   # 热把冷化掉
		u["heat"] = mini(int(K["HEAT_MAX"]), heat(u) + 1)
		u["heat_t"] = now + float(K["HEAT_T"])
		a._kglow("flare_01", at, 1.8, Color(1.0, 0.45, 0.1, 0.9), 0.22, false, 1.6)
	elif el == "cold":
		if heat(u) > 0:
			u["heat"] = 0   # 冷把热压下去
			return
		u["cold"] = cold(u) + 1
		u["cold_t"] = now + float(K["COLD_T"])
		a._kglow("star_07", at, 1.6, Color(0.55, 0.85, 1.0, 0.9), 0.22, false, 1.5)
		if int(u["cold"]) >= int(K["COLD_N"]) and not ko and not u.has("fl"):
			_freeze(u)


func _freeze(u: Dictionary) -> void:
	u["cold"] = 0
	u["ice"] = float(K["ICE_T"])
	u["jst"] = 0
	u["push"] = Vector3.ZERO
	if is_same(u, a.chef):
		u["vel"] = Vector3.ZERO
		u["state"] = "idle"
	var m = _mod(u)
	if m != null:
		m.limp = 0.0
		m.influence = 0.0   # 冻住：骨头不晃，硬邦邦
	var an: AnimationPlayer = u.get("anim")
	if an != null:
		an.speed_scale = 0.0   # 冻住：动作停在这一帧
	a._sfx_k("iceCrack", -6.0)
	a._kglow("star_06", (u["pos"] as Vector3) + Vector3(0.0, 1.0, 0.0), 3.0, Color(0.7, 0.92, 1.0, 0.95), 0.3, false, 1.7)
	a._fx_parts("spark", (u["pos"] as Vector3) + Vector3(0.0, 1.0, 0.0), 8, 4.0, 0.7, 0.25, 0.0, 180.0, 0.0)
	if a.demo:
		print("ZTMIX freeze who=", _who(u), " t=", snappedf(float(a.clock), 0.1))


func _ice_frame(u: Dictionary, dt: float) -> bool:
	u["ice"] = float(u["ice"]) - dt
	var node: Node3D = u["node"]
	node.position = Vector3((u["pos"] as Vector3).x, 0.0, (u["pos"] as Vector3).z)
	if float(u["ice"]) <= 0.0:
		_thaw(u)
		return false
	# 冻着时身体硬邦邦：不晃、不压扁，只有快化的最后 0.4 秒抖一抖
	var turn: Node3D = u["turn"]
	var shake: float = 0.0 if float(u["ice"]) > 0.4 else sin(float(a.clock) * 60.0) * 0.04
	turn.rotation = Vector3(0.0, float(u.get("yaw", 0.0)), shake) if not is_rat(u) else Vector3(0.0, float(u.get("yaw", 0.0)), shake)
	u["jq"] = 0.0
	u["jqv"] = 0.0
	return true


func _thaw(u: Dictionary) -> void:
	u.erase("ice")
	var an: AnimationPlayer = u.get("anim")
	if an != null:
		an.speed_scale = 1.0
	var m = _mod(u)
	if m != null:
		m.influence = 1.0
		m.wobble(6.0)
	u["jqv"] = float(u.get("jqv", 0.0)) + 3.0
	u["jguard"] = 1.0


func _shatter(u: Dictionary, pd: Vector3, by_chef: bool) -> void:
	# 冰 + 打 = 碎：冻住的人挨一下不带冷的打，冰壳碎掉，额外掉血并被直接打瘫（队伍配合：一个冻，一个打）
	u.erase("ice")
	var an: AnimationPlayer = u.get("anim")
	if an != null:
		an.speed_scale = 1.0
	var sm = _mod(u)
	if sm != null:
		sm.influence = 1.0
	var at: Vector3 = (u["pos"] as Vector3) + Vector3(0.0, 1.0, 0.0)
	a._kglow("star_07", at, 4.2, Color(0.75, 0.95, 1.0, 1.0), 0.35, false, 1.8)
	a._fx_parts("spark", at, 16, 9.0, 1.0, 0.3, 0.0, 180.0, 0.0)
	a._sfx_k("iceShatter", -3.0)
	a._sfx_k("impactPunch_heavy", -8.0)
	if is_same(u, a.chef) or by_chef:
		a.shake = maxf(float(a.shake), 0.3)
	if a.demo:
		print("ZTMIX shatter who=", _who(u), " by_chef=", by_chef, " t=", snappedf(float(a.clock), 0.1))
	_side_hurt(u, _maxhp(u) * float(K["SHATTER"]), pd, {"src": a.atk_src, "by_chef": by_chef})
	if not u.has("fl") and float(u.get("hp", 1.0)) > 0.0 and not bool(u.get("dead", false)):
		flop(u, pd, true, by_chef)


func spd_k(u: Dictionary) -> float:
	# 移动速度倍数：冻住 0；热每层慢一点；踩在黏地上更慢
	if not mix_on:
		return 1.0
	if u.has("ice"):
		return 0.0
	var k: float = 1.0 - float(K["HEAT_SPD"]) * float(heat(u))
	for pu in puddles:
		if (pu["pos"] as Vector3).distance_to(u["pos"]) < float(K["PUDDLE_R"]):
			k *= float(K["PUDDLE_SPD"])
			break
	return k


func can_act(u: Dictionary) -> bool:
	return not u.has("ice")


func _puddle(at: Vector3) -> void:
	var mi: MeshInstance3D = a._kglow("smoke_07", Vector3(at.x, 0.05, at.z), float(K["PUDDLE_R"]) * 2.3, Color(1.0, 0.50, 0.15, 0.85), 0.0, true)
	puddles.append({"pos": Vector3(at.x, 0.0, at.z), "t": float(K["PUDDLE_T"]), "node": mi})
	if a.demo:
		print("ZTMIX puddle t=", snappedf(float(a.clock), 0.1))


# ---------- 果冻皮（血量写在身上 + 冷热的颜色）

func _skin(u: Dictionary) -> ShaderMaterial:
	if u.has("jskin"):
		return u["jskin"]
	var sm := ShaderMaterial.new()
	sm.shader = SKIN
	u["jskin"] = sm
	var inst = u.get("inst")
	if inst != null and is_instance_valid(inst):
		for mn in (inst as Node).find_children("*", "MeshInstance3D", true, false):
			var mi: MeshInstance3D = mn
			mi.material_overlay = sm
			mi.set_meta("jskin", sm)   # 挨打闪白之后 _unflash 按这个还原，不是清空
	return sm


func _skin_tick(u: Dictionary, dt: float) -> void:
	var sm: ShaderMaterial = _skin(u)
	var k: float = 1.0 - exp(-dt * 8.0)
	var hp_s: float = lerpf(float(u.get("sk_hp", 1.0)), hp_frac(u), k)
	var he_s: float = lerpf(float(u.get("sk_he", 0.0)), float(heat(u)) / float(K["HEAT_MAX"]), k)
	var co_s: float = lerpf(float(u.get("sk_co", 0.0)), float(cold(u)) / float(K["COLD_N"]), k)
	var fr_s: float = lerpf(float(u.get("sk_fr", 0.0)), 1.0 if u.has("ice") else 0.0, 1.0 - exp(-dt * 16.0))
	var me_s: float = melt(u)
	if absf(me_s - float(u.get("sk_me", -1.0))) > 0.002:
		sm.set_shader_parameter("melt", me_s)
	u["sk_me"] = me_s
	if absf(hp_s - float(u.get("sk_hp", -1.0))) > 0.002:
		sm.set_shader_parameter("hp", hp_s)
	if absf(he_s - float(u.get("sk_he", -1.0))) > 0.002:
		sm.set_shader_parameter("heat", he_s)
	if absf(co_s - float(u.get("sk_co", -1.0))) > 0.002:
		sm.set_shader_parameter("cold", co_s)
	if absf(fr_s - float(u.get("sk_fr", -1.0))) > 0.002:
		sm.set_shader_parameter("frozen", fr_s)
	u["sk_hp"] = hp_s
	u["sk_he"] = he_s
	u["sk_co"] = co_s
	u["sk_fr"] = fr_s


func _low_quiver(u: Dictionary, dt: float) -> void:
	# 快没血时站着也一直发抖（越少抖得越密），一眼看出谁快倒了
	var f: float = hp_frac(u)
	if f >= float(K["LOW_HP"]) or f <= 0.0:
		return
	u["jlq"] = float(u.get("jlq", 0.0)) - dt
	if float(u["jlq"]) > 0.0:
		return
	var low: float = 1.0 - f / float(K["LOW_HP"])
	u["jlq"] = lerpf(0.55, 0.28, low)
	var m = _mod(u)
	if m != null:
		m.wobble(1.0 + 1.6 * low)
	u["jqv"] = float(u.get("jqv", 0.0)) - (0.6 + 1.2 * low)


func slim_bar(u: Dictionary) -> bool:
	# 混战时别人头顶只画一根细血条（名字、等级、数字都不画），血量主要看身上
	return mix_on and crowd_on and not is_same(u, a.chef) and _crowd(u["pos"]) >= int(K["CROWD_N"])


# ---------- 每帧一次：道具刷新和拾取、黏地、弹床

func tick(dt: float) -> void:
	_jig_tick(dt)
	_puds_tick(dt)
	if not mix_on:
		return
	mix_t += dt
	_picks_tick(dt)
	for pu in puddles.duplicate():
		pu["t"] = float(pu["t"]) - dt
		var mi = pu["node"]
		if float(pu["t"]) <= 0.0:
			if mi != null and is_instance_valid(mi):
				mi.queue_free()
			puddles.erase(pu)
		elif float(pu["t"]) < 0.8 and mi != null and is_instance_valid(mi):
			((mi as MeshInstance3D).material_override as StandardMaterial3D).albedo_color.a = 0.85 * float(pu["t"]) / 0.8
	_hops(dt)
	for u in _walkers():
		_el_ring(u)


func _walkers() -> Array:
	var out: Array = []
	if not a.chef.is_empty():
		out.append(a.chef)
	out.append_array(a.bots)
	return out


func _el_ring(u: Dictionary) -> void:
	# 手上带着辣椒 / 冰沙的人脚下有一圈对应颜色的光（打出去的每一下都带热 / 带冷）
	var el: String = elem(u)
	var ring = u.get("el_ring")
	if el == "" or float(u.get("down", 0.0)) > 0.0:
		if ring != null and is_instance_valid(ring):
			ring.queue_free()
		u.erase("el_ring")
		return
	if ring == null or not is_instance_valid(ring) or String(u.get("el_ring_k", "")) != el:
		if ring != null and is_instance_valid(ring):
			ring.queue_free()
		ring = a._kglow("circle_02", u["pos"], 2.2, Color(1.0, 0.42, 0.10, 0.9) if el == "hot" else Color(0.50, 0.85, 1.0, 0.9), 0.0, true)
		u["el_ring"] = ring
		u["el_ring_k"] = el
	if ring != null:
		var left: float = float(u.get("el_t", 0.0)) - float(a.clock)
		(ring as Node3D).visible = left > 2.0 or fmod(left, 0.3) > 0.12   # 快没了闪一闪
		(ring as Node3D).position = (u["pos"] as Vector3) + Vector3(0.0, 0.06 + hop_y(u), 0.0)
		(ring as Node3D).rotation.y = float(a.clock) * 2.0


func _free_spot() -> Vector3:
	var cols: int = int(a.COLS)
	var rows: int = int(a.ROWS)
	for _try in 40:
		var c := Vector2i(randi_range(int(cols * 0.25), int(cols * 0.75) - 1), randi_range(1, rows - 2))
		if a.solid.has(c):
			continue
		var p: Vector3 = a._cell_pos(c)
		var ok: bool = true
		for pk in picks:
			if (pk["pos"] as Vector3).distance_to(p) < 4.0:
				ok = false
		if ok:
			return p
	return a._cell_pos(Vector2i(cols / 2, rows / 2))


func _picks_tick(dt: float) -> void:
	if picks.is_empty():
		for el in ["hot", "cold"]:
			picks.append({"el": el, "node": null, "ring": null, "pos": Vector3.ZERO, "re": 1.5 if el == "hot" else 2.5})
	for pk in picks:
		if float(pk["re"]) > 0.0:
			pk["re"] = float(pk["re"]) - dt
			if float(pk["re"]) <= 0.0:
				_spawn_pick(pk)
			continue
		var node: Node3D = pk["node"]
		if node == null or not is_instance_valid(node):
			pk["re"] = 1.0
			continue
		node.position = (pk["pos"] as Vector3) + Vector3(0.0, 0.55 + sin(mix_t * 3.0) * 0.15, 0.0)
		node.rotation.y = mix_t * 1.6
		for u in _walkers():
			if float(u.get("down", 0.0)) > 0.0 or u.has("fl") or u.has("ice"):
				continue
			if (u["pos"] as Vector3).distance_to(pk["pos"]) < 1.15:
				_take(pk, u)
				break


func _spawn_pick(pk: Dictionary) -> void:
	pk["pos"] = _free_spot()
	var holder := Node3D.new()
	a.add_child(holder)
	var ps: PackedScene = a._scene(String(PICK_FILES[pk["el"]]))
	if ps != null:
		var inst: Node3D = ps.instantiate()
		holder.add_child(inst)
		a._fit(inst, 0.85 if pk["el"] == "hot" else 0.7)
		if pk["el"] == "cold":
			var ice := ShaderMaterial.new()
			ice.shader = SKIN
			ice.set_shader_parameter("frozen", 1.0)
			for mn in inst.find_children("*", "MeshInstance3D", true, false):
				(mn as MeshInstance3D).material_overlay = ice
	pk["node"] = holder
	var ring: MeshInstance3D = a._kglow("circle_02", (pk["pos"] as Vector3) + Vector3(0.0, 0.05, 0.0), 1.8, Color(1.0, 0.45, 0.12, 0.8) if pk["el"] == "hot" else Color(0.5, 0.85, 1.0, 0.8), 0.0, true)
	pk["ring"] = ring
	holder.scale = Vector3.ONE * 0.2
	var tw := holder.create_tween()
	tw.tween_property(holder, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _take(pk: Dictionary, u: Dictionary) -> void:
	u["el"] = pk["el"]
	u["el_t"] = float(a.clock) + float(K["ELEM_T"])
	var at: Vector3 = pk["pos"]
	if pk["node"] != null and is_instance_valid(pk["node"]):
		(pk["node"] as Node).queue_free()
	if pk["ring"] != null and is_instance_valid(pk["ring"]):
		(pk["ring"] as Node).queue_free()
	pk["node"] = null
	pk["ring"] = null
	pk["re"] = float(K["PICK_RE"])
	a._pop(at + Vector3(0.0, 1.8, 0.0), "辣椒！" if pk["el"] == "hot" else "冰沙！", Color(1.0, 0.55, 0.2) if pk["el"] == "hot" else Color(0.6, 0.9, 1.0), false)
	a._sfx_k("powerUp2", -8.0 if is_same(u, a.chef) else -14.0)
	if a.demo:
		print("ZTMIX pick ", pk["el"], " who=", _who(u), " t=", snappedf(float(a.clock), 0.1))


func bot_pick(b: Dictionary) -> Vector3:
	# 人机：手上没东西、附近 7 米有辣椒或冰沙就顺路去捡
	if not mix_on:
		return Vector3.INF
	# 先看 8 米内有没有被冻住的对手：冲过去打碎（冰 + 打 = 碎，队友配合）；自己带着冰沙的不去（自己打不碎）
	if elem(b) != "cold":
		for o in _all():
			if o.has("ice") and _team(o) != _team(b) and (o["pos"] as Vector3).distance_to(b["pos"]) < 8.0:
				return o["pos"]
	if elem(b) != "":
		return Vector3.INF
	var best: Vector3 = Vector3.INF
	var bd: float = 7.0
	for pk in picks:
		if float(pk["re"]) > 0.0:
			continue
		var d: float = (pk["pos"] as Vector3).distance_to(b["pos"])
		if d < bd:
			bd = d
			best = pk["pos"]
	return best


# ---------- 弹床

func hop_y(u: Dictionary) -> float:
	if not u.has("hop"):
		return 0.0
	return float((u["hop"] as Dictionary)["y"])


func hop_high(u: Dictionary) -> bool:
	# 弹得够高时能越过岛台（只拦外墙）
	return hop_y(u) > 0.7


func hop_spd(u: Dictionary) -> float:
	return float(K["HOP_SPD"]) if u.has("hop") else 1.0


func room_clamp(p: Vector3, r: float) -> Vector3:
	p.x = clampf(p.x, -float(a.COLS) * 0.5 * a.CELL + r, float(a.COLS) * 0.5 * a.CELL - r)
	p.z = clampf(p.z, -float(a.ROWS) * 0.5 * a.CELL + r, float(a.ROWS) * 0.5 * a.CELL - r)
	return p


func _hops(dt: float) -> void:
	var bodies: Array = []
	for o in _all():
		if o.has("fl") and String((o["fl"] as Dictionary)["ph"]) == "lie" and (o.get("carried_by", {}) as Dictionary).is_empty():
			bodies.append(o)
	for u in _walkers():
		u["hop_cd"] = maxf(0.0, float(u.get("hop_cd", 0.0)) - dt)
		if u.has("hop"):
			var h: Dictionary = u["hop"]
			h["vy"] = float(h["vy"]) - float(K["HOP_G"]) * dt
			h["y"] = float(h["y"]) + float(h["vy"]) * dt
			if float(h["y"]) <= 0.0 and float(h["vy"]) < 0.0:
				_land(u)
			continue
		if bodies.is_empty() or float(u.get("down", 0.0)) > 0.0 or u.has("fl") or u.has("ice") or float(u["hop_cd"]) > 0.0:
			continue
		for o in bodies:
			if is_same(o, u):
				continue
			if a.stew != null and _team(o) != _team(u):
				continue   # 果冻大乱炖：躺着的对手是要扛走的，踩上去不弹
			var d: Vector3 = (o["pos"] as Vector3) - (u["pos"] as Vector3)
			d.y = 0.0
			if d.length() < float(K["HOP_R"]):
				_launch(u, o)
				break


func _launch(u: Dictionary, body: Dictionary) -> void:
	if is_same(u, a.chef):
		demo_hop_t = 7.0
	u["hop"] = {"y": 0.01, "vy": float(K["HOP_VY"])}
	u["hop_cd"] = float(K["HOP_CD"]) if is_same(u, a.chef) else float(K["HOP_BOT_CD"])
	u["jqv"] = float(u.get("jqv", 0.0)) + 4.0   # 起跳拉长
	# 被踩的身体：压扁、晃
	body["jqv"] = float(body.get("jqv", 0.0)) - 7.0
	var bm = _mod(body)
	if bm != null:
		bm.wobble(7.0)
	var mine: bool = is_same(u, a.chef)
	if _team(body) == _team(u):
		var fl: Dictionary = body["fl"]
		fl["lie"] = float(fl["lie"]) - float(K["WAKE"])   # 踩队友：把他踩醒得早一点
	else:
		var keep: Dictionary = a.atk_src
		a.atk_src = {} if mine else u
		_side_hurt(body, _maxhp(body) * float(K["STEP_DMG"]), Vector3.ZERO, {"src": a.atk_src, "by_chef": mine})
		a.atk_src = keep
	a._sfx_k("jellyBoing", -5.0 if mine else -12.0)
	a._sfx_k("impactSoft_medium", -8.0 if mine else -14.0)
	a._fx_parts("smoke", (body["pos"] as Vector3) + Vector3(0.0, 0.3, 0.0), 4, 2.0, 0.7, 0.35, 0.5, 180.0, 0.2)
	if a.demo:
		print("ZTMIX hop who=", _who(u), " on=", _who(body), " ally=", _team(body) == _team(u), " t=", snappedf(float(a.clock), 0.1))


func _land(u: Dictionary) -> void:
	u.erase("hop")
	u["jqv"] = float(u.get("jqv", 0.0)) - 5.5   # 落地压扁
	var m = _mod(u)
	if m != null:
		m.wobble(4.0)
	var at: Vector3 = u["pos"]
	var mine: bool = is_same(u, a.chef)
	var t: int = _team(u)
	a._kglow("circle_03", at + Vector3(0.0, 0.06, 0.0), float(K["POUND_R"]) * 2.0, Color(1.0, 0.75, 0.9, 0.8), 0.35, true, 1.3)
	a._fx_parts("smoke", at + Vector3(0.0, 0.2, 0.0), 6, 3.0, 0.8, 0.4, 0.5, 180.0, 0.3)
	a._sfx_k("impactSoft_heavy", -6.0 if mine else -12.0)
	if mine:
		a.shake = maxf(float(a.shake), 0.18)
	jiggle_near(at, 2.6, 3.0)
	var keep: Dictionary = a.atk_src
	a.atk_src = {} if mine else u
	var hit_n: int = 0
	for o in _all():
		if _team(o) == t or o.has("fl") or float(o.get("down", 0.0)) > 0.0 or bool(o.get("dead", false)):
			continue
		var d: Vector3 = (o["pos"] as Vector3) - at
		d.y = 0.0
		if d.length() < float(K["POUND_R"]):
			hit_n += 1
			_side_hurt(o, _maxhp(o) * float(K["POUND_DMG"]), d.normalized() if d.length() > 0.05 else Vector3.FORWARD, {"src": a.atk_src, "by_chef": mine})
	a.atk_src = keep
	if a.demo:
		print("ZTMIX land who=", _who(u), " pound=", hit_n, " t=", snappedf(float(a.clock), 0.1))


func _who(u: Dictionary) -> String:
	if is_same(u, a.chef):
		return "chef"
	return String(u.get("name", "rat" if is_rat(u) else "?"))


var demo_hop_t: float = 0.0


func demo(dt: float) -> bool:
	# 只给 --demo 录屏用：主角顺路去捡道具、去踩躺着的人（真人玩家自己走）
	if not mix_on:
		return false
	var c: Dictionary = a.chef
	if c.has("fl") or c.has("ice") or c.has("hop") or float(c.get("down", 0.0)) > 0.0:
		return false
	if String(a.mode) == "soccer" and is_same(a.ball_holder, c) and OS.get_cmdline_user_args().has("--jshow"):
		# 录屏演示（--jshow）：拿到球就朝 3–10 米内的对手射，拍"球砸人被弹倒"
		for o in a.bots:
			if int(o["team"]) == 1 and not o.has("fl") and float(o["down"]) <= 0.0:
				var to: Vector3 = (o["pos"] as Vector3) - (c["pos"] as Vector3)
				to.y = 0.0
				if to.length() > 3.0 and to.length() < 10.0:
					a.atk_dir = to.normalized()
					a.atk_buf = 0.12
					a.joy = Vector2.ZERO
					return true
	if String(a.mode) == "soccer" and (a.ball_holder as Dictionary).is_empty() and OS.get_cmdline_user_args().has("--jshow"):
		var tb: Vector3 = (a.ball_pos as Vector3) - (c["pos"] as Vector3)
		tb.y = 0.0
		if tb.length() > 0.3:
			a.joy = Vector2(tb.x, tb.z).normalized()   # 录屏演示：先去抢球
			return true
	demo_hop_t = maxf(0.0, demo_hop_t - dt)
	var here: Vector3 = c["pos"]
	var goal: Vector3 = Vector3.INF
	if demo_hop_t <= 0.0:
		for o in _all():
			if o.has("fl") and String((o["fl"] as Dictionary)["ph"]) == "lie" and (o["pos"] as Vector3).distance_to(here) < 6.0:
				goal = o["pos"]
				break
	if goal == Vector3.INF and elem(c) == "":
		var bd: float = 12.0
		for pk in picks:
			if float(pk["re"]) <= 0.0 and (pk["pos"] as Vector3).distance_to(here) < bd:
				bd = (pk["pos"] as Vector3).distance_to(here)
				goal = pk["pos"]
	if goal == Vector3.INF:
		return false
	var d: Vector3 = goal - here
	d.y = 0.0
	if d.length() < 0.3:
		return false
	a.joy = Vector2(d.x, d.z).normalized()
	return true


# ================= 场景物件也果冻（用户 2026-12-12：炮台、建筑物也要 Q 弹） =================
# 不换模型：给物件的节点加一个压扁拉伸弹簧（和角色身体同一种），被撞、被砸、开炮时来回 Q 弹几下

var jig: Array = []   # {"node", "base_s", "base_r", "q", "qv", "dir"}


func jiggle(node, amt: float, dir: Vector3 = Vector3.ZERO) -> void:
	if node == null or not is_instance_valid(node) or not (node is Node3D):
		return
	var e: Dictionary = {}
	for j in jig:
		if is_same(j["node"], node):
			e = j
			break
	if e.is_empty():
		e = {"node": node, "base_s": (node as Node3D).scale, "base_r": (node as Node3D).rotation, "q": 0.0, "qv": 0.0, "dir": Vector3.ZERO}
		jig.append(e)
	e["qv"] = float(e["qv"]) - amt
	dir.y = 0.0
	if dir.length() > 0.01:
		e["dir"] = dir.normalized()


func block_at(p: Vector3):
	if not a.has_method("_pos_cell"):
		return null   # 近景演示的假战场没有格子
	var c: Vector2i = a._pos_cell(p)
	return a.blocks.get(c)


func jiggle_near(at: Vector3, r: float, amt: float) -> void:
	# 落地砸地、撞墙时把附近的岛台、木箱、炮台都震一下
	var c0: Vector2i = a._pos_cell(at)
	var n: int = int(ceil(r / a.CELL))
	for dx in range(-n, n + 1):
		for dz in range(-n, n + 1):
			var c := Vector2i(c0.x + dx, c0.y + dz)
			if not a.blocks.has(c):
				continue
			var d: Vector3 = a._cell_pos(c) - at
			d.y = 0.0
			if d.length() < r + a.CELL * 0.5:
				jiggle(a.blocks[c], amt * (1.0 - clampf(d.length() / (r + a.CELL), 0.0, 0.8)), d)
	if "pads" in a:
		for p in a.pads:
			if p["tower"] != null and ((p["pos"] as Vector3) - at).length() < r + 1.0:
				jiggle((p["tower"] as Dictionary)["inst"], amt)   # 炮台不歪（它自己会转向瞄准）


func _jig_tick(dt: float) -> void:
	for e in jig.duplicate():
		var node = e["node"]
		if node == null or not is_instance_valid(node):
			jig.erase(e)
			continue
		var q: float = float(e["q"])
		var qv: float = float(e["qv"])
		var steps: int = maxi(1, int(ceil(dt / 0.005)))
		var h: float = dt / float(steps)
		for _i in steps:
			qv += (-q * 170.0 - qv * 5.0) * h   # 比人软一点、晃得久一点
			q += qv * h
		q = clampf(q, -0.28, 0.28)
		e["q"] = q
		e["qv"] = qv
		var n3: Node3D = node
		var bs: Vector3 = e["base_s"]
		var br: Vector3 = e["base_r"]
		if absf(q) < 0.002 and absf(qv) < 0.02:
			n3.scale = bs
			n3.rotation = br
			jig.erase(e)
			continue
		n3.scale = Vector3(bs.x * (1.0 - q * 0.5), bs.y * (1.0 + q), bs.z * (1.0 - q * 0.5))
		var d: Vector3 = e["dir"]
		if d.length() > 0.01:
			# 被从一侧撞到：顶上往另一侧歪一下再弹回（底下贴地不动，转轴在底部）
			n3.rotation = Vector3(br.x + d.z * q * 0.35, br.y, br.z - d.x * q * 0.35)


# 足球：射出去的球砸到对手 → 对手被弹倒（用户 2026-12-12：对手可以趁机偷袭）
func ball_hit(u: Dictionary, vel: Vector3, kicker: Dictionary) -> bool:
	if u.has("fl") or u.has("ice") or float(u.get("down", 0.0)) > 0.0:
		return false
	var sp: float = vel.length()
	var heavy: bool = sp > 15.0
	var keep: Dictionary = a.atk_src
	var mine: bool = is_same(kicker, a.chef)
	a.atk_src = {} if mine else kicker
	var m = _mod(u)
	if m != null:
		m.kick(vel.normalized(), 10.0)
	u["jqv"] = float(u.get("jqv", 0.0)) - 6.0
	flop(u, vel.normalized(), heavy, mine)
	_side_hurt(u, _maxhp(u) * 0.06, vel.normalized(), {"src": a.atk_src, "by_chef": mine})
	a.atk_src = keep
	a._sfx_k("jellySquish", -6.0)
	if a.demo:
		print("ZTMIX ballhit who=", _who(u), " sp=", snappedf(sp, 0.1), " t=", snappedf(float(a.clock), 0.1))
	return true



# ================= 果冻大乱炖（下锅模式 + 果冻身体） =================

func liftable(u: Dictionary) -> bool:
	# 被打瘫躺在地上（还没爬起来）就能被对手扛走
	if not bool(K["STEW_FLOP_LIFT"]):
		return false
	return u.has("fl") and String((u["fl"] as Dictionary)["ph"]) == "lie" and float(u.get("down", 0.0)) <= 0.0


func _carried_frame(u: Dictionary, dt: float) -> bool:
	var c: Dictionary = u["carried_by"]
	var m = _mod(u)
	if m != null:
		m.limp = minf(1.0, m.limp + dt * 4.0)   # 手脚头软软地垂下来
	if not u.has("fl"):
		u["fl"] = {"ph": "lie", "t": 0.0, "v": Vector3.ZERO, "vy": 0.0, "y": 0.0, "bn": 3, "jug": 9, "yaw": 0.0, "pitch": -1.42, "spin": 0.0,
			"lie": 99.0, "by_chef": false, "src": {}, "bowled": [], "wall_t": 0.0, "quad": false}
	var fl: Dictionary = u["fl"]
	fl["ph"] = "lie"
	fl["t"] = 0.0
	fl["v"] = Vector3.ZERO
	var cy: float = float(c.get("yaw_show", c.get("yaw", 0.0)))
	# 横着扛在肩上，而且总是摆成画面上的左右方向：第一版跟着扛人的人转，朝左右走时身体沿镜头纵深摆，
	# 55° 俯视下看着像竖着站在他头上（逐帧看到），改成固定横放，头朝扛人的人背后那一侧
	var yaw: float = PI * 0.5 if sin(cy) <= 0.0 else -PI * 0.5
	fl["yaw"] = yaw
	fl["pitch"] = lerp_angle(float(fl["pitch"]), -1.42, 1.0 - exp(-dt * 12.0))
	var pos: Vector3 = c["pos"]
	u["pos"] = pos
	u["yaw"] = yaw
	u["yaw_show"] = yaw
	var node: Node3D = u["node"]
	var turn: Node3D = u["turn"]
	# 扛在头顶上：按扛人的人自己的身高（捏的角色比默认矮），再高出半个身体厚度。
	# 第一版用 0.8 倍默认身高，镜头 55° 俯视下被扛的人正好挡住扛人的人胸口（逐帧看到），抬高
	var cjh: float = float(c.get("jh", a._hero_h() * 0.75))
	var h: float = cjh * 1.02 + float(u.get("jh", 1.6)) * 0.17 + hop_y(c) + sin(float(a.clock) * 18.0) * 0.05
	# 身体中心对准扛人的人头顶（和躺地上一样把转轴挪半个身长）
	node.position = pos + Vector3(0.0, h, 0.0) + _body_off(u, fl)
	turn.rotation = Vector3(float(fl["pitch"]), yaw, sin(float(a.clock) * 9.0) * 0.18)
	turn.scale = body_scale(u, dt) * a._fat_size(u, dt) * _melt_scale(u, fl, dt)
	turn.position = Vector3.ZERO
	node.visible = true
	_blob(u, pos + Vector3(0.0, h - float(u.get("jh", 1.6)) * 0.12, 0.0))
	if a.demo and OS.get_cmdline_user_args().has("--jdbg") and Engine.get_process_frames() % 30 == 0:
		print("ZTDBG carried ", _who(u), " node=", node.global_position.snapped(Vector3.ONE * 0.01), " carrier=", (c["pos"] as Vector3).snapped(Vector3.ONE * 0.01), " vis=", node.is_visible_in_tree(), " pitch=", snappedf(float(fl["pitch"]), 0.01))
	return true


func squirm(u: Dictionary) -> void:
	# 被扛着狂点挣扎：整个人扭一下
	var m = _mod(u)
	if m != null:
		m.wobble(5.0)
	u["jqv"] = float(u.get("jqv", 0.0)) - 3.0


func stew_drop(u: Dictionary, land: Vector3) -> void:
	# 扛人的人被打：头顶上的人摔下来，软趴趴弹两下接着躺
	if not u.has("fl"):
		return
	var fl: Dictionary = u["fl"]
	var from: Vector3 = u["pos"]
	fl["ph"] = "fly"
	fl["t"] = 0.0
	fl["y"] = a._hero_h() * 0.8
	fl["vy"] = 1.5
	fl["bn"] = 0
	fl["spin"] = 0.0
	var d: Vector3 = land - from
	d.y = 0.0
	fl["v"] = d.normalized() * 2.5 if d.length() > 0.05 else Vector3.ZERO
	fl["lie"] = 99.0   # 还是汤圆（dump）的话躺到 dump 走完；dump 由 zt_stew 管
	u["pos"] = from


func stew_up(u: Dictionary) -> void:
	# 挣脱 / 原地复活：从躺着弹起来
	if not u.has("fl"):
		return
	var fl: Dictionary = u["fl"]
	if String(fl["ph"]) == "up":
		return
	fl["ph"] = "up"
	fl["t"] = 0.0
	fl["y"] = 0.0
	fl["p0"] = float(fl["pitch"])
	var an: AnimationPlayer = u.get("anim")
	if an != null and an.has_animation("idle"):
		an.speed_scale = 1.0
		an.play("idle", 0.15)


# ---------- 打倒变布丁（用户 2026-12-12）
# 被打倒（血空）的人整个消失，原地变成一块会晃的布丁；下锅模式里布丁被扛走下锅（zt_stew.gd），
# 足球里布丁点屏幕挣扎，挣满就在原地复活（不回出生点）。布丁模型：Kenney Food Kit 的 pudding.glb（CC0），
# 美术出了正式模型放 assets/zt/pudding.glb 自动替换
const PUD_FILE: String = "kenney/pudding.glb"
const PUD_GLB: String = "pudding.glb"
var puds: Array = []          # 足球：变成布丁等复活的人


func pud_spawn(at: Vector3) -> Node3D:
	var n: Node3D = a._prop3(PUD_GLB if ResourceLoader.exists(a.A + PUD_GLB) else PUD_FILE, at, float(K["PUD_H"]), randf() * 360.0, 0.9)
	if n == null:
		return null
	n.set_meta("pud", true)
	var gl := ShaderMaterial.new()   # 果冻皮那层高光和边缘透光：看着亮晶晶、软软的
	gl.shader = SKIN
	for mn in n.find_children("*", "MeshInstance3D", true, false):
		(mn as MeshInstance3D).material_overlay = gl
	var m: Node3D = n.get_child(0) if n.get_child_count() > 0 else null
	if m != null:
		n.set_meta("pud_base", m.scale)
		m.scale = (n.get_meta("pud_base") as Vector3) * Vector3(1.5, 0.3, 1.5)   # 冒出来：先扁扁的再弹起
		var tw: Tween = m.create_tween()
		tw.tween_property(m, "scale", n.get_meta("pud_base"), 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	n.set_meta("pud_t0", float(a.clock))
	a._fx_parts("smoke", at + Vector3(0, 0.5, 0), 6, 3.0, 1.1, 0.45, 1.0, 180.0, 0.3)
	a._sfx_k("jellySquish", -4.0)
	return n


# 布丁一直像果冻那样晃（压扁拉高交替）；kick > 0 时（挣一下）晃得更大
static func pud_wobble(n: Variant, t: float, kick: float = 0.0, ph: float = 0.0) -> void:
	if not (n is Node3D and is_instance_valid(n)) or not (n as Node3D).has_meta("pud_base"):
		return
	var nd: Node3D = n
	if float(t) - float(nd.get_meta("pud_t0", -9.0)) < 0.32:
		return   # 冒出来的弹跳还没完
	var m: Node3D = nd.get_child(0)
	var kt: float = float(t) - float(nd.get_meta("pud_kick_t", -99.0))
	if kt >= 0.0 and kt < 1.0:
		kick = maxf(kick, 1.0 - kt)
	# 用户 2026-12-12："一定要 QQ 弹弹的"：平时一直软软地压扁拉高，挣一下猛弹一下
	var tp: float = t + ph
	var q: float = sin(tp * 7.5) * 0.11 + sin(tp * 12.3 + 0.8) * 0.04 + kick * sin(tp * 28.0) * 0.26
	m.scale = (nd.get_meta("pud_base") as Vector3) * Vector3(1.0 + q * 0.6, 1.0 - q, 1.0 + q * 0.6)


func pud_kick(n: Node3D) -> void:
	# 布丁落地 / 落到盘子上：猛弹几下再慢慢停（pud_wobble 读这个时间）
	n.set_meta("pud_kick_t", float(a.clock))


func pud_on() -> bool:
	return String(a.mode) == "soccer" and a.stew == null


# 足球：被打倒 → 人消失、原地变布丁
func pud_ko(u: Dictionary) -> void:
	for e in puds:
		if is_same(e["u"], u):
			return
	reset(u)
	(u["node"] as Node3D).visible = false
	u["down"] = 999.0   # 复活由这里管，原来的倒计时回出生点不走了
	var at: Vector3 = u["pos"]
	puds.append({"u": u, "node": pud_spawn(at), "f": 0.0, "kick": 0.0})
	if is_same(u, a.chef):
		a._say("你变成布丁了！狂点屏幕挣扎，挣满就在原地复活")


func pud_tap() -> void:
	for e in puds:
		if is_same(e["u"], a.chef):
			e["f"] = float(e["f"]) + 1.0 / float(K["PUD_TAPS"])
			e["kick"] = 1.0
			a._pop((a.chef["pos"] as Vector3) + Vector3(randf_range(-0.5, 0.5), 1.6, 0), "挣！", Color(1, 1, 1), false)
			return


func pud_bar(u: Dictionary) -> float:
	# 头顶挣扎条进度（-1 表示不是布丁）
	for e in puds:
		if is_same(e["u"], u):
			return clampf(float(e["f"]), 0.0, 1.0)
	return -1.0


func pud_bars() -> Array:
	var out: Array = []
	for e in puds:
		var n = e["node"]
		if n is Node3D and is_instance_valid(n):
			out.append({"at": (n as Node3D).global_position, "f": clampf(float(e["f"]), 0.0, 1.0), "me": is_same(e["u"], a.chef)})
	return out


func _puds_tick(dt: float) -> void:
	for e in puds.duplicate():
		var u: Dictionary = e["u"]
		u.erase("fl")
		(u["node"] as Node3D).visible = false
		e["f"] = float(e["f"]) + dt / float(K["PUD_AUTO"])
		if not is_same(u, a.chef) and randf() < float(K["PUD_BOT_RATE"]) * dt:
			e["f"] = float(e["f"]) + 1.0 / float(K["PUD_TAPS"])
			e["kick"] = 1.0
		e["kick"] = maxf(0.0, float(e["kick"]) - dt * 5.0)
		pud_wobble(e["node"], float(a.clock), float(e["kick"]))
		if float(e["f"]) >= 1.0:
			_pud_up(e)


func _pud_up(e: Dictionary) -> void:
	# 挣满：在变成布丁的地方复活
	puds.erase(e)
	var u: Dictionary = e["u"]
	var n = e["node"]
	if n is Node3D and is_instance_valid(n):
		var at: Vector3 = (n as Node3D).global_position
		a._burst(at + Vector3(0, 0.5, 0), Color(1.0, 0.86, 0.55), 22, 6.5)   # "啵"：炸开一团奶油色果冻屑
		a._burst(at + Vector3(0, 0.6, 0), Color(0.62, 0.32, 0.18), 10, 5.0)
		a._sfx_k("jellySquish", -3.0)
		(n as Node3D).queue_free()
	var me: bool = is_same(u, a.chef)
	u["down"] = 0.0
	u["hp"] = 100.0 if me else a.BOT_HP
	u["safe"] = 1.5
	u["push"] = Vector3.ZERO
	u["pos"] = a._push_out(u["pos"], 0.6)
	var node: Node3D = u["node"]
	node.position = u["pos"]
	node.scale = Vector3.ONE
	node.visible = true
	reset(u)
	u["jqv"] = 7.0   # 从布丁里弹出来：先拉长再 Q 弹回去
	var mm = _mod(u)
	if mm != null:
		mm.wobble(6.0)
	var an: AnimationPlayer = u.get("anim")
	if an != null and an.has_animation("idle"):
		an.speed_scale = 1.0
		an.play("idle", 0.1)
	a._fx_parts("smoke", (u["pos"] as Vector3) + Vector3(0, 0.5, 0), 6, 3.0, 1.1, 0.45, 1.0, 180.0, 0.3)
	a._pop((u["pos"] as Vector3) + Vector3(0, 2.2, 0), "复活了！", Color(0.6, 1.0, 0.6), true)
	a._sfx_k("jellyBoing", -6.0 if me else -12.0)
	if a.demo:
		print("ZTPUD up who=", _who(u), " t=", snappedf(float(a.clock), 0.1), " at=", (u["pos"] as Vector3).snapped(Vector3.ONE * 0.1), " vis=", node.visible)


func pud_clear() -> void:
	for e in puds:
		var n = e["node"]
		if n is Node3D and is_instance_valid(n):
			(n as Node3D).queue_free()
	puds.clear()
