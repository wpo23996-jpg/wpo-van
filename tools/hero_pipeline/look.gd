extends SceneTree
# 角色外观对比渲染：--glb= --out= --anim= --t= --az= --el= --dist= --h= --mode=unlit|std|toon --bg=r,g,b --size
var a := {}
var n := 0
var root3: Node3D
func _initialize() -> void:
	for s in OS.get_cmdline_user_args():
		var kv := s.split("=", true, 1)
		if kv.size() == 2: a[kv[0].substr(2)] = kv[1]
	var doc := GLTFDocument.new(); var st := GLTFState.new()
	doc.append_from_file(a["glb"], st)
	root3 = doc.generate_scene(st)
	var world := Node3D.new(); root.add_child(world); world.add_child(root3)
	var mode: String = a.get("mode", "std")
	if mode != "std":
		var look = load("res://tools/hero_pipeline/hero_look.gd").new()
		look.apply(root3, mode, a.get("params", ""))
	var env := WorldEnvironment.new(); var e := Environment.new()
	var bg: PackedStringArray = a.get("bg", "1,1,1").split(",")
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(float(bg[0]), float(bg[1]), float(bg[2]))
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.85, 0.87, 0.95); e.ambient_light_energy = float(a.get("amb", "0.55"))
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.environment = e; world.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(float(a.get("sunx", "-40")), float(a.get("suny", "25")), 0); sun.light_energy = float(a.get("sun", "1.0")); sun.shadow_enabled = a.get("shadow", "0") == "1"; world.add_child(sun)
	if a.get("light", "") == "game":
		# 照搬战斗场景（奶酪争霸 3D，Mobile 渲染）的灯光和环境
		e.ambient_light_color = Color(0.58, 0.66, 0.94); e.ambient_light_energy = 0.40
		e.tonemap_mode = Environment.TONE_MAPPER_LINEAR; e.tonemap_exposure = 0.94
		e.adjustment_enabled = true; e.adjustment_saturation = 1.22; e.adjustment_contrast = 1.06
		sun.transform = Transform3D(Basis.looking_at(Vector3(0.52, -0.80, -0.24).normalized(), Vector3.UP), Vector3.ZERO)
		sun.light_color = Color(1.0, 0.93, 0.82); sun.light_energy = 1.02; sun.shadow_enabled = true; sun.shadow_opacity = 0.62; sun.shadow_blur = 2.4
		if a.has("floor"):
			var fl := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(10, 10); fl.mesh = pm
			var fm := StandardMaterial3D.new(); fm.albedo_color = Color(0.93, 0.86, 0.74) * 0.78; fl.material_override = fm; world.add_child(fl)
	var cam := Camera3D.new(); cam.fov = float(a.get("fov", "22")); world.add_child(cam)
	if a.has("ortho"):
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = float(a["ortho"])
	var az := deg_to_rad(float(a.get("az", "0"))); var el := deg_to_rad(float(a.get("el", "0"))); var d := float(a.get("dist", "3.2")); var lh := float(a.get("h", "0.5"))
	cam.look_at_from_position(Vector3(sin(az) * cos(el) * d, lh + sin(el) * d, cos(az) * cos(el) * d), Vector3(0, lh, 0), Vector3.UP)
	var aps := root3.find_children("*", "AnimationPlayer", true, false)
	if aps.size() > 0 and a.has("anim"):
		var ap: AnimationPlayer = aps[0]
		ap.play(a["anim"]); ap.seek(float(a.get("t", "0")), true); ap.pause()
func _process(_dt: float) -> bool:
	n += 1
	if n == 4:
		root.get_texture().get_image().save_png(a["out"])
		return true
	return false
