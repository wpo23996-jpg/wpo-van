extends SceneTree
# 捏角色零件缩略图：每个零件用真实模型渲染一张透明底小图，存到 assets/zt/cc/thumbs/<类别>_<id>.png
#   godot --path . --script res://tools/cc/cc_thumbs.gd -- --nosplash [--only=head]
const OUT: String = "res://assets/zt/cc/thumbs/"
const SZ: int = 192
var jobs: Array = []
var ji := -1
var n := 0
var vp: SubViewport
var world: Node3D
var cam: Camera3D
var cur: Node3D
func _initialize() -> void:
	var only := ""
	for s in OS.get_cmdline_user_args():
		if s.begins_with("--only="): only = s.substr(7)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var base: Dictionary = {"head": "J_cherry", "body": "Rogue", "legs": "Rogue", "hat": "none", "face": "none", "back": "none", "weapon": "none", "offhand": "none", "outfit": 0, "hair": 0, "skin": 0}
	for cat in ["head", "body", "legs", "hat", "face", "back", "weapon", "offhand"]:
		if only != "" and only != cat: continue
		for o in ZtCC.options(cat):
			var id: String = String(o[0])
			if id == "none": continue
			var c: Dictionary = base.duplicate()
			c[cat] = id
			if cat == "head":
				var bodies: Array = ZtCC.options("body").map(func(x): return String(x[0]))
				c["body"] = id if bodies.has(id) else ("Farmer" if id.begins_with("Farmer") else "Rogue")
			if cat == "hat": c["head"] = "Knight" if id != "Clown_Hat" else "Clown"
			if cat == "face": c["head"] = "Knight"
			# [类别, id, 配置, 镜头方位角, 仰角, 距离, 看的高度]
			var cam_p: Array = {"head": [15.0, 4.0, 3.4, 1.55], "body": [15.0, 6.0, 3.6, 0.95], "legs": [20.0, -6.0, 2.0, 0.24],
				"hat": [20.0, 6.0, 3.0, 1.5], "face": [15.0, 4.0, 2.4, 1.35], "back": [160.0, 10.0, 4.4, 0.95]}.get(cat, [0.0, 0.0, 3.0, 0.0])
			jobs.append([cat, id, c, cam_p])
	# 推荐搭配：全身像（带武器）
	if only == "" or only == "preset":
		for i in ZtCC.PRESETS.size():
			jobs.append(["preset", str(i), (ZtCC.PRESETS[i][1] as Dictionary).duplicate(), [25.0, 8.0, 4.9, 0.95]])
	vp = SubViewport.new(); vp.size = Vector2i(SZ, SZ); vp.msaa_3d = Viewport.MSAA_4X; vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; vp.own_world_3d = true
	root.add_child(vp)
	world = Node3D.new(); vp.add_child(world)
	var env := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.58, 0.66, 0.94); e.ambient_light_energy = 0.40
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR; e.tonemap_exposure = 0.94
	env.environment = e; world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.transform = Transform3D(Basis.looking_at(Vector3(0.52, -0.80, -0.24).normalized(), Vector3.UP), Vector3.ZERO)
	world.add_child(sun)
	cam = Camera3D.new(); cam.fov = 30; world.add_child(cam)
func _next() -> bool:
	ji += 1
	if ji >= jobs.size(): return false
	var j: Array = jobs[ji]
	if cur != null: cur.queue_free()
	var cat: String = j[0]
	if cat == "weapon" or cat == "offhand":
		# 武器、盾单独画：读武器模型，按包围盒取景
		var file: String = ""
		for w in (ZtCC.WEAPONS if cat == "weapon" else ZtCC.OFFHANDS):
			if String(w[0]) == String(j[1]): file = String(w[2])
		cur = Node3D.new(); world.add_child(cur)
		var ps: PackedScene = load(ZtCC.WEAPON_DIR + file + ".glb")
		var wi: Node3D = ps.instantiate(); cur.add_child(wi)
		var sh: Shader = load(ZtCC.SHADER)
		var bb := AABB(); var f := true
		for mn in wi.find_children("*", "MeshInstance3D", true, false):
			ZtCC._toon(mn, sh, String(mn.name), {}, null, null, null)
			var ab: AABB = (mn as MeshInstance3D).global_transform * (mn as MeshInstance3D).get_aabb()
			bb = ab if f else bb.merge(ab); f = false
		# 斜着放，长条武器才放得进方框
		cur.rotation_degrees = Vector3(0, 0, -40.0 if cat == "weapon" else 0.0)
		var ctr: Vector3 = cur.transform * bb.get_center()
		var d: float = bb.size.length() * 1.55
		cam.look_at_from_position(ctr + Vector3(0.35, 0.25, 1.0).normalized() * d, ctr, Vector3.UP)
		return true
	cur = ZtCC.spawn_cfg(j[2]); world.add_child(cur)
	var ap: AnimationPlayer = cur.find_child("AnimationPlayer", true, false)
	if ap != null and ap.has_animation("idle"):
		ap.play("idle"); ap.seek(0.0, true); ap.pause()
	var top := 0.0
	for mn in cur.find_children("*", "MeshInstance3D", true, false):
		if mn.get_parent() is BoneAttachment3D: continue
		top = maxf(top, (mn as MeshInstance3D).get_aabb().end.y)
	cur.scale = Vector3.ONE * 1.85 / maxf(0.1, top)
	var p: Array = j[3]
	var az := deg_to_rad(float(p[0])); var el := deg_to_rad(float(p[1])); var d2 := float(p[2]); var lh := float(p[3])
	cam.look_at_from_position(Vector3(sin(az) * cos(el) * d2, lh + sin(el) * d2, cos(az) * cos(el) * d2), Vector3(0, lh, 0), Vector3.UP)
	return true
func _process(_dt: float) -> bool:
	n += 1
	if n == 1:
		return not _next()
	if n % 4 == 0:
		var j: Array = jobs[ji]
		vp.get_texture().get_image().save_png(ProjectSettings.globalize_path(OUT + String(j[0]) + "_" + String(j[1]) + ".png"))
		var more := _next()
		if not more: print("THUMBS ", jobs.size())
		return not more
	return false
