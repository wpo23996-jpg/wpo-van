extends Control
# opening animation, main menu and level select
const K = preload("res://scripts/kitchen3d.gd")
const Save = preload("res://scripts/save.gd")
const UI: String = "res://assets/kitchen/ui3/"
const NAMES: Array = ["后厨", "冷库", "面包房", "后院", "宴会厅"]
static var seen_splash: bool = false
var font: Font
var vw: float = 1280.0
var top: Control
var veil: ColorRect
var band: TextureRect
var page: Control
var t: float = 0.0
var stage: String = "splash"
var can_tap: bool = false
var tap_label: Label
var specks: Array = []
var cards: Array = []
var auto: bool = false


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	Engine.time_scale = 1.0
	for a in OS.get_cmdline_user_args():
		if a == "--frontdemo":
			auto = true
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray(["PingFang SC", "Noto Sans CJK SC", "Microsoft YaHei", "sans-serif"])
	sf.font_weight = 800
	font = sf
	vw = get_viewport_rect().size.x
	# the first room plays itself behind everything: rats march, towers fire, lights flicker
	K.mode = "menu"
	K.cur_level = 1
	var world: Node = load("res://kitchen3d.tscn").instantiate()
	add_child(world)
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	top = Control.new()
	top.set_anchors_preset(Control.PRESET_FULL_RECT)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(top)
	veil = ColorRect.new()
	veil.color = Color(0.06, 0.03, 0.02, 1.0)
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(veil)
	# a dark band down the left so the name and the buttons read over the busy room
	var gr := Gradient.new()
	gr.set_color(0, Color(0.07, 0.03, 0.01, 0.86))
	gr.set_color(1, Color(0.07, 0.03, 0.01, 0.0))
	var gt := GradientTexture2D.new()
	gt.gradient = gr
	gt.width = 64
	gt.height = 8
	band = TextureRect.new()
	band.texture = gt
	band.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	band.stretch_mode = TextureRect.STRETCH_SCALE
	band.position = Vector2.ZERO
	band.size = Vector2(700.0, 720.0)
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	band.modulate = Color(1, 1, 1, 0)
	top.add_child(band)
	# warm specks drifting up through the whole front end
	for i in 36:
		var sp := ColorRect.new()
		sp.color = Color(1.0, 0.85, 0.5, randf_range(0.15, 0.5))
		var sz: float = randf_range(3.0, 7.0)
		sp.size = Vector2(sz, sz)
		sp.rotation = 0.8
		sp.position = Vector2(randf() * vw, randf() * 720.0)
		sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top.add_child(sp)
		specks.append([sp, randf_range(12.0, 40.0), randf() * TAU])
	page = Control.new()
	page.set_anchors_preset(Control.PRESET_FULL_RECT)
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(page)
	if seen_splash:
		_menu()
	else:
		_splash()


func _lbl(parent: Control, txt: String, rect: Rect2, size: int, col: Color = Color(1.0, 0.95, 0.8), outline: int = 10) -> Label:
	var l := Label.new()
	l.text = txt
	l.position = rect.position
	l.size = rect.size
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.2, 0.09, 0.03))
	l.add_theme_constant_override("outline_size", outline)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _img(parent: Control, n: String, rect: Rect2) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = load(UI + n + ".png")
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.position = rect.position
	tr.size = rect.size
	tr.pivot_offset = rect.size * 0.5
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(tr)
	return tr


func _btn(parent: Control, n: String, rect: Rect2, txt: String, size: int, cb: Callable) -> TextureButton:
	var b := TextureButton.new()
	b.texture_normal = load(UI + n + ".png")
	if ResourceLoader.exists(UI + n + "_p.png"):
		b.texture_pressed = load(UI + n + "_p.png")
	b.ignore_texture_size = true
	b.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	b.position = rect.position
	b.size = rect.size
	b.pivot_offset = rect.size * 0.5
	b.pressed.connect(cb)
	parent.add_child(b)
	_lbl(b, txt, Rect2(0, -4, rect.size.x, rect.size.y), size, Color(0.3, 0.16, 0.04), 0)
	return b


func _title(x: float, y: float, size: int) -> Control:
	# the name as a tilted two-layer sign with a ribbon under it
	var box := Control.new()
	box.position = Vector2(x, y)
	box.size = Vector2(620, 260)
	box.pivot_offset = Vector2(310, 110)
	box.rotation = -0.045
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(box)
	_lbl(box, "后厨保卫战", Rect2(6, 10, 620, 120), size, Color(0.16, 0.07, 0.02), 26)
	_lbl(box, "后厨保卫战", Rect2(0, 0, 620, 120), size, Color(1.0, 0.82, 0.25), 20)
	var ry: float = size * 1.2 + 14.0
	_img(box, "ribbon", Rect2(110, ry, 400, 110))
	_lbl(box, "KITCHEN DEFENSE", Rect2(110, ry + 12, 400, 60), 25, Color(1.0, 0.93, 0.75), 6)
	return box


func _clear() -> void:
	cards = []
	for c in page.get_children():
		c.queue_free()


# ---------- opening: the kitchen fades up, the badge drops in, the name rises, then it waits for a tap
func _splash() -> void:
	stage = "splash"
	t = 0.0
	var tw := create_tween()
	tw.tween_interval(0.3)
	tw.tween_property(veil, "color:a", 0.5, 1.6)
	var box: Control = _title(vw * 0.5 - 310, 150, 104)
	box.scale = Vector2(2.2, 2.2)
	box.modulate = Color(1, 1, 1, 0)
	var tb := create_tween()
	tb.tween_interval(1.0)
	tb.tween_property(box, "modulate", Color(1, 1, 1, 1), 0.15)
	tb.parallel().tween_property(box, "scale", Vector2(1, 1), 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tb.tween_property(box, "rotation", -0.08, 0.08)
	tb.tween_property(box, "rotation", -0.045, 0.12)
	tap_label = _lbl(page, "点击屏幕开始", Rect2(vw * 0.5 - 300, 560, 600, 60), 32)
	tap_label.modulate = Color(1, 1, 1, 0)


func _process(dt: float) -> void:
	t += dt
	for sp in specks:
		var n: ColorRect = sp[0]
		n.position.y -= sp[1] * dt
		n.position.x += sin(t * 0.9 + sp[2]) * 10.0 * dt
		if n.position.y < -10.0:
			n.position = Vector2(randf() * vw, 730.0)
	if stage == "menu":
		# the cards breathe a little so the page never sits still
		for c in cards:
			if is_instance_valid(c[0]):
				c[0].scale = Vector2.ONE * (1.0 + 0.012 * sin(t * 2.2 + c[1] * 0.9))
	if stage == "splash":
		if t > 2.4:
			can_tap = true
			tap_label.modulate = Color(1, 1, 1, 0.55 + 0.45 * sin(t * 4.0))
		if auto and t > 4.0:
			_leave_splash()
	elif auto:
		if stage == "menu" and t > 3.0:
			_levels()
		elif stage == "levels" and t > 3.5:
			auto = false


func _unhandled_input(ev: InputEvent) -> void:
	if stage == "splash" and can_tap and ev is InputEventMouseButton and ev.pressed:
		_leave_splash()


func _leave_splash() -> void:
	seen_splash = true
	_menu()


# ---------- main menu
func _menu() -> void:
	_clear()
	stage = "menu"
	t = 0.0
	var tv := create_tween().set_parallel(true)
	tv.tween_property(veil, "color:a", 0.0, 0.5)
	tv.tween_property(band, "modulate:a", 0.0, 0.5)
	_title(vw * 0.5 - 310, 30, 84)
	# one wooden card per way to play; a painted picture replaces the icon when assets/kitchen/ui3/mode_<key>.png exists
	var rows: Array = [
		["story", "ic_star", "闯  关", "一关一个房间\n守住奶酪", _levels],
		["versus", "ic_trophy", "对  决", "边守家边派鼠\n先偷光对面", _go.bind("versus", 1)],
		["raid", "ic_cheese", "当老鼠", "你指挥鼠群\n偷电脑的厨房", _go.bind("raid", 3)],
		["solo", "skill", "只靠主厨", "不能造塔\n一个人满场打", _go.bind("solo", 2)],
		["endless", "ic_skull", "无  尽", "最远第 %d 波" % int(Save.take("endless")), _go.bind("endless", 1)],
	]
	var w: float = 196.0
	var x0: float = vw * 0.5 - (rows.size() * w + (rows.size() - 1) * 26.0) * 0.5
	for i in rows.size():
		var card := Control.new()
		card.position = Vector2(x0 + i * (w + 26.0), 330.0)
		card.size = Vector2(w, 330.0)
		card.pivot_offset = Vector2(w * 0.5, 330.0)
		card.rotation = -0.025 + 0.025 * (i % 2) * 2.0
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		page.add_child(card)
		var b := TextureButton.new()
		b.texture_normal = load(UI + "panel.png")
		b.ignore_texture_size = true
		b.stretch_mode = TextureButton.STRETCH_SCALE
		b.size = card.size
		b.pressed.connect(rows[i][4])
		card.add_child(b)
		var pic: String = "mode_" + rows[i][0]
		if ResourceLoader.exists(UI + pic + ".png"):
			_img(card, pic, Rect2(30, 44, w - 60, 104))
		else:
			_img(card, rows[i][1], Rect2(w * 0.5 - 44, 50, 88, 88))
		_lbl(card, rows[i][2], Rect2(0, 142, w, 44), 26 if rows[i][2].length() > 3 else 30, Color(0.25, 0.12, 0.04), 0)
		_lbl(card, rows[i][3], Rect2(34, 184, w - 68, 52), 14, Color(0.4, 0.24, 0.1), 0)
		card.position.y = 760.0
		var tw := create_tween()
		tw.tween_interval(0.08 * i)
		tw.tween_property(card, "position:y", 330.0, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		cards.append([card, i])
	_lbl(page, "测试版", Rect2(vw - 150, 676, 140, 36), 18, Color(1, 1, 1, 0.7), 6)


# ---------- level select: one ticket per room
func _levels() -> void:
	_clear()
	stage = "levels"
	t = 0.0
	var tv := create_tween().set_parallel(true)
	tv.tween_property(veil, "color:a", 0.55, 0.3)
	tv.tween_property(band, "modulate:a", 0.0, 0.3)
	_lbl(page, "选一个房间", Rect2(vw * 0.5 - 400, 40, 800, 80), 50, Color(1.0, 0.86, 0.35), 14)
	var unlocked: int = int(Save.take("unlocked"))
	var stars: Array = Save.take("stars")
	var n: int = NAMES.size()
	var w: float = 214.0
	var x0: float = vw * 0.5 - (n * w + (n - 1) * 16.0) * 0.5
	for i in n:
		var x: float = x0 + i * (w + 16.0)
		var open: bool = i + 1 <= unlocked
		var card := Control.new()
		card.position = Vector2(x, 190.0)
		card.size = Vector2(w, 330.0)
		card.pivot_offset = card.size * 0.5
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		page.add_child(card)
		var b := TextureButton.new()
		b.texture_normal = load(UI + "panel.png")
		b.ignore_texture_size = true
		b.stretch_mode = TextureButton.STRETCH_SCALE
		b.size = card.size
		b.disabled = not open
		b.pressed.connect(_go.bind("story", i + 1))
		card.add_child(b)
		_lbl(card, "第 %d 关" % (i + 1), Rect2(0, 44, w, 40), 26, Color(0.35, 0.2, 0.08), 0)
		_lbl(card, NAMES[i], Rect2(0, 92, w, 60), 40, Color(0.25, 0.12, 0.04), 0)
		if open:
			for sidx in 3:
				_img(card, "ic_star" if sidx < int(stars[i]) else "ic_star_off", Rect2(w * 0.5 - 81 + sidx * 54, 190, 54, 54))
		else:
			_img(card, "ic_lock", Rect2(w * 0.5 - 45, 170, 90, 90))
			card.modulate = Color(0.7, 0.7, 0.7)
		card.scale = Vector2(0.7, 0.7)
		card.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_interval(0.07 * i)
		tw.tween_property(card, "scale", Vector2(1, 1), 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(card, "modulate:a", 1.0, 0.2)
	_btn(page, "btn_yellow", Rect2(vw * 0.5 - 110, 580, 220, 80), "返  回", 30, _menu)


func _go(mode: String, level: int) -> void:
	K.mode = mode
	K.cur_level = level
	get_tree().change_scene_to_file("res://kitchen3d.tscn")
