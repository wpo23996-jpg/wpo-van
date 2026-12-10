extends CanvasLayer
# 回放时盖在战斗画面上的播放条（战斗场景看到 Engine meta zt_replay 才挂上）：
#   右上「返回」+「回放」标签；底部正中：播放/暂停、倍速（1x → 2x → 4x → 0.5x）、可拖动的进度条、时间；
#   放完弹出「回放结束」：重看 / 返回战绩。
# 暂停 = 整棵场景树暂停（人物动作、特效一起停），本层设成暂停时照常运行。
# 往前拖：直接跳过去；往回拖：重新载入战斗场景，从拖到的时间开始（场景里已经打碎的木箱回不去，只能重载）。
# 图标：assets/zt/ui/replay/<名>.png 有图就用图，没有先用文字（缺图清单 tools/replay/缺图清单.md）。

const RP = preload("res://scripts/zt_replay.gd")
const ART: String = "res://assets/zt/ui/replay/"
const SPEEDS: Array = [1.0, 2.0, 4.0, 0.5]

var a: Node = null
var client: Node = null
var root: Control
var bar: Panel
var play_btn: Button
var speed_btn: Button
var track: Control
var fill: Panel
var knob: Panel
var time_lab: Label
var tag: Label
var end_box: Control = null
var dragging: bool = false
var drag_t: float = -1.0
var speed_i: int = 0


func attach(arena: Node) -> void:
	a = arena
	layer = 6
	process_mode = Node.PROCESS_MODE_ALWAYS
	a.set_process_input(false)   # 回放不收摇杆
	var net: Node = a.get("net")
	if net != null:
		client = net.get("client")
	speed_i = clampi(int(Engine.get_meta("zt_replay_speed", 0)), 0, SPEEDS.size() - 1)
	Engine.time_scale = float(SPEEDS[speed_i])
	_hide_battle_buttons()
	_build()


func _hide_battle_buttons() -> void:
	var ui: Node = a.get("ui")
	if ui == null:
		return
	for c in ui.find_children("*", "BaseButton", true, false):
		(c as BaseButton).visible = false
		(c as BaseButton).disabled = true
	for k in ["build_row", "up_btn"]:
		var n: Variant = a.get(k)
		if n is CanvasItem:
			(n as CanvasItem).visible = false


func _font() -> Font:
	return a.get("font")


func _lab(txt: String, size: int, col: Color, outline: int = 6) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_override("font", _font())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.06, 0.08, 0.16))
	l.add_theme_constant_override("outline_size", outline)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _box(col: Color, r: int, edge: Color, bw: int, depth: int = 0) -> StyleBoxFlat:
	var sb: StyleBoxFlat = a.call("_flat", col, r, edge, bw)
	if depth > 0:
		sb.border_width_bottom = bw + depth
	return sb


func _button(txt: String, icon: String, size: Vector2, col: Color, txt_col: Color, cb: Callable) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = size
	b.size = size
	b.pivot_offset = size * 0.5
	b.add_theme_font_override("font", _font())
	b.add_theme_font_size_override("font_size", 24)
	for st in ["font_color", "font_pressed_color", "font_hover_color"]:
		b.add_theme_color_override(st, txt_col)
	b.add_theme_color_override("font_outline_color", Color(0.05, 0.06, 0.14))
	b.add_theme_constant_override("outline_size", 6 if txt_col.v > 0.5 else 0)
	for st2 in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(st2, _box(col, 6, Color(0.03, 0.04, 0.08), 3, 5))
	_set_face(b, txt, icon)
	b.button_down.connect(func() -> void:
		var tw := b.create_tween()
		tw.tween_property(b, "scale", Vector2(0.9, 0.9), 0.06))
	b.button_up.connect(func() -> void:
		var tw := b.create_tween()
		tw.tween_property(b, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		a.call("_sfx", "click"))
	b.pressed.connect(cb)
	return b


# 有美术图标就显示图标，没有就显示文字
func _set_face(b: Button, txt: String, icon: String) -> void:
	var old: Node = b.get_node_or_null("ic")
	if old != null:
		old.queue_free()
	var p: String = ART + icon + ".png"
	if icon != "" and ResourceLoader.exists(p):
		b.text = ""
		var ic := TextureRect.new()
		ic.name = "ic"
		ic.texture = load(p)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		ic.offset_left = 8
		ic.offset_right = -8
		ic.offset_top = 6
		ic.offset_bottom = -10
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(ic)
	else:
		b.text = txt


func _build() -> void:
	var sr: Rect2 = a.call("_safe")
	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	# 右上：回放标签 + 返回
	var back: Button = _button("返回", "back", Vector2(132, 58), Color(0.16, 0.56, 1.0), Color(1, 1, 1), _leave)
	back.position = Vector2(sr.end.x - 150.0, sr.position.y + 12.0)
	root.add_child(back)
	var tg := Panel.new()
	tg.add_theme_stylebox_override("panel", _box(Color(0.86, 0.16, 0.14, 0.95), 6, Color(0.05, 0.03, 0.05), 3))
	tg.position = Vector2(sr.end.x - 272.0, sr.position.y + 20.0)
	tg.size = Vector2(108, 42)
	tg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(tg)
	tag = _lab("回放", 24, Color(1, 1, 1), 6)
	tag.size = tg.size
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tag.set_meta("zl_maxw", 100.0)
	tg.add_child(tag)
	# 底部播放条
	var bw: float = minf(820.0, sr.size.x - 60.0)
	bar = Panel.new()
	bar.add_theme_stylebox_override("panel", _box(Color(0.08, 0.10, 0.22, 0.88), 14, Color(0.03, 0.04, 0.08), 3))
	bar.size = Vector2(bw, 80)
	bar.position = Vector2(sr.position.x + (sr.size.x - bw) * 0.5, sr.end.y - 96.0)
	root.add_child(bar)
	play_btn = _button("暂停", "pause", Vector2(96, 58), Color(1.0, 0.82, 0.12), Color(0.08, 0.07, 0.05), _toggle_pause)
	play_btn.position = Vector2(12, 9)
	bar.add_child(play_btn)
	speed_btn = _button("%sx" % _sp_txt(), "", Vector2(84, 58), Color(0.16, 0.56, 1.0), Color(1, 1, 1), _next_speed)
	speed_btn.position = Vector2(118, 9)
	bar.add_child(speed_btn)
	var tx: float = 220.0
	var tw: float = bw - tx - 160.0
	track = Control.new()
	track.position = Vector2(tx, 18)
	track.size = Vector2(tw, 44)
	track.mouse_filter = Control.MOUSE_FILTER_STOP
	track.gui_input.connect(_track_input)
	bar.add_child(track)
	var groove := Panel.new()
	groove.add_theme_stylebox_override("panel", _box(Color(0.20, 0.24, 0.40), 8, Color(0.03, 0.04, 0.08), 3))
	groove.position = Vector2(0, 13)
	groove.size = Vector2(tw, 18)
	groove.mouse_filter = Control.MOUSE_FILTER_IGNORE
	track.add_child(groove)
	fill = Panel.new()
	fill.add_theme_stylebox_override("panel", _box(Color(1.0, 0.78, 0.18), 6, Color(0, 0, 0, 0), 0))
	fill.position = Vector2(3, 16)
	fill.size = Vector2(0, 12)
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	track.add_child(fill)
	knob = Panel.new()
	knob.add_theme_stylebox_override("panel", _box(Color(1, 1, 1), 15, Color(0.03, 0.04, 0.08), 3))
	knob.size = Vector2(30, 30)
	knob.position = Vector2(-15, 7)
	knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	track.add_child(knob)
	time_lab = _lab("0:00 / 0:00", 22, Color(1, 1, 1), 5)
	time_lab.position = Vector2(bw - 150.0, 20)
	time_lab.size = Vector2(140, 40)
	time_lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	time_lab.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bar.add_child(time_lab)
	if client == null or float(client.get("t_end")) <= 0.0:
		_say_broken()


func _say_broken() -> void:
	var l := _lab("这局的回放读不出来", 34, Color(1.0, 0.86, 0.3), 8)
	l.set_anchors_preset(Control.PRESET_CENTER)
	l.position = Vector2(-300, -30)
	l.size = Vector2(600, 60)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(l)


func _sp_txt() -> String:
	var s: float = float(SPEEDS[speed_i])
	return str(int(s)) if s >= 1.0 else "0.5"


func _fmt(sec: float) -> String:
	var s: int = int(sec)
	return "%d:%02d" % [s / 60, s % 60]


func _process(_dt: float) -> void:
	if client == null:
		return
	var te: float = maxf(0.01, float(client.get("t_end")))
	var tn: float = drag_t if dragging else float(client.get("t"))
	var u: float = clampf(tn / te, 0.0, 1.0)
	fill.size.x = maxf(0.0, (track.size.x - 6.0) * u)
	knob.position.x = track.size.x * u - 15.0
	time_lab.text = "%s / %s" % [_fmt(tn), _fmt(te)]
	if bool(client.get("ended")) and end_box == null and not dragging:
		_show_end()


func _toggle_pause() -> void:
	var tree := get_tree()
	tree.paused = not tree.paused
	_set_face(play_btn, "播放" if tree.paused else "暂停", "play" if tree.paused else "pause")


func _next_speed() -> void:
	speed_i = (speed_i + 1) % SPEEDS.size()
	Engine.set_meta("zt_replay_speed", speed_i)
	Engine.time_scale = float(SPEEDS[speed_i])
	speed_btn.text = "%sx" % _sp_txt()


# 进度条：按下/拖动看到要跳到的时间，松手才跳（只认鼠标左键：手机一次触摸也会模拟出鼠标事件，两种都认会跳两次）
func _track_input(ev: InputEvent) -> void:
	if client == null:
		return
	var te: float = float(client.get("t_end"))
	if ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var mb: InputEventMouseButton = ev
		if mb.pressed:
			dragging = true
			drag_t = clampf(mb.position.x / track.size.x, 0.0, 1.0) * te
		elif dragging:
			dragging = false
			_seek(drag_t)
		track.accept_event()
	elif ev is InputEventMouseMotion and dragging:
		drag_t = clampf((ev as InputEventMouseMotion).position.x / track.size.x, 0.0, 1.0) * te
		track.accept_event()


func _seek(to: float) -> void:
	if end_box != null:
		end_box.queue_free()
		end_box = null
	var now: float = float(client.get("t"))
	if to >= now and not bool(client.get("ended")):
		client.call("jump", to)
	else:
		_reload(to)


func _reload(at: float) -> void:
	Engine.set_meta("zt_replay_at", at)
	get_tree().paused = false
	Engine.time_scale = 1.0
	get_tree().change_scene_to_file("res://zt_arena.tscn")


func _leave() -> void:
	RP.leave()
	Engine.set_meta("zt_open_battlelog", true)   # 回到大厅后直接打开战绩
	if Engine.has_meta("zt_replay_speed"):
		Engine.remove_meta("zt_replay_speed")
	get_tree().paused = false
	Engine.time_scale = 1.0
	var fade: Node = get_node_or_null("/root/ZtFade")
	if fade != null:
		fade.call("go", "res://zt_menu.tscn")
	else:
		get_tree().change_scene_to_file("res://zt_menu.tscn")


func _show_end() -> void:
	var entry: Dictionary = client.get("entry")
	end_box = Control.new()
	end_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	end_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(end_box)
	var card := Panel.new()
	card.add_theme_stylebox_override("panel", _box(Color(0.10, 0.16, 0.36, 0.96), 16, Color(0.03, 0.04, 0.08), 4, 6))
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.size = Vector2(520, 250)
	card.position = Vector2(-260, -170)
	card.pivot_offset = card.size * 0.5
	end_box.add_child(card)
	var win: bool = bool(entry.get("win", false))
	var h := _lab("胜利" if win else "战败", 56, Color(1.0, 0.74, 0.20) if win else Color(1.0, 0.56, 0.22), 12)
	h.size = Vector2(520, 80)
	h.position = Vector2(0, 14)
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	card.add_child(h)
	var s := _lab("回放结束", 26, Color(0.85, 0.9, 1.0), 6)
	s.size = Vector2(520, 36)
	s.position = Vector2(0, 92)
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	card.add_child(s)
	var again: Button = _button("重看", "replay", Vector2(200, 70), Color(1.0, 0.82, 0.12), Color(0.08, 0.07, 0.05), _reload.bind(0.0))
	again.position = Vector2(40, 152)
	card.add_child(again)
	var back: Button = _button("返回战绩", "", Vector2(200, 70), Color(0.16, 0.56, 1.0), Color(1, 1, 1), _leave)
	back.position = Vector2(280, 152)
	card.add_child(back)
	card.scale = Vector2(0.8, 0.8)
	card.modulate.a = 0.0
	var tw := card.create_tween()
	tw.set_parallel(true)
	tw.tween_property(card, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(card, "modulate:a", 1.0, 0.14)
