extends SceneTree
# 炮塔攻击近景录像：守卫战开局后，在老鼠最多的地方旁边的三个炮塔位各建一座（辣椒/蜂蜜/肉丸），镜头固定拍这三座塔。
#   xvfb-run godot --path . --resolution 1280x720 --write-movie x.avi --fixed-fps 30 --script res://tools/zt_tower_show.gd -- --mode=guard --diff=3 --nosplash
# 可选 --at=帧（何时建塔，默认 150）--len=帧（建好后录多少帧，默认 420）--kinds=chili,honey,meat
var n: int = 0
var at: int = 150
var length: int = 420
var kinds: PackedStringArray = ["chili", "honey", "meat"]
var ov: CamHold = null


class CamHold:
	extends Node
	var cam: Camera3D = null
	var eye: Vector3
	var look: Vector3

	func _process(_dt: float) -> void:
		if cam != null:
			cam.fov = 40.0
			cam.look_at_from_position(eye, look, Vector3.UP)


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--at="):
			at = int(a.substr(5))
		elif a.begins_with("--len="):
			length = int(a.substr(6))
		elif a.begins_with("--kinds="):
			kinds = a.substr(8).split(",")
	change_scene_to_file("res://zt_arena.tscn")


func _process(_dt: float) -> bool:
	n += 1
	var sc: Node = current_scene
	if sc == null:
		return false
	if n == at:
		var rats: Array = sc.get("rats")
		var pads: Array = sc.get("pads")
		var c := Vector3.ZERO
		var k: int = 0
		for r in rats:
			if not r["dead"]:
				c += r["pos"]
				k += 1
		if k > 0:
			c /= float(k)
		var order: Array = range(pads.size())
		order.sort_custom(func(a, b): return (pads[a]["pos"] as Vector3).distance_to(c) < (pads[b]["pos"] as Vector3).distance_to(c))
		# 第一座放在 6 米内老鼠最多的空位，其余按离第一座的距离挑，保证几座塔都在镜头里
		var best_i: int = order[0]
		var best_n: int = -1
		for i in order:
			var cnt: int = 0
			for r in rats:
				if not r["dead"] and (r["pos"] as Vector3).distance_to(pads[i]["pos"]) < 6.0:
					cnt += 1
			if cnt > best_n:
				best_n = cnt
				best_i = i
		var first: Vector3 = pads[best_i]["pos"]
		# 这只是录像工具：要拍的位置上已经有开局送的塔，就先拆掉，好让要拍的塔建在老鼠最多的地方
		for i in order:
			if pads[i]["tower"] != null and (pads[i]["pos"] as Vector3).distance_to(first) < 0.1 + 9.0 * float(kinds.size() > 1):
				(pads[i]["tower"]["inst"] as Node).queue_free()
				pads[i]["tower"] = null
		order.sort_custom(func(a, b): return (pads[a]["pos"] as Vector3).distance_to(first) < (pads[b]["pos"] as Vector3).distance_to(first))
		var mid := Vector3.ZERO
		var used: int = 0
		for i in order:
			if used >= kinds.size():
				break
			if pads[i]["tower"] != null:
				continue
			sc.set("gold", 9999)
			sc.set("build_pad", i)
			sc.call("_build", kinds[used])
			print("ZTSHOW built ", kinds[used], " pad=", i, " at ", pads[i]["pos"])
			if used == 0:
				mid = pads[i]["pos"]   # 镜头对准第一座（--kinds 的第一个）和老鼠之间
			used += 1
		ov = CamHold.new()
		ov.process_priority = 100000
		ov.look = mid.lerp(c, 0.5)
		ov.eye = ov.look + Vector3(0, 15.0, 10.5)
		var ui: CanvasLayer = sc.get("ui")
		if ui != null:
			ui.visible = false   # 摇杆和按钮会挡住塔，近景录像不要界面
		ov.cam = sc.get("cam")
		sc.add_child(ov)
	if n >= at + length:
		return true
	return false
