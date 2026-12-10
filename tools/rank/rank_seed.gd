extends SceneTree
# 截图/演示用：在一个空目录里造一份排位数据（45 个假玩家打了 6 周，每周结算），其中一个账号用本机手机端的 ID，
# 这样菜单连上本机排位中心就能看到满屏的榜、自己的牌子和历史。不会碰真服务器。
#   godot --headless --path . --script res://tools/rank/rank_seed.gd -- --dir=/tmp/rank_demo --me-id=<id> --me-secret=<secret>
const RW = preload("res://scripts/pvp/pvp_rank_wire.gd")
const CCS: Array = ["AU", "JP", "US", "CN", "SG", "KR", "GB", "DE", "BR", "ID", "FR", "CA", "TH", "VN", "MY", "NZ"]
const NAMES: Array = ["番茄小厨", "锅铲达人", "辣椒酱酱", "奶酪猎手", "蜂蜜罐罐", "煎蛋侠", "饺子王", "胡椒粉", "寿司卷卷", "炸鸡腿", "芝士球", "小笼包", "ChefMax", "TacoQueen", "Kimchi99", "Brioche", "Panda厨神", "Sakura", "Ramen王", "PizzaPal"]

func _initialize() -> void:
	var dir: String = "/tmp/rank_demo"
	var me_id: String = ""
	var me_secret: String = ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--dir="): dir = a.substr(6)
		elif a.begins_with("--me-id="): me_id = a.substr(8)
		elif a.begins_with("--me-secret="): me_secret = a.substr(12)
	DirAccess.make_dir_recursive_absolute(dir)
	if FileAccess.file_exists(dir + "/rank.json"):
		DirAccess.remove_absolute(dir + "/rank.json")
	var S = load("res://scripts/pvp/pvp_rank_server.gd").new()
	S.dir = dir
	var cur: int = RW.week_of(int(Time.get_unix_time_from_system()))
	S.fake_now = RW.week_start(cur - 6) + 3600
	S._load()
	S._settle_if_due()
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var ids: Array = []
	var power: Dictionary = {}
	for i in 45:
		var id: String = me_id if i == 7 and me_id != "" else "seed%020d" % i
		var sec: String = me_secret if i == 7 and me_secret != "" else "s%015d" % i
		S._hello({"id": id, "secret": sec, "name": "厨神%04d" % (1000 + i * 37) if i % 3 == 0 else String(NAMES[i % NAMES.size()]), "cc": CCS[i % CCS.size()]}, "10.0.0.1")
		(S.db["players"][id] as Dictionary)["secret_plain"] = sec
		ids.append(id)
		power[id] = 45.0 - float(i) + rng.randf_range(-8, 8)
	var rid: int = 0
	for wk in range(cur - 6, cur + 1):
		S.fake_now = RW.week_start(wk) + 3600
		S._settle_if_due()
		var tickets: Dictionary = {}
		for id in ids:
			var p: Dictionary = S.db["players"][id]
			tickets[id] = S._hello({"id": id, "secret": String(p["secret_plain"]), "name": String(p["name"]), "cc": String(p["cc"])}, "10.0.0.1")["ticket"]
		var games: int = 170 if wk < cur else 60
		for g in games:
			S.fake_now = RW.week_start(wk) + 3600 + g * 2000
			if g % 8 == 0:   # 入场券 6 小时过期，像手机一样定时换新
				for id in ids:
					var p2: Dictionary = S.db["players"][id]
					tickets[id] = S._hello({"id": id, "secret": String(p2["secret_plain"]), "name": String(p2["name"]), "cc": String(p2["cc"])}, "10.0.0.1")["ticket"]
			var pick: Array = ids.duplicate()
			pick.shuffle()
			var seats: Array = []
			var p0: float = 0.0
			var p1: float = 0.0
			for s in 6:
				var human: bool = s < 4 or rng.randf() < 0.5
				seats.append({"team": 0 if s < 3 else 1, "ai": not human, "ticket": tickets[pick[s]] if human else "", "picks": rng.randi_range(0, 5)})
				var v: float = float(power[pick[s]]) if human else 22.0
				if s < 3: p0 += v
				else: p1 += v
			rid += 1
			S._report({"ranked": true, "rid": "seed%d" % rid, "mode": "cheese" if g % 2 == 0 else "soccer", "winner": 0 if p0 + rng.randf_range(-25, 25) > p1 else 1, "seats": seats}, "127.0.0.1")
	for id in ids:
		(S.db["players"][id] as Dictionary).erase("secret_plain")
	S.fake_now = 0
	S._settle_if_due()
	S._save()
	var me: Dictionary = S._public(ids[7], S.db["players"][ids[7]], true)
	print("SEED ok players=", ids.size(), " me tag=", me["tag"], " badge=", me["badge"], " pts=", me["pts"], " hist=", (me["hist"] as Array).map(func(h): return h["b"]))
	S.free()
	quit()
