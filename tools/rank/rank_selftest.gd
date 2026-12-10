extends SceneTree
# 排位中心自测（不联网）：造 40 个玩家打一周，推进到下周一看结算出来的牌子分布；再测同一批对手刷分、伪造入场券、重复上报。
#   godot --headless --path . --script res://tools/rank/rank_selftest.gd
const RW = preload("res://scripts/pvp/pvp_rank_wire.gd")

func _initialize() -> void:
	var dir: String = "/tmp/rank_selftest"
	DirAccess.make_dir_recursive_absolute(dir)
	if FileAccess.file_exists(dir + "/rank.json"):
		DirAccess.remove_absolute(dir + "/rank.json")
	var S = load("res://scripts/pvp/pvp_rank_server.gd").new()
	S.dir = dir
	var t0: int = RW.week_start(RW.week_of(int(Time.get_unix_time_from_system()))) + 3600
	S.fake_now = t0
	S._load()
	S._settle_if_due()
	var ids: Array = []
	var tickets: Dictionary = {}
	for i in 40:
		var id: String = "player%016d" % i
		var me: Dictionary = S._hello({"id": id, "secret": "secret%010d" % i, "name": "P%d" % i, "cc": "AU" if i % 2 == 0 else "JP"}, "127.0.0.1")
		ids.append(id)
		tickets[id] = String(me["ticket"])
	# 冒充：同一个 ID 换个密钥登录要被拒
	print("impersonate -> ", S._hello({"id": ids[0], "secret": "wrongwrongwrong0", "name": "x"}, "127.0.0.1").get("err", "accepted!"))
	# 打一周：每局随机 3v3 真人（有时带人机）
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var rid: int = 0
	for g in 160:
		var pick: Array = ids.duplicate()
		pick.shuffle()
		var seats: Array = []
		for s in 6:
			var human: bool = s < 4 or rng.randf() < 0.5
			seats.append({"team": 0 if s < 3 else 1, "ai": not human, "ticket": tickets[pick[s]] if human else "", "picks": rng.randi_range(0, 4)})
		# 实力：编号小的更强
		var power0: float = 0.0
		var power1: float = 0.0
		for s in 6:
			var v: float = 40.0 - float(ids.find(pick[s])) if not bool(seats[s]["ai"]) else 20.0
			if s < 3: power0 += v
			else: power1 += v
		rid += 1
		S._report({"ranked": true, "rid": str(rid), "mode": "cheese", "winner": 0 if power0 + rng.randf_range(-30, 30) > power1 else 1, "seats": seats}, "127.0.0.1")
	# 重复上报同一局不重复算
	var before: int = int(S.db["players"][ids[0]]["games"])
	S._report({"ranked": true, "rid": "1", "mode": "cheese", "winner": 0, "seats": [{"team": 0, "ai": false, "ticket": tickets[ids[0]]}]}, "127.0.0.1")
	print("dup report games ", before, " -> ", int(S.db["players"][ids[0]]["games"]))
	# 伪造入场券（改了排位分）不算
	var fake: String = String(tickets[ids[5]]).replace("|1000|", "|9999|")
	var b5: int = int(S.db["players"][ids[5]]["games"])
	S._report({"ranked": true, "rid": "fake", "mode": "cheese", "winner": 0, "seats": [{"team": 0, "ai": false, "ticket": fake}, {"team": 1, "ai": true}]}, "127.0.0.1")
	print("forged ticket games ", b5, " -> ", int(S.db["players"][ids[5]]["games"]))
	# 刷分：同一批真人对手连打 6 局都赢
	var farmer: String = ids[39]
	var gains: Array = []
	for k in 6:
		var p0: int = int(S.db["players"][farmer]["pts"])
		S._report({"ranked": true, "rid": "farm%d" % k, "mode": "cheese", "winner": 0, "seats": [
			{"team": 0, "ai": false, "ticket": tickets[farmer]}, {"team": 0, "ai": true}, {"team": 0, "ai": true},
			{"team": 1, "ai": false, "ticket": tickets[ids[38]]}, {"team": 1, "ai": true}, {"team": 1, "ai": true}]}, "127.0.0.1")
		gains.append(int(S.db["players"][farmer]["pts"]) - p0)
	print("same foes gains ", gains)
	# 全是人机的对面：赢了加分减半
	var bot_gain: Array = []
	for k in 3:
		var p1: int = int(S.db["players"][ids[20]]["pts"])
		S._report({"ranked": true, "rid": "bots%d" % k, "mode": "soccer", "winner": 0, "seats": [
			{"team": 0, "ai": false, "ticket": tickets[ids[20]]}, {"team": 0, "ai": true}, {"team": 0, "ai": true},
			{"team": 1, "ai": true}, {"team": 1, "ai": true}, {"team": 1, "ai": true}]}, "127.0.0.1")
		bot_gain.append(int(S.db["players"][ids[20]]["pts"]) - p1)
	print("vs all bots gains ", bot_gain)
	# 普通匹配不改分；排位中途逃跑按输再扣 15
	var pn: int = int(S.db["players"][ids[10]]["pts"])
	S._report({"rid": "normal1", "mode": "cheese", "winner": 0, "seats": [{"team": 0, "ai": false, "ticket": tickets[ids[10]]}, {"team": 1, "ai": true}]}, "127.0.0.1")
	print("normal match pts change ", int(S.db["players"][ids[10]]["pts"]) - pn, " (应为 0)")
	pn = int(S.db["players"][ids[11]]["pts"])
	S._report({"ranked": true, "left": [0], "rid": "flee1", "mode": "soccer", "winner": 0, "seats": [{"team": 0, "ai": false, "ticket": tickets[ids[11]]}, {"team": 1, "ai": true}]}, "127.0.0.1")
	print("fled (team won) pts change ", int(S.db["players"][ids[11]]["pts"]) - pn, " (应为负)")
	# 昵称：先改成一个（假设漏网的）名字，被 5 个不同的人举报 -> 重置并记进自学词库，以后同名起不了
	S._load_names()
	print("rename ok -> ", S._rename({"id": ids[30], "secret": "secret%010d" % 30, "name": "漏网之名"}).get("ok"))
	var tag30: String = String(S.db["players"][ids[30]]["tag"])
	for r in 5:
		S._report_name({"id": ids[r], "secret": "secret%010d" % r, "tag": tag30})
	print("after 5 reports name=", S.db["players"][ids[30]]["name"])
	S.fake_now += 60
	print("same name again -> ", S._rename({"id": ids[31], "secret": "secret%010d" % 31, "name": "漏 网 之 名"}))
	DirAccess.remove_absolute(dir + "/learned_block.txt")
	# 推进到下周一 00:00 UTC 之后 → 结算
	S.fake_now = RW.week_start(RW.week_of(t0) + 1) + 60
	S._settle_if_due()
	var count: Dictionary = {}
	var nobadge: int = 0
	for id in ids:
		var p: Dictionary = S.db["players"][id]
		var b: String = S._badge_now(p)
		if b == "":
			nobadge += 1
		count[b] = int(count.get(b, 0)) + 1
	print("badges ", count, " (no badge: ", nobadge, ", need >= ", RW.MIN_WEEK_GAMES, " games)")
	var p0d: Dictionary = S._public(ids[0], S.db["players"][ids[0]], false)
	print("P0 pts=", p0d["pts"], " badge=", p0d["badge"], " rank=", p0d["rank"], " hist=", p0d["hist"])
	var top: Dictionary = S._top({"board": "pts", "cc": "JP"})
	print("JP top3 ", top["rows"].slice(0, 3).map(func(r): return [r["name"], r["pts"], r["badge"], r["cc"]]), " total=", top["total"])
	var ch: Dictionary = S._top({"board": "cheese", "cc": ""})
	print("cheese board after new week total=", ch["total"], " (本周还没打，应为 0)")
	# 再过一周没打：牌子消失，历史还在
	S.fake_now = RW.week_start(RW.week_of(t0) + 2) + 60
	S._settle_if_due()
	print("week after idle: badge='", S._badge_now(S.db["players"][ids[0]]), "' hist=", (S.db["players"][ids[0]]["hist"] as Array).size())
	S._save()
	print("saved ", FileAccess.get_file_as_string(dir + "/rank.json").length(), " bytes")
	S.free()
	quit()
