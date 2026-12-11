extends RefCounted
# 界面果冻动效（2026-12-12 界面果冻化）：按钮按下像软糖被压扁（横向变宽、纵向变矮），松手先弹高一点再回弹落定；
# 弹窗鼓出来再晃一下停住。时长沿用原来的 0.06 秒按下、0.18 秒 TRANS_BACK 回弹，只把等比缩小换成压扁。
# 所有菜单、战斗 HUD、捏角色、回放的按钮都走这里，改手感只改这一个文件。

const DOWN := Vector2(1.07, 0.86)   # 按住时的形状：宽 107%、高 86%
const STRETCH := Vector2(0.95, 1.07)   # 松手那一下先往上弹
const T_DOWN: float = 0.06
const T_STRETCH: float = 0.06
const T_SETTLE: float = 0.18


static func _pivot(n: Control) -> void:
	# 压扁的支点放在底边偏上：按钮像软糖压在桌面上，不是悬空缩小
	n.pivot_offset = Vector2(n.size.x * 0.5, n.size.y * 0.85)


static func _kill(n: Control) -> void:
	if n.has_meta("jp_tw"):
		var old = n.get_meta("jp_tw")
		if old is Tween and (old as Tween).is_valid():
			(old as Tween).kill()


static func press(n: Control) -> void:
	if n == null or not is_instance_valid(n):
		return
	_kill(n)
	_pivot(n)
	var tw := n.create_tween()
	tw.tween_property(n, "scale", DOWN, T_DOWN).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	n.set_meta("jp_tw", tw)


static func release(n: Control) -> void:
	if n == null or not is_instance_valid(n):
		return
	_kill(n)
	_pivot(n)
	var tw := n.create_tween()
	tw.tween_property(n, "scale", STRETCH, T_STRETCH).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(n, "scale", Vector2.ONE, T_SETTLE).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	n.set_meta("jp_tw", tw)


static func pop_in(n: Control, from: float = 0.72) -> void:
	# 弹窗出现：从小鼓出来，先胀过头再收回，晃一下停住（共 0.26 秒）
	if n == null or not is_instance_valid(n):
		return
	_kill(n)
	n.pivot_offset = n.size * 0.5
	n.scale = Vector2(from, from)
	var tw := n.create_tween()
	tw.tween_property(n, "scale", Vector2(1.05, 0.95), 0.11).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(n, "scale", Vector2(0.98, 1.025), 0.07).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(n, "scale", Vector2.ONE, 0.08).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	n.set_meta("jp_tw", tw)


static func wobble(n: Control) -> void:
	# 领奖、数字变化时挤一下：压扁→拉高→落定
	if n == null or not is_instance_valid(n):
		return
	_kill(n)
	n.pivot_offset = n.size * 0.5
	var tw := n.create_tween()
	tw.tween_property(n, "scale", Vector2(1.1, 0.86), 0.06).set_ease(Tween.EASE_OUT)
	tw.tween_property(n, "scale", Vector2(0.94, 1.08), 0.09).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(n, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	n.set_meta("jp_tw", tw)
