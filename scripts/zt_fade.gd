extends CanvasLayer
# 全局切场过场（自动加载 ZtFade）：
# 换场景时不再硬切。圆形光圈从四周收到中间（宝蓝渐变 + 厨房暗纹 + 白色描边，和全游戏背景一致），
# 中间一顶厨师帽弹一下，新场景加载好后光圈再从中间张开。
# 用法：ZtFade.go("res://zt_arena.tscn")。
# 别的脚本直接 change_scene_to_file 换场景时（比如战斗结束回大厅），也会在新场景第一帧盖住再张开，不会硬切。

const OPEN_R: float = 1.12
const CLOSE_T: float = 0.26
const OPEN_T: float = 0.32

const IRIS_SHADER = """
shader_type canvas_item;
uniform float r = 1.12;
uniform vec2 view = vec2(1280.0, 720.0);
uniform sampler2D pat : repeat_enable, filter_linear_mipmap;
void fragment() {
	vec2 p = (UV - 0.5) * view / view.y;
	float d = length(p);
	vec3 col = mix(vec3(0.36, 0.79, 0.94), vec3(0.19, 0.53, 0.82), smoothstep(0.1, 0.9, d));
	vec2 q = UV * view / 480.0 - TIME * vec2(0.012, 0.008);
	float mark = texture(pat, q).a;
	col = mix(col, vec3(0.86, 0.95, 1.0), mark * 0.16);
	float px = 1.5 / view.y;
	float rim = (1.0 - smoothstep(0.006, 0.006 + px, abs(d - r - 0.006))) * step(0.01, r);
	float a = smoothstep(r - px, r + px, d);
	col = mix(col, vec3(1.0), rim);
	COLOR = vec4(col, max(a, rim));
}
"""

var rect: ColorRect
var mat: ShaderMaterial
var hat: TextureRect
var busy: bool = false
var seen: Node = null


func _ready() -> void:
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS
	rect = ColorRect.new()
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = IRIS_SHADER
	mat = ShaderMaterial.new()
	mat.shader = sh
	var pat_path: String = "res://assets/zt/ui/lobby_c/pattern_kitchen.png"
	if ResourceLoader.exists(pat_path):
		mat.set_shader_parameter("pat", load(pat_path))
	rect.material = mat
	add_child(rect)
	hat = TextureRect.new()
	var hat_path: String = "res://assets/zt/ui/lobby_c/chef_hat.png"
	if ResourceLoader.exists(hat_path):
		hat.texture = load(hat_path)
	hat.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hat.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hat.size = Vector2(150, 150)
	hat.pivot_offset = hat.size * 0.5
	hat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hat.modulate.a = 0.0
	add_child(hat)
	# 打开游戏：第一帧先盖住，等第一个场景出来再张开
	_set_r(0.0)
	seen = null
	_boot()


signal splash_done
var splash_on: bool = false

# 加载提示（2026-12-12 界面果冻化：换成果冻主题；只写人机和联机都成立的规则）
const TIPS: Array = ["果冻大乱炖：把打倒的对手扛回自家锅里，先下锅 5 个就赢！", "钻进草丛就能隐身，对手走近才会发现你。", "离开战斗一会儿，血量会慢慢回满。", "大招攒满再放，一口气把对手打得晃晃悠悠！"]


# 背景音乐（Komiku，CC0）：大厅一首、战斗一首，跟着当前场景自动换，换的时候淡出淡入
const MUSIC: Dictionary = {"lobby": "res://assets/zt/music/lobby_komiku_in_the_restaurant.mp3", "battle": "res://assets/zt/music/battle_komiku_battle_of_pogs.mp3"}
const MUSIC_DB: float = -13.0
var music: AudioStreamPlayer
var music_key: String = ""
var music_t: float = 0.0


func _music_tick(dt: float) -> void:
	music_t -= dt
	if music_t > 0.0:
		return
	music_t = 0.4
	var cur: Node = get_tree().current_scene
	if cur == null or boot_on:
		return   # 图标停留时先不放音乐，进加载画面再起
	var want: String = "battle" if String(cur.scene_file_path).contains("arena") or String(cur.scene_file_path).contains("zt_game") else "lobby"
	var cf := ConfigFile.new()
	var mute: bool = cf.load("user://zt_save.cfg") == OK and bool(cf.get_value("settings", "mute", false))
	if music == null:
		music = AudioStreamPlayer.new()
		music.volume_db = -60.0
		add_child(music)
	if mute:
		if music.playing:
			music.stop()
			music_key = ""
		return
	if want == music_key and music.playing:
		return
	if not ResourceLoader.exists(String(MUSIC[want])):
		return
	music_key = want
	var st: AudioStream = load(String(MUSIC[want]))
	if st is AudioStreamMP3:
		(st as AudioStreamMP3).loop = true
	var tw := create_tween()
	if music.playing:
		tw.tween_property(music, "volume_db", -60.0, 0.35)
	tw.tween_callback(func() -> void:
		music.stream = st
		music.play())
	tw.tween_property(music, "volume_db", MUSIC_DB, 0.6)


var snd: Dictionary = {}
var snd_players: Array = []


func _snd(n: String) -> void:
	# 过场层自己的音效（启动、倒数、开战）；设置里关了声音就不响
	if snd_players.is_empty():
		var files: Dictionary = {"pop": "pluck_002.wav", "open": "open_001.wav", "count": "bong_001.wav", "tick": "tick_002.wav", "go": "jingle_go.ogg", "whoosh": "maximize_006.wav", "sting": "jingle_found.ogg", "boing": "res://assets/zt/sfx/k/jellyBoing_001.ogg"}
		for k in files:
			var fp: String = String(files[k]) if String(files[k]).begins_with("res://") else "res://assets/zt/sfx/ui/" + String(files[k])
			if ResourceLoader.exists(fp):
				snd[k] = load(fp)
		for i in 4:
			var pl := AudioStreamPlayer.new()
			add_child(pl)
			snd_players.append(pl)
	if not snd.has(n):
		return
	var cf := ConfigFile.new()
	if cf.load("user://zt_save.cfg") == OK and bool(cf.get_value("settings", "mute", false)):
		return
	for pl in snd_players:
		if not pl.playing:
			pl.stream = snd[n]
			pl.play()
			return


const BOOT_IMG: String = "res://assets/zt/shell/splash_boot.png"   # 游戏图标徽章（和手机开机画面是同一张图，换图即生效）
const BOOT_BG := Color(0.0196, 0.0235, 0.1059)
const BOOT_HOLD: float = 4.2
const LOAD_T: float = 4.4      # 加载画面进度走满用的时间
# 加载画面底部的追逐小剧场：偷奶酪的老鼠在前面跑，主厨在后面追，跑到哪进度就到哪
# 加载条下的小剧场：Fizzy 抱着一块布丁跑，Captain Wobble 在后面追（游戏里真正的 3D 甜品英雄 + 跑步动作）
const RUN_RAT: String = "res://assets/zt/heroes/fizzy/fizzy.glb"
const RUN_CHEF: String = "res://assets/zt/heroes/captain_wobble/captain_wobble.glb"
const RUN_PUDDING: String = "res://assets/zt/kenney/pudding.glb"
const CHASE_ON: bool = true
var boot_on: bool = false

const BOOT_SHADER = """
shader_type canvas_item;
uniform float sweep = -0.5;   // 光带位置（沿对角线，0..1 为画面内）
uniform float glow = 0.0;     // 整体提亮
uniform float fade = 1.0;     // 整体透明度（自写 COLOR 会丢掉节点的 modulate，所以单独传）
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float lum = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	// 只在徽章（亮的地方）上扫过一道斜光，深色背景不受影响
	float d = (UV.x * 0.75 + UV.y * 0.25) - sweep;
	float band = exp(-d * d / 0.0018) + 0.35 * exp(-d * d / 0.012);
	float mask = smoothstep(0.16, 0.5, lum);
	c.rgb += vec3(1.0, 0.96, 0.82) * band * mask * 0.75;
	c.rgb *= 1.0 + glow * mask;
	c.a *= fade;
	COLOR = c;
}
"""


func _boot() -> void:
	# 开场：游戏图标徽章先停留几秒（接着手机开机画面的同一张图，不跳变）——
	# 缓慢推近、一道斜光扫过徽章、提示音、轻轻亮一下 → 淡到加载插画（_splash）→ 大厅
	if OS.get_cmdline_user_args().has("--nosplash"):
		return
	if not ResourceLoader.exists(BOOT_IMG):
		_splash()
		return
	boot_on = true
	splash_on = true
	var bt := Control.new()
	bt.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bt.mouse_filter = Control.MOUSE_FILTER_STOP
	bt.clip_contents = true
	add_child(bt)
	var bg := ColorRect.new()
	bg.color = BOOT_BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bt.add_child(bg)
	var vs: Vector2 = get_viewport().get_visible_rect().size
	var pic := TextureRect.new()
	pic.texture = load(BOOT_IMG)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.pivot_offset = vs * 0.5
	var sh := Shader.new()
	sh.code = BOOT_SHADER
	var bm := ShaderMaterial.new()
	bm.shader = sh
	pic.material = bm
	# 徽章外面套一层：扫光那一下整块像果冻一样“啵”地晃一下（推近用 pic 自己的 scale，互不干扰）
	var wob := Control.new()
	wob.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	wob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wob.pivot_offset = vs * 0.5
	bt.add_child(wob)
	wob.add_child(pic)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(pic, "scale", Vector2(1.22, 1.22), BOOT_HOLD).from(Vector2.ONE).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(v: float) -> void: bm.set_shader_parameter("sweep", v), 0.1, 0.9, 0.85).set_delay(0.75).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(_snd.bind("sting")).set_delay(0.75)
	tw.tween_callback(_snd.bind("boing")).set_delay(0.75)
	var wt := create_tween()
	wt.tween_interval(0.72)
	wt.tween_property(wob, "scale", Vector2(1.06, 0.93), 0.09).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	wt.tween_property(wob, "scale", Vector2(0.97, 1.04), 0.11).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	wt.tween_property(wob, "scale", Vector2(1.015, 0.99), 0.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	wt.tween_property(wob, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(v: float) -> void: bm.set_shader_parameter("glow", v), 0.0, 0.22, 0.3).set_delay(1.45)
	tw.tween_method(func(v: float) -> void: bm.set_shader_parameter("glow", v), 0.22, 0.0, 0.6).set_delay(1.75)
	tw.tween_method(func(v: float) -> void: bm.set_shader_parameter("sweep", v), 0.1, 0.9, 0.7).set_delay(3.05).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tw.finished
	# 加载插画先在徽章下面铺好，徽章再放大淡出
	boot_on = false
	_splash()
	move_child(bt, -1)
	var ot := create_tween()
	ot.set_parallel(true)
	ot.tween_property(bg, "modulate:a", 0.0, 0.45)
	ot.tween_method(func(v: float) -> void: bm.set_shader_parameter("fade", v), 1.0, 0.0, 0.45)
	ot.tween_property(pic, "scale", Vector2(1.5, 1.5), 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	ot.chain().tween_callback(bt.queue_free)
	if not ResourceLoader.exists("res://assets/zt/ui/art/loading_art.jpg"):
		splash_on = false
		splash_done.emit()


func _splash_font() -> Font:
	return ZtLang.font()


func _splash_label(text: String, size: int, col: Color, outline: int, font: Font) -> Label:
	var l := Label.new()
	l.text = text
	if font != null:
		l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.05, 0.06, 0.12))
	l.add_theme_constant_override("outline_size", outline)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _splash() -> void:
	# 启动动画（打开游戏）：加载插画缓慢推近 → 游戏名从左上弹出 → 进度条和百分比走满、底部一句小提示
	# → 整张图放大淡出，大厅的按钮再从四边滑进来（zt_menu._home_enter）
	var path: String = "res://assets/zt/ui/art/loading_art.jpg"
	if not ResourceLoader.exists(path) or OS.get_cmdline_user_args().has("--nosplash"):
		return
	splash_on = true
	var font: Font = _splash_font()
	var sp := Control.new()
	sp.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sp.mouse_filter = Control.MOUSE_FILTER_STOP
	sp.clip_contents = true
	add_child(sp)
	var vs: Vector2 = get_viewport().get_visible_rect().size
	var pic := TextureRect.new()
	pic.texture = load(path)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.pivot_offset = vs * 0.5
	sp.add_child(pic)
	var shade := ColorRect.new()
	shade.color = Color(0.03, 0.05, 0.14, 0.0)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sp.add_child(shade)
	# 游戏名：有手绘标题图（assets/zt/ui/art/logo.png）就用图，没有先用美术字
	var logo: Control
	var logo_path: String = "res://assets/zt/ui/art/logo.png"
	# 简中/繁中界面用中文 logo（果冻大乱斗），其他语言一律英文 Jelly Rumble
	if TranslationServer.get_locale().begins_with("zh") and ResourceLoader.exists("res://assets/zt/ui/art/logo_zh.png"):
		logo_path = "res://assets/zt/ui/art/logo_zh.png"
	if ResourceLoader.exists(logo_path):
		var lt := TextureRect.new()
		lt.texture = load(logo_path)
		lt.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		lt.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		lt.size = Vector2(340, 170)   # 新加载海报左边站着 Fizzy，logo 缩小贴左上角，别挡住角色的头
		logo = lt
	else:
		var ll := _splash_label("果冻大乱斗", 92, Color(1.0, 0.84, 0.18), 22, font)
		ll.size = Vector2(420, 120)
		logo = ll
	logo.position = Vector2(24, 10) if logo is TextureRect else Vector2(36, 22)
	logo.pivot_offset = logo.size * 0.5
	logo.rotation_degrees = -4.0
	logo.scale = Vector2.ZERO
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sp.add_child(logo)
	var slot := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.06, 0.12, 0.85)
	sb.set_corner_radius_all(14)
	sb.set_border_width_all(4)
	sb.border_color = Color(0.05, 0.06, 0.12)
	slot.add_theme_stylebox_override("panel", sb)
	slot.anchor_left = 0.5
	slot.anchor_right = 0.5
	slot.anchor_top = 1.0
	slot.anchor_bottom = 1.0
	slot.offset_left = -320.0
	slot.offset_right = 320.0
	slot.offset_top = -96.0
	slot.offset_bottom = -64.0
	sp.add_child(slot)
	var fill := Panel.new()
	var fb := StyleBoxFlat.new()
	fb.bg_color = Color(1.0, 0.8, 0.16)
	fb.set_corner_radius_all(10)
	fill.add_theme_stylebox_override("panel", fb)
	fill.position = Vector2(5, 5)
	fill.size = Vector2(0, 22)
	slot.add_child(fill)
	var pct := _splash_label("0%", 24, Color(1, 1, 1), 8, font)
	pct.position = Vector2(0, -2)
	pct.size = Vector2(640, 34)
	pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	slot.add_child(pct)
	var tip := _splash_label(String(TIPS[randi() % TIPS.size()]), 20, Color(1, 1, 1), 6, font)
	tip.position = Vector2(-80, 38)
	tip.size = Vector2(800, 28)
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	slot.add_child(tip)
	slot.modulate.a = 0.0
	var tw := create_tween()
	tw.set_parallel(true)
	var chase: Dictionary = _chase(sp)
	var set_p := func(t: float) -> void:
		var p: float = _load_curve(t)
		fill.size.x = 630.0 * p
		pct.text = "%d%%" % int(round(p * 100.0))
		_chase_at(chase, 0.55 * t + 0.45 * p)
	set_p.call(0.0)
	tw.tween_property(pic, "scale", Vector2(1.09, 1.09), LOAD_T + 0.65).from(Vector2.ONE).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(logo, "scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(0.25)
	tw.tween_property(slot, "modulate:a", 1.0, 0.2).set_delay(0.5)
	tw.tween_method(set_p, 0.0, 1.0, LOAD_T).set_delay(0.6)
	if chase.has("view"):
		tw.tween_property(chase["view"], "modulate:a", 1.0, 0.25).from(0.0).set_delay(0.45)
	tw.chain().tween_interval(0.2)
	tw.tween_callback(_snd.bind("pop")).set_delay(0.25)
	tw.chain().tween_callback(func() -> void:
		splash_on = false
		_snd("open")
		splash_done.emit())
	tw.chain().tween_property(sp, "modulate:a", 0.0, 0.32)
	tw.parallel().tween_property(pic, "scale", Vector2(1.25, 1.25), 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(sp.queue_free)


func _load_curve(t: float) -> float:
	# 进度不是匀速：走一段、顿一下、再走，像真的在加载
	var keys: Array = [[0.0, 0.0], [0.16, 0.24], [0.24, 0.27], [0.46, 0.61], [0.56, 0.64], [0.78, 0.90], [0.86, 0.92], [1.0, 1.0]]
	for i in range(keys.size() - 1):
		var a: Array = keys[i]
		var b: Array = keys[i + 1]
		if t <= float(b[0]):
			return lerpf(float(a[1]), float(b[1]), smoothstep(float(a[0]), float(b[0]), t))
	return 1.0


func _chase_fit(m: Node3D, h: float) -> void:
	# 按网格包围盒把模型缩到指定身高、脚踩 y=0
	var box := AABB()
	var first: bool = true
	for n in m.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n
		var b: AABB = _rel_xf(m, mi) * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	if first or box.size.y < 0.001:
		return
	var k: float = h / box.size.y
	m.scale = Vector3.ONE * k
	m.position.y = -box.position.y * k


func _chase_actor(root: Node3D, path: String, h: float, speed: float) -> Node3D:
	if not ResourceLoader.exists(path):
		return null
	var holder := Node3D.new()
	root.add_child(holder)
	var m: Node3D = (load(path) as PackedScene).instantiate()
	holder.add_child(m)
	if path.begins_with("res://assets/zt/heroes/"):
		# 甜品英雄是蒙皮网格，包围盒不准：按 hero.json 的原始身高缩放，脚本来就在 y=0
		var hj: String = path.get_base_dir() + "/hero.json"
		var zh = load("res://assets/zt/heroes/zt_hero.gd")
		var def: Dictionary = zh.load_def(hj) if FileAccess.file_exists(hj) else {}
		m.scale = Vector3.ONE * h / maxf(float(def.get("height_m", 1.0)), 0.1)
		zh.apply_toon(m, def.get("toon", {}))
	else:
		_chase_fit(m, h)
	holder.rotation.y = deg_to_rad(68.0)
	var aps: Array = m.find_children("*", "AnimationPlayer", true, false)
	if aps.size() > 0:
		var ap: AnimationPlayer = aps[0]
		var nm: String = "run" if ap.has_animation("run") else ("walk" if ap.has_animation("walk") else "")
		if nm != "":
			ap.get_animation(nm).loop_mode = Animation.LOOP_LINEAR
			ap.play(nm, -1.0, speed)
	return holder


func _chase(sp: Control) -> Dictionary:
	# 用游戏里真正的 3D 模型，在进度条上方演一段“主厨追偷奶酪的老鼠”
	if not CHASE_ON or not (ResourceLoader.exists(RUN_RAT) and ResourceLoader.exists(RUN_CHEF)):
		return {}
	var vp := SubViewport.new()
	vp.size = Vector2i(2560, 600)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sp.add_child(vp)
	var root := Node3D.new()
	vp.add_child(root)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 3.0
	cam.position = Vector3(0, 1.38, 12.0)
	cam.rotation_degrees.x = -4.0
	root.add_child(cam)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.58, 0.66, 0.94)
	env.ambient_light_energy = 0.9
	cam.environment = env
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 28, 0)
	sun.light_energy = 1.15
	root.add_child(sun)
	var rat: Node3D = _chase_actor(root, RUN_RAT, 1.3, 1.05)
	var chef: Node3D = _chase_actor(root, RUN_CHEF, 1.45, 1.0)
	var cheese: Node3D = null
	if rat != null and ResourceLoader.exists(RUN_PUDDING):
		cheese = Node3D.new()
		var pm: Node3D = (load(RUN_PUDDING) as PackedScene).instantiate()
		cheese.add_child(pm)
		_chase_fit(pm, 0.27)
		pm.set_meta("s0", pm.scale.x)
		# Kenney 布丁原本是焦糖色，染成粉色果冻（贴图/明暗不变，只乘颜色）
		for mn in pm.find_children("*", "MeshInstance3D", true, false):
			var mi: MeshInstance3D = mn
			for si in mi.mesh.get_surface_count():
				var m0: Material = mi.get_active_material(si)
				if m0 is StandardMaterial3D:
					var m1: StandardMaterial3D = m0.duplicate()
					m1.albedo_color = m1.albedo_color * Color(1.0, 0.55, 0.72)
					mi.set_surface_override_material(si, m1)
		rat.add_child(cheese)
		cheese.position = Vector3(0, 0.3, 0.34)
	var view := TextureRect.new()
	view.texture = vp.get_texture()
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode = TextureRect.STRETCH_SCALE
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.anchor_left = 0.5
	view.anchor_right = 0.5
	view.anchor_top = 1.0
	view.anchor_bottom = 1.0
	view.offset_left = -640.0
	view.offset_right = 640.0
	view.offset_top = -92.0 - 300.0 + 96.0
	view.offset_bottom = -92.0 + 96.0
	view.modulate.a = 0.0
	sp.add_child(view)
	return {"view": view, "rat": rat, "chef": chef, "cheese": cheese, "t0": Time.get_ticks_msec()}


func _chase_at(c: Dictionary, p: float) -> void:
	if c.is_empty():
		return
	# 进度条在屏幕中间 ±315 像素，这里每米 100 像素
	var x: float = lerpf(-3.0, 3.0, p)
	var rat: Node3D = c["rat"]
	var chef: Node3D = c["chef"]
	if rat != null:
		rat.position.x = x + 0.7
	if chef != null:
		chef.position.x = x - 0.85
	var cheese: Node3D = c["cheese"]
	if cheese != null:
		var t: float = float(Time.get_ticks_msec() - int(c["t0"])) / 1000.0
		# 抱在胸前，跟着跑步一颠一颠
		cheese.position = Vector3(0.0, 0.3 + absf(sin(t * 7.0)) * 0.04, 0.34)
		# 布丁 Q 弹：上下压扁拉长
		var w: float = sin(t * 14.0) * 0.09
		cheese.get_child(0).scale = Vector3(1.0 - w * 0.5, 1.0 + w, 1.0 - w * 0.5) * cheese.get_child(0).get_meta("s0", 1.0)


func _set_r(v: float) -> void:
	mat.set_shader_parameter("r", v)
	rect.visible = v < OPEN_R - 0.001
	rect.mouse_filter = Control.MOUSE_FILTER_STOP if rect.visible else Control.MOUSE_FILTER_IGNORE


func _place_hat() -> void:
	var vs: Vector2 = get_viewport().get_visible_rect().size
	mat.set_shader_parameter("view", vs)
	hat.position = vs * 0.5 - hat.size * 0.5


func go(path: String) -> void:
	if busy:
		return
	busy = true
	_place_hat()
	var tw := create_tween()
	tw.tween_method(_set_r, OPEN_R, 0.0, CLOSE_T).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_callback(_hat_in)
	tw.tween_interval(0.12)
	tw.tween_callback(_swap.bind(path))


func _hat_in() -> void:
	hat.modulate.a = 1.0
	hat.scale = Vector2(0.4, 0.4)
	var tw := hat.create_tween()
	tw.tween_property(hat, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _swap(path: String) -> void:
	get_tree().change_scene_to_file(path)
	# 新场景在这一帧结束时才挂上去：等两帧让它先画出来，再张开
	await get_tree().process_frame
	await get_tree().process_frame
	seen = get_tree().current_scene
	_reveal()


func _reveal() -> void:
	_place_hat()
	_set_r(0.0)
	hat.modulate.a = 1.0
	hat.scale = Vector2.ONE
	var tw := create_tween()
	tw.tween_property(hat, "scale", Vector2(0.4, 0.4), 0.12).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(hat, "modulate:a", 0.0, 0.12)
	tw.tween_method(_set_r, 0.0, OPEN_R, OPEN_T).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void: busy = false)


func carry(box: Control, parts: Array, path: String, intro: Dictionary = {}) -> void:
	# 匹配 VS → 战斗：不走光圈、不进加载页。VS 面板整块搬到这一层（换场景时不会被释放），
	# 后台线程加载战场，加载好就换场景，再把两块面板往两角退开、VS 淡出，露出战场。
	# parts: [[节点, 退开时的位移], ...]；位移为零的节点只淡出。
	if busy:
		return
	busy = true
	var gp: Vector2 = box.global_position
	box.get_parent().remove_child(box)
	add_child(box)
	box.global_position = gp
	box.mouse_filter = Control.MOUSE_FILTER_STOP   # 盖着的时候不让点到下面
	move_child(rect, -1)
	move_child(hat, -1)
	var t0: int = Time.get_ticks_msec()
	var ok: bool = ResourceLoader.load_threaded_request(path) == OK
	var packed: PackedScene = null
	if ok:
		while true:
			var st: int = ResourceLoader.load_threaded_get_status(path)
			if st == ResourceLoader.THREAD_LOAD_LOADED:
				packed = ResourceLoader.load_threaded_get(path) as PackedScene
				break
			if st != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				break
			await get_tree().process_frame
	# VS 至少再停 0.25 秒，太快会像闪一下
	while Time.get_ticks_msec() - t0 < 250:
		await get_tree().process_frame
	if packed != null:
		get_tree().change_scene_to_packed(packed)
	else:
		get_tree().change_scene_to_file(path)
	await get_tree().process_frame
	await get_tree().process_frame
	seen = get_tree().current_scene
	if intro.is_empty():
		_part(parts, box)
		return
	# 开场（和队伍卡片同屏）：战场先定住，两队卡片留在两角，中间亮出模式和规则 → 3、2、1
	# → 「开战！」时两块面板才退开、放开战场
	get_tree().paused = true
	box.mouse_filter = Control.MOUSE_FILTER_STOP
	for pr in parts:
		var vn: Control = pr[0]
		if vn != null and is_instance_valid(vn) and pr[1] == Vector2.ZERO:
			create_tween().tween_property(vn, "modulate:a", 0.0, 0.16)
	var info: Control = intro["info"]
	var num: Label = intro["num"]
	var rays: Control = intro["rays"]
	var it := create_tween()
	it.tween_interval(0.2)
	it.tween_property(info, "modulate:a", 1.0, 0.16)
	it.tween_interval(1.0)
	it.tween_property(info, "modulate:a", 0.0, 0.14)
	for c in ["3", "2", "1"]:
		it.tween_callback(_count_pop.bind(num, c, Color(1, 1, 1)))
		it.tween_interval(0.62)
	it.tween_callback(func() -> void:
		get_tree().paused = false
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_count_pop(num, String(intro.get("go", "开战！")), Color(1.0, 0.86, 0.2))
		rays.modulate.a = 1.0
		_part(parts, null))
	it.tween_interval(0.6)
	it.tween_property(num, "modulate:a", 0.0, 0.18)
	it.parallel().tween_property(rays, "modulate:a", 0.0, 0.18)
	it.tween_callback(func() -> void:
		box.queue_free()
		busy = false)


func _part(parts: Array, free_box: Control) -> void:
	# 两块面板往两角退开；free_box 不为空时退完顺手收掉整个过场
	_snd("whoosh")
	var tw := create_tween()
	tw.set_parallel(true)
	for pr in parts:
		var n: Control = pr[0]
		var off: Vector2 = pr[1]
		if n == null or not is_instance_valid(n):
			continue
		if off == Vector2.ZERO:
			tw.tween_property(n, "modulate:a", 0.0, 0.16)
		else:
			tw.tween_property(n, "position", n.position + off, 0.36).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	if free_box != null:
		tw.chain().tween_callback(func() -> void:
			free_box.queue_free()
			busy = false)


func _count_pop(num: Label, text: String, col: Color) -> void:
	# 数字 / 开战：从大到小砸下来再回弹
	_snd("count" if text.length() == 1 else "go")
	num.text = text
	num.add_theme_color_override("font_color", col)
	num.modulate.a = 1.0
	num.scale = Vector2(1.9, 1.9)
	var tw := num.create_tween()
	tw.tween_property(num, "scale", Vector2(0.92, 0.92), 0.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(num, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _process(_dt: float) -> void:
	_music_tick(_dt)
	# 别处直接换了场景（没走 go）：新场景第一帧就盖住，再张开
	var cur: Node = get_tree().current_scene
	if not busy and cur != null and cur != seen:
		seen = cur
		busy = true
		_reveal()


static func _rel_xf(root: Node3D, n: Node3D) -> Transform3D:
	# n 相对 root 的变换（逐级乘本地变换）：模型还没进场景树时也能量，不会报 get_global_transform 的 !is_inside_tree
	var xf := Transform3D.IDENTITY
	var c: Node = n
	while c != null and c != root:
		if c is Node3D:
			xf = (c as Node3D).transform * xf
		c = c.get_parent()
	return xf
