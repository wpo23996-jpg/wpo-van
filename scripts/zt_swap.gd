extends RefCounted
# 新玩法 ④「换身汤」（2026-12-11 用户选定，规则以图解页 https://claude.ai/artifact/9vB1Bh3pX9RoWvfLert23U 为准）：
#   3v3 奶酪足球（照常先进 2 球赢）。地图上偶尔刷出一碗换身汤，捡到的人可以朝敌人泼；
#   泼中后双方交换控制 8 秒：你开着他的身体（带着他脚下的球走回去），他开着你的；时间到自动换回。
# 战斗场景 zt_arena 里 mode 仍是 "soccer"，rule == "swap" 时由这里加上汤碗和换身。数字在 scripts/pvp/zt_swap_k.gd。
#
# 换身的做法（"控制跟着灵魂走"）：
#   人机和人机换身 = 两个人机的 team 互换 8 秒（各自的 AI 照新队伍打，脚下圈换成新队伍色）。
#   主厨和对手人机 P 换身 = P 的 team 变成 0，由玩家的摇杆和攻击键直接开（drive），镜头跟 P；
#   主厨的身体由对面的“灵魂”开（pre_chef 里临时替换摇杆输入）：去抢球、往蓝队自家球门踢。
#   换身中的两个人不能再被泼、不能捡汤；任何一个倒下、或有人进球，就提前换回。

const K = preload("res://scripts/pvp/zt_swap_k.gd")
const BOWL_FILE: String = "kk/stew_bowl.gltf"   # 先用 KayKit（CC0）的炖菜碗；用户出了正式汤碗放 assets/zt/swap_bowl.glb 自动替换
const BOWL_GLB: String = "swap_bowl.glb"
const SOUP_COL: Color = Color(0.55, 1.0, 0.45)
const EV_SWAP: int = 29

var a: Node = null
var bowl_on: bool = false
var bowl_pos: Vector3 = Vector3.ZERO
var next_t: float = K.FIRST_T
var holder: Dictionary = {}     # 拿着汤的人
var shots: Array = []           # 飞行中的汤 {pos, dir, team, src, left, node}
var pairs: Array = []           # 换身中的两人 {a, b, t, tags}
var pb: Dictionary = {}         # 玩家正在开的对手身体（主厨被换身时）
var saved: Array = []
var sc: Vector2i = Vector2i.ZERO
var show: bool = false
var stat: Dictionary = {"pick": 0, "throw": 0, "hit": 0, "miss": 0, "pb_kick": 0, "pb_goal": 0, "own_goal": 0}

var bowl_node: Node3D = null
var bowl_ring: MeshInstance3D = null
var hold_node: Node3D = null
var anim_t: float = 0.0


func _init(arena: Node) -> void:
	a = arena


func setup() -> void:
	show = a.fat_show >= 0.0
	if show:
		next_t = 5.0
	sc = Vector2i(a.score_p, a.score_e)


# ---------------- 谁是谁 ----------------

func units() -> Array:
	var out: Array = [a.chef]
	out.append_array(a.bots)
	return out


func team_of(u: Dictionary) -> int:
	if is_same(u, a.chef):
		return 1 if swapped(a.chef) else 0
	return int(u.get("team", 0))


func alive(u: Dictionary) -> bool:
	return not u.is_empty() and float(u.get("down", 0.0)) <= 0.0


func swapped(u: Dictionary) -> bool:
	for p in pairs:
		if is_same(p["a"], u) or is_same(p["b"], u):
			return true
	return false


func pair_of(u: Dictionary) -> Dictionary:
	for p in pairs:
		if is_same(p["a"], u) or is_same(p["b"], u):
			return p
	return {}


func uname(u: Dictionary) -> String:
	return "你" if is_same(u, a.chef) else String(u.get("name", "?"))


# 镜头跟谁：主厨被换身时跟玩家正在开的身体
func cam_pos() -> Vector3:
	return pb["pos"] if not pb.is_empty() else a.chef["pos"]


func is_pb(b: Dictionary) -> bool:
	return not pb.is_empty() and is_same(b, pb)


func has_soup(u: Dictionary) -> bool:
	return not holder.is_empty() and is_same(holder, u)


# ---------------- 每帧 ----------------

func frame(dt: float) -> void:
	anim_t += dt
	if show and int(stat["hit"]) == 0 and a.ball_holder.is_empty():
		# 录屏演示：第一次换身前主厨不去碰球（要演“泼中对方持球人、开着他带球进门”）
		a.ball_kicker = a.chef
		a.ball_lock = maxf(float(a.ball_lock), 0.05)
	if a.score_p != sc.x or a.score_e != sc.y:
		# 有人进球：全场回开球位，换身全部提前结束
		if not pb.is_empty() and a.score_p > sc.x:
			stat["pb_goal"] += 1
		if swapped(a.chef) and a.score_e > sc.y:
			stat["own_goal"] += 1
		sc = Vector2i(a.score_p, a.score_e)
		for p in pairs.duplicate():
			end_pair(p)
		for s in shots:
			if s["node"] != null:
				(s["node"] as Node3D).queue_free()
		shots.clear()
	# 出汤碗
	if not bowl_on and holder.is_empty() and shots.is_empty():
		next_t -= dt
		if next_t <= 0.0:
			_spawn_bowl()
	# 捡汤
	if bowl_on:
		for u in units():
			if show and int(stat["pick"]) == 0 and not is_same(u, a.chef):
				continue   # 录屏演示：第一碗留给主厨
			if alive(u) and not swapped(u) and Vector2(u["pos"].x - bowl_pos.x, u["pos"].z - bowl_pos.z).length() < K.PICK_R:
				_pick(u)
				break
	# 拿汤的人倒了：汤碗掉在原地
	if not holder.is_empty() and not alive(holder):
		_drop(holder["pos"])
	_shots(dt)
	for p in pairs.duplicate():
		p["t"] = float(p["t"]) - dt
		if float(p["t"]) <= 0.0 or not alive(p["a"]) or not alive(p["b"]):
			end_pair(p)
	_view(dt)


func _spawn_bowl() -> void:
	var p := Vector3(randf_range(-K.SPOT_R, K.SPOT_R), 0.0, randf_range(-K.SPOT_R * 0.6, K.SPOT_R * 0.6))
	if show:
		p = (a.chef["pos"] as Vector3).lerp(Vector3.ZERO, 0.5)
	bowl_pos = a._push_out(p, 0.7)
	bowl_pos.y = 0.0
	bowl_on = true
	if bowl_node == null:
		bowl_node = _bowl_model(0.55)
		bowl_ring = a._ring(Color(SOUP_COL.r, SOUP_COL.g, SOUP_COL.b, 0.95), 0.95, 0.18)
		a.add_child(bowl_ring)
	bowl_node.visible = true
	bowl_ring.visible = true
	bowl_node.position = bowl_pos
	bowl_ring.position = bowl_pos + Vector3(0.0, 0.05, 0.0)
	bowl_node.scale = Vector3(0.2, 0.2, 0.2)
	var tw: Tween = bowl_node.create_tween()
	tw.tween_property(bowl_node, "scale", Vector3.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	a._fx_parts("smoke", bowl_pos + Vector3(0.0, 0.4, 0.0), 6, 2.0, 1.0, 0.6, 1.0, 80.0, 0.4)
	a._sfx("coin")
	a._say("场上出现了一碗换身汤！")
	if a.demo:
		print("ZTSWAP bowl pos=", bowl_pos.snapped(Vector3(0.1, 0.1, 0.1)), " node=", bowl_node != null, " chef=", (a.chef["pos"] as Vector3).snapped(Vector3(0.1, 0.1, 0.1)), " t=", snappedf(a.clock, 0.1))


func _bowl_model(h: float) -> Node3D:
	if ResourceLoader.exists(a.A + BOWL_GLB):
		return a._prop3(BOWL_GLB, Vector3.ZERO, h, 0.0, 0.0)
	return a._prop3(BOWL_FILE, Vector3.ZERO, h, 0.0, 0.0)


func _pick(u: Dictionary) -> void:
	bowl_on = false
	holder = u
	stat["pick"] += 1
	if bowl_node != null:
		bowl_node.visible = false
		bowl_ring.visible = false
	if hold_node == null:
		hold_node = _bowl_model(0.5)
	hold_node.visible = true
	a._sfx("coin")
	a._wave_ring(u["pos"], SOUP_COL, 1.3)
	if is_same(u, a.chef):
		a._pop(a.chef["pos"] + Vector3(0, 2.4, 0), "拿到换身汤！", SOUP_COL, false)
		a._say("拿到换身汤！点攻击泼向对手，泼中就和他换身 8 秒")
	_rec({"k": K.EV_PICK, "a": _slot(u), "b": 255})
	if a.demo:
		print("ZTSWAP pick ", uname(u), " team=", team_of(u), " t=", snappedf(a.clock, 0.1))


func _drop(at: Vector3) -> void:
	holder = {}
	if hold_node != null:
		hold_node.visible = false
	bowl_pos = a._push_out(Vector3(at.x, 0.0, at.z), 0.7)
	bowl_on = true
	if bowl_node == null:
		_spawn_bowl()
		return
	bowl_node.visible = true
	bowl_ring.visible = true
	bowl_node.position = bowl_pos
	bowl_ring.position = bowl_pos + Vector3(0.0, 0.05, 0.0)


# 泼汤：dir 太短就自动瞄（优先对方持球人）
func throw(u: Dictionary, dir: Vector3) -> void:
	dir.y = 0.0
	if dir.length() < 0.1:
		var tg: Dictionary = aim_at(u, K.AUTO_R)
		if not tg.is_empty():
			dir = (tg["pos"] as Vector3) - (u["pos"] as Vector3)
			dir.y = 0.0
	if dir.length() < 0.1:
		dir = Vector3(sin(float(u["yaw"])), 0.0, cos(float(u["yaw"])))
	dir = dir.normalized()
	u["yaw"] = atan2(dir.x, dir.z)
	holder = {}
	if hold_node != null:
		hold_node.visible = false
	var n: Node3D = _bowl_model(0.5)
	var p0: Vector3 = (u["pos"] as Vector3) + dir * 0.6
	shots.append({"pos": p0, "dir": dir, "team": team_of(u), "src": u, "left": K.RANGE, "node": n})
	stat["throw"] += 1
	next_t = K.EVERY
	a._sfx("swing")
	if is_same(u, a.chef):
		var an: AnimationPlayer = a.chef.get("anim")
		if an != null and an.has_animation("attack"):
			an.play("attack", 0.03)
	else:
		u["atk_t"] = a.ATTACK_TIME
		a._bot_anim(u, "attack", 0.0)
	_rec({"k": K.EV_THROW, "a": _slot(u), "b": posmod(roundi(atan2(dir.x, dir.z) / TAU * 256.0), 256)})
	if a.demo:
		print("ZTSWAP throw ", uname(u), " team=", team_of(u), " t=", snappedf(a.clock, 0.1))


func aim_at(u: Dictionary, r: float) -> Dictionary:
	# 最近的可泼对象（对方、没倒、没在换身、不在草里藏着）；对方持球人算近 3 米
	var t: int = team_of(u)
	var best: Dictionary = {}
	var best_s: float = r
	for o in units():
		if is_same(o, u) or team_of(o) == t or not alive(o) or swapped(o) or float(o.get("safe", 0.0)) > 0.0 or a._hid(o):
			continue
		var d: float = (o["pos"] as Vector3).distance_to(u["pos"])
		if d > r:
			continue
		var s: float = d - (3.0 if is_same(a.ball_holder, o) else 0.0) - (6.0 if show and is_same(o, a.chef) else 0.0)
		if s < best_s:
			best_s = s
			best = o
	return best


func _shots(dt: float) -> void:
	for s in shots.duplicate():
		var step: float = K.SPEED * dt
		var np: Vector3 = (s["pos"] as Vector3) + (s["dir"] as Vector3) * step
		s["left"] = float(s["left"]) - step
		var hit: Dictionary = {}
		for o in units():
			if team_of(o) == int(s["team"]) or not alive(o) or swapped(o) or float(o.get("safe", 0.0)) > 0.0:
				continue
			if Vector2(o["pos"].x - np.x, o["pos"].z - np.z).length() < K.HIT_R:
				hit = o
				break
		var wall: bool = a._push_out(Vector3(np.x, 0.0, np.z), 0.2).distance_to(Vector3(np.x, 0.0, np.z)) > 0.01
		s["pos"] = np
		var n: Node3D = s["node"]
		if n != null:
			var fly: float = 1.0 - float(s["left"]) / K.RANGE
			n.position = np + Vector3(0.0, 1.1 + 0.9 * sin(fly * PI) * 0.6, 0.0)
			n.rotation.y += dt * 14.0
		if int(Engine.get_process_frames()) % 3 == 0:
			a._burst(np + Vector3(0.0, 1.0, 0.0), SOUP_COL, 2, 1.2)
		if not hit.is_empty() or wall or float(s["left"]) <= 0.0:
			shots.erase(s)
			if n != null:
				n.queue_free()
			a._burst(np + Vector3(0.0, 0.8, 0.0), SOUP_COL, 16, 4.5)
			a._fx_parts("smoke", np + Vector3(0.0, 0.5, 0.0), 5, 2.4, 0.9, 0.5, 0.8, 90.0, 0.3)
			var src: Dictionary = s["src"]
			if not hit.is_empty() and alive(src) and not swapped(src) and team_of(src) == int(s["team"]):
				start_pair(src, hit)
			else:
				stat["miss"] += 1
				a._sfx("hit")
				_rec({"k": K.EV_MISS, "a": _slot(src), "b": 255})
				if is_same(src, a.chef):
					a._pop(np + Vector3(0, 1.6, 0), "没泼中", Color(0.85, 0.9, 1.0), false)
				if a.demo:
					print("ZTSWAP miss ", uname(src), " t=", snappedf(a.clock, 0.1))


# ---------------- 换身 ----------------

func start_pair(ta: Dictionary, tb: Dictionary) -> void:
	if not holder.is_empty() and (is_same(holder, ta) or is_same(holder, tb)):
		_drop(holder["pos"])
	var p: Dictionary = {"a": ta, "b": tb, "t": K.SWAP_T, "tags": []}
	pairs.append(p)
	stat["hit"] += 1
	var other: Dictionary = {}
	if is_same(ta, a.chef):
		other = tb
	elif is_same(tb, a.chef):
		other = ta
	if not other.is_empty():
		pb = other
		pb["team"] = 1 - int(pb["team"])
		pb["swp_vel"] = Vector3.ZERO
		pb["cd"] = 0.0
		a.chef["vel"] = Vector3.ZERO
		if a.fan != null and is_instance_valid(a.fan):
			a.fan.reparent(pb["node"], false)
		if is_same(ta, a.chef):
			a._say("泼中了！你在开 %s 的身体，8 秒" % String(pb["name"]))
		else:
			a._say("被泼中了！你在开 %s 的身体，8 秒" % String(pb["name"]))
		a._big_banner("换身！", SOUP_COL, 170.0, 96)
	else:
		ta["team"] = 1 - int(ta["team"])
		tb["team"] = 1 - int(tb["team"])
		a._say("%s 和 %s 换身了！" % [String(ta["name"]), String(tb["name"])])
	for u in [ta, tb]:
		_paint(u, team_of(u))
		a._wave_ring(u["pos"], SOUP_COL, 1.6)
		a._fx_parts("spark", (u["pos"] as Vector3) + Vector3(0.0, 1.0, 0.0), 10, 6.0, 0.6, 0.4, -4.0, 180.0, 0.3)
		var tag := Label3D.new()
		tag.font = a.font
		tag.font_size = 46
		tag.pixel_size = 0.0085
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag.no_depth_test = true
		tag.outline_size = 12
		tag.outline_modulate = Color(0.06, 0.05, 0.14)
		tag.render_priority = 3
		a.add_child(tag)
		p["tags"].append(tag)
	a._sfx_k("confirmation", -6.0)
	_rec({"k": K.EV_START, "a": _slot(ta), "b": _slot(tb)})
	if a.demo:
		print("ZTSWAP start ", uname(ta), "<->", uname(tb), " teams_now=", team_of(ta), "/", team_of(tb), " pb=", String(pb.get("name", "")), " t=", snappedf(a.clock, 0.1))


func end_pair(p: Dictionary) -> void:
	pairs.erase(p)
	var ta: Dictionary = p["a"]
	var tb: Dictionary = p["b"]
	for u in [ta, tb]:
		if not is_same(u, a.chef):
			u["team"] = 1 - int(u["team"])
	if is_same(ta, a.chef) or is_same(tb, a.chef):
		if a.fan != null and is_instance_valid(a.fan):
			a.fan.reparent(a.chef["node"], false)
		if not pb.is_empty():
			pb["v"] = (pb.get("swp_vel", Vector3.ZERO) as Vector3).length()
		pb = {}
		a._say("时间到，换回来了！")
	for u in [ta, tb]:
		_paint(u, -1)
		a._wave_ring(u["pos"], Color(1, 1, 1, 0.9), 1.2)
	for t in p["tags"]:
		(t as Node).queue_free()
	_rec({"k": K.EV_END, "a": _slot(ta), "b": _slot(tb)})
	if a.demo:
		print("ZTSWAP end ", uname(ta), "<->", uname(tb), " t=", snappedf(a.clock, 0.1))


# 脚下的队伍圈换成新队伍色（team = -1 还原）
func _paint(u: Dictionary, team: int) -> void:
	var n: Node3D = u.get("node")
	if n == null:
		return
	for c in n.get_children():
		if not (c is MeshInstance3D):
			continue
		var mi: MeshInstance3D = c
		if not (mi.mesh is TorusMesh or mi.mesh is CylinderMesh):
			continue
		if team < 0:
			if mi.has_meta("swp_mat"):
				mi.material_override = mi.get_meta("swp_mat")
				mi.remove_meta("swp_mat")
			continue
		if not mi.has_meta("swp_mat"):
			mi.set_meta("swp_mat", mi.material_override)
		var rc: Color = Color(0.30, 0.62, 1.0, 0.95) if team == 0 else Color(1.0, 0.32, 0.26, 0.95)
		mi.material_override = a._fx_mat(Color(rc.r, rc.g, rc.b, 0.20) if mi.mesh is CylinderMesh else rc, false)


# ---------------- 主厨被换身：主厨的身体由对面的灵魂开 ----------------

func pre_chef(_dt: float) -> void:
	if not swapped(a.chef):
		return
	saved = [a.joy, a.atk_buf, a.atk_dir, a.want_ult]
	a.want_ult = false
	a.atk_buf = 0.0
	a.atk_dir = Vector3.ZERO
	a.chef["safe"] = maxf(float(a.chef["safe"]), 0.1)   # 对面不打自己人开着的身体，蓝队也不打
	var pos: Vector3 = a.chef["pos"]
	var hw: float = float(a.COLS) * a.CELL * 0.5
	var tgt: Vector3 = a.ball_pos
	if is_same(a.ball_holder, a.chef):
		# 对面的灵魂开着你的身体：带着球往你家球门（−x）跑，近了就踢
		tgt = Vector3(-hw, 0.0, clampf(pos.z * 0.5, -1.5, 1.5))
		a.chef["swp_carry"] = float(a.chef.get("swp_carry", 0.0)) + _dt
		if pos.distance_to(tgt) < 9.0 or float(a.chef["swp_carry"]) > 2.5:
			a.atk_buf = 0.12
			a.atk_dir = tgt - pos
	else:
		a.chef["swp_carry"] = 0.0
	var d: Vector3 = tgt - pos
	d.y = 0.0
	a.joy = Vector2(d.x, d.z).normalized() * 0.9 if d.length() > 0.5 else Vector2.ZERO


func post_chef(dt: float) -> void:
	if saved.is_empty():
		return
	a.joy = saved[0]
	a.atk_buf = maxf(0.0, float(saved[1]) - dt)
	a.atk_dir = saved[2]
	a.want_ult = saved[3]
	saved = []


# 主厨拿着汤、没持球时按攻击 = 泼汤
func chef_throw() -> bool:
	if not has_soup(a.chef) or swapped(a.chef) or is_same(a.ball_holder, a.chef):
		return false
	throw(a.chef, a.atk_dir)
	return true


# ---------------- 玩家开着对手的身体（在 _bots 循环里代替 AI） ----------------

func drive(b: Dictionary, dt: float) -> bool:
	if not is_pb(b):
		return false
	b["cd"] = maxf(0.0, float(b["cd"]) - dt)
	b["safe"] = maxf(0.0, float(b["safe"]) - dt)
	a._regen(b, a.BOT_HP, dt)
	b["atk_t"] = maxf(0.0, float(b["atk_t"]) - dt)
	var mv := Vector3(a.joy.x, 0.0, a.joy.y)
	var vel: Vector3 = b.get("swp_vel", Vector3.ZERO)
	vel = vel.lerp(mv * 6.2, 1.0 - exp(-dt * (11.0 if mv.length() > 0.05 else 14.0)))
	b["swp_vel"] = vel
	var push: Vector3 = b.get("push", Vector3.ZERO)
	b["push"] = push.lerp(Vector3.ZERO, 1.0 - exp(-dt * 9.0))
	var pos: Vector3 = a._push_out((b["pos"] as Vector3) + (vel + push) * dt, 0.55)
	if float(b["atk_t"]) <= 0.0 and mv.length() > 0.1:
		b["yaw"] = lerp_angle(float(b["yaw"]), atan2(mv.x, mv.z), 1.0 - exp(-dt * 16.0))
	b["pos"] = pos
	if a.atk_buf > 0.0 and float(b["atk_t"]) <= 0.0 and float(b["cd"]) <= 0.0:
		a.atk_buf = 0.0
		_pb_attack(b)
	(b["node"] as Node3D).position = pos
	var spd: float = vel.length()
	b["v"] = spd
	if spd > 0.05:
		b["vdir"] = vel / spd
	b["yaw_show"] = lerp_angle(float(b.get("yaw_show", b["yaw"])), float(b["yaw"]), 1.0 - exp(-dt * 13.0))
	a._lively(b, b["turn"], dt, spd, float(b["yaw_show"]), (1.0 - float(b["atk_t"]) / a.ATTACK_TIME) if float(b["atk_t"]) > 0.0 else -1.0)
	if float(b["atk_t"]) <= 0.0:
		a._bot_anim(b, "walk" if spd > 0.8 else "idle", spd)
	return true


func _pb_attack(b: Dictionary) -> void:
	var pos: Vector3 = b["pos"]
	var dir: Vector3 = a.atk_dir
	dir.y = 0.0
	b["calm"] = 0.0
	if is_same(a.ball_holder, b):
		# 开着对手的身体、脚下是他的球：点一下自动往对方（红队）球门踢
		if dir.length() < 0.1:
			dir = Vector3(float(a.COLS) * a.CELL * 0.5, 0.0, 0.0) - pos
		b["yaw"] = atan2(dir.x, dir.z)
		b["atk_t"] = a.ATTACK_TIME
		b["cd"] = 0.3
		a._bot_anim(b, "attack", 0.0)
		a._ball_kick(b, dir, 16.5)
		a._sfx("hit")
		stat["pb_kick"] += 1
		return
	if dir.length() < 0.1:
		var tg: Dictionary = {}
		var best: float = 4.5
		for o in a.bots:
			if is_same(o, b) or int(o["team"]) != 1 or not alive(o) or float(o["safe"]) > 0.0 or a._hid(o):
				continue
			var d0: float = pos.distance_to(o["pos"])
			if d0 < best:
				best = d0
				tg = o
		dir = ((tg["pos"] as Vector3) - pos) if not tg.is_empty() else Vector3(sin(float(b["yaw"])), 0.0, cos(float(b["yaw"])))
		dir.y = 0.0
	var fw: Vector3 = dir.normalized() if dir.length() > 0.01 else Vector3(0, 0, 1)
	b["yaw"] = atan2(fw.x, fw.z)
	b["atk_t"] = a.ATTACK_TIME
	b["cd"] = 0.5
	a._bot_anim(b, "attack", 0.0)
	a._sfx("swing")
	if a._c3():
		a._fx_crescent(pos, float(b["yaw"]), 2.7, 0.95, 0.26)
	for o in a.bots:
		if is_same(o, b) or int(o["team"]) != 1 or not alive(o) or float(o["safe"]) > 0.0:
			continue
		var tb: Vector3 = (o["pos"] as Vector3) - pos
		tb.y = 0.0
		var db: float = tb.length()
		if db > a.REACH + 0.4 or (db > 0.6 and fw.dot(tb / db) < 0.5):
			continue
		a._bot_hurt(o, 34.0, (tb / db if db > 0.05 else fw) * 6.5, true)


# ---------------- 人机 ----------------

# 人机看汤：拿着汤时敌人进了 BOT_THROW_R 就泼（优先对方持球人）；没汤时离汤碗最近的那个去捡。返回 {goal} 或 {}
func bot_plan(b: Dictionary) -> Dictionary:
	if swapped(b):
		return {}
	if has_soup(b):
		var tg: Dictionary = aim_at(b, K.BOT_THROW_R)
		if not tg.is_empty() and float(b["atk_t"]) <= 0.0:
			throw(b, (tg["pos"] as Vector3) - (b["pos"] as Vector3))
			return {}
		var far: Dictionary = aim_at(b, 30.0)
		if not far.is_empty() and not is_same(a.ball_holder, b):
			return {"goal": far["pos"], "stop": 3.0}
		return {}
	if not bowl_on or is_same(a.ball_holder, b) or (show and int(stat["pick"]) == 0):
		return {}
	var d: float = (b["pos"] as Vector3).distance_to(bowl_pos)
	if d > K.BOT_SEEK_R:
		return {}
	var t: int = int(b["team"])
	for u in units():
		if is_same(u, b) or team_of(u) != t or not alive(u) or swapped(u):
			continue
		if (u["pos"] as Vector3).distance_to(bowl_pos) < d - 0.01:
			return {}   # 同队有人更近，让他去
	return {"goal": bowl_pos, "stop": 0.2}


# ---------------- 画面 ----------------

func _view(_dt: float) -> void:
	if bowl_on and bowl_node != null:
		bowl_node.position = bowl_pos + Vector3(0.0, 0.08 + 0.08 * sin(anim_t * 4.0), 0.0)
		bowl_node.rotation.y = anim_t * 1.6
		var k: float = 1.0 + 0.12 * sin(anim_t * 6.0)
		bowl_ring.scale = Vector3(k, 0.2, k)
	if not holder.is_empty() and hold_node != null:
		hold_node.position = (holder["pos"] as Vector3) + Vector3(0.0, a._hero_h() * 0.28 + 2.75 + 0.06 * sin(anim_t * 5.0), 0.0)
		hold_node.rotation.y = anim_t * 2.0
	for p in pairs:
		var left: int = int(ceil(float(p["t"])))
		var ps: Array = [p["a"], p["b"]]
		for i in 2:
			var u: Dictionary = ps[i]
			var tag: Label3D = p["tags"][i]
			tag.position = (u["pos"] as Vector3) + Vector3(0.0, a._hero_h() * 0.28 + 3.75, 0.0)
			var t: int = team_of(u)
			if is_pb(u):
				tag.text = "你在开 %d" % left
				tag.modulate = Color(1.0, 0.92, 0.35)
			elif is_same(u, a.chef):
				tag.text = "对手在开 %d" % left
				tag.modulate = Color(1.0, 0.45, 0.40)
			else:
				tag.text = "换身 %d" % left
				tag.modulate = Color(0.45, 0.75, 1.0) if t == 0 else Color(1.0, 0.45, 0.40)


# 回放：每个人的标记（换身中 / 拿着汤）
func rp_flags(u: Dictionary) -> Dictionary:
	return {"swp": swapped(u), "soup": has_soup(u)}


func _slot(u: Dictionary) -> int:
	var rec: Variant = a.get("rec")
	if rec == null or not is_instance_valid(rec) or u.is_empty():
		return -1
	return int(rec.call("_slot_of", u))


func _rec(d: Dictionary) -> void:
	var rec: Variant = a.get("rec")
	if rec != null and is_instance_valid(rec):
		rec.call("ev", EV_SWAP, d)


# ---------------- 录屏演示（--show=swap / --demo）：主厨去捡汤、泼对方持球人、开着他的身体带球进对方门 ----------------

func demo(_dt: float) -> bool:
	var pos: Vector3 = a.chef["pos"]
	var hw: float = float(a.COLS) * a.CELL * 0.5
	if not pb.is_empty():
		var ppos: Vector3 = pb["pos"]
		var tgt: Vector3 = a.ball_pos
		if is_same(a.ball_holder, pb):
			tgt = Vector3(hw, 0.0, 0.0)
			if ppos.distance_to(tgt) < 8.0 and a.atk_buf <= 0.0:
				a.atk_buf = 0.12
				a.atk_dir = tgt - ppos
		var d: Vector3 = tgt - ppos
		d.y = 0.0
		a.joy = Vector2(d.x, d.z).normalized() if d.length() > 0.4 else Vector2.ZERO
		return true
	if swapped(a.chef):
		return true
	if show and int(stat["pick"]) == 0 and not bowl_on:
		a.joy = Vector2.ZERO   # 录屏演示：先等第一碗汤
		return true
	if has_soup(a.chef) and not is_same(a.ball_holder, a.chef):
		var tg: Dictionary = aim_at(a.chef, 30.0)
		if tg.is_empty():
			return false
		var d2: Vector3 = (tg["pos"] as Vector3) - pos
		d2.y = 0.0
		if d2.length() < 6.5:
			a.joy = Vector2.ZERO
			if a.atk_buf <= 0.0:
				a.atk_buf = 0.12
				a.atk_dir = Vector3.ZERO   # 点一下：自动瞄准（优先持球人）
		else:
			a.joy = Vector2(d2.x, d2.z).normalized()
		return true
	if bowl_on and ((show and int(stat["pick"]) == 0) or (not show and pos.distance_to(bowl_pos) < 10.0)) and not is_same(a.ball_holder, a.chef):
		var d3: Vector3 = bowl_pos - pos
		d3.y = 0.0
		a.joy = Vector2(d3.x, d3.z).normalized()
		return true
	return false


# ---------------- 联机 / 回放：按服务器快照画（pvp_arena_link 调） ----------------
# sw = 快照末尾 pvp_swap.get_snap 的结果；units = 座位 -> 场景里的人（自己的座位 -> a.chef）；mate = 我正在开的座位（没换身 -1）
var net_shots: Array = []


func net_frame(sw: Dictionary, units: Dictionary, mate: int, dt: float) -> void:
	anim_t += dt
	# 汤碗
	if bool(sw.get("on", false)):
		if not bowl_on:
			bowl_pos = sw["pos"]
			bowl_on = true
			if bowl_node == null:
				bowl_node = _bowl_model(0.55)
				bowl_ring = a._ring(Color(SOUP_COL.r, SOUP_COL.g, SOUP_COL.b, 0.95), 0.95, 0.18)
				a.add_child(bowl_ring)
			bowl_node.visible = true
			bowl_ring.visible = true
			bowl_ring.position = bowl_pos + Vector3(0.0, 0.05, 0.0)
		bowl_pos = sw["pos"]
		bowl_ring.position = bowl_pos + Vector3(0.0, 0.05, 0.0)
	elif bowl_on:
		bowl_on = false
		if bowl_node != null:
			bowl_node.visible = false
			bowl_ring.visible = false
	# 拿着汤的人
	var h: int = int(sw.get("holder", -1))
	holder = units.get(h, {}) if h >= 0 else {}
	if not holder.is_empty() and hold_node == null:
		hold_node = _bowl_model(0.5)
	if hold_node != null:
		hold_node.visible = not holder.is_empty()
	# 飞行中的汤（位置照快照，节点按数量增减）
	var sp: Array = sw.get("shots", [])
	while net_shots.size() < sp.size():
		net_shots.append(_bowl_model(0.5))
	while net_shots.size() > sp.size():
		var n0: Node3D = net_shots.pop_back()
		if n0 != null:
			a._burst(n0.position, SOUP_COL, 16, 4.5)
			n0.queue_free()
	for i in sp.size():
		var n: Node3D = net_shots[i]
		if n != null:
			var to: Vector3 = (sp[i] as Vector3) + Vector3(0.0, 1.3, 0.0)
			n.position = to if n.position.distance_to(to) > 3.0 else n.position.lerp(to, 1.0 - exp(-dt * 20.0))
			n.rotation.y += dt * 14.0
	# 换身中的两人：和快照对齐（新的挂标签、换脚下圈颜色；结束的还原）
	var want: Array = sw.get("pairs", [])
	for p in pairs.duplicate():
		var keep: bool = false
		for w in want:
			if is_same(units.get(int(w["a"]), {}), p["a"]) and is_same(units.get(int(w["b"]), {}), p["b"]):
				keep = true
				p["t"] = float(w["t"])
		if not keep:
			pairs.erase(p)
			for u in [p["a"], p["b"]]:
				_paint(u, -1)
			for t in p["tags"]:
				(t as Node).queue_free()
	for w in want:
		var ua: Dictionary = units.get(int(w["a"]), {})
		var ub: Dictionary = units.get(int(w["b"]), {})
		if ua.is_empty() or ub.is_empty() or swapped(ua) or swapped(ub):
			continue
		var p2: Dictionary = {"a": ua, "b": ub, "t": float(w["t"]), "tags": []}
		pairs.append(p2)
		for u in [ua, ub]:
			var tag := Label3D.new()
			tag.font = a.font
			tag.font_size = 46
			tag.pixel_size = 0.0085
			tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			tag.no_depth_test = true
			tag.outline_size = 12
			tag.outline_modulate = Color(0.06, 0.05, 0.14)
			tag.render_priority = 3
			a.add_child(tag)
			p2["tags"].append(tag)
	for p in pairs:
		for u in [p["a"], p["b"]]:
			_paint(u, team_of(u))
	# 我在开谁：镜头跟它，瞄准扇形挂到它身上
	var new_pb: Dictionary = units.get(mate, {}) if mate >= 0 else {}
	if not is_same(new_pb, pb):
		var fan_to: Node3D = (new_pb["node"] if not new_pb.is_empty() else a.chef["node"])
		if a.fan != null and is_instance_valid(a.fan) and fan_to != null:
			a.fan.reparent(fan_to, false)
		pb = new_pb
	_view(dt)


func net_event(d: Dictionary, units: Dictionary) -> void:
	var k: int = int(d.get("k", -1))
	var ua: Dictionary = units.get(int(d.get("a", 255)), {})
	var ub: Dictionary = units.get(int(d.get("b", 255)), {})
	match k:
		K.EV_PICK:
			a._sfx("coin")
			if not ua.is_empty():
				a._wave_ring(ua["pos"], SOUP_COL, 1.3)
				if is_same(ua, a.chef):
					a._pop(a.chef["pos"] + Vector3(0, 2.4, 0), "拿到换身汤！", SOUP_COL, false)
					a._say("拿到换身汤！点攻击泼向对手，泼中就和他换身 8 秒")
		K.EV_THROW:
			a._sfx("swing")
		K.EV_MISS:
			a._sfx("hit")
			if is_same(ua, a.chef):
				a._say("没泼中")
		K.EV_START:
			a._sfx_k("confirmation", -6.0)
			for u in [ua, ub]:
				if not u.is_empty():
					a._wave_ring(u["pos"], SOUP_COL, 1.6)
					a._fx_parts("spark", (u["pos"] as Vector3) + Vector3(0.0, 1.0, 0.0), 10, 6.0, 0.6, 0.4, -4.0, 180.0, 0.3)
			if is_same(ua, a.chef) or is_same(ub, a.chef):
				var o: Dictionary = ub if is_same(ua, a.chef) else ua
				a._say(("泼中了！你在开 %s 的身体，8 秒" if is_same(ua, a.chef) else "被泼中了！你在开 %s 的身体，8 秒") % String(o.get("name", "?")))
				a._big_banner("换身！", SOUP_COL, 170.0, 96)
			elif not ua.is_empty() and not ub.is_empty():
				a._say("%s 和 %s 换身了！" % [String(ua.get("name", "?")), String(ub.get("name", "?"))])
		K.EV_END:
			if is_same(ua, a.chef) or is_same(ub, a.chef):
				a._say("时间到，换回来了！")
			for u in [ua, ub]:
				if not u.is_empty():
					a._wave_ring(u["pos"], Color(1, 1, 1, 0.9), 1.2)
