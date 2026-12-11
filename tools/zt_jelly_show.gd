extends SceneTree
# 果冻身体近景展示 / 自查：用战斗里同一份 scripts/zt_jelly.gd 和 zt_jelly_bones.gd，把三个捏角色放在近镜头下按固定剧本挨打。
#   godot --write-movie out.avi --fixed-fps 30 --resolution 1280x720 --script res://tools/zt_jelly_show.gd -- [--slow=0.5] [--side]
# 剧本：A 连挨 4 下 → 第 4 下被打瘫弹飞撞墙、躺下、弹起来；B 挨一记重击 → 空翻飞出去撞倒 C（果冻保龄球）；最后三人各挨一下轻击看弹动。
# 这里的"假战场"只提供 zt_jelly.gd 用到的几个接口（墙、音效、血量），镜头和地面是测试用的，不是游戏画面。

class FakeArena extends Node3D:
	var clock: float = 0.0
	var chef: Dictionary = {}
	var bots: Array = []
	var atk_src: Dictionary = {}
	var BOT_HP: float = 120.0
	var demo: bool = true
	var brew = null
	var stew = null
	var atk_buf: float = 0.0
	var mode: String = "cheese"
	var ball_holder: Dictionary = {}
	var players: Array = []
	var jelly = null
	var half: Vector2 = Vector2(4.6, 3.0)

	func _push_out(p: Vector3, r: float) -> Vector3:
		return Vector3(clampf(p.x, -half.x + r, half.x - r), p.y, clampf(p.z, -half.y + r, half.y - r))

	func _sfx_k(group: String, db: float = 0.0) -> void:
		var list: Array = []
		for suf in ["_000", "_001", "_002", "_003", "_004"]:
			var kp: String = "res://assets/zt/sfx/k/" + group + suf + ".ogg"
			if ResourceLoader.exists(kp):
				list.append(load(kp))
		if list.is_empty():
			return
		for pl in players:
			if not pl.playing:
				pl.stream = list[randi() % list.size()]
				pl.volume_db = db
				pl.pitch_scale = randf_range(0.94, 1.08)
				pl.play()
				return

	func _fx_parts(_n: String, _at: Vector3, _c: int, _s: float, _z: float, _l: float, _g: float, _sp: float, _r: float) -> void:
		pass

	func _fat_size(_d: Dictionary, _dt: float) -> Vector3:
		return Vector3.ONE

	func _chef_hurt(dmg: float) -> void:
		pass

	func _bot_hurt(u: Dictionary, dmg: float, push: Vector3, by_chef: bool) -> void:
		u["hp"] = float(u["hp"]) - dmg
		jelly.hit(u, dmg, push, by_chef, false)


var ar: FakeArena
var units: Array = []
var t: float = 0.0
var script_i: int = 0
var timeline: Array = []
var frames: int = 0


func _unit(cfg: Dictionary, nm: String, at: Vector3, yaw: float, team: int) -> Dictionary:
	var holder := Node3D.new()
	ar.add_child(holder)
	var turn := Node3D.new()
	holder.add_child(turn)
	var def: Dictionary = ZtCC.make_def(cfg, nm) if not cfg.has("glb") else {}
	var inst: Node3D = ZtHero.spawn(def) if not cfg.has("glb") else load(String(cfg["glb"])).instantiate()
	turn.add_child(inst)
	# 和战斗里一样的高度：C3_HERO_H 2.3 × 0.94 × fit_k
	var aabb := AABB()
	var first := true
	for mn in inst.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = mn
		if mi.get_parent() is BoneAttachment3D:
			continue
		var bb: AABB = mi.global_transform * mi.get_aabb() if mi.is_inside_tree() else mi.get_aabb()
		aabb = bb if first else aabb.merge(bb)
		first = false
	var h: float = maxf(0.1, aabb.size.y)
	inst.scale = Vector3.ONE * (2.3 * 0.94 * float(def.get("fit_k", 1.0)) / h)
	var an: AnimationPlayer = inst.find_child("AnimationPlayer", true, false)
	if an != null and an.has_animation("idle"):
		an.get_animation("idle").loop_mode = Animation.LOOP_LINEAR
		an.play("idle")
	holder.position = at
	turn.rotation.y = yaw
	var u: Dictionary = {"node": holder, "turn": turn, "inst": inst, "anim": an, "pos": at, "yaw": yaw, "team": team, "name": nm, "hp": 120.0, "down": 0.0, "push": Vector3.ZERO}
	if cfg.has("rat"):
		u.erase("team")
		u["max"] = 120.0
		u["dead"] = false
		inst.scale *= 0.8 / (2.3 * 0.94)   # 老鼠身高 RAT_V2_H 0.8
	ar.bots.append(u)
	return u


func _initialize() -> void:
	var slow: float = 1.0
	var side: bool = false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--slow="):
			slow = float(a.substr(7))
		elif a == "--side":
			side = true
	Engine.time_scale = slow
	ar = FakeArena.new()
	root.add_child(ar)
	for i in 6:
		var pl := AudioStreamPlayer.new()
		ar.add_child(pl)
		ar.players.append(pl)
	ar.jelly = load("res://scripts/zt_jelly.gd").new(ar)
	var we := WorldEnvironment.new()
	var en := Environment.new()
	en.background_mode = Environment.BG_COLOR
	en.background_color = Color(0.55, 0.72, 0.95)
	en.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	en.ambient_light_color = Color(0.58, 0.66, 0.94)
	en.ambient_light_energy = 0.8
	we.environment = en
	ar.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55.0, -30.0, 0.0)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	ar.add_child(sun)
	var fl := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(ar.half.x * 2.0, ar.half.y * 2.0)
	fl.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.93, 0.86, 0.74)
	fl.material_override = fm
	ar.add_child(fl)
	# 四面矮墙（看撞墙反弹）
	for w in [[Vector3(0, 0.3, -ar.half.y - 0.15), Vector3(ar.half.x * 2.0 + 0.6, 0.6, 0.3)], [Vector3(0, 0.3, ar.half.y + 0.15), Vector3(ar.half.x * 2.0 + 0.6, 0.6, 0.3)],
			[Vector3(-ar.half.x - 0.15, 0.3, 0), Vector3(0.3, 0.6, ar.half.y * 2.0)], [Vector3(ar.half.x + 0.15, 0.3, 0), Vector3(0.3, 0.6, ar.half.y * 2.0)]]:
		var wm := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = w[1]
		wm.mesh = bm
		var wmat := StandardMaterial3D.new()
		wmat.albedo_color = Color(0.36, 0.62, 0.70)
		wm.material_override = wmat
		wm.position = w[0]
		ar.add_child(wm)
	var cam := Camera3D.new()
	cam.fov = 34.0
	if side:
		cam.position = Vector3(-0.6, 1.7, 7.4)
		cam.rotation_degrees.x = -8.0
		cam.fov = 40.0
	else:
		cam.position = Vector3(0.0, 8.6, 6.2)
		cam.rotation_degrees.x = -55.0   # 和战斗镜头同一个俯角
	ar.add_child(cam)
	cam.current = true
	var P: Array = ZtCC.PRESETS
	var ca: Dictionary = P[0][1]
	var cb: Dictionary = P[11][1]
	var cc: Dictionary = P[4][1]
	if OS.get_cmdline_user_args().has("--mix"):
		# 其他骨架：厨房小队（自建骨架）、Mixamo 英雄、TRELLIS 绑骨英雄
		ca = {"glb": "res://assets/zt/bots/cat.glb"}
		cb = {"glb": "res://assets/zt/heroes/wine_cannon/wine_cannon.glb"}
		cc = {"glb": "res://assets/zt/bots/king.glb"}
	if OS.get_cmdline_user_args().has("--rat"):
		# 守卫战的四脚老鼠（看翻肚皮）：A、B、C 全换成老鼠
		ca = {"glb": "res://assets/zt/c3_rat_v2.glb", "rat": true}
		cb = ca
		cc = ca
	var a := _unit(ca, "A", Vector3(-1.6, 0, 0.3), PI * 0.5, 1)
	var b := _unit(cb, "B", Vector3(1.2, 0, -0.6), -PI * 0.5, 1)
	var c := _unit(cc, "C", Vector3(3.1, 0, -0.9), -PI * 0.5, 1)
	units = [a, b, c]
	var L := Vector3(-1, 0, 0)
	var R := Vector3(1, 0, 0)
	timeline = [
		[0.8, a, 26.0, L], [1.25, a, 26.0, L], [1.7, a, 26.0, L], [2.15, a, 26.0, L],   # A 连挨 4 下：第 4 下打瘫
		[5.4, b, 60.0, R],                                                              # B 一记重击：空翻撞到 C
		[8.6, a, 20.0, R], [8.9, b, 20.0, L], [9.2, c, 20.0, L],                         # 三人各挨一下轻击
	]


func _process(dt: float) -> bool:
	frames += 1
	# 自动加载的启动画面 / 过场层（ZtFade 等）会盖住画面：全部藏起来
	for ch in root.get_children():
		if ch != ar and ch is CanvasLayer:
			(ch as CanvasLayer).visible = false
		elif ch != ar and ch.get_class() == "CanvasLayer":
			ch.set("visible", false)
		for g in ch.get_children():
			if g is CanvasLayer:
				(g as CanvasLayer).visible = false
	t += dt
	ar.clock = t
	while script_i < timeline.size() and t >= float(timeline[script_i][0]):
		var e: Array = timeline[script_i]
		script_i += 1
		ar._sfx_k("impactPunch_medium", -10.0)
		ar._bot_hurt(e[1], float(e[2]), e[3] * 4.0, true)
		print("ZTSHOW hit ", e[1]["name"], " dmg=", e[2], " t=", snappedf(t, 0.01), " stacks=", ar.jelly.stacks(e[1]), " flop=", ar.jelly.flopping(e[1]))
	for u in units:
		if not ar.jelly.frame(u, dt):
			(u["node"] as Node3D).position = u["pos"]
			(u["turn"] as Node3D).rotation = Vector3(0, float(u["yaw"]), 0)
			(u["turn"] as Node3D).scale = ar.jelly.body_scale(u, dt)
			var an: AnimationPlayer = u["anim"]
			if an != null and String(an.current_animation) != "idle" and not an.is_playing():
				an.play("idle", 0.2)
	if t > 11.0:
		var JB = load("res://scripts/zt_jelly_bones.gd")
		print("ZTSHOW cost per character per frame us=", snappedf(float(JB.prof_us) / maxf(1.0, float(JB.prof_n)), 0.1), " n=", JB.prof_n)
		for u in units:
			var m = u.get("jb")
			print("ZTSHOW peak ", u["name"], " deg=", snappedf(m.peak, 0.1) if m != null else -1.0, " bones=", m.bone_count() if m != null else -1)
		return true
	return false
