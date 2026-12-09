extends SkeletonModifier3D
# 帽子、羽冠、头发这类随动骨骼：骨骼尖端在世界空间里做弹簧追随，
# 人物转身、起跑、急停、开炮时会甩一下再回弹。hero.json 的 "jiggle" 列表配置：
# {"bone":"jig.top","len":0.15,"stiff":180,"damp":14,"max_deg":28,"gravity":0.0}

var cfg: Array = []
var _st: Array = []
var dbg_max: float = 0.0
var _hist: Array = []   # 每根骨：{idx, pos, vel, len, ...}


func setup(list: Array) -> void:
	cfg = list


func _ready() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	for c in cfg:
		var idx := sk.find_bone(String(c.get("bone", "")))
		if idx < 0:
			continue
		_st.append({"idx": idx, "pos": Vector3.ZERO, "vel": Vector3.ZERO, "init": false,
			"len": float(c.get("len", 0.15)), "stiff": float(c.get("stiff", 180.0)),
			"damp": float(c.get("damp", 14.0)), "max": deg_to_rad(float(c.get("max_deg", 28.0))),
			"grav": float(c.get("gravity", 0.0))})


func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or _st.is_empty():
		return
	# 用引擎帧时间（录像 --fixed-fps 时也对）
	var dt: float = clampf(get_process_delta_time(), 0.0, 0.05)
	var gx: Transform3D = sk.global_transform
	var sc: float = gx.basis.get_scale().y
	for s in _st:
		var idx: int = s["idx"]
		# 随动骨没有动画关键帧，上一帧写进去的姿势会留着；一律从父骨 + 静止姿势算，避免越甩越歪
		var par: int = sk.get_bone_parent(idx)
		var gp: Transform3D = sk.get_bone_rest(idx)
		if par >= 0:
			gp = sk.get_bone_global_pose(par) * gp
		var wb: Transform3D = gx * gp
		var axis: Vector3 = wb.basis.y.normalized()
		var L: float = s["len"] * sc
		var target: Vector3 = wb.origin + axis * L
		if not s["init"] or dt <= 0.0 or (s["pos"] - target).length() > L * 6.0:
			s["pos"] = target; s["vel"] = Vector3.ZERO; s["init"] = true; s["tprev"] = target
			continue
		# 阻尼按"相对目标的速度"算：匀速跑不会一直往后倒，只有起跑、急停、转身、抖动才会甩
		var vt: Vector3 = (target - s["tprev"]) / dt
		s["tprev"] = target
		# 次步进，保证 30fps 录像和 120fps 真机手感一致
		var steps := maxi(1, int(ceil(dt / 0.004)))
		var h := dt / steps
		var p: Vector3 = s["pos"]; var v: Vector3 = s["vel"]
		for i in steps:
			var acc: Vector3 = (target - p) * s["stiff"] - (v - vt) * s["damp"] + Vector3.DOWN * s["grav"]
			v += acc * h
			p += v * h
		# 尖端保持在骨长的球面上
		var d: Vector3 = p - wb.origin
		if d.length() < 1e-5:
			d = axis * L
		d = d.normalized()
		var ang := axis.angle_to(d)
		if ang > s["max"]:
			d = axis.slerp(d, s["max"] / ang).normalized()
		p = wb.origin + d * L
		dbg_max = maxf(dbg_max, rad_to_deg(ang))
		if OS.has_environment("ZTJIG"):
			_hist.append(minf(rad_to_deg(ang), rad_to_deg(s["max"])))
		s["pos"] = p; s["vel"] = v
		if ang < 1e-4:
			continue
		var q := Quaternion(axis, d)
		var nb: Basis = Basis(q) * wb.basis
		var nw := Transform3D(nb, wb.origin)
		sk.set_bone_global_pose(idx, gx.affine_inverse() * nw)


func _exit_tree() -> void:
	if OS.has_environment("ZTJIG"):
		var out := []
		for i in range(0, _hist.size(), 15):
			var m := 0.0
			for j in range(i, mini(i + 15, _hist.size())):
				m = maxf(m, _hist[j])
			out.append(int(m))
		print("ZTJIG ", out)
