extends SkeletonModifier3D
# 垂头丧气：在当前动作上把脊柱、脖子、头往前压，肩膀往里收（结算输方、对方进球时用）
# 按骨骼名字找（Mixamo 的 mixamorig:Spine / 普通 spine、neck、head 都认）

var ref: Node3D
var amount := 1.0
var _bones: Array = []   # [骨骼序号, 角度]
var _ready_done := false

func _find() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	_ready_done = true
	var spines: Array = []
	for i in sk.get_bone_count():
		var n := sk.get_bone_name(i).to_lower()
		if n.ends_with("_end") or n.find("end") >= 0 and n.find("head") >= 0 and n.ends_with("end"):
			continue
		if n.find("head") >= 0 and n.find("top") < 0 and n.find("jig") < 0:
			_bones.append([i, 20.0])
		elif n.find("neck") >= 0:
			_bones.append([i, 10.0])
		elif n.find("spine") >= 0 or n.find("chest") >= 0:
			spines.append(i)
	for i in spines:
		_bones.append([i, 14.0 / maxf(1.0, spines.size())])
	# 头骨若有多个（head、head.001 等），只保留最上游那个
	var heads := _bones.filter(func(b): return sk.get_bone_name(b[0]).to_lower().find("head") >= 0)
	if heads.size() > 1:
		heads.sort_custom(func(x, y): return _depth(sk, x[0]) < _depth(sk, y[0]))
		for k in range(1, heads.size()):
			_bones.erase(heads[k])

func _depth(sk: Skeleton3D, i: int) -> int:
	var d := 0
	while sk.get_bone_parent(i) >= 0:
		i = sk.get_bone_parent(i)
		d += 1
	return d

func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	if not _ready_done:
		_find()
	# 绕角色左右轴往前压（实测：模型朝 +Z 时用 +X 才是低头）；转到骨架空间
	var right_w: Vector3 = Vector3.RIGHT
	if ref != null:
		right_w = ref.global_transform.basis * Vector3.RIGHT
	var right_s: Vector3 = (sk.global_transform.basis.inverse() * right_w).normalized()
	_bones.sort_custom(func(x, y): return _depth(sk, x[0]) < _depth(sk, y[0]))
	for b in _bones:
		var i: int = b[0]
		var par := sk.get_bone_parent(i)
		var pb: Basis = sk.get_bone_global_pose(par).basis if par >= 0 else Basis()
		var ax: Vector3 = (pb.inverse() * right_s).normalized()
		var q: Quaternion = sk.get_bone_pose_rotation(i)
		sk.set_bone_pose_rotation(i, Quaternion(ax, deg_to_rad(float(b[1]) * amount)) * q)
