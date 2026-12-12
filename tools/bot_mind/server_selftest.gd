extends SceneTree
# 联机服务器补位人机自测（不走网络）：全人机打一局，打印每个人机撤退、转圈、横移、大招和准星抖动统计。
#   godot --headless --path . -s res://tools/bot_mind/server_selftest.gd -- --mode=cheese
const M = preload("res://scripts/pvp/pvp_match.gd")
const L = preload("res://scripts/pvp/pvp_layout.gd")

func _init() -> void:
	var mode: String = "cheese"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--mode="):
			mode = a.substr(7)
	var all: Dictionary = str_to_var(FileAccess.get_file_as_string(L.BAKED))
	var base: String = {"stew": "cheese", "brew": "cheese", "ratking": "cheese", "swap": "soccer"}.get(mode, mode)
	var lay: Dictionary = {}
	for k in all.keys():
		if String(k).begins_with(base):
			lay = all[k]
			break
	var mt = M.new()
	var cap: int = 4 if mode == "guard" else 6
	var names: Array = []
	var ai: Array = []
	for i in cap:
		names.append("p%d" % i)
		ai.append(true)
	mt.setup(1, mode, 1, lay, names, ai, 1234, 1)
	var flee := {}
	var spin := {}
	var ult := {}
	var yawj := {}
	var n: int = 0
	while mt.winner == -2 and n < 30 * 200:
		mt.step()
		n += 1
		for s in cap:
			var bs: Dictionary = mt.bot_state[s]
			if bool(bs.get("flee", false)) and not bool(bs.get("_fl", false)):
				flee[s] = int(flee.get(s, 0)) + 1
			bs["_fl"] = bool(bs.get("flee", false))
			if float(bs.get("spin", 0.0)) > 0.45:
				spin[s] = int(spin.get(s, 0)) + 1
			var p: Dictionary = mt.players[s]
			ult[s] = int(p["ult_n"])
			var y: float = float(p["yaw"])
			yawj[s] = float(yawj.get(s, 0.0)) + absf(angle_difference(float(p.get("_y", y)), y))
			p["_y"] = y
	print("SELFTEST mode=", mode, " ticks=", n, " winner=", mt.winner, " board=", JSON.stringify(mt.board()).left(300))
	for s in cap:
		print("  slot ", s, " flee=", flee.get(s, 0), " spin=", spin.get(s, 0), " ult=", ult.get(s, 0), " kos=", mt.players[s]["kos"], " deaths=", mt.players[s]["deaths"], " yaw_turn_per_s=", snappedf(float(yawj.get(s, 0.0)) / (n / 30.0), 0.01))
	quit()
