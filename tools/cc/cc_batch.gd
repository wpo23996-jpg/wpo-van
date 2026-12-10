extends SceneTree
# 批量预览渲染（试做捏角色）：--list=文件，每行 "输出.png|配置JSON|anim|t|az|el|dist|h"，一个进程里依次画完
var jobs: Array = []
var ji := -1
var n := 0
var vp: SubViewport
var world: Node3D
var cam: Camera3D
var inst: Node3D
var size := Vector2i(360, 420)
func _initialize() -> void:
	var list := ""
	for s in OS.get_cmdline_user_args():
		if s.begins_with("--list="): list = s.substr(7)
		if s.begins_with("--size="):
			var p := s.substr(7).split("x"); size = Vector2i(int(p[0]), int(p[1]))
	for ln in FileAccess.get_file_as_string(list).split("\n"):
		if ln.strip_edges() != "": jobs.append(ln.split("|"))
	vp = SubViewport.new(); vp.size = size; vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; vp.own_world_3d = true
	root.add_child(vp)
	world = Node3D.new(); vp.add_child(world)
	var env := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.86, 0.9, 0.98)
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
	cam = Camera3D.new(); cam.fov = 26; world.add_child(cam)
func _next() -> bool:
	ji += 1
	if ji >= jobs.size(): return false
	var j: Array = jobs[ji]
	if inst != null: inst.queue_free()
	var cfg: Dictionary = ZtCC.default_cfg()
	var c = JSON.parse_string(j[1])
	if c is Dictionary:
		for k in c: cfg[k] = c[k]
	inst = ZtCC.spawn_cfg(cfg)
	world.add_child(inst)
	var top := 0.0
	for mn in inst.find_children("*", "MeshInstance3D", true, false):
		if mn.get_parent() is BoneAttachment3D: continue
		top = maxf(top, (mn as MeshInstance3D).get_aabb().end.y)
	inst.scale = Vector3.ONE * 1.85 / maxf(0.1, top)
	var ap: AnimationPlayer = inst.find_child("AnimationPlayer", true, false)
	var an: String = j[2] if j.size() > 2 and j[2] != "" else "lobby_idle"
	if ap != null and ap.has_animation(an):
		ap.play(an); ap.seek(float(j[3]) if j.size() > 3 else 0.0, true); ap.pause()
	var az := deg_to_rad(float(j[4]) if j.size() > 4 else 0.0); var el := deg_to_rad(float(j[5]) if j.size() > 5 else 8.0)
	var d := float(j[6]) if j.size() > 6 else 5.2; var lh := float(j[7]) if j.size() > 7 else 0.95
	cam.look_at_from_position(Vector3(sin(az) * cos(el) * d, lh + sin(el) * d, cos(az) * cos(el) * d), Vector3(0, lh, 0), Vector3.UP)
	return true
func _process(_dt: float) -> bool:
	n += 1
	if n == 1:
		return not _next()
	if n % 4 == 0:
		vp.get_texture().get_image().save_png(String(jobs[ji][0]))
		return not _next()
	return false
