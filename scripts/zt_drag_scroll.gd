extends Node
# 让 ScrollContainer 在手机上用手指拖得动（排行榜、好友、战队、聊天、战绩这些竖着的列表）。
# 以前列表里一行就是一个按钮，手指按在按钮上，按下事件被按钮吃掉，ScrollContainer 收不到，所以滑不动。
# 做法：自己在 _input 里看手指（只认鼠标左键，iPhone 一次触摸会同时送触摸和模拟鼠标，两种都处理会算两次），
# 拖过 SLOP 像素就自己改滚动位置，松手带惯性；一旦算拖动，就给按住的按钮补一个“在屏幕外松开”，这样松手时不会误点开那一行。
# 用法：ZtDragScroll.attach(scroll_container)

const SLOP: float = 10.0
const FRICTION: float = 4.0

var sc: ScrollContainer
var vertical: bool = true
var held: bool = false
var dragging: bool = false
var press_at: Vector2 = Vector2.ZERO
var press_scroll: float = 0.0
var last_p: float = 0.0
var last_t: float = 0.0
var vel: float = 0.0
var pos: float = 0.0          # 浮点滚动位置（ScrollContainer 只存整数，惯性慢下来时会卡住）
var faking: bool = false


static func attach(s: ScrollContainer) -> Node:
	var n: Node = load("res://scripts/zt_drag_scroll.gd").new()
	n.name = "DragScroll"
	n.sc = s
	n.vertical = s.vertical_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED
	s.add_child(n, false, Node.INTERNAL_MODE_BACK)
	return n


func _ready() -> void:
	set_process_input(true)


func _axis(p: Vector2) -> float:
	return p.y if vertical else p.x


func _scale() -> float:
	var s: Vector2 = sc.get_global_transform_with_canvas().get_scale()
	return maxf(s.y if vertical else s.x, 0.01)


func _set_scroll(v: float) -> void:
	var bar: ScrollBar = sc.get_v_scroll_bar() if vertical else sc.get_h_scroll_bar()
	var top: float = maxf(0.0, bar.max_value - bar.page)
	pos = clampf(v, 0.0, top)
	if vertical:
		sc.scroll_vertical = int(round(pos))
	else:
		sc.scroll_horizontal = int(round(pos))


func _cur() -> float:
	return float(sc.scroll_vertical if vertical else sc.scroll_horizontal)


func _input(ev: InputEvent) -> void:
	if faking or sc == null or not sc.is_visible_in_tree():
		return
	if ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var mb: InputEventMouseButton = ev
		if mb.pressed:
			if _hit(mb.position):
				held = true
				dragging = false
				press_at = mb.position
				press_scroll = _cur()
				pos = press_scroll
				last_p = _axis(mb.position)
				last_t = float(Time.get_ticks_msec()) / 1000.0
				vel = 0.0
		elif held:
			held = false
			if dragging:
				dragging = false
				var menu: Node = sc.get_tree().root.get_node_or_null("ZtMenu")
				if menu != null and "drag_block_until" in menu:
					menu.set("drag_block_until", Time.get_ticks_msec() + 120)
	elif ev is InputEventMouseMotion and held:
		var mm: InputEventMouseMotion = ev
		var d: float = _axis(mm.position) - _axis(press_at)
		if not dragging and absf(d) > SLOP:
			dragging = true
			_cancel_press()
		if dragging:
			_set_scroll(press_scroll - d / _scale())
			var now: float = float(Time.get_ticks_msec()) / 1000.0
			var dt: float = maxf(now - last_t, 0.001)
			vel = lerpf(vel, -(_axis(mm.position) - last_p) / dt / _scale(), 0.55)
			last_p = _axis(mm.position)
			last_t = now


func _hit(p: Vector2) -> bool:
	# 被弹窗或别的界面盖住时不抢（看鼠标下面那个控件是不是在这个列表里）
	if not sc.get_global_rect().has_point(p):
		return false
	var top: Control = sc.get_viewport().gui_get_hovered_control() if sc.get_viewport().has_method("gui_get_hovered_control") else null
	return top == null or top == sc or sc.is_ancestor_of(top)


# 已经在拖了：给按住的那一行补一个屏幕外的松开，它就不会在真正松手时触发点击
func _cancel_press() -> void:
	# 先送一个移到屏幕外的“鼠标移动”：按钮只在移动事件里更新“手指还在不在我上面”，
	# 光送屏幕外松开，按钮仍以为手指在里面，会照样触发点击（捏角色的小格子拖一下就被选中，2026-12-11 实测）
	var mv := InputEventMouseMotion.new()
	mv.button_mask = MOUSE_BUTTON_MASK_LEFT
	mv.position = Vector2(-99999, -99999)
	mv.global_position = mv.position
	_push_fake.call_deferred(mv)
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	up.position = Vector2(-99999, -99999)
	up.global_position = up.position
	_push_fake.call_deferred(up)


func _push_fake(up: InputEvent) -> void:
	faking = true
	sc.get_viewport().push_input(up)
	faking = false


func _process(dt: float) -> void:
	if sc == null or held or absf(vel) < 6.0:
		if not held:
			vel = 0.0
		return
	pos = _cur() if absf(_cur() - pos) > 1.5 else pos   # 别处改了滚动位置就跟着
	_set_scroll(pos + vel * dt)
	vel *= exp(-FRICTION * dt)
	var bar: ScrollBar = sc.get_v_scroll_bar() if vertical else sc.get_h_scroll_bar()
	if pos <= 0.0 or pos >= maxf(0.0, bar.max_value - bar.page):
		vel = 0.0
