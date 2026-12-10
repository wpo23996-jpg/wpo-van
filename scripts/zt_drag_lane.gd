extends Control
# 可以用手指左右拖的一条轨道（厨神通行证的等级奖励用）：
# 跟手拖动、松手带惯性滑行、拖过头有阻力并回弹；拖动超过几像素就不算点击（menu.drag_block_until 之前的点击会被忽略）
# 用法：把要滚动的内容放进 track，设好 lo / hi（track.position.x 允许的最小、最大值）

const SLOP: float = 9.0          # 手指移动超过这么多才算拖动，否则还是点击
const FRICTION: float = 3.2      # 惯性衰减（越大停得越快）
const SPRING: float = 14.0       # 边缘回弹的快慢
const RUBBER: float = 0.38       # 拖过头时只跟手这么多

var track: Control = null
var lo: float = 0.0
var hi: float = 0.0
var menu: Node = null
var held: bool = false
var dragging: bool = false
var press_at: Vector2 = Vector2.ZERO
var press_x: float = 0.0
var vel: float = 0.0
var last_x: float = 0.0
var last_t: float = 0.0
var glide: Tween = null


func _ready() -> void:
	set_process_input(true)


func scroll_to(x: float, secs: float = 0.0) -> void:
	x = clampf(x, lo, hi)
	if glide != null and glide.is_valid():
		glide.kill()
	vel = 0.0
	if secs <= 0.0:
		track.position.x = x
		return
	glide = create_tween()
	glide.tween_property(track, "position:x", x, secs).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _input(ev: InputEvent) -> void:
	if track == null or not is_visible_in_tree():
		return
	if ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var mb: InputEventMouseButton = ev
		if mb.pressed:
			if get_global_rect().has_point(mb.position):
				held = true
				dragging = false
				press_at = mb.position
				press_x = track.position.x
				last_x = mb.position.x
				last_t = float(Time.get_ticks_msec()) / 1000.0
				vel = 0.0
				if glide != null and glide.is_valid():
					glide.kill()
		elif held:
			held = false
			if dragging:
				dragging = false
				if menu != null:
					menu.set("drag_block_until", Time.get_ticks_msec() + 120)
	elif ev is InputEventMouseMotion and held:
		var mm: InputEventMouseMotion = ev
		if not dragging and absf(mm.position.x - press_at.x) > SLOP:
			dragging = true
			if menu != null:
				menu.set("drag_block_until", Time.get_ticks_msec() + 100000)
		if dragging:
			var want: float = press_x + (mm.position.x - press_at.x) / maxf(get_global_transform().get_scale().x, 0.01)
			if want > hi:
				want = hi + (want - hi) * RUBBER
			elif want < lo:
				want = lo + (want - lo) * RUBBER
			track.position.x = want
			var now: float = float(Time.get_ticks_msec()) / 1000.0
			var dt: float = maxf(now - last_t, 0.001)
			var v: float = (mm.position.x - last_x) / dt / maxf(get_global_transform().get_scale().x, 0.01)
			vel = lerpf(vel, v, 0.55)
			last_x = mm.position.x
			last_t = now


func _process(dt: float) -> void:
	if track == null or held or (glide != null and glide.is_valid() and glide.is_running()):
		return
	var x: float = track.position.x
	if absf(vel) > 4.0:
		x += vel * dt
		vel *= exp(-FRICTION * dt)
		if x > hi or x < lo:
			vel *= exp(-40.0 * dt)   # 滑出边缘后很快停下
			var over: float = maxf(x - hi, lo - x)
			if over > 70.0:        # 惯性最多冲出边缘这么远，再弹回来
				x = clampf(x, lo - 70.0, hi + 70.0)
				vel = 0.0
	else:
		vel = 0.0
	if x > hi:
		x = lerpf(x, hi, 1.0 - exp(-SPRING * dt))
		if x - hi < 0.3:
			x = hi
	elif x < lo:
		x = lerpf(x, lo, 1.0 - exp(-SPRING * dt))
		if lo - x < 0.3:
			x = lo
	track.position.x = x
