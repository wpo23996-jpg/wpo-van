class_name ZtHero
extends RefCounted
# 英雄资源的通用读取：hero.json 描述模型、动作名、发射点骨骼、弹道道具和着色参数。
# 战斗和大厅都只需要：var h := ZtHero.load_def(path); var inst := ZtHero.spawn(h); ZtHero.muzzle(inst, h)

const TOON_SHADER: String = "res://assets/zt/heroes/hero_toon.gdshader"
const FACE_SCRIPT: String = "res://assets/zt/heroes/zt_hero_face.gd"
const JIGGLE_SCRIPT: String = "res://assets/zt/heroes/zt_hero_jiggle.gd"


static func load_def(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var d = JSON.parse_string(f.get_as_text())
	return d if d is Dictionary else {}


static func spawn(def: Dictionary) -> Node3D:
	var ps: PackedScene = load(String(def.get("model", "")))
	if ps == null:
		return null
	var inst: Node3D = ps.instantiate()
	if def.has("cc"):
		# 捏角色（试做）：同一个零件模型，按选择留零件、换色、换攻击动作（卡通材质由它自己上）
		load("res://scripts/zt_cc.gd").dress(inst, def)
	else:
		apply_toon(inst, def.get("toon", {}))
	var an: AnimationPlayer = inst.find_child("AnimationPlayer", true, false)
	if an != null:
		var anims: Dictionary = def.get("anims", {})
		# hero.json 里 cheer 指向别的动作（比如酒桶炮手用大厅的抬炮眨眼）时，换成那段，战斗和结算播 "cheer" 都生效
		var cn: String = String(anims.get("cheer", "cheer"))
		if cn != "cheer" and an.has_animation(cn) and an.has_animation_library(""):
			var lib: AnimationLibrary = an.get_animation_library("").duplicate()
			if lib.has_animation("cheer"):
				lib.remove_animation("cheer")
			lib.add_animation("cheer", an.get_animation(cn).duplicate())
			an.remove_animation_library("")
			an.add_animation_library("", lib)
		for key in ["idle", "walk", "run", "lobby"]:
			var nm: String = String(anims.get(key, ""))
			if an.has_animation(nm):
				an.get_animation(nm).loop_mode = Animation.LOOP_LINEAR
	if def.has("faces"):
		var fd: Node = load(FACE_SCRIPT).new()
		fd.name = "HeroFace"
		inst.add_child(fd)
		fd.setup(inst, def)
	if def.has("jiggle"):
		var sk: Skeleton3D = inst.find_child("Skeleton3D", true, false)
		if sk != null:
			var jg: Node = load(JIGGLE_SCRIPT).new()
			jg.name = "HeroJiggle"
			jg.setup(def.get("jiggle", []))
			sk.add_child(jg)
	return inst


# 战斗里缩小大头（hero.json 写了 "battle_head_scale" 才生效，大厅不调用）
static func battle_head(inst: Node3D, def: Dictionary) -> void:
	var k: float = float(def.get("battle_head_scale", 1.0))
	if inst == null or is_equal_approx(k, 1.0):
		return
	var sk: Skeleton3D = inst.find_child("Skeleton3D", true, false)
	if sk == null:
		return
	var m: Node = load("res://assets/zt/heroes/zt_head_scale.gd").new()
	m.name = "BattleHead"
	m.k = k
	sk.add_child(m)


# 把 GLB 自带的贴图材质换成英雄着色（贴图不变，只换明暗方式）
static func apply_toon(inst: Node, params: Dictionary) -> void:
	var sh: Shader = load(TOON_SHADER)
	if sh == null:
		return
	for mn in inst.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = mn
		if mi.mesh == null:
			continue
		for si in mi.mesh.get_surface_count():
			var m0: Material = mi.get_active_material(si)
			if m0 is StandardMaterial3D and (m0 as StandardMaterial3D).albedo_texture != null:
				var sm := ShaderMaterial.new()
				sm.shader = sh
				sm.resource_name = m0.resource_name
				sm.set_shader_parameter("tex", (m0 as StandardMaterial3D).albedo_texture)
				for k in params:
					sm.set_shader_parameter(k, params[k])
				mi.set_surface_override_material(si, sm)


# 受击闪白（0..1），战斗里挨打时可以 tween 这个值
static func set_flash(inst: Node, v: float) -> void:
	for mn in inst.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = mn
		if mi.mesh == null:
			continue
		for si in mi.mesh.get_surface_count():
			var m: Material = mi.get_surface_override_material(si)
			if m is ShaderMaterial:
				(m as ShaderMaterial).set_shader_parameter("flash", v)


# 炮口（或武器发射点）的世界坐标；找不到骨骼就返回模型胸口高度
static func muzzle(inst: Node3D, def: Dictionary) -> Vector3:
	var sk: Skeleton3D = inst.find_child("Skeleton3D", true, false)
	if sk != null:
		var bi: int = sk.find_bone(String(def.get("muzzle_bone", "muzzle")))
		if bi >= 0:
			return sk.global_transform * sk.get_bone_global_pose(bi).origin
	return inst.global_position + Vector3(0, 1.0, 0)
