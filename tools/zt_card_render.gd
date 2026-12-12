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
const CARDS: Dictionary = {
	"guard": {
		"center": Color(1.0, 0.80, 0.52), "edge": Color(0.30, 0.10, 0.12), "rim": Color(1.0, 0.82, 0.55), "fill": Color(0.95, 0.62, 0.55),
		"floor": Color(0.62, 0.34, 0.30), "light_dir": Vector3(-0.35, -0.7, 0.45),
		"heroes": [["captain_wobble", "cheer", 0.55, Vector3(0.15, 0.0, 0.5), 10.0, 1.55]],
		"props": [["res://assets/zt/kenney/pudding.glb", Vector3(-0.95, 0.0, -1.0), 1.1, 35.0, Color(0.95, 0.38, 0.58), "jelly"],
			["res://assets/zt/c3_rat_v2.glb", Vector3(1.05, 0.0, -0.3), 0.34, -60.0, Color(1, 1, 1), ""]],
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
		var ap: AnimationPlayer = inst.find_child("AnimationPlayer", true, false)
		if ap != null:
			var nm: String = String((def.get("anims", {}) as Dictionary).get(String(h[1]), String(h[1])))
			if ap.has_animation(nm):
				ap.play(nm)
				ap.seek(float(h[2]), true)
				ap.pause()
	for p in c["props"]:
		var ps: PackedScene = load(String(p[0]))
		if ps == null:
			continue
		var m: Node3D = ps.instantiate()
		var hold := Node3D.new()
		hold.add_child(m)
		world.add_child(hold)
		_fit(m, float(p[2]))
		hold.position = p[1]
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
