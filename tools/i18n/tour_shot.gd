extends SceneTree
# 多语言自查：一次启动依次切到大厅各页和弹窗并截图（配合 --lang=xx 用）。
# 步骤：页面名；#弹窗名；!region 服务器地区；!match 开始匹配（之后用 =1 =2 … 只等着拍，匹配成功会换到战斗场景）
#   godot --path . --resolution 1280x720 --fixed-fps 30 --script res://tools/i18n/tour_shot.gd -- --lang=en --nosplash --shot-dir=/tmp/x
var STEPS: Array = ["home", "modes", "pass", "shop", "workshop", "#settings", "#lang", "#wardrobe", "#team", "#evo_news", "#evo_dex", "#help", "#friends", "#club", "#chat", "#levels", "!board", "!profile", "!region", "!match", "=1", "=2", "=3", "=4", "=5", "=6", "=7", "=8", "=9", "=10"]
var out_dir: String = "/tmp"
var n: int = 0
var i: int = 0
const FIRST := 80
const GAP := 26

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot-dir="):
			out_dir = a.substr(11)
		elif a.begins_with("--steps="):
			STEPS = Array(a.substr(8).split(","))
	DirAccess.make_dir_recursive_absolute(out_dir)
	change_scene_to_file("res://zt_menu.tscn")

func _process(_dt: float) -> bool:
	n += 1
	var m: Node = current_scene
	if m == null or n < FIRST - GAP:
		return false
	var k: int = n - (FIRST - GAP)
	var idx: int = k / GAP
	var ph: int = k % GAP
	if idx >= STEPS.size():
		return true
	var st: String = STEPS[idx]
	if ph == 0:
		if st.begins_with("="):
			pass   # 只等着拍（匹配进行中）
		elif st == "!board" or st == "!profile":
			m.call("_close")
			m.call("_show_page", "home", true)
			m.get("rank_ui").call("open_board" if st == "!board" else "open_profile")
		elif st == "!region":
			m.call("_close")
			m.call("_show_page", "home", true)
			m.get("net_ui").call("_open_region")
		elif st == "!match":
			if m.get("net_ui") != null and m.get("net_ui").has_method("_close_region"):
				m.get("net_ui").call("_close_region")
			if m.get("rank_ui") != null and m.get("rank_ui").has_method("close"):
				m.get("rank_ui").call("close")
			m.call("_close")
			m.call("_show_page", "home", true)
			m.call("_matchmaking")
		elif st.begins_with("#"):
			m.call("_close")
			m.call("_show_page", "modes" if st == "#levels" else "home", true)
			m.call("_open", st.substr(1))
		else:
			m.call("_close")
			m.call("_show_page", st, true)
	elif ph == GAP - 1:
		root.get_viewport().get_texture().get_image().save_png(out_dir.path_join("%02d_%s.png" % [idx, st.trim_prefix("#").trim_prefix("!").trim_prefix("=")]))
	return false
