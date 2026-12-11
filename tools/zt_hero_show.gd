extends SceneTree
# 英雄展示录像：大厅专属动作 → 待机 → 走 → 跑 → 攻击（酒瓶弹道）→ 受击 → 倒地 → 欢呼。灯光照搬战斗场景。
# 录像：godot --path . --write-movie out.avi --fixed-fps 30 --script res://tools/zt_hero_show.gd -- --hero=res://assets/zt/heroes/wine_cannon/hero.json
# 另外打印走/跑的脚底打滑测量（ZTSLIDE 行）
const ZtHeroC = preload("res://assets/zt/heroes/zt_hero.gd")
var def: Dictionary
var inst: Node3D
var holder: Node3D
var an: AnimationPlayer
var sk: Skeleton3D
var cam: Camera3D
var world: Node3D
var t := 0.0
var frame := 0
var segs: Array = []
var seg_i := -1
var seg_t := 0.0
var label: Label
var scale_m := 2.2
var speeds := {}
var bottles: Array = []
var fired := false
var shots := 0
var players := {}
var slide := {}
var foot_prev := {}
var dt := 1.0 / 30.0


func _initialize() -> void:
	var hp := "res://assets/zt/heroes/wine_cannon/hero.json"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--hero="): hp = a.substr(7)
	def = ZtHeroC.load_def(hp)
	world = Node3D.new(); root.add_child(world)
	var env := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.98, 0.90, 0.78)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.58, 0.66, 0.94); e.ambient_light_energy = 0.40
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR; e.tonemap_exposure = 0.94
	e.adjustment_enabled = true; e.adjustment_saturation = 1.22; e.adjustment_contrast = 1.06
	env.environment = e; world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.transform = Transform3D(Basis.looking_at(Vector3(0.52, -0.80, -0.24).normalized(), Vector3.UP), Vector3.ZERO)
	sun.light_color = Color(1.0, 0.93, 0.82); sun.light_energy = 1.02; sun.shadow_enabled = true; sun.shadow_opacity = 0.62; sun.shadow_blur = 2.4
	world.add_child(sun)
	# 地面：用战斗场景的地砖贴图（若有），否则纯色
	var fl := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(60, 60); fl.mesh = pm
	var fm := StandardMaterial3D.new(); fm.albedo_color = Color(0.93, 0.86, 0.74) * 0.78
	for tp in ["res://assets/zt/tile_floor.png", "res://assets/zt/floor_tile.png"]:
		if ResourceLoader.exists(tp):
			fm.albedo_texture = load(tp); fm.uv1_scale = Vector3(30, 30, 1); fm.albedo_color = Color(0.78, 0.78, 0.78)
	fl.material_override = fm; world.add_child(fl)
	# 地面格线，走跑时能看出移动
	for i in range(-30, 31, 2):
		for dirx in [true, false]:
			var ln := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(60, 0.004, 0.03) if dirx else Vector3(0.03, 0.004, 60); ln.mesh = bm
			var lm := StandardMaterial3D.new(); lm.albedo_color = Color(0.80, 0.72, 0.62); ln.material_override = lm
			ln.position = Vector3(0, 0.002, i) if dirx else Vector3(i, 0.002, 0); world.add_child(ln)
	holder = Node3D.new(); world.add_child(holder)
	inst = ZtHeroC.spawn(def)
	holder.add_child(inst)
	inst.scale = Vector3.ONE * scale_m / float(def.get("height_m", 1.0))
	an = inst.find_child("AnimationPlayer", true, false)
	sk = inst.find_child("Skeleton3D", true, false)
	# 落地圆影
	var sh := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 0.55; cm.bottom_radius = 0.55; cm.height = 0.01; sh.mesh = cm
	var smat := StandardMaterial3D.new(); smat.albedo_color = Color(0, 0, 0, 0.22); smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sh.material_override = smat; sh.position.y = 0.01; holder.add_child(sh)
	cam = Camera3D.new(); cam.fov = 34; world.add_child(cam); cam.current = true
	var ui := CanvasLayer.new(); world.add_child(ui)
	label = Label.new(); label.position = Vector2(40, 30); label.add_theme_font_size_override("font_size", 44)
	if ResourceLoader.exists("res://assets/fonts/ZCOOLKuaiLe-Regular.ttf"): label.add_theme_font_override("font", load("res://assets/fonts/ZCOOLKuaiLe-Regular.ttf"))
	label.add_theme_color_override("font_outline_color", Color.BLACK); label.add_theme_constant_override("outline_size", 10)
	ui.add_child(label)
	var sfx := {"fire": "res://assets/zt/sfx/sfx_boom.wav", "hit": "res://assets/zt/sfx/sfx_hit.wav", "pop": "res://assets/zt/sfx/k/impactPunch_medium_000.ogg", "win": "res://assets/zt/sfx/sfx_win.wav"}
	for k in sfx:
		var p := AudioStreamPlayer.new(); p.stream = load(sfx[k]) if ResourceLoader.exists(sfx[k]) else null; p.volume_db = -6.0; world.add_child(p); players[k] = p
	for nm in ["walk", "run"]:
		speeds[nm] = _measure(String(def["anims"][nm]))
	print("ZTSPEED ", speeds)
	var A: Dictionary = def["anims"]
	var lob_len: float = an.get_animation(A["lobby"]).length if an.has_animation(A["lobby"]) else 4.0
	segs = [
		["大厅专属动作", "lobby", lob_len * 2.0, A["lobby"], 0.0],
		["待机", "game", 2.2, A["idle"], 0.0],
		["走", "game", 3.0, A["walk"], speeds["walk"]],
		["跑", "game", 3.0, A["run"], speeds["run"]],
		["攻击：" + String(def.get("attack_label", "普攻")), "game", 2.6, A["attack"], 0.0],
		["受击", "game", 1.6, A["hit"], 0.0],
		["倒地", "game", 2.0, A["die"], 0.0],
		["欢呼", "game", 3.2, A["cheer"], 0.0],
		["大厅专属动作（近景）", "lobby_close", lob_len, A["lobby"], 0.0],
	]


func _contact(bone_pref: String) -> Vector3:
	# 这只脚最低的点（脚踝或脚尖），骨骼空间
	var side := "Left" if bone_pref == ".l" else "Right"
	var bf := sk.find_bone("foot" + bone_pref)
	if bf < 0: bf = sk.find_bone("mixamorig_" + side + "Foot")
	if bf < 0: bf = sk.find_bone("mixamorig_Foot" + bone_pref.to_upper())   # Blender 绑的甜品英雄：mixamorig_Foot.L
	var bt := sk.find_bone("toes" + bone_pref)
	if bt < 0: bt = sk.find_bone("mixamorig_" + side + "ToeBase")
	if bt < 0: bt = sk.find_bone("mixamorig_ToeBase" + bone_pref.to_upper())
	if bf < 0 or bt < 0: return Vector3.ZERO
	var xf := Transform3D.IDENTITY
	var nd: Node = sk
	while nd != null and nd != inst:
		if nd is Node3D: xf = (nd as Node3D).transform * xf
		nd = nd.get_parent()
	var p1: Vector3 = xf * sk.get_bone_global_pose(bf).origin
	var p2: Vector3 = xf * sk.get_bone_global_pose(bt).origin
	return p1 if p1.y < p2.y else p2


func _measure(nm: String) -> float:
	# 每一帧最低的那只脚算着地，它向后移动的平均速度 = 不打滑所需的前进速度（米/秒，已含缩放）
	if not an.has_animation(nm): return 0.0
	var a := an.get_animation(nm); an.play(nm)
	var N := 96
	var pts: Array = []
	for i in N + 1:
		an.seek(a.length * i / float(N), true); sk.force_update_all_bone_transforms()
		pts.append([_contact(".l"), _contact(".r")])
	# 着地脚 = 这一刻向后蹬得最快的那只脚（看脚踝或脚尖里较低的点）
	var back := 0.0
	for i in N:
		var d0: float = pts[i][0].z - pts[i + 1][0].z
		var d1: float = pts[i][1].z - pts[i + 1][1].z
		back += maxf(0.0, maxf(d0, d1))
	an.stop()
	return back / a.length * inst.scale.x


func _play(nm: String, blend := 0.12) -> void:
	if an.has_animation(nm): an.play(nm, blend)


func _process(delta: float) -> bool:
	frame += 1
	# 全局过场层（启动画面、背景音乐）会盖住画面，这个工具里直接去掉
	var zf: Node = root.get_node_or_null("ZtFade")
	if zf != null: zf.queue_free()
	if frame < 3: return false
	t += dt; seg_t += dt
	if seg_i < 0 or seg_t >= float(segs[seg_i][2]):
		seg_i += 1; seg_t = 0.0; fired = false; shots = 0
		if seg_i >= segs.size():
			_report(); return true
		var s: Array = segs[seg_i]
		label.text = String(def.get("name", "")) + " · " + String(s[0])
		var nm: String = s[3]
		if an.has_animation(nm):
			var a := an.get_animation(nm)
			a.loop_mode = Animation.LOOP_LINEAR if nm in [def["anims"]["idle"], def["anims"]["walk"], def["anims"]["run"], def["anims"]["lobby"], def["anims"]["cheer"]] else Animation.LOOP_NONE
		_play(nm, 0.15)
		if s[1] == "lobby" or s[1] == "lobby_close":
			holder.rotation.y = deg_to_rad(float(def.get("lobby_yaw_deg", 0.0)))
		else:
			holder.rotation.y = PI * 0.5
		if s[3] == def["anims"]["cheer"]: players["win"].play()
		if s[3] == def["anims"]["hit"]: players["hit"].play(); _flash()
	var s: Array = segs[seg_i]
	# 移动
	var v: float = float(s[4])
	if v > 0.0:
		holder.position.x += v * dt
		if holder.position.x > 9.0: holder.position.x = -9.0
		_slide_sample(String(s[3]))
	# 攻击：每 0.85 秒一发
	if s[3] == def["anims"]["attack"]:
		var k := int(seg_t / 0.85)
		if k >= shots:
			shots = k + 1; _play(String(s[3]), 0.05); an.seek(0.0, true); fired = false
		if not fired and fmod(seg_t, 0.85) >= float(def.get("attack_fire_s", 0.12)):
			fired = true; _fire()
	if s[3] == def["anims"]["hit"] and seg_t > 0.8 and seg_t - dt <= 0.8:
		_play(String(s[3]), 0.05); an.seek(0.0, true); players["hit"].play(); _flash()
	_bottles()
	# 镜头
	var c: Vector3 = holder.position
	if s[1] == "game":
		cam.fov = 34; cam.look_at_from_position(c + Vector3(0, 5.0, 3.7), c + Vector3(0, 0.8, 0), Vector3.UP)
	elif s[1] == "lobby":
		cam.fov = 30; cam.look_at_from_position(c + Vector3(0, 1.6, 6.2), c + Vector3(0, 1.15, 0), Vector3.UP)
	else:
		cam.fov = 28; cam.look_at_from_position(c + Vector3(0, 1.8, 5.0), c + Vector3(0, 1.45, 0), Vector3.UP)
	return false


func _flash() -> void:
	ZtHeroC.set_flash(inst, 0.7)
	var tw := create_tween(); tw.tween_method(func(x): ZtHeroC.set_flash(inst, x), 0.7, 0.0, 0.18)


func _fire() -> void:
	var p: Dictionary = def.get("projectile", {})
	if not p.has("model") or not ResourceLoader.exists(String(p["model"])): return
	var ps: PackedScene = load(String(p["model"]))
	if ps == null: return
	var b: Node3D = ps.instantiate(); world.add_child(b)
	ZtHeroC.apply_toon(b, {})
	var from: Vector3 = ZtHeroC.muzzle(inst, def)
	b.global_position = from
	b.scale = Vector3.ONE * float(p.get("size_m", 0.6)) / 0.28
	var dir := Vector3(sin(holder.rotation.y), 0, cos(holder.rotation.y))
	bottles.append({"n": b, "p0": from, "dir": dir, "d": 0.0, "range": float(p.get("range", 7.0)), "v": float(p.get("speed", 13.0)), "h": float(p.get("arc_h", 0.5)), "spin": float(p.get("spin_deg", 900.0))})
	players["fire"].pitch_scale = randf_range(1.15, 1.3); players["fire"].volume_db = -9.0; players["fire"].play()
	_puff(from, 1.2, Color(1.0, 0.92, 0.6, 0.9), "smoke_07")


func _bottles() -> void:
	for bo in bottles.duplicate():
		bo["d"] = float(bo["d"]) + float(bo["v"]) * dt
		var x: float = float(bo["d"]) / float(bo["range"])
		var pos: Vector3 = bo["p0"] + bo["dir"] * float(bo["d"]) + Vector3(0, 4.0 * float(bo["h"]) * x * (1.0 - x) - x * (bo["p0"].y - 0.3), 0)
		var n: Node3D = bo["n"]; n.global_position = pos
		n.rotation = Vector3(0, atan2(bo["dir"].x, bo["dir"].z), 0); n.rotate_object_local(Vector3.RIGHT, PI * 0.5 + deg_to_rad(float(bo["spin"])) * float(bo["d"]) / float(bo["v"]))
		if x >= 1.0:
			_puff(pos, 1.8, Color(1.0, 0.85, 0.4, 0.95), "star_06"); _puff(pos, 2.2, Color(1, 1, 1, 0.8), "smoke_07")
			players["pop"].play(); n.queue_free(); bottles.erase(bo)


func _puff(at: Vector3, size: float, col: Color, tex: String) -> void:
	var path := "res://assets/zt/fx/kp/" + tex + ".png"
	if not ResourceLoader.exists(path): return
	var mi := MeshInstance3D.new(); var q := QuadMesh.new(); q.size = Vector2(size, size); mi.mesh = q
	var m := StandardMaterial3D.new(); m.albedo_texture = load(path); m.albedo_color = col
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mi.material_override = m; world.add_child(mi); mi.global_position = at; mi.scale = Vector3.ONE * 0.4
	var tw := create_tween(); tw.set_parallel(true)
	tw.tween_property(mi, "scale", Vector3.ONE * 1.3, 0.3)
	tw.tween_property(m, "albedo_color:a", 0.0, 0.3)
	tw.chain().tween_callback(mi.queue_free)


var prev_c: Array = []
var prev_w: Array = []
func _slide_sample(nm: String) -> void:
	# 打滑：每帧向后蹬得最快的那只脚（着地脚）在世界里的水平移动速度，理想为 0
	var c := [_contact(".l"), _contact(".r")]
	var w := [inst.global_transform * c[0], inst.global_transform * c[1]]
	if prev_c.size() == 2 and foot_prev.get("nm", "") == nm:
		var d0: float = prev_c[0].z - c[0].z
		var d1: float = prev_c[1].z - c[1].z
		var k: int = 0 if d0 >= d1 else 1
		var hv := Vector2(w[k].x - prev_w[k].x, w[k].z - prev_w[k].z).length() / dt
		if hv < 20.0:   # 走出画面后整体传送回左边的那一帧不算
			slide[nm + "_sum"] = float(slide.get(nm + "_sum", 0.0)) + hv
			slide[nm + "_n"] = int(slide.get(nm + "_n", 0)) + 1
	prev_c = c; prev_w = w; foot_prev["nm"] = nm


func _report() -> void:
	for nm in ["walk", "run"]:
		var an_name: String = def["anims"][nm]
		var n: int = int(slide.get(an_name + "_n", 0))
		if n > 0:
			var avg: float = float(slide[an_name + "_sum"]) / n
			print("ZTSLIDE ", nm, " speed=", snappedf(speeds[nm], 0.01), " planted_foot_avg=", snappedf(avg, 0.01), " m/s ratio=", snappedf(avg / maxf(0.01, speeds[nm]), 0.01))
