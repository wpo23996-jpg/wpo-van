extends SceneTree
# 捏角色界面测试（数字参数前加 #）：打开 zt_cc.tscn（或 --scene=），按 --do=帧:方法:参数1,参数2;... 调界面方法（像玩家点了一样），
# --shot=名:帧 存截图到 --shot-dir。配合 --write-movie 录带声音的视频。
#   xvfb-run -a godot --path . --nosplash --resolution 1280x720 --fixed-fps 30 --script res://tools/cc/cc_ui_shot.gd -- --do="30:_show_tab:head;60:_pick_color:outfit,#3" --shot=a:40
var out_dir: String = "/tmp"
var shots: Array = []
var acts: Array = []
var n: int = 0
var last: int = 60
var scene: String = "res://zt_cc.tscn"

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot-dir="):
			out_dir = a.substr(11)
		elif a.begins_with("--scene="):
			scene = a.substr(8)
		elif a.begins_with("--end="):
			last = int(a.substr(6))
		elif a.begins_with("--shot="):
			var p: PackedStringArray = a.substr(7).split(":")
			shots.append([p[0], int(p[1])])
			last = maxi(last, int(p[1]))
		elif a.begins_with("--do="):
			for t in a.substr(5).split(";"):
				var p: PackedStringArray = t.split(":")
				var args: Array = []
				if p.size() > 2:
					for v in p[2].split(","):
						args.append(int(v.substr(1)) if v.begins_with("#") else (false if v == "false" else (true if v == "true" else v)))
				acts.append([int(p[0]), p[1], args])
				last = maxi(last, int(p[0]) + 10)
	DirAccess.make_dir_recursive_absolute(out_dir)
	change_scene_to_file(scene)

func _process(_dt: float) -> bool:
	n += 1
	for a in acts:
		if int(a[0]) == n and current_scene != null:
			current_scene.callv(String(a[1]), a[2])
	for s in shots:
		if int(s[1]) == n:
			root.get_texture().get_image().save_png(out_dir.path_join(String(s[0]) + ".png"))
	return n >= last
