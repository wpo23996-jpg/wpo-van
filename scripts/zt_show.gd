extends Node3D
# Motion check for the four rigged characters: walk toward the camera, walk past side-on, attack, fall.
const M: String = "res://assets/kitchen/m/"
# model, ground covered per walk cycle (model units), world scale
const L: Array = [["zt_chef.glb", 0.5, 0.62], ["zt_rat.glb", 1.021, 0.5], ["zt_cheese.glb", 0.353, 0.62], ["zt_king.glb", 0.481, 0.85]]
var units: Array = []
var t: float = 0.0
var phase: int = -1


func _ready() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.95, 0.66, 0.4)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(1.0, 0.95, 0.9)
	e.ambient_light_energy = 0.75
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52.0, 32.0, 0.0)
	sun.shadow_enabled = true
	add_child(sun)
	var g := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60.0, 60.0)
	g.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.86, 0.52, 0.3)
	g.material_override = gm
	add_child(g)
	var cam := Camera3D.new()
	cam.fov = 34.0
	add_child(cam)
	cam.position = Vector3(0.0, 1.5, 6.2)
	cam.rotation_degrees = Vector3(-6.0, 0.0, 0.0)
	cam.current = true
	for i in L.size():
		var inst: Node3D = load(M + String(L[i][0])).instantiate()
		add_child(inst)
		inst.scale = Vector3.ONE * float(L[i][2])
		var anim: AnimationPlayer = inst.find_child("AnimationPlayer", true, false)
		var wl: float = 1.0
		if anim != null:
			for an in anim.get_animation_list():
				anim.get_animation(an).loop_mode = Animation.LOOP_NONE if an == "die" else Animation.LOOP_LINEAR
			if anim.has_animation("walk"):
				wl = anim.get_animation("walk").length
			print("SHOW ", L[i][0], " anims ", anim.get_animation_list())
		else:
			print("SHOW ", L[i][0], " has no AnimationPlayer")
		units.append({"inst": inst, "anim": anim, "x": (float(i) - 1.5) * 1.75, "v": float(L[i][1]) * float(L[i][2]) / wl})


func _set_phase(p: int) -> void:
	phase = p
	for i in units.size():
		var u: Dictionary = units[i]
		var inst: Node3D = u["inst"]
		var an: String = "walk"
		if p == 2:
			an = "attack"
		elif p == 3:
			an = "die"
		if p == 1:
			inst.rotation.y = PI * 0.5
			inst.position = Vector3(-3.4 + float(i) * 1.7, 0.0, 1.5 - float(i) * 1.3)
		else:
			inst.rotation.y = 0.0
			inst.position = Vector3(u["x"], 0.0, 0.0)
		if u["anim"] != null and u["anim"].has_animation(an):
			u["anim"].play(an, 0.15)


func _process(dt: float) -> void:
	t += dt
	var p: int = 0
	if t > 26.0:
		p = 3
	elif t > 19.0:
		p = 2
	elif t > 7.0:
		p = 1
	if p != phase:
		_set_phase(p)
	if phase == 1:
		for u in units:
			var inst: Node3D = u["inst"]
			inst.position.x += float(u["v"]) * dt
			if inst.position.x > 4.0:
				inst.position.x = -4.0
