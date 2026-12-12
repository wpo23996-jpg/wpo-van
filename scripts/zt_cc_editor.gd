extends Control
const JellyPress = preload("res://scripts/zt_jelly_press.gd")
const JellySkin = preload("res://scripts/zt_jelly_skin.gd")   # 有果冻美术图就用图（和大厅同一套），没有照旧代码画
# 捏角色界面（试做）：左边是 3D 角色（可拖动旋转、可试动作），右边按类别挑零件和颜色。
# 保存后写 user://zt_cc_hero.json，并把大厅存档的出战主角设成它（id = cc_player），回到大厅就是这个角色。
# 零件和规则都在 scripts/zt_cc.gd；缩略图是用真实模型渲染的 assets/zt/cc/thumbs/<类别>_<id>.png（tools/cc/cc_thumbs.gd 生成）。

const INK := Color(0.05, 0.05, 0.09)
const YELLOW := Color(1.0, 0.78, 0.16)
const CREAM := Color(0.97, 0.93, 0.82)
const SLATE := Color(0.24, 0.27, 0.37)
const PANEL := Color(0.12, 0.17, 0.32)
const THUMBS: String = "res://assets/zt/cc/thumbs/"
const MENU_SAVE: String = "user://zt_save.cfg"
# 果冻主题：头全换成甜品头；头饰页只放甜品头饰，照人头做的眼镜面罩戴不上，先收起（零件还在）
const TABS: Array = [["preset", "推荐"], ["head", "甜品头"], ["hat", "头饰"], ["body", "上衣"], ["legs", "裤子鞋"],
	["back", "背饰"], ["weapon", "武器"], ["offhand", "盾"], ["color", "颜色"]]
const MOTIONS: Array = [["lobby_idle", "待机"], ["walk", "走"], ["run", "跑"], ["attack", "攻击"], ["cheer", "欢呼"], ["hit", "受击"]]

var font: Font
var cfg: Dictionary = {}
var tab: String = "preset"
var frame: Control
var tab_btns: Dictionary = {}
var grid_box: ScrollContainer
var grid: GridContainer
var stage_vp: SubViewport
var stage_box: SubViewportContainer
var world: Node3D
var pivot: Node3D
var model: Node3D
var anim: AnimationPlayer
var motion: String = "lobby_idle"
var yaw: float = -0.6
var yaw_v: float = 0.0
var dragging: bool = false
var info: Label
var toast: Label
var sfx: Dictionary = {}
var shop: Control          # 精选套装弹窗
var inv_status: Label
var inv_edit: LineEdit


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_font()
	cfg = ZtCC.load_cfg()
	# 背景：和大厅同一个滚动厨房暗纹的蓝色底
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = load("res://scripts/zt_menu.gd").BG_CODE
	mat.shader = sh
	if ResourceLoader.exists("res://assets/zt/ui/lobby_c/pattern_kitchen.png"):
		mat.set_shader_parameter("pat", load("res://assets/zt/ui/lobby_c/pattern_kitchen.png"))
	bg.material = mat
	add_child(bg)
	frame = Control.new()
	frame.set_anchors_preset(Control.PRESET_CENTER)
	frame.size = Vector2(1280, 720)
	frame.position = -frame.size * 0.5
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(frame)
	_sfx_setup()
	_build_stage()
	_build_top()
	_build_tabs()
	_build_grid()
	_build_toast()
	_rebuild_model()
	_show_tab("preset")
	_enter()
	# 邀请奖励：排位中心说好友打完第一局了（或我是被邀请的那个）就解锁
	var rk: Node = _rank_node()
	if rk != null:
		rk.me_changed.connect(_check_invite)
	_check_invite()
	for a in OS.get_cmdline_user_args():
		if a == "--cc-shop":   # 测试：直接打开精选套装弹窗
			_open_shop.call_deferred("")


func _font() -> void:
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray(["PingFang SC", "Noto Sans CJK SC", "Microsoft YaHei", "sans-serif"])
	sf.font_weight = 900
	font = sf
	var f_en: String = "res://assets/fonts/LilitaOne-Regular.ttf"
	var f_cn: String = "res://assets/fonts/ZCOOLKuaiLe-Regular.ttf"
	if ResourceLoader.exists(f_en) and ResourceLoader.exists(f_cn):
		var mix := FontVariation.new()
		mix.base_font = load(f_en)
		mix.fallbacks = [load(f_cn), sf]
		font = mix
	font = ZtLang.font()   # 按当前语言换字体链（scripts/zt_lang.gd）


func _sfx_setup() -> void:
	var dir := DirAccess.open("res://assets/zt/sfx/ui/")
	var have: Array = []
	if dir != null:
		for f in dir.get_files():
			if f.ends_with(".ogg") or f.ends_with(".wav"):
				have.append(f)
	for want in [["click", ["click", "tap", "select"]], ["pick", ["card", "switch", "pop"]], ["save", ["jingle_found", "found", "confirm"]]]:
		for f in have:
			var hit := false
			for key in want[1]:
				if String(f).contains(String(key)):
					hit = true
			if hit:
				var p := AudioStreamPlayer.new()
				p.stream = load("res://assets/zt/sfx/ui/" + String(f))
				p.volume_db = -6.0
				add_child(p)
				sfx[want[0]] = p
				break


func _sfx(n: String) -> void:
	if sfx.has(n):
		(sfx[n] as AudioStreamPlayer).play()


# ---------- 样式（和大厅同一套：粗黑描边、底边加厚、按下回弹）

func _box(col: Color, radius: int, border: Color = INK, bw: int = 5, depth: int = 0, skew: float = 0.0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(radius)
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.border_width_bottom = bw + depth
	sb.skew = Vector2(skew, 0.0)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2 + depth
	sb.anti_aliasing_size = 1.5
	return sb


func _label(text: String, size: int, col: Color, outline: int = 8) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", INK)
	l.add_theme_constant_override("outline_size", outline)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _btn(text: String, size: Vector2, col: Color, font_size: int, skew: float = 0.0, depth: int = 7) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = size
	b.size = size
	b.add_theme_font_override("font", font)
	b.add_theme_font_size_override("font_size", font_size)
	for st in ["normal", "hover", "pressed", "disabled", "focus"]:
		var jb: StyleBox = JellySkin.button(col, size, "normal" if st == "focus" else st)
		if jb != null:
			b.add_theme_stylebox_override(st, jb)
			continue
		var c: Color = col.darkened(0.12) if st == "pressed" else (col.darkened(0.5) if st == "disabled" else col)
		b.add_theme_stylebox_override(st, _box(c, 14, INK, 5, 3 if st == "pressed" else depth, skew))
	var bright: bool = col.v > 0.6 and col.s < 0.45
	for st in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color", "font_focus_color"]:
		b.add_theme_color_override(st, INK if bright else Color(1, 1, 1))
	b.add_theme_color_override("font_outline_color", INK)
	b.add_theme_constant_override("outline_size", 0 if bright else 8)
	b.focus_mode = Control.FOCUS_NONE
	_juicy(b)
	return b


func _juicy(b: Control) -> void:
	if b is BaseButton:
		(b as BaseButton).button_down.connect(func(): JellyPress.press(b))
		(b as BaseButton).button_up.connect(func(): JellyPress.release(b))


# ---------- 左边：3D 角色

func _build_stage() -> void:
	var plate := Panel.new()
	var jp: StyleBox = JellySkin.panel("dark")
	plate.add_theme_stylebox_override("panel", jp if jp != null else _box(Color(0.1, 0.14, 0.27, 0.55), 26, INK, 5, 6, -0.04))
	plate.position = Vector2(26, 92)
	plate.size = Vector2(500, 600)
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(plate)
	stage_box = SubViewportContainer.new()
	stage_box.stretch = true
	stage_box.position = Vector2(26, 80)
	stage_box.size = Vector2(500, 540)
	frame.add_child(stage_box)
	stage_vp = SubViewport.new()
	stage_vp.transparent_bg = true
	stage_vp.msaa_3d = Viewport.MSAA_2X if OS.get_cmdline_user_args().has("--lowmsaa") else Viewport.MSAA_4X
	stage_vp.own_world_3d = true
	stage_box.add_child(stage_vp)
	world = Node3D.new()
	stage_vp.add_child(world)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.58, 0.66, 0.94)
	e.ambient_light_energy = 0.40
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	e.tonemap_exposure = 0.94
	env.environment = e
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.transform = Transform3D(Basis.looking_at(Vector3(0.52, -0.80, -0.24).normalized(), Vector3.UP), Vector3.ZERO)
	sun.light_color = Color(1.0, 0.93, 0.82)
	sun.light_energy = 1.02
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.5
	world.add_child(sun)
	# 脚下一块接影子的透明地面
	var fl := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(6, 6)
	fl.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.albedo_color = Color(0, 0, 0, 0)
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fl.material_override = fm
	fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(fl)
	var spot := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.95
	cm.bottom_radius = 0.95
	cm.height = 0.01
	spot.mesh = cm
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.albedo_color = Color(0.02, 0.05, 0.16, 0.35)
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	spot.material_override = sm
	spot.position.y = 0.005
	world.add_child(spot)
	pivot = Node3D.new()
	world.add_child(pivot)
	var cam := Camera3D.new()
	cam.fov = 30
	world.add_child(cam)
	cam.look_at_from_position(Vector3(0, 1.55, 5.6), Vector3(0, 0.98, 0), Vector3.UP)
	stage_box.gui_input.connect(_stage_input)
	var hint := _label("拖动旋转", 16, Color(0.8, 0.88, 1.0), 5)
	hint.position = Vector2(40, 100)
	frame.add_child(hint)
	info = _label("", 20, Color(1, 1, 1), 7)
	info.position = Vector2(40, 600)
	info.size = Vector2(470, 30)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	frame.add_child(info)
	# 试动作
	var x: float = 44.0
	for m in MOTIONS:
		var b := _btn(String(m[1]), Vector2(70, 46), SLATE, 18, -0.08, 5)
		b.position = Vector2(x, 632)
		b.pressed.connect(_play_motion.bind(String(m[0])))
		frame.add_child(b)
		x += 77.0


func _stage_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton:
		dragging = (ev as InputEventMouseButton).pressed
	elif ev is InputEventScreenTouch:
		dragging = (ev as InputEventScreenTouch).pressed
	elif ev is InputEventMouseMotion and dragging:
		yaw_v = (ev as InputEventMouseMotion).relative.x * 0.012
		yaw += yaw_v
	elif ev is InputEventScreenDrag:
		yaw_v = (ev as InputEventScreenDrag).relative.x * 0.012
		yaw += yaw_v


func _process(dt: float) -> void:
	if not dragging:
		yaw += yaw_v
		yaw_v = lerpf(yaw_v, 0.0, minf(1.0, dt * 4.0))
	if pivot != null:
		pivot.rotation.y = yaw
	if anim != null and not anim.is_playing() and motion != "lobby_idle":
		# 攻击、受击这类一次性动作放完回到待机
		motion = "lobby_idle"
		if anim.has_animation(motion):
			anim.play(motion, 0.2)


func _play_motion(m: String) -> void:
	motion = m
	if anim == null or not anim.has_animation(m):
		return
	var a: Animation = anim.get_animation(m)
	a.loop_mode = Animation.LOOP_LINEAR if m in ["lobby_idle", "walk", "run", "cheer"] else Animation.LOOP_NONE
	anim.play(m, 0.15)
	if m == "attack" or m == "hit":
		anim.seek(0.0, true)


func _rebuild_model() -> void:
	if model != null:
		model.queue_free()
	model = ZtCC.spawn_cfg(cfg)
	if model == null:
		return
	pivot.add_child(model)
	var top: float = 0.0
	for mn in model.find_children("*", "MeshInstance3D", true, false):
		if mn.get_parent() is BoneAttachment3D:
			continue
		top = maxf(top, (mn as MeshInstance3D).get_aabb().end.y)
	model.scale = Vector3.ONE * 1.85 / maxf(0.1, top)
	anim = model.find_child("AnimationPlayer", true, false)
	_play_motion(motion if motion in ["lobby_idle", "walk", "run", "cheer"] else "lobby_idle")
	var w: Array = ZtCC.weapon_row(cfg)
	info.text = "武器：%s · %s" % [String(w[1]), {"ranged": "远程", "throw": "投掷"}.get(String(w[4]), "近战")]
	# 换上的那一下弹一弹
	model.scale *= 0.92
	model.create_tween().tween_property(model, "scale", model.scale / 0.92, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# ---------- 顶栏

func _build_top() -> void:
	var back := _btn("", Vector2(96, 62), SLATE, 20, -0.12, 6)
	back.position = Vector2(-8, -6)
	if ResourceLoader.exists("res://assets/zt/ui/art/icon_back.png"):
		var ic := TextureRect.new()
		ic.texture = load("res://assets/zt/ui/art/icon_back.png")
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.position = Vector2(34, 12)
		ic.size = Vector2(34, 36)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		back.add_child(ic)
	back.pressed.connect(_leave.bind(false))
	frame.add_child(back)
	var title := _label("捏角色", 40, Color(1, 1, 1), 10)
	title.position = Vector2(104, 6)
	title.set_meta("zl_maxw", 124.0)   # 外语长了缩字，别压到右边的“试做”牌
	title.set_meta("zl_minf", 0.45)
	frame.add_child(title)
	var tag := _label("试做", 16, INK, 0)
	var tp := Panel.new()
	tp.add_theme_stylebox_override("panel", _box(YELLOW, 8, INK, 3, 2, -0.1))
	tp.position = Vector2(232, 20)
	tp.size = Vector2(56, 30)
	tp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.size = Vector2(56, 28)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tp.add_child(tag)
	frame.add_child(tp)
	var bund := _btn("精选套装", Vector2(170, 62), Color(0.95, 0.36, 0.42), 24, -0.08)
	bund.position = Vector2(696, 8)
	bund.pressed.connect(_open_shop.bind(""))
	frame.add_child(bund)
	var rnd := _btn("随机", Vector2(130, 62), Color(0.64, 0.38, 0.96), 26, -0.08)
	rnd.position = Vector2(880, 8)
	rnd.pressed.connect(_random)
	frame.add_child(rnd)
	var save := _btn("保存出战", Vector2(220, 66), YELLOW, 30, -0.08, 8)
	save.position = Vector2(1036, 6)
	save.pressed.connect(_leave.bind(true))
	frame.add_child(save)


# ---------- 右边：类别标签 + 零件格子

func _build_tabs() -> void:
	var x: float = 548.0
	var y: float = 86.0
	for i in TABS.size():
		var t: Array = TABS[i]
		if i == 5:
			x = 548.0
			y += 54.0
		var w: float = 136.0 if String(t[1]).length() > 3 else 112.0
		var b := _btn(String(t[1]), Vector2(w, 46), SLATE, 20, -0.12, 5)
		b.position = Vector2(x, y)
		b.set_meta("zl_maxw", w - 12.0)   # 外语长了缩字，按钮不撑宽压到隔壁
		b.set_meta("zl_w0", w)
		b.set_meta("zl_minf", 0.45)
		b.pressed.connect(_show_tab.bind(String(t[0])))
		frame.add_child(b)
		tab_btns[t[0]] = b
		x += w + 8.0


func _paint_tabs() -> void:
	for k in tab_btns:
		var b: Button = tab_btns[k]
		var on: bool = k == tab
		var col: Color = YELLOW if on else SLATE
		for st in ["normal", "hover", "pressed", "disabled", "focus"]:
			var jt: StyleBox = JellySkin.button(col, b.size, "normal" if st == "focus" else st)
			b.add_theme_stylebox_override(st, jt if jt != null else _box(col.darkened(0.12) if st == "pressed" else col, 14, INK, 5, 3 if st == "pressed" else 5, -0.12))
		for st in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(st, INK if on else Color(1, 1, 1))
		b.add_theme_constant_override("outline_size", 0 if on else 8)


func _build_grid() -> void:
	var plate := Panel.new()
	var jg: StyleBox = JellySkin.panel("dark")
	plate.add_theme_stylebox_override("panel", jg if jg != null else _box(Color(0.08, 0.11, 0.22, 0.88), 22, INK, 5, 6))
	plate.position = Vector2(548, 200)
	plate.size = Vector2(712, 500)
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(plate)
	grid_box = ScrollContainer.new()
	grid_box.position = Vector2(562, 212)
	grid_box.size = Vector2(686, 476)
	grid_box.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	frame.add_child(grid_box)
	# 手指按在零件格子（按钮）上也能拖着滚（scripts/zt_drag_scroll.gd，拖动时不会误选零件）
	preload("res://scripts/zt_drag_scroll.gd").attach(grid_box)
	grid = GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	grid_box.add_child(grid)


func _show_tab(t: String, anim_in: bool = true) -> void:
	var keep_scroll: int = grid_box.scroll_vertical if t == tab else 0
	tab = t
	_paint_tabs()
	for c in grid.get_children():
		grid.remove_child(c)
		c.queue_free()
	grid_box.scroll_vertical = 0
	if not anim_in:
		# 选了一个零件只刷新高亮，不重播入场动画，也不跳回顶部
		_keep_scroll.call_deferred(keep_scroll)
	if t == "color":
		grid.columns = 1
		_fill_colors()
	elif t == "preset":
		grid.columns = 4
		for i in ZtCC.PRESETS.size():
			var p: Array = ZtCC.PRESETS[i]
			grid.add_child(_card("preset", str(i), String(p[0]), Vector2(160, 196), false, false, ZtCC.cfg_lock(p[1])))
	else:
		grid.columns = 5
		for o in ZtCC.options(t):
			var id: String = String(o[0])
			var cur: String = String(cfg.get(t, ""))
			var blocked: bool = false
			if t == "hat" and id != "none" and not ZtCC.hat_ok(String(cfg.get("head", "")), id):
				blocked = true
			if t == "offhand" and id != "none" and not ZtCC.offhand_ok(cfg):
				blocked = true
			grid.add_child(_card(t, id, String(o[1]), Vector2(126, 150), id == cur, blocked, ZtCC.lock_of(id)))
	if not anim_in:
		return
	# 格子依次弹进来
	var k: int = 0
	for c in grid.get_children():
		var cc: Control = c
		cc.modulate.a = 0.0
		var tw := cc.create_tween()
		tw.tween_interval(0.012 * k)
		tw.tween_property(cc, "modulate:a", 1.0, 0.12)
		k += 1


func _keep_scroll(v: int) -> void:
	grid_box.scroll_vertical = v


func _card(cat: String, id: String, text: String, size: Vector2, on: bool, blocked: bool = false, lock: String = "") -> Control:
	var b := Button.new()
	b.custom_minimum_size = size
	b.focus_mode = Control.FOCUS_NONE
	var col: Color = Color(0.3, 0.36, 0.52) if not on else Color(0.98, 0.84, 0.36)
	if blocked:
		col = Color(0.2, 0.22, 0.3)
	for st in ["normal", "hover", "pressed", "disabled", "focus"]:
		var jt: StyleBox = JellySkin.tile()   # 深紫果冻块（大厅两侧小块同一张图）；选中的染金色，锁着的压暗
		if jt != null:
			var tsb: StyleBoxTexture = jt
			tsb.modulate_color = Color(1.9, 1.5, 0.55) if on else (Color(0.6, 0.6, 0.68) if blocked else Color(1, 1, 1))
			if st == "pressed":
				tsb.modulate_color = tsb.modulate_color * Color(0.86, 0.86, 0.9)
			b.add_theme_stylebox_override(st, tsb)
			continue
		b.add_theme_stylebox_override(st, _box(col.darkened(0.1) if st == "pressed" else col, 14, YELLOW if on else INK, 5 if on else 4, 5))
	var pic_file: String = THUMBS + ("preset_" if cat == "preset" else cat + "_") + id + ".png"
	if id == "none":
		var nl := _label("✕", 54, Color(1, 1, 1, 0.55), 0)
		nl.position = Vector2(0, 8)
		nl.size = Vector2(size.x, size.y - 40)
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		b.add_child(nl)
	elif ResourceLoader.exists(pic_file):
		var tr := TextureRect.new()
		tr.texture = load(pic_file)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.position = Vector2(6, 4)
		tr.size = Vector2(size.x - 12, size.y - 42)
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if blocked:
			tr.modulate = Color(1, 1, 1, 0.35)
		b.add_child(tr)
	var l := _label(text, 17 if text.length() <= 5 else 15, INK if on else Color(1, 1, 1), 0 if on else 6)
	l.position = Vector2(2, size.y - 38)
	l.size = Vector2(size.x - 4, 30)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.clip_text = true
	b.add_child(l)
	if blocked:
		var bl := _label("这个头戴不了" if cat == "hat" else "双手武器", 14, Color(1, 0.8, 0.5), 5)
		bl.position = Vector2(0, size.y * 0.32)
		bl.size = Vector2(size.x, 24)
		bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.add_child(bl)
	if lock != "":
		# 精选套装里的零件：图变暗，顶上挂一块“分享送 / 邀请送”的牌子
		for c in b.get_children():
			if c is TextureRect:
				(c as TextureRect).modulate = Color(0.55, 0.55, 0.65, 0.9)
		var tag := _label("分享送" if lock == "share" else "邀请送", 15, INK, 0)
		var tp := Panel.new()
		tp.add_theme_stylebox_override("panel", _box(YELLOW if lock == "share" else Color(0.45, 0.9, 1.0), 8, INK, 3, 2, -0.1))
		tp.position = Vector2(size.x - 72, -4)
		tp.size = Vector2(70, 26)
		tp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tag.size = Vector2(70, 24)
		tag.set_meta("zl_maxw", 64.0)
		tag.set_meta("zl_w0", 70.0)
		tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		tp.add_child(tag)
		b.add_child(tp)
		b.pressed.connect(_open_shop.bind(lock))
		_juicy(b)
		return b
	b.pressed.connect(_pick.bind(cat, id, blocked))
	_juicy(b)
	return b


func _pick(cat: String, id: String, blocked: bool) -> void:
	if blocked:
		_say("这个搭配戴不上，换一个试试")
		return
	_sfx("pick")
	if cat == "preset":
		cfg = (ZtCC.PRESETS[int(id)][1] as Dictionary).duplicate()
	else:
		cfg[cat] = id
		if cat == "head" and not ZtCC.hat_ok(id, String(cfg.get("hat", "none"))):
			cfg["hat"] = "none"
		if cat == "weapon" and not ZtCC.offhand_ok(cfg):
			cfg["offhand"] = "none"
	_rebuild_model()
	if cat == "weapon":
		_play_motion("attack")
	_show_tab(tab, false)


func _fill_colors() -> void:
	# 果冻主题：头是甜品，没有头发；手不用人类肤色（1–5 号是人类肤色，不给选，0 = 跟头一个颜色）
	for row in [["outfit", "衣服主色", ZtCC.OUTFIT_COLORS], ["skin", "手的颜色", ZtCC.SKIN_COLORS]]:
		var box := Control.new()
		box.custom_minimum_size = Vector2(680, 148)
		grid.add_child(box)
		var l := _label(String(row[1]), 24, Color(1, 1, 1), 8)
		l.position = Vector2(4, 0)
		box.add_child(l)
		var cols: Array = row[2]
		var slot: int = -1
		for i in cols.size():
			if String(row[0]) == "skin" and i >= 1 and i <= 5:
				continue
			slot += 1
			var on: bool = int(cfg.get(row[0], 0)) == i
			var b := Button.new()
			b.focus_mode = Control.FOCUS_NONE
			b.size = Vector2(62, 62)
			b.position = Vector2(4 + (slot % 10) * 68, 40 + (slot / 10) * 52)
			if slot >= 10:
				box.custom_minimum_size.y = 200
			var c: Color = cols[i] if cols[i] != null else Color(0.5, 0.55, 0.65)
			for st in ["normal", "hover", "pressed", "focus"]:
				b.add_theme_stylebox_override(st, _box(c, 31, YELLOW if on else INK, 6 if on else 4, 0))
			if cols[i] == null:
				var t := _label("跟头" if String(row[0]) == "skin" else "原色", 15, Color(1, 1, 1), 5)
				t.size = Vector2(62, 62)
				t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
				b.add_child(t)
			b.pressed.connect(_pick_color.bind(String(row[0]), i))
			_juicy(b)
			box.add_child(b)


func _pick_color(key: String, i: int) -> void:
	_sfx("pick")
	cfg[key] = i
	_rebuild_model()
	_show_tab("color", false)


func _random() -> void:
	_sfx("pick")
	var c: Dictionary = {}
	for cat in ["head", "body", "legs", "back", "weapon"]:
		var o: Array = _free_options(cat)
		c[cat] = String(o[randi() % o.size()][0])
	# 帽子、眼镜、盾一半概率不戴，看起来不会太花
	c["face"] = "none"
	for cat in ["hat", "offhand"]:
		var o: Array = _free_options(cat)
		c[cat] = String(o[randi() % o.size()][0]) if randf() < 0.5 else "none"
	if not ZtCC.hat_ok(String(c["head"]), String(c["hat"])):
		c["hat"] = "none"
	c["outfit"] = randi() % ZtCC.OUTFIT_COLORS.size() if randf() < 0.6 else 0
	c["hair"] = randi() % ZtCC.HAIR_COLORS.size() if randf() < 0.4 else 0
	c["skin"] = 0
	cfg = c
	if not ZtCC.offhand_ok(cfg):
		cfg["offhand"] = "none"
	_rebuild_model()
	_play_motion("cheer")
	_show_tab(tab, false)


# ---------- 进出

func _build_toast() -> void:
	toast = _label("", 24, Color(1, 1, 1), 8)
	var sb := _box(Color(0.1, 0.12, 0.2, 0.94), 24, INK, 4, 5)
	sb.content_margin_left = 30
	sb.content_margin_right = 30
	toast.add_theme_stylebox_override("normal", sb)
	toast.position = Vector2(320, 560)
	toast.size = Vector2(640, 56)
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	toast.visible = false
	toast.z_index = 50
	frame.add_child(toast)


func _say(t: String) -> void:
	toast.text = t
	toast.visible = true
	toast.pivot_offset = toast.size * 0.5
	toast.scale = Vector2(0.7, 0.7)
	var tw := toast.create_tween()
	tw.tween_property(toast, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(1.4)
	tw.tween_callback(func(): toast.visible = false)


func _enter() -> void:
	# 进场：左边角色从下面弹上来，右边面板从右边滑进来（0.22 秒，不硬切）
	stage_box.position.y += 60
	stage_box.modulate.a = 0.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(stage_box, "position:y", stage_box.position.y - 60, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(stage_box, "modulate:a", 1.0, 0.22)
	grid_box.position.x += 80
	grid_box.modulate.a = 0.0
	tw.tween_property(grid_box, "position:x", grid_box.position.x - 80, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(grid_box, "modulate:a", 1.0, 0.22)


func _free_options(cat: String) -> Array:
	return ZtCC.options(cat).filter(func(o): return ZtCC.lock_of(String(o[0])) == "")


func _leave(save: bool) -> void:
	if save and ZtCC.cfg_lock(cfg) != "":
		_open_shop(ZtCC.cfg_lock(cfg))
		return
	if save:
		_sfx("save")
		ZtCC.save_def(cfg, "我的角色")
		# 大厅存档：把出战主角设成捏的角色
		var c := ConfigFile.new()
		c.load(MENU_SAVE)
		c.set_value("chef", "hero_id", "cc_player")
		var oh: Array = c.get_value("chef", "owned_heroes", ["hero_mech_chef", "hero_chili", "hero_honey"])
		if not oh.has("cc_player"):
			oh.append("cc_player")
		c.set_value("chef", "owned_heroes", oh)
		c.save(MENU_SAVE)
		Engine.set_meta("zt_hero_id", "cc_player")
		Engine.set_meta("zt_hero_json", ZtCC.SAVE_PATH)
	var fade: Node = get_node_or_null("/root/ZtFade")
	if fade != null and fade.has_method("go"):
		fade.go("res://zt_menu.tscn")
	else:
		get_tree().change_scene_to_file("res://zt_menu.tscn")


# ---------- 精选套装：分享送一套，邀请好友再送一套

func _rank_node() -> Node:
	var n: Node = get_node_or_null("/root/ZtRank")
	if n == null and ResourceLoader.exists("res://scripts/pvp/pvp_rank_client.gd"):
		n = load("res://scripts/pvp/pvp_rank_client.gd").find(get_tree())
	return n


func _my_tag() -> String:
	var rk: Node = _rank_node()
	if rk == null:
		return ""
	return String((rk.get("me") as Dictionary).get("tag", ""))


func _check_invite() -> void:
	var rk: Node = _rank_node()
	if rk == null:
		return
	var me: Dictionary = rk.get("me")
	if bool(me.get("inv_ok", false)) or int(me.get("inv_n", 0)) > 0:
		if ZtCC.unlock("invite"):
			_got("invite")


func _got(bundle: String, extra: String = "") -> void:
	_sfx("save")
	_say("解锁了「%s」！%s" % [String(ZtCC.BUNDLES[bundle]["name"]), extra])
	_show_tab(tab, false)
	if shop != null:
		_close_shop()


func _open_shop(focus: String) -> void:
	if shop != null:
		return
	_sfx("click")
	shop = Control.new()
	shop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shop.z_index = 40
	add_child(shop)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.1, 0.7)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(ev: InputEvent):
		if (ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed) or (ev is InputEventScreenTouch and (ev as InputEventScreenTouch).pressed):
			_close_shop())
	shop.add_child(dim)
	var box := Control.new()
	box.size = Vector2(1100, 600)
	box.position = (get_viewport_rect().size - box.size) * 0.5
	box.pivot_offset = box.size * 0.5
	shop.add_child(box)
	var title := _label("精选套装", 40, Color(1, 1, 1), 10)
	title.position = Vector2(0, 0)
	title.size = Vector2(1100, 54)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var x: float = 0.0
	for k in ["share", "invite"]:
		box.add_child(_bundle_card(String(k), Vector2(x, 66), k == focus))
		x += 560.0
	var close := _btn("关闭", Vector2(160, 56), SLATE, 24, -0.08, 6)
	close.position = Vector2(470, 562)
	close.pressed.connect(_close_shop)
	box.add_child(close)
	# 0.22 秒弹出（不硬切）
	box.scale = Vector2(0.86, 0.86)
	box.modulate.a = 0.0
	dim.modulate.a = 0.0
	var tw := shop.create_tween().set_parallel(true)
	tw.tween_property(box, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(box, "modulate:a", 1.0, 0.16)
	tw.tween_property(dim, "modulate:a", 1.0, 0.22)


func _close_shop() -> void:
	if shop == null:
		return
	var s: Control = shop
	shop = null
	inv_status = null
	inv_edit = null
	var tw := s.create_tween()
	tw.tween_property(s, "modulate:a", 0.0, 0.18)
	tw.tween_callback(s.queue_free)


func _bundle_card(k: String, pos: Vector2, focus: bool) -> Control:
	var bd: Dictionary = ZtCC.BUNDLES[k]
	var have: bool = ZtCC.unlocked().has(k)
	var card := Panel.new()
	card.position = pos
	card.size = Vector2(540, 484)
	var col: Color = Color(0.32, 0.14, 0.3) if k == "share" else Color(0.1, 0.26, 0.46)
	var jc: StyleBox = JellySkin.panel("dark")
	card.add_theme_stylebox_override("panel", jc if jc != null else _box(col, 24, YELLOW if focus else INK, 6 if focus else 5, 8, -0.04))
	var nm := _label(String(bd["name"]), 30, YELLOW if k == "share" else Color(0.55, 0.95, 1.0), 8)
	nm.position = Vector2(24, 14)
	card.add_child(nm)
	var how := _label("已拥有" if have else String(bd["how"]), 17, Color(0.9, 0.93, 1.0), 5)
	how.position = Vector2(24, 58)
	how.size = Vector2(492, 46)
	how.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	card.add_child(how)
	# 套装里的推荐搭配缩略图
	var px: float = 22.0
	for i in ZtCC.PRESETS.size():
		var p: Array = ZtCC.PRESETS[i]
		if not _bundle_has_preset(k, p[1]):
			continue
		var f: String = THUMBS + "preset_%d.png" % i
		var pic := TextureRect.new()
		if ResourceLoader.exists(f):
			pic.texture = load(f)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.position = Vector2(px, 104)
		pic.size = Vector2(160, 196)
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(pic)
		var pl := _label(String(p[0]), 17, Color(1, 1, 1), 6)
		pl.position = Vector2(px, 292)
		pl.size = Vector2(160, 26)
		pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		card.add_child(pl)
		px += 166.0
	if k == "share":
		var sb := _btn("已拥有" if have else "分享游戏", Vector2(300, 74), YELLOW, 32, -0.08, 8)
		sb.position = Vector2(120, 360)
		sb.disabled = have
		sb.pressed.connect(_do_share)
		card.add_child(sb)
	else:
		var tag: String = _my_tag()
		var mine := _label("我的邀请码  " + ("#" + tag if tag != "" else "（连上服务器后显示）"), 20, Color(1, 1, 1), 6)
		mine.position = Vector2(24, 330)
		card.add_child(mine)
		if tag != "":
			var cp := _btn("复制", Vector2(90, 40), SLATE, 18, -0.08, 4)
			cp.position = Vector2(420, 324)
			cp.pressed.connect(func():
				DisplayServer.clipboard_set("#" + tag)
				_say("邀请码已复制"))
			card.add_child(cp)
		inv_edit = LineEdit.new()
		inv_edit.placeholder_text = "填好友的邀请码"
		inv_edit.position = Vector2(24, 376)
		inv_edit.size = Vector2(330, 54)
		inv_edit.max_length = 12
		inv_edit.add_theme_font_override("font", font)
		inv_edit.add_theme_font_size_override("font_size", 22)
		inv_edit.add_theme_stylebox_override("normal", _box(CREAM, 12, INK, 4, 0))
		inv_edit.add_theme_stylebox_override("focus", _box(CREAM, 12, YELLOW, 4, 0))
		inv_edit.add_theme_color_override("font_color", INK)
		inv_edit.add_theme_color_override("font_placeholder_color", Color(0.4, 0.4, 0.45))
		card.add_child(inv_edit)
		var ok := _btn("确定", Vector2(150, 58), Color(0.45, 0.9, 1.0), 24, -0.08, 6)
		ok.position = Vector2(368, 374)
		ok.pressed.connect(_do_invite)
		card.add_child(ok)
		inv_status = _label("", 16, Color(1, 0.86, 0.5), 5)
		inv_status.position = Vector2(24, 438)
		inv_status.size = Vector2(492, 26)
		card.add_child(inv_status)
		var me: Dictionary = {}
		var rk: Node = _rank_node()
		if rk != null:
			me = rk.get("me")
		if bool(me.get("ref", false)) and not have:
			inv_status.text = "已填好友的码：打完第一局联机就送"
	return card


func _bundle_has_preset(k: String, pcfg: Dictionary) -> bool:
	# 用零件表判断推荐搭配属于哪套（解锁后也能显示）
	for key in ZtCC.CFG_KEYS:
		if (ZtCC.BUNDLES[k]["parts"] as Array).has(String(pcfg.get(key, ""))):
			return true
	return false


func _do_share() -> void:
	var how: String = ZtShare.share(ZtShare.text_for(_my_tag()))
	var note: String = "分享文字已复制，发给朋友吧" if how == "copied" else ""
	if ZtCC.unlock("share"):
		_got("share", "文字已复制" if note != "" else "")
	elif note != "":
		_say(note)


func _do_invite() -> void:
	if inv_edit == null:
		return
	var code: String = inv_edit.text.strip_edges()
	if code == "":
		inv_status.text = "先填好友的邀请码"
		return
	var rk: Node = _rank_node()
	if rk == null or not rk.call("available"):
		inv_status.text = "连不上服务器，等会儿再试"
		return
	inv_status.text = "正在核对……"
	rk.call("invite", code, func(r: Dictionary) -> void:
		if inv_status == null:
			return
		if bool(r.get("ok", false)):
			inv_status.text = "填好了！打完第一局联机，你们俩都送这套"
			_check_invite()
			return
		inv_status.text = {"none": "没有这个邀请码", "self": "不能填自己的码", "old": "只有新玩家（还没打过联机）能填",
			"done": "你已经填过邀请码了", "offline": "连不上服务器，等会儿再试", "timeout": "连不上服务器，等会儿再试"}.get(String(r.get("why", "")), "没填成功，等会儿再试"))
