extends SceneTree
# 邀请码规则离线自测（不连网）：直接调排位中心的处理函数。
#   godot --headless --path . --script res://tools/cc/cc_invite_test.gd
func _initialize() -> void:
	var S = load("res://scripts/pvp/pvp_rank_server.gd").new()
	S.dir = "user://invite_test_%d" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(S.dir)
	S._load()
	S._load_names()
	var fails: int = 0
	var a: Dictionary = S._hello({"id": "aaaaaaaaaaaaaaaa01", "secret": "sssssssssssssssss1", "name": "甲"}, "127.0.0.1")
	var b: Dictionary = S._hello({"id": "bbbbbbbbbbbbbbbb02", "secret": "sssssssssssssssss2", "name": "乙"}, "127.0.0.1")
	var c: Dictionary = S._hello({"id": "cccccccccccccccc03", "secret": "sssssssssssssssss3", "name": "丙"}, "127.0.0.1")
	var auth_b: Dictionary = {"id": "bbbbbbbbbbbbbbbb02", "secret": "sssssssssssssssss2"}
	var auth_a: Dictionary = {"id": "aaaaaaaaaaaaaaaa01", "secret": "sssssssssssssssss1"}
	var auth_c: Dictionary = {"id": "cccccccccccccccc03", "secret": "sssssssssssssssss3"}
	var checks: Array = [
		["错码", S._invite(auth_b.merged({"code": "#ZZZZ"})).get("why"), "none"],
		["填自己", S._invite(auth_b.merged({"code": "#" + String(b["tag"])})).get("why"), "self"],
		["密钥错", S._invite({"id": auth_b["id"], "secret": "x".repeat(18), "code": a["tag"]}).get("why"), "auth"],
		["乙填甲", S._invite(auth_b.merged({"code": "#" + String(a["tag"]).to_lower()})).get("ok"), true],
		["再填一次", S._invite(auth_b.merged({"code": a["tag"]})).get("why"), "done"],
		["甲回填乙", S._invite(auth_a.merged({"code": b["tag"]})).get("why"), "self"],
	]
	# 打一局联机前：都还没奖励
	checks.append(["局前乙", S._public("bbbbbbbbbbbbbbbb02", S.db["players"]["bbbbbbbbbbbbbbbb02"], true)["inv_ok"], false])
	# 乙和丙打一局（对战服报告，带入场券）
	var tb: String = S._hello(auth_b.merged({"name": "乙"}), "127.0.0.1")["ticket"]
	var tc: String = S._hello(auth_c.merged({"name": "丙"}), "127.0.0.1")["ticket"]
	S._report({"rid": "r1", "mode": "cheese", "winner": 0, "seats": [{"ai": false, "ticket": tb, "team": 0}, {"ai": false, "ticket": tc, "team": 1}]}, "127.0.0.1")
	var pa: Dictionary = S._public("aaaaaaaaaaaaaaaa01", S.db["players"]["aaaaaaaaaaaaaaaa01"], true)
	var pb: Dictionary = S._public("bbbbbbbbbbbbbbbb02", S.db["players"]["bbbbbbbbbbbbbbbb02"], true)
	checks.append(["局后乙 inv_ok", pb["inv_ok"], true])
	checks.append(["局后甲 inv_n", pa["inv_n"], 1])
	# 丙打过一局了，不能再填码
	checks.append(["老玩家丙填码", S._invite(auth_c.merged({"code": a["tag"]})).get("why"), "old"])
	# 同一局重发不重复算
	S._report({"rid": "r1", "mode": "cheese", "winner": 0, "seats": [{"ai": false, "ticket": tb, "team": 0}]}, "127.0.0.1")
	checks.append(["重发不重复", S._public("aaaaaaaaaaaaaaaa01", S.db["players"]["aaaaaaaaaaaaaaaa01"], true)["inv_n"], 1])
	for ck in checks:
		var ok: bool = ck[1] == ck[2]
		if not ok:
			fails += 1
		print("%s %s：%s（应为 %s）" % ["OK " if ok else "FAIL", ck[0], str(ck[1]), str(ck[2])])
	print("INVITE_TEST %s" % ("PASS" if fails == 0 else "FAIL %d" % fails))
	S.free()
	quit(1 if fails > 0 else 0)
