extends SceneTree
# 连本机排位中心测改名和举报：godot --headless --path . --script res://tools/rank/rank_net_test.gd -- --rank-server=127.0.0.1:24690
var rks: Array = []
var step: int = 0
var wait: float = 0.0
var got: Dictionary = {}

func _initialize() -> void:
	for i in 6:
		var n: Node = load("res://scripts/pvp/pvp_rank_client.gd").new()
		n.name = "R%d" % i
		n.set("sec", "x")
		n.setup()
		n.set("sec", "nt%d" % i)
		var c := Crypto.new()
		n.set("my_id", c.generate_random_bytes(16).hex_encode())
		n.set("my_secret", c.generate_random_bytes(16).hex_encode())
		root.add_child(n)
		rks.append(n)

func _cb(k: String) -> Callable:
	return func(r: Dictionary) -> void: got[k] = r

func _process(dt: float) -> bool:
	wait += dt
	if wait < 0.6:
		return false
	wait = 0.0
	step += 1
	match step:
		1:
			for i in rks.size():
				rks[i].call("hello", _cb("h%d" % i))
		3:
			print("hello0 tag=", got.get("h0", {}).get("tag"), " name=", got.get("h0", {}).get("name"))
			rks[0].call("rename", "傻 逼", _cb("bad"))
			rks[1].call("rename", "Ｆｕｃｋ_you", _cb("bad2"))
			rks[2].call("rename", "奶酪大魔王", _cb("good"))
		5:
			rks[2].call("rename", "又改一次", _cb("again"))
			print("rename 傻 逼 -> ", got.get("bad"))
			print("rename Ｆｕｃｋ_you -> ", got.get("bad2"))
			print("rename 奶酪大魔王 -> ok=", got.get("good", {}).get("ok"), " name=", got.get("good", {}).get("name"))
		7:
			print("rename again within 30s -> ", got.get("again"))
			# 举报：举报人局数不够
			rks[1].call("report", String(got["h0"]["tag"]), _cb("rep"))
		9:
			print("report with 0 games -> ", got.get("rep"))
			quit()
	return false
