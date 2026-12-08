extends SceneTree
# 给奶酪争霸 3D 场景拍验收截图：打开 zt_arena.tscn，到指定帧时把画面存成 PNG。
# 可以为某一张图临时换一个观察镜头（只在截图时用，游戏本身的镜头不变），也可以隐藏 HUD。
#   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --resolution 1280x720 --fixed-fps 30 --script res://tools/zt_shot.gd -- \
#     --mode=cheese --stage=1 --shot-dir=/tmp/out --shot=pano:60:game:1 --shot=floor:70:-6,6,2:-8,0,-5:40:0
# --shot=名字:帧号:镜头:显示HUD   镜头写 game（游戏镜头）或 眼睛x,y,z:看向x,y,z:fov

var shots: Array = []
var out_dir: String = "/tmp"
var n: int = 0
var last: int = 0
var cam_node: Node = null


class CamOverride:
	extends Node
	var cam: Camera3D = null
	var eye: Vector3 = Vector3.ZERO
	var look: Vector3 = Vector3.ZERO
	var fov: float = 34.0
	var on: bool = false

	func _process(_dt: float) -> void:
		if on and cam != null:
			cam.fov = fov
			cam.keep_aspect = Camera3D.KEEP_HEIGHT
			cam.look_at_from_position(eye, look, Vector3.UP)


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot-dir="):
			out_dir = a.substr(11)
		elif a.begins_with("--shot="):
			var p: PackedStringArray = a.substr(7).split(":")
			var s: Dictionary = {"name": p[0], "frame": int(p[1]), "game": p[2] == "game"}
			if s["game"]:
				s["hud"] = p.size() < 4 or p[3] == "1"
			else:
				s["eye"] = _v3(p[2])
				s["look"] = _v3(p[3])
				s["fov"] = float(p[4])
				s["hud"] = p.size() > 5 and p[5] == "1"
			shots.append(s)
			last = maxi(last, int(s["frame"]))
	DirAccess.make_dir_recursive_absolute(out_dir)
	change_scene_to_file("res://zt_arena.tscn")


func _v3(t: String) -> Vector3:
	var q: PackedStringArray = t.split(",")
	return Vector3(float(q[0]), float(q[1]), float(q[2]))


func _process(_dt: float) -> bool:
	n += 1
	var sc: Node = current_scene
	if sc != null and cam_node == null:
		cam_node = CamOverride.new()
		cam_node.process_priority = 100000
		sc.add_child(cam_node)
	if sc != null:
		for s in shots:
			# 提前两帧摆好镜头，让阴影和 LOD 跟上
			if int(s["frame"]) - 2 == n:
				cam_node.cam = sc.get("cam")
				cam_node.on = not bool(s["game"])
				if not bool(s["game"]):
					cam_node.eye = s["eye"]
					cam_node.look = s["look"]
					cam_node.fov = s["fov"]
				var ui: CanvasLayer = sc.get("ui")
				if ui != null:
					ui.visible = bool(s["hud"])
			if int(s["frame"]) == n:
				var img: Image = root.get_texture().get_image()
				img.save_png(out_dir.path_join(String(s["name"]) + ".png"))
				print("ZTSHOT saved ", s["name"], " frame=", n)
	if n >= last + 1:
		return true
	return false
