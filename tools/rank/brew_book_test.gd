extends SceneTree
# 大锅换规则：向排位中心要菜谱（全球首创者）并打印：godot --headless --path . --script res://tools/rank/brew_book_test.gd -- --rank-server=127.0.0.1:24690
var rk: Node = null
var t: float = 0.0
var done: bool = false

func _initialize() -> void:
	rk = load("res://scripts/pvp/pvp_rank_client.gd").new()
	rk.name = "ZtRank"
	rk.setup()
	root.add_child(rk)
	rk.call("book", func(r: Dictionary) -> void:
		print("BREW_BOOK ", JSON.stringify(r))
		done = true)

func _process(dt: float) -> bool:
	t += dt
	return done or t > 8.0
