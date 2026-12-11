extends SkeletonModifier3D
# 大头甜品英雄：只在战斗里把头骨整体缩小（hero.json 的 "battle_head_scale"），俯视镜头下身体、出拳和武器才露得出来。
# 头是整块刚性蒙皮在头骨上的，缩放以脖子为中心，大厅和立绘不受影响。

var k: float = 1.0
var _i: int = -2


func _process_modification() -> void:
	var sk: Skeleton3D = get_skeleton()
	if sk == null or is_equal_approx(k, 1.0):
		return
	if _i == -2:
		_i = -1
		for bi in sk.get_bone_count():
			var bn: String = sk.get_bone_name(bi).to_lower()
			if bn.ends_with("head") and not bn.contains("top") and not bn.contains("end"):
				_i = bi
				break
	if _i >= 0:
		sk.set_bone_pose_scale(_i, sk.get_bone_pose_scale(_i) * k)
