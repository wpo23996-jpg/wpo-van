extends SceneTree
# 大锅换规则：把食材的 3D 模型（项目里已有的正式素材）渲染成 256×256 透明底图标，放到 assets/zt/ui/brew/ing_<名>.png。
# 这些是临时图标（用户出了正式 Gemini 图标就直接覆盖同名文件）。要有画面：
#   xvfb-run -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --script res://tools/brew_art/render_icons.gd
const K = preload("res://scripts/pvp/zt_brew_k.gd")
var MODELS: Array = []   # 和 scripts/zt_brew.gd 的 ING_MODEL 一致（那个脚本要 ZtLang，--script 模式里加载不了）
var vp: SubViewport
var holder: Node3D
var i: int = 1
var wait: int = 0

func _initialize() -> void:
	var src: String = FileAccess.get_file_as_string("res://scripts/zt_brew.gd")
	var line: String = src.substr(src.find("const ING_MODEL"))
	line = line.substr(line.find("["), line.find("]") - line.find("[") + 1)
	MODELS = str_to_var(line)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--models="):
			MODELS = [""] + Array(a.substr(9).split(","))
	DirAccess.make_dir_recursive_absolute("res://assets/zt/ui/brew")
	vp = SubViewport.new()
	vp.size = Vector2i(256, 256)
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.msaa_3d = Viewport.MSAA_4X
	root.add_child(vp)
	var cam := Camera3D.new()
	cam.fov = 30
	cam.transform = Transform3D(Basis(), Vector3(0, 1.1, 2.4)).looking_at(Vector3(0, 0.4, 0), Vector3.UP)
	vp.add_child(cam)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	sun.light_energy = 1.25
	vp.add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_CLEAR_COLOR
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.75, 0.78, 0.9)
	env.environment.ambient_light_energy = 0.9
	vp.add_child(env)
	_load(i)

func _load(k: int) -> void:
	if holder != null:
		holder.queue_free()
	holder = Node3D.new()
	vp.add_child(holder)
	if String(MODELS[k]).ends_with(".png") or String(MODELS[k]) == "":
		wait = 100   # 2D 图标直接复制（见缺图清单），这里跳过
		return
	var ps: PackedScene = load("res://assets/zt/" + String(MODELS[k]))
	var m: Node3D = ps.instantiate()
	holder.add_child(m)
	var box := AABB()
	var first := true
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		var bb: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb() if (mi as Node3D).is_inside_tree() else (mi as MeshInstance3D).get_aabb()
		box = bb if first else box.merge(bb)
		first = false
	var s: float = 0.85 / maxf(box.size.x, maxf(box.size.y, box.size.z))
	m.scale = Vector3.ONE * s
	m.position = -box.get_center() * s + Vector3(0, 0.4, 0)
	holder.rotation_degrees = Vector3(0, 25, 0)
	if k == 3 and String(MODELS[k]).contains("honey_jar"):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(1.0, 0.68, 0.12)
		mat.roughness = 0.25
		for mi in m.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).material_override = mat
	wait = 0

func _process(_dt: float) -> bool:
	wait += 1
	if wait < 8:
		return false
	if wait >= 100:
		i += 1
		if i >= MODELS.size():
			return true
		_load(i)
		return false
	var img: Image = vp.get_texture().get_image()
	var p: String = ("res://assets/zt/ui/brew/ing_%s.png" % String(K.ING[i])) if MODELS.size() == K.ING.size() and not OS.get_cmdline_user_args().has("--try") else "/tmp/try_%d.png" % i
	img.save_png(ProjectSettings.globalize_path(p))
	print("BREW_ICON ", p)
	i += 1
	if i >= MODELS.size():
		return true
	_load(i)
	return false
