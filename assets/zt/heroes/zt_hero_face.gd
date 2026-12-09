extends Node
# 英雄表情：平时用默认脸，隔几秒自动眨眼；按 hero.json 的 face_events 在指定动作的指定时段换脸（例如开炮时眨一只眼）。
# ZtHero.spawn() 会自动挂上，战斗和大厅都不需要额外调用。
# hero.json:
#   "face_material": "HeroBodyMat"   带脸的那块材质名（默认 HeroBodyMat）
#   "faces": {"wink": "res://.../face_wink.png", "blink": "res://.../face_blink.png"}   默认脸就是模型自带贴图
#   "blink_every": [2.6, 5.2]    两次眨眼间隔的随机范围（秒），"blink_face": "blink"
#   "face_events": [{"anim": "attack", "from": 0.0, "to": 0.45, "face": "wink"}, ...]   from/to 是动作内的秒数

var mats: Array = []
var an: AnimationPlayer
var slots: Dictionary = {}     # 表情名 -> 着色器 face 值（1 或 2）
var events: Array = []
var blink_face: String = "blink"
var blink_rng := Vector2(2.6, 5.2)
var next_blink: float = 2.0
var blink_left: float = 0.0
var cur: int = -1


func setup(inst: Node, def: Dictionary) -> void:
	var faces: Dictionary = def.get("faces", {})
	var i := 1
	for k in faces:
		if i > 2:
			break
		var t: Texture2D = load(String(faces[k]))
		if t == null:
			continue
		slots[k] = i
		for mn in inst.find_children("*", "MeshInstance3D", true, false):
			var mi: MeshInstance3D = mn
			if mi.mesh == null:
				continue
			for si in mi.mesh.get_surface_count():
				var m: Material = mi.get_surface_override_material(si)
				if m is ShaderMaterial and m.resource_name == String(def.get("face_material", "HeroBodyMat")):
					(m as ShaderMaterial).set_shader_parameter("tex_face%d" % i, t)
					if not mats.has(m):
						mats.append(m)
		i += 1
	events = def.get("face_events", [])
	blink_face = String(def.get("blink_face", "blink"))
	var be: Array = def.get("blink_every", [2.6, 5.2])
	blink_rng = Vector2(float(be[0]), float(be[1]))
	next_blink = randf_range(0.8, blink_rng.y)
	an = inst.find_child("AnimationPlayer", true, false)


func _process(dt: float) -> void:
	if mats.is_empty():
		return
	var want := 0
	var in_event := false
	if an != null and an.current_animation != "":
		var nm: String = an.current_animation
		var pos: float = an.current_animation_position
		for e in events:
			if String(e.get("anim", "")) == nm and pos >= float(e.get("from", 0.0)) and pos <= float(e.get("to", 999.0)):
				want = int(slots.get(String(e.get("face", "")), 0)); in_event = true
				break
	if not in_event:
		next_blink -= dt
		if next_blink <= 0.0:
			blink_left = 0.12
			next_blink = randf_range(blink_rng.x, blink_rng.y)
		if blink_left > 0.0:
			blink_left -= dt
			want = int(slots.get(blink_face, 0))
	if want != cur:
		cur = want
		for m in mats:
			(m as ShaderMaterial).set_shader_parameter("face", want)
