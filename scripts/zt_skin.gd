extends RefCounted
# Chef outfits. The model has one baked texture, so an outfit is a shader that repaints parts of it:
# which part a pixel belongs to comes from its colour in the texture (white cloth, dark iron, red scarf)
# and from where its vertex sits on the body (the pan is out to one side, the hat is on top).

const CODE: String = """
shader_type spatial;
uniform sampler2D tex : filter_linear_mipmap, repeat_enable;
uniform int outfit = 0;
uniform float flash = 0.0;
void fragment() {
	vec3 c = texture(tex, UV).rgb;
	float mx = max(c.r, max(c.g, c.b));
	float mn = min(c.r, min(c.g, c.b));
	float sat = (mx - mn) / max(mx, 0.001);
	float lum = dot(c, vec3(0.3, 0.59, 0.11));
	float dark = (1.0 - smoothstep(0.38, 0.5, mx)) * (1.0 - smoothstep(0.3, 0.45, sat));
	float white = smoothstep(0.38, 0.5, mx) * (1.0 - smoothstep(0.2, 0.32, sat));
	float red = smoothstep(0.38, 0.5, c.r) * (1.0 - smoothstep(0.38, 0.5, c.g / max(c.r, 0.001)));
	float pan = COLOR.r;
	float hat = COLOR.g;
	vec3 col = c;
	float metal = 0.0;
	float rough = 0.8;
	vec3 glow = vec3(0.0);
	if (outfit == 1) {
		float g = clamp(dark * pan + red, 0.0, 1.0);
		vec3 gold = vec3(1.0, 0.74, 0.2) * (0.55 + 1.6 * lum);
		col = mix(c, gold, g);
		metal = 0.35 * g;
		rough = mix(0.8, 0.3, g);
		glow = vec3(1.0, 0.7, 0.2) * 0.16 * g;
	} else if (outfit == 2) {
		float coat = white * (1.0 - hat);
		vec3 crimson = vec3(0.66, 0.07, 0.08) * (0.3 + 0.95 * lum);
		col = mix(c, crimson, coat);
		float iron = dark * pan;
		col = mix(col, vec3(0.3, 0.08, 0.04) + c * 0.6, iron * 0.7);
		glow = vec3(1.0, 0.28, 0.05) * iron * 0.3;
	}
	col = clamp(col, vec3(0.0), vec3(1.0));
	ALBEDO = pow(col, vec3(2.2));
	METALLIC = metal;
	ROUGHNESS = rough;
	EMISSION = pow(glow, vec3(2.2)) + vec3(1.0, 0.93, 0.8) * flash;
}
"""

static var shader: Shader = null
static var masked: Dictionary = {}
static var spark_tex: GradientTexture2D = null


static func outfit_index(skin: String) -> int:
	if skin == "gold":
		return 1
	if skin == "flame":
		return 2
	return 0


static func _mesh_with_parts(src: Mesh) -> Mesh:
	# the same mesh with a colour per vertex: red = pan, green = hat
	var am: ArrayMesh = src as ArrayMesh
	if am == null or am.get_surface_count() != 1:
		return null
	var arr: Array = am.surface_get_arrays(0)
	if arr.is_empty() or arr[Mesh.ARRAY_VERTEX] == null:
		return null
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var cols := PackedColorArray()
	cols.resize(verts.size())
	for i in verts.size():
		var v: Vector3 = verts[i]
		cols[i] = Color(smoothstep(0.30, 0.36, v.x) * smoothstep(0.24, 0.30, v.y), smoothstep(1.30, 1.36, v.y), 0.0, 1.0)
	arr[Mesh.ARRAY_COLOR] = cols
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, am.surface_get_format(0) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
	out.surface_set_material(0, am.surface_get_material(0))
	return out


static func apply(root: Node, skin: String) -> void:
	if shader == null:
		shader = Shader.new()
		shader.code = CODE
	for old in root.find_children("zt_aura*", "", true, false):
		old.get_parent().remove_child(old)
		old.queue_free()
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n
		if not mi.has_meta("zt_src"):
			mi.set_meta("zt_src", mi.mesh)
		var src: Mesh = mi.get_meta("zt_src")
		if src == null or src.get_surface_count() == 0:
			continue
		var mat: Material = src.surface_get_material(0)
		if not (mat is BaseMaterial3D) or (mat as BaseMaterial3D).albedo_texture == null:
			continue
		var key: int = src.get_instance_id()
		if not masked.has(key):
			masked[key] = _mesh_with_parts(src)
		var with_parts: Mesh = masked[key]
		if with_parts == null:
			continue
		mi.mesh = with_parts
		var sm := ShaderMaterial.new()
		sm.shader = shader
		sm.set_shader_parameter("tex", (mat as BaseMaterial3D).albedo_texture)
		sm.set_shader_parameter("outfit", outfit_index(skin))
		mi.set_surface_override_material(0, sm)
		mi.set_meta("zt_mat", sm)


static func _spark() -> GradientTexture2D:
	if spark_tex == null:
		var gr := Gradient.new()
		gr.set_color(0, Color(1, 1, 1, 1))
		gr.set_color(1, Color(1, 1, 1, 0))
		spark_tex = GradientTexture2D.new()
		spark_tex.gradient = gr
		spark_tex.fill = GradientTexture2D.FILL_RADIAL
		spark_tex.fill_from = Vector2(0.5, 0.5)
		spark_tex.fill_to = Vector2(1.0, 0.5)
		spark_tex.width = 48
		spark_tex.height = 48
	return spark_tex


static func _motes(col: Color, size: float) -> CPUParticles3D:
	var ps := CPUParticles3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(size, size)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = _spark()
	qm.material = m
	ps.mesh = qm
	var ramp := Gradient.new()
	ramp.set_color(0, Color(col.r, col.g, col.b, 0.0))
	ramp.add_point(0.2, col)
	ramp.set_color(ramp.get_point_count() - 1, Color(col.r, col.g, col.b, 0.0))
	ps.color_ramp = ramp
	return ps


static func aura(model: Node3D, skin: String) -> void:
	# gold: stars climbing round the whole figure; flame: fire licking off the pan
	if skin == "gold":
		var ps: CPUParticles3D = _motes(Color(1.0, 0.82, 0.3), 0.16)
		ps.name = "zt_aura_gold"
		ps.amount = 22
		ps.lifetime = 1.7
		ps.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
		ps.emission_ring_axis = Vector3(0, 1, 0)
		ps.emission_ring_radius = 0.75
		ps.emission_ring_inner_radius = 0.55
		ps.emission_ring_height = 0.1
		ps.direction = Vector3(0, 1, 0)
		ps.spread = 8.0
		ps.gravity = Vector3.ZERO
		ps.initial_velocity_min = 0.7
		ps.initial_velocity_max = 1.1
		ps.scale_amount_min = 0.6
		ps.scale_amount_max = 1.3
		ps.position = Vector3(0.1, 0.1, 0.1)
		model.add_child(ps)
	elif skin == "flame":
		var skel: Skeleton3D = null
		var found: Array = model.find_children("*", "Skeleton3D", true, false)
		if not found.is_empty():
			skel = found[0]
		var holder: Node3D = model
		var at := Vector3(0.6, 0.98, 0.3)
		if skel != null:
			for bone in ["handL", "handR"]:
				var bi: int = skel.find_bone(bone)
				if bi >= 0 and skel.get_bone_global_rest(bi).origin.x > 0.2:
					var ba := BoneAttachment3D.new()
					ba.name = "zt_aura_hand"
					ba.bone_name = bone
					skel.add_child(ba)
					holder = ba
					at = skel.get_bone_global_rest(bi).affine_inverse() * at
		var fire: CPUParticles3D = _motes(Color(1.0, 0.42, 0.08), 0.3)
		if holder == model:
			fire.name = "zt_aura_fire"
		fire.amount = 20
		fire.lifetime = 0.55
		fire.local_coords = false
		fire.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		fire.emission_sphere_radius = 0.26
		fire.direction = Vector3(0, 1, 0)
		fire.spread = 18.0
		fire.gravity = Vector3(0, 1.6, 0)
		fire.initial_velocity_min = 0.5
		fire.initial_velocity_max = 1.0
		fire.scale_amount_min = 0.5
		fire.scale_amount_max = 1.2
		fire.position = at
		holder.add_child(fire)
