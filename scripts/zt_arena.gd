extends Node3D
# The bright block-built battlefield. One scene, two ways to play:
#   guard  - rats run from their holes to the cheese store; build turrets on the marked pads and fight beside them
#   cheese - a golden pot in the middle throws out cheese; hold ten pieces through a countdown while poison fog closes in
# Every map is a grid of text. Each letter becomes a block, loaded from assets/zt/<name>.glb when that file
# exists and built from simple rounded shapes in the same colours when it does not.

const Outfit = preload("res://scripts/zt_skin.gd")
const A: String = "res://assets/zt/"
const SAVE: String = "user://zt_save.cfg"
const COLS: int = 16
const ROWS: int = 10
const CELL: float = 2.0
const CHEF_SCALE: float = 1.3
const RAT_SCALE: float = 0.85
const REACH: float = 3.0

# . floor  I island  C crate  B bush  P turret pad  S rat hole  G cheese store  H chef  O pot
const GUARD_MAPS: Array = [
	["................", ".II...B...II..B.", ".....P.....P....", "S...........C..G", "...BII..P..II...", "...BII..H..II...", "S.....C.....P..G", ".....P..........", ".B..II...B..II..", "................"],
	["................", "S....II....P....", ".....II.........", "...P....BB..II.G", ".C......BB..II..", ".C..II......H..G", "...PII..P.......", ".........II.....", "S....B...II.P...", "................"],
	["................", "..II..P..II..B..", "..II.....II.....", "S......C......PG", "....P.III.......", "......III.H.....", "S......C......PG", "..II.....II.....", "..II..P..II..B..", "................"],
	["S...............", "...II..P...II...", "...II......II.B.", ".P....BB......PG", "......BB..H.....", ".C...........C.G", ".C..P..II..P....", ".......II.......", "...B.......II...", "S..........II..."],
	["................", "S...II..P..II...", "....II.....II..B", "..P....C..C...PG", "...B..II..II....", "...B..II.HII...G", "..P....C..C...P.", "....II.....II...", "S...II..P..II..B", "................"],
	["S......II......B", "..P....II....P..", "....C......C....", "..II..P..P..II.G", "......BB.H......", "......BB.......G", "..II..P..P..II..", "....C......C....", "..P....II....P..", "S......II......B"]]
const SOCCER_MAPS: Array = [
	["................", ".II...B..II..B..", "................", ".....II....II...", "....H...........","................", ".....II....II...", "................", ".B..II...B..II..", "................"],
	["................", "..B..II..II..B..", "................", "...C........C...", "....H...........","................", "...C........C...", "................", "..B..II..II..B..", "................"]]
const CHEESE_MAPS: Array = [
	["................", "..II..CC....II..", "..II........II..", ".C.....BB.....C.", "......B..B......", "...H...O........", ".C.....BB.....C.", "..II........II..", "..II....CC..II..", "................"],
	["................", ".B..III..III..B.", "................", "..C....CC....C..", "..I..........I..", "..I.H...O....I..", "..C....CC....C..", "................", ".B..III..III..B.", "................"],
	["................", "...C...II...C...", ".II....II....II.", "....B......B....", "..C..........C..", "..C.H...O....C..", "....B......B....", ".II....II....II.", "...C...II...C...", "................"]]
const STAGE_NAMES: Dictionary = {
	"guard": ["前厅备餐台", "烧烤后巷", "冷库通道", "面点工坊", "海鲜档口", "深夜总厨房"],
	"cheese": ["金汤大厅", "香料市集", "奶酪地窖"],
	"soccer": ["绿茵厨房", "炙热烤箱场"]}
const SLASH_CODE: String = """
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never;
uniform vec4 tint : source_color = vec4(1.0);
uniform float fade = 1.0;
void fragment() {
	ALBEDO = mix(tint.rgb, vec3(1.0, 0.96, 0.82), COLOR.r * COLOR.r * 0.6);
	ALPHA = COLOR.a * COLOR.r * fade;
}
"""
const FOG_CODE: String = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform float safe = 18.0;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float d = length(wp.xz);
	float wob = sin(atan(wp.z, wp.x) * 9.0 + TIME * 1.3) * 0.35 + sin(atan(wp.z, wp.x) * 17.0 - TIME * 0.9) * 0.2;
	float inside = smoothstep(safe + wob, safe + wob + 1.6, d);
	// slow bubbles
	vec2 q = wp.xz * 0.55 + vec2(TIME * 0.12, -TIME * 0.09);
	vec2 cell = fract(q) - 0.5;
	float bub = smoothstep(0.24, 0.16, length(cell)) * 0.35;
	vec3 col = mix(vec3(0.56, 0.2, 0.82), vec3(0.86, 0.55, 1.0), bub + 0.15 * sin(d * 1.3 - TIME));
	ALBEDO = col;
	ALPHA = inside * 0.86;
}
"""

var mode: String = "guard"
var stage: int = 1
var demo: bool = false
var fast: float = 1.0
var limit: float = 0.0
var skin: String = "classic"
var hero_id: String = "hero_mech_chef"
var wk_lv: Dictionary = {"chili": 1, "honey": 1, "meat": 1}
var allies: Array = []
var team_ai_count: int = 1
var soccer_ball: Node3D = null
var ball_pos: Vector3 = Vector3.ZERO
var ball_vel: Vector3 = Vector3.ZERO
var score_p: int = 0
var score_e: int = 0
var soccer_t: float = 105.0
var font: Font
var cam: Camera3D
var cam_at: Vector3 = Vector3.ZERO
var solid: Dictionary = {}
var blocks: Dictionary = {}
var crate_hp: Dictionary = {}
var bushes: Array = []
var pads: Array = []
var spawns: Array = []
var goals: Array = []
var pot_cell: Vector2i = Vector2i(8, 5)
var start_cell: Vector2i = Vector2i(8, 5)
var dist: Dictionary = {}
var flow_t: float = 0.0
var chef: Dictionary = {}
var rats: Array = []
var shots: Array = []
var cheeses: Array = []
var clock: float = 0.0
var over: bool = false
var won: bool = false
var paused: bool = false
var hitstop: float = 0.0
var shake: float = 0.0
var shake_dir: Vector3 = Vector3.ZERO
# guard
var wave: int = 0
var waves_n: int = 5
var to_spawn: int = 0
var spawn_t: float = 0.0
var gap_t: float = 3.0
var lives: int = 20
var gold: int = 130
var kills: int = 0
# cheese
var held: int = 0
var count_t: float = -1.0
var match_t: float = 150.0
var pot_t: float = 2.0
var rat_t: float = 4.0
var safe_r: float = 13.8
var fog: MeshInstance3D
var fog_mat: ShaderMaterial
# input
var move_id: int = -1
var move_from: Vector2 = Vector2.ZERO
var joy: Vector2 = Vector2.ZERO
var aim_id: int = -1
var aim_from: Vector2 = Vector2.ZERO
var aim: Vector2 = Vector2.ZERO
var atk_buf: float = 0.0
var atk_dir: Vector3 = Vector3.ZERO
var want_ult: bool = false
# hud
var ui: CanvasLayer
var hud: Control
var top_lab: Label
var sub_lab: Label
var life_fill: Panel
var life_lab: Label
var gold_lab: Label
var tip_lab: Label
var tip_t: float = 0.0
var build_row: Control
var build_pad: int = -1
var cheese_icon: Texture2D
var fan: MeshInstance3D
var slash_mesh: ArrayMesh
var slash_shader: Shader
var flash_mat: StandardMaterial3D
var glow_tex: GradientTexture2D
var shadow_mat: StandardMaterial3D
var dust: CPUParticles3D
var scenes: Dictionary = {}
var sfx_streams: Dictionary = {}
var sfx_players: Array = []
var sfx_last: Dictionary = {}
var muted: bool = false
var report_t: float = 0.0
var veil: ColorRect


# ---------- small helpers

func _cell_pos(c: Vector2i) -> Vector3:
	return Vector3((float(c.x) - float(COLS) * 0.5 + 0.5) * CELL, 0.0, (float(c.y) - float(ROWS) * 0.5 + 0.5) * CELL)


func _pos_cell(p: Vector3) -> Vector2i:
	return Vector2i(clampi(int(floor(p.x / CELL + float(COLS) * 0.5)), 0, COLS - 1), clampi(int(floor(p.z / CELL + float(ROWS) * 0.5)), 0, ROWS - 1))


func _inside(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < COLS and c.y < ROWS


func _mat(col: Color, rough: float = 0.85) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	return m


func _fx_mat(col: Color, add: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = col
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if add:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	return m


func _scene(file: String) -> PackedScene:
	if not scenes.has(file):
		scenes[file] = load(A + file) if ResourceLoader.exists(A + file) else null
	return scenes[file]


func _rounded(w: float, h: float, d: float, r: float, top: Color, side: Color, band: float = 0.34) -> ArrayMesh:
	# A box with rounded upright corners and a soft top edge: the side colour below, the top colour as a thick cap.
	var ring: Array = []
	var corners: Array = [Vector2(w * 0.5 - r, d * 0.5 - r), Vector2(-w * 0.5 + r, d * 0.5 - r), Vector2(-w * 0.5 + r, -d * 0.5 + r), Vector2(w * 0.5 - r, -d * 0.5 + r)]
	for k in 4:
		for s in 6:
			var ang: float = PI * 0.5 * (float(k) + float(s) / 5.0)
			ring.append(corners[k] + Vector2(cos(ang), sin(ang)) * r)
	var bev: float = minf(r * 0.6, h * 0.2)
	var cut: float = h * (1.0 - band)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n: int = ring.size()
	# levels: [height, inset, colour]
	var levels: Array = [[0.0, 0.0, side], [cut, 0.0, side], [cut, -0.05, top], [h - bev, -0.05, top], [h, bev * 0.8, top]]
	for li in levels.size() - 1:
		var lo: Array = levels[li]
		var hi: Array = levels[li + 1]
		for i in n:
			var a: Vector2 = ring[i]
			var b: Vector2 = ring[(i + 1) % n]
			var a0: Vector2 = a - a.normalized() * float(lo[1])
			var b0: Vector2 = b - b.normalized() * float(lo[1])
			var a1: Vector2 = a - a.normalized() * float(hi[1])
			var b1: Vector2 = b - b.normalized() * float(hi[1])
			var quad: Array = [Vector3(a0.x, float(lo[0]), a0.y), Vector3(b0.x, float(lo[0]), b0.y), Vector3(b1.x, float(hi[0]), b1.y), Vector3(a1.x, float(hi[0]), a1.y)]
			st.set_color(hi[2])
			for idx in [0, 1, 2, 0, 2, 3]:
				st.add_vertex(quad[idx])
	var last: Array = levels[levels.size() - 1]
	st.set_color(top)
	for i in n:
		var a: Vector2 = ring[i]
		var b: Vector2 = ring[(i + 1) % n]
		a -= a.normalized() * float(last[1])
		b -= b.normalized() * float(last[1])
		st.add_vertex(Vector3(0.0, h, 0.0))
		st.add_vertex(Vector3(a.x, h, a.y))
		st.add_vertex(Vector3(b.x, h, b.y))
	st.generate_normals()
	var mesh: ArrayMesh = st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.8
	mesh.surface_set_material(0, m)
	return mesh


func _fit(inst: Node3D, want_h: float) -> void:
	# scale a loaded model so it stands want_h tall
	var top: float = 0.0
	for n in inst.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n
		var box: AABB = mi.get_aabb()
		top = maxf(top, box.position.y + box.size.y)
	if top > 0.01:
		inst.scale = Vector3.ONE * (want_h / top)


func _glow() -> GradientTexture2D:
	if glow_tex == null:
		var gr := Gradient.new()
		gr.set_color(0, Color(1, 1, 1, 1))
		gr.set_color(1, Color(1, 1, 1, 0))
		glow_tex = GradientTexture2D.new()
		glow_tex.gradient = gr
		glow_tex.fill = GradientTexture2D.FILL_RADIAL
		glow_tex.fill_from = Vector2(0.5, 0.5)
		glow_tex.fill_to = Vector2(1.0, 0.5)
		glow_tex.width = 64
		glow_tex.height = 64
	return glow_tex


func _ring(col: Color, radius: float, thick: float = 0.09) -> MeshInstance3D:
	var r := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.outer_radius = radius
	tm.inner_radius = radius - thick
	tm.rings = 40
	tm.ring_segments = 6
	r.mesh = tm
	r.material_override = _fx_mat(col, false)
	r.scale.y = 0.2
	r.position.y = 0.05
	r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return r


func _disc(col: Color, radius: float) -> MeshInstance3D:
	var d := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = 0.01
	cm.radial_segments = 40
	d.mesh = cm
	d.material_override = _fx_mat(col, false)
	d.position.y = 0.04
	d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return d


func _text(size: int, col: Color, outline: int = 8) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.06, 0.08, 0.16))
	l.add_theme_constant_override("outline_size", outline)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _flat(col: Color, radius: int, border: Color, bw: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(radius)
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.anti_aliasing = true
	return sb


func _say(msg: String) -> void:
	tip_lab.text = msg
	tip_lab.modulate.a = 1.0
	tip_t = 2.6


func _sfx(n: String) -> void:
	if muted or not sfx_streams.has(n):
		return
	var now: int = Time.get_ticks_msec()
	if now - int(sfx_last.get(n, -1000)) < 60:
		return
	sfx_last[n] = now
	for pl in sfx_players:
		if not pl.playing:
			pl.stream = sfx_streams[n]
			pl.pitch_scale = randf_range(0.9, 1.1) if (n == "swing" or n == "hit" or n == "click") else 1.0
			pl.play()
			return


# ---------- start-up

func _ready() -> void:
	Engine.time_scale = 1.0
	mode = String(Engine.get_meta("zt_arena_mode", "guard"))
	stage = int(Engine.get_meta("zt_arena_stage", 1))
	for a in OS.get_cmdline_user_args():
		if a == "--demo":
			demo = true
		elif a.begins_with("--mode="):
			mode = a.substr(7)
		elif a.begins_with("--stage="):
			stage = int(a.substr(8))
		elif a.begins_with("--fast="):
			fast = clampf(float(a.substr(7)), 1.0, 8.0)
		elif a.begins_with("--limit="):
			limit = float(a.substr(8))
		elif a.begins_with("--skin="):
			skin = a.substr(7)
	if mode != "cheese" and mode != "soccer":
		mode = "guard"
	stage = clampi(stage, 1, STAGE_NAMES[mode].size())
	var cfg := ConfigFile.new()
	if not demo and cfg.load(SAVE) == OK:
		skin = String(cfg.get_value("chef", "skin", "classic"))
		hero_id = String(cfg.get_value("chef", "hero_id", "hero_mech_chef"))
		muted = bool(cfg.get_value("settings", "mute", false))
		for k in wk_lv.keys():
			wk_lv[k] = clampi(int(cfg.get_value("workshop", k, 1)), 1, 5)
		team_ai_count = clampi(int(cfg.get_value("team", "ai", 1)), 0, 3)
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray(["PingFang SC", "Noto Sans CJK SC", "Microsoft YaHei", "sans-serif"])
	sf.font_weight = 900
	font = sf
	get_viewport().msaa_3d = Viewport.MSAA_2X
	for n in ["click", "upgrade", "swing", "hit", "coin", "boom", "win"]:
		var path: String = A + "sfx/sfx_%s.wav" % n
		if ResourceLoader.exists(path):
			sfx_streams[n] = load(path)
	for i in 8:
		var pl := AudioStreamPlayer.new()
		add_child(pl)
		sfx_players.append(pl)
	cheese_icon = load(A + "ui/art/icon_cheese.png")
	_build_world()
	_build_map()
	_make_chef()
	_spawn_allies()
	if mode == "soccer":
		_setup_soccer()
	_build_hud()
	_flow()
	if mode == "guard":
		waves_n = 5
		gold = 180
		if stage == 1 and pads.size() >= 2:
			build_pad = 0
			_build("chili")
			build_pad = 1
			_build("honey")
			build_pad = -1
			gold = 130
		_say("靠近发光的塔位就能建塔，守住 5 波")
	elif mode == "soccer":
		_say("挥锅把大奶酪球拍进右侧红色烤箱球门！")
	else:
		_say("捡够 10 块奶酪并撑过倒计时")
	cam_at = chef["pos"]
	_camera(10.0)
	Engine.time_scale = fast
	# the picture arrives out of the menu's blue rather than cutting in
	veil = ColorRect.new()
	veil.color = Color(0.1, 0.32, 0.86)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(veil)
	var tw := veil.create_tween()
	tw.tween_property(veil, "modulate:a", 0.0, 0.45 * fast).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	print("ZTARENA start mode=", mode, " stage=", stage, " pads=", pads.size(), " spawns=", spawns.size(), " reach=", _reachable())


func _build_world() -> void:
	# Light, exposure, camera lens, floor and the wall of counters are the values from scenes/zt_arena.tscn of
	# commit ac11872: sky background, pale blue-violet ambient at 0.78, filmic tone mapping at 0.94 exposure,
	# a warm sun at 1.05 with soft 0.42 shadows, a 34-degree lens.
	var we := WorldEnvironment.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.42, 0.72, 0.98)
	sky_mat.sky_horizon_color = Color(0.78, 0.9, 1.0)
	sky_mat.ground_bottom_color = Color(0.55, 0.65, 0.85)
	sky_mat.ground_horizon_color = Color(0.78, 0.9, 1.0)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.46, 0.56, 0.88)
	e.ambient_light_energy = 0.42
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_exposure = 0.92
	e.tonemap_white = 6.0
	e.glow_enabled = false
	we.environment = e
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.transform = Transform3D(Basis(Vector3(0.866025, 0.0, -0.5), Vector3(-0.383022, 0.642788, -0.663414), Vector3(0.321394, 0.766044, 0.55667)), Vector3(0, 16, 8))
	sun.light_color = Color(1.0, 0.97, 0.91)
	sun.light_energy = 0.82
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.56
	sun.shadow_blur = 1.8
	sun.directional_shadow_max_distance = 60.0
	add_child(sun)
	cam = Camera3D.new()
	cam.fov = 34.0
	cam.far = 120.0
	add_child(cam)
	cam.current = true
	var arena_w: float = float(COLS) * CELL
	var arena_d: float = float(ROWS) * CELL
	var floor_mesh := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(arena_w + 2.0, arena_d + 2.0)
	floor_mesh.mesh = pm
	var fm := ShaderMaterial.new()
	fm.shader = load("res://shaders/kitchen_floor.gdshader")
	if mode == "soccer":
		fm.set_shader_parameter("pattern_mode", 2)
		fm.set_shader_parameter("color_sky", Color(0.42, 0.80, 0.62))
		fm.set_shader_parameter("color_cream", Color(0.96, 0.93, 0.80))
	elif mode == "cheese":
		fm.set_shader_parameter("pattern_mode", 1)
		fm.set_shader_parameter("color_sky", Color(0.42, 0.74, 0.96))
		fm.set_shader_parameter("color_cream", Color(0.96, 0.88, 0.74))
	else:
		fm.set_shader_parameter("pattern_mode", 0)
		fm.set_shader_parameter("color_sky", Color(0.56, 0.84, 0.96))
		fm.set_shader_parameter("color_cream", Color(0.96, 0.93, 0.82))
	floor_mesh.material_override = fm
	floor_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(floor_mesh)
	# the wall of counters: blue cabinet below, warm top above, on all four sides
	var wall_h: float = 1.45
	var wall_t: float = 1.4
	var half_w: float = arena_w * 0.5 + wall_t * 0.5
	var half_d: float = arena_d * 0.5 + wall_t * 0.5
	# the third value is the side the camera sees, which gets the cabinet doors
	_counter_strip(Vector3(0, 0, -half_d), Vector3(arena_w + wall_t * 2.0, wall_h, wall_t), Vector3(0, 0, 1))
	_counter_strip(Vector3(0, 0, half_d), Vector3(arena_w + wall_t * 2.0, wall_h, wall_t), Vector3(0, 0, 1))
	_counter_strip(Vector3(-half_w, 0, 0), Vector3(wall_t, wall_h, arena_d), Vector3(1, 0, 0))
	_counter_strip(Vector3(half_w, 0, 0), Vector3(wall_t, wall_h, arena_d), Vector3(-1, 0, 0))
	_wall_props(half_w, half_d, wall_h)


func _counter_strip(pos: Vector3, size: Vector3, face: Vector3 = Vector3.ZERO) -> void:
	var c := Node3D.new()
	var ps: PackedScene = _scene("block_counter.glb")
	if ps != null:
		c.position = pos
		add_child(c)
		var inst: Node3D = ps.instantiate()
		c.add_child(inst)
		_fit(inst, size.y)
		return
	c.position = pos
	add_child(c)
	var base := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(size.x, size.y * 0.78, size.z)
	base.mesh = bm
	base.position.y = size.y * 0.39
	base.material_override = _mat(Color(0.32, 0.60, 0.88), 0.68)
	c.add_child(base)
	var top := MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(size.x + 0.08, size.y * 0.24, size.z + 0.08)
	top.mesh = tm
	top.position.y = size.y * 0.88
	top.material_override = _mat(Color(0.92, 0.62, 0.36), 0.68)
	c.add_child(top)
	if face != Vector3.ZERO:
		_counter_doors(c, size, face)


func _counter_doors(c: Node3D, size: Vector3, face: Vector3) -> void:
	# Cabinet doors on one side of a counter strip: a seam between doors, a cream handle on each door and a
	# darker kick strip along the floor. One door per floor cell. All of it is one MultiMesh, so one draw per wall.
	var z_face: bool = absf(face.z) > 0.5
	var along: Vector3 = Vector3(1, 0, 0) if z_face else Vector3(0, 0, 1)
	var out: Vector3 = Vector3(absf(face.x), 0.0, absf(face.z))
	var length: float = minf(size.x, float(COLS) * CELL) if z_face else size.z
	var half: float = (size.z if z_face else size.x) * 0.5
	var base_h: float = size.y * 0.78
	var seam_h: float = base_h - 0.2
	var doors: int = maxi(1, int(round(length / CELL)))
	var door_w: float = length / float(doors)
	# each part: [middle, size, colour]
	var parts: Array = []
	parts.append([face * (half + 0.015) + Vector3(0, 0.08, 0), along * length + Vector3(0, 0.16, 0) + out * 0.03, Color(0.2, 0.4, 0.68)])
	for i in doors:
		var u: float = -length * 0.5 + door_w * float(i)
		if i > 0:
			parts.append([along * u + face * (half + 0.02) + Vector3(0, 0.16 + seam_h * 0.5, 0), along * 0.07 + Vector3(0, seam_h, 0) + out * 0.04, Color(0.19, 0.4, 0.68)])
		parts.append([along * (u + door_w * 0.5) + face * (half + 0.04) + Vector3(0, base_h * 0.8, 0), along * 0.46 + Vector3(0, 0.08, 0) + out * 0.08, Color(0.97, 0.9, 0.72)])
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var unit := BoxMesh.new()
	unit.size = Vector3.ONE
	mm.mesh = unit
	mm.instance_count = parts.size()
	for k in parts.size():
		var part: Array = parts[k]
		var mid: Vector3 = part[0]
		var dim: Vector3 = part[1]
		var tint: Color = part[2]
		mm.set_instance_transform(k, Transform3D(Basis.from_scale(dim), mid))
		mm.set_instance_color(k, tint)
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	var dm: StandardMaterial3D = _mat(Color(1, 1, 1), 0.68)
	dm.vertex_color_use_as_albedo = true
	dm.vertex_color_is_srgb = true
	mmi.material_override = dm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	c.add_child(mmi)


func _prop(parent: Node3D, mesh: Mesh, at: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	parent.add_child(mi)
	return mi


func _box(size: Vector3) -> BoxMesh:
	var bm := BoxMesh.new()
	bm.size = size
	return bm


func _cyl(radius: float, height: float) -> CylinderMesh:
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = 20
	return cm


func _wall_props(half_w: float, half_d: float, wall_h: float) -> void:
	# What makes the wall of counters a kitchen: a sink and a gas hob on the back counter and a tall blue fridge
	# on the right wall. Same swap-in rule as the blocks: assets/zt/prop_sink.glb, prop_stove.glb and
	# prop_fridge.glb win when they exist; otherwise the stand-ins below.
	var steel: StandardMaterial3D = _mat(Color(0.8, 0.84, 0.9), 0.35)
	steel.metallic = 0.2
	var cream: StandardMaterial3D = _mat(Color(0.97, 0.9, 0.72), 0.6)
	# sink
	var sink := Node3D.new()
	sink.position = Vector3(-8.0, wall_h, -half_d)
	add_child(sink)
	var sink_ps: PackedScene = _scene("prop_sink.glb")
	if sink_ps != null:
		var sink_inst: Node3D = sink_ps.instantiate()
		sink.add_child(sink_inst)
		_fit(sink_inst, 0.6)
	else:
		_prop(sink, _box(Vector3(2.3, 0.06, 1.08)), Vector3(0, 0.03, 0), steel)
		_prop(sink, _box(Vector3(1.9, 0.03, 0.66)), Vector3(0, 0.065, 0.12), _mat(Color(0.4, 0.68, 0.9), 0.25))
		_prop(sink, _cyl(0.08, 0.02), Vector3(0.5, 0.085, 0.12), _mat(Color(0.2, 0.24, 0.32), 0.5))
		_prop(sink, _cyl(0.07, 0.46), Vector3(0, 0.29, -0.38), steel)
		_prop(sink, _box(Vector3(0.1, 0.08, 0.44)), Vector3(0, 0.5, -0.2), steel)
		_prop(sink, _cyl(0.07, 0.08), Vector3(-0.28, 0.1, -0.38), _mat(Color(0.92, 0.3, 0.26), 0.5))
		_prop(sink, _cyl(0.07, 0.08), Vector3(0.28, 0.1, -0.38), _mat(Color(0.25, 0.55, 0.95), 0.5))
	# gas hob: dark plate, two burner rings with a blue flame, four knobs on the counter front
	var stove := Node3D.new()
	stove.position = Vector3(6.0, wall_h, -half_d)
	add_child(stove)
	var stove_ps: PackedScene = _scene("prop_stove.glb")
	if stove_ps != null:
		var stove_inst: Node3D = stove_ps.instantiate()
		stove.add_child(stove_inst)
		_fit(stove_inst, 0.3)
	else:
		_prop(stove, _box(Vector3(2.4, 0.06, 1.08)), Vector3(0, 0.03, 0), _mat(Color(0.15, 0.16, 0.22), 0.3))
		var iron: StandardMaterial3D = _mat(Color(0.34, 0.35, 0.42), 0.5)
		for side in [-0.6, 0.6]:
			var burner := TorusMesh.new()
			burner.outer_radius = 0.36
			burner.inner_radius = 0.26
			var ring_mi: MeshInstance3D = _prop(stove, burner, Vector3(float(side), 0.09, 0), iron)
			ring_mi.scale.y = 0.5
			_prop(stove, _cyl(0.2, 0.02), Vector3(float(side), 0.08, 0), _fx_mat(Color(0.35, 0.72, 1.0, 1.0), false))
		for kx in [-0.75, -0.25, 0.25, 0.75]:
			var knob: MeshInstance3D = _prop(stove, _cyl(0.09, 0.08), Vector3(float(kx), -0.2, 0.78), cream)
			knob.rotation_degrees.x = 90
	# fridge: its door faces the room
	var fridge := Node3D.new()
	fridge.position = Vector3(half_w + 0.06, 0.0, -7.6)
	add_child(fridge)
	var fridge_ps: PackedScene = _scene("prop_fridge.glb")
	if fridge_ps != null:
		var fridge_inst: Node3D = fridge_ps.instantiate()
		fridge.add_child(fridge_inst)
		_fit(fridge_inst, 2.9)
	else:
		var body_mesh: ArrayMesh = _rounded(1.56, 2.9, 2.2, 0.2, Color(0.36, 0.64, 0.95), Color(0.2, 0.48, 0.9), 0.1)
		var body_mat: StandardMaterial3D = body_mesh.surface_get_material(0)
		body_mat.vertex_color_is_srgb = true
		body_mat.roughness = 0.45
		var body := MeshInstance3D.new()
		body.mesh = body_mesh
		fridge.add_child(body)
		_prop(fridge, _box(Vector3(0.05, 0.06, 1.8)), Vector3(-0.79, 1.85, 0), _mat(Color(0.12, 0.3, 0.66), 0.5))
		_prop(fridge, _box(Vector3(0.08, 0.5, 0.1)), Vector3(-0.83, 2.28, 0.68), cream)
		_prop(fridge, _box(Vector3(0.08, 0.7, 0.1)), Vector3(-0.83, 1.3, 0.68), cream)


func _contact_shadow(parent: Node3D, width: float) -> void:
	# a soft blue-violet patch on the tiles under a block, so it sits on the floor instead of floating
	if shadow_mat == null:
		var gr := Gradient.new()
		gr.offsets = PackedFloat32Array([0.0, 0.62, 1.0])
		gr.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.85), Color(1, 1, 1, 0)])
		var tex := GradientTexture2D.new()
		tex.gradient = gr
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(1.0, 0.5)
		tex.width = 64
		tex.height = 64
		shadow_mat = _fx_mat(Color(0.08, 0.1, 0.3, 0.42), false)
		shadow_mat.albedo_texture = tex
		shadow_mat.render_priority = -1
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(width, width)
	mi.mesh = qm
	mi.material_override = shadow_mat
	mi.rotation_degrees.x = -90
	mi.position.y = 0.025
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


func _block(kind: String, c: Vector2i) -> Node3D:
	# The swap-in rule: a model file named after the block wins; otherwise a stand-in of the same shape and colour.
	var holder := Node3D.new()
	holder.position = _cell_pos(c)
	add_child(holder)
	var file: String = {"island": "block_island.glb", "crate": "block_crate.glb", "bush": "block_bush.glb", "pot": "soup_pot.glb"}[kind]
	var want_h: float = {"island": 1.35, "crate": 1.5, "bush": 1.6, "pot": 1.9}[kind]
	if kind != "pot":
		_contact_shadow(holder, {"island": 3.1, "crate": 2.7, "bush": 2.9}[kind])
	var ps: PackedScene = _scene(file)
	if ps != null:
		var inst: Node3D = ps.instantiate()
		holder.add_child(inst)
		_fit(inst, want_h)
		return holder
	if kind == "island":
		var mi := MeshInstance3D.new()
		mi.mesh = _rounded(CELL * 1.0, 1.35, CELL * 1.0, 0.36, Color(0.93, 0.64, 0.40), Color(0.32, 0.60, 0.88), 0.38)
		holder.add_child(mi)
	elif kind == "crate":
		var mi2 := MeshInstance3D.new()
		mi2.mesh = _rounded(CELL * 0.86, 1.5, CELL * 0.86, 0.1, Color(0.6, 0.38, 0.2), Color(0.46, 0.27, 0.14), 0.14)
		holder.add_child(mi2)
		# planks: a frame round the lid and one across each side
		var plank_mat: StandardMaterial3D = _mat(Color(0.36, 0.2, 0.1))
		for bar in [[Vector3(CELL * 0.86, 0.08, 0.16), Vector3(0, 1.5, CELL * 0.35)], [Vector3(CELL * 0.86, 0.08, 0.16), Vector3(0, 1.5, -CELL * 0.35)],
				[Vector3(0.16, 0.08, CELL * 0.86), Vector3(CELL * 0.35, 1.5, 0)], [Vector3(0.16, 0.08, CELL * 0.86), Vector3(-CELL * 0.35, 1.5, 0)],
				[Vector3(CELL * 0.88, 0.16, CELL * 0.88), Vector3(0, 0.62, 0)]]:
			var pl := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = bar[0]
			pl.mesh = bm
			pl.material_override = plank_mat
			pl.position = bar[1]
			holder.add_child(pl)
	elif kind == "bush":
		var base := MeshInstance3D.new()
		base.mesh = _rounded(CELL * 0.94, 1.05, CELL * 0.94, 0.42, Color(0.18, 0.58, 0.18), Color(0.12, 0.42, 0.15), 0.5)
		holder.add_child(base)
		for k in 7:
			var leaf := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.42
			sm.height = 0.95
			sm.radial_segments = 8
			sm.rings = 4
			leaf.mesh = sm
			leaf.material_override = _mat(Color(0.24, 0.66, 0.20) if k % 2 == 0 else Color(0.15, 0.50, 0.16))
			var ang: float = TAU * float(k) / 6.0
			leaf.position = Vector3(cos(ang) * 0.5, 1.05, sin(ang) * 0.5) if k < 6 else Vector3(0, 1.2, 0)
			holder.add_child(leaf)
	else:
		var body := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.95
		cm.bottom_radius = 0.7
		cm.height = 1.2
		cm.radial_segments = 28
		body.mesh = cm
		var gold_m := StandardMaterial3D.new()
		gold_m.albedo_color = Color(0.94, 0.64, 0.08)
		gold_m.metallic = 0.35
		gold_m.roughness = 0.3
		gold_m.emission_enabled = true
		gold_m.emission = Color(1.0, 0.6, 0.05)
		gold_m.emission_energy_multiplier = 0.18
		body.material_override = gold_m
		body.position.y = 0.6
		holder.add_child(body)
		var rim := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.outer_radius = 1.05
		tm.inner_radius = 0.85
		rim.mesh = tm
		rim.material_override = gold_m
		rim.position.y = 1.2
		holder.add_child(rim)
		var soup := MeshInstance3D.new()
		var sc := CylinderMesh.new()
		sc.top_radius = 0.86
		sc.bottom_radius = 0.86
		sc.height = 0.04
		soup.mesh = sc
		soup.material_override = _fx_mat(Color(1.0, 0.9, 0.35), false)
		soup.position.y = 1.2
		holder.add_child(soup)
		for side in [-1.0, 1.0]:
			var ear := MeshInstance3D.new()
			var em := TorusMesh.new()
			em.outer_radius = 0.3
			em.inner_radius = 0.18
			ear.mesh = em
			ear.material_override = gold_m
			ear.rotation_degrees = Vector3(90, 0, 0)
			ear.position = Vector3(side * 1.1, 0.95, 0)
			holder.add_child(ear)
	return holder


func _build_map() -> void:
	var maps: Array = GUARD_MAPS if mode == "guard" else (SOCCER_MAPS if mode == "soccer" else CHEESE_MAPS)
	var rows: Array = maps[(stage - 1) % maps.size()]
	for r in ROWS:
		var line: String = rows[r]
		for c in COLS:
			var ch: String = line.substr(c, 1)
			var cell := Vector2i(c, r)
			if ch == "I":
				blocks[cell] = _block("island", cell)
				solid[cell] = "island"
			elif ch == "C":
				blocks[cell] = _block("crate", cell)
				solid[cell] = "crate"
				crate_hp[cell] = 3
			elif ch == "B":
				bushes.append(_block("bush", cell))
			elif ch == "P" and mode == "guard":
				var pad := Node3D.new()
				pad.position = _cell_pos(cell)
				add_child(pad)
				pad.add_child(_disc(Color(1, 1, 1, 0.22), 0.85))
				pad.add_child(_ring(Color(1, 1, 1, 0.9), 0.9, 0.1))
				pads.append({"cell": cell, "pos": pad.position, "node": pad, "tower": null})
				solid[cell] = "pad"
			elif ch == "S":
				spawns.append(cell)
			elif ch == "G":
				goals.append(cell)
			elif ch == "H":
				start_cell = cell
			elif ch == "O":
				pot_cell = cell
				blocks[cell] = _block("pot", cell)
				solid[cell] = "pot"
	if mode == "guard":
		for g in goals:
			var store := Node3D.new()
			store.position = _cell_pos(g)
			add_child(store)
			store.add_child(_disc(Color(1.0, 0.85, 0.2, 0.35), 0.9))
			_cheese_mesh(store, 0.9).position.y = 0.05
		for s in spawns:
			var hole := _disc(Color(0.2, 0.12, 0.3, 0.7), 0.8)
			hole.position = _cell_pos(s) + Vector3(0, 0.04, 0)
			add_child(hole)
	else:
		var halo := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(6, 6)
		halo.mesh = qm
		var hm: StandardMaterial3D = _fx_mat(Color(1.0, 0.85, 0.3, 0.55), true)
		hm.albedo_texture = _glow()
		halo.material_override = hm
		halo.rotation_degrees.x = -90
		halo.position = _cell_pos(pot_cell) + Vector3(0, 0.06, 0)
		add_child(halo)
		fog = MeshInstance3D.new()
		var fp := PlaneMesh.new()
		fp.size = Vector2(110, 90)
		fog.mesh = fp
		fog_mat = ShaderMaterial.new()
		var fsh := Shader.new()
		fsh.code = FOG_CODE
		fog_mat.shader = fsh
		fog.material_override = fog_mat
		fog.position.y = 1.7
		fog.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(fog)


func _cheese_mesh(parent: Node3D, size: float) -> Node3D:
	var ps: PackedScene = _scene("cheese_gem.glb")
	if ps != null:
		var inst: Node3D = ps.instantiate()
		parent.add_child(inst)
		_fit(inst, size)
		return inst
	var mi := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = Vector3(size, size * 0.7, size * 0.6)
	pm.left_to_right = 0.0
	mi.mesh = pm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.82, 0.18)
	m.roughness = 0.5
	m.emission_enabled = true
	m.emission = Color(1.0, 0.7, 0.1)
	m.emission_energy_multiplier = 0.3
	mi.material_override = m
	mi.position.y = size * 0.35
	parent.add_child(mi)
	return mi


func _make_chef() -> void:
	var holder := Node3D.new()
	add_child(holder)
	var turn := Node3D.new()
	holder.add_child(turn)
	var want_f: String = hero_id + ".glb"
	var file: String = want_f if ResourceLoader.exists(A + want_f) else ("hero_mech_chef.glb" if ResourceLoader.exists(A + "hero_mech_chef.glb") else "chef.glb")
	var inst: Node3D = load(A + file).instantiate()
	turn.add_child(inst)
	_fit(inst, 1.7 * CHEF_SCALE)
	var anim: AnimationPlayer = inst.find_child("AnimationPlayer", true, false)
	if anim != null:
		for an in anim.get_animation_list():
			anim.get_animation(an).loop_mode = Animation.LOOP_LINEAR if (an == "walk" or an == "idle") else Animation.LOOP_NONE
	if file == "chef.glb":
		Outfit.apply(inst, skin)
		Outfit.aura(inst, skin)
	holder.add_child(_disc(Color(0.2, 0.9, 1.0, 0.22), 0.8))
	holder.add_child(_ring(Color(0.25, 0.95, 1.0, 0.95), 0.86, 0.1))
	dust = CPUParticles3D.new()
	var puff := SphereMesh.new()
	puff.radius = 0.11
	puff.height = 0.22
	puff.radial_segments = 6
	puff.rings = 3
	var pm: StandardMaterial3D = _fx_mat(Color(1, 1, 1), false)
	pm.vertex_color_use_as_albedo = true
	puff.material = pm
	dust.mesh = puff
	dust.amount = 14
	dust.lifetime = 0.45
	dust.local_coords = false
	dust.direction = Vector3(0, 1, 0)
	dust.spread = 50.0
	dust.gravity = Vector3(0, 0.6, 0)
	dust.initial_velocity_min = 0.3
	dust.initial_velocity_max = 0.8
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0.75))
	ramp.set_color(1, Color(1, 1, 1, 0.0))
	dust.color_ramp = ramp
	dust.position.y = 0.1
	dust.emitting = false
	holder.add_child(dust)
	chef = {"node": holder, "turn": turn, "inst": inst, "anim": anim, "pos": _cell_pos(start_cell), "vel": Vector3.ZERO, "yaw": PI * 0.5,
		"hp": 100.0, "ammo": 3.0, "energy": 0.0, "state": "idle", "t": 0.0, "hit": false, "down": 0.0, "safe": 0.0}
	holder.position = chef["pos"]
	# the aiming fan on the floor
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half: float = 0.87
	var reach: float = REACH
	var segs: int = 14
	for i in segs:
		var a0: float = lerpf(-half, half, float(i) / float(segs))
		var a1: float = lerpf(-half, half, float(i + 1) / float(segs))
		var p0 := Vector3(sin(a0), 0, cos(a0))
		var p1 := Vector3(sin(a1), 0, cos(a1))
		st.set_color(Color(1, 1, 1, 0.3))
		st.add_vertex(Vector3.ZERO)
		st.add_vertex(p1 * reach * 0.94)
		st.add_vertex(p0 * reach * 0.94)
		st.set_color(Color(1, 1, 1, 0.95))
		for v in [p0 * reach * 0.94, p1 * reach * 0.94, p1 * reach, p0 * reach * 0.94, p1 * reach, p0 * reach]:
			st.add_vertex(v)
	for side in [-half, half]:
		var dir := Vector3(sin(side), 0, cos(side))
		var nrm := Vector3(cos(side), 0, -sin(side)) * 0.05
		st.set_color(Color(1, 1, 1, 0.95))
		for v in [nrm, dir * reach + nrm, dir * reach - nrm, nrm, dir * reach - nrm, -nrm]:
			st.add_vertex(v)
	fan = MeshInstance3D.new()
	fan.mesh = st.commit()
	var fmat: StandardMaterial3D = _fx_mat(Color(1, 1, 1, 1), false)
	fmat.vertex_color_use_as_albedo = true
	fan.material_override = fmat
	fan.position.y = 0.07
	fan.visible = false
	fan.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(fan)


# ---------- finding the way

func _flow() -> void:
	# distance, in steps, from every open cell to where the rats want to be
	dist = {}
	var todo: Array = []
	if mode == "guard":
		for g in goals:
			dist[g] = 0
			todo.append(g)
	else:
		var cc: Vector2i = _pos_cell(chef["pos"])
		dist[cc] = 0
		todo.append(cc)
	var head: int = 0
	while head < todo.size():
		var c: Vector2i = todo[head]
		head += 1
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if _inside(n) and not solid.has(n) and not dist.has(n):
				dist[n] = int(dist[c]) + 1
				todo.append(n)


func _reachable() -> bool:
	for s in spawns:
		if not dist.has(s):
			return false
	return true


func _next_step(from: Vector2i) -> Vector2i:
	var best: Vector2i = from
	var best_d: int = int(dist.get(from, 9999))
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]:
		var n: Vector2i = from + d
		if not dist.has(n):
			continue
		if d.x != 0 and d.y != 0 and (solid.has(from + Vector2i(d.x, 0)) or solid.has(from + Vector2i(0, d.y))):
			continue
		if int(dist[n]) < best_d:
			best_d = int(dist[n])
			best = n
	return best


func _push_out(p: Vector3, radius: float) -> Vector3:
	# keep a round body out of every solid cell and inside the room
	var c: Vector2i = _pos_cell(p)
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			var n := Vector2i(c.x + dx, c.y + dz)
			if not solid.has(n):
				continue
			var mid: Vector3 = _cell_pos(n)
			var half: float = CELL * 0.5 - 0.06
			var near := Vector3(clampf(p.x, mid.x - half, mid.x + half), 0.0, clampf(p.z, mid.z - half, mid.z + half))
			var off: Vector3 = p - near
			off.y = 0.0
			var gap_len: float = off.length()
			if gap_len < radius:
				if gap_len < 0.001:
					off = (p - mid)
					off.y = 0.0
					if off.length() < 0.001:
						off = Vector3(1, 0, 0)
					p = mid + off.normalized() * (half + radius)
				else:
					p = near + off / gap_len * radius
	p.x = clampf(p.x, -float(COLS) * 0.5 * CELL + radius, float(COLS) * 0.5 * CELL - radius)
	p.z = clampf(p.z, -float(ROWS) * 0.5 * CELL + radius, float(ROWS) * 0.5 * CELL - radius)
	return p


# ---------- the frame

func _process(dt: float) -> void:
	var real: float = dt / maxf(Engine.time_scale, 0.01)
	if tip_t > 0.0:
		tip_t -= real
		if tip_t <= 0.6:
			tip_lab.modulate.a = maxf(0.0, tip_t / 0.6)
	hud.queue_redraw()
	if over or paused:
		return
	if hitstop > 0.0:
		hitstop -= real
		return
	clock += dt
	if demo:
		_demo(dt)
	_keys()
	_chef(dt)
	_allies(dt)
	_rats(dt)
	_shots(dt)
	_towers(dt)
	if mode == "guard":
		_waves(dt)
	elif mode == "soccer":
		_soccer_rules(dt)
	else:
		_cheese_rules(dt)
	_camera(real)
	_hud_text()
	report_t -= dt
	if demo and report_t <= 0.0:
		report_t = 5.0
		print("ZTARENA t=", int(clock), " mode=", mode, " wave=", wave, " rats=", rats.size(), " lives=", lives, " gold=", gold, " kills=", kills, " held=", held, " hp=", int(chef["hp"]), " safe=", snappedf(safe_r, 0.1))
	if limit > 0.0 and clock >= limit:
		print("ZTARENA limit reached")
		get_tree().quit()


func _camera(real: float) -> void:
	var want: Vector3 = chef["pos"] * 0.45
	cam_at = cam_at.lerp(want, minf(1.0, real * 6.5))
	var off := Vector3.ZERO
	if shake > 0.005:
		off = shake_dir * sin(clock * 65.0) * shake
		shake = maxf(0.0, shake - real * 2.2)
	# 正前方高角度 3D 俯视（非斜 45°），俯角约 56°，完整呈现厨房边墙、岛台与战局比例
	var eye: Vector3 = cam_at + Vector3(0.0, 22.0, 14.8) + off
	cam.look_at_from_position(eye, cam_at + Vector3(0.0, 0.2, 0.4), Vector3.UP)


func _keys() -> void:
	if move_id == -1 and not demo:
		var k := Vector2(Input.get_axis("ui_left", "ui_right"), Input.get_axis("ui_up", "ui_down"))
		if Input.is_key_pressed(KEY_A):
			k.x -= 1.0
		if Input.is_key_pressed(KEY_D):
			k.x += 1.0
		if Input.is_key_pressed(KEY_W):
			k.y -= 1.0
		if Input.is_key_pressed(KEY_S):
			k.y += 1.0
		joy = k.limit_length(1.0)


func _nearest_rat(from: Vector3, reach: float) -> Dictionary:
	var best: Dictionary = {}
	var best_d: float = reach
	for r in rats:
		if r["dead"]:
			continue
		var d: float = r["pos"].distance_to(from)
		if d < best_d:
			best_d = d
			best = r
	return best


func _chef(dt: float) -> void:
	var holder: Node3D = chef["node"]
	var anim: AnimationPlayer = chef["anim"]
	if chef["down"] > 0.0:
		chef["down"] -= dt
		if chef["down"] <= 0.0:
			chef["hp"] = 100.0
			chef["pos"] = _cell_pos(start_cell)
			chef["safe"] = 2.0
			holder.visible = true
		return
	chef["safe"] = maxf(0.0, float(chef["safe"]) - dt)
	chef["ammo"] = minf(3.0, float(chef["ammo"]) + dt / 1.1)
	var mv := Vector3(joy.x, 0.0, joy.y)
	var desired: Vector3 = mv * 6.2
	chef["vel"] = chef["vel"].lerp(desired, 1.0 - exp(-dt * (11.0 if mv.length() > 0.05 else 14.0)))
	chef["pos"] = _push_out(chef["pos"] + chef["vel"] * dt, 0.6)
	if chef["state"] != "attack" and mv.length() > 0.1:
		chef["yaw"] = lerp_angle(chef["yaw"], atan2(mv.x, mv.z), 1.0 - exp(-dt * 16.0))
	dust.emitting = chef["vel"].length() > 2.2
	# a press is remembered for 0.12 s, so one made just before a swing ends still comes out
	if chef["state"] == "attack":
		chef["t"] += dt
		if chef["t"] >= 0.1 and not chef["hit"]:
			chef["hit"] = true
			_swing_lands(false)
		if chef["t"] >= 0.36:
			chef["state"] = "idle"
	if want_ult:
		want_ult = false
		if float(chef["energy"]) >= 100.0 and chef["state"] != "attack":
			chef["energy"] = 0.0
			chef["state"] = "attack"
			chef["t"] = 0.0
			chef["hit"] = true
			if anim != null and anim.has_animation("attack"):
				anim.play("attack", 0.03)
			_swing_lands(true)
	if atk_buf > 0.0 and chef["state"] != "attack" and float(chef["ammo"]) >= 1.0:
		atk_buf = 0.0
		chef["ammo"] = float(chef["ammo"]) - 1.0
		chef["state"] = "attack"
		chef["t"] = 0.0
		chef["hit"] = false
		var dir: Vector3 = atk_dir
		if dir.length() < 0.1:
			var near: Dictionary = _nearest_rat(chef["pos"], 4.5)
			if not near.is_empty():
				dir = near["pos"] - chef["pos"]
			else:
				dir = Vector3(sin(chef["yaw"]), 0, cos(chef["yaw"]))
		dir.y = 0.0
		chef["yaw"] = atan2(dir.x, dir.z)
		if anim != null and anim.has_animation("attack"):
			anim.play("attack", 0.03)
		_sfx("swing")
		_slash(chef["pos"], chef["yaw"], Color(1.0, 0.8, 0.25), REACH)
		if demo:
			print("ZTEVENT swing frame=", Engine.get_process_frames())
	atk_buf = maxf(0.0, atk_buf - dt)
	if chef["state"] != "attack" and anim != null:
		var want_anim: String = "walk" if chef["vel"].length() > 1.2 else "idle"
		if anim.has_animation(want_anim) and anim.current_animation != want_anim:
			anim.play(want_anim, 0.12)
	holder.position = chef["pos"]
	chef["turn"].rotation.y = chef["yaw"]
	# aiming fan follows the right stick
	fan.visible = aim_id != -1 and aim.length() > 0.25
	if fan.visible:
		fan.rotation.y = atan2(aim.x, aim.y)
	# crates and cheese
	if mode == "cheese":
		for ch in cheeses.duplicate():
			if not ch["fly"] and ch["pos"].distance_to(chef["pos"]) < 1.5:
				ch["node"].queue_free()
				cheeses.erase(ch)
				held += 1
				_sfx("coin")
				_pop(chef["pos"], "+1", Color(1.0, 0.9, 0.3), false)
	else:
		_pad_check()


func _swing_lands(ult: bool) -> void:
	if mode == "soccer" and soccer_ball != null:
		var to_b: Vector3 = ball_pos - chef["pos"]
		to_b.y = 0.0
		if to_b.length() < REACH + 1.2:
			var fwd := Vector3(sin(float(chef["yaw"])), 0.0, cos(float(chef["yaw"])))
			ball_vel = fwd * (24.0 if ult else 16.5)
			_sfx("hit")
			_burst(ball_pos + Vector3(0, 0.6, 0), Color(1.0, 0.85, 0.2), 10, 5.0)
	var fw := Vector3(sin(chef["yaw"]), 0.0, cos(chef["yaw"]))
	var reach: float = 5.6 if ult else REACH
	var hit_any: bool = false
	if ult:
		_slash(chef["pos"], chef["yaw"], Color(1.0, 0.4, 0.1), 5.6)
		_slash(chef["pos"], chef["yaw"] + PI, Color(1.0, 0.4, 0.1), 5.6)
		_wave_ring(chef["pos"], Color(1.0, 0.55, 0.15), 5.6)
		_pop(chef["pos"] + Vector3(0, 1.2, 0), "烈焰大颠勺", Color(1.0, 0.75, 0.2), true)
		_sfx("boom")
		if demo:
			print("ZTEVENT ult frame=", Engine.get_process_frames())
	for r in rats:
		if r["dead"]:
			continue
		var to: Vector3 = r["pos"] - chef["pos"]
		to.y = 0.0
		var d: float = to.length()
		if d > reach + 0.4:
			continue
		if not ult and d > 0.6 and fw.dot(to / d) < 0.5:
			continue
		hit_any = true
		var push: Vector3 = (to / d if d > 0.05 else fw)
		_hurt(r, 90.0 if ult else 34.0, push * (9.0 if ult else 6.5), true)
	for c in crate_hp.keys():
		var to2: Vector3 = _cell_pos(c) - chef["pos"]
		var d2: float = to2.length()
		if d2 < reach and (ult or fw.dot(to2 / maxf(d2, 0.01)) > 0.35):
			hit_any = true
			crate_hp[c] = int(crate_hp[c]) - (3 if ult else 1)
			var node: Node3D = blocks[c]
			var tw := node.create_tween()
			tw.tween_property(node, "scale", Vector3(1.15, 0.8, 1.15), 0.05)
			tw.tween_property(node, "scale", Vector3.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			if int(crate_hp[c]) <= 0:
				_burst(_cell_pos(c) + Vector3(0, 0.7, 0), Color(0.85, 0.58, 0.3), 16, 5.0)
				node.queue_free()
				blocks.erase(c)
				crate_hp.erase(c)
				solid.erase(c)
				_flow()
				if mode == "guard":
					gold += 20
					_pop(_cell_pos(c), "+20", Color(1.0, 0.9, 0.3), false)
	if hit_any:
		hitstop = 0.07 if ult else 0.035
		shake = 0.5 if ult else 0.22
		shake_dir = fw
		_sfx("hit")
		if not ult:
			chef["energy"] = minf(100.0, float(chef["energy"]) + 14.0)
		if demo:
			print("ZTEVENT hit frame=", Engine.get_process_frames())


func _hurt(r: Dictionary, dmg: float, push: Vector3, by_chef: bool) -> void:
	r["hp"] -= dmg
	r["push"] = push
	_pop(r["pos"] + Vector3(0, 1.6, 0), str(int(dmg)), Color(1.0, 0.85, 0.3) if by_chef else Color(1, 1, 1), by_chef)
	if by_chef:
		_burst(r["pos"] + Vector3(0, 0.5, 0), Color(1.0, 0.9, 0.5), 12, 5.0)
		# squash, stretch, settle
		var body: Node3D = r["inst"]
		var full: Vector3 = r["full"]
		var sq := body.create_tween()
		sq.tween_property(body, "scale", Vector3(full.x * 1.4, full.y * 0.55, full.z * 1.4), 0.04)
		sq.tween_property(body, "scale", Vector3(full.x * 0.85, full.y * 1.25, full.z * 0.85), 0.07)
		sq.tween_property(body, "scale", full, 0.09).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		if flash_mat == null:
			flash_mat = StandardMaterial3D.new()
			flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			flash_mat.albedo_color = Color(1.0, 0.96, 0.85)
		var lit: Array = body.find_children("*", "MeshInstance3D", true, false)
		for mi in lit:
			mi.material_overlay = flash_mat
		var un := create_tween()
		un.tween_interval(0.08)
		un.tween_callback(_unflash.bind(lit))
	if r["hp"] <= 0.0 and not r["dead"]:
		r["dead"] = true
		kills += 1
		if mode == "guard":
			gold += 10
		elif int(r["carry"]) > 0:
			for i in int(r["carry"]):
				_drop_cheese(r["pos"], r["pos"] + Vector3(randf_range(-1.2, 1.2), 0, randf_range(-1.2, 1.2)))
		var an: AnimationPlayer = r["anim"]
		if an != null and an.has_animation("die"):
			an.play("die", 0.05)
		var node: Node3D = r["node"]
		var tw := node.create_tween()
		tw.tween_interval(0.35)
		tw.tween_property(node, "scale", Vector3.ONE * 0.05, 0.2)
		tw.tween_callback(node.queue_free)


func _unflash(lit: Array) -> void:
	for mi in lit:
		if is_instance_valid(mi):
			mi.material_overlay = null


# ---------- rats

func _spawn_rat(at: Vector3, hp: float, speed: float) -> void:
	var holder := Node3D.new()
	add_child(holder)
	holder.position = at
	var turn := Node3D.new()
	holder.add_child(turn)
	var rat_f: String = "rat_enemy.glb" if ResourceLoader.exists(A + "rat_enemy.glb") else "rat.glb"
	var inst: Node3D = load(A + rat_f).instantiate()
	turn.add_child(inst)
	inst.scale = Vector3.ONE * RAT_SCALE
	var anim: AnimationPlayer = inst.find_child("AnimationPlayer", true, false)
	if anim != null:
		for an in anim.get_animation_list():
			anim.get_animation(an).loop_mode = Animation.LOOP_LINEAR if an == "walk" else Animation.LOOP_NONE
		if anim.has_animation("walk"):
			anim.play("walk")
	holder.add_child(_disc(Color(1.0, 0.3, 0.25, 0.2), 0.64))
	holder.add_child(_ring(Color(1.0, 0.35, 0.3, 0.95), 0.7, 0.09))
	rats.append({"node": holder, "turn": turn, "inst": inst, "anim": anim, "pos": at, "hp": hp, "max": hp, "speed": speed, "dead": false,
		"push": Vector3.ZERO, "slow": 0.0, "bite": 0.0, "carry": 0, "full": inst.scale, "yaw": 0.0})


func _rats(dt: float) -> void:
	flow_t -= dt
	if mode == "cheese" and flow_t <= 0.0:
		flow_t = 0.4
		_flow()
	for r in rats.duplicate():
		if r["dead"]:
			rats.erase(r)
			continue
		r["slow"] = maxf(0.0, float(r["slow"]) - dt)
		r["bite"] = maxf(0.0, float(r["bite"]) - dt)
		var pos: Vector3 = r["pos"]
		var c: Vector2i = _pos_cell(pos)
		var target: Vector3 = _cell_pos(_next_step(c))
		if mode == "cheese" and chef["down"] <= 0.0 and pos.distance_to(chef["pos"]) < 2.8:
			target = chef["pos"]
		var to: Vector3 = target - pos
		to.y = 0.0
		var speed: float = float(r["speed"]) * (0.45 if float(r["slow"]) > 0.0 else 1.0)
		if to.length() > 0.05:
			pos += to.normalized() * minf(speed * dt, to.length())
			r["yaw"] = lerp_angle(r["yaw"], atan2(to.x, to.z), 1.0 - exp(-dt * 10.0))
		# thrown back by a hit, the throw dying away quickly
		pos += r["push"] * dt
		r["push"] = r["push"].lerp(Vector3.ZERO, 1.0 - exp(-dt * 9.0))
		for o in rats:
			if not is_same(o, r) and not o["dead"]:
				var gap: Vector3 = pos - o["pos"]
				gap.y = 0.0
				if gap.length() < 1.2 and gap.length() > 0.001:
					pos += gap.normalized() * (1.2 - gap.length()) * 0.5
		pos = _push_out(pos, 0.5)
		r["pos"] = pos
		r["node"].position = pos
		r["turn"].rotation.y = r["yaw"]
		if mode == "guard":
			if goals.has(_pos_cell(pos)) and pos.distance_to(_cell_pos(_pos_cell(pos))) < 0.7:
				r["dead"] = true
				r["node"].queue_free()
				lives -= 1
				shake = 0.2
				_pop(pos, "-1", Color(1.0, 0.35, 0.3), true)
				continue
		else:
			if chef["down"] <= 0.0 and float(chef["safe"]) <= 0.0 and float(r["bite"]) <= 0.0 and pos.distance_to(chef["pos"]) < 1.7:
				r["bite"] = 0.9
				_chef_hurt(9.0)
				var an: AnimationPlayer = r["anim"]
				if an != null and an.has_animation("attack"):
					an.play("attack", 0.05)
					an.queue("walk")
			for ch in cheeses.duplicate():
				if not ch["fly"] and int(r["carry"]) < 2 and ch["pos"].distance_to(pos) < 0.9:
					ch["node"].queue_free()
					cheeses.erase(ch)
					r["carry"] = int(r["carry"]) + 1
					var badge := Node3D.new()
					badge.position.y = 2.4
					r["node"].add_child(badge)
					_cheese_mesh(badge, 0.5)


func _chef_hurt(dmg: float) -> void:
	chef["hp"] = float(chef["hp"]) - dmg
	shake = maxf(shake, 0.18)
	_pop(chef["pos"] + Vector3(0, 1.6, 0), "-" + str(int(dmg)), Color(1.0, 0.4, 0.35), false)
	if float(chef["hp"]) <= 0.0:
		chef["down"] = 3.0
		chef["node"].visible = false
		_burst(chef["pos"] + Vector3(0, 0.8, 0), Color(1, 1, 1), 20, 6.0)
		if mode == "cheese":
			var lose: int = int(ceil(float(held) * 0.5))
			held -= lose
			for i in lose:
				_drop_cheese(chef["pos"], chef["pos"] + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2)))
			_say("被放倒了，掉了 %d 块奶酪，3 秒后回场" % lose)


# ---------- guard: waves, pads, turrets

func _waves(dt: float) -> void:
	if to_spawn > 0:
		spawn_t -= dt
		if spawn_t <= 0.0:
			spawn_t = maxf(0.45, 1.1 - 0.08 * float(wave))
			to_spawn -= 1
			var s: Vector2i = spawns[randi() % spawns.size()]
			_spawn_rat(_cell_pos(s) + Vector3(randf_range(-0.3, 0.3), 0, randf_range(-0.3, 0.3)), 52.0 + 16.0 * float(wave) + 10.0 * float(stage), 2.3 + 0.12 * float(wave))
	elif rats.is_empty():
		if wave >= waves_n:
			_finish(true)
			return
		gap_t -= dt
		if gap_t <= 0.0:
			wave += 1
			to_spawn = 5 + wave * 2 + stage
			spawn_t = 0.3
			gap_t = 4.0
			if wave > 1:
				gold += 30
			_say("第 %d 波来了" % wave)
	if lives <= 0:
		_finish(false)


func _pad_check() -> void:
	build_pad = -1
	for i in pads.size():
		var p: Dictionary = pads[i]
		if p["tower"] == null and p["pos"].distance_to(chef["pos"]) < 2.3:
			build_pad = i
	build_row.visible = build_pad != -1 and not demo


func _build(kind: String) -> void:
	if build_pad < 0 or build_pad >= pads.size():
		return
	var cost: int = 60 if kind == "chili" else 50
	if gold < cost:
		_say("奶酪币不够，打老鼠和木箱能赚")
		return
	var p: Dictionary = pads[build_pad]
	if p["tower"] != null:
		return
	gold -= cost
	var node: Node3D = p["node"]
	var tlv: int = int(wk_lv.get(kind, 1))
	var custom_t: String = "turret_chili.glb" if kind == "chili" else "turret_honey.glb"
	var def_t: String = ("chili_b.glb" if tlv >= 5 else "chili_a.glb") if kind == "chili" else ("honey_b.glb" if tlv >= 5 else "honey_a.glb")
	var inst: Node3D = load(A + (custom_t if ResourceLoader.exists(A + custom_t) else def_t)).instantiate()
	node.add_child(inst)
	_fit(inst, 2.25 if tlv >= 5 else 2.1)
	if tlv >= 5:
		node.add_child(_ring(Color(1.0, 0.85, 0.22, 0.95), 0.95, 0.10))
	var full: Vector3 = inst.scale
	inst.scale = full * 0.2
	var tw := inst.create_tween()
	tw.tween_property(inst, "scale", full, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var reach: float = 5.6 if kind == "chili" else 4.6
	node.add_child(_disc(Color(1, 1, 1, 0.1), reach))
	node.add_child(_ring(Color(1, 1, 1, 0.55), reach, 0.07))
	p["tower"] = {"kind": kind, "cd": 0.3, "reach": reach, "inst": inst}
	_sfx("upgrade")
	_wave_ring(p["pos"], Color(1, 1, 1), 2.0)
	if demo:
		print("ZTEVENT build ", kind, " frame=", Engine.get_process_frames())


func _towers(dt: float) -> void:
	for p in pads:
		if p["tower"] == null:
			continue
		var t: Dictionary = p["tower"]
		t["cd"] = float(t["cd"]) - dt
		if float(t["cd"]) > 0.0:
			continue
		var target: Dictionary = {}
		var best: float = float(t["reach"])
		for r in rats:
			if not r["dead"] and r["pos"].distance_to(p["pos"]) < best and (t["kind"] == "chili" or float(r["slow"]) <= 0.2):
				best = r["pos"].distance_to(p["pos"])
				target = r
		if target.is_empty():
			continue
		t["cd"] = 0.55 if t["kind"] == "chili" else 1.2
		var s := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.2
		sm.height = 0.4
		s.mesh = sm
		var col: Color = Color(1.0, 0.4, 0.1) if t["kind"] == "chili" else Color(1.0, 0.8, 0.15)
		s.material_override = _fx_mat(col, false)
		var glow := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(1.2, 1.2)
		glow.mesh = qm
		var gm: StandardMaterial3D = _fx_mat(Color(col.r, col.g, col.b, 0.8), true)
		gm.albedo_texture = _glow()
		gm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		glow.material_override = gm
		s.add_child(glow)
		add_child(s)
		s.position = p["pos"] + Vector3(0, 1.5, 0)
		shots.append({"node": s, "rat": target, "kind": t["kind"], "col": col})
		var inst: Node3D = t["inst"]
		inst.look_at(Vector3(target["pos"].x, inst.global_position.y, target["pos"].z), Vector3.UP, true)


func _shots(dt: float) -> void:
	for s in shots.duplicate():
		var r: Dictionary = s["rat"]
		var node: Node3D = s["node"]
		if r["dead"] or not is_instance_valid(r["node"]):
			node.queue_free()
			shots.erase(s)
			continue
		var goal: Vector3 = r["pos"] + Vector3(0, 0.5, 0)
		var step: float = 16.0 * dt
		if node.position.distance_to(goal) <= step:
			if s["kind"] == "chili":
				_hurt(r, 13.0, Vector3.ZERO, false)
			else:
				r["slow"] = 2.2
				_hurt(r, 6.0, Vector3.ZERO, false)
			_burst(goal, s["col"], 8, 3.5)
			_wave_ring(r["pos"], s["col"], 0.9)
			node.queue_free()
			shots.erase(s)
		else:
			node.position = node.position.move_toward(goal, step)


# ---------- cheese: the pot, the fog, the count

func _drop_cheese(from: Vector3, to: Vector3) -> void:
	to = _push_out(to, 0.4)
	var node := Node3D.new()
	add_child(node)
	node.position = from + Vector3(0, 1.0, 0)
	_cheese_mesh(node, 0.75)
	var glow := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(1.6, 1.6)
	glow.mesh = qm
	var gm: StandardMaterial3D = _fx_mat(Color(1.0, 0.85, 0.3, 0.5), true)
	gm.albedo_texture = _glow()
	glow.material_override = gm
	glow.rotation_degrees.x = -90
	glow.position.y = 0.06
	node.add_child(glow)
	var ch: Dictionary = {"node": node, "pos": to, "fly": true}
	cheeses.append(ch)
	var mid: Vector3 = (from + to) * 0.5 + Vector3(0, 3.2, 0)
	var tw := node.create_tween()
	tw.tween_property(node, "position", mid, 0.25).set_ease(Tween.EASE_OUT)
	tw.tween_property(node, "position", to, 0.28).set_ease(Tween.EASE_IN)
	tw.tween_callback(_cheese_landed.bind(ch))


func _cheese_landed(ch: Dictionary) -> void:
	ch["fly"] = false


func _cheese_rules(dt: float) -> void:
	match_t -= dt
	pot_t -= dt
	if pot_t <= 0.0 and cheeses.size() < 9:
		pot_t = 3.2
		var from: Vector3 = _cell_pos(pot_cell)
		for tries in 12:
			var c := Vector2i(pot_cell.x + randi_range(-3, 3), pot_cell.y + randi_range(-2, 2))
			if _inside(c) and not solid.has(c) and c != pot_cell:
				_drop_cheese(from, _cell_pos(c) + Vector3(randf_range(-0.4, 0.4), 0, randf_range(-0.4, 0.4)))
				var pot: Node3D = blocks[pot_cell]
				var tw := pot.create_tween()
				tw.tween_property(pot, "scale", Vector3(1.15, 0.85, 1.15), 0.08)
				tw.tween_property(pot, "scale", Vector3.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
				break
	for ch in cheeses:
		if is_instance_valid(ch["node"]) and not ch["fly"]:
			ch["node"].rotation.y += dt * 2.0
	rat_t -= dt
	if rat_t <= 0.0 and rats.size() < 5 + stage:
		rat_t = maxf(2.2, 4.5 - clock * 0.02)
		# from a random edge, inside the fog line when it has closed in
		var ang: float = randf() * TAU
		var rad: float = minf(safe_r - 0.5, 15.0)
		var at := Vector3(cos(ang) * rad, 0, sin(ang) * rad * 0.6)
		at = _push_out(at, 0.5)
		if not solid.has(_pos_cell(at)):
			_spawn_rat(at, 60.0 + 8.0 * float(stage), 2.9)
	# the fog closes from 18.5 down to 7.5 over the first hundred seconds
	safe_r = lerpf(18.5, 7.5, clampf(clock / 100.0, 0.0, 1.0))
	fog_mat.set_shader_parameter("safe", safe_r)
	if chef["down"] <= 0.0 and Vector2(chef["pos"].x, chef["pos"].z).length() > safe_r:
		chef["fog"] = float(chef.get("fog", 0.0)) + dt
		if float(chef["fog"]) >= 0.5:
			chef["fog"] = 0.0
			_chef_hurt(7.0)
	if held >= 10:
		if count_t < 0.0:
			count_t = 12.0
			_say("够 10 块了！撑住 12 秒")
		count_t -= dt
		if count_t <= 0.0:
			_finish(true)
	else:
		count_t = -1.0
	if match_t <= 0.0:
		_finish(false)


# ---------- effects

func _pop(p: Vector3, txt: String, col: Color, big: bool) -> void:
	var l := Label3D.new()
	l.text = txt
	l.font = font
	l.font_size = 96 if big else 60
	l.pixel_size = 0.011
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.modulate = col
	l.outline_size = 22
	l.outline_modulate = Color(0.1, 0.08, 0.2)
	add_child(l)
	l.position = p + Vector3(randf_range(-0.3, 0.3), 0.6, 0)
	l.scale = Vector3.ONE * (1.7 if big else 1.2)
	var tw := create_tween()
	tw.tween_property(l, "scale", Vector3.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "position:y", l.position.y + 1.0, 0.45)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.45).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(l, "outline_modulate:a", 0.0, 0.45).set_ease(Tween.EASE_IN)
	tw.tween_callback(l.queue_free)


func _burst(p: Vector3, col: Color, count: int, speed: float) -> void:
	var ps := CPUParticles3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.09
	sm.height = 0.18
	sm.radial_segments = 6
	sm.rings = 3
	sm.material = _fx_mat(col, false)
	ps.mesh = sm
	ps.amount = count
	ps.lifetime = 0.4
	ps.one_shot = true
	ps.explosiveness = 1.0
	ps.spread = 180.0
	ps.gravity = Vector3(0, -9, 0)
	ps.initial_velocity_min = speed * 0.5
	ps.initial_velocity_max = speed
	ps.scale_amount_min = 0.6
	ps.scale_amount_max = 1.4
	add_child(ps)
	ps.position = p
	ps.emitting = true
	var tw := create_tween()
	tw.tween_interval(0.7)
	tw.tween_callback(ps.queue_free)


func _wave_ring(p: Vector3, col: Color, radius: float) -> void:
	var r: MeshInstance3D = _ring(Color(col.r, col.g, col.b, 0.9), 1.0, 0.12)
	add_child(r)
	r.position = Vector3(p.x, 0.1, p.z)
	r.scale = Vector3(0.2, 0.2, 0.2)
	var m: StandardMaterial3D = r.material_override
	var tw := create_tween()
	tw.tween_property(r, "scale", Vector3(radius, 0.2, radius), 0.28).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(m, "albedo_color:a", 0.0, 0.28)
	tw.tween_callback(r.queue_free)


func _slash(at: Vector3, yaw: float, col: Color, reach: float) -> void:
	if slash_mesh == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var n: int = 20
		for i in n:
			var quad: Array = []
			for t in [float(i) / float(n), float(i + 1) / float(n)]:
				var ang: float = lerpf(-1.3, 1.3, t)
				var wide: float = 0.4 * pow(sin(PI * t), 0.7)
				var dir := Vector3(sin(ang), 0.0, cos(ang))
				quad.append([dir, dir * (1.0 - wide), pow(t, 1.3)])
			for corner in [[0, 0], [0, 1], [1, 0], [0, 1], [1, 1], [1, 0]]:
				var e: Array = quad[int(corner[0])]
				var inner: bool = int(corner[1]) == 1
				st.set_color(Color(0.0, 0.0, 0.0, float(e[2])) if inner else Color(1.0, 1.0, 1.0, float(e[2])))
				st.add_vertex(e[1] if inner else e[0])
		slash_mesh = st.commit()
		slash_shader = Shader.new()
		slash_shader.code = SLASH_CODE
	var q := MeshInstance3D.new()
	q.mesh = slash_mesh
	var m := ShaderMaterial.new()
	m.shader = slash_shader
	m.set_shader_parameter("tint", col)
	q.material_override = m
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(q)
	q.position = at + Vector3(0.0, 1.1, 0.0)
	q.scale = Vector3(reach, 1.0, reach)
	q.rotation.y = yaw - 0.8
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(q, "rotation:y", yaw + 0.3, 0.16).set_ease(Tween.EASE_OUT)
	tw.tween_method(_slash_fade.bind(m), 1.6, 0.0, 0.16).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(q.queue_free)


func _slash_fade(v: float, m: ShaderMaterial) -> void:
	m.set_shader_parameter("fade", v)


# ---------- touch

func _stick_home(left: bool) -> Vector2:
	var vs: Vector2 = get_viewport().get_visible_rect().size
	return Vector2(160, vs.y - 150) if left else Vector2(vs.x - 150, vs.y - 210)


func _ult_home() -> Vector2:
	var vs: Vector2 = get_viewport().get_visible_rect().size
	return Vector2(vs.x - 330, vs.y - 120)


func _input(ev: InputEvent) -> void:
	if over or demo:
		return
	var vs: Vector2 = get_viewport().get_visible_rect().size
	if ev is InputEventScreenTouch:
		var t: InputEventScreenTouch = ev
		if t.pressed:
			if t.position.distance_to(_ult_home()) < 70.0:
				want_ult = true
			elif t.position.x > vs.x * 0.55 and t.position.y > vs.y * 0.35 and aim_id == -1:
				aim_id = t.index
				aim_from = t.position
				aim = Vector2.ZERO
			elif t.position.x < vs.x * 0.45 and t.position.y > vs.y * 0.3 and move_id == -1:
				move_id = t.index
				move_from = t.position
				joy = Vector2.ZERO
		else:
			if t.index == move_id:
				move_id = -1
				joy = Vector2.ZERO
			elif t.index == aim_id:
				aim_id = -1
				# let go: swing where the stick pointed, or at the nearest rat after a plain tap
				atk_dir = Vector3(aim.x, 0, aim.y) if aim.length() > 0.25 else Vector3.ZERO
				atk_buf = 0.12
				aim = Vector2.ZERO
	elif ev is InputEventScreenDrag:
		var d: InputEventScreenDrag = ev
		if d.index == move_id:
			joy = ((d.position - move_from) / 70.0).limit_length(1.0)
		elif d.index == aim_id:
			aim = ((d.position - aim_from) / 60.0).limit_length(1.0)
	elif ev is InputEventKey and ev.pressed and not ev.echo:
		if ev.keycode == KEY_J or ev.keycode == KEY_SPACE:
			atk_dir = Vector3.ZERO
			atk_buf = 0.12
		elif ev.keycode == KEY_K:
			want_ult = true


# ---------- hud

func _build_hud() -> void:
	ui = CanvasLayer.new()
	add_child(ui)
	hud = Control.new()
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(hud)
	hud.draw.connect(_draw_hud)
	top_lab = _text(46, Color(1, 1, 1), 14)
	top_lab.set_anchors_preset(Control.PRESET_CENTER_TOP)
	top_lab.position = Vector2(-300, 14)
	top_lab.size = Vector2(600, 60)
	top_lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ui.add_child(top_lab)
	sub_lab = _text(24, Color(1.0, 0.9, 0.35), 8)
	sub_lab.set_anchors_preset(Control.PRESET_CENTER_TOP)
	sub_lab.position = Vector2(-300, 74)
	sub_lab.size = Vector2(600, 34)
	sub_lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ui.add_child(sub_lab)
	if mode == "guard":
		var track := Panel.new()
		track.add_theme_stylebox_override("panel", _flat(Color(0.12, 0.2, 0.16, 0.85), 10, Color(0.08, 0.12, 0.1), 4))
		track.position = Vector2(70, 26)
		track.size = Vector2(230, 40)
		ui.add_child(track)
		life_fill = Panel.new()
		life_fill.add_theme_stylebox_override("panel", _flat(Color(0.3, 0.86, 0.3), 6, Color(0, 0, 0, 0), 0))
		life_fill.position = Vector2(5, 5)
		life_fill.size = Vector2(220, 30)
		track.add_child(life_fill)
		life_lab = _text(24, Color(1, 1, 1), 8)
		life_lab.size = Vector2(230, 38)
		life_lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		life_lab.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		track.add_child(life_lab)
		var ic := TextureRect.new()
		ic.texture = cheese_icon
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.position = Vector2(18, 10)
		ic.size = Vector2(72, 66)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ui.add_child(ic)
		gold_lab = _text(26, Color(1.0, 0.88, 0.3), 8)
		gold_lab.position = Vector2(78, 72)
		ui.add_child(gold_lab)
	tip_lab = _text(26, Color(1, 1, 1), 9)
	tip_lab.set_anchors_preset(Control.PRESET_CENTER_TOP)
	tip_lab.position = Vector2(-400, 118)
	tip_lab.size = Vector2(800, 36)
	tip_lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip_lab.modulate.a = 0.0
	ui.add_child(tip_lab)
	var quit := Button.new()
	quit.text = "退出"
	quit.focus_mode = Control.FOCUS_NONE
	quit.add_theme_font_override("font", font)
	quit.add_theme_font_size_override("font_size", 20)
	quit.add_theme_color_override("font_color", Color(1, 1, 1))
	for st in ["normal", "hover", "pressed"]:
		quit.add_theme_stylebox_override(st, _flat(Color(0.1, 0.14, 0.3, 0.55), 12, Color(1, 1, 1, 0.35), 2))
	quit.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	quit.position = Vector2(-96, 18)
	quit.size = Vector2(76, 42)
	quit.pressed.connect(_leave)
	ui.add_child(quit)
	# shown only while the chef stands by an empty pad
	build_row = Control.new()
	build_row.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	build_row.visible = false
	ui.add_child(build_row)
	var x: float = -190.0
	for it in [["chili", "辣椒塔  60", Color(0.95, 0.38, 0.25), "opt_chili.png"], ["honey", "蜂蜜塔  50", Color(0.98, 0.72, 0.15), "opt_honey.png"]]:
		var b := Button.new()
		b.text = "      " + String(it[1])
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_override("font", font)
		b.add_theme_font_size_override("font_size", 24)
		b.add_theme_color_override("font_color", Color(1, 1, 1))
		b.add_theme_color_override("font_outline_color", Color(0.1, 0.08, 0.2))
		b.add_theme_constant_override("outline_size", 8)
		for st in ["normal", "hover", "pressed"]:
			var sb := _flat(it[2], 18, Color(0.08, 0.08, 0.16), 4)
			sb.border_width_bottom = 9
			b.add_theme_stylebox_override(st, sb)
		b.position = Vector2(x, -110)
		b.size = Vector2(180, 70)
		b.pivot_offset = Vector2(90, 35)
		var pic := TextureRect.new()
		pic.texture = load(A + "ui/" + String(it[3]))
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.position = Vector2(8, 6)
		pic.size = Vector2(52, 52)
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(pic)
		b.button_down.connect(_squash.bind(b, true))
		b.button_up.connect(_squash.bind(b, false))
		b.pressed.connect(_build.bind(String(it[0])))
		build_row.add_child(b)
		x += 200.0


func _squash(b: Control, down: bool) -> void:
	var tw := b.create_tween()
	if down:
		tw.tween_property(b, "scale", Vector2(0.9, 0.9), 0.06)
	else:
		tw.tween_property(b, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_sfx("click")


func _hud_text() -> void:
	if mode == "guard":
		top_lab.text = "第 %d/%d 波" % [maxi(wave, 1), waves_n]
		sub_lab.text = ""
		life_lab.text = "%d/20" % maxi(lives, 0)
		life_fill.size.x = 220.0 * clampf(float(lives) / 20.0, 0.0, 1.0)
		gold_lab.text = "奶酪币 %d" % gold
	elif mode == "soccer":
		top_lab.text = "%d  -  %d" % [score_p, score_e]
		var sleft: int = int(ceil(maxf(soccer_t, 0.0)))
		sub_lab.text = "%d:%02d" % [sleft / 60, sleft % 60]
	else:
		top_lab.text = "      %d / 10" % held
		var left: int = int(ceil(maxf(match_t, 0.0)))
		sub_lab.text = ("撑住 %d 秒！" % int(ceil(count_t))) if count_t >= 0.0 else ("%d:%02d" % [left / 60, left % 60])


func _bar(at: Vector3, w: float, frac: float, col: Color) -> Vector2:
	var p: Vector2 = cam.unproject_position(at)
	var r := Rect2(p.x - w * 0.5, p.y, w, 11.0)
	hud.draw_rect(r.grow(2.5), Color(0.1, 0.12, 0.22, 0.9))
	hud.draw_rect(Rect2(r.position, Vector2(w * clampf(frac, 0.0, 1.0), r.size.y)), col)
	return p


func _draw_hud() -> void:
	if cam == null or chef.is_empty():
		return
	# bars over heads, drawn flat so they stay crisp
	for r in rats:
		if not r["dead"]:
			_bar(r["pos"] + Vector3(0, 1.85, 0), 66.0, float(r["hp"]) / float(r["max"]), Color(0.95, 0.25, 0.25))
	if chef["down"] <= 0.0:
		var p: Vector2 = _bar(chef["pos"] + Vector3(0, 2.8, 0), 92.0, float(chef["hp"]) / 100.0, Color(0.3, 0.9, 0.3))
		for i in 3:
			var seg := Rect2(p.x - 46.0 + 32.0 * float(i), p.y + 16.0, 28.0, 8.0)
			hud.draw_rect(seg.grow(2.0), Color(0.1, 0.12, 0.22, 0.9))
			var fill: float = clampf(float(chef["ammo"]) - float(i), 0.0, 1.0)
			hud.draw_rect(Rect2(seg.position, Vector2(28.0 * fill, 8.0)), Color(1.0, 0.6, 0.15))
	if mode == "cheese":
		var vs0: Vector2 = get_viewport().get_visible_rect().size
		var pill := Rect2(vs0.x * 0.5 - 130.0, 12.0, 260.0, 62.0)
		hud.draw_style_box(_flat(Color(0.1, 0.14, 0.3, 0.6), 18, Color(1, 1, 1, 0.25), 2), pill)
		hud.draw_texture_rect(cheese_icon, Rect2(pill.position + Vector2(22, 6), Vector2(54, 50)), false)
	# left stick: pale blue ring, blue knob with four arrows
	var lh: Vector2 = move_from if move_id != -1 else _stick_home(true)
	hud.draw_circle(lh, 104.0, Color(0.55, 0.78, 1.0, 0.18))
	hud.draw_arc(lh, 104.0, 0.0, TAU, 64, Color(0.8, 0.92, 1.0, 0.55), 3.0, true)
	var lk: Vector2 = lh + joy * 58.0
	hud.draw_circle(lk, 50.0, Color(0.2, 0.52, 0.98, 0.92))
	for k in 4:
		var dir: Vector2 = Vector2.RIGHT.rotated(PI * 0.5 * float(k))
		var side: Vector2 = dir.orthogonal()
		hud.draw_colored_polygon(PackedVector2Array([lk + dir * 34.0, lk + dir * 20.0 + side * 10.0, lk + dir * 20.0 - side * 10.0]), Color(0.75, 0.88, 1.0, 0.9))
	# right stick: pale red ring, red knob with a white pan
	var rh: Vector2 = aim_from if aim_id != -1 else _stick_home(false)
	hud.draw_circle(rh, 100.0, Color(1.0, 0.5, 0.45, 0.2))
	hud.draw_arc(rh, 100.0, 0.0, TAU, 64, Color(1.0, 0.62, 0.58, 0.7), 3.0, true)
	var rk: Vector2 = rh + aim * 54.0
	hud.draw_circle(rk, 52.0, Color(0.93, 0.3, 0.27, 0.95))
	hud.draw_line(rk + Vector2(-4, 6), rk + Vector2(-24, 28), Color(1, 1, 1), 8.0, true)
	hud.draw_circle(rk + Vector2(8, -8), 19.0, Color(1, 1, 1))
	hud.draw_circle(rk + Vector2(8, -8), 12.0, Color(0.93, 0.3, 0.27))
	# the big move: yellow button with a white flame, a ring that fills as it charges
	var uh: Vector2 = _ult_home()
	var charge: float = clampf(float(chef["energy"]) / 100.0, 0.0, 1.0)
	var charged: bool = charge >= 1.0
	var pulse: float = 1.0 + (0.06 * sin(float(Time.get_ticks_msec()) * 0.008) if charged else 0.0)
	hud.draw_circle(uh, 84.0 * pulse, Color(1.0, 0.9, 0.35, 0.25 if charged else 0.12))
	hud.draw_arc(uh, 78.0, -PI * 0.5, -PI * 0.5 + TAU * charge, 48, Color(1.0, 0.88, 0.3, 0.95), 6.0, true)
	hud.draw_circle(uh, 56.0 * pulse, Color(0.98, 0.66, 0.1, 1.0 if charged else 0.55))
	var flame := PackedVector2Array()
	for v in [Vector2(0, -32), Vector2(14, -12), Vector2(10, -2), Vector2(22, 8), Vector2(14, 28), Vector2(-14, 28), Vector2(-22, 6), Vector2(-10, -4), Vector2(-12, -16)]:
		flame.append(uh + v * pulse)
	hud.draw_colored_polygon(flame, Color(1, 1, 1, 1.0 if charged else 0.6))
	hud.draw_circle(uh + Vector2(0, 14) * pulse, 9.0, Color(0.98, 0.66, 0.1))


# ---------- the end

func _finish(win: bool) -> void:
	if over:
		return
	over = true
	won = win
	Engine.time_scale = 1.0
	var stars_n: int = 0
	if win:
		stars_n = 1
		if mode == "guard":
			stars_n = 3 if lives >= 18 else (2 if lives >= 10 else 1)
		else:
			stars_n = 3 if match_t >= 80.0 else (2 if match_t >= 40.0 else 1)
	var reward: int = (60 + 30 * stars_n) if win else 15
	print("ZTARENA mode=", mode, " stage=", stage, " ", "WON" if win else "LOST", " stars=", stars_n, " clock=", int(clock), " kills=", kills, " lives=", lives, " held=", held)
	if not demo:
		var cfg := ConfigFile.new()
		cfg.load(SAVE)
		cfg.set_value("wallet", "cheese", int(cfg.get_value("wallet", "cheese", 300)) + reward)
		var key: String = mode + "_stars"
		var got: Array = cfg.get_value("arena", key, [])
		while got.size() < STAGE_NAMES[mode].size():
			got.append(0)
		got[stage - 1] = maxi(int(got[stage - 1]), stars_n)
		cfg.set_value("arena", key, got)
		if win:
			cfg.set_value("arena", mode + "_open", maxi(int(cfg.get_value("arena", mode + "_open", 1)), stage + 1))
			cfg.set_value("pass", "xp", int(cfg.get_value("pass", "xp", 0)) + 40 + 20 * stars_n)
		# today's jobs on the pass page count battles, rats and cheese
		var today: String = Time.get_date_string_from_system()
		if String(cfg.get_value("tasks", "day", "")) != today:
			if cfg.has_section("tasks"):
				cfg.erase_section("tasks")
			cfg.set_value("tasks", "day", today)
		cfg.set_value("tasks", "battles", int(cfg.get_value("tasks", "battles", 0)) + 1)
		cfg.set_value("tasks", "kills", int(cfg.get_value("tasks", "kills", 0)) + kills)
		cfg.set_value("tasks", "cheese", int(cfg.get_value("tasks", "cheese", 0)) + held)
		cfg.save(SAVE)
	_sfx("win" if win else "boom")
	var shade := ColorRect.new()
	shade.color = Color(0.06, 0.16, 0.5, 0.0)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.add_child(shade)
	var card := Panel.new()
	card.add_theme_stylebox_override("panel", _flat(Color(0.12, 0.2, 0.5, 0.96), 28, Color(1, 1, 1, 0.5), 4))
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.position = Vector2(-290, -210)
	card.size = Vector2(580, 420)
	card.pivot_offset = Vector2(290, 210)
	card.scale = Vector2(0.7, 0.7)
	card.modulate.a = 0.0
	shade.add_child(card)
	var head := _text(64, Color(1.0, 0.86, 0.25) if win else Color(0.85, 0.88, 1.0), 16)
	head.text = "胜利！" if win else "失败"
	head.position = Vector2(0, 22)
	head.size = Vector2(580, 84)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	card.add_child(head)
	var tw := create_tween()
	tw.tween_property(shade, "color:a", 0.72, 0.22).set_trans(Tween.TRANS_CUBIC)
	tw.parallel().tween_property(card, "modulate:a", 1.0, 0.12)
	tw.parallel().tween_property(card, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for i in 3:
		var star := _text(84, Color(1.0, 0.84, 0.2) if i < stars_n else Color(0.3, 0.36, 0.6), 14)
		star.text = "★"
		star.position = Vector2(140 + 100 * i, 104)
		star.size = Vector2(100, 100)
		star.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		star.pivot_offset = Vector2(50, 50)
		star.scale = Vector2(2.2, 2.2)
		star.modulate.a = 0.0
		card.add_child(star)
		tw.tween_property(star, "modulate:a", 1.0, 0.05).set_delay(0.12)
		tw.parallel().tween_property(star, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var info := _text(28, Color(1, 1, 1), 8)
	info.text = ("守住了 %d/20 · 击退 %d 只" % [maxi(lives, 0), kills]) if mode == "guard" else ("奶酪 %d 块 · 击退 %d 只" % [held, kills])
	info.position = Vector2(0, 214)
	info.size = Vector2(580, 40)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	card.add_child(info)
	var pay := _text(30, Color(1.0, 0.9, 0.35), 8)
	pay.text = "奶酪 +%d" % reward
	pay.position = Vector2(0, 256)
	pay.size = Vector2(580, 40)
	pay.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	card.add_child(pay)
	var x: float = 50.0
	for it in [["再来一局", Color(0.25, 0.62, 0.98), "again"], ["返回大厅", Color(1.0, 0.78, 0.16), "home"]]:
		var b := Button.new()
		b.text = String(it[0])
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_override("font", font)
		b.add_theme_font_size_override("font_size", 30)
		b.add_theme_color_override("font_color", Color(1, 1, 1))
		b.add_theme_color_override("font_outline_color", Color(0.1, 0.08, 0.2))
		b.add_theme_constant_override("outline_size", 10)
		for st in ["normal", "hover", "pressed"]:
			var sb := _flat(it[1], 18, Color(0.06, 0.08, 0.16), 5)
			sb.border_width_bottom = 11
			b.add_theme_stylebox_override(st, sb)
		b.position = Vector2(x, 318)
		b.size = Vector2(230, 78)
		b.pivot_offset = Vector2(115, 39)
		b.button_down.connect(_squash.bind(b, true))
		b.button_up.connect(_squash.bind(b, false))
		b.pressed.connect(_after.bind(String(it[2])))
		card.add_child(b)
		x += 250.0
	if demo:
		var bye := create_tween()
		bye.tween_interval(2.5)
		bye.tween_callback(get_tree().quit)


func _after(what: String) -> void:
	_go("res://zt_arena.tscn" if what == "again" else "res://zt_menu.tscn")


func _leave() -> void:
	_sfx("click")
	_go("res://zt_menu.tscn")


func _go(scene: String) -> void:
	Engine.time_scale = 1.0
	veil.move_to_front()
	var tw := create_tween()
	tw.tween_property(veil, "modulate:a", 1.0, 0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_callback(get_tree().change_scene_to_file.bind(scene))


# ---------- self-play, for the recorded runs

func _demo(_dt: float) -> void:
	var here: Vector3 = chef["pos"]
	var goal: Vector3 = here
	var stop: float = 2.2
	var fight: Dictionary = _nearest_rat(here, 40.0)
	if mode == "guard":
		# spend on the nearest empty pad first, then go and meet the rats
		var want_pad: int = -1
		var best: float = 999.0
		for i in pads.size():
			if pads[i]["tower"] == null and pads[i]["pos"].distance_to(here) < best:
				best = pads[i]["pos"].distance_to(here)
				want_pad = i
		if want_pad != -1 and gold >= 60 and (fight.is_empty() or fight["pos"].distance_to(here) > 5.0):
			goal = pads[want_pad]["pos"]
			stop = 1.9
			if best < 2.25:
				build_pad = want_pad
				_build("chili" if want_pad % 2 == 0 else "honey")
		elif not fight.is_empty():
			goal = fight["pos"]
	else:
		var near_c: Dictionary = {}
		var best_c: float = 999.0
		for ch in cheeses:
			if not ch["fly"] and Vector2(ch["pos"].x, ch["pos"].z).length() < safe_r - 1.0 and ch["pos"].distance_to(here) < best_c:
				best_c = ch["pos"].distance_to(here)
				near_c = ch
		if not fight.is_empty() and fight["pos"].distance_to(here) < 3.6:
			goal = fight["pos"]
		elif not near_c.is_empty():
			goal = near_c["pos"]
			stop = 0.4
		elif not fight.is_empty() and int(fight["carry"]) > 0:
			goal = fight["pos"]
		else:
			goal = _cell_pos(pot_cell) + Vector3(0, 0, 2.6)
		if Vector2(here.x, here.z).length() > safe_r - 1.5:
			goal = Vector3.ZERO
			stop = 0.5
	# walk there along the open cells
	var to: Vector3 = goal - here
	to.y = 0.0
	joy = Vector2.ZERO
	if to.length() > stop:
		var path_goal: Vector2i = _pos_cell(goal)
		var step: Vector3 = _walk_toward(path_goal, goal)
		joy = Vector2(step.x, step.z).normalized()
	if not fight.is_empty():
		var gap: Vector3 = fight["pos"] - here
		gap.y = 0.0
		if gap.length() < REACH - 0.3 and chef["state"] != "attack":
			atk_dir = gap
			atk_buf = 0.12
		if float(chef["energy"]) >= 100.0 and gap.length() < 4.6:
			want_ult = true


func _walk_toward(goal_cell: Vector2i, goal: Vector3) -> Vector3:
	# a short search from the goal back to the chef; step to the neighbour that is closer
	var from: Vector2i = _pos_cell(chef["pos"])
	if from == goal_cell:
		return goal - chef["pos"]
	var seen: Dictionary = {goal_cell: 0}
	var todo: Array = [goal_cell]
	var head: int = 0
	while head < todo.size() and not seen.has(from):
		var c: Vector2i = todo[head]
		head += 1
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if _inside(n) and not seen.has(n) and (not solid.has(n) or n == from):
				seen[n] = int(seen[c]) + 1
				todo.append(n)
	if not seen.has(from):
		return goal - chef["pos"]
	var best: Vector2i = from
	var best_d: int = int(seen[from])
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var n: Vector2i = from + d
		if seen.has(n) and int(seen[n]) < best_d and (not solid.has(n) or n == goal_cell):
			best_d = int(seen[n])
			best = n
	return _cell_pos(best) - chef["pos"]


# ---------- auto-fill AI teammates (4-player squad) & Cheese Soccer mode

func _spawn_allies() -> void:
	allies.clear()
	var count: int = maxi(1, team_ai_count) if not demo else 0
	for i in count:
		var holder := Node3D.new()
		add_child(holder)
		var turn := Node3D.new()
		holder.add_child(turn)
		var inst: Node3D = load(A + "chef.glb").instantiate()
		turn.add_child(inst)
		_fit(inst, 1.58 * CHEF_SCALE)
		Outfit.apply(inst, "gold" if i % 2 == 0 else "flame")
		holder.add_child(_ring(Color(0.35, 0.95, 0.65, 0.85), 0.72, 0.08))
		var p: Vector3 = chef["pos"] + Vector3(-2.0, 0.0, (float(i) - 0.5) * 2.4)
		holder.position = p
		allies.append({"node": holder, "turn": turn, "pos": p, "cd": 0.4, "yaw": 0.0})


func _allies(dt: float) -> void:
	for al in allies:
		al["cd"] = maxf(0.0, float(al["cd"]) - dt)
		var target_pos: Vector3 = chef["pos"] + Vector3(-2.0, 0.0, 1.8)
		var best_rat: Dictionary = _nearest_rat(al["pos"], 9.5)
		if not best_rat.is_empty():
			target_pos = best_rat["pos"]
		var diff: Vector3 = target_pos - al["pos"]
		diff.y = 0.0
		if diff.length() > 1.8:
			var step: Vector3 = diff.normalized() * 5.2 * dt
			al["pos"] = _push_out(al["pos"] + step, 0.55)
			al["node"].position = al["pos"]
			al["yaw"] = atan2(diff.x, diff.z)
			al["turn"].rotation.y = al["yaw"]
		elif not best_rat.is_empty() and float(al["cd"]) <= 0.0:
			al["cd"] = 0.78
			var push: Vector3 = (best_rat["pos"] - al["pos"]).normalized() * 5.0
			_hurt(best_rat, 22.0, push, false)
			_slash(al["pos"], float(al["yaw"]), Color(0.45, 0.95, 1.0), 2.3)


func _setup_soccer() -> void:
	score_p = 0
	score_e = 0
	soccer_t = 105.0
	ball_pos = Vector3.ZERO
	ball_vel = Vector3.ZERO
	soccer_ball = Node3D.new()
	add_child(soccer_ball)
	var b_ps: PackedScene = _scene("ball.glb")
	if b_ps != null:
		var bi: Node3D = b_ps.instantiate()
		soccer_ball.add_child(bi)
		_fit(bi, 1.35)
	else:
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.65
		mi.mesh = sm
		mi.position.y = 0.65
		mi.material_override = _mat(Color(1.0, 0.82, 0.16), 0.3)
		soccer_ball.add_child(mi)
	# Red oven goal on right & blue goal on left
	var gx: float = float(COLS) * CELL * 0.5 - 0.5
	for pair in [[gx, Color(0.95, 0.24, 0.22)], [-gx, Color(0.2, 0.55, 0.98)]]:
		var gm: StandardMaterial3D = _mat(pair[1], 0.35)
		for gz in [-2.6, 2.6]:
			var post := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.18
			cm.bottom_radius = 0.18
			cm.height = 2.6
			post.mesh = cm
			post.material_override = gm
			post.position = Vector3(float(pair[0]), 1.3, gz)
			add_child(post)
		var bar := MeshInstance3D.new()
		var bm := CylinderMesh.new()
		bm.top_radius = 0.18
		bm.bottom_radius = 0.18
		bm.height = 5.4
		bar.mesh = bm
		bar.material_override = gm
		bar.rotation_degrees = Vector3(90, 0, 0)
		bar.position = Vector3(float(pair[0]), 2.55, 0.0)
		add_child(bar)
	# Red Kitchen Oven beside the right goal matching Ref #3
	var oven := MeshInstance3D.new()
	var ob := BoxMesh.new()
	ob.size = Vector3(2.2, 2.8, 2.6)
	oven.mesh = ob
	oven.material_override = _mat(Color(0.92, 0.22, 0.20), 0.35)
	oven.position = Vector3(gx + 0.6, 1.4, -3.8)
	add_child(oven)
	# Spawn 3 defender rats
	for k in 3:
		_spawn_rat(Vector3(6.0 + float(k) * 1.8, 0.0, (float(k) - 1.0) * 3.0), 110.0, 3.2)


func _soccer_rules(dt: float) -> void:
	soccer_t -= dt
	if soccer_t <= 0.0:
		_finish(score_p >= score_e)
		return
	if rats.size() < 3:
		_spawn_rat(Vector3(9.0, 0.0, randf_range(-4.0, 4.0)), 110.0, 3.2)
	ball_pos += ball_vel * dt
	ball_vel = ball_vel.lerp(Vector3.ZERO, minf(1.0, dt * 2.5))
	var lim_x: float = float(COLS) * CELL * 0.5 - 0.8
	var lim_z: float = float(ROWS) * CELL * 0.5 - 0.8
	if absf(ball_pos.z) > lim_z:
		ball_pos.z = clampf(ball_pos.z, -lim_z, lim_z)
		ball_vel.z = -ball_vel.z * 0.82
	if ball_pos.x > lim_x and absf(ball_pos.z) < 2.8:
		score_p += 1
		_sfx("win")
		_say("漂亮破门！ %d - %d" % [score_p, score_e])
		ball_pos = Vector3.ZERO
		ball_vel = Vector3.ZERO
		if score_p >= 2:
			_finish(true)
			return
	elif ball_pos.x < -lim_x and absf(ball_pos.z) < 2.8:
		score_e += 1
		_say("被老鼠进了球！ %d - %d" % [score_p, score_e])
		ball_pos = Vector3.ZERO
		ball_vel = Vector3.ZERO
	elif absf(ball_pos.x) > lim_x:
		ball_pos.x = clampf(ball_pos.x, -lim_x, lim_x)
		ball_vel.x = -ball_vel.x * 0.82
	# Dribble touch by chef
	if chef["pos"].distance_to(ball_pos) < 1.35:
		var push: Vector3 = (ball_pos - chef["pos"]).normalized()
		push.y = 0.0
		ball_vel = push * 8.0
	if soccer_ball != null:
		soccer_ball.position = ball_pos
		soccer_ball.rotation.z -= ball_vel.x * dt * 0.6
