extends Node3D
# Real-3D battle stage on the painted map: rats march in, towers aim and fire, cats and the chef
# hold the road. Characters are textured models with skeletons and motion-capture clips
# (walk / attack / die). This is the test bed for moving the whole game onto a 3D stage.
const G = preload("res://scripts/game.gd")
const M: String = "res://assets/kitchen/m/"
# model, world scale, ground per walk cycle (model units), x offset of the feet, pace, body radius, health, hit strength
const KINDS: Dictionary = {
	"grunt": ["rat_walk.glb", 0.365, 1.465, 0.115, 0.55, 0.2, 14.0, 1.0],
	"shield": ["shield_walk.glb", 0.40, 0.922, 0.0, 0.42, 0.24, 30.0, 1.5],
	"fat": ["fat_walk.glb", 0.52, 0.535, 0.0, 0.25, 0.36, 55.0, 3.0],
	"bomber": ["bomber_walk.glb", 0.3, 0.916, 0.0, 0.62, 0.17, 9.0, 1.0],
	"king": ["king_walk.glb", 0.62, 0.473, 0.0, 0.2, 0.42, 260.0, 6.0],
	"cat": ["cat_walk.glb", 0.365, 0.627, 0.0, 0.5, 0.18, 40.0, 2.0],
	"chef": ["chef_walk.glb", 0.47, 0.553, 0.0, 0.55, 0.22, 120.0, 4.0],
}
# model, scale, range, seconds between shots, shot colour, turns to aim, damage, splash radius
const TOWERS: Dictionary = {
	"chili": ["tw_chili.glb", 0.95, 2.6, 0.32, Color(1.0, 0.55, 0.15), true, 0.45, 0.0],
	"meat": ["tw_meat.glb", 0.95, 3.6, 1.9, Color(0.55, 0.25, 0.15), true, 3.0, 0.7],
	"cook": ["tw_cook.glb", 0.9, 2.1, 1.6, Color(0.95, 0.97, 1.0), false, 0.5, 2.1],
	"pepper": ["tw_pepper.glb", 0.95, 4.0, 1.5, Color(0.2, 0.18, 0.16), true, 4.0, 0.0],
	"house": ["tw_house.glb", 1.0, 0.0, 0.0, Color(1, 1, 1), false, 0.0, 0.0],
	"pop": ["tw_pop.glb", 1.0, 30.0, 5.5, Color(1.0, 0.95, 0.7), true, 5.0, 1.1],
}
var elev: float = deg_to_rad(52.0)
var s: float = 19.2 / 1672.0
var zs: float = 1.0
var lean: float = 38.0
var lanes: Array = []
var foes: Array = []
var allies: Array = []
var towers: Array = []
var shots: Array = []
var puffs: Array = []
var prints: Array = []
var cam: Camera3D
var frame: int = 0
var clock: float = 0.0
var spawn_t: float = 0.5
var spawn_i: int = 0
var king_out: bool = false
var tgt: Vector3
var csize: float = 10.8
var toon: Shader
var bar_sh: Shader
var puff_mesh: SphereMesh
var bar_mesh: QuadMesh
var kills: int = 0
var hud: Dictionary = {}


func _ready() -> void:
	zs = 1.0 / sin(elev)
	for ln in G.K_LANES:
		var pts: Array = []
		for p in ln:
			pts.append(Vector3(p.x * s, 0.0, p.y * s * zs))
		lanes.append(pts)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.1, 0.07, 0.05)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.9, 0.95, 1.0)
	env.ambient_light_energy = 0.36
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	add_child(sun)
	sun.position = Vector3(-7, 10, -5)
	sun.look_at(Vector3.ZERO, Vector3.UP)
	sun.light_color = Color(1.0, 0.97, 0.93)
	sun.light_energy = 1.0
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 50.0
	sun.shadow_blur = 1.5
	# the painted map keeps its own colours; the sun only adds shadows on top
	var gs := Shader.new()
	gs.code = """shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap;
void fragment() { vec3 c = texture(tex, UV).rgb; ALBEDO = c; EMISSION = c * 0.5; ROUGHNESS = 1.0; }
void light() { DIFFUSE_LIGHT += vec3(0.36) * ATTENUATION; }
"""
	var gm := ShaderMaterial.new()
	gm.shader = gs
	gm.set_shader_parameter("tex", load("res://assets/kitchen/map1.png"))
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(19.2, 10.8 * zs)
	ground.mesh = pm
	ground.material_override = gm
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ground.position = Vector3(9.6, 0.0, 5.4 * zs)
	add_child(ground)
	# characters and towers: soft cartoon light with a fill from the camera side so faces always read
	toon = Shader.new()
	toon.code = """shader_type spatial;
render_mode specular_disabled;
uniform vec3 tint = vec3(1.0);
uniform float flash = 0.0;
uniform sampler2D tex : source_color, filter_linear_mipmap;
void fragment() {
	vec3 c = texture(tex, UV).rgb * 1.25 * tint;
	ALBEDO = c;
	ROUGHNESS = 1.0;
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = pow(1.0 - ndv, 3.0);
	EMISSION = c * (0.34 + 0.2 * ndv + rim * 0.12) + vec3(flash);
}
void light() {
	float band = smoothstep(-0.35, 0.75, dot(NORMAL, LIGHT));
	DIFFUSE_LIGHT += vec3(0.36, 0.345, 0.32) * band * mix(0.4, 1.0, ATTENUATION);
}
"""
	bar_sh = Shader.new()
	bar_sh.code = """shader_type spatial;
render_mode unshaded, depth_test_disabled, cull_disabled;
uniform float frac = 1.0;
uniform vec3 col = vec3(0.3, 0.85, 0.3);
void vertex() { MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]); }
void fragment() {
	float edge = step(0.06, UV.x) * step(UV.x, 0.94) * step(0.2, UV.y) * step(UV.y, 0.8);
	vec3 c = mix(vec3(0.08, 0.06, 0.05), UV.x < 0.06 + 0.88 * frac ? col : vec3(0.25, 0.2, 0.18), edge);
	ALBEDO = c;
}
"""
	puff_mesh = SphereMesh.new()
	puff_mesh.radius = 0.03
	puff_mesh.height = 0.06
	puff_mesh.radial_segments = 8
	puff_mesh.rings = 4
	bar_mesh = QuadMesh.new()
	bar_mesh.size = Vector2(0.44, 0.07)
	# towers on the build spots
	var plan: Array = ["", "meat", "house", "pepper", "cook", "chili", "", "meat", "", "chili", "pepper", "", "cook"]
	for i in plan.size():
		var sp: Vector2 = G.K_SPOTS[i]
		if plan[i] == "":
			continue
		_add_tower(plan[i], Vector3(sp.x * s, 0.0, sp.y * s * zs))
	var kc := Vector2(1160.0, 985.0) / 1920.0 * 1672.0
	_add_tower("pop", Vector3(kc.x * s, 0.0, kc.y * s * zs))
	# three cats hold the road by their guardhouse, the chef stands further down
	for i in 3:
		_add_ally("cat", at(1, 4.6 + i * 0.5) + Vector3(randf_range(-0.15, 0.15), 0, randf_range(-0.1, 0.1)))
	_add_ally("chef", at(0, 11.0))
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = csize
	cam.far = 200.0
	add_child(cam)
	tgt = Vector3(9.6, 0.0, 5.4 * zs)
	_place_cam()
	cam.make_current()
	_build_hud()
	print("STAGE3D ready lanes=%d towers=%d allies=%d" % [lanes.size(), towers.size(), allies.size()])


func _place_cam() -> void:
	cam.size = csize
	cam.position = tgt + Vector3(0.0, sin(elev), cos(elev)) * 25.0
	cam.look_at(tgt, Vector3.UP)


func skin(inst: Node3D, shade: Vector3 = Vector3.ONE) -> ShaderMaterial:
	var vm := ShaderMaterial.new()
	vm.shader = toon
	vm.set_shader_parameter("tint", shade)
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		var m0 = mi.mesh.surface_get_material(0) if mi.mesh != null and mi.mesh.get_surface_count() > 0 else null
		if m0 is BaseMaterial3D and m0.albedo_texture != null:
			vm.set_shader_parameter("tex", m0.albedo_texture)
		mi.material_override = vm
	return vm


func _add_tower(k: String, pos: Vector3) -> void:
	var td: Array = TOWERS[k]
	if not ResourceLoader.exists(M + td[0]):
		return
	var tilt := Node3D.new()
	add_child(tilt)
	tilt.position = pos
	tilt.rotation.x = -deg_to_rad(lean * 0.55)
	var root := Node3D.new()
	tilt.add_child(root)
	var inst: Node3D = load(M + td[0]).instantiate()
	root.add_child(inst)
	inst.scale = Vector3.ONE * td[1]
	skin(inst)
	towers.append({"k": k, "tilt": tilt, "root": root, "inst": inst, "td": td, "yaw": PI * 0.75, "cd": randf() * 1.0, "kick": 0.0})


func _unit(k: String) -> Dictionary:
	var kd: Array = KINDS[k]
	# characters lean back from the camera so their front and sides show, not just the top of the head
	var tilt := Node3D.new()
	add_child(tilt)
	tilt.rotation.x = -deg_to_rad(lean)
	var root := Node3D.new()
	tilt.add_child(root)
	var inst: Node3D = load(M + kd[0]).instantiate()
	root.add_child(inst)
	var sz: float = randf_range(0.92, 1.1) if k == "grunt" else 1.0
	var shade: float = randf_range(0.86, 1.1) if k == "grunt" else 1.0
	var vm: ShaderMaterial = skin(inst, Vector3(shade, shade, shade))
	# the models face +Z; turn them to face -Z over their own feet
	inst.rotation.y = PI
	inst.scale = Vector3.ONE * kd[1] * sz
	inst.position = Vector3(kd[3] * kd[1] * sz, 0.0, 0.0)
	var anim: AnimationPlayer = inst.find_child("AnimationPlayer", true, false)
	var lens: Dictionary = {}
	if anim != null:
		for an in anim.get_animation_list():
			lens[an] = anim.get_animation(an).length
			anim.get_animation(an).loop_mode = Animation.LOOP_NONE if an == "die" else Animation.LOOP_LINEAR
	var bm := ShaderMaterial.new()
	bm.shader = bar_sh
	var bar := MeshInstance3D.new()
	bar.mesh = bar_mesh
	bar.material_override = bm
	bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bar.position = Vector3(0, 1.7 * kd[1] * sz + 0.16, 0)
	bar.visible = false
	tilt.add_child(bar)
	var u: Dictionary = {"k": k, "tilt": tilt, "root": root, "inst": inst, "anim": anim, "lens": lens, "an": "", "mat": vm, "bar": bar, "barm": bm,
		"hp": kd[6], "max": kd[6], "rad": kd[5] * sz, "spd": kd[4], "cur": kd[4], "stride": kd[2] * kd[1] * sz, "yaw": 0.0, "pos": Vector3.ZERO, "dir": Vector3(0, 0, 1),
		"state": "walk", "t": 0.0, "lastph": 0.0, "hit": 0.0, "slow": 0.0, "swing": false, "foe": null}
	play(u, "walk")
	if anim != null and lens.has("walk"):
		anim.seek(randf() * lens["walk"], true)
	return u


func play(u: Dictionary, an: String) -> void:
	if u["anim"] == null or not u["lens"].has(an) or u["an"] == an:
		return
	u["anim"].play(an, 0.12)
	u["anim"].speed_scale = 1.0
	u["an"] = an


func _add_foe(k: String, lane: int) -> void:
	if not ResourceLoader.exists(M + KINDS[k][0]):
		return
	var u: Dictionary = _unit(k)
	u["lane"] = lane
	u["d"] = 0.0
	u["lat"] = randf_range(-0.22, 0.22)
	u["spd"] = KINDS[k][4] * randf_range(0.9, 1.1)
	u["tilt"].position = at(lane, 0.0)
	u["pos"] = u["tilt"].position
	foes.append(u)


func _add_ally(k: String, post: Vector3) -> void:
	if not ResourceLoader.exists(M + KINDS[k][0]):
		return
	var u: Dictionary = _unit(k)
	u["post"] = post
	u["pos"] = post
	u["tilt"].position = post
	u["state"] = "idle"
	u["barm"].set_shader_parameter("col", Vector3(0.3, 0.6, 1.0))
	allies.append(u)


func at(lane: int, d: float) -> Vector3:
	var pts: Array = lanes[lane]
	var acc: float = 0.0
	for i in pts.size() - 1:
		var seg: float = pts[i].distance_to(pts[i + 1])
		if acc + seg >= d:
			return pts[i].lerp(pts[i + 1], (d - acc) / maxf(seg, 0.0001))
		acc += seg
	return pts[pts.size() - 1]


func lane_len(lane: int) -> float:
	var pts: Array = lanes[lane]
	var acc: float = 0.0
	for i in pts.size() - 1:
		acc += pts[i].distance_to(pts[i + 1])
	return acc


func hurt(u: Dictionary, dmg: float) -> void:
	if u["state"] == "die":
		return
	u["hp"] -= dmg
	u["hit"] = 1.0
	u["bar"].visible = true
	u["barm"].set_shader_parameter("frac", clampf(u["hp"] / u["max"], 0.0, 1.0))
	if u["hp"] <= 0.0:
		u["state"] = "die"
		u["t"] = 0.0
		u["bar"].visible = false
		play(u, "die")
		kills += 1


func face(u: Dictionary, dir: Vector3, dt: float) -> void:
	if dir.length() < 0.001:
		return
	# never a flat profile: sideways walkers turn their face and chest part-way to the camera
	var fd: Vector3 = (dir + Vector3(0, 0, 0.2) * absf(dir.x)).normalized()
	u["yaw"] = lerp_angle(u["yaw"], atan2(-fd.x, -fd.z), minf(1.0, dt * 7.0))
	u["root"].rotation.y = u["yaw"]


func walk_anim(u: Dictionary, speed: float) -> void:
	play(u, "walk")
	if u["anim"] == null or not u["lens"].has("walk"):
		return
	# short legs would need a frantic cadence to cover the ground; cap it and accept a little glide
	u["anim"].speed_scale = clampf(speed / u["stride"] * u["lens"]["walk"], 0.0, 1.6)
	var ap: float = u["anim"].current_animation_position / u["lens"]["walk"]
	var side: Vector3 = Vector3(-u["dir"].z, 0, u["dir"].x)
	for st in [[0.15, -1.0], [0.65, 1.0]]:
		if u["lastph"] < st[0] and ap >= st[0] and speed > 0.05:
			_footfall(u["pos"] + side * st[1] * 0.055 + u["dir"] * 0.05, u["yaw"], 3)
	u["lastph"] = ap


func swing(u: Dictionary, target: Dictionary) -> void:
	# one punch per pass of the attack clip, landing a little past half way
	play(u, "attack")
	if u["anim"] == null or not u["lens"].has("attack"):
		return
	var ap: float = u["anim"].current_animation_position / u["lens"]["attack"]
	if ap > 0.5 and not u["swing"]:
		u["swing"] = true
		hurt(target, KINDS[u["k"]][7])
		_footfall(target["pos"] + Vector3(0, 0.25, 0), 0.0, 2)
	elif ap < 0.3:
		u["swing"] = false


func _process(dt: float) -> void:
	frame += 1
	clock += dt
	# rats keep coming on both roads; the king walks in once the fight is under way
	spawn_t -= dt
	if spawn_t <= 0.0:
		spawn_t = 1.25
		var seq: Array = ["grunt", "grunt", "shield", "grunt", "bomber", "grunt", "fat", "grunt", "bomber", "shield"]
		_add_foe(seq[spawn_i % seq.size()], spawn_i % lanes.size())
		spawn_i += 1
	if not king_out and clock > 12.0:
		king_out = true
		_add_foe("king", 0)
	# ---- allies: step out to the nearest rat near their post, fight it, walk back
	for a in allies:
		a["hit"] = maxf(0.0, a["hit"] - dt * 5.0)
		a["mat"].set_shader_parameter("flash", a["hit"] * 0.5)
		if a["state"] == "die":
			# knocked out: back on their feet after a rest
			a["t"] += dt
			a["foe"] = null
			if a["t"] > 7.0:
				a["hp"] = a["max"]
				a["state"] = "idle"
				a["an"] = ""
				play(a, "walk")
			continue
		var best: Variant = a["foe"]
		if best != null and (best["state"] == "die" or best["pos"].distance_to(a["post"]) > 1.7):
			best = null
		if best == null:
			for e in foes:
				if e["state"] != "die" and e["pos"].distance_to(a["post"]) < 1.3 and (best == null or e["pos"].distance_to(a["pos"]) < best["pos"].distance_to(a["pos"])):
					best = e
		a["foe"] = best
		var goal: Vector3 = a["post"] if best == null else best["pos"]
		var to: Vector3 = goal - a["pos"]
		var reach: float = (a["rad"] + best["rad"] + 0.12) if best != null else 0.06
		if to.length() > reach:
			a["dir"] = to.normalized()
			a["pos"] += a["dir"] * minf(a["spd"] * dt, to.length() - reach)
			face(a, a["dir"], dt)
			walk_anim(a, a["spd"])
		elif best != null:
			a["dir"] = to.normalized()
			face(a, a["dir"], dt)
			best["held"] = a
			swing(a, best)
		else:
			walk_anim(a, 0.0)
		a["tilt"].position = a["pos"]
	# ---- rats
	for i in range(foes.size() - 1, -1, -1):
		var e: Dictionary = foes[i]
		e["hit"] = maxf(0.0, e["hit"] - dt * 5.0)
		e["slow"] = maxf(0.0, e["slow"] - dt)
		e["mat"].set_shader_parameter("flash", e["hit"] * 0.5)
		if e["state"] == "die":
			e["t"] += dt
			var dl: float = e["lens"].get("die", 1.0)
			if e["t"] > dl + 0.7:
				# sink into the flour and go
				e["tilt"].position.y -= dt * 0.5
				if e["t"] > dl + 1.5:
					e["tilt"].queue_free()
					foes.remove_at(i)
			continue
		var holder: Variant = e.get("held")
		if holder != null and (holder["state"] == "die" or not is_same(holder["foe"], e) or holder["pos"].distance_to(e["pos"]) > holder["rad"] + e["rad"] + 0.3):
			holder = null
			e["held"] = null
		if holder != null:
			# stopped by a defender: square up and trade blows
			e["dir"] = (holder["pos"] - e["pos"]).normalized()
			face(e, e["dir"], dt)
			swing(e, holder)
			continue
		# keep a body's distance: slow down behind whoever is just ahead, on this road or one merging in
		var room: float = 1.0
		for o in foes:
			if is_same(o, e) or o["state"] == "die":
				continue
			var gap: Vector3 = o["pos"] - e["pos"]
			var gl: float = gap.length()
			var need: float = e["rad"] + o["rad"]
			if gl < need * 1.6 and gap.dot(e["dir"]) > 0.0 and o["cur"] <= e["spd"]:
				room = minf(room, clampf((gl - need * 0.85) / (need * 0.75), 0.0, 1.0))
		var want: float = e["spd"] * room * (0.55 if e["slow"] > 0.0 else 1.0)
		e["cur"] = lerpf(e["cur"], want, minf(1.0, dt * 6.0))
		e["d"] += e["cur"] * dt
		var p: Vector3 = at(e["lane"], e["d"])
		var dir: Vector3 = at(e["lane"], e["d"] + 0.25) - p
		if dir.length() > 0.001:
			e["dir"] = dir.normalized()
		var side: Vector3 = Vector3(-e["dir"].z, 0, e["dir"].x)
		e["pos"] = p + side * e["lat"]
		e["tilt"].position = e["pos"]
		face(e, e["dir"], dt)
		walk_anim(e, e["cur"])
		if e["d"] >= lane_len(e["lane"]) - 0.1:
			e["tilt"].queue_free()
			foes.remove_at(i)
	# ---- towers turn to the nearest rat in range and fire
	for t in towers:
		var td: Array = t["td"]
		t["kick"] = maxf(0.0, t["kick"] - dt * 5.0)
		t["inst"].scale = Vector3(1.0 + t["kick"] * 0.06, 1.0 - t["kick"] * 0.08, 1.0 + t["kick"] * 0.06) * td[1]
		var best: Variant = null
		if td[2] > 0.0:
			for e in foes:
				if e["state"] == "die":
					continue
				var dd: float = t["tilt"].position.distance_to(e["pos"])
				if dd < td[2] and (best == null or e["d"] > best["d"]):
					best = e
		if best != null:
			var to: Vector3 = best["pos"] - t["tilt"].position
			if td[5]:
				t["yaw"] = lerp_angle(t["yaw"], atan2(-to.x, -to.z), minf(1.0, dt * 6.0))
			t["cd"] -= dt
			if t["cd"] <= 0.0:
				t["cd"] = td[3]
				t["kick"] = 1.0
				if t["k"] == "cook":
					# a burst of steam slows everything around the cooker
					for e in foes:
						if e["state"] != "die" and e["pos"].distance_to(t["tilt"].position) < td[7]:
							e["slow"] = 2.0
							hurt(e, td[6])
					for j in 14:
						var ang: float = TAU * j / 14.0
						_puff(t["tilt"].position + Vector3(0, 0.5, 0), Vector3(cos(ang), 0.25, sin(ang)) * 1.6, 0.8, 2.2)
				else:
					_shoot(t, best)
		t["root"].rotation.y = t["yaw"]
	for i in range(shots.size() - 1, -1, -1):
		var sh: Dictionary = shots[i]
		sh["t"] += dt / sh["life"]
		if sh["target"] != null and sh["target"]["state"] != "die":
			sh["to"] = sh["target"]["pos"] + Vector3(0, 0.2, 0)
		if sh["t"] >= 1.0:
			if sh["splash"] > 0.0:
				for e in foes:
					if e["pos"].distance_to(sh["to"]) < sh["splash"]:
						hurt(e, sh["dmg"])
				_footfall(sh["to"], 0.0, 10)
			elif sh["target"] != null:
				hurt(sh["target"], sh["dmg"])
				_footfall(sh["to"], 0.0, 2)
			sh["n"].queue_free()
			shots.remove_at(i)
			continue
		var pp: Vector3 = sh["from"].lerp(sh["to"], sh["t"])
		pp.y += sin(sh["t"] * PI) * sh["arc"]
		sh["n"].position = pp
	for i in range(puffs.size() - 1, -1, -1):
		var pf: Dictionary = puffs[i]
		pf["t"] += dt
		var uu: float = pf["t"] / pf["life"]
		if uu >= 1.0:
			pf["n"].queue_free()
			puffs.remove_at(i)
			continue
		pf["n"].position += pf["v"] * dt
		pf["v"] *= 1.0 - minf(1.0, dt * 3.0)
		pf["n"].scale = Vector3.ONE * (0.8 + uu * 2.6) * pf["sz"]
		pf["m"].albedo_color = Color(1.0, 0.97, 0.9, 0.75 * (1.0 - uu))
	for i in range(prints.size() - 1, -1, -1):
		var pr: Dictionary = prints[i]
		pr["t"] += dt
		if pr["t"] >= 6.0:
			pr["n"].queue_free()
			prints.remove_at(i)
			continue
		pr["m"].albedo_color = Color(0.5, 0.37, 0.27, 0.55 * (1.0 - pr["t"] / 6.0))
	# ---- camera: whole table first, then ease in on the thick of the fight
	if clock > 3.0:
		var mid := Vector3.ZERO
		var cnt: float = 0.0
		for e in foes:
			if e["state"] != "die":
				var wgt: float = 1.0 + (3.0 if e.get("held") != null else 0.0)
				mid += e["pos"] * wgt
				cnt += wgt
		if cnt > 0.0:
			mid /= cnt
			mid.x = clampf(mid.x, 5.9, 13.3)
			mid.z = clampf(mid.z, 3.3 * zs, 7.5 * zs)
			tgt = tgt.lerp(mid, minf(1.0, dt * 0.5))
		csize = lerpf(csize, 6.4, minf(1.0, dt * 0.35))
	_place_cam()
	if hud.has("coin"):
		hud["coin"].text = str(120 + kills * 6)
		hud["wave"].text = "%d/10" % mini(10, 1 + int(clock / 9.0))
	if frame % 150 == 0:
		var fighting: int = 0
		for a in allies:
			if a["foe"] != null:
				fighting += 1
		print("STAGE3D f=%d foes=%d kills=%d shots=%d allies_fighting=%d" % [frame, foes.size(), kills, shots.size(), fighting])


func _shoot(t: Dictionary, target: Dictionary) -> void:
	var td: Array = t["td"]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = td[4]
	var n := MeshInstance3D.new()
	n.mesh = puff_mesh
	n.material_override = m
	n.scale = Vector3.ONE * (3.2 if t["k"] == "pop" else (2.4 if td[3] > 1.0 else 1.3))
	add_child(n)
	var from: Vector3 = t["tilt"].position + Vector3(0, 0.75 * td[1], 0)
	var to: Vector3 = target["pos"] + Vector3(0, 0.2, 0)
	var lob: bool = t["k"] == "meat" or t["k"] == "pop"
	shots.append({"n": n, "from": from, "to": to, "t": 0.0, "life": clampf(from.distance_to(to) / (4.5 if lob else 7.0), 0.12, 1.2), "arc": 1.1 if lob else 0.05,
		"target": null if td[7] > 0.0 else target, "dmg": td[6], "splash": td[7]})


func _puff(pos: Vector3, vel: Vector3, life: float, sz: float) -> void:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(1.0, 0.97, 0.9, 0.75)
	var n := MeshInstance3D.new()
	n.mesh = puff_mesh
	n.material_override = m
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.position = pos
	add_child(n)
	puffs.append({"n": n, "m": m, "t": 0.0, "life": life, "v": vel, "sz": sz})


func _footfall(pos: Vector3, yaw: float, count: int) -> void:
	for i in count:
		_puff(pos + Vector3(randf_range(-0.03, 0.03), 0.02, randf_range(-0.03, 0.03)), Vector3(randf_range(-0.22, 0.22), randf_range(0.15, 0.38), randf_range(-0.22, 0.22)), randf_range(0.5, 0.9), 1.0)
	if count != 3:
		return
	var pm := StandardMaterial3D.new()
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pm.albedo_color = Color(0.5, 0.37, 0.27, 0.55)
	var pn := MeshInstance3D.new()
	pn.mesh = puff_mesh
	pn.material_override = pm
	pn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pn.position = Vector3(pos.x, 0.004, pos.z)
	pn.rotation = Vector3(0.0, yaw, 0.0)
	pn.scale = Vector3(1.15, 0.04, 1.9)
	add_child(pn)
	prints.append({"n": pn, "m": pm, "t": 0.0})


# ---------- interface drawn from the new art
func _tex(n: String) -> Texture2D:
	var path: String = "res://assets/kitchen/ui3/%s.png" % n
	return load(path) if ResourceLoader.exists(path) else null


func _img(parent: Control, n: String, rect: Rect2) -> TextureRect:
	var t := TextureRect.new()
	t.texture = _tex(n)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.position = rect.position
	t.size = rect.size
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(t)
	return t


func _num(parent: Control, txt: String, rect: Rect2, size: int, col: Color = Color(1.0, 0.95, 0.8)) -> Label:
	var l := Label.new()
	l.text = txt
	l.position = rect.position
	l.size = rect.size
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.2, 0.1, 0.04))
	l.add_theme_constant_override("outline_size", 8)
	parent.add_child(l)
	return l


func _build_hud() -> void:
	if _tex("bar") == null:
		return
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	# status plank: cheese left, gold, wave
	_img(root, "bar", Rect2(14, 8, 400, 134))
	var slots: Array = [["ic_cheese", "20", "life"], ["ic_coin", "120", "coin"], ["ic_skull", "1/10", "wave"]]
	for i in slots.size():
		var cx: float = 14.0 + 400.0 * (0.262 + i * 0.238)
		_img(root, slots[i][0], Rect2(cx - 30, 22, 60, 60))
		hud[slots[i][2]] = _num(root, slots[i][1], Rect2(cx - 50, 78, 100, 36), 24)
	# order ticket on the left
	_img(root, "ticket", Rect2(18, 150, 150, 270))
	_img(root, "ic_ice", Rect2(58, 215, 70, 70))
	_num(root, "0/5", Rect2(43, 290, 100, 40), 28, Color(0.35, 0.2, 0.1))
	_img(root, "ic_coin", Rect2(52, 340, 36, 36))
	_num(root, "+22", Rect2(84, 338, 70, 40), 24, Color(0.35, 0.2, 0.1))
	# ingredient cards
	var cards: Array = [["card_bronze", "ic_chili", "9"], ["card_silver", "ic_ice", "16"], ["card_gold", "ic_butter", "22"]]
	for i in cards.size():
		var x: float = 16.0 + i * 122.0
		_img(root, cards[i][0], Rect2(x, 545, 112, 166))
		_img(root, cards[i][1], Rect2(x + 22, 580, 68, 68))
		_num(root, cards[i][2], Rect2(x + 16, 652, 80, 36), 24, Color(0.35, 0.2, 0.1))
	# chef skill and main cannon buttons
	_img(root, "skill", Rect2(1140, 575, 126, 130))
	_img(root, "btn_yellow", Rect2(960, 640, 170, 68))
