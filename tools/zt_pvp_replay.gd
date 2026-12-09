extends SceneTree
# 3v3 联机测试录屏：把某台客户端实测时逐帧记下的“画面上每个角色的显示位置”按原时间重新渲染出来。
# 为什么要这样录：云端没有显卡，软件渲染只有每秒 7~8 帧，直接录屏会把渲染慢误当成网络卡；
# 而客户端实测时是无界面以每秒 60 帧运行的，记下的就是它每一帧真正要显示的位置。重放只负责把这些位置画出来，不改任何数据。
#   godot --path . --write-movie out.avi --fixed-fps 30 --resolution 960x540 --script res://tools/zt_pvp_replay.gd -- --trace=c0.trace [--naive] [--label=文字]
#   --naive：改画同一时刻“收到就直接摆过去、自己的角色也等服务器”的旧做法（对照组）

const R = preload("res://scripts/pvp/pvp_rules.gd")
var frames: Array = []
var events: Array = []
var slot: int = 0
var naive: bool = false
var label: String = ""
var view: Node3D
var t: float = 0.0
var fi: int = 0
var ei: int = 0
var tag: Label
var started: bool = false
var dur: float = 0.0
var t_start: float = 0.0


func _initialize() -> void:
	var path: String = ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--trace="):
			path = a.substr(8)
		elif a == "--naive":
			naive = true
		elif a.begins_with("--dur="):
			dur = float(a.substr(6))
		elif a.begins_with("--label="):
			label = a.substr(8)
	var f := FileAccess.open(path, FileAccess.READ)
	while not f.eof_reached():
		var line: String = f.get_line()
		if line.strip_edges() == "":
			continue
		var d: Dictionary = JSON.parse_string(line)
		if d.has("hdr"):
			slot = int(d["hdr"]["slot"])
		elif d.has("f"):
			frames.append(d)
		elif d.has("ev"):
			events.append(d)
	var root3 := Node3D.new()
	root.add_child(root3)
	view = load("res://scripts/pvp/pvp_view.gd").new()
	root3.add_child(view)
	view.self_like_others = naive
	view.setup(slot)
	var layer := CanvasLayer.new()
	layer.layer = 5
	root.add_child(layer)
	tag = Label.new()
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray(["PingFang SC", "Noto Sans CJK SC", "Microsoft YaHei", "WenQuanYi Zen Hei", "sans-serif"])
	sf.font_weight = 900
	tag.add_theme_font_override("font", sf)
	tag.add_theme_font_size_override("font_size", 24)
	tag.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	tag.add_theme_constant_override("outline_size", 8)
	tag.position = Vector2(16, 46)
	tag.text = label
	layer.add_child(tag)
	if not frames.is_empty():
		t = float(frames[0]["t"])
		t_start = t


func _process(dt: float) -> bool:
	if frames.is_empty():
		return true
	t += dt
	while fi + 1 < frames.size() and float(frames[fi + 1]["t"]) <= t:
		fi += 1
	var fr: Dictionary = frames[fi]
	var render: Dictionary = {}
	for row in fr["f"]:
		var s: int = int(row[0])
		var pos := Vector3(float(row[1]), 0, float(row[2]))
		if naive:
			pos = Vector3(float(row[8]), 0, float(row[9]))
		render[s] = {"slot": s, "team": R.team_of(s), "pos": pos, "yaw": float(row[3]), "down": int(row[4]) == 1, "moving": int(row[5]) == 1, "atk_n": int(row[6]), "hp": float(row[7])}
	while ei < events.size() and float(events[ei]["t"]) <= t:
		var e: Array = events[ei]["ev"]
		match String(e[0]):
			"hit":
				view.on_hit(int(e[1]), int(e[2]), float(e[3]), float(e[4]), int(e[1]) == slot or int(e[2]) == slot)
			"ko":
				view.on_ko(int(e[1]), int(e[2]))
			"swing":
				if not naive:
					view.local_swing(slot, Vector3(float(e[2]), 0, float(e[3])), float(e[4]))
			"end":
				view.on_end(e[1], slot)
		ei += 1
	view.frame(dt, render, slot, {"time": fr["tl"], "score": fr["sc"], "ping": fr["ping"], "ammo": fr["ammo"], "hp": 100.0})
	if dur > 0.0 and t - t_start > dur:
		return true
	return fi >= frames.size() - 1 and t > float(frames[frames.size() - 1]["t"]) + 2.0
