extends Node
# 进化鼠的大厅界面（2026-12-10，设计稿 https://claude.ai/artifact/RMu9Vko8ELuwKELQCfbYtY）
# - 「鼠王情报本」小报（弹窗 evo_news）：摊开的情报本，左右两页各一只本周的进化鼠，报头写第几期
# - 鼠类图鉴（弹窗 evo_dex）：8 种进化鼠，读存档 [evo] 段的 seen_<种类>、kills_<种类>、samples
# 名字、本事、弱点都读 scripts/zt_rat_evo.gd 的 KINDS，和战斗里的新物种卡是同一份
# 立绘是游戏里真正的 3D 老鼠（c3_rat_v2.glb + 配件），不是画的；界面底图是用户出的（assets/zt/ui/evo/）
# 本周是哪几种：读 res://data/rat_evo.json（week、active）。全服每周统计（第 3 步）还没做，现在是手动定的
# zt_menu.gd 里的挂钩：_ready 里 attach、_build_home 里 lobby_tile、_open 里 fill

const EVO = preload("res://scripts/zt_rat_evo.gd")
const ART: String = "res://assets/zt/ui/evo/"
const RAT: String = "res://assets/zt/c3_rat_v2.glb"
const SAMPLE_ICON: String = "res://assets/zt/evo/evo_sample.png"
const BROWN := Color(0.32, 0.19, 0.09)
const BROWN_SOFT := Color(0.47, 0.31, 0.17)
const RED := Color(0.78, 0.16, 0.12)
const GREEN := Color(0.16, 0.48, 0.20)

var m: Control = null              # zt_menu
var news_page: Control = null
var dex_grid: Control = null
var dex_info: Control = null
var dex_pick: String = ""
var week: int = 1
var active: Array = []
var seen: Dictionary = {}
var kills: Dictionary = {}
var samples: int = 0


func attach(menu: Control) -> void:
	m = menu
	_read_week()
	_build_news()
	_build_dex()


func _read_week() -> void:
	active = []
	var f := FileAccess.open("res://data/rat_evo.json", FileAccess.READ)
	if f != null:
		var j: Variant = JSON.parse_string(f.get_as_text())
		if j is Dictionary:
			week = int((j as Dictionary).get("week", 1))
			for k in (j as Dictionary).get("active", []):
				if EVO.KINDS.has(String(k)):
					active.append(String(k))
	if active.is_empty():
		active = ["wet", "stack"]


func _read_save() -> void:
	seen.clear()
	kills.clear()
	samples = 0
	var cfg := ConfigFile.new()
	if cfg.load(String(m.SAVE)) != OK:
		return
	for k in EVO.ORDER:
		seen[k] = bool(cfg.get_value("evo", "seen_" + k, false))
		kills[k] = int(cfg.get_value("evo", "kills_" + k, 0))
	samples = int(cfg.get_value("evo", "samples", 0))


func has_news() -> bool:
	# 本周的进化鼠里还有没见过的：大厅入口亮红点
	_read_save()
	for k in active:
		if not bool(seen.get(k, false)):
			return true
	return false


# ---------- 大厅入口（_build_home 里调用）

func lobby_tile(lc: Control) -> void:
	var ty: float = 122.0
	var g: Control = m._vgroup(lc, Rect2(17, ty - 34, 118, 100))
	m._vpanel(g, Rect2(17, ty, 104, 66), Color(0.22, 0.26, 0.35), 6, Color(0.08, 0.1, 0.14), 2, 3, -0.06)
	var ic := TextureRect.new()
	ic.texture = load(ART + "news_icon.png")
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ic.position = Vector2(24, ty - 40) - g.position
	ic.size = Vector2(90, 90)
	g.add_child(ic)
	m._tile_icon(ic, Rect2(17, ty, 104, 66), g)
	m._vlab(g, "情报", 19, Rect2(17, ty + 38, 104, 26))
	m._vtap(g, m._open.bind("evo_news"))


# ---------- 3D 立绘

func rat_view(kind: String, size: Vector2, dark: bool = false, far: float = 1.0) -> SubViewportContainer:
	var box := SubViewportContainer.new()
	box.stretch = true
	box.stretch_shrink = 1
	box.size = size
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vp := SubViewport.new()
	vp.size = Vector2i(int(size.x), int(size.y))
	box.stretch_shrink = 1
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	box.add_child(vp)
	var root := Node3D.new()
	vp.add_child(root)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.58, 0.66, 0.94)
	env.ambient_light_energy = 0.85
	env.tonemap_exposure = 0.94
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	var cam := Camera3D.new()
	cam.fov = 26.0
	root.add_child(cam)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-46, 34, 0)
	sun.light_energy = 1.2
	root.add_child(sun)
	var holder := Node3D.new()
	root.add_child(holder)
	var tall: float = 1.0
	var one: Node3D = _rat(holder, kind)
	if kind == "stack":
		# 叠罗汉：背上再叠三只（和战斗里 _stack_build 一样的摆法）
		for i in 3:
			var e: Node3D = _rat(holder, "")
			e.scale = one.scale * (0.92 - 0.06 * float(i))
			e.position = Vector3(0.0, 0.62 + 0.58 * float(i), -0.08 * float(i % 2))
			e.rotation_degrees.y = [12.0, -16.0, 6.0][i]
		tall = 2.75
	holder.rotation_degrees.y = 44.0
	var mid: float = tall * 0.5 + 0.02
	var dist: float = 4.1 * far * maxf(tall, 1.5) / 1.5
	cam.look_at_from_position(Vector3(0.0, mid + 0.28 * tall, dist), Vector3(0.0, mid, 0.0))
	if dark:
		box.modulate = Color(0.0, 0.0, 0.0, 0.55)   # 没见过的：只给一个剪影
	return box


func _rat(holder: Node3D, kind: String) -> Node3D:
	var r: Node3D = (load(RAT) as PackedScene).instantiate()
	holder.add_child(r)
	var top: float = 0.0
	for n in r.find_children("*", "MeshInstance3D", true, false):
		var bx: AABB = (n as MeshInstance3D).get_aabb()
		top = maxf(top, bx.position.y + bx.size.y)
	r.scale = Vector3.ONE / maxf(top, 0.01)
	# 和战斗里一样先把老鼠的材质提亮一档（zt_arena._polish_pbr(…, 1.22, 0.0, 0.70)）
	for n in r.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n
		for si in (mi.mesh.get_surface_count() if mi.mesh != null else 0):
			var m0: Material = mi.get_active_material(si)
			if m0 is StandardMaterial3D:
				var mm: StandardMaterial3D = m0.duplicate()
				mm.metallic = 0.0
				mm.roughness = maxf(mm.roughness, 0.70)
				mm.albedo_color = Color(mm.albedo_color.r * 1.22, mm.albedo_color.g * 1.22, mm.albedo_color.b * 1.22, mm.albedo_color.a)
				mi.set_surface_override_material(si, mm)
	if kind != "" and EVO.KINDS.has(kind):
		EVO.dress(r, kind)
	var ap: AnimationPlayer = r.find_child("AnimationPlayer", true, false)
	if ap != null and ap.has_animation("idle"):
		ap.get_animation("idle").loop_mode = Animation.LOOP_LINEAR
		ap.play("idle")
		ap.seek(randf() * ap.get_animation("idle").length, true)
	return r


func _text(parent: Control, text: String, size: int, rect: Rect2, col: Color, align: int = HORIZONTAL_ALIGNMENT_LEFT, outline: int = 0) -> Label:
	var l: Label = m._label(text, size, col, outline)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART   # 先开换行再定大小，否则长句会把宽度撑开
	l.position = rect.position
	l.size = rect.size
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_constant_override("shadow_offset_y", 0)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _popup(name_: String, size: Vector2) -> Control:
	# 和 zt_menu._popup_root 一样的结构（遮罩的第一个子节点是卡片），只是卡片用整张美术图而不是深蓝面板
	var veil := ColorRect.new()
	veil.color = Color(0.03, 0.02, 0.08, 0.72)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.visible = false
	m.add_child(veil)
	var card := Control.new()
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.position = -size * 0.5 + Vector2(0, 14)
	card.size = size
	card.pivot_offset = size * 0.5
	veil.add_child(card)
	veil.z_index = 70   # 盖过右上角的联机状态牌，免得它压住关闭按钮
	m.popups[name_] = veil
	return card


# ---------- 鼠王情报本

func _build_news() -> void:
	var card: Control = _popup("evo_news", Vector2(1180, 664))
	var bg := TextureRect.new()
	bg.texture = load(ART + "news_bg.jpg")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.size = card.size
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	card.add_child(bg)
	# 里面的东西按 1280x720 的底图坐标摆，再整体缩到卡片大小
	news_page = Control.new()
	news_page.scale = Vector2.ONE * (card.size.x / 1280.0)
	card.add_child(news_page)
	var x: Button = m._btn("×", Vector2(56, 52), m.CORAL, 30, 0.0, 6)
	x.position = Vector2(card.size.x - 66, 66)
	x.pressed.connect(m._close)
	card.add_child(x)


func _fill_news() -> void:
	for c in news_page.get_children():
		news_page.remove_child(c)
		c.queue_free()
	_read_week()
	_read_save()
	# 报头
	_text(news_page, "鼠王情报本", 58, Rect2(160, 96, 480, 100), BROWN)   # 右边 650 起是期号，留出间隔（外语标题会更长）
	_text(news_page, "第 %d 期" % week, 30, Rect2(650, 100, 200, 44), RED)
	_text(news_page, "本周守卫战出没的进化鼠", 21, Rect2(650, 146, 300, 36), BROWN_SOFT)
	var dex: Button = m._btn("鼠类图鉴", Vector2(170, 58), m.YELLOW, 24, 0.0, 6)
	dex.position = Vector2(968, 116)
	dex.pressed.connect(m._open.bind("evo_dex"))
	news_page.add_child(dex)
	# 左右两页
	var boxes: Array = [Rect2(142, 252, 452, 372), Rect2(694, 252, 452, 372)]
	for i in mini(2, active.size()):
		_news_page(boxes[i], String(active[i]))
	if active.size() < 2:
		_text(news_page, "这一页的情报还没送到", 24, boxes[1], BROWN_SOFT, HORIZONTAL_ALIGNMENT_CENTER)


func _news_page(box: Rect2, kind: String) -> void:
	var d: Dictionary = EVO.KINDS[kind]
	var g := Control.new()
	g.position = box.position
	g.size = box.size
	g.pivot_offset = box.size * 0.5
	news_page.add_child(g)
	var view := rat_view(kind, Vector2(214, 250), false, 1.4)
	view.position = Vector2(-6, 30)
	g.add_child(view)
	var is_new: bool = not bool(seen.get(kind, false))
	_text(g, String(d["name"]), 36, Rect2(204, 16, 240, 52), BROWN)
	_text(g, "还没交过手" if is_new else "已击败 %d 只" % int(kills.get(kind, 0)), 17, Rect2(206, 66, 236, 26), RED if is_new else BROWN_SOFT)
	_text(g, "本事", 20, Rect2(206, 100, 236, 28), RED)
	_text(g, String(d["skill"]), 17, Rect2(206, 128, 244, 78), BROWN).vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_text(g, "弱点", 20, Rect2(206, 212, 236, 28), GREEN)
	_text(g, String(d["weak"]), 17, Rect2(206, 240, 244, 78), BROWN).vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_text(g, "出没地点：灶台守卫战", 17, Rect2(6, 328, 440, 30), BROWN_SOFT, HORIZONTAL_ALIGNMENT_CENTER)


# ---------- 鼠类图鉴

func _build_dex() -> void:
	var card: Panel = m._popup_root("evo_dex", "鼠类图鉴", Vector2(1130, 630))
	(card.get_parent() as CanvasItem).z_index = 70
	dex_grid = Control.new()
	dex_grid.position = Vector2(26, 70)
	card.add_child(dex_grid)
	dex_info = Control.new()
	dex_info.position = Vector2(800, 78)
	card.add_child(dex_info)


func _fill_dex() -> void:
	for c in dex_grid.get_children():
		dex_grid.remove_child(c)
		c.queue_free()
	_read_week()
	_read_save()
	if dex_pick == "" or not EVO.KINDS.has(dex_pick):
		dex_pick = String(active[0])
	var cw: float = 186.0
	var ch: float = 248.0
	var k: float = cw / 480.0
	var i: int = 0
	for kind in EVO.ORDER:
		var known: bool = bool(seen.get(kind, false))
		var g := Control.new()
		g.position = Vector2(float(i % 4) * (cw + 4.0), float(i / 4) * (ch + 22.0))
		g.size = Vector2(cw, ch)
		g.pivot_offset = g.size * 0.5
		dex_grid.add_child(g)
		# 卡框中间是镂空的：先垫一块底色，再放 3D 老鼠，最后盖上卡框
		var hole := Rect2(Vector2(116, 154) * k, Vector2(247, 310) * k)
		var back := ColorRect.new()
		back.color = Color(0.99, 0.93, 0.78) if known else Color(0.36, 0.33, 0.40)
		back.position = hole.position - Vector2(3, 3)
		back.size = hole.size + Vector2(6, 6)
		back.mouse_filter = Control.MOUSE_FILTER_IGNORE
		g.add_child(back)
		var view := rat_view(String(kind), hole.size + Vector2(24, 0), not known, 1.5)
		view.position = hole.position - Vector2(12, 0)
		g.add_child(view)
		var frame := TextureRect.new()
		frame.texture = load(ART + "dex_card.png")
		frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		frame.stretch_mode = TextureRect.STRETCH_SCALE
		frame.size = Vector2(cw, ch)
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		g.add_child(frame)
		_text(g, String(EVO.KINDS[kind]["name"]) if known else "？？？", 17, Rect2(22, 474.0 * k - 4.0, cw - 44.0, 80.0 * k), Color(1, 0.95, 0.8), HORIZONTAL_ALIGNMENT_CENTER, 5)
		if active.has(kind):
			var tag: Panel = m._vpanel(g, Rect2(cw - 62.0, 40, 54, 22), RED, 6, m.INK, 2)
			tag.position = Vector2(cw - 62.0, 40)
			_text(tag, "本周", 13, Rect2(0, 0, 54, 22), Color(1, 1, 1), HORIZONTAL_ALIGNMENT_CENTER, 3)
		var tap := Button.new()
		tap.flat = true
		tap.focus_mode = Control.FOCUS_NONE
		tap.size = g.size
		tap.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
		tap.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
		tap.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
		tap.button_down.connect(m._press_scale.bind(g, true))
		tap.button_up.connect(m._press_scale.bind(g, false))
		tap.pressed.connect(_dex_pick.bind(String(kind)))
		g.add_child(tap)
		i += 1
	_dex_show()


func _dex_pick(kind: String) -> void:
	dex_pick = kind
	m._sfx("card")
	_dex_show()


func _dex_show() -> void:
	for c in dex_info.get_children():
		dex_info.remove_child(c)
		c.queue_free()
	var kind: String = dex_pick
	var d: Dictionary = EVO.KINDS[kind]
	var known: bool = bool(seen.get(kind, false))
	var w: float = 300.0
	# 进化样本
	var sp: Panel = m._vpanel(dex_info, Rect2(0, 0, w, 70), Color(0.10, 0.14, 0.30), 12, m.INK, 3)
	sp.position = Vector2(0, 0)
	var si := TextureRect.new()
	si.texture = load(SAMPLE_ICON)
	si.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	si.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	si.position = Vector2(8, 5)
	si.size = Vector2(60, 60)
	sp.add_child(si)
	_text(sp, "进化样本", 18, Rect2(76, 6, 216, 26), Color(0.8, 0.85, 1.0), HORIZONTAL_ALIGNMENT_LEFT, 4)
	_text(sp, "x%d" % samples, 30, Rect2(76, 28, 200, 38), m.YELLOW, HORIZONTAL_ALIGNMENT_LEFT, 8)
	# 选中的这一种
	var card: Panel = m._vpanel(dex_info, Rect2(0, 84, w, 446), m.CREAM, 14, m.INK, 4)
	card.position = Vector2(0, 84)
	_text(card, String(d["name"]) if known else "？？？", 32, Rect2(16, 10, w - 32.0, 46), BROWN)
	if not known:
		_text(card, "还没遇到过。\n在灶台守卫战里碰到它，这一页就会解开。", 20, Rect2(18, 70, w - 36.0, 150), BROWN_SOFT).vertical_alignment = VERTICAL_ALIGNMENT_TOP
	else:
		_text(card, "已击败 %d 只" % int(kills.get(kind, 0)), 19, Rect2(18, 56, w - 36.0, 28), BROWN_SOFT)
		_text(card, "本事", 21, Rect2(18, 100, 260, 30), RED)
		_text(card, String(d["skill"]), 20, Rect2(18, 132, w - 36.0, 96), BROWN).vertical_alignment = VERTICAL_ALIGNMENT_TOP
		_text(card, "弱点", 21, Rect2(18, 240, 260, 30), GREEN)
		_text(card, String(d["weak"]), 20, Rect2(18, 272, w - 36.0, 96), BROWN).vertical_alignment = VERTICAL_ALIGNMENT_TOP
	if active.has(kind):
		_text(card, "本周在守卫战出没", 18, Rect2(18, 396, w - 36.0, 34), RED, HORIZONTAL_ALIGNMENT_CENTER)
	var n: int = 0
	for c in card.get_children():
		if c is Control:
			(c as Control).modulate.a = 0.0
			(c as Control).create_tween().tween_property(c, "modulate:a", 1.0, 0.16).set_delay(0.03 * float(n))
			n += 1


func fill(name_: String) -> void:
	if name_ == "evo_news":
		_fill_news()
	elif name_ == "evo_dex":
		_fill_dex()
