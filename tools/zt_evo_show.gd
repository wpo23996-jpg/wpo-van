extends SceneTree
# 进化鼠配件核对：每种进化鼠渲染侧面和斜前方两张，拼在 /tmp/evo_show/ 下
# 用法：VK_ICD_FILENAMES=... xvfb-run godot --script res://tools/zt_evo_show.gd -- [--kinds=lid,dig] [--anim=walk --at=0.3]
const EVO = preload("res://scripts/zt_rat_evo.gd")
var kinds: Array = EVO.ORDER.duplicate()
var anim_name: String = "idle"
var anim_at: float = 0.0
var step: int = 0
var cam: Camera3D
var holder: Node3D
var out: String = "/tmp/evo_show"

func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--kinds="):
			kinds = Array(a.substr(8).split(","))
		elif a.begins_with("--anim="):
			anim_name = a.substr(7)
		elif a.begins_with("--at="):
			anim_at = float(a.substr(5))
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(480, 480)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.80, 0.85, 0.93)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.58, 0.66, 0.94)
	e.ambient_light_energy = 0.8
	e.tonemap_exposure = 0.94
	env.environment = e
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	sun.light_energy = 1.2
	root.add_child(sun)
	cam = Camera3D.new()
	cam.fov = 26.0
	root.add_child(cam)
	cam.current = true

func _process(_dt: float) -> bool:
	# 每种老鼠 7 帧：0 摆模型，1/3/5 摆镜头，2/4/6 拍照（渲染要晚一帧）
	for c in root.get_children():
		# 自动加载的过场层（ZtFade 等）会盖住画面：渲染工具里直接拿掉
		if c != holder and c != cam and not (c is WorldEnvironment) and not (c is DirectionalLight3D):
			c.queue_free()
	var ki: int = step / 7
	var sub: int = step % 7
	if ki >= kinds.size():
		return true
	var kind: String = kinds[ki]
	if sub == 0:
		if holder != null:
			holder.queue_free()
		holder = Node3D.new()
		root.add_child(holder)
		var m: Node3D = load("res://assets/zt/c3_rat_v2.glb").instantiate()
		holder.add_child(m)
		var top: float = 0.0
		for n in m.find_children("*", "MeshInstance3D", true, false):
			var bx: AABB = (n as MeshInstance3D).get_aabb()
			top = maxf(top, bx.position.y + bx.size.y)
		m.scale = Vector3.ONE / maxf(top, 0.01)
		if kind == "cocoon":
			var c: Node3D = load("res://assets/zt/evo/evo_cocoon.glb").instantiate()
			holder.add_child(c)
			c.scale = Vector3.ONE * 1.6 / 0.8
			c.position.y = 0.98
		elif kind != "plain":
			EVO.dress(m, kind)
		var ap: AnimationPlayer = m.find_child("AnimationPlayer", true, false)
		if ap != null and ap.has_animation(anim_name):
			ap.play(anim_name)
			ap.seek(anim_at * ap.get_animation(anim_name).length, true)
			ap.pause()
	var views: Array = [Vector3(4.2, 0.9, 0.0), Vector3(2.6, 1.8, 3.2), Vector3(0.0, 4.0, 3.0)]
	if sub == 1 or sub == 3 or sub == 5:
		cam.look_at_from_position(views[(sub - 1) / 2], Vector3(0, 0.5, 0.3))
	elif sub == 2 or sub == 4 or sub == 6:
		root.get_texture().get_image().save_png(out + "/%s_%d.png" % [kind, (sub - 2) / 2])
	step += 1
	return false
