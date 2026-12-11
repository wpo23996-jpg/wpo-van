extends SceneTree
# 把一组模型排成一张对照图（3/4 俯视，统一高度），看现成素材长什么样
#   godot --path . --script res://tools/zt_model_sheet.gd -- --out=/tmp/sheet.png res://a.glb res://b.glb ...
var files: Array = []
var out: String = "/tmp/sheet.png"
var n: int = 0

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		else:
			files.append(a)
	var root := Node3D.new()
	get_root().add_child(root)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(1, 1, 1)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.58, 0.66, 0.94)
	e.tonemap_exposure = 0.94
	env.environment = e
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -35, 0)
	root.add_child(sun)
	var cols: int = 6
	for i in files.size():
		var ps: PackedScene = load(files[i])
		if ps == null:
			continue
		var m: Node3D = ps.instantiate()
		var h := Node3D.new()
		root.add_child(h)
		h.add_child(m)
		var ab := _aabb(m, Transform3D.IDENTITY)
		var s: float = 1.6 / maxf(maxf(ab.size.x, ab.size.z), ab.size.y)
		m.scale = Vector3.ONE * s
		m.position = -Vector3(ab.get_center().x, ab.position.y, ab.get_center().z) * s
		h.position = Vector3(float(i % cols) * 2.4, 0, float(i / cols) * 2.6)
		var l := Label3D.new()
		l.text = String(files[i]).get_file().get_basename()
		l.modulate = Color(0, 0, 0)
		l.font_size = 40
		l.pixel_size = 0.006
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.position = h.position + Vector3(0, -0.15, 1.0)
		root.add_child(l)
	var cam := Camera3D.new()
	root.add_child(cam)
	var rows: int = int(ceil(float(files.size()) / cols))
	var c := Vector3((cols - 1) * 1.2, 0, (rows - 1) * 1.3)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = maxf(rows * 2.8, 8.0)
	cam.look_at_from_position(c + Vector3(0, 10, 7), c, Vector3.UP)

func _aabb(n: Node, t: Transform3D) -> AABB:
	var r := AABB()
	var first := true
	var tt: Transform3D = t
	if n is Node3D:
		tt = t * (n as Node3D).transform
	if n is VisualInstance3D:
		var b: AABB = tt * (n as VisualInstance3D).get_aabb()
		r = b
		first = false
	for ch in n.get_children():
		var cb := _aabb(ch, tt)
		if cb.size != Vector3.ZERO:
			r = cb if first else r.merge(cb)
			first = false
	return r

func _process(_d: float) -> bool:
	n += 1
	for ch in get_root().get_children():
		if ch is CanvasLayer:
			(ch as CanvasLayer).visible = false
		elif ch is CanvasItem:
			(ch as CanvasItem).visible = false
	if n == 8:
		get_root().get_texture().get_image().save_png(out)
		return true
	return false
