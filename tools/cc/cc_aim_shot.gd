extends SceneTree
# 拍远程/投掷英雄拖动瞄准时的地面提示：--aim=x,y（摇杆方向，长度 0..1）--at=帧 --out=png
var n := 0
var at := 150
var out := "/tmp/aim.png"
var aim := Vector2(0.7, 0.3)
func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--aim="):
			var p := a.substr(6).split(",")
			aim = Vector2(float(p[0]), float(p[1]))
		elif a.begins_with("--at="):
			at = int(a.substr(5))
		elif a.begins_with("--out="):
			out = a.substr(6)
	change_scene_to_file("res://zt_arena.tscn")
func _process(_d: float) -> bool:
	n += 1
	if n >= at - 3 and current_scene != null:
		current_scene.set("aim_id", 0)
		current_scene.set("aim", aim)
	if n == at:
		root.get_texture().get_image().save_png(out)
		return true
	return false
