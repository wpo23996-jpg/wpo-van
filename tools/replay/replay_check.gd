extends SceneTree
# 回放自检：打开战绩里的一局回放（默认最新一局），从头放到尾，按时间截图，记下画面里的人数、老鼠数、比分，
# 放完打印汇总后退出。
#   xvfb-run -a godot --path . --audio-driver Dummy --resolution 1280x720 --fixed-fps 30 --script res://tools/replay/replay_check.gd -- \
#     [--id=回放编号] [--at=从第几秒开始] [--shots=5,10,20] [--out=/tmp/rp] [--speed=1]
# 录屏加 --write-movie x.avi（放在 --script 前面）。

const RP = preload("res://scripts/zt_replay.gd")
var id: String = ""
var at: float = 0.0
var shots: Array = []
var out: String = "/tmp/rp"
var n: int = 0
var started: bool = false
var end_wait: int = -1
var seen_rats: int = 0
var seen_slots: int = 0
var log_t: float = 0.0
var speed: int = 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--id="):
			id = a.substr(5)
		elif a.begins_with("--at="):
			at = float(a.substr(5))
		elif a.begins_with("--shots="):
			for s in a.substr(8).split(","):
				shots.append(float(s))
		elif a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--speed="):
			speed = int(a.substr(8))
	DirAccess.make_dir_recursive_absolute(out)
	var list: Array = RP.load_log()
	if id == "" and not list.is_empty():
		id = String(list[0]["id"])
	print("RPCHECK id=", id, " log=", list.size())
	if not RP.enter(id, at):
		print("RPCHECK FAIL 回放读不出来")
		quit(1)
		return
	if speed > 0:
		Engine.set_meta("zt_replay_speed", speed)
	change_scene_to_file("res://zt_arena.tscn")


func _process(_dt: float) -> bool:
	n += 1
	var sc: Node = current_scene
	if sc == null or sc.get("net") == null:
		return false
	var cl: Node = sc.get("net").get("client")
	if cl == null:
		return false
	var t: float = float(cl.get("t"))
	seen_rats = maxi(seen_rats, (cl.get("rats_r") as Dictionary).size())
	seen_slots = maxi(seen_slots, (cl.get("render") as Dictionary).size())
	if t - log_t >= 2.0:
		log_t = t
		var w: Dictionary = cl.get("world")
		print("RPCHECK t=%.1f/%.1f slots=%d rats=%d cheeses=%d score=%s time=%.0f chef=%s" % [t, float(cl.get("t_end")), (cl.get("render") as Dictionary).size(), (cl.get("rats_r") as Dictionary).size(), (cl.get("cheeses_r") as Array).size(), str(w.get("score")), float(w.get("time", 0)), str((sc.get("chef")["pos"] as Vector3).snapped(Vector3(0.1, 0.1, 0.1)))])
		# 新玩法：换身汤（换身对数、汤碗、我在开谁）、收买鼠王（雇主、喂了几块）、大锅（当前规则）
		var extra: String = ""
		if sc.get("swap") != null:
			extra += " swap_pairs=%d bowl=%s mate=%d" % [(sc.get("swap").pairs as Array).size(), str(sc.get("swap").bowl_on), int(cl.get("swap_mate"))]
		if sc.get("king") != null:
			extra += " king_owner=%d fed=%s" % [int(sc.get("king").owner), str(sc.get("king").fed)]
		if sc.get("brew") != null:
			extra += " brew_eff=%s" % str(sc.get("brew").get("eff"))
		if extra != "":
			print("RPCHECK_X t=%.1f%s" % [t, extra])
	if not shots.is_empty() and t >= float(shots[0]):
		var nm: String = "%s/rp_%03d.png" % [out, int(shots[0])]
		shots.pop_front()
		root.get_viewport().get_texture().get_image().save_png(nm)
		print("RPCHECK shot ", nm)
	if bool(cl.get("ended")) and end_wait < 0:
		end_wait = 60
	if end_wait > 0:
		end_wait -= 1
		if end_wait == 0:
			root.get_viewport().get_texture().get_image().save_png(out + "/rp_end.png")
			print("RPCHECK done t_end=%.1f frames=%d events=%d max_slots=%d max_rats=%d" % [float(cl.get("t_end")), (cl.get("frames") as Array).size(), (cl.get("events") as Array).size(), seen_slots, seen_rats])
			return true
	return false
