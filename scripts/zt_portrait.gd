extends Node
# 英雄头像：战绩列表里每个人的小方头像，用这个英雄自己的 3D 模型现拍一张半身照（不是代码画的图）。
# 第一次要用时在一个看不见的小视口里摆好模型、拍一帧，存进 user://zt_portraits/，以后直接读图。
# 用法：portrait.want(模型路径, TextureRect)；拍好后自动填进去（多个格子要同一张图只拍一次）。

const DIR: String = "user://zt_portraits/"
const SIZE: int = 160
const SHOT: int = 512   # 先拍全身（512 方），再按不透明像素找到人，裁出头和肩膀
const HERO_JSONS: Array = ["res://assets/zt/heroes/wine_cannon/hero.json", "res://assets/zt/heroes/hawk_hood/hero.json",
	"res://assets/zt/heroes/captain_wobble/hero.json", "res://assets/zt/heroes/madame_brulee/hero.json", "res://assets/zt/heroes/jelly_jab/hero.json", "res://assets/zt/heroes/fizzy/hero.json", "res://assets/zt/heroes/grandpa_fruitcake/hero.json", "res://assets/zt/heroes/brain_freeze/hero.json", "res://assets/zt/heroes/molten/hero.json", "res://assets/zt/heroes/floss/hero.json"]

var cache: Dictionary = {}       # 模型路径 -> Texture2D
var waiting: Dictionary = {}     # 模型路径 -> [TextureRect…]
var queue: Array = []
var busy: bool = false
var defs: Dictionary = {}


func _ready() -> void:
	for hp in HERO_JSONS:
		if ResourceLoader.exists(hp) or FileAccess.file_exists(hp):
			var d: Dictionary = ZtHero.load_def(hp)
			if d.has("model"):
				defs[String(d["model"])] = d


func want(model: String, slot: TextureRect) -> void:
	if model == "" or not ResourceLoader.exists(model):
		return
	if cache.has(model):
		slot.texture = cache[model]
		return
	var fp: String = DIR + model.md5_text() + ".png"
	if FileAccess.file_exists(fp):
		var img := Image.load_from_file(fp)
		if img != null and not img.is_empty():
			cache[model] = ImageTexture.create_from_image(img)
			slot.texture = cache[model]
			return
	if not waiting.has(model):
		waiting[model] = []
		queue.append(model)
	(waiting[model] as Array).append(weakref(slot))
	if not busy:
		_next()


func _next() -> void:
	if queue.is_empty():
		busy = false
		return
	busy = true
	var model: String = queue.pop_front()
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.size = Vector2i(SHOT, SHOT)
	vp.msaa_3d = Viewport.MSAA_2X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var we := WorldEnvironment.new()
	var en := Environment.new()
	en.background_mode = Environment.BG_COLOR
	en.background_color = Color(0, 0, 0, 0)
	en.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	en.ambient_light_color = Color(0.58, 0.66, 0.94)
	en.ambient_light_energy = 0.85
	we.environment = en
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38.0, -24.0, 0.0)
	sun.light_energy = 1.15
	vp.add_child(sun)
	var inst: Node3D = null
	if defs.has(model):
		inst = ZtHero.spawn(defs[model])
	if inst == null:
		inst = (load(model) as PackedScene).instantiate()
	vp.add_child(inst)
	# 模型原样摆着（带骨骼的模型包围盒常常不准，不按它缩放），下面按拍出来的像素调镜头
	inst.rotation.y = deg_to_rad(-16.0)
	var an: AnimationPlayer = inst.find_child("AnimationPlayer", true, false)
	if an != null and an.has_animation("idle"):
		an.play("idle")
		an.seek(0.3, true)
		an.pause()
	var cam := Camera3D.new()
	cam.fov = 30.0
	cam.position = Vector3(0.0, 1.0, 6.0)
	cam.rotation_degrees.x = 0.0
	vp.add_child(cam)
	cam.current = true
	# 拍几次把人对准：人物太大（贴边）就把镜头拉远，太小就拉近，再按偏移把人挪到画面中间
	# （带骨骼的模型包围盒常常不准，所以按拍出来的像素调，不按包围盒）
	var shot: Image = null
	for _pass in 8:
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		shot = vp.get_texture().get_image()
		if OS.has_environment("ZT_PORTRAIT_DEBUG"):
			shot.save_png("/tmp/pp_%s_%d.png" % [model.get_file(), _pass])
		var u: Rect2i = shot.get_used_rect()
		var px: float = 2.0 * cam.position.z * tan(deg_to_rad(cam.fov * 0.5)) / float(SHOT)
		var edge: bool = u.position.x <= 1 or u.position.y <= 1 or u.end.x >= SHOT - 1 or u.end.y >= SHOT - 1
		if u.size.x < 4 or u.size.y < 4:
			cam.position.z *= 2.5
			continue
		if edge:
			cam.position.x += float(u.get_center().x - SHOT / 2) * px
			cam.position.y -= float(u.get_center().y - SHOT / 2) * px
			cam.position.z *= 3.0
			continue
		var want: float = 0.86 * float(SHOT)
		var kz: float = float(u.size.y) / want
		if absf(kz - 1.0) < 0.08 and absf(float(u.get_center().x - SHOT / 2)) < 12.0 and absf(float(u.get_center().y - SHOT / 2)) < 12.0:
			break
		cam.position.x += float(u.get_center().x - SHOT / 2) * px
		cam.position.y -= float(u.get_center().y - SHOT / 2) * px
		cam.position.z *= kz
	var img: Image = _head(shot)
	vp.queue_free()
	if img != null and not img.is_empty():
		DirAccess.make_dir_recursive_absolute(DIR)
		img.save_png(DIR + model.md5_text() + ".png")
		cache[model] = ImageTexture.create_from_image(img)
		for wr in waiting.get(model, []):
			var s: Variant = (wr as WeakRef).get_ref()
			if s is TextureRect:
				(s as TextureRect).texture = cache[model]
	waiting.erase(model)
	_next()


# 全身照 -> 头肩方图：找出人物占的像素范围，从头顶往下取人物高度的一半，按人物上半身中心裁成正方形
func _head(full: Image) -> Image:
	if full == null or full.is_empty():
		return null
	var used: Rect2i = full.get_used_rect()
	if used.size.x < 4 or used.size.y < 4:
		return null
	var side: int = int(float(used.size.y) * 0.5)
	var top: int = maxi(0, used.position.y - int(float(side) * 0.06))
	# 上半身那一段的左右中心（避免被伸出去的武器、尾巴带偏）
	var band := Rect2i(used.position.x, used.position.y, used.size.x, mini(side, used.size.y))
	var cx: float = 0.0
	var cn: float = 0.0
	for y in range(band.position.y, band.end.y, 4):
		for x in range(band.position.x, band.end.x, 4):
			if full.get_pixel(x, y).a > 0.5:
				cx += float(x)
				cn += 1.0
	var mid: int = int(cx / cn) if cn > 0.0 else used.get_center().x
	var left: int = clampi(mid - side / 2, 0, maxi(0, full.get_width() - side))
	var out: Image = full.get_region(Rect2i(left, top, mini(side, full.get_width()), mini(side, full.get_height() - top)))
	out.resize(SIZE, SIZE, Image.INTERPOLATE_LANCZOS)
	return out
