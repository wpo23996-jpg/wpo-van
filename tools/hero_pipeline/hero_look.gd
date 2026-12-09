extends RefCounted
func apply(node: Node, mode: String, params: String) -> void:
	for m in node.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		for s in mi.mesh.get_surface_count():
			var sm = mi.get_active_material(s)
			if sm is StandardMaterial3D and mode == "toon":
				var shm := ShaderMaterial.new(); shm.shader = load("res://assets/zt/heroes/hero_toon.gdshader")
				shm.set_shader_parameter("tex", sm.albedo_texture)
				for kv in params.split(";"):
					if kv.begins_with("tex%d=" % s):
						shm.set_shader_parameter("tex", ImageTexture.create_from_image(Image.load_from_file(kv.split("=")[1])))
					var p2 := kv.split("=")
					if p2.size() == 2 and not p2[0].begins_with("tex"): shm.set_shader_parameter(p2[0], float(p2[1]))
				mi.set_surface_override_material(s, shm)
				continue
			if sm is StandardMaterial3D:
				var nm := StandardMaterial3D.new()
				nm.albedo_texture = sm.albedo_texture
				for kv in params.split(";"):
					if kv.begins_with("tex%d=" % s):
						nm.albedo_texture = ImageTexture.create_from_image(Image.load_from_file(kv.split("=")[1]))
				if mode == "game":
					nm.roughness = 0.7; nm.metallic = 0.0
				if mode == "unlit" or mode == "unlit_body" or mode == "unlit_tex": nm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				if mode == "unlit_body" and s > 0:
					nm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; nm.albedo_color = Color(1, 1, 1, 0)
				mi.set_surface_override_material(s, nm)
