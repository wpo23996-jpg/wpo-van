extends SceneTree
# 捏角色预览渲染（试做）：--cfg=JSON 或 --preset=N，--anim= --t= --az= --el= --dist= --h= --out= --size=WxH
# 用战斗场景同款灯光（环境光浅蓝紫、主光方向同战斗），角色按 1.85 米归一化
var a := {}
var n := 0
var inst: Node3D
var vp: SubViewport
func _initialize() -> void:
	for s in OS.get_cmdline_user_args():
		var kv := s.split("=", true, 1)
		if kv.size() == 2: a[kv[0].substr(2)] = kv[1]
	var cfg: Dictionary = ZtCC.default_cfg()
	if a.has("cfg"):
		var j = JSON.parse_string(a["cfg"])
		if j is Dictionary:
			for k in j: cfg[k] = j[k]
	# 画在自己的 SubViewport 里，避开自动加载的过场层盖住画面
	var sz: PackedStringArray = a.get("size", "700x900").split("x")
	vp = SubViewport.new(); vp.size = Vector2i(int(sz[0]), int(sz[1])); vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; vp.own_world_3d = true
	root.add_child(vp)
	var world := Node3D.new(); vp.add_child(world)
	inst = ZtCC.spawn_cfg(cfg)
	world.add_child(inst)
	var hb := AABB(); var first := true
	for mn in inst.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = mn
		if mi.get_parent() is BoneAttachment3D: continue
		var ab: AABB = mi.global_transform * mi.mesh.get_aabb()
		hb = ab if first else hb.merge(ab); first = false
	var sc: float = 1.85 / maxf(0.01, hb.size.y)
	inst.scale = Vector3.ONE * sc
	inst.position.y = -hb.position.y * sc
	inst.rotation.y = deg_to_rad(float(a.get("yaw", "0")))
	var env := WorldEnvironment.new(); var e := Environment.new()
	var bg: PackedStringArray = a.get("bg", "0.86,0.9,0.98").split(",")
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(float(bg[0]), float(bg[1]), float(bg[2]))
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.58, 0.66, 0.94); e.ambient_light_energy = 0.40
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR; e.tonemap_exposure = 0.94
	e.adjustment_enabled = true; e.adjustment_saturation = 1.22; e.adjustment_contrast = 1.06
	env.environment = e; world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.transform = Transform3D(Basis.looking_at(Vector3(0.52, -0.80, -0.24).normalized(), Vector3.UP), Vector3.ZERO)
	sun.light_color = Color(1.0, 0.93, 0.82); sun.light_energy = 1.02; sun.shadow_enabled = true; sun.shadow_opacity = 0.62
	world.add_child(sun)
	var fl := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(12, 12); fl.mesh = pm
	var fm := StandardMaterial3D.new(); fm.albedo_color = Color(0.93, 0.86, 0.74) * 0.78; fl.material_override = fm; world.add_child(fl)
	var cam := Camera3D.new(); cam.fov = float(a.get("fov", "26")); world.add_child(cam)
	var az := deg_to_rad(float(a.get("az", "0"))); var el := deg_to_rad(float(a.get("el", "8"))); var d := float(a.get("dist", "5.2")); var lh := float(a.get("h", "0.95"))
	cam.look_at_from_position(Vector3(sin(az) * cos(el) * d, lh + sin(el) * d, cos(az) * cos(el) * d), Vector3(0, lh, 0), Vector3.UP)
	var ap: AnimationPlayer = inst.find_child("AnimationPlayer", true, false)
	if ap != null:
		ap.play(a.get("anim", "lobby_idle")); ap.seek(float(a.get("t", "0")), true); ap.pause()
func _process(_dt: float) -> bool:
	n += 1
	if n == 6:
		vp.get_texture().get_image().save_png(a["out"])
		return true
	return false
