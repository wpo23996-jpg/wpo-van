extends SceneTree
# 大锅换规则服务器自测（不连网络）：读地图 → pvp_match 全人机 brew 一局 → 每 10 秒打印比分和锅的状态，打完打印结果。
#   godot --headless --path . --script res://tools/brew_art/server_selftest.gd
const L = preload("res://scripts/pvp/pvp_layout.gd")
const M = preload("res://scripts/pvp/pvp_match.gd")
var mt
var n: int = 0

var ready_: bool = false

func _initialize() -> void:
	_go()

func _go() -> void:
	var lay: Dictionary = await L.extract(self, "brew", 1)
	mt = M.new()
	mt.setup(1, "brew", 1, lay, ["a", "b", "c", "d", "e", "f"], [true, true, true, true, true, true], 12345, 1)
	mt.phase = M.PH_PLAY
	ready_ = true

func _process(_dt: float) -> bool:
	if not ready_:
		return false
	for i in 30:
		mt.step()
		n += 1
		if mt.phase == M.PH_END or n > 30 * 400:
			print("BREWSELF end t=", n / 30, " score=", mt.score, " st=", (mt.brew_st as Dictionary).get("stat", {}))
			return true
	if n % 300 == 0:
		print("BREWSELF t=", n / 30, " score=", mt.score, " eff=", (mt.brew_st as Dictionary).get("eff", ""), " pot=", (mt.brew_st as Dictionary).get("pot", []))
	return false
