extends SceneTree
# 新物种卡头像核对：8 种进化鼠的头像各拍一张，存 /tmp/evo_portrait/<种类>.png
const EVO = preload("res://scripts/zt_rat_evo.gd")
var ports: Array = []
var n: int = 0

func _process(_dt: float) -> bool:
	if n == 0:
		for c in root.get_children():
			c.queue_free()
		DirAccess.make_dir_recursive_absolute("/tmp/evo_portrait")
		for k in EVO.ORDER:
			var p := SubViewport.new()
			p.size = Vector2i(384, 384)
			p.own_world_3d = true
			p.msaa_3d = Viewport.MSAA_4X
			p.render_target_update_mode = SubViewport.UPDATE_ALWAYS
			root.add_child(p)
			EVO._portrait(p, k)
			ports.append([k, p])
	n += 1
	if n == 20:
		for kp in ports:
			(kp[1] as SubViewport).get_texture().get_image().save_png("/tmp/evo_portrait/%s.png" % kp[0])
		return true
	return false
