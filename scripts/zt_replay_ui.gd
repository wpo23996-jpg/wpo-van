extends CanvasLayer
# 回放时盖在战斗画面上的播放条（战斗场景看到 Engine meta zt_replay 才挂上）：
#   右上「返回」+「回放」标签；底部正中：播放/暂停、倍速（1x → 2x → 4x → 0.5x）、可拖动的进度条、时间；
#   放完弹出「回放结束」：重看 / 返回战绩。
# 高光时刻（Engine meta zt_replay_hl = 从第几段开始）：只放 entry["hl"] 里挑好的几段，一段放完白闪一下跳到下一段，
#   顶上弹出这段的标题（双杀、精彩进球……），右上标签显示「高光 1/3」；拖进度条就变回普通回放；
#   全部放完弹出「高光结束」：重看高光 / 完整回放 / 返回战绩。进度条上的金色小竖条标出每段高光最精彩的那一刻。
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
var hl: Array = []          # 这局的高光段落
var hl_i: int = -1          # 正在放第几段；-1 = 普通回放
var hl_title: Label = null
var flash: ColorRect = null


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
	if client != null:
		hl = RP.hl_for_id(String(client.get("id")), client.get("entry"))
	if Engine.has_meta("zt_replay_hl") and not hl.is_empty():
		hl_i = clampi(int(Engine.get_meta("zt_replay_hl")), 0, hl.size() - 1)
	_build()
	if hl_i >= 0:
		_hl_show()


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
	back.name = "ReplayBack"   # 换成图标后按钮上没有字，点击自检按名字点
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
	play_btn.name = "ReplayPlay"
	bar.add_child(play_btn)
	speed_btn = _button("%sx" % _sp_txt(), "", Vector2(84, 58), Color(0.16, 0.56, 1.0), Color(1, 1, 1), _next_speed)
	speed_btn.position = Vector2(118, 9)
	bar.add_child(speed_btn)
	var tx: float = 220.0
	var tw: float = bw - tx - 160.0
	track = Control.new()
	track.name = "ReplayTrack"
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
	# 高光标记：金色小竖条
	var te0: float = maxf(0.01, float(client.get("t_end"))) if client != null else 1.0
	for h in hl:
		var mk := Panel.new()
		mk.add_theme_stylebox_override("panel", _box(Color(1.0, 0.86, 0.2), 2, Color(0.03, 0.04, 0.08), 2))
		mk.size = Vector2(8, 30)
		mk.position = Vector2(track.size.x * clampf(float(h["p"]) / te0, 0.0, 1.0) - 4.0, 7)
		mk.mouse_filter = Control.MOUSE_FILTER_IGNORE
		track.add_child(mk)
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
	# 高光：顶上的段落标题、换段时的白闪
	hl_title = _lab("", 54, Color(1.0, 0.84, 0.2), 12)
	hl_title.position = Vector2(sr.position.x, sr.position.y + 168.0)   # 在顶部提示条（被放倒了…）下面，不压字
	hl_title.size = Vector2(sr.size.x, 80)
	hl_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hl_title.pivot_offset = hl_title.size * 0.5
	hl_title.modulate.a = 0.0
	root.add_child(hl_title)
	flash = ColorRect.new()
	flash.color = Color(1, 1, 1, 0)
	flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(flash)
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
	if hl_i >= 0 and end_box == null and not dragging and (tn >= float(hl[hl_i]["b"]) - 0.01 or bool(client.get("ended"))):
		_hl_next()
		return
	if bool(client.get("ended")) and end_box == null and not dragging:
		_show_end()


# ---------------- 高光时刻 ----------------

func _hl_show() -> void:
	tag.text = "高光 %d/%d" % [hl_i + 1, hl.size()]
	var h: Dictionary = hl[hl_i]
	var k: String = String(h.get("k", "精彩时刻"))
	hl_title.text = k % int(h.get("n", 0)) if k.contains("%d") else k
	hl_title.scale = Vector2(0.6, 0.6)
	var tw := hl_title.create_tween()
	tw.tween_property(hl_title, "modulate:a", 1.0, 0.12)
	tw.parallel().tween_property(hl_title, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(1.6)
	tw.tween_property(hl_title, "modulate:a", 0.0, 0.3)


func _hl_next() -> void:
	if hl_i + 1 >= hl.size():
		_show_end()
		return
	hl_i += 1
	Engine.set_meta("zt_replay_hl", hl_i)
	var to: float = float(hl[hl_i]["a"])
	if to >= float(client.get("t")):
		client.call("jump", to)
	else:
		_reload(to)
		return
	flash.color.a = 0.85
	var tw := flash.create_tween()
	tw.tween_property(flash, "color:a", 0.0, 0.22)
	_hl_show()


func _hl_off() -> void:
	if hl_i < 0:
		return
	hl_i = -1
	if Engine.has_meta("zt_replay_hl"):
		Engine.remove_meta("zt_replay_hl")
	tag.text = "回放"
	hl_title.modulate.a = 0.0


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
			_hl_off()   # 自己拖进度条 = 不按高光跳了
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
	if hl_i >= 0:
		_show_hl_end(card)
		return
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
	again.name = "ReplayAgain"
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


# 高光放完：重看高光 / 完整回放 / 返回战绩
func _show_hl_end(card: Panel) -> void:
	# 卡片在屏幕正中锚定，已经进树了，要改 offset 才是相对中心（直接改 position 会跑到左上角）
	card.offset_left = -300.0
	card.offset_right = 300.0
	card.offset_top = -170.0
	card.offset_bottom = 80.0
	card.pivot_offset = Vector2(300, 125)
	var h := _lab("高光时刻", 52, Color(1.0, 0.84, 0.2), 12)
	h.size = Vector2(600, 80)
	h.position = Vector2(0, 14)
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	card.add_child(h)
	var s2 := _lab("高光结束", 26, Color(0.85, 0.9, 1.0), 6)
	s2.size = Vector2(600, 36)
	s2.position = Vector2(0, 92)
	s2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	card.add_child(s2)
	var again: Button = _button("重看高光", "replay", Vector2(176, 70), Color(0.72, 0.36, 1.0), Color(1, 1, 1), _hl_again)
	again.position = Vector2(14, 152)
	again.name = "ReplayAgain"
	card.add_child(again)
	var full: Button = _button("完整回放", "", Vector2(176, 70), Color(1.0, 0.82, 0.12), Color(0.08, 0.07, 0.05), _full_replay)
	full.position = Vector2(212, 152)
	card.add_child(full)
	var back: Button = _button("返回战绩", "", Vector2(176, 70), Color(0.16, 0.56, 1.0), Color(1, 1, 1), _leave)
	back.position = Vector2(410, 152)
	card.add_child(back)
	for b in [again, full, back]:
		(b as Button).set_meta("zl_maxw", 160.0)
	card.scale = Vector2(0.8, 0.8)
	card.modulate.a = 0.0
	var tw := card.create_tween()
	tw.set_parallel(true)
	tw.tween_property(card, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(card, "modulate:a", 1.0, 0.14)


func _hl_again() -> void:
	Engine.set_meta("zt_replay_hl", 0)
	_reload(float(hl[0]["a"]))


func _full_replay() -> void:
	if Engine.has_meta("zt_replay_hl"):
		Engine.remove_meta("zt_replay_hl")
	_reload(0.0)
