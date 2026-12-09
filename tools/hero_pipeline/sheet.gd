extends SceneTree
# 渲染 GLB 指定动作的若干帧：--glb= --out= --anims=a,b --frames=N --az=度 --el=度 --dist= --h=看点高 --size=
var path := ""; var out := "/tmp/view/sheet"; var anims: PackedStringArray = []; var frames := 6
var az := 35.0; var el := 12.0; var dist := 2.6; var lh := 0.5
var root3: Node3D; var ap: AnimationPlayer; var cam: Camera3D; var plan: Array = []; var n := 0
var hide: PackedStringArray = []
func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		if kv.size() < 2: continue
		match kv[0]:
			"--glb": path = kv[1]
			"--out": out = kv[1]
			"--anims": anims = kv[1].split(",")
			"--frames": frames = int(kv[1])
			"--az": az = float(kv[1])
			"--el": el = float(kv[1])
			"--dist": dist = float(kv[1])
			"--h": lh = float(kv[1])
			"--hide": hide = kv[1].split(",")
	DirAccess.make_dir_recursive_absolute(out)
	var doc := GLTFDocument.new(); var st := GLTFState.new()
	print("SHEET err=", doc.append_from_file(path, st))
	root3 = doc.generate_scene(st)
	var world := Node3D.new(); root.add_child(world); world.add_child(root3)
	for h in hide:
		for nd in root3.find_children(h, "", true, false): (nd as Node3D).visible = false
	var env := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.85, 0.88, 0.94)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.7, 0.72, 0.8); e.ambient_light_energy = 0.7
	env.environment = e; world.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-50, 30, 0); sun.light_energy = 1.0; sun.shadow_enabled = true; world.add_child(sun)
	var fl := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(8, 8); fl.mesh = pm
	var fm := StandardMaterial3D.new(); fm.albedo_color = Color(0.75, 0.77, 0.82); fl.material_override = fm; world.add_child(fl)
	cam = Camera3D.new(); cam.fov = 34; world.add_child(cam)
	var aps := root3.find_children("*", "AnimationPlayer", true, false)
	if aps.size() > 0: ap = aps[0]
	if ap: print("SHEET anims ", ap.get_animation_list())
	if anims.is_empty() and ap: anims = ap.get_animation_list()
	for an in anims:
		for k in frames: plan.append([an, float(k) / float(frames)])
	var a := deg_to_rad(az); var e2 := deg_to_rad(el)
	cam.look_at_from_position(Vector3(sin(a) * cos(e2) * dist, lh + sin(e2) * dist, cos(a) * cos(e2) * dist), Vector3(0, lh, 0), Vector3.UP)
func _process(_dt: float) -> bool:
	n += 1
	if n < 3: return false
	var i := (n - 3) / 2
	if i >= plan.size(): return true
	var p: Array = plan[i]
	if (n - 3) % 2 == 0:
		if ap and ap.has_animation(p[0]):
			ap.play(p[0]); ap.seek(ap.get_animation(p[0]).length * float(p[1]), true); ap.pause()
	else:
		root.get_texture().get_image().save_png(out.path_join("%s__%03d.png" % [p[0], int(round(float(p[1]) * 1000))]))
	return false
