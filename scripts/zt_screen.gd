extends Node
# 屏幕适配（自动加载 ZtScreen）：所有 iPhone / iPad / 折叠屏（iPhone Duo 内外屏）横屏都能完整显示。
# 做法：按系统安全区（刘海、灵动岛、底部横条）算出可用区域，再选界面缩放倍数，
# 保证安全区里至少有完整的 1280x720 设计画面；多出来的地方由背景铺满。
# 窗口尺寸变化（折叠屏展开 / 合上、转屏）时重新计算。
# 测试时可用 --safe=左,上,右,下（窗口像素）模拟安全区。

signal changed

const BASE := Vector2(1280, 720)

var insets: Vector4 = Vector4.ZERO   # 左、上、右、下，界面坐标
var debug_px: Vector4 = Vector4(-1, -1, -1, -1)
var last_size: Vector2i = Vector2i.ZERO


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--safe="):
			var p: PackedStringArray = a.substr(7).split(",")
			if p.size() == 4:
				debug_px = Vector4(float(p[0]), float(p[1]), float(p[2]), float(p[3]))
	get_tree().root.size_changed.connect(_apply)
	_apply()


func _insets_px(ws: Vector2) -> Vector4:
	if debug_px.x >= 0.0:
		return debug_px
	if not OS.has_feature("mobile"):
		return Vector4.ZERO
	var wp := Vector2(DisplayServer.window_get_position())
	var sa: Rect2i = DisplayServer.get_display_safe_area()
	if sa.size.x <= 0 or sa.size.y <= 0:
		return Vector4.ZERO
	var l: float = maxf(0.0, float(sa.position.x) - wp.x)
	var t: float = maxf(0.0, float(sa.position.y) - wp.y)
	var r: float = maxf(0.0, (wp.x + ws.x) - float(sa.end.x))
	var b: float = maxf(0.0, (wp.y + ws.y) - float(sa.end.y))
	return Vector4(l, t, r, b)


func _apply() -> void:
	var win: Window = get_tree().root
	var ws := Vector2(win.size)
	if ws.x <= 0.0 or ws.y <= 0.0:
		return
	if win.size == last_size:
		return
	last_size = win.size
	var px: Vector4 = _insets_px(ws)
	# 横屏两侧都让开：手机倒过来拿时刘海会换到另一边
	var side: float = maxf(px.x, px.z)
	var avail := Vector2(ws.x - side * 2.0, ws.y - px.y - px.w)
	var k: float = minf(avail.x / BASE.x, avail.y / BASE.y)
	if k <= 0.0:
		return
	var want := Vector2i(roundi(ws.x / k), roundi(ws.y / k))
	if win.content_scale_size != want:
		win.content_scale_size = want
	insets = Vector4(side / k, px.y / k, side / k, px.w / k)
	changed.emit()
