extends SkeletonModifier3D
# 抱布丁：果冻大乱炖里扛布丁的人两手在胸前抱住布丁（用户 2026-12-12：布丁挂在头顶上不自然，要和人融合）。
# 第一版举过头顶：55° 俯视下布丁正好盖住头和手，看着还是顶在头上（逐帧看到），改成抱在胸前。
# 没有现成的"举东西"动作，就在当前动作（走、跑、待机）上把两条手臂掰成往上举、两手在头顶靠拢。
# 不认骨骼名字的左右写法：找名字里带 arm 的上臂（不含 fore / lower / twist），按它在骨架里的左右位置分边，
# 所以 Mixamo（mixamorig:LeftArm）和 KayKit（upperarm.l）都能用。hands 给出两手中点（世界坐标），布丁放在那上面。

var ref: Node3D               # 角色的转向节点（用来知道哪边是前、哪边是右）
var amount := 0.0             # 0~1，举起 / 放下时渐变
var target := 1.0
var hands := Vector3.ZERO     # 两手中点（世界坐标）；还没算出来时是 ZERO
var _arms: Array = []         # [[上臂, 前臂, 手(-1 表示没有), 边 +1/-1], ...]
var _found := false


func _find() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	_found = true
	var best := {}   # 边 -> [上臂, 深度]
	for i in sk.get_bone_count():
		var n := sk.get_bone_name(i).to_lower()
		if n.find("arm") < 0 or n.find("fore") >= 0 or n.find("lower") >= 0 or n.find("twist") >= 0 or n.find("end") >= 0 or n.find("armor") >= 0:
			continue
		var kids := sk.get_bone_children(i)
		if kids.is_empty():
			continue
		var x: float = sk.get_bone_global_rest(i).origin.x
		if absf(x) < 0.01:
			continue
		var side: int = 1 if x > 0.0 else -1
		var d := _depth(sk, i)
		if not best.has(side) or d < int(best[side][1]):
			best[side] = [i, d]
	for side in best:
		var up: int = best[side][0]
		var fore: int = sk.get_bone_children(up)[0]
		var fk := sk.get_bone_children(fore)
		var hand: int = fk[0] if not fk.is_empty() else -1
		_arms.append([up, fore, hand, side])


func _depth(sk: Skeleton3D, i: int) -> int:
	var d := 0
	while sk.get_bone_parent(i) >= 0:
		i = sk.get_bone_parent(i)
		d += 1
	return d


func _aim(sk: Skeleton3D, bone: int, child: int, want: Vector3, k: float) -> void:
	# 把 bone 转到让它指向 child 的方向对准 want（骨架空间），k 是转多少
	var gp: Transform3D = sk.get_bone_global_pose(bone)
	var cp: Transform3D = sk.get_bone_global_pose(child)
	var cur: Vector3 = cp.origin - gp.origin
	if cur.length() < 0.0001:
		return
	var q := Quaternion(cur.normalized(), want.normalized())
	q = Quaternion.IDENTITY.slerp(q, k)
	var par := sk.get_bone_parent(bone)
	var pb: Basis = sk.get_bone_global_pose(par).basis if par >= 0 else Basis()
	var nb: Basis = Basis(q) * gp.basis
	var local: Basis = pb.inverse() * nb
	sk.set_bone_pose_rotation(bone, local.get_rotation_quaternion())


func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	if not _found:
		_find()
	amount = move_toward(amount, target, get_process_delta_time() * 6.0)
	if amount <= 0.001 or _arms.is_empty():
		return
	var inv: Basis = sk.global_transform.basis.inverse()
	var up_s: Vector3 = (inv * Vector3.UP).normalized()
	var fwd_w: Vector3 = Vector3.FORWARD
	var right_w: Vector3 = Vector3.RIGHT
	if ref != null:
		fwd_w = ref.global_transform.basis * Vector3(0, 0, 1)
		right_w = ref.global_transform.basis * Vector3.RIGHT
	var fwd_s: Vector3 = (inv * fwd_w).normalized()
	var right_s: Vector3 = (inv * right_w).normalized()
	var sum := Vector3.ZERO
	var n := 0
	for arm in _arms:
		var side_v: Vector3 = right_s * float(arm[3])
		# 上臂：往前、稍微往下、稍微往外；前臂：往前并往里收，两手在胸前合抱
		_aim(sk, arm[0], arm[1], fwd_s - up_s * 0.35 + side_v * 0.30, amount)
		if int(arm[2]) >= 0:
			_aim(sk, arm[1], arm[2], fwd_s + up_s * 0.12 - side_v * 0.75, amount)
			sum += (sk.global_transform * sk.get_bone_global_pose(arm[2])).origin
		else:
			sum += (sk.global_transform * sk.get_bone_global_pose(arm[1])).origin
		n += 1
	if n > 0:
		hands = sum / float(n)
