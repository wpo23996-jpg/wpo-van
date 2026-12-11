extends SceneTree
# 高清检查：在手机分辨率下打开一个场景，找出被放大显示（会糊）的界面图。
# 对每张显示中的图：屏幕上实际占多少物理像素 ÷ 图本身多少像素 = 放大倍数；> 1.1 就会发糊。
#   xvfb-run -a -s "-screen 0 2532x1170x24" godot --path . --resolution 2532x1170 \
#     --script res://tools/zt_gfx_audit.gd -- --nosplash --scene=res://zt_menu.tscn --at=90 --out=/tmp/audit.txt [--pages=settings,gfx,wardrobe]
# 输出：每张图一行「最大放大倍数  图片尺寸  屏幕上尺寸  路径  节点」，按倍数从大到小。

var scene_path: String = "res://zt_menu.tscn"
var at: int = 90
var out: String = "/tmp/zt_gfx_audit.txt"
var pages: Array = []
var n: int = 0
var worst: Dictionary = {}   # 路径 -> [倍数, 图尺寸, 屏幕尺寸, 节点路径]


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--scene="):
			scene_path = a.substr(8)
		elif a.begins_with("--at="):
			at = int(a.substr(5))
		elif a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--pages="):
			pages = Array(a.substr(8).split(","))
	change_scene_to_file(scene_path)


func _process(_dt: float) -> bool:
	n += 1
	# 每一页停 30 帧再量（弹窗动画放完）
	var idx: int = (n - at) / 30
	if n >= at and (n - at) % 30 == 29:
		_scan(root)
		if idx < pages.size() and current_scene != null and current_scene.has_method("_open"):
			current_scene.call("_open", String(pages[idx]))
		elif idx >= pages.size():
			_write()
			return true
	return false


func _tex_path(t: Texture2D) -> String:
	if t == null:
		return ""
	if t is AtlasTexture:
		return _tex_path((t as AtlasTexture).atlas) + "(atlas)"
	return t.resource_path if t.resource_path != "" else "<%s>" % t.get_class()


func _note(t: Texture2D, src: Vector2, screen: Vector2, who: Node) -> void:
	if t == null or src.x <= 0.0 or src.y <= 0.0 or screen.x < 8.0 or screen.y < 8.0:
		return
	var k: float = maxf(screen.x / src.x, screen.y / src.y)
	var p: String = _tex_path(t)
	if p.begins_with("<ViewportTexture") or p.begins_with("<ImageTexture"):
		return   # 运行时画出来的（3D 小窗、字），不算图片素材
	if not worst.has(p) or float(worst[p][0]) < k:
		worst[p] = [k, src, screen, str(who.get_path())]


func _scan(nd: Node) -> void:
	if nd is CanvasItem and not (nd as CanvasItem).is_visible_in_tree():
		return
	if nd is Control:
		var c := nd as Control
		var xf: Transform2D = root.get_final_transform() * c.get_global_transform_with_canvas()
		var sc := Vector2(xf.x.length(), xf.y.length())
		var on := c.size * sc
		if c is TextureRect and (c as TextureRect).texture != null:
			var tr := c as TextureRect
			var ts := Vector2(tr.texture.get_size())
			var shown := on
			if tr.stretch_mode in [TextureRect.STRETCH_KEEP_ASPECT, TextureRect.STRETCH_KEEP_ASPECT_CENTERED]:
				var f: float = minf(on.x / ts.x, on.y / ts.y)
				shown = ts * f
			elif tr.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_COVERED:
				var f2: float = maxf(on.x / ts.x, on.y / ts.y)
				shown = ts * f2
			elif tr.stretch_mode in [TextureRect.STRETCH_KEEP, TextureRect.STRETCH_KEEP_CENTERED, TextureRect.STRETCH_TILE]:
				shown = ts * sc
			_note(tr.texture, ts, shown, c)
		elif c is TextureButton and (c as TextureButton).texture_normal != null:
			var tb := c as TextureButton
			_note(tb.texture_normal, Vector2(tb.texture_normal.get_size()), on, c)
		elif c is NinePatchRect and (c as NinePatchRect).texture != null:
			# 九宫格：角按原倍数画，量角的放大（边距 × 缩放）
			var np := c as NinePatchRect
			_note(np.texture, Vector2(np.patch_margin_left + np.patch_margin_right, np.patch_margin_top + np.patch_margin_bottom),
				Vector2(np.patch_margin_left + np.patch_margin_right, np.patch_margin_top + np.patch_margin_bottom) * sc, c)
		for sn in ["panel", "normal"]:
			if c.has_theme_stylebox(sn):
				var sb: StyleBox = c.get_theme_stylebox(sn)
				if sb is StyleBoxTexture and (sb as StyleBoxTexture).texture != null:
					var st := sb as StyleBoxTexture
					var m := Vector2(st.texture_margin_left + st.texture_margin_right, st.texture_margin_top + st.texture_margin_bottom)
					var tsz := Vector2(st.texture.get_size())
					# 九宫格的角：屏幕上角的大小 = 边距 × 缩放；中间拉伸部分是纯色块，不算
					if m.x > 0.0 and m.y > 0.0:
						_note(st.texture, m, m * sc, c)
					else:
						_note(st.texture, tsz, on, c)
	elif nd is Sprite2D and (nd as Sprite2D).texture != null:
		var s := nd as Sprite2D
		var xf2: Transform2D = root.get_final_transform() * s.get_global_transform_with_canvas()
		var ts2 := Vector2(s.texture.get_size())
		if s.region_enabled:
			ts2 = s.region_rect.size
		ts2 /= Vector2(s.hframes, s.vframes)
		_note(s.texture, ts2, ts2 * Vector2(xf2.x.length(), xf2.y.length()), s)
	for ch in nd.get_children():
		_scan(ch)


func _write() -> void:
	var rows: Array = []
	for p in worst.keys():
		rows.append([float(worst[p][0]), p, worst[p][1], worst[p][2], worst[p][3]])
	rows.sort_custom(func(a, b): return a[0] > b[0])
	var f := FileAccess.open(out, FileAccess.WRITE)
	var win := root.size
	f.store_line("窗口 %dx%d，界面缩放 %.3f；倍数 > 1.10 会发糊" % [win.x, win.y, float(win.y) / float(root.content_scale_size.y if root.content_scale_size.y > 0 else win.y)])
	for r in rows:
		var ss: Vector2 = r[3]
		f.store_line("%.2f\t%dx%d\t%dx%d\t%s\t%s" % [r[0], int(r[2].x), int(r[2].y), int(ss.x), int(ss.y), r[1], r[4]])
	f.close()
	print("ZTAUDIT wrote ", out, " rows=", rows.size())
