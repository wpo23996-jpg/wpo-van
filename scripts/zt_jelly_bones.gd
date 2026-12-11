extends SkeletonModifier3D
# 果冻身体（试做 2026-12-11，用户：被打时身体像果冻一样弹、瘫软）
# 在当前动作上叠一层"会晃的骨头"：脊柱、脖子、头、手臂、披风/尾巴每根骨一个阻尼角弹簧（世界空间里的旋转向量）。
#   kick(方向, 力度)：挨打时往打来的方向一甩，弹簧阻尼小，会来回晃几下才停（这就是果冻感）
#   身体加速度：起跑、急停、被撞时上半身自己会甩
#   limp（0~1）：瘫软。弹簧变得很软，手臂、头、披风往重力方向垂下去
# 骨骼按名字认（KayKit 捏角色 Rig_Medium、Mixamo、厨房小队自建骨架都试过），认不出的骨不动。

var limp: float = 0.0
var _b: Array = []          # {i, k, c, g, mx, sag, r: Vector3, w: Vector3}
var _found := false
var _prev_o: Vector3 = Vector3.ZERO
var _prev_v: Vector3 = Vector3.ZERO
var _has_prev := false
var _kick_q: Vector3 = Vector3.ZERO   # 攒到下一帧统一加，免得同一帧挨两下顺序不同结果不同
var peak: float = 0.0       # 调试：最大偏转角（度）

# 每类骨：刚度 k、阻尼 c、挨打放大 g、最大角（弧度）、瘫软时往下垂的比例
const KINDS: Dictionary = {
	"spine": [150.0, 6.5, 1.0, 0.32, 0.0],
	"neck": [120.0, 5.0, 1.2, 0.34, 0.10],
	"head": [105.0, 4.2, 1.45, 0.42, 0.12],
	# 手臂甩得太大时平底锅会挡到脸、穿进头里（2026-12-11 侧面逐帧看到），收小
	"uarm": [80.0, 4.2, 1.1, 0.55, 0.55],
	"larm": [95.0, 4.4, 0.9, 0.50, 0.40],
	"flop": [38.0, 2.6, 2.4, 1.05, 0.70],
}


func _kind(n: String) -> String:
	n = n.to_lower()
	for bad in ["end", "top", "jig", "slot", "hand", "wrist", "index", "thumb", "middle", "toe", "foot", "leg", "shin", "thigh", "hips", "root", "muzzle", "hat", "helmet", "glasses", "mask", "goggles", "band", "jetpack", "windup", "shoulder"]:
		if n.contains(bad):
			return ""
	if n == "head" or n.ends_with("_head") or n.ends_with(":head"):
		return "head"
	if n.contains("neck"):
		return "neck"
	if n.contains("spine") or n.contains("chest"):
		return "spine"
	if n.contains("forearm") or n.contains("lowerarm") or n.contains("lower_arm") or n == "forel" or n == "forer":
		return "larm"
	if n.contains("upperarm") or n.contains("upper_arm") or n == "arml" or n == "armr" or n.ends_with("leftarm") or n.ends_with("rightarm"):
		return "uarm"
	if n.contains("cape") or n.contains("tail") or n.contains("wing"):
		return "flop"
	return ""


func _depth(sk: Skeleton3D, i: int) -> int:
	var d := 0
	while sk.get_bone_parent(i) >= 0:
		i = sk.get_bone_parent(i)
		d += 1
	return d


func _find(sk: Skeleton3D) -> void:
	_found = true
	# 躯干链（脊柱 + 脖子 + 头）有几节：捏角色是 3 节（spine、chest、head），猫厨师 4 节，Mixamo 5 节。
	# 每节各自晃，节数多的骨架叠起来会弯成直角（2026-12-11 猫厨师逐帧看到），按节数把每节的量分小
	var n_chain := 0
	for i in sk.get_bone_count():
		var k0 := _kind(sk.get_bone_name(i))
		if k0 == "spine" or k0 == "neck" or k0 == "head":
			n_chain += 1
	var chain_k: float = 3.0 / float(maxi(3, n_chain))
	for i in sk.get_bone_count():
		var kd := _kind(sk.get_bone_name(i))
		if kd == "":
			continue
		var p: Array = KINDS[kd]
		var g: float = float(p[2])
		var mx: float = float(p[3])
		if kd == "spine" or kd == "neck" or kd == "head":
			g *= chain_k
			mx *= chain_k
		_b.append({"i": i, "d": _depth(sk, i), "k": float(p[0]), "c": float(p[1]), "g": g, "mx": mx, "sag": float(p[4]),
			"ph": randf_range(0.8, 1.2), "r": Vector3.ZERO, "w": Vector3.ZERO})
	_b.sort_custom(func(x, y): return int(x["d"]) < int(y["d"]))


func kick(dir_w: Vector3, amt: float) -> void:
	# 往 dir_w（世界空间，水平）方向甩一下；amt 约等于角速度（弧度/秒）
	dir_w.y = 0.0
	if dir_w.length() < 0.001:
		var a := randf() * TAU
		dir_w = Vector3(cos(a), 0.0, sin(a))
	_kick_q += Vector3.UP.cross(dir_w.normalized()) * amt


func wobble(amt: float) -> void:
	kick(Vector3.ZERO, amt)


func bone_count() -> int:
	return _b.size()


static var prof_us: int = 0
static var prof_n: int = 0


func _process_modification() -> void:
	var t0: int = Time.get_ticks_usec()
	_mod()
	prof_us += Time.get_ticks_usec() - t0
	prof_n += 1


func _mod() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	if not _found:
		_find(sk)
	if _b.is_empty():
		return
	var dt: float = clampf(get_process_delta_time(), 0.0, 0.05)
	var gx: Transform3D = sk.global_transform
	var gb: Basis = gx.basis.orthonormalized()
	# 身体加速度 → 上半身往反方向甩（只取水平分量，竖直方向的蹦跳交给整体压扁拉伸）
	var acc_kick: Vector3 = Vector3.ZERO
	if dt > 0.0:
		var o: Vector3 = gx.origin
		if _has_prev:
			var v: Vector3 = (o - _prev_o) / dt
			var a: Vector3 = (v - _prev_v) / dt
			a.y = 0.0
			if a.length() > 140.0:   # 瞬移（回场、换位）不算
				a = Vector3.ZERO
			acc_kick = Vector3.UP.cross(-a) * 0.010
			_prev_v = v
		_prev_o = o
		_has_prev = true
	var kq: Vector3 = _kick_q
	_kick_q = Vector3.ZERO
	var steps: int = maxi(1, int(ceil(dt / 0.004)))
	var h: float = dt / float(steps) if dt > 0.0 else 0.0
	for s in _b:
		var r: Vector3 = s["r"]
		var w: Vector3 = s["w"]
		var g: float = float(s["g"]) * float(s["ph"])
		w += kq * g + acc_kick * g
		# 瘫软时的目标：这根骨往世界"正下方"转过去一部分
		var tgt: Vector3 = Vector3.ZERO
		if limp > 0.01:
			var bw: Basis = gb * sk.get_bone_global_pose(int(s["i"])).basis.orthonormalized()
			var dirw: Vector3 = bw.y.normalized()
			var ang: float = dirw.angle_to(Vector3.DOWN)
			var ax: Vector3 = dirw.cross(Vector3.DOWN)
			if ax.length() > 0.001:
				tgt = ax.normalized() * minf(ang * float(s["sag"]), float(s["mx"])) * limp
		var k: float = float(s["k"]) * (1.0 - 0.72 * limp)
		var c: float = float(s["c"]) * (1.0 + 0.4 * limp)
		for _i in steps:
			w += (-(r - tgt) * k - w * c) * h
			r += w * h
		var mx: float = float(s["mx"])
		if r.length() > mx:
			r = r.normalized() * mx
			w *= 0.5
		s["r"] = r
		s["w"] = w
		peak = maxf(peak, rad_to_deg(r.length()))
	# 父骨先改，子骨读到的父骨全局姿势已经带上晃动（链条越往末端晃得越多，像果冻）
	for s in _b:
		var r: Vector3 = s["r"]
		var ang: float = r.length()
		var i: int = s["i"]
		# 没有关键帧的骨（披风、尾巴）上一帧写进去的姿势会留着：认出来就从上一帧的原姿势算，免得越叠越歪
		var cur: Quaternion = sk.get_bone_pose_rotation(i)
		if s.has("wq") and cur.is_equal_approx(s["wq"]):
			cur = s["base"]
		s["base"] = cur
		if ang < 0.0005:
			sk.set_bone_pose_rotation(i, cur)
			s["wq"] = cur
			continue
		var axis_s: Vector3 = (gb.inverse() * (r / ang)).normalized()
		var par: int = sk.get_bone_parent(i)
		var pb: Basis = sk.get_bone_global_pose(par).basis.orthonormalized() if par >= 0 else Basis()
		var axis_l: Vector3 = (pb.inverse() * axis_s).normalized()
		var nq: Quaternion = (Quaternion(axis_l, ang) * cur).normalized()
		sk.set_bone_pose_rotation(i, nq)
		s["wq"] = nq
