extends Node
# 画质（自动加载 ZtGfx）：四档画质 + 自动适配 + 帧率。
#
# 档位：0 流畅 / 1 均衡 / 2 精美 / 3 极致。
# - 只降 3D 画面的渲染分辨率；界面、文字、图标永远按屏幕原生分辨率画（不会糊）。
# - 3D 分辨率按「画面高多少像素」定，不按百分比：同一档在 iPhone 和 iPad 上清晰度接近。
# - 每档改：3D 分辨率、抗锯齿、阴影贴图大小和柔边、模型细节（LOD）、粒子数量。
# - 不改：曝光、环境光、glow（宪章锁定）、果冻身体的弹动（玩法手感，不按画质降）。
#
# 自动（默认）：
# 1) 首次启动按机型定起始档（iPhone 型号号码 / 安卓内存和 GPU）；
# 2) 运行中每 4 秒看一次平均帧率，连续两次明显低于目标帧率就降一档（最多降到流畅）；
# 3) 帧率一直很稳、GPU/CPU 都很空时最多升一档（每次启动只升一次，降过就不再升）；
# 4) 自动学到的档位存起来，下次启动直接用。
#
# 别的脚本：ZtGfx.tier（当前档）、ZtGfx.particles(n)（按档缩粒子数）、changed 信号。
# 测试：--gfx=0..3 强制档位，--gfx=auto，--gfx-log 打印每次切档，--gfx-reset 清掉存档。

signal changed

const CFG := "user://zt_gfx.cfg"
const NAMES: Array = ["流畅", "均衡", "精美", "极致"]

# 每档参数。h：3D 画面最多多少像素高（0 = 屏幕原生）；msaa：主画面多重采样；fxaa：屏幕空间抗锯齿；
# sub_msaa：小窗口（大厅人物、头像）多重采样上限；shadow：方向光阴影贴图边长；soft：阴影柔边质量；
# lod：模型细节阈值（越大越早换低面数）；parts：粒子数量倍数
const TIERS: Array = [
	{"h": 720, "frac": 0.7, "msaa": Viewport.MSAA_DISABLED, "fxaa": true, "sub_msaa": Viewport.MSAA_2X,
	 "shadow": 1024, "soft": RenderingServer.SHADOW_QUALITY_HARD, "lod": 3.0, "parts": 0.5},
	{"h": 900, "frac": 0.85, "msaa": Viewport.MSAA_2X, "fxaa": false, "sub_msaa": Viewport.MSAA_4X,
	 "shadow": 2048, "soft": RenderingServer.SHADOW_QUALITY_HARD, "lod": 1.6, "parts": 0.75},
	{"h": 1440, "frac": 1.0, "msaa": Viewport.MSAA_2X, "fxaa": false, "sub_msaa": Viewport.MSAA_4X,
	 "shadow": 2048, "soft": RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW, "lod": 1.0, "parts": 1.0},
	{"h": 0, "frac": 1.0, "msaa": Viewport.MSAA_4X, "fxaa": false, "sub_msaa": Viewport.MSAA_4X,
	 "shadow": 4096, "soft": RenderingServer.SHADOW_QUALITY_SOFT_LOW, "lod": 0.5, "parts": 1.0},
]

var auto_mode: bool = true
var manual_tier: int = 2
var tier: int = 2            # 正在用的档
var auto_tier: int = 2       # 自动档现在选的档
var device_tier: int = 2     # 按机型猜的起始档
var fps: int = 60            # 目标帧率：30 / 60 / 120
var log_on: bool = false
var forced: bool = false     # 命令行 --gfx=N 强制，不存档、不自动调
# 运行中按帧率调档：只在手机上开。电脑/云端测试（软件渲染只有几帧）不调，免得别的测试截图被自动降成流畅；
# 要在电脑上测这个功能用 --gfx=auto
var adapt: bool = OS.has_feature("mobile")

var _win_t: float = 0.0
var _win_frames: int = 0
var _win_bad: int = 0
var _good_t: float = 0.0
var _settle: float = 3.0     # 换场景、切档后先等几秒再量（加载卡顿不算）
var _scene: Node = null
var _dropped: bool = false
var _raised: bool = false
var _pending: bool = false
var _measure_on: bool = false
var _msaa_cap: int = 99      # 测试用：--gfx-msaa=1 把主画面抗锯齿限到 2X（软件渲染器 4X 会崩）


func _enter_tree() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var want := ""
	var reset := false
	for a in OS.get_cmdline_user_args() + OS.get_cmdline_args():
		if a.begins_with("--gfx="):
			want = a.substr(6)
		elif a == "--gfx-log":
			log_on = true
		elif a == "--gfx-reset":
			reset = true
		elif a.begins_with("--gfx-msaa="):
			_msaa_cap = int(a.substr(11))
	device_tier = _guess_device_tier()
	auto_tier = device_tier
	var cf := ConfigFile.new()
	if not reset and cf.load(CFG) == OK:
		auto_mode = bool(cf.get_value("gfx", "auto", true))
		manual_tier = clampi(int(cf.get_value("gfx", "tier", device_tier)), 0, 3)
		fps = int(cf.get_value("gfx", "fps", 60))
		# 自动学到的档：只在同一台机器上有效（换机器存档迁移过来就重新猜）
		if String(cf.get_value("gfx", "model", "")) == OS.get_model_name():
			auto_tier = clampi(int(cf.get_value("gfx", "auto_tier", device_tier)), 0, 3)
	else:
		manual_tier = device_tier
	if not (fps in fps_options()):
		fps = 60
	if want == "auto":
		auto_mode = true
		adapt = true
	elif want != "" and want.is_valid_int():
		forced = true
		auto_mode = false
		manual_tier = clampi(want.to_int(), 0, 3)
	tier = auto_tier if auto_mode else manual_tier
	get_tree().node_added.connect(_on_node_added)


func _ready() -> void:
	_apply_all()
	_log("启动：机型 %s，GPU %s，猜测档 %s，现在 %s（%s），目标 %d 帧" % [OS.get_model_name(),
		RenderingServer.get_video_adapter_name(), NAMES[device_tier], NAMES[tier],
		"自动" if auto_mode else "手动", fps])


# ---------------- 对外 ----------------

func set_auto(on: bool) -> void:
	auto_mode = on
	_raised = false
	_dropped = false
	_set_tier(auto_tier if on else manual_tier, "设置")
	_save()


func set_manual(t: int) -> void:
	auto_mode = false
	manual_tier = clampi(t, 0, 3)
	_set_tier(manual_tier, "设置")
	_save()


func set_fps(f: int) -> void:
	fps = f if f in fps_options() else 60
	Engine.max_fps = fps
	_reset_window()
	_save()
	changed.emit()


# 这台设备能选的帧率：屏幕刷新率 90Hz 以上才给 120
func fps_options() -> Array:
	var hz: float = DisplayServer.screen_get_refresh_rate()
	if hz >= 89.0:
		return [30, 60, 120]
	return [30, 60]


func tier_name(t: int = -1) -> String:
	return NAMES[clampi(tier if t < 0 else t, 0, 3)]


# 3D 画面实际渲染的高度（像素），给设置页显示
func render_height() -> int:
	var win: Window = get_tree().root
	return roundi(float(win.size.y) * win.scaling_3d_scale)


# 按档缩粒子数（别的脚本建粒子时可以直接用）
func particles(n: int) -> int:
	return maxi(1, roundi(float(n) * float(TIERS[tier]["parts"])))


# ---------------- 机型猜档 ----------------

func _guess_device_tier() -> int:
	var model: String = OS.get_model_name()
	if OS.has_feature("ios"):
		return _ios_tier(model)
	if OS.has_feature("android"):
		return _android_tier()
	# 电脑（含云端测试用的软件渲染器）：精美。极致的 4 倍抗锯齿在软件渲染器 llvmpipe 上会崩溃（实测），
	# 别的线程用云端跑测试时不能因为默认档崩掉
	return 2


static func _ios_major(model: String, prefix: String) -> int:
	if not model.begins_with(prefix):
		return -1
	var num: String = model.substr(prefix.length()).get_slice(",", 0)
	return num.to_int() if num.is_valid_int() else -1


func _ios_tier(model: String) -> int:
	# 苹果内部型号：iPhone10=A11(8/X)，11=A12(XS/XR)，12=A13(11/SE2)，13=A14(12)，14=A15(13/SE3/14)，
	# 15=A16(14 Pro/15)，16=A17 Pro(15 Pro)，17=A18(16 系列)及以后
	var m: int = _ios_major(model, "iPhone")
	if m >= 0:
		if m <= 10:
			return 0
		if m <= 12:
			return 1
		if m <= 15:
			return 2
		return 3
	# iPad：iPad13 起是 M1/A14 及以后
	m = _ios_major(model, "iPad")
	if m >= 0:
		if m <= 7:
			return 0
		if m <= 12:
			return 1
		if m <= 13:
			return 2
		return 3
	return 2   # 不认识的新机型


func _android_tier() -> int:
	var mem_gb: float = 0.0
	var mi: Dictionary = OS.get_memory_info()
	if mi.has("physical") and int(mi["physical"]) > 0:
		mem_gb = float(mi["physical"]) / 1073741824.0
	var gpu: String = RenderingServer.get_video_adapter_name().to_lower()
	var score: int = 1
	var re := RegEx.new()
	if gpu.contains("adreno"):
		re.compile("adreno[^0-9]*([0-9]{3})")
		var r := re.search(gpu)
		if r:
			var n: int = r.get_string(1).to_int()
			if n >= 730:
				score = 3
			elif n >= 650:
				score = 2
			elif n >= 610:
				score = 1
			else:
				score = 0
	elif gpu.contains("immortalis"):
		score = 3
	elif gpu.contains("mali"):
		re.compile("mali-g([0-9]+)")
		var r2 := re.search(gpu)
		if r2:
			var n2: int = r2.get_string(1).to_int()
			# G71..G78 是旧编号（中高端），G310..G720 是新编号
			if n2 >= 710 or (n2 >= 77 and n2 < 100):
				score = 2
			elif n2 >= 610 or (n2 >= 72 and n2 < 100):
				score = 1
			else:
				score = 0
	elif gpu.contains("xclipse"):
		score = 2
	if mem_gb > 0.0:
		if mem_gb < 3.5:
			score = mini(score, 0)
		elif mem_gb < 5.5:
			score = mini(score, 1)
		elif mem_gb < 7.5:
			score = mini(score, 2)
	return clampi(score, 0, 3)


# ---------------- 应用 ----------------

func _set_tier(t: int, why: String) -> void:
	t = clampi(t, 0, 3)
	var old: int = tier
	tier = t
	_apply_all()
	_reset_window()
	if old != t:
		_log("切档：%s → %s（%s）" % [NAMES[old], NAMES[t], why])
	changed.emit()


func _apply_all() -> void:
	var p: Dictionary = TIERS[tier]
	Engine.max_fps = fps
	RenderingServer.directional_shadow_atlas_set_size(int(p["shadow"]), true)
	RenderingServer.directional_soft_shadow_filter_set_quality(int(p["soft"]))
	RenderingServer.positional_soft_shadow_filter_set_quality(int(p["soft"]))
	_apply_root()
	_walk(get_tree().root)


func _apply_root() -> void:
	var win: Window = get_tree().root
	var p: Dictionary = TIERS[tier]
	var h: int = int(p["h"])
	var sh: float = float(maxi(win.size.y, 1))
	# 两个上限取小的：按像素高（iPad 等高分屏不至于太重）、按比例（低分屏手机上低档也确实更省）
	var sc: float = float(p["frac"])
	if h > 0:
		sc = minf(sc, float(h) / sh)
	sc = clampf(sc, 0.5, 1.0)
	win.scaling_3d_scale = sc
	# Godot 4.3 的 Mobile 渲染器只支持双线性放大（FSR 只在 Forward+ 里有，实测会报错）
	win.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	win.msaa_3d = _msaa()
	win.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if bool(p["fxaa"]) else Viewport.SCREEN_SPACE_AA_DISABLED
	win.mesh_lod_threshold = float(p["lod"])
	if not _measure_on:
		RenderingServer.viewport_set_measure_render_time(win.get_viewport_rid(), true)
		_measure_on = true
	_update_ui_k.call_deferred()
	if not win.size_changed.is_connected(_apply_root):
		win.size_changed.connect(_apply_root)


func _msaa() -> Viewport.MSAA:
	return mini(int(TIERS[tier]["msaa"]), _msaa_cap) as Viewport.MSAA


func _walk(n: Node) -> void:
	_apply_node(n)
	for c in n.get_children():
		_walk(c)


# 新节点进树后（各脚本在 _ready 里设完自己的值）再统一按档调整
func _on_node_added(n: Node) -> void:
	if n is SubViewport or n is DirectionalLight3D or n is CPUParticles3D or n is CPUParticles2D or n is GPUParticles3D:
		_apply_node.call_deferred(n)
	elif n is Control or n is Sprite2D:
		_hi_queue.append(n)
		if _hi_queue.size() == 1:
			_hi_flush.call_deferred()
	# 场景脚本常在 _ready 里改主画面的抗锯齿（如战斗里设 2X），统一在这一帧末尾按档改回来
	if not _pending:
		_pending = true
		_root_again.call_deferred()


func _root_again() -> void:
	_pending = false
	_update_ui_k()
	var win: Window = get_tree().root
	var p: Dictionary = TIERS[tier]
	if win.msaa_3d != _msaa():
		win.msaa_3d = _msaa()
	var aa: int = Viewport.SCREEN_SPACE_AA_FXAA if bool(p["fxaa"]) else Viewport.SCREEN_SPACE_AA_DISABLED
	if win.screen_space_aa != aa:
		win.screen_space_aa = aa


func _apply_node(n: Node) -> void:
	if not is_instance_valid(n) or not n.is_inside_tree():
		return
	var p: Dictionary = TIERS[tier]
	if n is SubViewport:
		var vp := n as SubViewport
		if not vp.has_meta("zg_msaa"):
			vp.set_meta("zg_msaa", int(vp.msaa_3d))
		vp.msaa_3d = mini(int(vp.get_meta("zg_msaa")), int(p["sub_msaa"])) as Viewport.MSAA
		vp.mesh_lod_threshold = float(p["lod"])
	elif n is DirectionalLight3D:
		var l := n as DirectionalLight3D
		if not l.has_meta("zg_mode"):
			l.set_meta("zg_mode", int(l.directional_shadow_mode))
		var mode: int = int(l.get_meta("zg_mode"))
		# 流畅档：四段阴影减成两段
		if tier == 0 and mode == DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS:
			mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		l.directional_shadow_mode = mode as DirectionalLight3D.ShadowMode
	elif n is CPUParticles3D or n is CPUParticles2D:
		if not n.has_meta("zg_amount"):
			n.set_meta("zg_amount", int(n.amount))
		var want: int = maxi(1, roundi(float(n.get_meta("zg_amount")) * float(p["parts"])))
		if int(n.amount) != want:
			n.amount = want
	elif n is GPUParticles3D:
		(n as GPUParticles3D).amount_ratio = float(p["parts"])


# ---------------- 界面图高清：有「名字@2x.png」就换上 ----------------
# 界面按 1280x720 设计，手机上放大 1.6～2.2 倍显示，原尺寸的图会糊。
# 美术图旁边放一张两倍（或三倍）像素的「名字@2x.png」/「名字@3x.png」，这里自动换上，显示尺寸不变、只是更清楚。
# 不用改任何界面代码：图片节点和按钮/面板的贴图样式进树时自动换。屏幕不放大（电脑 720p）时不换，省内存。

var _hi_cache: Dictionary = {}
var _hi_queue: Array = []
var _ui_k: float = 1.0       # 界面放大倍数（物理像素 / 设计像素）
const _SB_NAMES: Array = ["panel", "normal", "hover", "pressed", "disabled", "focus"]


func hi(t: Texture2D) -> Texture2D:
	if t == null or t is ImageTexture:
		return t
	var p: String = t.resource_path
	if p == "" or not p.begins_with("res://"):
		return t
	if _hi_cache.has(p):
		return _hi_cache[p]
	var res: Texture2D = t
	for k in [3, 2]:
		var hp: String = p.get_basename() + "@%dx." % k + p.get_extension()
		if ResourceLoader.exists(hp):
			var big: Texture2D = load(hp)
			var img: Image = big.get_image() if big != null else null
			if img != null and not img.is_empty():
				var it := ImageTexture.create_from_image(img)
				it.set_size_override(Vector2i(t.get_size()))
				res = it
			break
	_hi_cache[p] = res
	return res


func _hi_flush() -> void:
	var q: Array = _hi_queue
	_hi_queue = []
	_update_ui_k()
	if _ui_k <= 1.15:
		return
	for n in q:
		if is_instance_valid(n):
			_hi_node(n)


func _hi_node(n: Node) -> void:
	if n is TextureRect:
		(n as TextureRect).texture = hi((n as TextureRect).texture)
	elif n is TextureButton:
		var tb := n as TextureButton
		tb.texture_normal = hi(tb.texture_normal)
		tb.texture_pressed = hi(tb.texture_pressed)
		tb.texture_hover = hi(tb.texture_hover)
		tb.texture_disabled = hi(tb.texture_disabled)
	elif n is NinePatchRect:
		(n as NinePatchRect).texture = hi((n as NinePatchRect).texture)
	elif n is Sprite2D:
		(n as Sprite2D).texture = hi((n as Sprite2D).texture)
	if n is Control:
		var c := n as Control
		for sn in _SB_NAMES:
			if c.has_theme_stylebox_override(sn):
				var sb: StyleBox = c.get_theme_stylebox(sn)
				if sb is StyleBoxTexture:
					(sb as StyleBoxTexture).texture = hi((sb as StyleBoxTexture).texture)


func _update_ui_k() -> void:
	var win: Window = get_tree().root
	var cs: Vector2i = win.content_scale_size
	_ui_k = 1.0 if cs.y <= 0 else float(win.size.y) / float(cs.y)
	if "--gfx-hi" in OS.get_cmdline_user_args():
		_ui_k = 2.0   # 测试：电脑上也换


# ---------------- 自动：按实测帧率调档 ----------------

func _reset_window() -> void:
	_win_t = 0.0
	_win_frames = 0
	_win_bad = 0
	_good_t = 0.0
	_settle = 3.0


var _root_t: float = 0.0


func _process(dt: float) -> void:
	_root_t -= dt
	if _root_t <= 0.0:
		_root_t = 0.5
		_root_again()
	var sc: Node = get_tree().current_scene
	if sc != _scene:
		_scene = sc
		_reset_window()
	if not auto_mode or forced or not adapt:
		return
	if _settle > 0.0:
		_settle -= dt
		return
	if dt > 0.25:   # 加载、切后台造成的单次长卡不算进平均
		return
	_win_t += dt
	_win_frames += 1
	if _win_t < 4.0:
		return
	var avg: float = float(_win_frames) / _win_t
	var target: float = float(fps)
	var vp_rid: RID = get_tree().root.get_viewport_rid()
	var gpu_ms: float = RenderingServer.viewport_get_measured_render_time_gpu(vp_rid)
	var cpu_ms: float = RenderingServer.viewport_get_measured_render_time_cpu(vp_rid) + RenderingServer.get_frame_setup_time_cpu()
	_win_t = 0.0
	_win_frames = 0
	if avg < target * 0.82:
		_win_bad += 1
		_good_t = 0.0
		if _win_bad >= 2 and tier > 0:
			_dropped = true
			auto_tier = tier - 1
			_set_tier(auto_tier, "自动：平均 %.1f 帧，低于目标 %d" % [avg, fps])
			_save()
		return
	_win_bad = 0
	# 升档：帧率稳、渲染只用了不到一半的时间，连续 30 秒；每次启动最多升一次，降过就不升
	var budget: float = 1000.0 / target
	if avg >= target * 0.95 and gpu_ms > 0.0 and gpu_ms < budget * 0.45 and cpu_ms < budget * 0.45:
		_good_t += 4.0
	else:
		_good_t = 0.0
	if _good_t >= 30.0 and not _dropped and not _raised and tier < 3 and tier < device_tier + 1:
		_raised = true
		auto_tier = tier + 1
		_set_tier(auto_tier, "自动：GPU %.1fms / CPU %.1fms，余量充足" % [gpu_ms, cpu_ms])
		_save()


func _save() -> void:
	if forced:
		return
	var cf := ConfigFile.new()
	cf.set_value("gfx", "auto", auto_mode)
	cf.set_value("gfx", "tier", manual_tier)
	cf.set_value("gfx", "auto_tier", auto_tier)
	cf.set_value("gfx", "fps", fps)
	cf.set_value("gfx", "model", OS.get_model_name())
	cf.save(CFG)


func _log(s: String) -> void:
	if log_on:
		print("[画质] ", s)
