extends SceneTree
# 出包前“像真人一样点手机”的自检：按步骤文件一步步点按钮、拖动、截图。
# 点击走的是和 iPhone 一样的路：只送触摸事件，由引擎自己再模拟出鼠标事件（一次点击 = 触摸 + 模拟鼠标两个信号）。
# 用法：
#   xvfb-run -a -s "-screen 0 1700x1000x24" godot --path . --audio-driver Dummy --rendering-driver vulkan \
#     --resolution 1559x720 --fixed-fps 30 --script res://tools/ios/zt_tap_tour.gd -- \
#     --nosplash --safe=87,0,87,39 --steps=res://tools/ios/tour_steps.txt --out=/tmp/tour
# 步骤文件一行一步（# 开头是注释）：
#   shot 名字              截图
#   wait 帧数              等待
#   tap 文字               点屏幕上看得见的、文字里含这段字的控件（多个时点最上层的那个）
#   tapn 文字 第几个        同上，按出现顺序点第几个（从 1 数）
#   tapany 文字1|文字2      哪个先找到点哪个
#   tapxy x y              按 1280x720 设计坐标点
#   tapwin x y             按窗口像素点（照截图上量的位置，用于没有文字的图标按钮）
#   untilscene 场景名 帧数   一直等到切进这个场景（比如 zt_arena）
#   drag x1 y1 x2 y2 帧数   按住拖动（设计坐标）
#   hold x1 y1 x2 y2 帧数   按住从 1 拖到 2 后一直按着，直到帧数用完才松手（摇杆）
#   expect 文字             检查屏幕上看得见这段字，看不见记一条失败
#   call 方法 [参数]        直接调当前场景的方法（只在没有按钮可点时用）
#   until 文字 最多帧数      一直等到看得见这段字
#   scene                  记下当前场景
#   tapnode 节点名          按节点名字点（图标按钮没有字时用）
#   aim dx dy 帧数 截图名    按住攻击摇杆往 (dx,dy) 拖，松手前一帧截图（看瞄准指示/投掷落点），松手即出手
#   dragnode 节点名 起 终 帧数  在按名字找到的控件上横向拖（起、终是控件宽度的比例，比如回放进度条 ReplayTrack 0.1 0.6 20）
# 输出：每张截图 PNG，和 tour_log.txt（每步结果，失败的以 FAIL 开头）。

var steps: Array = []
var out_dir: String = "/tmp/tour"
var i: int = 0
var wait_left: int = 0
var frame: int = 0
var log_lines: PackedStringArray = []
var fails: int = 0
var active: Dictionary = {}   # 正在进行的拖动 / 按住
var until_text: String = ""
var until_scene: String = ""
var until_left: int = 0
var shot_n: int = 0


func _initialize() -> void:
	var steps_path: String = "res://tools/ios/tour_steps.txt"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--steps="):
			steps_path = a.substr(8)
		elif a.begins_with("--out="):
			out_dir = a.substr(6)
	DirAccess.make_dir_recursive_absolute(out_dir)
	var f := FileAccess.open(steps_path, FileAccess.READ)
	if f == null:
		_log("FAIL 找不到步骤文件 " + steps_path)
		return
	for ln in f.get_as_text().split("\n"):
		var t: String = ln.strip_edges()
		if t == "" or t.begins_with("#"):
			continue
		steps.append(t)
	change_scene_to_file("res://zt_menu.tscn")
	wait_left = 90


func _log(s: String) -> void:
	var line: String = "[%05d] %s" % [frame, s]
	print("TOUR " + line)
	log_lines.append(line)
	if s.begins_with("FAIL"):
		fails += 1


func _process(_dt: float) -> bool:
	frame += 1
	_run_active()
	if until_scene != "":
		until_left -= 1
		if current_scene != null and current_scene.scene_file_path.find(until_scene) >= 0:
			_log("ok untilscene 进入 " + until_scene)
			until_scene = ""
		elif until_left <= 0:
			_log("FAIL untilscene 一直没进 " + until_scene)
			until_scene = ""
		return false
	if until_text != "":
		until_left -= 1
		var seen: bool = false
		for w in until_text.split("|"):
			if _find(w, 0) != null:
				seen = true
		if seen:
			_log("ok until 看到「%s」" % until_text)
			until_text = ""
		elif until_left <= 0:
			_log("FAIL until 一直没看到「%s」" % until_text)
			until_text = ""
		return false
	if not active.is_empty() or wait_left > 0:
		wait_left = maxi(0, wait_left - 1)
		return false
	if i >= steps.size():
		_log("完成：%d 步，失败 %d 条" % [steps.size(), fails])
		var lf := FileAccess.open(out_dir.path_join("tour_log.txt"), FileAccess.WRITE)
		lf.store_string("\n".join(log_lines) + "\n")
		lf.close()
		return true
	var st: String = steps[i]
	i += 1
	_do(st)
	return false


func _do(st: String) -> void:
	var sp: int = st.find(" ")
	var cmd: String = st if sp < 0 else st.substr(0, sp)
	var arg: String = "" if sp < 0 else st.substr(sp + 1).strip_edges()
	var nums: PackedFloat64Array = []
	for p in arg.split(" ", false):
		nums.append(float(p))
	match cmd:
		"shot":
			shot_n += 1
			var img: Image = root.get_viewport().get_texture().get_image()
			var fn: String = "%03d_%s.png" % [shot_n, arg]
			img.save_png(out_dir.path_join(fn))
			_log("shot " + fn)
		"wait":
			wait_left = int(arg)
		"tap", "tapn", "tapany", "tapopt":
			var want: String = arg
			var nth: int = 0
			if cmd == "tapn":
				var k: int = arg.rfind(" ")
				want = arg.substr(0, k)
				nth = int(arg.substr(k + 1))
			var c: Control = null
			for w in want.split("|"):
				c = _find(w, nth)
				if c != null:
					break
			if c == null and cmd == "tapopt":
				_log("tapopt 没有「%s」，跳过" % want)
				return
			if c == null:
				_log("FAIL tap 找不到「%s」" % want)
				return
			var at: Vector2 = _center(c)
			_tap(at)
			_log("tap 「%s」 at %s (%s)" % [want, at.round(), c.get_path()])
			wait_left = 24
		"tapwin":
			var at3: Vector2 = Vector2(nums[0], nums[1])
			_tap(at3)
			_log("tapwin %s" % arg)
			wait_left = 24
		"untilscene":
			var k3: int = arg.rfind(" ")
			until_scene = arg.substr(0, k3)
			until_left = int(arg.substr(k3 + 1))
		"tapxy":
			var at2: Vector2 = _design(Vector2(nums[0], nums[1]))
			_tap(at2)
			_log("tapxy %s -> %s" % [arg, at2.round()])
			wait_left = 24
		"drag", "hold":
			active = {"a": _design(Vector2(nums[0], nums[1])), "b": _design(Vector2(nums[2], nums[3])), "n": int(nums[4]), "k": 0, "hold": cmd == "hold"}
			_log("%s %s" % [cmd, arg])
		"tapnode":
			# tapnode 节点名：按节点名字点（按钮换成图标、没有字时用，比如回放的 ReplayBack、战绩第 1 行的 BattleReplay1）
			var nd2: Node = current_scene.find_child(arg.strip_edges(), true, false) if current_scene != null else null
			if not (nd2 is Control) or not (nd2 as Control).is_visible_in_tree():
				_log("FAIL tapnode 找不到 " + arg)
				return
			# 在滚动列表里、被挡在外面：先滚到能看见（相当于真人先把列表划到那一行），下一帧再点
			var scn: Node = nd2.get_parent()
			while scn != null and not (scn is ScrollContainer):
				scn = scn.get_parent()
			if scn is ScrollContainer:
				var vis: Rect2 = (scn as Control).get_global_rect()
				if not vis.encloses((nd2 as Control).get_global_rect()):
					(scn as ScrollContainer).ensure_control_visible(nd2)
					_log("tapnode %s 先滚到能看见" % arg)
					i -= 1   # 这一步下一帧再做一次
					wait_left = 10
					return
			_tap(_center(nd2))
			_log("tapnode %s at %s" % [arg, _center(nd2).round()])
			wait_left = 24
		"dragnode":
			# dragnode 节点名 起点比例 终点比例 帧数：在某个控件（按名字找，比如回放进度条 ReplayTrack）上横向拖动
			var ps: PackedStringArray = arg.split(" ", false)
			var nd: Node = current_scene.find_child(ps[0], true, false) if current_scene != null else null
			if not (nd is Control):
				_log("FAIL dragnode 找不到 " + ps[0])
				return
			var cc: Control = nd
			var cxf2: Transform2D = cc.get_viewport().get_screen_transform() * cc.get_global_transform_with_canvas()
			var y: float = cc.size.y * 0.5
			active = {"a": cxf2 * Vector2(cc.size.x * float(ps[1]), y), "b": cxf2 * Vector2(cc.size.x * float(ps[2]), y), "n": int(ps[3]), "k": 0, "hold": false}
			_log("dragnode " + arg)
		"stick", "fire", "ult", "aim":
			# 战斗按钮按战场自己算的位置点（随安全区变），坐标从战场画布换算到窗口
			var sc2: Node = current_scene
			if sc2 == null or not sc2.has_method("_stick_home"):
				_log("FAIL %s 当前不在战场" % cmd)
				return
			var cxf: Transform2D = root.get_screen_transform() * root.get_canvas_transform()
			if cmd == "stick":
				var h: Vector2 = sc2.call("_stick_home", true)
				active = {"a": cxf * h, "b": cxf * (h + Vector2(nums[0], nums[1])), "n": int(nums[2]), "k": 0, "hold": true}
			elif cmd == "aim":
				# 攻击摇杆按住拖向 (dx, dy)，松手前一帧截图（看瞄准指示）：aim dx dy 帧数 截图名
				var ha: Vector2 = sc2.call("_stick_home", false)
				var an: PackedStringArray = arg.split(" ", false)
				active = {"a": cxf * ha, "b": cxf * (ha + Vector2(nums[0], nums[1])), "n": int(nums[2]), "k": 0, "hold": true, "shot": an[3] if an.size() > 3 else ""}
			elif cmd == "fire":
				_tap(cxf * sc2.call("_stick_home", false))
				wait_left = 24
			else:
				_tap(cxf * sc2.call("_ult_home"))
				wait_left = 24
			_log("%s %s" % [cmd, arg])
		"chef":
			var sc3: Node = current_scene
			var ch = sc3.get("chef") if sc3 != null else null
			if ch is Dictionary and not ch.is_empty():
				_log("chef 位置 %s 状态 %s 弹药 %s" % [str(ch.get("pos")), str(ch.get("state")), str(ch.get("ammo"))])
			else:
				_log("FAIL chef 读不到主厨")
		"expect":
			if _find(arg, 0) != null:
				_log("ok expect 看到「%s」" % arg)
			else:
				_log("FAIL expect 看不到「%s」" % arg)
		"until":
			var k2: int = arg.rfind(" ")
			until_text = arg.substr(0, k2)
			until_left = int(arg.substr(k2 + 1))
		"call":
			var parts: PackedStringArray = arg.split(" ", false)
			var sc: Node = current_scene
			if sc != null and sc.has_method(parts[0]):
				var args: Array = []
				for q in parts.slice(1):
					args.append(true if q == "true" else (false if q == "false" else q))
				sc.callv(parts[0], args)
				_log("call " + arg)
			else:
				_log("FAIL call 当前场景没有 " + parts[0])
			wait_left = 24
		"scene":
			_log("scene " + (current_scene.scene_file_path if current_scene != null else "<none>"))
		_:
			_log("FAIL 不认识的步骤 " + st)


# ---------- 找控件 ----------

func _visible(c: Control) -> bool:
	if not c.is_visible_in_tree():
		return false
	var n: Node = c
	while n != null:
		if n is CanvasItem and (n as CanvasItem).modulate.a < 0.05:
			return false
		n = n.get_parent()
	var cen: Vector2 = _center(c)
	# 被裁剪的父节点（滚动列表、拖动条）挡住的不算看得见：手指点不到
	var p: Node = c.get_parent()
	while p != null:
		if p is Control and (p as Control).clip_contents:
			var pc: Control = p
			var pxf: Transform2D = pc.get_viewport().get_screen_transform() * pc.get_global_transform_with_canvas()
			var pr: Rect2 = pxf * Rect2(Vector2.ZERO, pc.size)
			if not pr.has_point(cen):
				return false
		p = p.get_parent()
	var r: Rect2 = Rect2(cen - Vector2(1, 1), Vector2(2, 2))
	return Rect2(Vector2.ZERO, Vector2(root.size)).intersects(r)


func _find(want: String, nth: int) -> Control:
	var hits: Array = []
	_collect(root, want, hits)
	if hits.is_empty():
		return null
	# 文字完全一样的优先（「好友」不要点到「推荐好友」）
	var exact: Array = hits.filter(func(h): return String(h.get("text")).strip_edges() == want or _shown(h).strip_edges() == want)
	if not exact.is_empty():
		hits = exact
	if nth > 0:
		return hits[nth - 1] if nth <= hits.size() else null
	return hits[hits.size() - 1]


func _collect(n: Node, want: String, hits: Array) -> void:
	if n is Control:
		var c: Control = n
		var t = c.get("text")
		if t is String and (String(t).find(want) >= 0 or _shown(c).find(want) >= 0) and _visible(c):
			hits.append(c)
	for ch in n.get_children():
		_collect(ch, want, hits)


# 屏幕上实际显示的字（自动翻译开着时 text 是原文，显示的是译文，比如简体中文界面的改名）
func _shown(c: Control) -> String:
	var t = c.get("text")
	if not (t is String):
		return ""
	# 果冻皮肤把「×」关闭键换成了红叉软糖图（文字清空），当成「×」
	if String(t) == "" and c is Button:
		for ch in c.get_children():
			if ch is TextureRect and (ch as TextureRect).texture != null and (ch as TextureRect).texture.resource_path.ends_with("btn_close.png"):
				return "×"
	if c.auto_translate_mode == Node.AUTO_TRANSLATE_MODE_DISABLED:
		return String(t)
	return String(c.atr(String(t)))


func _center(c: Control) -> Vector2:
	var xf: Transform2D = c.get_viewport().get_screen_transform() * c.get_global_transform_with_canvas()
	return xf * (c.size * 0.5)


func _design(p: Vector2) -> Vector2:
	return root.get_screen_transform() * p


# ---------- 像手指一样输入：只送触摸，鼠标由引擎模拟（和 iPhone 一样） ----------

func _touch(at: Vector2, pressed: bool) -> void:
	var te := InputEventScreenTouch.new()
	te.index = 0
	te.position = at
	te.pressed = pressed
	Input.parse_input_event(te)


func _tap(at: Vector2) -> void:
	_touch(at, true)
	active = {"a": at, "b": at, "n": 3, "k": 0, "hold": false, "tap": true}


func _run_active() -> void:
	if active.is_empty():
		return
	var k: int = int(active["k"])
	var n: int = int(active["n"])
	var a: Vector2 = active["a"]
	var b: Vector2 = active["b"]
	if active.has("tap"):
		if k >= n:
			_touch(a, false)
			active = {}
			return
		active["k"] = k + 1
		return
	var move_n: int = n if not bool(active["hold"]) else mini(n, 12)
	var at: Vector2 = a.lerp(b, clampf(float(k) / float(maxi(1, move_n)), 0.0, 1.0))
	if k == 0:
		_touch(at, true)
	else:
		var dr := InputEventScreenDrag.new()
		dr.index = 0
		dr.position = at
		dr.relative = at - a.lerp(b, clampf(float(k - 1) / float(maxi(1, move_n)), 0.0, 1.0))
		Input.parse_input_event(dr)
	if k == n - 1 and String(active.get("shot", "")) != "":
		shot_n += 1
		var fn: String = "%03d_%s.png" % [shot_n, String(active["shot"])]
		root.get_viewport().get_texture().get_image().save_png(out_dir.path_join(fn))
		_log("shot " + fn)
	if k >= n:
		_touch(at, false)
		active = {}
		return
	active["k"] = k + 1
