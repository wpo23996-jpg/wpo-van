extends SceneTree
# 整局奶酪争霸对局测试：真实跑到胜利或失败结算，逐帧记录主角动画、受击、倒地、老鼠、奶酪、碰撞，结束后打印一份汇总。
#   godot --headless --path . --fixed-fps 30 --script res://tools/zt_match.gd -- --mode=cheese --stage=1 --demo
#   不加 --demo 时没有任何输入：主角原地挨打，用来走失败结算和 hit / die 动画
# 可选 --shot-dir=目录 --shot-every=帧数：按间隔存画面（需要用窗口模式运行）

var n: int = 0
var out_dir: String = ""
var every: int = 0
var anim_frames: Dictionary = {}
var hp_min: float = 100.0
var hp_prev: float = 100.0
var hurts: int = 0
var downs: int = 0
var was_down: bool = false
var rats_max: int = 0
var rat_anims: Dictionary = {}
var held_max: int = 0
var held_prev: int = 0
var pickups: int = 0
var cheese_max: int = 0
var chef_in_solid: int = 0
var rats_in_solid: int = 0
var dist: float = 0.0
var last_pos: Vector3 = Vector3.ZERO
var yaw_min: float = 99.0
var yaw_max: float = -99.0
var after: int = 0
var pan_info: String = "?"
var allies_n: int = -1
var finish_at: int = 0   # --finish-at=N：第 N 帧直接判赢跳结算（截结算页用）
var max_frames: int = 0   # --max-frames=N：跑满 N 帧正常退出（配合 --write-movie 录带声音的战斗片段）


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot-dir="):
			out_dir = a.substr(11)
		elif a.begins_with("--shot-every="):
			every = int(a.substr(13))
		elif a.begins_with("--finish-at="):
			finish_at = int(a.substr(12))
		elif a.begins_with("--max-frames="):
			max_frames = int(a.substr(13))
	if out_dir != "":
		DirAccess.make_dir_recursive_absolute(out_dir)
	change_scene_to_file("res://zt_arena.tscn")


func _process(_dt: float) -> bool:
	n += 1
	if max_frames > 0 and n >= max_frames:
		return true
	if finish_at > 0 and n == finish_at and current_scene != null and current_scene.has_method("_finish"):
		current_scene.call("_finish", true)
	var sc: Node = current_scene
	if sc == null or not (sc.get("chef") is Dictionary) or not (sc.get("chef") as Dictionary).has("pos"):
		return n > 600
	var chef: Dictionary = sc.get("chef")
	if pan_info == "?":
		allies_n = (sc.get("allies") as Array).size()
		pan_info = "none"
		var inst: Node = chef["inst"]
		for nd in inst.find_children("*", "MeshInstance3D", true, false):
			if String(nd.name).to_lower().begins_with("pan"):
				var par: Node = nd.get_parent()
				var bone: String = ""
				while par != null and par != inst:
					if par is BoneAttachment3D:
						bone = (par as BoneAttachment3D).bone_name
						break
					par = par.get_parent()
				var sk: Skeleton3D = inst.find_children("*", "Skeleton3D", true, false)[0]
				var bi: int = sk.find_bone(bone)
				var parent_bone: String = sk.get_bone_name(sk.get_bone_parent(bi)) if bi >= 0 and sk.get_bone_parent(bi) >= 0 else ""
				pan_info = "mesh=%s attach_bone=%s parent_bone=%s" % [nd.name, bone, parent_bone]
		last_pos = chef["pos"]
	var an: AnimationPlayer = chef.get("anim")
	if an != null:
		var cur: String = String(an.current_animation)
		anim_frames[cur] = int(anim_frames.get(cur, 0)) + 1
	var hp: float = float(chef["hp"])
	if hp < hp_prev - 0.5:
		hurts += 1
	hp_prev = hp
	hp_min = minf(hp_min, hp)
	var down: bool = float(chef["down"]) > 0.0
	if down and not was_down:
		downs += 1
	was_down = down
	var rats: Array = sc.get("rats")
	rats_max = maxi(rats_max, rats.size())
	var solid: Dictionary = sc.get("solid")
	for r in rats:
		# 老鼠跑进终点时节点会被释放，这一帧它还在列表里：跳过，避免读已释放的动画节点
		var rav: Variant = (r as Dictionary).get("anim")
		if bool((r as Dictionary).get("dead", false)) or (rav != null and not is_instance_valid(rav)):
			continue
		var ra: AnimationPlayer = rav
		if ra != null:
			var rc: String = String(ra.current_animation)
			rat_anims[rc] = int(rat_anims.get(rc, 0)) + 1
		if solid.has(sc.call("_pos_cell", r["pos"])):
			rats_in_solid += 1
	if solid.has(sc.call("_pos_cell", chef["pos"])):
		chef_in_solid += 1
	var held: int = int(sc.get("held"))
	if held > held_prev:
		pickups += held - held_prev
	held_prev = held
	held_max = maxi(held_max, held)
	cheese_max = maxi(cheese_max, (sc.get("cheeses") as Array).size())
	dist += (chef["pos"] as Vector3).distance_to(last_pos)
	last_pos = chef["pos"]
	yaw_min = minf(yaw_min, float(chef["yaw"]))
	yaw_max = maxf(yaw_max, float(chef["yaw"]))
	if out_dir != "" and every > 0 and n % every == 0:
		root.get_texture().get_image().save_png(out_dir.path_join("f%05d.png" % n))
	if bool(sc.get("over")):
		after += 1
		if out_dir != "" and after == 75:
			root.get_texture().get_image().save_png(out_dir.path_join("result.png"))
		if after == 2:
			var res: Dictionary = {"result": "WON" if bool(sc.get("won")) else "LOST", "clock_s": snappedf(float(sc.get("clock")), 0.1), "frames": n,
				"hero_anim_frames": anim_frames, "hero_hp_min": snappedf(hp_min, 0.1), "hero_hurt_events": hurts, "hero_downs": downs,
				"hero_distance_m": snappedf(dist, 0.1), "hero_yaw_range": [snappedf(yaw_min, 0.01), snappedf(yaw_max, 0.01)],
				"hero_frames_inside_obstacle": chef_in_solid, "rat_frames_inside_obstacle": rats_in_solid,
				"rats_max_alive": rats_max, "rat_anim_frames": rat_anims, "kills": int(sc.get("kills")),
				"cheese_max_on_floor": cheese_max, "pickups": pickups, "held_max": held_max, "held_end": held,
				"pan": pan_info, "allies": allies_n}
			print("ZTMATCH ", JSON.stringify(res))
		if after >= 90:
			return true
	return n > 30 * 420
