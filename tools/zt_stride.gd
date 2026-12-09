extends SceneTree
# 离线检查每个角色的走/跑动作本身：着地脚向后蹬的速度是否均匀（不均匀 = 配多准的步频也会滑）。
#   godot --headless --path . --script res://tools/zt_stride.gd -- res://a.glb res://b.glb
var done: int = 0


func _process(_dt: float) -> bool:
	done += 1
	if done < 3:
		return false
	for path in OS.get_cmdline_user_args():
		var inst: Node3D = (load(path) as PackedScene).instantiate()
		root.add_child(inst)
		var sk: Skeleton3D = inst.find_children("*", "Skeleton3D", true, false)[0]
		var an: AnimationPlayer = inst.find_children("*", "AnimationPlayer", true, false)[0]
		var feet: Array = []
		for key in ["toe", "foot", "ankle"]:
			feet = []
			for bi in sk.get_bone_count():
				if sk.get_bone_name(bi).to_lower().contains(key):
					feet.append(bi)
			if feet.size() >= 2:
				break
		var aabb_h: float = 0.0
		var y0: float = 1e9
		for bi in sk.get_bone_count():
			var by: float = sk.get_bone_global_rest(bi).origin.y
			aabb_h = maxf(aabb_h, by)
			y0 = minf(y0, by)
		aabb_h -= y0
		for nm in ["walk", "run"]:
			if not an.has_animation(nm):
				continue
			var ln: float = an.get_animation(nm).length
			var steps: int = 60
			var pts: Array = []
			var ylo: float = 1e9
			var yhi: float = -1e9
			an.play(nm)
			for i in steps + 1:
				an.seek(ln * float(i % steps) / steps, true)
				var a: Vector3 = sk.get_bone_global_pose(feet[0]).origin
				var b: Vector3 = sk.get_bone_global_pose(feet[1]).origin
				pts.append([a, b])
				ylo = minf(ylo, minf(a.y, b.y))
				yhi = maxf(yhi, maxf(a.y, b.y))
			var vs: Array = []
			for i in steps:
				var f0: int = 0 if pts[i][0].y <= pts[i][1].y else 1
				var f1: int = 0 if pts[i + 1][0].y <= pts[i + 1][1].y else 1
				if f0 != f1 or pts[i][f0].y > ylo + (yhi - ylo) * 0.35:
					continue
				var d: Vector3 = pts[i + 1][f0] - pts[i][f0]
				vs.append(Vector2(d.x, d.z).length() * steps / ln)
			var mean: float = 0.0
			for v in vs:
				mean += v
			mean /= maxf(1, vs.size())
			var dev: float = 0.0
			for v in vs:
				dev += absf(v - mean)
			dev /= maxf(1, vs.size())
			print("ZTSTRIDE %s %s 时长%.2fs 骨架高%.2f 脚抬高%.3f 着地占比%.0f%% 着地脚速度%.2f/s(每循环%.2f = %.2f倍骨架高) 不均匀度%.0f%%" % [path.get_file(), nm, ln, aabb_h, yhi - ylo, 100.0 * vs.size() / steps, mean, mean * ln, mean * ln / maxf(0.01, aabb_h), 100.0 * dev / maxf(0.001, mean)])
		inst.free()
	return true
