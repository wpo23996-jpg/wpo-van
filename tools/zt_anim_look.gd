extends SceneTree
# 动作逐帧核对：一个角色的某段动作按几个时间点各拍一张，横排存成一张图
# godot --script res://tools/zt_anim_look.gd -- --model=res://...glb 或 --hero=res://.../hero.json --anim=cheer --times=0.2,0.8,1.4 --out=/tmp/x.png [--sad] [--az=-14]
const ZtHeroC = preload("res://assets/zt/heroes/zt_hero.gd")
var a := {}
var step := 0
var times: Array = []
var shots: Array = []
var inst: Node3D
var ap: AnimationPlayer

func _process(_dt: float) -> bool:
	if step == 0:
		for c in root.get_children():
			c.queue_free()
		for s in OS.get_cmdline_user_args():
			var kv := s.split("=", true, 1)
			a[kv[0].substr(2)] = kv[1] if kv.size() == 2 else "1"
		for t in String(a.get("times", "0.5")).split(","):
			times.append(float(t))
		var env := WorldEnvironment.new()
		var e := Environment.new()
		e.background_mode = Environment.BG_COLOR
		e.background_color = Color(0.20, 0.42, 0.88)
		e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		e.ambient_light_color = Color(0.58, 0.66, 0.94)
		e.ambient_light_energy = 0.85
		env.environment = e
		root.add_child(env)
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-42.0, -28.0, 0.0)
		sun.light_energy = 1.15
		root.add_child(sun)
		if a.has("hero"):
			var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(a["hero"]))
			j["_path"] = a["hero"]
			inst = ZtHeroC.spawn(j)
		else:
			inst = load(a["model"]).instantiate()
		root.add_child(inst)
		var top: float = 0.0
		for n in inst.find_children("*", "MeshInstance3D", true, false):
			var bx: AABB = (n as MeshInstance3D).get_aabb()
			top = maxf(top, bx.position.y + bx.size.y)
		inst.rotation.y = deg_to_rad(float(a.get("az", "-14")))
		ap = inst.find_child("AnimationPlayer", true, false)
		if a.has("sad"):
			var sk: Skeleton3D = inst.find_children("*", "Skeleton3D", true, false)[0]
			var m = load("res://scripts/zt_sad_pose.gd").new()
			m.ref = inst
			sk.add_child(m)
		var cam := Camera3D.new()
		cam.fov = 30.0
		root.add_child(cam)
		cam.look_at_from_position(Vector3(0, 1.1, 5.4), Vector3(0, 1.0, 0))
		var h: float = 2.0
		inst.scale *= 1.0
		print("ZTLOOK anims=", ap.get_animation_list() if ap else [])
	elif step >= 2 and (step - 2) / 3 < times.size():
		var i: int = (step - 2) / 3
		var sub: int = (step - 2) % 3
		if sub == 0 and ap != null and ap.has_animation(a.get("anim", "idle")):
			ap.play(a.get("anim", "idle"))
			ap.seek(float(times[i]), true)
			ap.pause()
		elif sub == 2:
			shots.append(root.get_texture().get_image())
	elif step >= 2:
		var w: int = shots[0].get_width()
		var hh: int = shots[0].get_height()
		var out := Image.create(w * shots.size(), hh, false, shots[0].get_format())
		for k in shots.size():
			out.blit_rect(shots[k], Rect2i(0, 0, w, hh), Vector2i(w * k, 0))
		out.save_png(a.get("out", "/tmp/anim_look.png"))
		return true
	step += 1
	return false
