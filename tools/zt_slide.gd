extends SceneTree
# 脚底打滑测量：逐帧取主角和每个人机两只脚的世界坐标，脚踩在地上（两脚里较低且贴近地面）的那几帧，
# 它在地面上的水平位移就是打滑。输出每个角色、每种动作的 打滑距离 / 身体移动距离（0% = 脚钉在地上，100% = 完全滑着走）。
#   godot --headless --path . --fixed-fps 30 --script res://tools/zt_slide.gd -- --mode=cheese --stage=1 --demo --endat=40
# 被打中击退造成的速度变化单独计数，不算顿挫。
# 还会统计身体每帧速度的突变次数（一帧内速度变化超过 2.5 米/秒算一次"顿挫"）和朝向突变次数（一帧转超过 40 度）。

var n: int = 0
var acts: Dictionary = {}
var after: int = 0
var ov_frames: int = 0
var ov_frames_all: int = 0
var ov_max: float = 0.0


func _initialize() -> void:
	change_scene_to_file("res://zt_arena.tscn")


func _feet(inst: Node3D) -> Dictionary:
	var sk: Skeleton3D = null
	for s in inst.find_children("*", "Skeleton3D", true, false):
		sk = s
		break
	if sk == null:
		return {}
	var got: Array = []
	for key in ["toe", "foot", "ankle"]:
		got = []
		for bi in sk.get_bone_count():
			if sk.get_bone_name(bi).to_lower().contains(key):
				got.append(bi)
		if got.size() >= 2:
			break
	if got.size() < 2:
		return {}
	return {"sk": sk, "a": got[0], "b": got[1], "names": [sk.get_bone_name(got[0]), sk.get_bone_name(got[1])]}


func _track(key: String, label: String, inst: Node3D, an: AnimationPlayer, pos: Vector3, yaw: float, dt: float, skip: bool, pushed: bool = false) -> void:
	if not acts.has(key):
		var f: Dictionary = _feet(inst)
		acts[key] = {"label": label, "feet": f, "ok": not f.is_empty(), "by": {}, "jerk": 0, "snap": 0, "frames": 0}
		if not f.is_empty():
			print("ZTSLIDE_BONES ", label, " ", f["names"])
	var a: Dictionary = acts[key]
	if not bool(a["ok"]) or an == null or not is_instance_valid(inst):
		return
	var f2: Dictionary = a["feet"]
	var sk: Skeleton3D = f2["sk"]
	var pa: Vector3 = sk.global_transform * sk.get_bone_global_pose(int(f2["a"])).origin
	var pb: Vector3 = sk.global_transform * sk.get_bone_global_pose(int(f2["b"])).origin
	a["ymin"] = minf(float(a.get("ymin", 9.0)), minf(pa.y, pb.y))
	var cur: String = String(an.current_animation)
	if a.has("pos") and not skip:
		var step: float = Vector2(pos.x - a["pos"].x, pos.z - a["pos"].z).length()
		var v: float = step / dt
		if step < 0.00001 and float(a["v"]) > 1.0:
			# 命中顿帧（全场定住 0.035 秒，是锁定的手感设定）：这一帧不算
			a["pa"] = pa
			a["pb"] = pb
			return
		a["frames"] = int(a["frames"]) + 1
		if absf(v - float(a["v"])) > 2.5 and step < 1.0:
			if pushed:
				a["kb"] = int(a.get("kb", 0)) + 1
			else:
				a["jerk"] = int(a["jerk"]) + 1
		if absf(wrapf(yaw - float(a["yaw"]), -PI, PI)) > deg_to_rad(40.0):
			a["snap"] = int(a["snap"]) + 1
		a["v"] = v
		if (cur == "walk" or cur == "run") and cur == String(a["cur"]) and step < 1.0:
			var by: Dictionary = a["by"]
			if not by.has(cur):
				by[cur] = {"travel": 0.0, "slip": 0.0, "frames": 0, "vsum": 0.0, "sc": 0.0}
			var e: Dictionary = by[cur]
			e["travel"] = float(e["travel"]) + step
			e["frames"] = int(e["frames"]) + 1
			e["vsum"] = float(e["vsum"]) + v
			e["sc"] = float(e["sc"]) + an.speed_scale
			# 着地脚：两脚里较低的那只，且上一帧也是它
			var low_a: bool = pa.y <= pb.y
			var foot: Vector3 = pa if low_a else pb
			var prev: Vector3 = a["pa"] if low_a else a["pb"]
			var was_low_a: bool = (a["pa"] as Vector3).y <= (a["pb"] as Vector3).y
			if low_a == was_low_a and foot.y < float(a["ymin"]) + 0.12:
				e["slip"] = float(e["slip"]) + Vector2(foot.x - prev.x, foot.z - prev.z).length()
	else:
		a["v"] = 0.0
	a["pos"] = pos
	a["yaw"] = yaw
	a["pa"] = pa
	a["pb"] = pb
	a["cur"] = cur


func _process(dt: float) -> bool:
	n += 1
	var sc: Node = current_scene
	if sc == null or not (sc.get("chef") is Dictionary) or not (sc.get("chef") as Dictionary).has("pos"):
		return n > 600
	var chef: Dictionary = sc.get("chef")
	_track("chef", "主厨", chef["inst"], chef.get("anim"), chef["pos"], float(chef.get("yaw_show", chef["yaw"])), dt, float(chef.get("down", 0.0)) > 0.0)
	var bots: Array = sc.get("bots")
	for i in bots.size():
		var b: Dictionary = bots[i]
		if not is_instance_valid(b.get("inst")):
			continue
		_track("bot%d" % i, "%s人机%d %s" % ["队友" if int(b.get("team", 0)) == 0 else "对手", i, String((b["inst"] as Node).scene_file_path).get_file()], b["inst"], b.get("anim"), b["pos"], float(b.get("yaw_show", b.get("yaw", 0.0))), dt, float(b.get("down", 0.0)) > 0.0 or float(b.get("dead_t", 0.0)) > 0.0, (b.get("push", Vector3.ZERO) as Vector3).length() > 0.6)
	# 角色互相重叠：任意两个站着的角色中心距小于 1.4 米算重叠，记帧数和最深重叠量
	var ps: Array = []
	if float(chef.get("down", 0.0)) <= 0.0:
		ps.append(chef["pos"])
	for b2 in bots:
		if float((b2 as Dictionary).get("down", 0.0)) <= 0.0:
			ps.append(b2["pos"])
	var worst: float = 0.0
	for i in ps.size():
		for j in range(i + 1, ps.size()):
			var d: float = Vector2(ps[i].x - ps[j].x, ps[i].z - ps[j].z).length()
			worst = maxf(worst, 1.4 - d)
	ov_frames_all += 1
	if worst > 0.15:
		ov_frames += 1
	ov_max = maxf(ov_max, worst)
	if bool(sc.get("over")):
		after += 1
	if after == 2 or n == 30 * 280:
		for k in acts:
			var a: Dictionary = acts[k]
			var parts: Array = []
			for nm in a["by"]:
				var e: Dictionary = a["by"][nm]
				if float(e["travel"]) > 1.0:
					parts.append("%s 走了%.1f米 打滑%.1f米(%.0f%%) 平均速度%.2f 平均步频倍率%.2f" % [nm, e["travel"], e["slip"], 100.0 * float(e["slip"]) / float(e["travel"]), float(e["vsum"]) / int(e["frames"]), float(e["sc"]) / int(e["frames"])])
			print("ZTSLIDE ", a["label"], " | ", " ; ".join(parts), " | 速度突变 %d 次（另有被击退 %d 次不算） 朝向突变 %d 次 / %d 帧" % [a["jerk"], int(a.get("kb", 0)), a["snap"], a["frames"]])
		print("ZTOVERLAP 重叠超过 0.15 米的帧 %d / %d，最深重叠 %.2f 米（角色半径 0.7 米）" % [ov_frames, ov_frames_all, ov_max])
		return true
	return false
