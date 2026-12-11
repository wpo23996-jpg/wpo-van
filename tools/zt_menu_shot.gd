extends SceneTree
# 给大厅 / 通行证拍截图：打开 zt_menu.tscn，按 --page= 切到指定页面，到指定帧存 PNG。
# --claim=帧号 会在那一帧点通行证里第一张可领取的卡，用来拍领取特效。
# --goto=帧号:页面 在那一帧切页；--every=总帧数 每帧都存，用来合成录像。
#   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --resolution 1280x720 --fixed-fps 30 \
#     --script res://tools/zt_menu_shot.gd -- --page=pass --shot-dir=/tmp/out --shot=pass:40
var shots: Array = []
var out_dir: String = "/tmp"
var n: int = 0
var last: int = 0
var claim_at: int = -1
var goto_at: int = -1
var goto_page: String = ""
var every: bool = false
var drags: Array = []  # --drags=帧:x1,y1,x2,y2,几帧;…  像手指一样按下、匀速拖到终点、抬起（最后 3 帧速度不变，能带出惯性）
var opens: Array = []  # --open=帧:弹窗名  在那一帧直接打开某个弹窗（如 settings、gfx），省得算按钮位置
var taps: Array = []   # --taps=帧:x,y;帧:x,y  在那一帧像手指一样按下，3 帧后抬起（走真实的点击，带按压回弹）

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot-dir="):
			out_dir = a.substr(11)
		elif a.begins_with("--shot="):
			var p: PackedStringArray = a.substr(7).split(":")
			shots.append({"name": p[0], "frame": int(p[1])})
			last = maxi(last, int(p[1]))
		elif a.begins_with("--goto="):
			var g: PackedStringArray = a.substr(7).split(":")
			goto_at = int(g[0])
			goto_page = g[1]
		elif a.begins_with("--every="):
			every = true
			last = maxi(last, int(a.substr(8)))
		elif a.begins_with("--taps="):
			for t in a.substr(7).split(";"):
				var tp: PackedStringArray = t.split(":")
				var xy: PackedStringArray = tp[1].split(",")
				taps.append({"frame": int(tp[0]), "pos": Vector2(float(xy[0]), float(xy[1]))})
		elif a.begins_with("--drags="):
			for t in a.substr(8).split(";"):
				var dp: PackedStringArray = t.split(":")
				var v: PackedStringArray = dp[1].split(",")
				drags.append({"frame": int(dp[0]), "a": Vector2(float(v[0]), float(v[1])), "b": Vector2(float(v[2]), float(v[3])), "n": int(v[4])})
		elif a.begins_with("--open="):
			var op: PackedStringArray = a.substr(7).split(":")
			opens.append({"frame": int(op[0]), "name": op[1]})
		elif a.begins_with("--claim="):
			claim_at = int(a.substr(8))
	DirAccess.make_dir_recursive_absolute(out_dir)
	change_scene_to_file("res://zt_menu.tscn")

func _process(_dt: float) -> bool:
	n += 1
	if n == claim_at and current_scene != null:
		# 模拟点一下通行证里第一张「点击领取」的卡
		var cards: Array = current_scene.get("pass_cards")
		if cards != null and cards.size() > 0:
			cards[0].emit_signal("pressed")
	if n == goto_at and current_scene != null:
		# 像玩家点按钮那样切页（带 0.22 秒滑动），用来录切屏
		if goto_page == "pass":
			current_scene.call("_pass_banner_tap")
		else:
			current_scene.call("_show_page", goto_page, false)
	for o in opens:
		if int(o["frame"]) == n and current_scene != null and current_scene.has_method("_open"):
			current_scene.call("_open", String(o["name"]))
	for t in taps:
		if int(t["frame"]) == n or int(t["frame"]) + 3 == n:
			var ev := InputEventMouseButton.new()
			ev.button_index = MOUSE_BUTTON_LEFT
			ev.position = t["pos"]
			ev.global_position = t["pos"]
			ev.pressed = int(t["frame"]) == n
			Input.warp_mouse(t["pos"])
			if "--touch" in OS.get_cmdline_user_args():
				# 像真手机：先来一个触摸事件，再来系统模拟出的鼠标事件（iOS 上两种都会送到界面）
				var te := InputEventScreenTouch.new()
				te.position = t["pos"]
				te.pressed = ev.pressed
				root.push_input(te)
			root.push_input(ev)
	for d in drags:
		var f0: int = int(d["frame"])
		var k: int = n - f0
		if k < 0 or k > int(d["n"]):
			continue
		var at: Vector2 = (d["a"] as Vector2).lerp(d["b"], float(k) / float(d["n"]))
		Input.warp_mouse(at)
		if k == 0:
			var e0 := InputEventMouseButton.new()
			e0.button_index = MOUSE_BUTTON_LEFT
			e0.position = at
			e0.global_position = at
			e0.pressed = true
			root.push_input(e0)
		else:
			var em := InputEventMouseMotion.new()
			em.position = at
			em.global_position = at
			em.button_mask = MOUSE_BUTTON_MASK_LEFT
			root.push_input(em)
		if k == int(d["n"]):
			var e1 := InputEventMouseButton.new()
			e1.button_index = MOUSE_BUTTON_LEFT
			e1.position = at
			e1.global_position = at
			e1.pressed = false
			root.push_input(e1)
	if every:
		root.get_viewport().get_texture().get_image().save_png(out_dir.path_join("f_%04d.png" % n))
	for s in shots:
		if int(s["frame"]) == n:
			var img: Image = root.get_viewport().get_texture().get_image()
			img.save_png(out_dir.path_join(String(s["name"]) + ".png"))
	return n > last
