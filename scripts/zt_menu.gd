extends Control
# 灶台乱斗 front end: home, game modes, turret workshop and chef's shop, laid out after the UI paintings and built from
# the pieces tools/cut_ui_art.py cuts out of them. Everything the player keeps lives in user://zt_save.cfg.
const NAMES: Array = ["前厅入门竞技场", "烈焰烧烤竞技场", "食材加工工坊", "冰霜冷库竞技场", "中央料理竞技场", "地下酒窖迷宫", "焦糖甜品熔炉", "机械传送厨房", "终极御膳大殿", "首领挑战：鼠王角斗场", "中央抢奶酪 + 跨服偷袭", "主厨自由颠勺（厨神反击）", "无尽鼠潮 + 全球榜冲分"]
const Outfit = preload("res://scripts/zt_skin.gd")
const LOBBY: String = "res://assets/zt/ui/lobby/"
const ARENA_NAMES: Dictionary = {
	"guard": ["前厅备餐台", "烧烤后巷", "冷库通道", "面点工坊", "海鲜档口", "深夜总厨房"],
	"cheese": ["金汤大厅", "香料市集", "奶酪地窖"],
	"soccer": ["绿茵厨房", "炙热烤箱场"]}
const ARENA_TITLE: Dictionary = {"guard": "灶台守卫战", "cheese": "奶酪争霸", "soccer": "奶酪足球"}
const ARENA_ABOUT: Dictionary = {"guard": "动作塔防 · 建塔守住 5 波鼠潮", "cheese": "抢奶酪乱斗 · 毒雾缩圈，攒够 10 块", "soccer": "厨房球场 · 挥锅把大奶酪球拍进烤箱球门"}
const CARD_HUES: Array = [Color(0.2, 0.78, 0.95), Color(1.0, 0.6, 0.2), Color(0.45, 0.85, 0.4), Color(0.95, 0.45, 0.6), Color(0.65, 0.5, 0.98), Color(1.0, 0.8, 0.2)]
const BG_CODE: String = """
shader_type canvas_item;
uniform sampler2D pat : repeat_enable, filter_linear_mipmap;
uniform vec2 view = vec2(1280.0, 720.0);
void fragment() {
	vec2 uv = UV;
	// royal blue at the edges, electric blue through the middle
	float mid = 1.0 - smoothstep(0.0, 0.75, distance(uv, vec2(0.5, 0.46)) * vec2(1.0, 1.0).x);
	vec3 col = mix(vec3(0.07, 0.2, 0.74), vec3(0.1, 0.5, 0.98), mid);
	col = mix(col, vec3(0.05, 0.14, 0.62), smoothstep(0.55, 1.05, uv.y) * 0.5);
	// the wallpaper slides down and to the right at a steady pace
	vec2 q = uv * view / 250.0;
	q = mat2(vec2(0.966, 0.259), vec2(-0.259, 0.966)) * q;
	q -= TIME * vec2(0.035, 0.022);
	float mark = texture(pat, q).a;
	col += vec3(0.5, 0.75, 1.0) * mark * 0.085;
	COLOR = vec4(col, 1.0);
}
"""
const SAVE: String = "user://zt_save.cfg"
const A: String = "res://assets/zt/"
const ART: String = "res://assets/zt/ui/art/"
# title, line under it, level it starts (0 opens the campaign grid), banner colour, map shown on the card
const MODES: Array = [
	["主线战役", "九间厨房，一路打到御膳大殿", 0, Color(1.0, 0.8, 0.22), 1],
	["首领挑战", "鼠王角斗场，三波定胜负", 10, Color(0.95, 0.42, 0.34), 10],
	["夺取奶酪", "中央抢奶酪，提防偷袭", 11, Color(0.4, 0.74, 0.98), 11],
	["厨神反击", "不建塔，只靠主厨一口锅", 12, Color(0.55, 0.86, 0.45), 12],
	["无尽鼠潮", "没有终点，看你撑到第几波", 13, Color(0.74, 0.56, 1.0), 13]]
# kind, name, damage, seconds between shots, range, painting
const TOWERS: Array = [
	["chili", "辣椒喷射器", 24.0, 0.42, 4.6, "art_chili.png"],
	["meat", "肉丸投石机", 54.0, 1.15, 6.3, "art_meat.png"],
	["honey", "蜂蜜罐", 14.0, 0.75, 5.0, "art_honey.png"]]
const SKINS: Array = [
	["classic", "经典白厨", 0, 0, "洁白厨师服 · 银黑铁锅"],
	["gold", "黄金厨神", 60, 2, "黄金铁锅与围巾 · 星光环绕"],
	["flame", "烈焰主厨", 40, 2, "深红战袍 · 铁锅燃着火"]]
const HEROES: Array = [
	["hero_mech_chef", "星际机甲主厨", 0, 2, "近战击飞 · 光子平底锅", "classic"],
	["hero_chili", "烈焰辣椒妹", 0, 1, "远程灼烧 · 爆辣火球", "flame"],
	["hero_honey", "蜂蜜重装大叔", 0, 1, "坦克减速 · 黄金蜂巢", "gold"],
	["hero_smoothie", "急冻冰沙师", 120, 2, "团队治疗 · 冰霜奶昔", "classic"],
	["hero_sushi", "寿司疾风忍", 180, 2, "高机动刺客 · 疾风瞬斩", "flame"]]
var hero_id: String = "hero_mech_chef"
var owned_heroes: Array = ["hero_mech_chef", "hero_chili", "hero_honey"]
const RARITY: Array = [["精良", Color(0.25, 0.55, 0.98)], ["史诗", Color(0.66, 0.38, 0.98)], ["传说", Color(1.0, 0.72, 0.16)]]
const MODE_ART: Array = ["mode_campaign.png", "mode_boss.png", "mode_steal.png", "mode_chef.png", "mode_endless.png"]
const TIPS: Array = ["蜂蜜减速搭配辣椒火焰可触发焦糖炙烤暴击！", "肉丸砸中着火的老鼠会「铁板爆炒」，溅射更大", "蜂蜜减速后用肉丸砸中，会留下拔丝陷阱", "敲碎木箱能拿奶酪，油桶一敲就炸", "炮塔可以升两级，升满后外形会变"]
const INK := Color(0.05, 0.05, 0.09)
const NAVY := Color(0.16, 0.18, 0.26)
const SLATE := Color(0.24, 0.27, 0.37)
const CREAM := Color(0.97, 0.93, 0.82)
const YELLOW := Color(1.0, 0.78, 0.16)
const CORAL := Color(0.93, 0.42, 0.3)

var font: Font
var cfg := ConfigFile.new()
var cheese: int = 300
var gems: int = 20
var unlocked: int = 1
var stars: Array = []
var wk: Dictionary = {"chili": 1, "honey": 1, "meat": 1}
var skin: String = "classic"
var owned: Array = ["classic"]
var bg: TextureRect
var shade: ColorRect
var cheese_lab: Label
var gem_lab: Label
var back_tab: Button
var home_tab: Button
var help_btn: Button
var title_box: Control
var title_lab: Label
var toast: Label
var toast_t: float = 0.0
var pages: Dictionary = {}
var page: String = ""
var popups: Dictionary = {}
var popup: String = ""
var chef_pivot: Node3D
var chef_anim: AnimationPlayer
var chef_model: Node3D
var wk_sel: int = 0
var wk_root: Control
var wk_art: TextureRect
var wk_t: float = 0.0
var shop_root: Control
var wardrobe_info: Control
var level_grid: GridContainer
var loading: Control
var cur_mode: int = 0
var mode_cards: Array = []
var wk_cards: Array = []
var shop_cards: Array = []
var spin: Array = []
var home_star_fill: Panel
var home_star_lab: Label
var home_mode_pic: TextureRect
var mute_btn: Button
var muted: bool = false
var sfx_streams: Dictionary = {}
var sfx_players: Array = []
var points: int = 0
var home_bg: GradientTexture2D
var pay_info: Control
var gacha: Control
var stage_tex: GradientTexture2D
var live_bg: ColorRect
var live_mat: ShaderMaterial
var gear_btn: TextureButton
var arena_mode: String = "guard"
var arena_stage: int = 1
var home_spin: float = 0.0
var home_drag: bool = false
var home_moved: float = 0.0
var home_mode_name: Label
var home_lv_lab: Label
var home_lv_fill: Panel
var sel_tabs: Dictionary = {}
var sel_row: HBoxContainer
var sel_scroll: ScrollContainer
var sel_info: Label
var sel_cards: Array = []
var pass_root: Control
var pass_xp: int = 1740
var team_info: Control
var settings_info: Control


func _load() -> void:
	cfg.load(SAVE)
	cheese = int(cfg.get_value("wallet", "cheese", 300))
	gems = int(cfg.get_value("wallet", "gems", 20))
	unlocked = clampi(int(cfg.get_value("progress", "unlocked", 1)), 1, NAMES.size())
	stars = cfg.get_value("progress", "stars", [])
	while stars.size() < NAMES.size():
		stars.append(0)
	for k in wk.keys():
		wk[k] = clampi(int(cfg.get_value("workshop", k, 1)), 1, 5)
	skin = String(cfg.get_value("chef", "skin", "classic"))
	owned = cfg.get_value("chef", "owned", ["classic"])
	hero_id = String(cfg.get_value("chef", "hero_id", "hero_mech_chef"))
	owned_heroes = cfg.get_value("chef", "owned_heroes", ["hero_mech_chef", "hero_chili", "hero_honey"])
	points = int(cfg.get_value("bonus", "points", 0))
	cheese_lab.text = str(cheese)
	gem_lab.text = str(gems)


func _store(roll_from_cheese: int = -1, roll_from_gems: int = -1) -> void:
	cfg.set_value("wallet", "cheese", cheese)
	cfg.set_value("wallet", "gems", gems)
	cfg.set_value("progress", "unlocked", unlocked)
	cfg.set_value("progress", "stars", stars)
	for k in wk.keys():
		cfg.set_value("workshop", k, wk[k])
	cfg.set_value("chef", "skin", skin)
	cfg.set_value("chef", "owned", owned)
	cfg.set_value("chef", "hero_id", hero_id)
	cfg.set_value("chef", "owned_heroes", owned_heroes)
	cfg.set_value("bonus", "points", points)
	cfg.save(SAVE)
	# the counters roll to their new values instead of snapping
	_roll(cheese_lab, roll_from_cheese if roll_from_cheese >= 0 else cheese, cheese)
	_roll(gem_lab, roll_from_gems if roll_from_gems >= 0 else gems, gems)


func _roll(lab: Label, from: int, to: int) -> void:
	if from == to:
		lab.text = str(to)
		return
	var tw := lab.create_tween()
	tw.tween_method(_set_number.bind(lab), float(from), float(to), 0.6).set_ease(Tween.EASE_OUT)
	lab.pivot_offset = lab.size * 0.5
	lab.scale = Vector2(1.3, 1.3)
	var pop := lab.create_tween()
	pop.tween_property(lab, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _set_number(v: float, lab: Label) -> void:
	lab.text = str(int(round(v)))


func _box(col: Color, radius: int, border: Color = INK, bw: int = 5, depth: int = 0, skew: float = 0.0) -> StyleBoxFlat:
	# the house style: a thick dark outline, and for anything pressable a heavier lower edge that reads as thickness
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(radius)
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.border_width_bottom = bw + depth
	sb.skew = Vector2(skew, 0.0)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4 + depth
	sb.anti_aliasing_size = 1.5
	return sb


func _label(text: String, size: int, col: Color, outline: int = 10) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", INK)
	l.add_theme_constant_override("outline_size", outline)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _pic(file: String, pos: Vector2, size: Vector2) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load(file)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.position = pos
	t.size = size
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


func _btn(text: String, size: Vector2, col: Color, font_size: int, skew: float = 0.0, depth: int = 8) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = size
	b.size = size
	b.add_theme_font_override("font", font)
	b.add_theme_font_size_override("font_size", font_size)
	for st in ["normal", "hover", "pressed", "disabled"]:
		var c: Color = col.darkened(0.12) if st == "pressed" else (col.darkened(0.5) if st == "disabled" else col)
		b.add_theme_stylebox_override(st, _box(c, 14, INK, 5, 3 if st == "pressed" else depth, skew))
	var bright: bool = col.v > 0.6 and col.s < 0.35
	for st in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color"]:
		b.add_theme_color_override(st, INK if bright else Color(1, 1, 1))
	b.add_theme_color_override("font_outline_color", INK)
	b.add_theme_constant_override("outline_size", 0 if bright else 10)
	b.focus_mode = Control.FOCUS_NONE
	bind_juicy_button(b)
	return b


func bind_juicy_button(b: BaseButton) -> void:
	b.button_down.connect(_btn_down.bind(b))
	b.button_up.connect(_btn_up.bind(b))


func _btn_down(b: Control) -> void:
	b.pivot_offset = b.size * 0.5
	var tw := b.create_tween()
	tw.tween_property(b, "scale", Vector2(0.9, 0.9), 0.06)
	# a wash of white over the button while it is held
	if b is Button and not b.has_node("glint"):
		var glint := Panel.new()
		glint.name = "glint"
		glint.add_theme_stylebox_override("panel", _box(Color(1, 1, 1, 0.22), 14, Color(0, 0, 0, 0), 0))
		glint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		glint.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(glint)


func _btn_up(b: Control) -> void:
	b.pivot_offset = b.size * 0.5
	var tw := b.create_tween()
	tw.tween_property(b, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if b.has_node("glint"):
		var glint: Node = b.get_node("glint")
		b.remove_child(glint)
		glint.queue_free()
	_sparks(get_global_mouse_position())
	_sfx("click")


func _sparks(at: Vector2) -> void:
	# a ring of warm dots thrown out from the finger
	for i in 8:
		var dot := Panel.new()
		dot.add_theme_stylebox_override("panel", _box(Color(1.0, 0.86, 0.4), 6, Color(1.0, 0.6, 0.1), 1))
		dot.size = Vector2(10, 10)
		dot.position = at - Vector2(5, 5)
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dot.z_index = 60
		add_child(dot)
		var dir := Vector2.RIGHT.rotated(TAU * float(i) / 8.0 + 0.3)
		var tw := dot.create_tween()
		tw.set_parallel(true)
		tw.tween_property(dot, "position", at + dir * 52.0 - Vector2(5, 5), 0.3).set_ease(Tween.EASE_OUT)
		tw.tween_property(dot, "modulate:a", 0.0, 0.3)
		tw.chain().tween_callback(dot.queue_free)


func _stagger(nodes: Array, first: float = 0.1) -> void:
	# cards arrive one after another instead of all at once
	var i: int = 0
	for n in nodes:
		if not (n is Control) or not is_instance_valid(n):
			continue
		var c: Control = n
		c.pivot_offset = c.size * 0.5
		c.modulate.a = 0.0
		c.scale = Vector2(0.8, 0.8)
		var tw := c.create_tween()
		tw.tween_interval(first + 0.04 * float(i))
		tw.tween_property(c, "modulate:a", 1.0, 0.08)
		tw.parallel().tween_property(c, "scale", Vector2.ONE, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		i += 1


func _sfx_setup() -> void:
	for n in ["click", "upgrade", "coin"]:
		var path: String = "res://assets/zt/sfx/sfx_%s.wav" % n
		if ResourceLoader.exists(path):
			sfx_streams[n] = load(path)
	for i in 6:
		var pl := AudioStreamPlayer.new()
		add_child(pl)
		sfx_players.append(pl)


func _sfx(n: String) -> void:
	if muted or not sfx_streams.has(n):
		return
	for pl in sfx_players:
		if not pl.playing:
			pl.stream = sfx_streams[n]
			pl.pitch_scale = randf_range(0.92, 1.08) if n == "click" else 1.0
			pl.play()
			return


func _toggle_mute() -> void:
	muted = not muted
	mute_btn.text = "静音" if muted else "声音"
	cfg.set_value("settings", "mute", muted)
	cfg.save(SAVE)


func _fx3(col: Color, add: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = col
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if add:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	return m


func _stage(show: float, with_chef: bool, skin_id: String = "classic", close: bool = false, plain: bool = false) -> Dictionary:
	# A real 3D stage drawn at 768 px and shown smaller, so it stays sharp on a phone screen:
	# a metal drum with a lit ring, a column of light, three lights, and the chef standing on it.
	var px_size: int = 768
	var box := SubViewportContainer.new()
	box.stretch = false
	box.size = Vector2(px_size, px_size)
	box.scale = Vector2.ONE * (show / float(px_size))
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.size = Vector2i(px_size, px_size)
	box.add_child(vp)
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0, 0, 0, 0)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.62, 0.6, 0.85)
	e.ambient_light_energy = 0.55
	we.environment = e
	vp.add_child(we)
	# warm key from the front left, cool fill from the right, a hard cool rim from behind
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-42.0, -32.0, 0.0)
	key.light_color = Color(1.0, 0.93, 0.82)
	key.light_energy = 1.25
	key.shadow_enabled = true
	vp.add_child(key)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-12.0, 58.0, 0.0)
	fill.light_color = Color(0.6, 0.72, 1.0)
	fill.light_energy = 0.45
	vp.add_child(fill)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-28.0, 168.0, 0.0)
	rim.light_color = Color(0.6, 0.9, 1.0)
	rim.light_energy = 1.7
	vp.add_child(rim)
	var cam := Camera3D.new()
	cam.fov = 30.0
	vp.add_child(cam)
	if close:
		cam.look_at_from_position(Vector3(0.0, 1.55, 4.7), Vector3(0.0, 0.84, 0.0), Vector3.UP)
	else:
		cam.look_at_from_position(Vector3(0.0, 1.7, 6.5), Vector3(0.0, 0.74, 0.0), Vector3.UP)
	cam.current = true
	# the drum
	var drum := MeshInstance3D.new()
	var dm := CylinderMesh.new()
	dm.top_radius = 1.08
	dm.bottom_radius = 1.2
	dm.height = 0.26
	dm.radial_segments = 48
	drum.mesh = dm
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.42, 0.46, 0.6)
	metal.metallic = 0.55
	metal.roughness = 0.38
	drum.material_override = metal
	drum.position.y = -0.13
	vp.add_child(drum)
	var plate := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.92
	pm.bottom_radius = 0.92
	pm.height = 0.02
	pm.radial_segments = 48
	plate.mesh = pm
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.12, 0.14, 0.24)
	dark.metallic = 0.3
	dark.roughness = 0.5
	plate.material_override = dark
	plate.position.y = 0.006
	vp.add_child(plate)
	for ring in ([[1.12, 0.022, 0.012, 1.0]] if plain else [[0.99, 0.022, 0.012, 1.0], [1.2, 0.03, -0.24, 0.55]]):
		var r := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.outer_radius = float(ring[0])
		tm.inner_radius = float(ring[0]) - 0.07
		tm.rings = 64
		tm.ring_segments = 8
		r.mesh = tm
		r.material_override = _fx3(Color(0.45, 0.95, 1.0, float(ring[3])), false)
		r.scale.y = 0.35
		r.position.y = float(ring[2])
		vp.add_child(r)
	if stage_tex == null:
		var gr := Gradient.new()
		gr.set_color(0, Color(1, 1, 1, 0))
		gr.set_color(1, Color(1, 1, 1, 1))
		stage_tex = GradientTexture2D.new()
		stage_tex.gradient = gr
		stage_tex.fill_from = Vector2(0.5, 0.0)
		stage_tex.fill_to = Vector2(0.5, 1.0)
		stage_tex.width = 8
		stage_tex.height = 64
	var beam := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 1.25
	bm.bottom_radius = 0.95
	bm.height = 2.7
	bm.radial_segments = 48
	bm.cap_top = false
	bm.cap_bottom = false
	beam.mesh = bm
	var bmat: StandardMaterial3D = _fx3(Color(0.4, 0.9, 1.0, 0.13), true)
	bmat.albedo_texture = stage_tex
	beam.material_override = bmat
	beam.position.y = 1.36
	vp.add_child(beam)
	if plain:
		for extra in [drum, plate, beam]:
			vp.remove_child(extra)
			extra.free()
		e.ambient_light_color = Color(0.8, 0.86, 1.0)
		e.ambient_light_energy = 0.85
		key.light_color = Color(1.0, 0.98, 0.94)
		var pool := MeshInstance3D.new()
		var pool_m := CylinderMesh.new()
		pool_m.top_radius = 1.0
		pool_m.bottom_radius = 1.0
		pool_m.height = 0.01
		pool_m.radial_segments = 48
		pool.mesh = pool_m
		pool.material_override = _fx3(Color(0.35, 0.85, 1.0, 0.22), false)
		pool.position.y = 0.005
		vp.add_child(pool)
		cam.look_at_from_position(Vector3(0.0, 1.5, 5.9), Vector3(0.0, 0.84, 0.0), Vector3.UP)
	var out: Dictionary = {"box": box, "vp": vp, "pivot": null, "model": null, "anim": null}
	if with_chef:
		var blob := MeshInstance3D.new()
		var qm := PlaneMesh.new()
		qm.size = Vector2(1.5, 1.5)
		blob.mesh = qm
		var sh: StandardMaterial3D = _fx3(Color(0, 0, 0, 0.5), false)
		sh.albedo_texture = Outfit._spark()
		blob.material_override = sh
		blob.position.y = 0.02
		vp.add_child(blob)
		var pivot := Node3D.new()
		vp.add_child(pivot)
		var want_glb: String = hero_id + ".glb"
		var hero: bool = ResourceLoader.exists(A + want_glb)
		var model: Node3D = load(A + (want_glb if hero else "chef.glb")).instantiate()
		pivot.add_child(model)
		if hero:
			# Normalize height to 1.85m, ground to Y=0, and face front (+Z)
			var hb := AABB()
			var hf := true
			for hn in model.find_children("*", "MeshInstance3D", true, false):
				var hmi: MeshInstance3D = hn
				if hmi.mesh != null:
					var hab: AABB = model.global_transform.affine_inverse() * hmi.global_transform * hmi.mesh.get_aabb()
					hb = hab if hf else hb.merge(hab)
					hf = false
			if not hf and hb.size.y > 0.001:
				var hsc: float = 1.85 / hb.size.y
				model.scale = Vector3.ONE * hsc
				model.position.y = -hb.position.y * hsc
			model.rotation_degrees.y = -90.0
		var anim: AnimationPlayer = model.find_child("AnimationPlayer", true, false)
		if anim != null:
			for an in anim.get_animation_list():
				anim.get_animation(an).loop_mode = Animation.LOOP_LINEAR if (an == "walk" or an == "idle") else Animation.LOOP_NONE
			if anim.has_animation("idle"):
				anim.play("idle")
		if not hero:
			Outfit.apply(model, skin_id)
			Outfit.aura(model, skin_id)
		pivot.rotation.y = 0.35
		out["pivot"] = pivot
		out["model"] = model
		out["anim"] = anim
	return out


func _spin_kick(pivot: Node3D) -> void:
	if is_instance_valid(pivot):
		pivot.set_meta("kick", TAU)
		_sfx("click")


func _turn(pivot: Node3D, dt: float, idle: float) -> void:
	var kick: float = float(pivot.get_meta("kick", 0.0))
	var step: float = idle * dt
	if kick > 0.0:
		var take: float = minf(kick, TAU / 0.7 * dt)
		pivot.set_meta("kick", kick - take)
		step += take
	pivot.rotation.y += step


func _say(msg: String) -> void:
	toast.text = msg
	toast.visible = true
	toast.modulate.a = 1.0
	toast_t = 1.8


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Engine.time_scale = 1.0
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray(["PingFang SC", "Noto Sans CJK SC", "Microsoft YaHei", "sans-serif"])
	sf.font_weight = 900
	font = sf
	_sfx_setup()
	live_bg = ColorRect.new()
	live_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	live_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	live_mat = ShaderMaterial.new()
	var bg_shader := Shader.new()
	bg_shader.code = BG_CODE
	live_mat.shader = bg_shader
	live_mat.set_shader_parameter("pat", load(LOBBY + "pattern.png"))
	live_bg.material = live_mat
	add_child(live_bg)
	bg = TextureRect.new()
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	shade = ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	_build_home()
	_build_pass()
	_build_modes()
	_build_workshop()
	_build_shop()
	_build_top()
	_build_levels()
	_build_wardrobe()
	_build_pay()
	_build_help()
	_build_team()
	_build_settings()
	toast = _label("", 24, YELLOW, 10)
	toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	toast.offset_top = -64
	toast.offset_bottom = -24
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.visible = false
	add_child(toast)
	_load()
	_store()
	muted = bool(cfg.get_value("settings", "mute", false))
	mute_btn.text = "静音" if muted else "声音"
	cur_mode = clampi(int(cfg.get_value("ui", "mode", 0)), 0, MODES.size() - 1)
	arena_mode = String(cfg.get_value("ui", "arena_mode", "guard"))
	if not ARENA_NAMES.has(arena_mode):
		arena_mode = "guard"
	arena_stage = clampi(int(cfg.get_value("ui", "arena_stage", 1)), 1, ARENA_NAMES[arena_mode].size())
	if arena_mode == "guard":
		# 上次记下的关卡不能超过已解锁的关卡（旧版 boss / endless 卡会留下第 6 / 第 5 关）
		arena_stage = mini(arena_stage, clampi(int(cfg.get_value("arena", "guard_open", 1)), 1, ARENA_NAMES["guard"].size()))
	pass_xp = int(cfg.get_value("pass", "xp", 1740))
	_dress_home()
	_refresh_home()
	_show_page("home", true)
	for a in OS.get_cmdline_user_args():
		if a == "--full-tour":
			_run_full_tour()
		if a.begins_with("--page="):
			var want: String = a.substr(7)
			if want == "loading":
				_show_loading(0.78, false)
			elif want == "pay":
				_show_page("shop", true)
				_pay_open("300 宝石", "¥30", 300, "gem_2.png")
			elif want == "gacha":
				_show_page("shop", true)
				_gacha_run(["skin", "gold"], true)
			elif want == "cheese_select":
				arena_mode = "cheese"
				_show_page("modes", true)
			elif pages.has(want):
				_show_page(want, true)
			elif popups.has(want):
				if want == "levels":
					_show_page("modes", true)
				_open(want)


func _process(dt: float) -> void:
	if chef_pivot != null:
		var lt: float = float(Time.get_ticks_msec()) * 0.001
		var br: float = sin(lt * 3.4)
		chef_pivot.scale = Vector3(1.0 - br * 0.02, 1.0 + br * 0.035, 1.0 - br * 0.02)
		chef_pivot.position.y = maxf(0.0, sin(lt * 1.7)) * 0.04
		if not home_drag:
			chef_pivot.rotation.y += home_spin * dt
			home_spin = lerpf(home_spin, 0.0, 1.0 - exp(-dt * 3.5))
	if live_bg.visible:
		live_mat.set_shader_parameter("view", get_viewport_rect().size)
	for sp in spin:
		if is_instance_valid(sp):
			_turn(sp, dt, 0.5)
	if wk_art != null and page == "workshop":
		wk_t += dt
		wk_art.position.y = 96.0 + sin(wk_t * 1.8) * 7.0
	if toast_t > 0.0:
		toast_t -= dt
		toast.modulate.a = clampf(toast_t / 0.4, 0.0, 1.0)
		if toast_t <= 0.0:
			toast.visible = false


func _dress_home() -> void:
	if chef_model != null:
		Outfit.apply(chef_model, skin)
		Outfit.aura(chef_model, skin)


# ---------- the bar every page shares

func _build_top() -> void:
	back_tab = _btn("", Vector2(104, 66), SLATE, 20, -0.12, 6)
	back_tab.position = Vector2(-12, -8)
	back_tab.add_child(_pic(ART + "icon_back.png", Vector2(38, 14), Vector2(34, 40)))
	back_tab.pressed.connect(_on_back)
	add_child(back_tab)
	title_box = Control.new()
	title_box.position = Vector2(122, 4)
	title_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(title_box)
	title_box.add_child(_pic(ART + "icon_hat.png", Vector2(8, 6), Vector2(58, 44)))
	title_lab = _label("", 40, YELLOW, 12)
	title_lab.position = Vector2(74, -2)
	title_box.add_child(title_lab)
	var underline := ColorRect.new()
	underline.color = YELLOW
	underline.position = Vector2(0, 58)
	underline.size = Vector2(246, 4)
	title_box.add_child(underline)
	var x: float = -444.0
	for it in ["cheese", "gems"]:
		var pill := Panel.new()
		pill.add_theme_stylebox_override("panel", _box(Color(0.08, 0.09, 0.15, 0.95), 16, INK, 4))
		pill.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		pill.position = Vector2(x + 22, 13)
		pill.size = Vector2(148, 38)
		add_child(pill)
		var ic := _pic(ART + ("icon_cheese.png" if it == "cheese" else "icon_gem.png"), Vector2(-30, -8), Vector2(54, 52))
		pill.add_child(ic)
		var num := _label("0", 24, Color(1, 1, 1), 8)
		num.position = Vector2(24, 0)
		num.size = Vector2(88, 38)
		num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		num.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		pill.add_child(num)
		var plus := _btn("+", Vector2(34, 34), YELLOW, 22, 0.0, 4)
		plus.position = Vector2(116, 0)
		plus.pressed.connect(_show_page.bind("shop", false))
		pill.add_child(plus)
		if it == "cheese":
			cheese_lab = num
		else:
			gem_lab = num
		x += 190.0
	home_tab = _btn("", Vector2(100, 66), SLATE, 20, 0.12, 6)
	home_tab.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	home_tab.position = Vector2(-88, -8)
	home_tab.add_child(_pic(ART + "icon_home.png", Vector2(26, 14), Vector2(46, 38)))
	home_tab.pressed.connect(_go_home)
	add_child(home_tab)
	help_btn = _btn("?", Vector2(56, 50), CORAL, 26, 0.0, 6)
	help_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	help_btn.position = Vector2(-72, 8)
	help_btn.pressed.connect(_open.bind("help"))
	add_child(help_btn)
	gear_btn = _tile(LOBBY + "icon_gear.png", Vector2(66, 54), 0.0)
	gear_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	gear_btn.position = Vector2(-78, 6)
	gear_btn.pressed.connect(_open.bind("settings"))
	add_child(gear_btn)
	mute_btn = _btn("声音", Vector2(84, 50), SLATE, 20, 0.0, 6)
	mute_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	mute_btn.position = Vector2(-570, 8)
	mute_btn.pressed.connect(_toggle_mute)
	add_child(mute_btn)


func _go_home() -> void:
	if popup != "":
		_close()
	_show_page("home")


func _on_back() -> void:
	if popup != "":
		_close()
	else:
		_show_page("home")


func _page_root(name_: String) -> Control:
	var c := Control.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.visible = false
	add_child(c)
	pages[name_] = c
	return c


func _show_page(name_: String, instant: bool = false) -> void:
	if page == name_:
		return
	var old: Control = pages.get(page, null)
	var now: Control = pages[name_]
	page = name_
	# 全游戏 UI 统一：高饱和宝蓝->电光蓝渐变 + 持续斜向滚动厨房暗纹（严禁不同界面配色割裂）
	var looks: Dictionary = {"home": ["", Color(0, 0, 0, 0), ""], "modes": ["", Color(0, 0, 0, 0), "选择战场"], "pass": ["", Color(0, 0, 0, 0), "厨神通行证"],
		"workshop": ["", Color(0.05, 0.12, 0.32, 0.18), "炮塔工坊"], "shop": ["", Color(0.05, 0.12, 0.32, 0.18), "厨神商店"]}
	var blue: bool = String(looks[name_][0]) == ""
	live_bg.visible = blue
	bg.visible = not blue
	if not blue:
		bg.texture = load(String(looks[name_][0]))
	shade.color = looks[name_][1]
	if title_lab != null:
		title_lab.text = String(looks[name_][2])
		title_box.visible = name_ != "home"
		back_tab.visible = name_ != "home"
		home_tab.visible = name_ != "home"
		help_btn.visible = false
		mute_btn.visible = false
		gear_btn.visible = name_ == "home"
	if name_ == "workshop":
		_fill_workshop()
	elif name_ == "shop":
		_fill_shop()
	elif name_ == "home":
		_refresh_home()
	elif name_ == "modes":
		_fill_select()
	elif name_ == "pass":
		_fill_pass()
	if instant:
		if old != null:
			old.visible = false
		now.visible = true
		now.modulate.a = 1.0
		now.position.x = 0.0
		return
	if old != null:
		var out := create_tween()
		out.set_parallel(true)
		out.tween_property(old, "modulate:a", 0.0, 0.16).set_trans(Tween.TRANS_CUBIC)
		out.tween_property(old, "position:x", -60.0, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		out.chain().tween_callback(old.hide)
	now.visible = true
	now.modulate.a = 0.0
	now.position.x = 90.0
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(now, "modulate:a", 1.0, 0.18).set_delay(0.06)
	tw.tween_property(now, "position:x", 0.0, 0.22).set_delay(0.06).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if name_ == "modes":
		_stagger(sel_cards, 0.1)
	elif name_ == "workshop":
		_stagger(wk_cards, 0.1)
	elif name_ == "shop":
		_stagger(shop_cards, 0.1)
	elif name_ == "pass":
		_stagger(pass_root.get_children(), 0.1)


# ---------- home

func _tile(pic: String, size: Vector2, tilt: float) -> TextureButton:
	var b := TextureButton.new()
	b.texture_normal = load(pic)
	b.ignore_texture_size = true
	b.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	b.focus_mode = Control.FOCUS_NONE
	b.size = size
	b.pivot_offset = size * 0.5
	b.rotation_degrees = tilt
	bind_juicy_button(b)
	return b


func _build_home() -> void:
	var root := _page_root("home")
	# a soft shaft of light down the middle, behind the hero
	var top := Control.new()
	top.set_anchors_preset(Control.PRESET_CENTER_TOP)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top)
	for b in [[-110.0, 110.0, -250.0, 250.0, 0.12], [-60.0, 60.0, -150.0, 150.0, 0.1]]:
		var beam := Polygon2D.new()
		beam.polygon = PackedVector2Array([Vector2(float(b[0]), -20), Vector2(float(b[1]), -20), Vector2(float(b[3]), 640), Vector2(float(b[2]), 640)])
		var lit := Color(0.7, 0.92, 1.0, float(b[4]))
		var gone := Color(0.7, 0.92, 1.0, 0.0)
		beam.vertex_colors = PackedColorArray([lit, lit, gone, gone])
		top.add_child(beam)
	# top left: portrait, name, level
	var plate := Panel.new()
	plate.add_theme_stylebox_override("panel", _box(Color(0.12, 0.17, 0.32, 0.92), 12, Color(0.05, 0.08, 0.2), 4, 4, 0.12))
	plate.position = Vector2(92, 26)
	plate.size = Vector2(250, 86)
	root.add_child(plate)
	var who := _label("实习厨神", 28, Color(1, 1, 1), 8)
	who.position = Vector2(42, 4)
	plate.add_child(who)
	var track := Panel.new()
	track.add_theme_stylebox_override("panel", _box(Color(0.05, 0.08, 0.18), 8, Color(0, 0, 0, 0), 0))
	track.position = Vector2(42, 50)
	track.size = Vector2(150, 18)
	plate.add_child(track)
	home_lv_fill = Panel.new()
	home_lv_fill.add_theme_stylebox_override("panel", _box(Color(0.3, 0.8, 1.0), 6, Color(0, 0, 0, 0), 0))
	home_lv_fill.position = Vector2(3, 3)
	home_lv_fill.size = Vector2(60, 12)
	track.add_child(home_lv_fill)
	home_lv_lab = _label("★ 0", 18, YELLOW, 6)
	home_lv_lab.position = Vector2(198, 44)
	plate.add_child(home_lv_lab)
	root.add_child(_pic(LOBBY + "avatar.png", Vector2(26, 18), Vector2(104, 104)))
	# the hero in the middle: swipe to turn, tap to make him swing
	var mid := Control.new()
	mid.set_anchors_preset(Control.PRESET_CENTER)
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(mid)
	var st: Dictionary = _stage(700.0, true, "classic", false, true)
	var box: SubViewportContainer = st["box"]
	box.position = Vector2(-350, -372)
	mid.add_child(box)
	chef_pivot = st["pivot"]
	chef_model = st["model"]
	chef_anim = st["anim"]
	var touch := Control.new()
	touch.position = Vector2(-190, -280)
	touch.size = Vector2(380, 520)
	touch.gui_input.connect(_hero_input)
	mid.add_child(touch)
	for side in [-1.0, 1.0]:
		var slot := Button.new()
		slot.text = "+\n队伍"
		slot.focus_mode = Control.FOCUS_NONE
		slot.add_theme_font_override("font", font)
		slot.add_theme_font_size_override("font_size", 22)
		slot.add_theme_color_override("font_color", Color(0.85, 0.93, 1.0))
		for sn in ["normal", "hover", "pressed"]:
			slot.add_theme_stylebox_override(sn, _box(Color(0.1, 0.22, 0.6, 0.55), 55, Color(0.6, 0.82, 1.0, 0.6), 3))
		slot.size = Vector2(110, 110)
		slot.position = Vector2(side * 320.0 - 55.0, -60.0)
		bind_juicy_button(slot)
		slot.pressed.connect(_open.bind("team"))
		mid.add_child(slot)
	# left edge: three tilted tiles cut from the lobby painting
	var y: float = -150.0
	for it in [["tile_chef.png", "wardrobe"], ["tile_shop.png", "shop"], ["tile_workshop.png", "workshop"]]:
		var t: TextureButton = _tile(LOBBY + String(it[0]), Vector2(118, 104), -4.0)
		t.set_anchors_preset(Control.PRESET_CENTER_LEFT)
		t.position = Vector2(26, y)
		if it[1] == "wardrobe":
			t.pressed.connect(_open.bind("wardrobe"))
		else:
			t.pressed.connect(_show_page.bind(String(it[1]), false))
		root.add_child(t)
		y += 112.0
	# bottom left: the pass banner
	var banner: TextureButton = _tile(LOBBY + "pass_banner.png", Vector2(300, 108), 0.0)
	banner.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	banner.position = Vector2(22, -126)
	banner.pressed.connect(_show_page.bind("pass", false))
	root.add_child(banner)
	# bottom right: what the big button starts, and the big button
	var cur := Button.new()
	cur.focus_mode = Control.FOCUS_NONE
	for sn in ["normal", "hover", "pressed"]:
		cur.add_theme_stylebox_override(sn, _box(Color(0.1, 0.16, 0.36), 14, Color(0.05, 0.08, 0.2), 5, 6, 0.08))
	cur.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	cur.position = Vector2(-486, -124)
	cur.size = Vector2(196, 100)
	cur.clip_contents = true
	bind_juicy_button(cur)
	cur.pressed.connect(_show_page.bind("modes", false))
	root.add_child(cur)
	home_mode_pic = _pic(LOBBY + "thumb_guard.jpg", Vector2(8, 6), Vector2(180, 82))
	home_mode_pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	home_mode_pic.clip_contents = true
	cur.add_child(home_mode_pic)
	home_mode_name = _label("灶台守卫战", 22, Color(1, 1, 1), 9)
	home_mode_name.position = Vector2(12, 58)
	cur.add_child(home_mode_name)
	var tag := Panel.new()
	tag.add_theme_stylebox_override("panel", _box(Color(0.2, 0.85, 0.8), 8, Color(0.05, 0.08, 0.2), 3, 0, 0.15))
	tag.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	tag.position = Vector2(-372, -140)
	tag.size = Vector2(92, 30)
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(tag)
	var tag_l := _label("单人", 17, Color(0.05, 0.12, 0.3), 0)
	tag_l.size = Vector2(92, 28)
	tag_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tag.add_child(tag_l)
	var go := _btn("开始对战", Vector2(256, 104), YELLOW, 44, 0.08, 12)
	go.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	go.position = Vector2(-278, -128)
	go.add_theme_color_override("font_color", Color(1, 1, 1))
	go.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	go.add_theme_color_override("font_pressed_color", Color(1, 1, 1))
	go.add_theme_constant_override("outline_size", 14)
	go.pressed.connect(_start_battle)
	root.add_child(go)


func _hero_input(ev: InputEvent) -> void:
	# a finger arrives here as a mouse press and drag, on a phone as well as on a desktop
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed:
			home_drag = true
			home_moved = 0.0
			home_spin = 0.0
		else:
			home_drag = false
			if home_moved < 12.0:
				_chef_swing()
	elif ev is InputEventMouseMotion and home_drag and chef_pivot != null:
		home_moved += absf(ev.relative.x)
		chef_pivot.rotation.y += ev.relative.x * 0.012
		home_spin = clampf(ev.velocity.x * 0.012, -14.0, 14.0)


func _pass_level() -> int:
	return clampi(1 + pass_xp / 100, 1, 30)


func _refresh_home() -> void:
	if home_lv_lab == null:
		return
	home_lv_lab.text = "Lv.%d" % _pass_level()
	home_lv_fill.size.x = maxf(8.0, 144.0 * float(pass_xp % 100) / 100.0)
	home_mode_pic.texture = load(LOBBY + ("thumb_soccer.jpg" if arena_mode == "soccer" else ("thumb_cheese.jpg" if arena_mode == "cheese" else "thumb_guard.jpg")))
	home_mode_name.text = String(ARENA_TITLE[arena_mode])


func _start_current() -> void:
	_start_battle()


func _tap_ripple(at: Vector2, col: Color = Color(1.0, 0.92, 0.36, 0.95)) -> void:
	# 荒野乱斗风触控点击波纹反馈（外扩发光圆环 + 瞬间闪光）
	var ring := Panel.new()
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.z_index = 120
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(col.r, col.g, col.b, 0.22)
	sb.border_color = col
	sb.set_border_width_all(6)
	sb.set_corner_radius_all(60)
	ring.add_theme_stylebox_override("panel", sb)
	ring.size = Vector2(90, 90)
	ring.pivot_offset = Vector2(45, 45)
	ring.position = at - Vector2(45, 45)
	ring.scale = Vector2(0.35, 0.35)
	add_child(ring)
	var tw := create_tween()
	tw.tween_property(ring, "scale", Vector2(1.45, 1.45), 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(ring, "modulate:a", 0.0, 0.32).set_ease(Tween.EASE_IN)
	tw.tween_callback(ring.queue_free)


func _bounce_ctrl(n: Control) -> void:
	if n == null or not is_instance_valid(n):
		return
	n.pivot_offset = n.size * 0.5
	var tw := n.create_tween()
	tw.tween_property(n, "scale", Vector2(0.88, 0.88), 0.06).set_ease(Tween.EASE_OUT)
	tw.tween_property(n, "scale", Vector2(1.07, 1.07), 0.11).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(n, "scale", Vector2.ONE, 0.09).set_ease(Tween.EASE_IN_OUT)


func _start_battle() -> void:
	# 荒野乱斗风匹配备战加载过场：展示模式大牌 + 关卡名 + 厨师就位 + 奶酪进度条，再丝滑进入 3D 战场
	if loading != null:
		return
	cfg.set_value("ui", "arena_mode", arena_mode)
	cfg.set_value("ui", "arena_stage", arena_stage)
	cfg.save(SAVE)
	Engine.set_meta("zt_arena_mode", arena_mode)
	Engine.set_meta("zt_arena_stage", arena_stage)
	loading = Control.new()
	loading.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	loading.z_index = 90
	add_child(loading)
	var pic := TextureRect.new()
	pic.texture = load(ART + "bg_loading_1.jpg")
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	loading.add_child(pic)
	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.10, 0.28, 0.42)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	loading.add_child(dim)
	# 顶部模式与关卡横幅
	var banner := Panel.new()
	banner.add_theme_stylebox_override("panel", _box(Color(0.10, 0.26, 0.72, 0.94), 20, YELLOW, 5, 6, 0.08))
	banner.position = Vector2(310, 44)
	banner.size = Vector2(660, 128)
	banner.pivot_offset = Vector2(330, 64)
	banner.scale = Vector2(0.7, 0.7)
	loading.add_child(banner)
	var title := _label(String(ARENA_TITLE[arena_mode]), 48, YELLOW, 14)
	title.position = Vector2(0, 8)
	title.size = Vector2(660, 62)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.add_child(title)
	var sub := _label("第 %d 关 · %s" % [arena_stage, String(ARENA_NAMES[arena_mode][arena_stage - 1])], 22, Color(1, 1, 1), 8)
	sub.position = Vector2(0, 74)
	sub.size = Vector2(660, 38)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.add_child(sub)
	# 底部进度条与奶酪小骑手
	var low := Control.new()
	low.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	low.position = Vector2(-640, -210)
	low.size = Vector2(1280, 210)
	loading.add_child(low)
	var cap := _label("正在热锅备战… 0%", 40, Color(1.0, 0.88, 0.42), 14)
	cap.position = Vector2(0, 4)
	cap.size = Vector2(1280, 56)
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	low.add_child(cap)
	var track := Panel.new()
	track.add_theme_stylebox_override("panel", _box(Color(0.1, 0.08, 0.08), 22, Color(0.86, 0.82, 0.76), 5, 4))
	track.position = Vector2(232, 68)
	track.size = Vector2(816, 52)
	low.add_child(track)
	var fill := Panel.new()
	fill.add_theme_stylebox_override("panel", _box(Color(1.0, 0.64, 0.1), 16, Color(1.0, 0.90, 0.34), 4))
	fill.position = Vector2(10, 9)
	fill.size = Vector2(20, 32)
	track.add_child(fill)
	var rider := _pic(ART + "cheese_1.png", Vector2(0, -48), Vector2(62, 54))
	track.add_child(rider)
	var tip := Panel.new()
	tip.add_theme_stylebox_override("panel", _box(Color(0.08, 0.12, 0.22, 0.92), 12, INK, 4))
	tip.position = Vector2(290, 140)
	tip.size = Vector2(700, 46)
	low.add_child(tip)
	var tl := _label("小提示：" + String(TIPS[randi() % TIPS.size()]), 21, Color(1, 1, 1), 8)
	tl.size = Vector2(700, 42)
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tip.add_child(tl)
	_sfx("upgrade")
	loading.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(loading, "modulate:a", 1.0, 0.16)
	tw.parallel().tween_property(banner, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_method(_loading_step.bind(cap, fill, rider), 0.0, 1.0, 1.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(get_tree().change_scene_to_file.bind("res://zt_arena.tscn"))


func _chef_swing() -> void:
	if chef_anim != null and chef_anim.has_animation("attack"):
		chef_anim.play("attack", 0.05)
		chef_anim.seek(0.0, true)
		if chef_anim.has_animation("idle"):
			chef_anim.queue("idle")


# ---------- modes: two wide cards over three narrow ones

var td_popup: Control = null
var guard_star_lab: Label = null

func _build_modes() -> void:
	# 上2下3 倾斜六边形徽章商业模式页（保留明亮蓝底厨房水印与潮玩 3D 美术风格，内置塔防主线 6 关战役）
	var root := _page_root("modes")
	var UI_DIR: String = "res://assets/zt/ui/"
	var specs: Array = [
		# 上排 2 张宽卡
		{
			"id": "guard", "pos": Vector2(46, 108), "sz": Vector2(578, 276),
			"hdr_col": Color(1.0, 0.72, 0.08), "title": "塔防主线", "sub": "守卫灶台，击退鼠潮！",
			"banner": UI_DIR + "banner_guard.jpg", "hex": UI_DIR + "hex_guard.png", "stars": true,
		},
		{
			"id": "boss", "pos": Vector2(654, 108), "sz": Vector2(578, 276),
			"hdr_col": Color(0.94, 0.20, 0.40), "title": "特殊关卡", "sub": "守卫战 · 第 6 关 " + String(ARENA_NAMES["guard"][5]),
			"banner": UI_DIR + "banner_boss.jpg", "hex": UI_DIR + "hex_boss.png", "stars": false,
		},
		# 下排 3 张中卡
		{
			"id": "cheese", "pos": Vector2(46, 412), "sz": Vector2(376, 278),
			"hdr_col": Color(0.64, 0.24, 0.98), "title": "奶酪争霸", "sub": "阻止老鼠搬走奶酪！",
			"banner": UI_DIR + "banner_cheese.jpg", "hex": UI_DIR + "hex_cheese.png", "stars": false,
		},
		{
			"id": "soccer", "pos": Vector2(452, 412), "sz": Vector2(376, 278),
			"hdr_col": Color(0.10, 0.68, 1.0), "title": "奶酪足球", "sub": "挥锅射门，轰破红烤箱！",
			"banner": UI_DIR + "banner_soccer.jpg", "hex": UI_DIR + "hex_soccer.png", "stars": false,
		},
		{
			"id": "endless", "pos": Vector2(858, 412), "sz": Vector2(376, 278),
			"hdr_col": Color(0.54, 0.28, 0.98), "title": "极限关卡", "sub": "守卫战 · 第 5 关 " + String(ARENA_NAMES["guard"][4]),
			"banner": UI_DIR + "banner_endless.jpg", "hex": UI_DIR + "hex_endless.png", "stars": false,
		},
	]
	# 目前没有独立玩法的两个入口先不显示（代码、资源、点击逻辑都保留，从这个数组里去掉就恢复）
	var hidden_modes: Array = ["boss", "endless"]
	var shown_pos: Dictionary = {"guard": Vector2(351, 108), "cheese": Vector2(248, 412), "soccer": Vector2(656, 412)}
	for sp in specs:
		var mid: String = String(sp["id"])
		if hidden_modes.has(mid):
			continue
		if not hidden_modes.is_empty() and shown_pos.has(mid):
			sp["pos"] = shown_pos[mid]
		var sz: Vector2 = sp["sz"]
		var card := Button.new()
		card.focus_mode = Control.FOCUS_NONE
		card.position = sp["pos"]
		card.size = sz
		card.pivot_offset = sz * 0.5
		card.clip_contents = false
		for sn in ["normal", "hover", "pressed"]:
			card.add_theme_stylebox_override(sn, _box(INK, 18, INK, 6, 10, 0.06))
		bind_juicy_button(card)
		card.pressed.connect(_on_mode_card_click.bind(mid))
		root.add_child(card)
		# 内部裁切容器
		var inner := Control.new()
		inner.position = Vector2(6, 6)
		inner.size = Vector2(sz.x - 12.0, sz.y - 20.0)
		inner.clip_contents = true
		inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(inner)
		# 下半满幅明亮 3D 动作插画
		var art := TextureRect.new()
		art.texture = load(String(sp["banner"]))
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		art.position = Vector2(0, 68)
		art.size = Vector2(inner.size.x, inner.size.y - 68.0)
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_child(art)
		# 顶部高饱和主题色条 + 顶边高光
		var hdr := ColorRect.new()
		hdr.color = sp["hdr_col"]
		hdr.position = Vector2(0, 0)
		hdr.size = Vector2(inner.size.x, 82)
		hdr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_child(hdr)
		var hi := ColorRect.new()
		hi.color = Color(1, 1, 1, 0.25)
		hi.position = Vector2(0, 0)
		hi.size = Vector2(inner.size.x, 9)
		hi.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_child(hi)
		var div := ColorRect.new()
		div.color = INK
		div.position = Vector2(0, 80)
		div.size = Vector2(inner.size.x, 5)
		div.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_child(div)
		# 标题与副标题（左侧留出六边形徽章位置）
		var title := _label(String(sp["title"]), 36 if sz.x > 450.0 else 30, Color(1, 1, 1), 12)
		title.position = Vector2(106 if sz.x > 450.0 else 92, 6)
		inner.add_child(title)
		var sub := _label(String(sp["sub"]), 17 if sz.x > 450.0 else 15, Color(0.10, 0.08, 0.14) if mid == "guard" else Color(1.0, 0.96, 0.90), 0 if mid == "guard" else 5)
		if mid == "boss" or mid == "endless":
			# 这两张卡进入的是守卫战关卡，说明文字用黄色并加大一档，避免被当成独立玩法
			sub.add_theme_color_override("font_color", YELLOW)
			sub.add_theme_font_size_override("font_size", 19 if sz.x > 450.0 else 16)
			sub.add_theme_constant_override("outline_size", 6)
		sub.position = Vector2(108 if sz.x > 450.0 else 94, 52 if sz.x > 450.0 else 48)
		inner.add_child(sub)
		# 左上跨边框六边形主题徽章（突破卡片边缘，立体感拉满！）
		var hex := TextureRect.new()
		hex.texture = load(String(sp["hex"]))
		hex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		hex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		var hsz: float = 114.0 if sz.x > 450.0 else 102.0
		hex.position = Vector2(-10, -14)
		hex.size = Vector2(hsz, hsz)
		hex.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(hex)
		# 塔防主线右上角星数：已获得 / 18，数字在 _fill_select() 里按存档 arena/guard_stars 刷新
		if bool(sp["stars"]):
			guard_star_lab = _label("★ 0/18", 30, Color(1, 1, 1), 10)
			guard_star_lab.position = Vector2(sz.x - 168.0, 6)
			guard_star_lab.size = Vector2(154, 66)
			guard_star_lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			guard_star_lab.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			guard_star_lab.mouse_filter = Control.MOUSE_FILTER_IGNORE
			card.add_child(guard_star_lab)
		# 角标只写真实状态：这一版全部是单人；boss / endless 实际进入的是守卫战第 6 / 第 5 关
		var net_txt: Dictionary = {"guard": "单人战役 · 6关", "boss": "单人 · 守卫战第6关", "cheese": "单人", "soccer": "单人", "endless": "单人 · 守卫战第5关"}
		var net_w: Dictionary = {"guard": 134.0, "boss": 176.0, "cheese": 70.0, "soccer": 70.0, "endless": 176.0}
		var npill := Panel.new()
		npill.add_theme_stylebox_override("panel", _box(Color(0.10, 0.38, 0.88), 10, INK, 3, 3, 0.10))
		npill.position = Vector2(sz.x - (float(net_w[mid]) + 14.0), sz.y - 54.0)
		npill.size = Vector2(float(net_w[mid]), 32)
		npill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(npill)
		var nl := _label(String(net_txt[mid]), 15, Color(1, 1, 1), 5)
		nl.size = npill.size - Vector2(0, 4)
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		npill.add_child(nl)
		sel_tabs[mid] = card
	# 构建「塔防主线」6关战役选关浮层
	_build_td_popup(root)


func _build_td_popup(parent: Control) -> void:
	td_popup = Control.new()
	td_popup.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	td_popup.visible = false
	td_popup.z_index = 40
	parent.add_child(td_popup)
	var veil_bg := ColorRect.new()
	veil_bg.color = Color(0.03, 0.08, 0.24, 0.72)
	veil_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	td_popup.add_child(veil_bg)
	var box := Panel.new()
	box.name = "Box"
	box.add_theme_stylebox_override("panel", _box(Color(0.07, 0.20, 0.56, 0.98), 24, YELLOW, 6, 12))
	box.position = Vector2(110, 96)
	box.size = Vector2(1060, 540)
	box.pivot_offset = Vector2(530, 270)
	td_popup.add_child(box)
	var hdr := Panel.new()
	hdr.add_theme_stylebox_override("panel", _box(Color(1.0, 0.70, 0.08), 18, INK, 4, 5))
	hdr.position = Vector2(20, 16)
	hdr.size = Vector2(1020, 74)
	box.add_child(hdr)
	var ht := _label("塔防主线 · 守卫厨房战役 (共 6 关)", 34, Color(1, 1, 1), 11)
	ht.position = Vector2(24, 12)
	hdr.add_child(ht)
	var close_b := _btn("✕", Vector2(58, 54), Color(0.92, 0.26, 0.24), 28, 0.0, 6)
	close_b.position = Vector2(948, 8)
	close_b.pressed.connect(func(): td_popup.visible = false)
	hdr.add_child(close_b)
	sel_scroll = ScrollContainer.new()
	sel_scroll.position = Vector2(28, 108)
	sel_scroll.size = Vector2(1004, 290)
	sel_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	sel_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(sel_scroll)
	sel_row = HBoxContainer.new()
	sel_row.add_theme_constant_override("separation", 16)
	sel_scroll.add_child(sel_row)
	sel_info = _label("", 22, YELLOW, 7)
	sel_info.position = Vector2(36, 434)
	box.add_child(sel_info)
	var go := _btn("开始守卫！", Vector2(288, 92), YELLOW, 38, 0.08, 10)
	go.position = Vector2(736, 418)
	go.add_theme_color_override("font_color", Color(1, 1, 1))
	go.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	go.add_theme_color_override("font_pressed_color", Color(1, 1, 1))
	go.add_theme_constant_override("outline_size", 12)
	go.pressed.connect(func():
		td_popup.visible = false
		_start_battle()
	)
	box.add_child(go)


func _on_mode_card_click(mid: String) -> void:
	if sel_tabs.has(mid):
		var tb: Control = sel_tabs[mid]
		_bounce_ctrl(tb)
		_tap_ripple(tb.global_position + tb.size * 0.5)
	_sfx("click")
	if mid == "guard":
		arena_mode = "guard"
		arena_stage = clampi(int(cfg.get_value("arena", "guard_open", 1)), 1, ARENA_NAMES["guard"].size())
		_fill_select()
		td_popup.visible = true
		var box: Control = td_popup.get_node("Box")
		box.scale = Vector2(0.82, 0.82)
		var tw := box.create_tween()
		tw.tween_property(box, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_stagger(sel_cards, 0.04)
	elif mid == "boss":
		if not _guard_stage_open(6):
			return
		arena_mode = "guard"
		arena_stage = 6
		_refresh_home()
		_start_battle()
	elif mid == "endless":
		if not _guard_stage_open(5):
			return
		arena_mode = "guard"
		arena_stage = 5
		_refresh_home()
		_start_battle()
	else:
		arena_mode = mid
		arena_stage = 1
		_refresh_home()
		_start_battle()


func _guard_stage_open(n: int) -> bool:
	# 与选关弹窗同一条规则：第 n 关要求 arena/guard_open >= n；只读存档，不写
	var open: int = int(cfg.get_value("arena", "guard_open", 1))
	if n <= open:
		return true
	_say("先通关守卫战第 %d 关，才能进入第 %d 关" % [n - 1, n])
	return false


func _pick_mode_tab(m: String) -> void:
	_on_mode_card_click(m)


func _fill_select() -> void:
	for c in sel_row.get_children():
		c.get_parent().remove_child(c)
		c.queue_free()
	sel_cards = []
	var names: Array = ARENA_NAMES["guard"]
	var open: int = int(cfg.get_value("arena", "guard_open", 1))
	var got: Array = cfg.get_value("arena", "guard_stars", [])
	if guard_star_lab != null:
		var star_sum: int = 0
		for i in mini(got.size(), names.size()):
			star_sum += clampi(int(got[i]), 0, 3)
		guard_star_lab.text = "★ %d/%d" % [star_sum, names.size() * 3]
	for i in names.size():
		var n: int = i + 1
		var locked: bool = n > open
		var chosen: bool = n == arena_stage
		var card := Button.new()
		card.focus_mode = Control.FOCUS_NONE
		card.custom_minimum_size = Vector2(182, 260)
		card.pivot_offset = Vector2(91, 130)
		var bg_c: Color = Color(0.14, 0.44, 0.98) if chosen else (Color(0.10, 0.22, 0.52) if not locked else Color(0.08, 0.13, 0.28, 0.85))
		for sn in ["normal", "hover", "pressed", "disabled"]:
			card.add_theme_stylebox_override(sn, _box(bg_c, 16, YELLOW if chosen else INK, 5 if chosen else 4, 9 if chosen else 6))
		sel_row.add_child(card)
		var top_b := ColorRect.new()
		top_b.color = Color(1.0, 0.70, 0.10) if chosen else Color(0.18, 0.34, 0.68)
		top_b.position = Vector2(8, 8)
		top_b.size = Vector2(166, 38)
		top_b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(top_b)
		var num := _label("第 %d 关" % n, 22, Color(1, 1, 1), 7)
		num.position = Vector2(8, 10)
		num.size = Vector2(166, 34)
		num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		card.add_child(num)
		var pic := TextureRect.new()
		pic.texture = load("res://assets/zt/ui/banner_guard.jpg")
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		pic.position = Vector2(10, 52)
		pic.size = Vector2(162, 102)
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if locked:
			pic.modulate = Color(0.38, 0.44, 0.58)
		card.add_child(pic)
		var nm := _label(String(names[i]), 19, YELLOW if chosen else Color(1, 1, 1), 6)
		nm.position = Vector2(4, 160)
		nm.size = Vector2(174, 28)
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		card.add_child(nm)
		if locked:
			var lock := _label("通关上一关解锁", 14, Color(0.68, 0.76, 0.94), 4)
			lock.position = Vector2(4, 200)
			lock.size = Vector2(174, 26)
			lock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			card.add_child(lock)
		else:
			var have: int = int(got[i]) if i < got.size() else 0
			for k in 3:
				var star := _label("★", 34, YELLOW if k < have else Color(0.24, 0.34, 0.58), 6)
				star.position = Vector2(36 + 38 * k, 192)
				card.add_child(star)
		card.disabled = locked
		card.button_down.connect(_btn_down.bind(card))
		card.button_up.connect(_btn_up.bind(card))
		card.pressed.connect(_pick_stage.bind(n))
		sel_cards.append(card)
	sel_info.text = "塔防主线 · 第 %d 关 %s  |  5波鼠潮 · 辣椒/蜂蜜炮塔" % [arena_stage, String(names[arena_stage - 1])]
	_refresh_home()


func _pick_stage(n: int) -> void:
	if n == arena_stage:
		return
	arena_stage = n
	_sfx("click")
	_fill_select()
	var card: Control = sel_cards[n - 1]
	_bounce_ctrl(card)
	_tap_ripple(card.global_position + card.size * 0.5)


func _pick_mode(_i: int) -> void:
	_show_page("modes")


# ---------- the pass: two reward tracks, thirty levels, three daily jobs

func _build_pass() -> void:
	var root := _page_root("pass")
	pass_root = Control.new()
	pass_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pass_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(pass_root)


func _pass_reward(lv: int, plus: bool) -> Array:
	# [kind, amount or skin id, label]
	if plus:
		if lv == 10:
			return ["skin", "flame", "烈焰主厨"]
		if lv == 30:
			return ["skin", "gold", "黄金厨神"]
		if lv % 5 == 0:
			return ["gems", 40, "40 宝石"]
		return ["cheese", 200 + 20 * lv, "%d 奶酪" % (200 + 20 * lv)]
	if lv % 5 == 0:
		return ["gems", 10, "10 宝石"]
	return ["cheese", 80 + 10 * lv, "%d 奶酪" % (80 + 10 * lv)]


func _fill_pass() -> void:
	for c in pass_root.get_children():
		c.get_parent().remove_child(c)
		c.queue_free()
	var lv: int = _pass_level()
	var plus_on: bool = bool(cfg.get_value("pass", "plus", false))
	var free_got: Array = cfg.get_value("pass", "free", [])
	var plus_got: Array = cfg.get_value("pass", "plus_got", [])

	# --- Left Stacked Tabs: 免费奖励 (Sky-Blue) & 豪华通行证 (Warm-Gold) matching Ref #1 ---
	var free_tab := Panel.new()
	free_tab.add_theme_stylebox_override("panel", _box(Color(0.24, 0.72, 0.96), 18, Color(0.08, 0.14, 0.30), 4, 6))
	free_tab.position = Vector2(18, 118)
	free_tab.size = Vector2(148, 204)
	pass_root.add_child(free_tab)
	free_tab.add_child(_pic(ART + "icon_hat.png", Vector2(36, 26), Vector2(76, 76)))
	var ft_l := _label("免费奖励", 25, Color(1, 1, 1), 8)
	ft_l.position = Vector2(0, 126)
	ft_l.size = Vector2(148, 38)
	ft_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	free_tab.add_child(ft_l)

	var dlx_tab := Panel.new()
	dlx_tab.add_theme_stylebox_override("panel", _box(Color(0.98, 0.68, 0.14), 18, Color(0.32, 0.16, 0.04), 4, 6))
	dlx_tab.position = Vector2(18, 336)
	dlx_tab.size = Vector2(148, 204)
	pass_root.add_child(dlx_tab)
	dlx_tab.add_child(_pic(ART + "shop_chest.png", Vector2(34, 24), Vector2(80, 80)))
	var dt_l := _label("豪华通行证", 23, Color(1, 1, 1), 8)
	dt_l.position = Vector2(0, 126)
	dt_l.size = Vector2(148, 38)
	dt_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dlx_tab.add_child(dt_l)

	# --- Middle Horizontal Dual-Track Backdrop ---
	var track_bg := Panel.new()
	track_bg.add_theme_stylebox_override("panel", _box(Color(0.08, 0.24, 0.66, 0.78), 18, Color(0.12, 0.36, 0.82, 0.6), 3, 0))
	track_bg.position = Vector2(174, 118)
	track_bg.size = Vector2(898, 422)
	pass_root.add_child(track_bg)

	# Horizontal golden/blue divider bar in the middle
	var mid_bar := Panel.new()
	mid_bar.add_theme_stylebox_override("panel", _box(Color(0.14, 0.26, 0.56), 6, Color(0, 0, 0, 0), 0))
	mid_bar.position = Vector2(12, 206)
	mid_bar.size = Vector2(874, 10)
	track_bg.add_child(mid_bar)
	var mid_gold := Panel.new()
	mid_gold.add_theme_stylebox_override("panel", _box(YELLOW, 6, Color(0, 0, 0, 0), 0))
	mid_gold.position = Vector2(12, 206)
	mid_gold.size = Vector2(310, 10)
	track_bg.add_child(mid_gold)

	# Show 6 visible levels centered around current lv (e.g. Lv.17 .. Lv.22)
	var start_lv: int = clampi(lv - 1, 1, 25)
	for idx in 6:
		var n: int = start_lv + idx
		var cx: float = 16.0 + float(idx) * 145.0
		# --- Free Reward Card (Sky-Blue top row) ---
		var f_rew: Array = _pass_reward(n, false)
		var f_done: bool = free_got.has(n)
		var f_ready: bool = n <= lv and not f_done
		var f_col: Color = Color(0.88, 0.96, 1.0) if f_ready else Color(0.20, 0.52, 0.88)
		var f_bdr: Color = Color(1, 1, 1) if f_ready else Color(0.08, 0.20, 0.48)
		var f_btn := Button.new()
		f_btn.focus_mode = Control.FOCUS_NONE
		f_btn.position = Vector2(cx, 14)
		f_btn.size = Vector2(134, 178)
		for sn in ["normal", "hover", "pressed"]:
			f_btn.add_theme_stylebox_override(sn, _box(f_col, 16, f_bdr, 4, 5))
		bind_juicy_button(f_btn)
		f_btn.pressed.connect(_pass_take.bind(n, false))
		track_bg.add_child(f_btn)
		var f_icon: String = ART + ("icon_hat.png" if n % 3 == 0 else ("cheese_1.png" if f_rew[0] == "cheese" else "gem_1.png"))
		f_btn.add_child(_pic(f_icon, Vector2(27, 16), Vector2(80, 80)))
		var f_amt := _label("x%d" % int(f_rew[1]), 22, Color(1, 1, 1), 7)
		f_amt.position = Vector2(0, 96)
		f_amt.size = Vector2(134, 30)
		f_amt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		f_btn.add_child(f_amt)
		var f_st_txt: String = "已领取" if f_done else ("点击领取" if f_ready else "待解锁")
		var f_st := _label(f_st_txt, 19, Color(0.10, 0.16, 0.30) if f_ready else Color(0.88, 0.94, 1.0), 0 if f_ready else 5)
		f_st.position = Vector2(0, 138)
		f_st.size = Vector2(134, 28)
		f_st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		f_btn.add_child(f_st)

		# --- Level Pill in Middle ---
		var lv_pill := Panel.new()
		var is_cur: bool = n == lv
		lv_pill.add_theme_stylebox_override("panel", _box(YELLOW if is_cur else Color(0.14, 0.24, 0.50), 10, Color(1, 1, 1) if is_cur else Color(0.28, 0.44, 0.78), 2, 0))
		lv_pill.position = Vector2(cx + 30, 197)
		lv_pill.size = Vector2(74, 28)
		track_bg.add_child(lv_pill)
		var lv_t := _label("Lv.%d" % n, 17, Color(0.15, 0.10, 0.02) if is_cur else Color(0.92, 0.96, 1.0), 0 if is_cur else 4)
		lv_t.size = Vector2(74, 26)
		lv_t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lv_t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lv_pill.add_child(lv_t)

		# --- Deluxe Reward Card (Warm Gold-Orange bottom row matching Ref #1!) ---
		var p_rew: Array = _pass_reward(n, true)
		var p_done: bool = plus_got.has(n)
		var p_ready: bool = plus_on and n <= lv and not p_done
		var p_btn := Button.new()
		p_btn.focus_mode = Control.FOCUS_NONE
		p_btn.position = Vector2(cx, 232)
		p_btn.size = Vector2(134, 176)
		for sn in ["normal", "hover", "pressed"]:
			p_btn.add_theme_stylebox_override(sn, _box(Color(0.98, 0.74, 0.22), 16, Color(0.72, 0.40, 0.05), 4, 5))
		bind_juicy_button(p_btn)
		p_btn.pressed.connect(_pass_take.bind(n, true))
		track_bg.add_child(p_btn)
		var p_icon: String = ART + ("mystery_box.png" if n % 3 == 1 else ("gem_2.png" if n % 3 == 0 else "shop_chest.png"))
		p_btn.add_child(_pic(p_icon, Vector2(22, 18), Vector2(90, 90)))
		var p_lbl_txt: String = "颠勺盲盒" if n % 3 == 1 else ("x%d" % int(p_rew[1]))
		var p_amt := _label(p_lbl_txt, 22, Color(1, 1, 1), 8)
		p_amt.position = Vector2(0, 122)
		p_amt.size = Vector2(134, 34)
		p_amt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		p_btn.add_child(p_amt)

	# --- Right Pinned Card: 星际机甲主厨 Lv.30 终极奖励 ---
	var ult := Panel.new()
	ult.add_theme_stylebox_override("panel", _box(Color(0.98, 0.72, 0.16), 18, Color(0.98, 0.92, 0.55), 5, 6))
	ult.position = Vector2(1082, 238)
	ult.size = Vector2(180, 302)
	pass_root.add_child(ult)
	var hero_img_path: String = ART + ("hero_mech_card.jpg" if ResourceLoader.exists(ART + "hero_mech_card.jpg") else "hero_victory_group.png")
	var hp := _pic(hero_img_path, Vector2(12, 12), Vector2(156, 206))
	hp.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	hp.clip_contents = true
	ult.add_child(hp)
	var unm := _label("星际机甲主厨", 22, Color(1, 1, 1), 8)
	unm.position = Vector2(0, 222)
	unm.size = Vector2(180, 32)
	unm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ult.add_child(unm)
	var usub := _label("Lv.30 终极奖励", 18, Color(1.0, 0.94, 0.65), 6)
	usub.position = Vector2(0, 256)
	usub.size = Vector2(180, 28)
	usub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ult.add_child(usub)

	# --- Bottom-Left Horizontal 每日任务 Bar (3 side-by-side quests matching Ref #1!) ---
	var q_panel := Panel.new()
	q_panel.add_theme_stylebox_override("panel", _box(Color(0.08, 0.22, 0.54, 0.88), 16, Color(0.18, 0.42, 0.82, 0.6), 3, 4))
	q_panel.position = Vector2(24, 566)
	q_panel.size = Vector2(820, 124)
	pass_root.add_child(q_panel)
	var qh := _label("每日任务", 22, Color(1, 1, 1), 6)
	qh.position = Vector2(18, 8)
	q_panel.add_child(qh)
	var tasks: Array = [
		["在灶台守卫战中击败15只老鼠", mini(15, int(cfg.get_value("stats", "kills", 15))), 15, Color(0.28, 0.86, 0.36)],
		["累计获得50块奶酪", mini(50, int(cfg.get_value("stats", "cheese_got", 32))), 50, Color(0.26, 0.74, 0.98)],
		["放置4座防御炮塔", mini(4, int(cfg.get_value("stats", "built", 1))), 4, Color(0.26, 0.74, 0.98)]]
	for i in tasks.size():
		var t: Array = tasks[i]
		var tx: float = 18.0 + float(i) * 266.0
		var tl := _label(String(t[0]), 16, Color(0.92, 0.96, 1.0), 4)
		tl.position = Vector2(tx, 46)
		q_panel.add_child(tl)
		var bar := Panel.new()
		bar.add_theme_stylebox_override("panel", _box(Color(0.06, 0.12, 0.28), 7, Color(0, 0, 0, 0), 0))
		bar.position = Vector2(tx, 78)
		bar.size = Vector2(236, 22)
		q_panel.add_child(bar)
		var fill := Panel.new()
		fill.add_theme_stylebox_override("panel", _box(t[3], 6, Color(0, 0, 0, 0), 0))
		fill.position = Vector2(2, 2)
		fill.size = Vector2(maxf(8.0, 232.0 * float(t[1]) / float(t[2])), 18)
		bar.add_child(fill)
		var prog := _label("%d/%d %s" % [int(t[1]), int(t[2]), "已完成" if int(t[1]) >= int(t[2]) else ""], 15, Color(1, 1, 1), 4)
		prog.size = Vector2(236, 22)
		prog.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		bar.add_child(prog)

	# --- Bottom-Right Big Glossy Gold 激活豪华版 Button ---
	var buy_dlx := _btn("已激活豪华版" if plus_on else "激活豪华版
剩余时间: 14天", Vector2(360, 114), YELLOW, 30, 0.04, 10)
	buy_dlx.position = Vector2(896, 570)
	buy_dlx.add_theme_color_override("font_color", Color(1, 1, 1))
	buy_dlx.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	buy_dlx.add_theme_color_override("font_pressed_color", Color(1, 1, 1))
	buy_dlx.add_theme_constant_override("outline_size", 10)
	buy_dlx.disabled = plus_on
	buy_dlx.pressed.connect(func():
		cfg.set_value("pass", "plus", true)
		cfg.save(SAVE)
		_sfx("win")
		_fill_pass()
		_say("豪华通行证已激活！")
	)
	pass_root.add_child(buy_dlx)


func _pass_take(n: int, plus: bool) -> void:
	var key: String = "plus_took" if plus else "free"
	var took: Array = cfg.get_value("pass", key, [])
	if took.has(n) or n > _pass_level():
		return
	took.append(n)
	cfg.set_value("pass", key, took)
	var rw: Array = _pass_reward(n, plus)
	var was_c: int = cheese
	var was_g: int = gems
	if rw[0] == "cheese":
		cheese += int(rw[1])
		_fly(ART + "icon_cheese.png", cheese_lab)
	elif rw[0] == "gems":
		gems += int(rw[1])
		_fly(ART + "icon_gem.png", gem_lab)
	elif not owned.has(rw[1]):
		owned.append(String(rw[1]))
	_sfx("coin")
	_say("领到：%s" % String(rw[2]))
	_store(was_c, was_g)
	_fill_pass()


func _task_take(id: String) -> void:
	cfg.set_value("tasks", id + "_took", true)
	pass_xp += 60
	cfg.set_value("pass", "xp", pass_xp)
	cfg.save(SAVE)
	_sfx("upgrade")
	_say("通行证经验 +60")
	_fill_pass()


# ---------- team and settings

func _build_team() -> void:
	var card := _popup_root("team", "组队", Vector2(760, 440))
	team_info = Control.new()
	card.add_child(team_info)


func _fill_team() -> void:
	for c in team_info.get_children():
		c.get_parent().remove_child(c)
		c.queue_free()
	var ai: int = int(cfg.get_value("team", "ai", 0))
	for i in 4:
		var slot := Panel.new()
		var mine: bool = i == 0
		var bot: bool = i >= 1 and i <= ai
		slot.add_theme_stylebox_override("panel", _box(Color(0.14, 0.22, 0.5) if (mine or bot) else Color(0.1, 0.14, 0.3), 16, YELLOW if mine else INK, 5, 5))
		slot.position = Vector2(30 + 178 * i, 84)
		slot.size = Vector2(164, 210)
		team_info.add_child(slot)
		if mine or bot:
			var face := _pic(LOBBY + "avatar.png" if mine else ART + "avatar_chef.png", Vector2(32, 18), Vector2(100, 100))
			slot.add_child(face)
		else:
			var plus := _label("+", 80, Color(0.6, 0.72, 1.0), 0)
			plus.size = Vector2(164, 130)
			plus.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			plus.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			slot.add_child(plus)
		var nm := _label("实习厨神" if mine else ("AI 厨师 %d" % i if bot else "空位"), 20, Color(1, 1, 1), 6)
		nm.position = Vector2(0, 128)
		nm.size = Vector2(164, 30)
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		slot.add_child(nm)
		var role := _label("队长" if mine else ("AI 队友" if bot else "联机开发中"), 15, Color(0.75, 0.85, 1.0), 4)
		role.position = Vector2(0, 162)
		role.size = Vector2(164, 24)
		role.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		slot.add_child(role)
	var add := _btn("添加 AI 队友" if ai < 3 else "AI 队友已满", Vector2(220, 60), Color(0.3, 0.7, 1.0), 24)
	add.position = Vector2(40, 318)
	add.disabled = ai >= 3
	add.pressed.connect(_team_set.bind(ai + 1))
	team_info.add_child(add)
	var clear := _btn("清空队伍", Vector2(170, 60), SLATE, 24)
	clear.position = Vector2(276, 318)
	clear.pressed.connect(_team_set.bind(0))
	team_info.add_child(clear)
	var friend := _btn("联机开发中", Vector2(190, 60), YELLOW, 24)
	friend.position = Vector2(462, 318)
	friend.pressed.connect(_say.bind("多人联机功能开发中，这一版只能单人出战"))
	team_info.add_child(friend)
	var note := _label("说明：多人联机功能开发中。这里只保存 AI 队友数量。", 16, Color(0.8, 0.86, 1.0), 4)
	note.position = Vector2(40, 392)
	team_info.add_child(note)


func _team_set(n: int) -> void:
	cfg.set_value("team", "ai", clampi(n, 0, 3))
	cfg.save(SAVE)
	_fill_team()
	_stagger(team_info.get_children(), 0.0)


func _build_settings() -> void:
	var card := _popup_root("settings", "设置", Vector2(520, 360))
	settings_info = Control.new()
	card.add_child(settings_info)


func _fill_settings() -> void:
	for c in settings_info.get_children():
		c.get_parent().remove_child(c)
		c.queue_free()
	var sound := _btn("声音：关" if muted else "声音：开", Vector2(300, 70), SLATE if muted else Color(0.3, 0.7, 1.0), 28)
	sound.position = Vector2(110, 96)
	sound.pressed.connect(_settings_mute)
	settings_info.add_child(sound)
	var how := _btn("玩法说明", Vector2(300, 70), CREAM, 28)
	how.position = Vector2(110, 186)
	how.pressed.connect(_open.bind("help"))
	settings_info.add_child(how)
	var ver := _label("灶台乱斗 V1 测试版", 16, Color(0.75, 0.82, 1.0), 4)
	ver.position = Vector2(0, 286)
	ver.size = Vector2(520, 24)
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	settings_info.add_child(ver)


func _settings_mute() -> void:
	_toggle_mute()
	_fill_settings()


func _popup_root(name_: String, title: String, size: Vector2) -> Panel:
	var veil := ColorRect.new()
	veil.color = Color(0.03, 0.02, 0.08, 0.72)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.visible = false
	add_child(veil)
	var card := Panel.new()
	card.add_theme_stylebox_override("panel", _box(NAVY, 22, INK, 6, 8))
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.position = -size * 0.5 + Vector2(0, 24)
	card.size = size
	card.pivot_offset = size * 0.5
	veil.add_child(card)
	var head := _label(title, 36, YELLOW, 12)
	head.position = Vector2(30, 10)
	card.add_child(head)
	var x := _btn("×", Vector2(56, 52), CORAL, 30, 0.0, 6)
	x.position = Vector2(size.x - 74, 12)
	x.pressed.connect(_close)
	card.add_child(x)
	popups[name_] = veil
	return card


func _open(name_: String) -> void:
	if popup != "":
		popups[popup].visible = false
	popup = name_
	if name_ == "levels":
		_fill_levels()
	elif name_ == "wardrobe":
		_fill_wardrobe()
	elif name_ == "team":
		_fill_team()
	elif name_ == "settings":
		_fill_settings()
	var veil: ColorRect = popups[name_]
	veil.visible = true
	veil.modulate.a = 0.0
	var card: Control = veil.get_child(0)
	card.scale = Vector2(0.8, 0.8)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(veil, "modulate:a", 1.0, 0.14)
	tw.tween_property(card, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if name_ == "levels":
		_stagger(level_grid.get_children(), 0.08)
	elif name_ == "wardrobe":
		_stagger(wardrobe_info.get_children(), 0.08)
	elif name_ == "team":
		_stagger(team_info.get_children(), 0.08)
	elif name_ == "settings":
		_stagger(settings_info.get_children(), 0.08)


func _close() -> void:
	if popup == "":
		return
	var veil: ColorRect = popups[popup]
	var card: Control = veil.get_child(0)
	popup = ""
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(veil, "modulate:a", 0.0, 0.16).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(card, "scale", Vector2(0.88, 0.88), 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(veil.hide)


func _build_levels() -> void:
	var card := _popup_root("levels", "主线战役", Vector2(900, 600))
	level_grid = GridContainer.new()
	level_grid.columns = 3
	level_grid.add_theme_constant_override("h_separation", 18)
	level_grid.add_theme_constant_override("v_separation", 12)
	level_grid.position = Vector2(42, 74)
	card.add_child(level_grid)


func _fill_levels() -> void:
	for c in level_grid.get_children():
		c.get_parent().remove_child(c)
		c.queue_free()
	for n in range(1, 10):
		var open: bool = n <= unlocked
		var b := _btn("", Vector2(260, 160), CREAM if open else Color(0.4, 0.42, 0.5), 18, 0.0, 8)
		level_grid.add_child(b)
		var thumb := _pic(A + "map%02d.jpg" % n, Vector2(10, 10), Vector2(240, 92))
		thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		thumb.modulate = Color(1, 1, 1) if open else Color(0.35, 0.35, 0.4)
		b.add_child(thumb)
		var nm := _label("%d  %s" % [n, NAMES[n - 1]], 18, INK, 0)
		nm.position = Vector2(14, 104)
		nm.size = Vector2(160, 40)
		nm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		b.add_child(nm)
		var got: int = int(stars[n - 1])
		var sl := _label(("★".repeat(got) + "☆".repeat(3 - got)) if open else "未解锁", 20 if open else 16, Color(0.85, 0.5, 0.05) if open else CREAM, 0)
		sl.position = Vector2(170, 104)
		sl.size = Vector2(80, 40)
		sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		sl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		b.add_child(sl)
		if open:
			b.pressed.connect(_pick.bind(n))
		else:
			b.pressed.connect(_say.bind("先通关第 %d 关" % (n - 1)))


func _build_help() -> void:
	var card := _popup_root("help", "玩法指南", Vector2(820, 520))
	var body := _label("· 左手拖动移动主厨，右手点平底锅挥锅\n· 点空地建炮塔，点炮塔升级或回收\n· 老鼠走到金门会偷走奶酪，20 块奶酪丢光就输\n· 敲碎木箱能拿奶酪；油桶一敲就炸\n· 蜂蜜减速后用辣椒点燃，触发焦糖炙烤\n· 蜂蜜减速后用肉丸砸中，留下拔丝陷阱\n· 通关按剩余奶酪给 1–3 星，星越多奖励越多\n· 奶酪在工坊里永久升级炮塔", 22, CREAM, 6)
	body.position = Vector2(40, 86)
	body.size = Vector2(740, 400)
	body.add_theme_constant_override("line_spacing", 10)
	card.add_child(body)


func _build_wardrobe() -> void:
	var card := _popup_root("wardrobe", "主厨外观", Vector2(1010, 560))
	wardrobe_info = Control.new()
	wardrobe_info.position = Vector2(34, 84)
	card.add_child(wardrobe_info)


func _fill_wardrobe() -> void:
	for c in wardrobe_info.get_children():
		c.get_parent().remove_child(c)
		c.queue_free()
	var sc := ScrollContainer.new()
	sc.size = Vector2(944, 462)
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	wardrobe_info.add_child(sc)
	var strip := Control.new()
	strip.custom_minimum_size = Vector2(HEROES.size() * 314.0, 452)
	sc.add_child(strip)
	var x: float = 0.0
	spin = []
	for s in HEROES:
		var id: String = String(s[0])
		var rare: Array = RARITY[int(s[3])]
		var hue: Color = rare[1]
		var plate := Panel.new()
		plate.add_theme_stylebox_override("panel", _box(Color(0.1, 0.11, 0.18), 16, YELLOW if id == hero_id else hue.darkened(0.35), 5, 6))
		plate.position = Vector2(x, 0)
		plate.size = Vector2(300, 448)
		strip.add_child(plate)
		var halo := TextureRect.new()
		halo.texture = Outfit._spark()
		halo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		halo.modulate = Color(hue.r, hue.g, hue.b, 0.4)
		halo.position = Vector2(-10, 10)
		halo.size = Vector2(320, 320)
		halo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		plate.add_child(halo)
		var st: Dictionary = _stage(292.0, true, String(s[5]), true)
		var show_box: SubViewportContainer = st["box"]
		show_box.position = Vector2(4, 22)
		plate.add_child(show_box)
		spin.append(st["pivot"])
		var turn_btn := Button.new()
		turn_btn.flat = true
		turn_btn.focus_mode = Control.FOCUS_NONE
		turn_btn.position = Vector2(10, 40)
		turn_btn.size = Vector2(280, 262)
		turn_btn.pressed.connect(_spin_kick.bind(st["pivot"]))
		plate.add_child(turn_btn)
		var tag := Panel.new()
		tag.add_theme_stylebox_override("panel", _box(hue, 6, INK, 3, 3, 0.25))
		tag.position = Vector2(-8, 10)
		tag.size = Vector2(96, 34)
		plate.add_child(tag)
		var tl := _label(String(rare[0]), 19, Color(1, 1, 1), 6)
		tl.size = Vector2(96, 30)
		tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		tag.add_child(tl)
		var hint := _label("点模型旋转", 14, Color(0.75, 0.8, 0.95), 4)
		hint.position = Vector2(204, 16)
		plate.add_child(hint)
		var nm := _label(String(s[1]), 27, Color(1, 1, 1), 8)
		nm.position = Vector2(0, 306)
		nm.size = Vector2(300, 40)
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		plate.add_child(nm)
		var about := _label(String(s[4]), 15, Color(0.82, 0.86, 1.0), 4)
		about.position = Vector2(0, 342)
		about.size = Vector2(300, 24)
		about.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		plate.add_child(about)
		var have: bool = owned_heroes.has(id)
		var text: String = "出战中" if id == hero_id else ("选择出战" if have else "%d 宝石" % int(s[2]))
		var go := _btn(text, Vector2(210, 56), CREAM if have else Color(0.72, 0.42, 0.98), 23)
		go.position = Vector2(45, 374)
		go.disabled = id == hero_id
		go.pressed.connect(_hero_press.bind(id, int(s[2]), String(s[5])))
		plate.add_child(go)
		x += 321.0


func _claim_daily() -> void:
	cfg.set_value("daily", "day", Time.get_date_string_from_system())
	var was: int = cheese
	cheese += 100
	_store(was, -1)
	_fill_shop()
	_say("奶酪 +100")
	_sfx("coin")


func _hero_press(id: String, price: int, fallback_skin: String) -> void:
	var was: int = gems
	if not owned_heroes.has(id):
		if gems < price:
			_say("宝石不够")
			return
		gems -= price
		owned_heroes.append(id)
	hero_id = id
	skin = fallback_skin
	_store(-1, was)
	_dress_home()
	_fill_wardrobe()
	_say("已切换出战主角")


func _skin_press(id: String, price: int) -> void:
	var was: int = gems
	if not owned.has(id):
		if gems < price:
			_say("宝石不够")
			return
		gems -= price
		owned.append(id)
	skin = id
	_store(-1, was)
	_dress_home()
	_fill_wardrobe()
	_say("已换上新外观")


# ---------- workshop: three turret cards, the painting on its stand, the bars, the recipe, the upgrade

func _build_workshop() -> void:
	var root := _page_root("workshop")
	wk_root = Control.new()
	wk_root.set_anchors_preset(Control.PRESET_CENTER)
	wk_root.position = Vector2(-640, -360)
	wk_root.size = Vector2(1280, 720)
	wk_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(wk_root)


func _fill_workshop() -> void:
	for c in wk_root.get_children():
		c.get_parent().remove_child(c)
		c.queue_free()
	var t: Array = TOWERS[wk_sel]
	var kind: String = String(t[0])
	var lv: int = int(wk[kind])
	wk_cards = []
	var shelf := Panel.new()
	shelf.add_theme_stylebox_override("panel", _box(Color(0.1, 0.1, 0.2, 0.72), 22, Color(0, 0, 0, 0), 0))
	shelf.position = Vector2(30, 102)
	shelf.size = Vector2(432, 578)
	wk_root.add_child(shelf)
	for i in TOWERS.size():
		var on: bool = i == wk_sel
		var card := Button.new()
		card.focus_mode = Control.FOCUS_NONE
		card.position = Vector2(18, 16 + 186 * i)
		card.size = Vector2(396, 172)
		var sb := _box(Color(0.5, 0.31, 0.16) if on else Color(0.2, 0.23, 0.33), 18, Color(1.0, 0.66, 0.2) if on else Color(0.36, 0.42, 0.58), 5, 6)
		if on:
			sb.shadow_color = Color(1.0, 0.6, 0.15, 0.55)
			sb.shadow_size = 14
		for st in ["normal", "hover", "pressed"]:
			card.add_theme_stylebox_override(st, sb)
		bind_juicy_button(card)
		wk_cards.append(card)
		card.pressed.connect(_pick_tower.bind(i))
		shelf.add_child(card)
		card.add_child(_pic(ART + String(TOWERS[i][5]), Vector2(12, 10), Vector2(170, 146)))
		var nm := _label(String(TOWERS[i][1]), 30, Color(1, 1, 1), 10)
		nm.position = Vector2(186, 36)
		card.add_child(nm)
		var lvl := _label("Lv.%d" % int(wk[String(TOWERS[i][0])]), 28, Color(1, 1, 1), 10)
		lvl.position = Vector2(190, 86)
		card.add_child(lvl)
		if on:
			var picked := _label("已选择", 22, Color(1.0, 0.72, 0.2), 8)
			picked.position = Vector2(70, 124)
			card.add_child(picked)
	# the stand: a cone of light, a glowing disc, the painting bobbing above it
	var drum: Dictionary = _stage(640.0, false)
	var drum_box: SubViewportContainer = drum["box"]
	drum_box.position = Vector2(400, 86)
	wk_root.add_child(drum_box)
	wk_art = _pic(ART + String(t[5]), Vector2(492, 96), Vector2(456, 420))
	wk_root.add_child(wk_art)
	var dmg_k: float = 1.0 + 0.08 * float(lv - 1)
	var rng_k: float = 1.0 + 0.03 * float(lv - 1)
	var rows: Array = [["攻击力", float(t[2]) * dmg_k, 72.0], ["射速", 60.0 / float(t[3]), 150.0], ["射程", float(t[4]) * rng_k * 10.0, 72.0]]
	var y: float = 130.0
	for r in rows:
		var cap := _label(String(r[0]), 28, Color(1, 1, 1), 10)
		cap.position = Vector2(958, y)
		wk_root.add_child(cap)
		var lit: int = clampi(int(round(float(r[1]) / float(r[2]) * 8.0)), 1, 8)
		for c in 8:
			var cell := Panel.new()
			cell.add_theme_stylebox_override("panel", _box(YELLOW if c < lit else Color(0.09, 0.1, 0.2), 3, INK if c < lit else Color(0.2, 0.22, 0.36), 2, 2 if c < lit else 0))
			cell.position = Vector2(958 + 31 * c, y + 42)
			cell.size = Vector2(28, 20)
			wk_root.add_child(cell)
		var val := _label(str(int(round(float(r[1])))), 28, Color(1, 1, 1), 10)
		val.position = Vector2(1212, y + 30)
		wk_root.add_child(val)
		y += 76.0
	var recipe := Panel.new()
	recipe.add_theme_stylebox_override("panel", _box(Color(0.1, 0.1, 0.22, 0.92), 18, Color(0, 0, 0, 0), 0))
	recipe.position = Vector2(946, 376)
	recipe.size = Vector2(314, 150)
	wk_root.add_child(recipe)
	var meat: bool = kind == "meat"
	var left := _label("蜂蜜+肉丸 = " if meat else "蜂蜜+辣椒 = ", 21, Color(1, 1, 1), 8)
	left.position = Vector2(14, 12)
	recipe.add_child(left)
	var right := _label("拔丝陷阱" if meat else "焦糖炙烤暴击", 21, YELLOW, 8)
	right.position = Vector2(150, 12)
	recipe.add_child(right)
	recipe.add_child(_pic(ART + ("art_meat.png" if meat else "combo_chili.png"), Vector2(16, 62), Vector2(72, 72)))
	recipe.add_child(_pic(ART + "combo_honey.png", Vector2(122, 62), Vector2(72, 72)))
	recipe.add_child(_pic(ART + "combo_burst.png", Vector2(222, 58), Vector2(82, 78)))
	for mark in [["+", 94.0], ["=", 198.0]]:
		var sl := _label(String(mark[0]), 30, Color(1, 1, 1), 8)
		sl.position = Vector2(float(mark[1]), 76)
		recipe.add_child(sl)
	var note := _label("工坊等级 %d/5 · 每级攻击 +8%% 射程 +3%%" % lv, 15, Color(0.8, 0.85, 1.0), 5)
	note.position = Vector2(948, 536)
	wk_root.add_child(note)
	var cost: int = 150 * lv
	var by_point: bool = points > 0 and lv < 5
	var up := _btn("已满级" if lv >= 5 else ("强化点升级 ×%d" % points if by_point else "升级 (%d      )" % cost), Vector2(316, 96), YELLOW, 32 if by_point else 38, 0.0, 12)
	up.add_theme_color_override("font_color", Color(1, 1, 1))
	up.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	up.add_theme_color_override("font_pressed_color", Color(1, 1, 1))
	up.add_theme_constant_override("outline_size", 12)
	up.position = Vector2(944, 574)
	up.disabled = lv >= 5
	up.pressed.connect(_upgrade.bind(kind, cost))
	wk_root.add_child(up)
	if lv < 5 and not by_point:
		up.add_child(_pic(ART + "icon_cheese.png", Vector2(214, 18), Vector2(52, 46)))


func _pick_tower(i: int) -> void:
	wk_sel = i
	_fill_workshop()


func _upgrade(kind: String, cost: int) -> void:
	if int(wk[kind]) >= 5:
		return
	var was: int = cheese
	if points > 0:
		points -= 1
	elif cheese < cost:
		_say("奶酪不够，去打一关或到商店看看")
		return
	else:
		cheese -= cost
	wk[kind] = int(wk[kind]) + 1
	_store(was, -1)
	_fill_workshop()
	_say("升级成功，下一场战斗生效")
	_sfx("upgrade")


# ---------- shop

func _build_shop() -> void:
	var root := _page_root("shop")
	shop_root = Control.new()
	shop_root.set_anchors_preset(Control.PRESET_CENTER)
	shop_root.position = Vector2(-640, -360)
	shop_root.size = Vector2(1280, 720)
	shop_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(shop_root)


func _ribbon(parent: Control, text: String, pos: Vector2, size: Vector2, font_size: int) -> void:
	var rb := Panel.new()
	rb.add_theme_stylebox_override("panel", _box(Color(0.9, 0.42, 0.2), 6, Color(0.5, 0.2, 0.08), 4, 4))
	rb.position = pos
	rb.size = size
	parent.add_child(rb)
	var l := _label(text, font_size, Color(1, 1, 1), 10)
	l.size = size - Vector2(0, 6)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	rb.add_child(l)


func _fill_shop() -> void:
	for c in shop_root.get_children():
		c.get_parent().remove_child(c)
		c.queue_free()
	shop_cards = []
	var today: String = Time.get_date_string_from_system()
	# left: today's box, and the free cheese under it
	var deal := Panel.new()
	deal.add_theme_stylebox_override("panel", _box(Color(0.17, 0.19, 0.27), 16, Color(0.9, 0.68, 0.3), 4, 6))
	deal.position = Vector2(60, 104)
	deal.size = Vector2(372, 392)
	shop_root.add_child(deal)
	shop_cards.append(deal)
	deal.add_child(_pic(ART + "shop_chest.png", Vector2(46, 62), Vector2(280, 200)))
	_ribbon(deal, "每日特惠礼盒", Vector2(-10, 10), Vector2(392, 56), 30)
	var what := _label("300 宝石 + 500 奶酪", 24, Color(1, 1, 1), 10)
	what.position = Vector2(0, 262)
	what.size = Vector2(372, 36)
	what.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	deal.add_child(what)
	var got_deal: bool = String(cfg.get_value("daily", "deal", "")) == today
	var buy := _btn("今日已购" if got_deal else "¥12  限购 3 折", Vector2(264, 66), YELLOW, 26, 0.0, 10)
	buy.add_theme_color_override("font_color", Color(1, 1, 1))
	buy.add_theme_constant_override("outline_size", 10)
	buy.position = Vector2(54, 306)
	buy.disabled = got_deal
	buy.pressed.connect(_pay_open.bind("每日特惠礼盒", "¥12", -1, "shop_chest.png"))
	deal.add_child(buy)
	var free := Panel.new()
	free.add_theme_stylebox_override("panel", _box(Color(0.2, 0.22, 0.14), 16, Color(0.75, 0.85, 0.35), 4, 6))
	free.position = Vector2(60, 512)
	free.size = Vector2(372, 172)
	shop_root.add_child(free)
	shop_cards.append(free)
	free.add_child(_pic(ART + "cheese_1.png", Vector2(10, 30), Vector2(140, 110)))
	var ft := _label("每日免费奶酪", 26, Color(1, 1, 1), 10)
	ft.position = Vector2(152, 14)
	free.add_child(ft)
	var fn := _label("+100", 34, YELLOW, 10)
	fn.position = Vector2(152, 48)
	free.add_child(fn)
	var claimed: bool = String(cfg.get_value("daily", "day", "")) == today
	var take := _btn("明天再来" if claimed else "免费领取", Vector2(190, 56), CREAM if claimed else Color(0.55, 0.85, 0.3), 24, 0.0, 8)
	take.position = Vector2(156, 100)
	take.disabled = claimed
	take.pressed.connect(_claim_daily)
	free.add_child(take)
	# picture, title, price text, gem price (0 = paid with money), what it gives, gems granted
	var goods: Array = [
		["gem_1.png", "60 宝石", "¥6", 0, "", 60], ["gem_2.png", "300 宝石", "¥30", 0, "", 300], ["gem_3.png", "980 宝石", "¥98", 0, "", 980],
		["cheese_1.png", "1000 奶酪", "50", 50, "cheese1000", 0], ["cheese_2.png", "3000 奶酪", "120", 120, "cheese3000", 0], ["mystery_box.png", "颠勺盲盒", "200", 200, "box", 0]]
	for row in 2:
		var tab := Panel.new()
		tab.add_theme_stylebox_override("panel", _box(Color(0.15, 0.17, 0.25), 8, Color(0, 0, 0, 0), 0, 0, -0.3))
		tab.position = Vector2(478, 88 + 312 * row)
		tab.size = Vector2(250 if row == 0 else 190, 44)
		shop_root.add_child(tab)
		var tl := _label("宝石充值 · 模拟" if row == 0 else "奶酪与盲盒", 26, Color(1, 1, 1), 8)
		tl.position = Vector2(20, 0)
		tl.size = Vector2(230, 40)
		tl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		tab.add_child(tl)
		for col in 3:
			var g: Array = goods[row * 3 + col]
			var is_box: bool = String(g[4]) == "box"
			var card := Panel.new()
			card.add_theme_stylebox_override("panel", _box(Color(0.24, 0.16, 0.36) if is_box else Color(0.17, 0.19, 0.27), 14, Color(0.8, 0.5, 1.0) if is_box else INK, 5, 6, 0.04))
			card.position = Vector2(470 + 256 * col, 134 + 312 * row)
			card.size = Vector2(236, 250)
			shop_root.add_child(card)
			shop_cards.append(card)
			var name_lab := _label(String(g[1]), 28 if String(g[1]).length() <= 6 else 24, Color(1, 1, 1), 10)
			name_lab.position = Vector2(0, 8)
			name_lab.size = Vector2(236, 40)
			name_lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			card.add_child(name_lab)
			card.add_child(_pic(ART + String(g[0]), Vector2(32, 52), Vector2(172, 124)))
			if is_box:
				var odds := _label("传说皮肤 · 奶酪 · 强化点", 14, Color(0.9, 0.82, 1.0), 4)
				odds.position = Vector2(0, 46)
				odds.size = Vector2(236, 20)
				odds.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				card.add_child(odds)
			var price := _btn(String(g[2]) + ("      " if int(g[3]) > 0 else ""), Vector2(136, 50), YELLOW, 26, 0.0, 6)
			price.add_theme_color_override("font_color", Color(1, 1, 1))
			price.add_theme_color_override("font_hover_color", Color(1, 1, 1))
			price.add_theme_color_override("font_pressed_color", Color(1, 1, 1))
			price.add_theme_constant_override("outline_size", 10)
			price.position = Vector2(50, 186)
			card.add_child(price)
			if is_box:
				price.add_child(_pic(ART + "icon_gem.png", Vector2(78, 6), Vector2(34, 32)))
				price.pressed.connect(_gacha_buy)
			elif int(g[3]) > 0:
				price.add_child(_pic(ART + "icon_gem.png", Vector2(78, 6), Vector2(34, 32)))
				price.pressed.connect(_buy.bind(String(g[4]), int(g[3])))
			else:
				price.pressed.connect(_pay_open.bind(String(g[1]), String(g[2]), int(g[5]), String(g[0])))


func _buy(what: String, price: int) -> void:
	if gems < price:
		_say("宝石不够，可以在上面充值")
		return
	var was_c: int = cheese
	var was_g: int = gems
	gems -= price
	cheese += 1000 if what == "cheese1000" else 3000
	_say("奶酪 +%d" % (cheese - was_c))
	_sfx("coin")
	_fly(ART + "icon_cheese.png", cheese_lab)
	_store(was_c, was_g)


# ---------- pretend checkout: nothing is charged, the gems simply arrive

func _build_pay() -> void:
	var card := _popup_root("pay", "模拟支付", Vector2(560, 430))
	pay_info = Control.new()
	card.add_child(pay_info)


func _pay_open(title: String, price: String, amount: int, pic: String) -> void:
	for c in pay_info.get_children():
		c.get_parent().remove_child(c)
		c.queue_free()
	pay_info.add_child(_pic(ART + pic, Vector2(40, 84), Vector2(170, 140)))
	var nm := _label(title, 34, Color(1, 1, 1), 10)
	nm.position = Vector2(230, 96)
	pay_info.add_child(nm)
	var pr := _label(price, 44, YELLOW, 12)
	pr.position = Vector2(230, 144)
	pay_info.add_child(pr)
	var note := _label("测试版模拟支付：不会真的扣钱，确认后直接到账。\n正式上架前要换成 App Store 内购。", 17, Color(0.82, 0.86, 1.0), 5)
	note.position = Vector2(40, 238)
	note.size = Vector2(480, 60)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pay_info.add_child(note)
	var no := _btn("取消", Vector2(190, 66), SLATE, 28)
	no.position = Vector2(50, 326)
	no.pressed.connect(_close)
	pay_info.add_child(no)
	var yes := _btn("确认支付", Vector2(230, 66), Color(0.4, 0.8, 0.35), 28)
	yes.position = Vector2(280, 326)
	yes.pressed.connect(_pay_confirm.bind(amount))
	pay_info.add_child(yes)
	_open("pay")


func _pay_confirm(amount: int) -> void:
	var was_c: int = cheese
	var was_g: int = gems
	if amount == -2:
		cfg.set_value("pass", "plus", true)
		cfg.save(SAVE)
		_close()
		_sfx("upgrade")
		_say("豪华通行证已解锁")
		_fill_pass()
		return
	if amount < 0:
		# the daily box
		gems += 300
		cheese += 500
		cfg.set_value("daily", "deal", Time.get_date_string_from_system())
	else:
		gems += amount
	_close()
	_sfx("coin")
	_fly(ART + "icon_gem.png", gem_lab)
	_store(was_c, was_g)
	_fill_shop()
	_say("宝石 +%d 已到账" % (gems - was_g))


func _fly(pic: String, to: Control) -> void:
	# a handful of icons leave the middle of the screen and land on the counter in the top bar
	var from: Vector2 = get_viewport_rect().size * 0.5
	var goal: Vector2 = to.global_position + to.size * 0.5 - Vector2(60, 0)
	for i in 12:
		var ic := _pic(pic, from + Vector2(randf_range(-90, 90), randf_range(-60, 60)) - Vector2(24, 24), Vector2(48, 48))
		ic.z_index = 50
		add_child(ic)
		ic.pivot_offset = Vector2(24, 24)
		ic.scale = Vector2.ZERO
		var tw := ic.create_tween()
		tw.tween_interval(0.04 * float(i))
		tw.tween_property(ic, "scale", Vector2.ONE * 1.2, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(ic, "position", goal - Vector2(24, 24), 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(ic, "scale", Vector2.ONE * 0.5, 0.42)
		tw.tween_callback(_sparks.bind(goal))
		tw.tween_callback(ic.queue_free)


# ---------- the tossed blind box

func _gacha_buy() -> void:
	if gacha != null:
		return
	if gems < 200:
		_say("宝石不够，可以在上面充值")
		return
	var was_c: int = cheese
	var was_g: int = gems
	gems -= 200
	# the prize is decided and saved before the show starts, so closing the game mid-way loses nothing
	var missing: Array = []
	for s in SKINS:
		if int(s[3]) == 2 and not owned.has(s[0]):
			missing.append(String(s[0]))
	var roll: float = randf()
	var prize: Array = []
	if roll < 0.12 and not missing.is_empty():
		var id: String = missing[randi() % missing.size()]
		owned.append(id)
		prize = ["skin", id]
	elif roll < 0.45:
		var n: int = 2 if roll < 0.2 else 1
		points += n
		prize = ["points", n]
	else:
		var n2: int = [800, 1200, 2500][randi() % 3]
		cheese += n2
		prize = ["cheese", n2]
	_store(was_c if prize[0] != "cheese" else cheese, was_g)
	_gacha_run(prize, false)


func _gacha_run(prize: Array, held: bool) -> void:
	var gold: bool = prize[0] == "skin"
	var hue: Color = Color(1.0, 0.76, 0.2) if gold else Color(0.72, 0.42, 1.0)
	gacha = Control.new()
	gacha.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	gacha.z_index = 40
	add_child(gacha)
	var veil := ColorRect.new()
	veil.color = Color(0.04, 0.02, 0.1, 0.94)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	gacha.add_child(veil)
	var mid := Control.new()
	mid.set_anchors_preset(Control.PRESET_CENTER)
	gacha.add_child(mid)
	var head := _label("颠勺盲盒", 46, YELLOW, 14)
	head.position = Vector2(-300, -330)
	head.size = Vector2(600, 60)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mid.add_child(head)
	# the pillar of light, hidden until the box bursts
	var pillar := Polygon2D.new()
	pillar.polygon = PackedVector2Array([Vector2(-150, -420), Vector2(150, -420), Vector2(70, 260), Vector2(-70, 260)])
	var top_c := Color(hue.r, hue.g, hue.b, 0.0)
	var low_c := Color(hue.r, hue.g, hue.b, 0.75)
	pillar.vertex_colors = PackedColorArray([top_c, top_c, low_c, low_c])
	pillar.scale = Vector2(0.0, 1.0)
	mid.add_child(pillar)
	var halo := TextureRect.new()
	halo.texture = Outfit._spark()
	halo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	halo.modulate = Color(hue.r, hue.g, hue.b, 0.0)
	halo.position = Vector2(-330, -390)
	halo.size = Vector2(660, 660)
	mid.add_child(halo)
	var pan := _pic(A + "ui/pan.png", Vector2(-130, 60), Vector2(260, 260))
	pan.name = "pan"
	head.name = "head"
	pan.pivot_offset = Vector2(130, 130)
	mid.add_child(pan)
	var box := _pic(ART + "mystery_box.png", Vector2(-95, -40), Vector2(190, 160))
	box.pivot_offset = Vector2(95, 80)
	mid.add_child(box)
	var tw := gacha.create_tween()
	# 1. the pan winds up: shakes that grow
	for i in 10:
		var amp: float = 4.0 + 2.2 * float(i)
		var side: float = -1.0 if i % 2 == 0 else 1.0
		tw.tween_property(pan, "position:x", -130.0 + amp * side, 0.07)
		tw.parallel().tween_property(box, "position:x", -95.0 + amp * side * 0.8, 0.07)
		tw.parallel().tween_property(pan, "rotation", 0.03 * side * float(i) * 0.3, 0.07)
	tw.tween_property(pan, "position", Vector2(-130, 96), 0.12).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(box, "position", Vector2(-95, -4), 0.12)
	tw.parallel().tween_property(pan, "rotation", 0.0, 0.12)
	# 2. the toss
	tw.tween_callback(_sfx.bind("upgrade"))
	tw.tween_property(pan, "position:y", -10.0, 0.1).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(box, "position:y", -300.0, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(box, "rotation", TAU * 2.0, 0.42)
	tw.parallel().tween_property(box, "scale", Vector2.ONE * 1.25, 0.42)
	tw.tween_property(pan, "position:y", 60.0, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# 3. the burst
	tw.tween_callback(_gacha_burst.bind(mid, box, pillar, halo, prize, hue, held))


func _gacha_burst(mid: Control, box: Control, pillar: Polygon2D, halo: Control, prize: Array, hue: Color, held: bool) -> void:
	_sfx("coin")
	box.visible = false
	mid.get_node("pan").visible = false
	mid.get_node("head").visible = false
	var flash := ColorRect.new()
	flash.color = Color(1, 1, 1, 0.9)
	flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gacha.add_child(flash)
	var tw := gacha.create_tween()
	tw.set_parallel(true)
	tw.tween_property(flash, "color:a", 0.0, 0.35)
	tw.tween_property(pillar, "scale:x", 1.0, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(halo, "modulate:a", 0.75, 0.2)
	# the whole screen jolts
	var jolt := gacha.create_tween()
	for i in 6:
		jolt.tween_property(gacha, "position", Vector2(randf_range(-16, 16), randf_range(-12, 12)) * (1.0 - float(i) / 6.0), 0.04)
	jolt.tween_property(gacha, "position", Vector2.ZERO, 0.04)
	var centre: Vector2 = get_viewport_rect().size * 0.5 + Vector2(0, -220)
	for i in 5:
		_sparks(centre + Vector2(randf_range(-120, 120), randf_range(-80, 80)))
	# 4. the prize card
	var names: Dictionary = {"skin": "传说主厨外观", "points": "炮塔强化点", "cheese": "一大堆奶酪"}
	var title: String = String(names[prize[0]])
	var detail: String = ""
	var pic: String = ART + "cheese_2.png"
	var rare: int = 1
	if prize[0] == "skin":
		rare = 2
		for s in SKINS:
			if s[0] == prize[1]:
				detail = "%s · 已放进主厨外观" % String(s[1])
		pic = ART + "avatar_chef.png"
	elif prize[0] == "points":
		detail = "×%d · 到炮塔工坊免费升一级" % int(prize[1])
		pic = ART + "art_chili.png"
	else:
		detail = "+%d 奶酪" % int(prize[1])
	var card := Panel.new()
	card.add_theme_stylebox_override("panel", _box(NAVY, 22, hue, 6, 8))
	card.position = Vector2(-210, -300)
	card.size = Vector2(420, 330)
	card.pivot_offset = Vector2(210, 165)
	card.scale = Vector2(0.2, 0.2)
	card.modulate.a = 0.0
	mid.add_child(card)
	var tag := Panel.new()
	tag.add_theme_stylebox_override("panel", _box(RARITY[rare][1], 6, INK, 3, 3, 0.25))
	tag.position = Vector2(-10, 14)
	tag.size = Vector2(110, 38)
	card.add_child(tag)
	var tl := _label(String(RARITY[rare][0]), 21, Color(1, 1, 1), 6)
	tl.size = Vector2(110, 34)
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tag.add_child(tl)
	if prize[0] == "skin":
		var st: Dictionary = _stage(230.0, true, String(prize[1]), true)
		var sb: SubViewportContainer = st["box"]
		sb.position = Vector2(95, 4)
		card.add_child(sb)
		spin.append(st["pivot"])
	else:
		card.add_child(_pic(pic, Vector2(120, 34), Vector2(180, 150)))
	var nm := _label(title, 32, hue, 10)
	nm.position = Vector2(0, 196)
	nm.size = Vector2(420, 44)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	card.add_child(nm)
	var dl := _label(detail, 20, Color(1, 1, 1), 6)
	dl.position = Vector2(0, 242)
	dl.size = Vector2(420, 30)
	dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	card.add_child(dl)
	var ok := _btn("收下", Vector2(220, 64), YELLOW, 30)
	ok.position = Vector2(-110, 70)
	ok.modulate.a = 0.0
	ok.pressed.connect(_gacha_done)
	mid.add_child(ok)
	var pop := gacha.create_tween()
	pop.tween_interval(0.22)
	pop.tween_property(card, "modulate:a", 1.0, 0.08)
	pop.parallel().tween_property(card, "scale", Vector2.ONE, 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	pop.tween_property(ok, "modulate:a", 1.0, 0.15)
	if held:
		ok.disabled = true


func _gacha_done() -> void:
	if gacha == null:
		return
	var g: Control = gacha
	gacha = null
	var tw := g.create_tween()
	tw.tween_property(g, "modulate:a", 0.0, 0.15)
	tw.tween_callback(g.queue_free)
	_fill_shop()
	_roll(cheese_lab, cheese, cheese)


# ---------- the loading card between the menu and a battle

func _show_loading(until: float, then_go: bool) -> void:
	loading = Control.new()
	loading.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(loading)
	var pic := TextureRect.new()
	pic.texture = load(ART + "bg_loading_1.jpg")
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	loading.add_child(pic)
	var low := Control.new()
	low.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	low.position = Vector2(-640, -210)
	low.size = Vector2(1280, 210)
	loading.add_child(low)
	var cap := _label("正在热锅备战… 0%", 46, Color(1.0, 0.86, 0.45), 16)
	cap.position = Vector2(0, 0)
	cap.size = Vector2(1280, 64)
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	low.add_child(cap)
	var track := Panel.new()
	track.add_theme_stylebox_override("panel", _box(Color(0.1, 0.08, 0.08), 22, Color(0.72, 0.68, 0.62), 6, 4))
	track.position = Vector2(232, 70)
	track.size = Vector2(816, 56)
	low.add_child(track)
	var fill := Panel.new()
	fill.add_theme_stylebox_override("panel", _box(Color(1.0, 0.62, 0.1), 16, Color(1.0, 0.86, 0.3), 4))
	fill.position = Vector2(10, 9)
	fill.size = Vector2(20, 34)
	track.add_child(fill)
	var rider := _pic(ART + "cheese_1.png", Vector2(0, -50), Vector2(64, 56))
	track.add_child(rider)
	var tip := Panel.new()
	tip.add_theme_stylebox_override("panel", _box(Color(0.1, 0.13, 0.2, 0.95), 10, INK, 4))
	tip.position = Vector2(290, 144)
	tip.size = Vector2(700, 48)
	low.add_child(tip)
	var tl := _label("小提示：" + String(TIPS[randi() % TIPS.size()]), 22, Color(1, 1, 1), 8)
	tl.size = Vector2(700, 44)
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tip.add_child(tl)
	loading.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(loading, "modulate:a", 1.0, 0.12)
	tw.tween_method(_loading_step.bind(cap, fill, rider), 0.0, until, 1.0 * until).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if then_go:
		tw.tween_callback(get_tree().change_scene_to_file.bind("res://zt_game.tscn"))


func _loading_step(v: float, cap: Label, fill: Panel, rider: Control) -> void:
	cap.text = "正在热锅备战… %d%%" % int(v * 100.0)
	fill.size.x = 20.0 + 776.0 * v
	rider.position = Vector2(fill.size.x - 22.0, -48.0 + sin(v * 26.0) * 7.0)


func _pick(n: int) -> void:
	Engine.set_meta("zt_level", n)
	_show_loading(1.0, true)


func _run_full_tour() -> void:
	# 完整实机录屏：主大厅 -> 上2下3六边形模式页 -> 点击塔防主线弹出6关战役 -> 选关开战 -> 备战加载 -> 实机战斗
	Engine.set_meta("zt_auto_demo", true)
	home_spin = 1.6
	var tw := create_tween()
	tw.tween_interval(1.5)
	# 1. 点击右下模式卡进入「游戏模式」
	tw.tween_callback(func():
		_tap_ripple(Vector2(820, 635))
		_sfx("click")
	)
	tw.tween_interval(0.22)
	tw.tween_callback(func(): _show_page("modes"))
	# 2. 在上2下3模式页停留 2.2 秒充分展示五张亮色 3D 卡片与六边形徽章
	tw.tween_interval(2.2)
	# 3. 点击左上「塔防主线」大卡 -> 弹出 6 关塔防战役选关界面
	tw.tween_callback(func(): _on_mode_card_click("guard"))
	tw.tween_interval(1.8)
	# 4. 点击「开始守卫！」进入备战加载 -> 无缝切入 3D 战场
	tw.tween_callback(func():
		_tap_ripple(Vector2(990, 560), Color(1.0, 0.86, 0.24, 1.0))
		td_popup.visible = false
		_start_battle()
	)
