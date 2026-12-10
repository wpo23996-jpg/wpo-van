extends Node3D
# 3v3 联机：手机端画面。只负责“显示”和“读操作”，不参与任何计算。
# 角色用正式机甲主厨 assets/zt/hero_chef_v2.glb（第一阶段 6 人都用它，蓝队/红队用脚下光圈和血条颜色区分）。
# 镜头参数沿用项目红线：俯角 -55°、fov 34、平滑跟随；曝光 0.94、关闭泛光、环境光 Color(0.58, 0.66, 0.94)。

const R = preload("res://scripts/pvp/pvp_rules.gd")
const A: String = "res://assets/zt/"
const HERO_FILE: String = "hero_chef_v2.glb"
const HERO_H: float = 2.4
const TEAM_COL: Array = [Color(0.25, 0.7, 1.0), Color(1.0, 0.35, 0.3)]
const CAM_PITCH: float = -55.0
const CAM_DIST: float = 18.0

var cam: Camera3D
var cam_at: Vector3 = Vector3.ZERO
var me_slot: int = -1
var units: Dictionary = {}       # slot -> {holder, turn, anim, bar, last_atk, last_hp, down, flash}
var hud: Control
var lbl_top: Label
var lbl_net: Label
var lbl_banner: Label
var lbl_ammo: Label
var floaters: Array = []
var shake: float = 0.0
var banner_t: float = 0.0
var touch_move: Vector2 = Vector2.ZERO
var touch_id: int = -1
var touch_origin: Vector2 = Vector2.ZERO
var atk_pressed: bool = false
var font: Font
var self_like_others: bool = false   # 录屏对照组：自己的角色也按服务器结果显示


func _ready() -> void:
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray(["PingFang SC", "Noto Sans CJK SC", "Microsoft YaHei", "WenQuanYi Zen Hei", "sans-serif"])
	sf.font_weight = 900
	font = ZtLang.font()
	get_viewport().msaa_3d = Viewport.MSAA_2X
	_build_env()
	_build_map()
	_build_hud()


func _build_env() -> void:
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.36, 0.5, 0.86)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.58, 0.66, 0.94)
	e.ambient_light_energy = 0.9
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_exposure = 0.94
	e.glow_enabled = false
	we.environment = e
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-58.0, -32.0, 0.0)
	sun.light_energy = 1.25
	sun.light_color = Color(1.0, 0.95, 0.86)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 40.0
	add_child(sun)
	cam = Camera3D.new()
	cam.fov = 34.0
	cam.current = true
	add_child(cam)


func _tile_tex() -> ImageTexture:
	# 奶油色地砖 + 浅蓝花砖的棋盘格（一砖一米）
	var img := Image.create(64, 64, false, Image.FORMAT_RGB8)
	for y in 64:
		for x in 64:
			var grout: bool = (x % 32) < 1 or (y % 32) < 1
			var blue: bool = ((x / 32) + (y / 32)) % 2 == 1
			var c: Color = Color(0.93, 0.88, 0.78) if not blue else Color(0.68, 0.82, 0.95)
			if grout:
				c = Color(0.8, 0.74, 0.66)
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _mat(col: Color, rough: float = 0.7) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	return m


func _box(size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	add_child(mi)
	return mi


func _build_map() -> void:
	var fl := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(R.HALF_W * 2.0, R.HALF_D * 2.0)
	fl.mesh = pm
	var fm := _mat(Color.WHITE, 0.85)
	fm.albedo_texture = _tile_tex()
	fm.uv1_scale = Vector3(R.HALF_W, R.HALF_D, 1.0)
	fm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	fl.material_override = fm
	add_child(fl)
	# 四周厨房边墙：浅蓝柜门 + 暖橙台面（红线要求地图不能浮在虚空里）
	var door := _mat(Color(0.55, 0.78, 0.95), 0.6)
	var top := _mat(Color(1.0, 0.62, 0.28), 0.5)
	var w: float = R.HALF_W * 2.0 + 3.0
	var d: float = R.HALF_D * 2.0 + 3.0
	for side in [-1.0, 1.0]:
		_box(Vector3(w, 1.0, 1.5), Vector3(0, 0.5, side * (R.HALF_D + 0.75)), door)
		_box(Vector3(w + 0.2, 0.18, 1.7), Vector3(0, 1.09, side * (R.HALF_D + 0.75)), top)
		_box(Vector3(1.5, 1.0, d), Vector3(side * (R.HALF_W + 0.75), 0.5, 0), door)
		_box(Vector3(1.7, 0.18, d + 0.2), Vector3(side * (R.HALF_W + 0.75), 1.09, 0), top)
	var under := _box(Vector3(w + 8.0, 0.1, d + 8.0), Vector3(0, -0.06, 0), _mat(Color(0.32, 0.4, 0.62), 0.9))
	under.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# 出生区地面色块
	for t in 2:
		var pad := MeshInstance3D.new()
		var pp := PlaneMesh.new()
		pp.size = Vector2(R.CELL, R.ROWS * R.CELL)
		pad.mesh = pp
		var pmat := _mat(TEAM_COL[t], 0.9)
		pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		pmat.albedo_color.a = 0.22
		pad.material_override = pmat
		pad.position = Vector3((-1.0 if t == 0 else 1.0) * (R.HALF_W - R.CELL * 0.5), 0.02, 0)
		add_child(pad)
	for c in R.solid_cells():
		var kind: String = R.solid_cells()[c]
		var p: Vector3 = R.cell_center(c)
		if kind == "I":
			_model("block_island.glb", p, Vector3(R.CELL * 0.98, 0.95, R.CELL * 0.98), _box_fallback(Vector3(1.9, 0.95, 1.9), Color(1.0, 0.62, 0.28)))
		elif kind == "C":
			_model("block_crate.glb", p, Vector3(1.5, 1.5, 1.5), _box_fallback(Vector3(1.5, 1.5, 1.5), Color(0.75, 0.5, 0.3)))
		elif kind == "P":
			_model("soup_pot.glb", p, Vector3(0.0, 1.6, 0.0), _box_fallback(Vector3(1.6, 1.4, 1.6), Color(1.0, 0.8, 0.3)))


func _box_fallback(size: Vector3, col: Color) -> Array:
	return [size, col]


func _tree_box(n: Node, xf: Transform3D, acc: Array) -> void:
	var t: Transform3D = xf
	if n is Node3D:
		t = xf * (n as Node3D).transform
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		var b: AABB = t * (n as MeshInstance3D).get_aabb()
		if bool(acc[1]):
			acc[0] = (acc[0] as AABB).merge(b)
		else:
			acc[0] = b
			acc[1] = true
	for ch in n.get_children():
		_tree_box(ch, t, acc)


func _model(file: String, at: Vector3, size: Vector3, fallback: Array) -> void:
	if not ResourceLoader.exists(A + file):
		var mi := _box(fallback[0], at + Vector3(0, (fallback[0] as Vector3).y * 0.5, 0), _mat(fallback[1]))
		mi.name = "fallback"
		return
	var m: Node3D = (load(A + file) as PackedScene).instantiate()
	var piv := Node3D.new()
	piv.position = at
	add_child(piv)
	piv.add_child(m)
	var acc: Array = [AABB(), false]
	_tree_box(m, Transform3D.IDENTITY, acc)
	var box: AABB = acc[0]
	var ky: float = size.y / maxf(box.size.y, 0.001)
	var sc := Vector3(size.x / maxf(box.size.x, 0.001) if size.x > 0.0 else ky, ky, size.z / maxf(box.size.z, 0.001) if size.z > 0.0 else ky)
	var cc: Vector3 = box.get_center()
	m.scale = sc
	m.position = Vector3(-cc.x * sc.x, -box.position.y * sc.y, -cc.z * sc.z)


func _ring(col: Color, radius: float) -> MeshInstance3D:
	var r := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = radius - 0.1
	tm.outer_radius = radius
	r.mesh = tm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = col
	r.material_override = m
	r.position.y = 0.05
	r.scale = Vector3(1, 0.3, 1)
	r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return r


func setup(slot: int) -> void:
	me_slot = slot
	for s in 6:
		_make_unit(s)
	var p: Vector3 = R.spawn_pos(slot)
	cam_at = p


func _make_unit(s: int) -> void:
	var holder := Node3D.new()
	add_child(holder)
	var turn := Node3D.new()
	holder.add_child(turn)
	var inst: Node3D = (load(A + HERO_FILE) as PackedScene).instantiate()
	turn.add_child(inst)
	var acc: Array = [AABB(), false]
	_tree_box(inst, Transform3D.IDENTITY, acc)
	var box: AABB = acc[0]
	inst.scale = Vector3.ONE * (HERO_H / maxf(box.end.y, 0.01))
	var anim: AnimationPlayer = inst.find_child("AnimationPlayer", true, false)
	if anim != null:
		for an in anim.get_animation_list():
			anim.get_animation(an).loop_mode = Animation.LOOP_LINEAR if (an == "walk" or an == "idle" or an == "run") else Animation.LOOP_NONE
		anim.play("idle")
	var t: int = R.team_of(s)
	holder.add_child(_ring(TEAM_COL[t], 0.85 if s == me_slot else 0.7))
	if s == me_slot:
		holder.add_child(_ring(Color(1, 1, 1), 1.0))
	units[s] = {"holder": holder, "turn": turn, "anim": anim, "last_atk": -1, "last_hp": R.HP_MAX, "down": false, "atk_t": 0.0, "hit_t": 0.0, "inst": inst}


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Control.new()
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(hud)
	hud.draw.connect(_draw_hud)
	lbl_top = _label(30, Vector2(0, 10), HORIZONTAL_ALIGNMENT_CENTER)
	lbl_net = _label(18, Vector2(16, 12), HORIZONTAL_ALIGNMENT_LEFT)
	lbl_ammo = _label(20, Vector2(16, 0), HORIZONTAL_ALIGNMENT_LEFT)
	lbl_banner = _label(64, Vector2(0, 280), HORIZONTAL_ALIGNMENT_CENTER)
	lbl_banner.visible = false


func _label(size: int, pos: Vector2, al: int) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color(0.05, 0.08, 0.2))
	l.add_theme_constant_override("outline_size", 8)
	l.position = pos
	l.size = Vector2(1280, size + 16)
	l.horizontal_alignment = al
	hud.add_child(l)
	return l


func _screen(p: Vector3) -> Vector2:
	return cam.unproject_position(p)


func _draw_hud() -> void:
	for s in units:
		var u: Dictionary = units[s]
		if bool(u["down"]):
			continue
		var p: Vector2 = _screen((u["holder"] as Node3D).position + Vector3(0, HERO_H + 0.5, 0))
		var w: float = 70.0
		var frac: float = clampf(float(u["last_hp"]) / R.HP_MAX, 0.0, 1.0)
		hud.draw_rect(Rect2(p - Vector2(w * 0.5 + 2, 2), Vector2(w + 4, 12)), Color(0.05, 0.08, 0.2))
		hud.draw_rect(Rect2(p - Vector2(w * 0.5, 0), Vector2(w * frac, 8)), TEAM_COL[R.team_of(int(s))].lightened(0.2) if int(s) != me_slot else Color(0.35, 1.0, 0.45))
	for f in floaters:
		var sp: Vector2 = _screen(f["pos"])
		var a: float = clampf(float(f["t"]) / 0.9, 0.0, 1.0)
		hud.draw_string_outline(font, sp + Vector2(-20, -40.0 * (1.0 - a)), f["text"], HORIZONTAL_ALIGNMENT_CENTER, -1, int(f["size"]), 8, Color(0.1, 0.02, 0.02, a))
		hud.draw_string(font, sp + Vector2(-20, -40.0 * (1.0 - a)), f["text"], HORIZONTAL_ALIGNMENT_CENTER, -1, int(f["size"]), Color(f["col"].r, f["col"].g, f["col"].b, a))
	# 触屏：左半屏拖动是摇杆，右半屏点按是攻击
	if touch_id >= 0:
		hud.draw_circle(touch_origin, 70.0, Color(1, 1, 1, 0.15))
		hud.draw_circle(touch_origin + touch_move * 60.0, 30.0, Color(1, 1, 1, 0.5))


func read_input(me: Dictionary) -> Dictionary:
	var mv := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		mv.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		mv.x += 1.0
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		mv.y -= 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		mv.y += 1.0
	if touch_id >= 0:
		mv = touch_move
	if mv.length() > 1.0:
		mv = mv.normalized()
	var atk: bool = Input.is_physical_key_pressed(KEY_SPACE) or Input.is_physical_key_pressed(KEY_J) or atk_pressed
	atk_pressed = false
	var aim: float = float(me.get("yaw", 0.0))
	# 自动瞄准最近的敌人（画面上看到的位置）
	var best: float = 999.0
	var mp: Vector3 = me.get("pos", Vector3.ZERO)
	for s in units:
		if R.team_of(int(s)) == R.team_of(me_slot) or bool(units[s]["down"]):
			continue
		var tp: Vector3 = (units[s]["holder"] as Node3D).position
		var d: float = tp.distance_to(mp)
		if d < best and d < R.REACH + 2.0:
			best = d
			aim = atan2(tp.x - mp.x, tp.z - mp.z)
	return {"mx": mv.x, "mz": mv.y, "aim": aim, "atk": atk}


func _input(ev: InputEvent) -> void:
	if ev is InputEventScreenTouch:
		var t: InputEventScreenTouch = ev
		if t.pressed and t.position.x < 640.0 and touch_id < 0:
			touch_id = t.index
			touch_origin = t.position
			touch_move = Vector2.ZERO
		elif t.pressed and t.position.x >= 640.0:
			atk_pressed = true
		elif not t.pressed and t.index == touch_id:
			touch_id = -1
			touch_move = Vector2.ZERO
	elif ev is InputEventScreenDrag:
		var dr: InputEventScreenDrag = ev
		if dr.index == touch_id:
			touch_move = ((dr.position - touch_origin) / 60.0).limit_length(1.0)


func local_swing(slot: int, pos: Vector3, yaw: float) -> void:
	# 自己出手：本机立刻播挥锅动作和扇形刀光，不等服务器
	if units.has(slot):
		_play_attack(units[slot])
		units[slot]["last_atk"] = -2   # 让 frame() 不再重复播放这一下
	_slash(pos, yaw)


func _slash(pos: Vector3, yaw: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs: int = 12
	for i in segs:
		var a0: float = lerpf(-R.HALF_ARC, R.HALF_ARC, float(i) / float(segs))
		var a1: float = lerpf(-R.HALF_ARC, R.HALF_ARC, float(i + 1) / float(segs))
		var p0 := Vector3(sin(a0), 0, cos(a0))
		var p1 := Vector3(sin(a1), 0, cos(a1))
		for v in [p0 * R.REACH * 0.55, p1 * R.REACH * 0.55, p1 * R.REACH, p0 * R.REACH * 0.55, p1 * R.REACH, p0 * R.REACH]:
			st.add_vertex(v)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(1.0, 0.85, 0.3, 0.75)
	mi.material_override = m
	mi.position = pos + Vector3(0, 0.6, 0)
	mi.rotation.y = yaw
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var tw := create_tween()
	tw.tween_property(m, "albedo_color:a", 0.0, 0.22)
	tw.tween_callback(mi.queue_free)


func _play_attack(u: Dictionary) -> void:
	var an: AnimationPlayer = u["anim"]
	if an != null and an.has_animation("attack"):
		an.play("attack", 0.03)
		an.seek(0.0, true)
	u["atk_t"] = 0.45


func on_hit(att: int, vic: int, dmg: float, hp: float, mine: bool) -> void:
	if not units.has(vic):
		return
	var u: Dictionary = units[vic]
	u["hit_t"] = 0.18
	var p: Vector3 = (u["holder"] as Node3D).position + Vector3(0, HERO_H * 0.7, 0)
	floaters.append({"pos": p, "t": 0.9, "text": "-%d" % int(dmg), "size": 34 if mine else 24, "col": Color(1.0, 0.3, 0.25) if vic == me_slot else Color(1.0, 0.95, 0.7)})
	if mine:
		shake = 0.18
	var an: AnimationPlayer = u["anim"]
	if an != null and an.has_animation("hit") and float(u["atk_t"]) <= 0.0 and hp > 0.0:
		an.play("hit", 0.03)
	att = att


func on_ko(vic: int, by: int) -> void:
	if units.has(vic):
		var p: Vector3 = (units[vic]["holder"] as Node3D).position + Vector3(0, HERO_H, 0)
		floaters.append({"pos": p, "t": 1.2, "text": "K.O.", "size": 48, "col": Color(1.0, 0.85, 0.2)})
	if by == me_slot or vic == me_slot:
		shake = 0.3


func on_end(board: Dictionary, slot: int) -> void:
	var sc: Array = board["score"]
	var my_t: int = R.team_of(slot)
	var mine: int = int(sc[my_t])
	var theirs: int = int(sc[1 - my_t])
	lbl_banner.visible = true
	lbl_banner.text = ("VICTORY" if mine > theirs else ("DEFEAT" if mine < theirs else "DRAW")) + "\n%d : %d" % [mine, theirs]


func frame(dt: float, render: Dictionary, slot: int, info: Dictionary) -> void:
	for s in render:
		if not units.has(s):
			continue
		var rs: Dictionary = render[s]
		var u: Dictionary = units[s]
		var h: Node3D = u["holder"]
		h.position = rs["pos"]
		var turn: Node3D = u["turn"]
		turn.rotation.y = lerp_angle(turn.rotation.y, float(rs["yaw"]), 1.0 - exp(-dt * 18.0))
		var an: AnimationPlayer = u["anim"]
		var down: bool = bool(rs["down"])
		if down and not bool(u["down"]):
			if an != null and an.has_animation("die"):
				an.play("die", 0.05)
		elif not down and bool(u["down"]):
			if an != null:
				an.play("idle")
		u["down"] = down
		h.visible = true
		u["last_hp"] = float(rs["hp"])
		u["atk_t"] = maxf(0.0, float(u["atk_t"]) - dt)
		if (int(s) != slot or self_like_others) and int(rs["atk_n"]) != int(u["last_atk"]):
			if int(u["last_atk"]) >= 0:
				_play_attack(u)
				_slash(rs["pos"], float(rs["yaw"]))
			u["last_atk"] = int(rs["atk_n"])
		if not down and an != null and float(u["atk_t"]) <= 0.0 and (an.current_animation == "" or an.current_animation in ["idle", "walk", "run"] or not an.is_playing()):
			var want: String = "run" if bool(rs["moving"]) else "idle"
			if not an.has_animation(want):
				want = "walk" if bool(rs["moving"]) else "idle"
			if an.current_animation != want:
				an.play(want, 0.15)
	for f in floaters:
		f["t"] = float(f["t"]) - dt
	floaters = floaters.filter(func(f): return float(f["t"]) > 0.0)
	# 镜头：跟随自己，平滑阻尼
	if render.has(slot):
		cam_at = cam_at.lerp(render[slot]["pos"], 1.0 - exp(-dt * 6.0))
	var look: Vector3 = Vector3(clampf(cam_at.x, -R.HALF_W + 6.5, R.HALF_W - 6.5), 0.0, clampf(cam_at.z, -R.HALF_D + 3.0, R.HALF_D - 3.0))
	var pitch: float = deg_to_rad(CAM_PITCH)
	var off := Vector3(0.0, -sin(pitch), cos(pitch)) * CAM_DIST
	shake = maxf(0.0, shake - dt)
	var sh := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * shake * 0.6
	cam.position = look + off + sh
	cam.rotation = Vector3(pitch, 0.0, 0.0)
	var t: float = maxf(0.0, float(info["time"]))
	var sc: Array = info["score"]
	lbl_top.text = "蓝队 %d   %d:%02d   %d 红队" % [int(sc[0]), int(t) / 60, int(t) % 60, int(sc[1])]
	var ping: float = float(info["ping"])
	lbl_net.text = "延迟 %d ms%s" % [roundi(ping), "  弱网" if ping > 250.0 else ""]
	lbl_net.add_theme_color_override("font_color", Color(0.5, 1.0, 0.5) if ping < 120.0 else (Color(1.0, 0.85, 0.3) if ping <= 250.0 else Color(1.0, 0.35, 0.3)))
	var vs: Vector2 = get_viewport().get_visible_rect().size
	lbl_top.size.x = vs.x
	lbl_banner.size.x = vs.x
	lbl_banner.position.y = vs.y * 0.32
	lbl_ammo.position = Vector2(16, vs.y - 40.0)
	lbl_ammo.text = "弹药 " + "■".repeat(int(floor(float(info["ammo"])))) + "□".repeat(3 - int(floor(float(info["ammo"]))))
	hud.queue_redraw()
