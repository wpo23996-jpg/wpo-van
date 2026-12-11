extends Node3D
# 捏角色的甜品头会晃：跟着头的移动做一个弹簧（挤扁拉长 + 往反方向歪一点），停下来再弹几下。
# 只改这个节点自己的缩放和倾斜，不碰骨骼和动作。

const STIFF: float = 120.0
const DAMP: float = 9.0
var last: Vector3
var v: Vector3 = Vector3.ZERO     # 弹簧速度
var off: Vector3 = Vector3.ZERO   # 弹簧偏移（世界方向）
var base: Transform3D
var started: bool = false


func _ready() -> void:
	base = transform


func _process(dt: float) -> void:
	if dt <= 0.0:
		return
	var p: Vector3 = global_position
	if not started:
		last = p
		started = true
		return
	var mv: Vector3 = (p - last) / dt
	last = p
	# 头加速时果冻被甩向后面
	v += (-mv * 0.005 - off) * STIFF * dt - v * DAMP * dt
	off += v * dt
	off = off.limit_length(0.35)
	var squash: float = clampf(-off.y * 1.4, -0.1, 0.1)
	var lean: Vector3 = Vector3(off.x, 0.0, off.z)
	var b: Basis = base.basis
	var s: Vector3 = Vector3(1.0 + squash * 0.5, 1.0 - squash, 1.0 + squash * 0.5)
	# 歪：把头顶往偏移方向推（在父节点坐标里算）
	var lp: Vector3 = (get_parent() as Node3D).global_transform.basis.inverse() * lean if get_parent() is Node3D else lean
	var shear := Basis(Vector3(1, 0, 0), Vector3(clampf(lp.x * 0.7, -0.12, 0.12), 1, clampf(lp.z * 0.7, -0.12, 0.12)), Vector3(0, 0, 1))
	transform = Transform3D(shear * Basis.from_scale(s) * b, base.origin)
