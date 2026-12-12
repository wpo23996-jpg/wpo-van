extends SceneTree
# 选模式卡片的主视觉：用游戏里的 3D 甜品英雄模型摆姿势、打逆光，直接渲染成图（用户 2026-12-12：Gemini 画的一张都接受不了）。
#   xvfb-run -a -s "-screen 0 2048x1152x24" godot --path . --resolution 2048x1152 --script res://tools/zt_card_render.gd -- --card=guard --out=/tmp/guard.png
# 卡片只露中间接近正方形的一块：角色和道具都放在画面正中。

const H: String = "res://assets/zt/heroes/"
var out: String = "/tmp/card.png"
var card: String = "guard"
var n: int = 0
var world: Node3D

# 每张卡：主色（背景中心、四周）、逆光色、角色 [英雄id, 动作, 动作时间秒, 位置, 朝向度, 身高]、道具 [glb, 位置, 高, 朝向, 染色]
const K: String = "res://assets/zt/"
const HAT_FROM: float = 0.80   # 帽子从模型高度的多少往上算
const HAT_LUM: float = 0.55
# 道具 [glb, 位置, 高度, 朝向（度，或 Vector3 三轴）, 染色, "jelly"=果冻材质]
const CARDS: Dictionary = {
	"guard": {   # 布丁保卫战：Brûlée 张开双臂护住身后的大布丁，旁边一只小老鼠偷看
		"center": Color(1.0, 0.80, 0.52), "edge": Color(0.30, 0.10, 0.12), "rim": Color(1.0, 0.82, 0.55), "fill": Color(0.95, 0.62, 0.55),
		"floor": Color(0.62, 0.34, 0.30), "light_dir": Vector3(-0.35, -0.7, 0.45),
		"heroes": [["madame_brulee", "cheer", 0.55, Vector3(0.15, 0.0, 0.5), 10.0, 1.55]],
		"props": [[K + "kenney/pudding.glb", Vector3(-0.72, 0.0, -1.0), 1.0, 35.0, Color(0.95, 0.38, 0.58), "jelly"],
			[K + "c3_rat_v2.glb", Vector3(0.85, 0.0, -0.1), 0.34, -60.0, Color(1, 1, 1), ""]],
	},
	"cheese": {   # 糖果争霸：Wobble 和 Fizzy 面对面抢中间一个大甜甜圈糖果
		"center": Color(0.95, 0.62, 1.0), "edge": Color(0.16, 0.06, 0.26), "rim": Color(1.0, 0.80, 0.95), "fill": Color(0.75, 0.55, 1.0),
		"floor": Color(0.46, 0.28, 0.62), "light_dir": Vector3(0.0, -0.7, 0.5),
		"heroes": [["floss", "attack", 0.18, Vector3(-0.75, 0.0, 0.35), 38.0, 1.5], ["fizzy", "attack", 0.18, Vector3(0.75, 0.0, 0.35), -38.0, 1.5]],
		"props": [[K + "tt/donut_pink.glb", Vector3(0.0, 0.62, 0.45), 0.34, Vector3(75, 0, 12), Color(1, 1, 1), ""]],
	},
	"soccer": {   # 果冻足球：Wobble 冲向柠檬黄果冻足球
		"center": Color(0.62, 0.88, 1.0), "edge": Color(0.04, 0.12, 0.32), "rim": Color(0.85, 0.95, 1.0), "fill": Color(0.55, 0.75, 1.0),
		"floor": Color(0.30, 0.48, 0.70), "light_dir": Vector3(0.2, -0.7, 0.45),
		"heroes": [["brain_freeze", "run", 0.3, Vector3(-0.22, 0.0, 0.3), 40.0, 1.55]],
		"props": [["sphere", Vector3(0.48, 0.0, 0.75), 0.5, 0.0, Color(1.0, 0.84, 0.20), "jelly"]],
	},
	"stew": {   # 果冻大乱炖：Wobble 得意地站在大盘子边，盘里已经有两块布丁
		"center": Color(1.0, 0.62, 0.36), "edge": Color(0.28, 0.06, 0.04), "rim": Color(1.0, 0.72, 0.42), "fill": Color(1.0, 0.55, 0.40),
		"floor": Color(0.60, 0.26, 0.18), "light_dir": Vector3(-0.3, -0.7, 0.45),
		"heroes": [["jelly_jab", "cheer", 0.7, Vector3(-0.45, 0.0, 0.55), 25.0, 1.55]],
		"props": [[K + "cc/w/kitchen_plate.glb", Vector3(0.75, 0.0, -0.1), 0.16, 0.0, Color(1, 1, 1), ""],
			[K + "kenney/pudding.glb", Vector3(0.55, 0.12, -0.15), 0.5, 20.0, Color(0.35, 0.65, 1.0), "jelly"],
			[K + "kenney/pudding.glb", Vector3(1.0, 0.12, 0.05), 0.42, -15.0, Color(1.0, 0.45, 0.66), "jelly"]],
	},
	"brew": {   # 百变果冻锅：Molten 站在冒紫光的大锅后面，一根辣椒飞起来
		"center": Color(0.88, 0.50, 1.0), "edge": Color(0.12, 0.04, 0.20), "rim": Color(0.95, 0.70, 1.0), "fill": Color(0.80, 0.45, 0.95),
		"floor": Color(0.40, 0.22, 0.50), "light_dir": Vector3(0.25, -0.7, 0.45),
		"heroes": [["molten", "attack", 0.25, Vector3(-0.45, 0.0, -0.15), 30.0, 1.55, "nohat"]],
		"props": [[K + "soup_pot.glb", Vector3(0.45, 0.0, 0.45), 0.72, -20.0, Color(1, 1, 1), ""],
			["sphere", Vector3(0.42, 0.78, 0.35), 0.26, 0.0, Color(0.75, 0.35, 1.0), "jelly"]],
	},
	"ratking": {   # 收买鼠王：鼠王坐在蛋糕上，Wobble 递上一个甜甜圈
		"center": Color(1.0, 0.82, 0.48), "edge": Color(0.22, 0.12, 0.04), "rim": Color(1.0, 0.86, 0.55), "fill": Color(0.95, 0.70, 0.45),
		"floor": Color(0.52, 0.36, 0.20), "light_dir": Vector3(0.0, -0.7, 0.5),
		"heroes": [["grandpa_fruitcake", "attack", 0.12, Vector3(-0.65, 0.0, 0.45), 38.0, 1.45]],
		"props": [[K + "tt/cake_chocolate.glb", Vector3(0.6, 0.0, -0.1), 0.55, -20.0, Color(1, 1, 1), ""],
			[K + "king.glb", Vector3(0.6, 0.55, -0.1), 0.95, -35.0, Color(1, 1, 1), ""],
			[K + "tt/donut_chocolate.glb", Vector3(0.0, 0.7, 0.6), 0.2, Vector3(70, 0, 0), Color(1, 1, 1), ""]],
	},
	"swap": {   # 换身果冻：一团绿果冻砸下来，Wobble 和 Fizzy 都吓一跳
		"center": Color(0.66, 1.0, 0.62), "edge": Color(0.02, 0.20, 0.12), "rim": Color(0.85, 1.0, 0.80), "fill": Color(0.55, 0.95, 0.65),
		"floor": Color(0.26, 0.52, 0.34), "light_dir": Vector3(0.0, -0.7, 0.5),
		"heroes": [["captain_wobble", "hit", 0.15, Vector3(-0.62, 0.0, 0.35), 35.0, 1.5], ["fizzy", "hit", 0.15, Vector3(0.62, 0.0, 0.35), -35.0, 1.5]],
		"props": [[K + "jelly_map/jelly_cube_small.glb", Vector3(0.0, 1.12, 0.5), 0.34, Vector3(15, 30, 20), Color(0.35, 1.0, 0.45), "jelly"]],
	},
}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--card="):
			card = a.substr(7)
		elif a.begins_with("--out="):
			out = a.substr(6)
	world = Node3D.new()
	get_root().add_child(world)
	_build(CARDS[card])


func _build(c: Dictionary) -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = c["edge"]
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = (c["fill"] as Color).lerp(Color(0.6, 0.6, 0.8), 0.3)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.0
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 1.1
	env.fog_enabled = false
	env.fog_light_color = c["edge"]
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 4.5
	env.fog_depth_end = 11.0
	env.fog_density = 1.0
	env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)
	# 背景：一大块竖板，中间亮（逆光的光源）往四周变暗
	var bd := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(40, 22)
	bd.mesh = qm
	bd.position = Vector3(0, 2.0, -4.5)
	var sm := ShaderMaterial.new()
	sm.shader = Shader.new()
	sm.shader.code = """shader_type spatial;
render_mode unshaded, fog_disabled;
uniform vec4 c_center : source_color; uniform vec4 c_edge : source_color;
void fragment() {
	vec2 p = (SCREEN_UV - vec2(0.5, 0.40)) * vec2(1.78, 1.0);
	float d = length(p);
	vec3 col = mix(c_center.rgb * 1.6, c_center.rgb, smoothstep(0.0, 0.16, d));
	col = mix(col, mix(c_center.rgb, c_edge.rgb, 0.5), smoothstep(0.12, 0.42, d));
	col = mix(col, c_edge.rgb, smoothstep(0.38, 0.85, d));
	ALBEDO = col;
}"""
	sm.set_shader_parameter("c_center", c["center"])
	sm.set_shader_parameter("c_edge", c["edge"])
	bd.material_override = sm
	world.add_child(bd)
	# 地面：果冻地图的糖果地砖，按主色压暗
	var gr := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(12, 12)
	gr.mesh = pm
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = c["floor"]
	if ResourceLoader.exists("res://assets/zt/jelly_map/floor_candy.jpg"):
		gmat.albedo_texture = load("res://assets/zt/jelly_map/floor_candy.jpg")
		gmat.uv1_scale = Vector3(3, 3, 1)
	gmat.roughness = 0.9
	gr.material_override = gmat
	# 地面只在角色脚下一圈，往外淡出到背景里（没有地平线）
	var fsh := ShaderMaterial.new()
	fsh.shader = Shader.new()
	fsh.shader.code = """shader_type spatial;
render_mode fog_disabled;
uniform sampler2D tex : source_color, repeat_enable, filter_linear_mipmap;
uniform vec4 tint : source_color;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float g = dot(texture(tex, wp.xz * 0.25).rgb, vec3(0.333));
	ALBEDO = tint.rgb * (0.75 + 0.5 * g);
	ROUGHNESS = 0.9;
	float r = length(wp.xz * vec2(0.8, 1.3));
	ALPHA = 1.0 - smoothstep(1.4, 3.2, r);
}"""
	if ResourceLoader.exists("res://assets/zt/jelly_map/floor_candy.jpg"):
		fsh.set_shader_parameter("tex", load("res://assets/zt/jelly_map/floor_candy.jpg"))
	fsh.set_shader_parameter("tint", c["floor"])
	gr.material_override = fsh
	world.add_child(gr)
	# 逆光（主光，从角色身后上方打过来）+ 正面弱补光 + 身后一盏点光让轮廓发亮
	var key := DirectionalLight3D.new()
	key.light_color = c["rim"]
	key.light_energy = 2.4
	key.shadow_enabled = true
	key.rotation_degrees = Vector3(-28, 180 + 18, 0)
	world.add_child(key)
	var fill := DirectionalLight3D.new()
	fill.light_color = c["fill"]
	fill.light_energy = 0.55
	fill.rotation_degrees = Vector3(-20, -15, 0)
	world.add_child(fill)
	var back := OmniLight3D.new()
	back.light_color = c["rim"]
	back.light_energy = 2.2
	back.omni_range = 6.0
	back.position = Vector3(0.4, 1.7, -0.2)
	world.add_child(back)
	var zh = load(H + "zt_hero.gd")
	for h in c["heroes"]:
		var def: Dictionary = zh.load_def(H + String(h[0]) + "/hero.json")
		var tn: Dictionary = (def.get("toon", {}) as Dictionary).duplicate()
		tn["light_dir"] = c["light_dir"]
		tn["rim_color"] = c["rim"]
		tn["rim_strength"] = 0.42
		tn["rim_power"] = 2.2
		tn["shadow_level"] = 0.62
		def["toon"] = tn
		var inst: Node3D = zh.spawn(def)
		inst.scale = Vector3.ONE * float(h[5]) / maxf(float(def.get("height_m", 1.0)), 0.1)
		inst.position = h[3]
		inst.rotation_degrees.y = float(h[4])
		world.add_child(inst)
		if h.size() > 6 and String(h[6]) == "nohat":
			_strip_hat(inst)
		var ap: AnimationPlayer = inst.find_child("AnimationPlayer", true, false)
		if ap != null:
			var nm: String = String((def.get("anims", {}) as Dictionary).get(String(h[1]), String(h[1])))
			if ap.has_animation(nm):
				ap.play(nm)
				ap.seek(float(h[2]), true)
				ap.pause()
	for p in c["props"]:
		var m: Node3D
		if String(p[0]) == "sphere":   # 圆球（果冻足球、锅里冒出来的一团果冻）：球体网格 + 果冻材质
			var smi := MeshInstance3D.new()
			var sph := SphereMesh.new()
			sph.radius = 0.5
			sph.height = 1.0
			smi.mesh = sph
			smi.set_surface_override_material(0, StandardMaterial3D.new())
			m = Node3D.new()
			m.add_child(smi)
		else:
			var ps: PackedScene = load(String(p[0]))
			if ps == null:
				continue
			m = ps.instantiate()
		var hold := Node3D.new()
		hold.add_child(m)
		world.add_child(hold)
		_fit(m, float(p[2]))
		hold.position = p[1]
		if p[3] is Vector3:
			hold.rotation_degrees = p[3]
		else:
			hold.rotation_degrees.y = float(p[3])
		var tint: Color = p[4]
		if String(p[5]) == "jelly":
			var jsh: Shader = load("res://assets/shaders/zt_jelly_prop.gdshader")
			for mn in m.find_children("*", "MeshInstance3D", true, false):
				var mi: MeshInstance3D = mn
				for si in mi.mesh.get_surface_count():
					var mat: Material = mi.get_active_material(si)
					var jm := ShaderMaterial.new()
					jm.shader = jsh
					if mat is StandardMaterial3D and (mat as StandardMaterial3D).albedo_texture != null:
						jm.set_shader_parameter("tex", (mat as StandardMaterial3D).albedo_texture)
					else:   # 没贴图（圆球）：给一张纯粉小图，让着色器按果冻像素换色
						var pim := Image.create(4, 4, false, Image.FORMAT_RGB8)
						pim.fill(Color(0.95, 0.55, 0.62))
						jm.set_shader_parameter("tex", ImageTexture.create_from_image(pim))
					jm.set_shader_parameter("jelly_color", tint)
					jm.set_shader_parameter("recolor", 1.0)
					jm.set_shader_parameter("inner_glow", 0.06)
					jm.set_shader_parameter("edge_light", 0.22)
					jm.set_shader_parameter("breathe", 0.0)
					jm.set_shader_parameter("spec_power", 0.25)
					mi.set_surface_override_material(si, jm)
		elif tint != Color(1, 1, 1):
			for mn in m.find_children("*", "MeshInstance3D", true, false):
				var mi: MeshInstance3D = mn
				for si in mi.mesh.get_surface_count():
					var mat: Material = mi.get_active_material(si)
					if mat is StandardMaterial3D:
						var dm: StandardMaterial3D = mat.duplicate()
						dm.albedo_color = dm.albedo_color * tint
						mi.set_surface_override_material(si, dm)
	var cam := Camera3D.new()
	cam.fov = 32.0
	cam.position = Vector3(0.0, 0.55, 4.3)
	world.add_child(cam)
	cam.look_at(Vector3(0.0, 0.92, 0.0))
	cam.current = true


# 去掉模型头顶的白色厨师帽（只在渲染卡片时，不动游戏里的模型）：
# 头顶最上面一段里、贴图是白色的三角形删掉，剩下的洞用一圈往中间收的巧克力顶盖补上。
func _strip_hat(inst: Node3D) -> void:
	for mn in inst.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = mn
		var am: Mesh = mi.mesh
		var ab: AABB = am.get_aabb()
		var thr := ab.position.y + ab.size.y * HAT_FROM
		var nm := ArrayMesh.new()
		var ovs: Array = []
		for si in am.get_surface_count():
			var arr: Array = am.surface_get_arrays(si)
			var mat: Material = mi.get_active_material(si)
			var img: Image = null
			if mat is ShaderMaterial and (mat as ShaderMaterial).get_shader_parameter("tex") is Texture2D:
				img = ((mat as ShaderMaterial).get_shader_parameter("tex") as Texture2D).get_image()
			elif mat is StandardMaterial3D and (mat as StandardMaterial3D).albedo_texture != null:
				img = (mat as StandardMaterial3D).albedo_texture.get_image()
			if img != null and img.is_compressed():
				img.decompress()
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
			var keep := PackedInt32Array()
			var dropped := 0
			for t in range(0, idx.size(), 3):
				var cy := 0.0
				var col := Color(0, 0, 0)
				for k in 3:
					var vi := idx[t + k]
					cy += v[vi].y / 3.0
					if img != null:
						var u := uv[vi]
						col += img.get_pixel(clampi(int(fposmod(u.x, 1.0) * img.get_width()), 0, img.get_width() - 1), clampi(int(fposmod(u.y, 1.0) * img.get_height()), 0, img.get_height() - 1)) / 3.0
				var lum := col.r * 0.3 + col.g * 0.59 + col.b * 0.11
				var chroma := maxf(col.r, maxf(col.g, col.b)) - minf(col.r, minf(col.g, col.b))
				if img != null and cy > thr and lum > HAT_LUM and chroma < 0.18:
					dropped += 1
					continue
				keep.append_array([idx[t], idx[t + 1], idx[t + 2]])
			print("strip_hat: surface ", si, " dropped ", dropped, " of ", idx.size() / 3)
			arr[Mesh.ARRAY_INDEX] = keep
			if dropped > 0 and img != null:
				_cap_hole(arr, thr, ab, img)
			nm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, am.surface_get_format(si) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
			nm.surface_set_material(si, am.surface_get_material(si))
			ovs.append(mi.get_surface_override_material(si))
		mi.mesh = nm
		for si in ovs.size():
			if ovs[si] != null:
				mi.set_surface_override_material(si, ovs[si])

# 帽子删掉后头顶是个洞：找出只属于一个三角形的边（洞口），复制洞口顶点做一圈朝上的顶盖，
# 往中间一个微微鼓起的点收（像熔岩蛋糕的圆顶），颜色取头上一块巧克力色。
func _cap_hole(arr: Array, thr: float, ab: AABB, img: Image) -> void:
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var nv := v.size()
	# 顶点位置相同的合并成一个键（贴图接缝处顶点会重复）
	var key := func(i: int) -> Vector3i: return Vector3i(roundi(v[i].x * 2000.0), roundi(v[i].y * 2000.0), roundi(v[i].z * 2000.0))
	var ec: Dictionary = {}
	var erep: Dictionary = {}
	for t in range(0, idx.size(), 3):
		for k in 3:
			var a: int = idx[t + k]
			var b: int = idx[t + (k + 1) % 3]
			var ka: Vector3i = key.call(a)
			var kb: Vector3i = key.call(b)
			var e := [ka, kb] if str(ka) < str(kb) else [kb, ka]
			var es := str(e)
			ec[es] = int(ec.get(es, 0)) + 1
			erep[es] = [a, b]
	var low := ab.position.y + ab.size.y * (HAT_FROM - 0.12)
	var edges: Array = []
	var cen := Vector3.ZERO
	for es in ec:
		if int(ec[es]) == 1:
			var ab2: Array = erep[es]
			if v[ab2[0]].y > low and v[ab2[1]].y > low:
				edges.append(ab2)
				cen += v[ab2[0]] + v[ab2[1]]
	if edges.is_empty():
		return
	cen /= float(edges.size() * 2)
	var rad := 0.0
	for e in edges:
		rad = maxf(rad, Vector2(v[e[0]].x - cen.x, v[e[0]].z - cen.z).length())
	cen.y += rad * 0.12
	# 取巧克力色的 UV：头部中段、偏棕、不太暗
	var cuv := uv[edges[0][0]]
	var best := 1e9
	for i in nv:
		if v[i].y < ab.position.y + ab.size.y * 0.6 or v[i].y > thr:
			continue
		var c := img.get_pixel(clampi(int(fposmod(uv[i].x, 1.0) * img.get_width()), 0, img.get_width() - 1), clampi(int(fposmod(uv[i].y, 1.0) * img.get_height()), 0, img.get_height() - 1))
		var d := absf(c.r - 0.22) + absf(c.g - 0.11) + absf(c.b - 0.06)
		if d < best:
			best = d
			cuv = uv[i]
	print("cap: edges ", edges.size(), " centre ", cen, " r ", rad)
	var src: Array = []   # 新顶点从哪个旧顶点复制骨骼权重
	var pos: Array = []
	var nrm: Array = []
	var tris := PackedInt32Array()
	src.append(edges[0][0]); pos.append(cen); nrm.append(Vector3(0, 0.35, 1).normalized())
	for e in edges:
		var i0 := nv + src.size()
		for k in 2:
			src.append(e[k]); pos.append(v[e[k]]); nrm.append((v[e[k]] - cen + Vector3(0, rad * 0.15, 0)).normalized())
		tris.append_array([nv, i0, i0 + 1, nv, i0 + 1, i0])   # 两面都画，不管洞口绕向
	for ai in Mesh.ARRAY_MAX:
		if ai == Mesh.ARRAY_INDEX or arr[ai] == null:
			continue
		var a = arr[ai]
		var stride: int = a.size() / nv
		for j in src.size():
			var si: int = src[j]
			if ai == Mesh.ARRAY_VERTEX:
				a.append(pos[j])
			elif ai == Mesh.ARRAY_NORMAL:
				a.append(nrm[j])
			elif ai == Mesh.ARRAY_TEX_UV:
				a.append(cuv)
			else:
				for q in stride:
					a.append(a[si * stride + q])
		arr[ai] = a
	idx.append_array(tris)
	arr[Mesh.ARRAY_INDEX] = idx

func _fit(m: Node3D, hgt: float) -> void:
	var box := AABB()
	var first: bool = true
	for nd in m.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = nd
		var xf: Transform3D = Transform3D.IDENTITY
		var cur: Node = mi
		while cur != null and cur != m:
			xf = (cur as Node3D).transform * xf
			cur = cur.get_parent()
		var b: AABB = xf * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	if first or box.size.y < 0.001:
		return
	var k: float = hgt / box.size.y
	m.scale = Vector3.ONE * k
	m.position = Vector3(-(box.position.x + box.size.x * 0.5) * k, -box.position.y * k, -(box.position.z + box.size.z * 0.5) * k)


func _process(_dt: float) -> bool:
	n += 1
	# 自动加载的开场/过场画面（ZtFade 等）是盖在最上面的 CanvasLayer，渲染卡图时全部藏起来
	for c in get_root().get_children():
		if c == world:
			continue
		for cl in c.find_children("*", "CanvasLayer", true, false):
			(cl as CanvasLayer).visible = false
		if c is CanvasLayer:
			(c as CanvasLayer).visible = false
		elif c is CanvasItem:
			(c as CanvasItem).visible = false
	if n == 90:
		var img: Image = get_root().get_texture().get_image()
		img.save_png(out)
		return true
	return false
