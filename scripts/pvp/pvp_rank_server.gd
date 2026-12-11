extends Node
# 排位中心：全球排行榜、国家、每周段位牌、玩家主页数据。规则见 pvp_rank_wire.gd。
#   godot --headless --path . res://zt_pvp.tscn -- --pvp=rank [--rank-port=24690] [--rank-dir=目录] [--geo=国家IP表.csv]
# 数据全在一个 JSON 文件（rank.json），每 10 秒有变化就整体写一次（先写临时文件再改名，断电也不会写坏），
# 每天另存一份 rank-日期.json 备份。玩家多到几万人以前一个文件足够；再多要换数据库。

const RW = preload("res://scripts/pvp/pvp_rank_wire.gd")
const NF = preload("res://scripts/pvp/pvp_name_filter.gd")
const REPORTS_TO_BAN: int = 5      # 5 个不同玩家举报同一个昵称：昵称重置，并把它加进自学词库

var port: int = RW.PORT
var dir: String = "user://rank"
var geo_path: String = ""
var host: ENetConnection
var db: Dictionary = {"key": "", "players": {}, "settled_week": -1, "reports": {}, "history_n": {}, "dishes": {}}
var dirty: bool = false
var save_t: float = 0.0
var tick_t: float = 0.0
var hmac_key: PackedByteArray
var geo_lo: PackedInt64Array = PackedInt64Array()
var geo_hi: PackedInt64Array = PackedInt64Array()
var geo_cc: PackedStringArray = PackedStringArray()
var rate: Dictionary = {}          # 地址 -> [本秒开始, 次数]
var top_cache: Dictionary = {}     # 榜名 -> [算好的时间, 排好的玩家ID]
var fake_now: int = 0              # 测试用：--rank-now=unix 时间，验证每周结算
var test_hooks: bool = false       # 测试用：--rank-test 允许本机发“推进时间”的包


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--rank-port="):
			port = int(a.substr(12))
		elif a.begins_with("--rank-dir="):
			dir = a.substr(11)
		elif a.begins_with("--geo="):
			geo_path = a.substr(6)
		elif a.begins_with("--rank-now="):
			fake_now = int(a.substr(11))
		elif a == "--rank-test":
			test_hooks = true
	DirAccess.make_dir_recursive_absolute(dir)
	_load()
	_load_geo()
	_load_names()
	_recheck_names()
	host = ENetConnection.new()
	var err: int = host.create_host_bound("*", port, 1024, 2)
	if err != OK:
		print("RANK_SERVER error create_host_bound %d" % err)
		get_tree().quit(1)
		return
	_settle_if_due()
	print("RANK_SERVER ready port=%d players=%d geo=%d week=%d" % [port, (db["players"] as Dictionary).size(), geo_cc.size(), RW.week_of(now())])


func now() -> int:
	return fake_now if fake_now > 0 else int(Time.get_unix_time_from_system())


# ---------------- 存档 ----------------

func _load() -> void:
	var p: String = dir + "/rank.json"
	if FileAccess.file_exists(p):
		var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(p))
		if v is Dictionary:
			db.merge(v, true)
	if String(db.get("key", "")) == "":
		db["key"] = Crypto.new().generate_random_bytes(32).hex_encode()
		dirty = true
	hmac_key = String(db["key"]).hex_decode()


func _save() -> void:
	var p: String = dir + "/rank.json"
	var f := FileAccess.open(p + ".tmp", FileAccess.WRITE)
	if f == null:
		print("RANK_SERVER save failed %d" % FileAccess.get_open_error())
		return
	f.store_string(JSON.stringify(db))
	f.close()
	DirAccess.rename_absolute(p + ".tmp", p)
	var day: String = Time.get_date_string_from_unix_time(now())
	var bk: String = dir + "/rank-" + day + ".json"
	if not FileAccess.file_exists(bk):
		DirAccess.copy_absolute(p, bk)
	dirty = false


# 国家：IP 段表（sapics/ip-location-db 的 user-country-ipv4.csv，PDDL 公共领域，每行“起始IP,结束IP,国家”）
func _load_geo() -> void:
	if geo_path == "" or not FileAccess.file_exists(geo_path):
		return
	var f := FileAccess.open(geo_path, FileAccess.READ)
	while not f.eof_reached():
		var line: String = f.get_line()
		var p: PackedStringArray = line.split(",")
		if p.size() < 3 or not p[0].contains("."):
			continue
		geo_lo.append(_ip_num(p[0]))
		geo_hi.append(_ip_num(p[1]))
		geo_cc.append(p[2].strip_edges().to_upper())


static func _ip_num(ip: String) -> int:
	var p: PackedStringArray = ip.split(".")
	if p.size() != 4:
		return -1
	return (int(p[0]) << 24) | (int(p[1]) << 16) | (int(p[2]) << 8) | int(p[3])


func country_of(ip: String) -> String:
	var n: int = _ip_num(ip.trim_prefix("::ffff:"))
	if n < 0 or geo_lo.is_empty():
		return ""
	var i: int = geo_lo.bsearch(n, true)
	if i < geo_lo.size() and geo_lo[i] == n:
		pass
	else:
		i -= 1
	if i >= 0 and n <= geo_hi[i]:
		return geo_cc[i]
	return ""


# 昵称词库：包里那份 + 本机自学的（被举报封掉的昵称）
func _load_names() -> void:
	var extra := PackedStringArray()
	var lp: String = dir + "/learned_block.txt"
	if FileAccess.file_exists(lp):
		extra = FileAccess.get_file_as_string(lp).split("\n", false)
	print("RANK_SERVER name filter words=%d learned=%d" % [NF.load_list(NF.DAT, extra), extra.size()])


# 词库更新后（重贴安装命令重启时），把已经在用的昵称再过一遍：新词库拦得住的改回厨神####
# （2026-12-11 真机榜上出现“…操飞机杯”，旧词库漏了）
func _recheck_names() -> void:
	var n: int = 0
	for pid in db["players"]:
		var p: Dictionary = db["players"][pid]
		var nm: String = String(p.get("name", ""))
		if nm != "" and not nm.begins_with("厨神") and NF.check(nm) != "":
			print("RANK_SERVER name reset by new list: %s '%s'" % [String(p.get("tag", "")), nm])
			p["name"] = _default_name()
			n += 1
	if n > 0:
		top_cache.clear()
		dirty = true


func _default_name() -> String:
	return "厨神%04d" % (randi() % 10000)


# ---------------- 主循环 ----------------

func _process(dt: float) -> void:
	if host == null:
		return
	for guard in 256:
		var ev: Array = host.service(0)
		var typ: int = int(ev[0])
		if typ == ENetConnection.EVENT_NONE or typ == ENetConnection.EVENT_ERROR:
			break
		if typ == ENetConnection.EVENT_RECEIVE:
			var peer: ENetPacketPeer = ev[1]
			var data: PackedByteArray = peer.get_packet()
			_handle(peer, data)
	save_t += dt
	tick_t += dt
	if tick_t >= 5.0:
		tick_t = 0.0
		_settle_if_due()
		# 自动更新要重启排位中心时先放一个 .quit 文件：这里把数据存盘再退出（systemd 会用新版本拉起来），不丢最近 10 秒的变化
		if FileAccess.file_exists(dir + "/.quit"):
			DirAccess.remove_absolute(dir + "/.quit")
			_save()
			print("RANK_SERVER saved and quitting for update")
			get_tree().quit(0)
			return
	if dirty and save_t >= 10.0:
		save_t = 0.0
		_save()


func _rate_ok(addr: String) -> bool:
	var t: int = now()
	var r: Array = rate.get(addr, [t, 0])
	if int(r[0]) != t:
		r = [t, 0]
	r[1] = int(r[1]) + 1
	rate[addr] = r
	if rate.size() > 20000:
		rate.clear()
	return int(r[1]) <= 20


func _reply(peer: ENetPacketPeer, d: Dictionary) -> void:
	peer.send(0, RW.pack(d), ENetPacketPeer.FLAG_RELIABLE)


func _handle(peer: ENetPacketPeer, data: PackedByteArray) -> void:
	var addr: String = peer.get_remote_address()
	var m: Dictionary = RW.unpack(data)
	if m.is_empty():
		return
	var t: String = String(m.get("t", ""))
	if t == "report":
		if not RW.ALLOWED_REPORTERS.has(addr):
			print("RANK_SERVER report refused from %s" % addr)
			return
		var ok: bool = _report(m, addr)
		_reply(peer, {"t": "ack", "rid": String(m.get("rid", "")), "ok": ok})
		return
	if t == "dish":
		if not RW.ALLOWED_REPORTERS.has(addr):
			print("RANK_SERVER dish refused from %s" % addr)
			return
		_reply(peer, {"t": "ack", "rid": String(m.get("rid", "")), "ok": true, "first": _dish(m)})
		return
	if not _rate_ok(addr):
		return
	var rq: int = int(m.get("rq", 0))
	match t:
		"hello":
			_reply(peer, _hello(m, addr).merged({"t": "me", "rq": rq}))
		"top":
			_reply(peer, _top(m).merged({"t": "top", "rq": rq}))
		"profile":
			_reply(peer, _profile_of(String(m.get("tag", "")), String(m.get("id", ""))).merged({"t": "profile", "rq": rq}))
		"rename":
			_reply(peer, _rename(m).merged({"t": "renamed", "rq": rq}))
		"report_name":
			_reply(peer, _report_name(m).merged({"t": "reported", "rq": rq}))
		"invite":
			_reply(peer, _invite(m).merged({"t": "invited", "rq": rq}))
		"book":
			_reply(peer, _book().merged({"t": "book", "rq": rq}))
		"test_week":
			if test_hooks and addr == "127.0.0.1":
				fake_now = int(m.get("now", now()))
				_settle_if_due()
				_reply(peer, {"t": "ok", "rq": rq, "week": RW.week_of(now())})


# ---------------- 账号 ----------------

static func _clean_name(nm: String) -> String:
	var out: String = ""
	for i in nm.length():
		var c: int = nm.unicode_at(i)
		if c < 32 or c == 127 or (c >= 0x200B and c <= 0x200F) or (c >= 0x202A and c <= 0x202E):
			continue
		out += nm[i]
		if out.length() >= 16:
			break
	out = out.strip_edges()
	return out if out != "" else "玩家"


func _new_tag() -> String:
	var chars: String = "0289PYLQGRJCUV"   # 荒野乱斗式 #标签 用的字母表，避免 0/O 1/I 混淆
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for tries in 50:
		var s: String = ""
		for i in 8:
			s += chars[rng.randi() % chars.length()]
		if not (db.get("tags", {}) as Dictionary).has(s):
			return s
	return str(now())


func _hello(m: Dictionary, addr: String) -> Dictionary:
	var pid: String = String(m.get("id", "")).left(64)
	var secret: String = String(m.get("secret", ""))
	if pid.length() < 16 or secret.length() < 16:
		return {"err": "bad"}
	var players: Dictionary = db["players"]
	var sh: String = (pid + ":" + secret).sha256_text()
	var p: Dictionary
	if players.has(pid):
		p = players[pid]
		if String(p["sh"]) != sh:
			return {"err": "auth"}   # 别人拿这个 ID 冒充：密钥不对
	else:
		if not db.has("tags"):
			db["tags"] = {}
		var tag: String = _new_tag()
		p = {"sh": sh, "tag": tag, "name": "玩家", "cc": "", "pts": RW.START_POINTS, "best": RW.START_POINTS, "games": 0, "wins": 0,
			"wk": RW.week_of(now()), "wk_games": 0, "wk_wins": 0, "wk_cheese": 0, "cheese": 0, "hist": [], "foes": [], "hero": "", "made": now()}
		players[pid] = p
		db["tags"][tag] = pid
	# 昵称只在第一次登录时取手机上的（检查不过就给默认名），之后只能通过“改名”改，服务器检查
	if String(p["name"]) == "玩家" or not p.has("named"):
		var want: String = _clean_name(String(m.get("name", "")))
		p["name"] = want if NF.check(want) == "" else _default_name()
		p["named"] = true
	p["hero"] = String(m.get("hero", p.get("hero", ""))).left(32)
	var cc: String = country_of(addr)
	if cc == "":
		cc = String(m.get("cc", "")).to_upper().left(2)   # 查不到 IP（如本机测试）才用手机系统地区
	if cc != "":
		p["cc"] = cc
	p["seen"] = now()
	_roll_week(p)
	dirty = true
	var out: Dictionary = _public(pid, p, true)
	out["ticket"] = _ticket(pid, p)
	return out


func _sign(msg: String) -> String:
	var h := HMACContext.new()
	h.start(HashingContext.HASH_SHA256, hmac_key)
	h.update(msg.to_utf8_buffer())
	return h.finish().hex_encode().left(32)


func _ticket(pid: String, p: Dictionary) -> String:
	var body: String = "%s|%s|%s|%d|%d" % [pid, String(p.get("cc", "")), _badge_now(p), int(p["pts"]), now() + RW.TICKET_LIFE]
	return body + "|" + _sign(body)


func _ticket_ok(t: String) -> Dictionary:
	var i: int = t.rfind("|")
	if i < 0:
		return {}
	if _sign(t.substr(0, i)) != t.substr(i + 1):
		return {}
	var f: Dictionary = RW.ticket_fields(t)
	if f.is_empty() or int(f["exp"]) < now() - 1800:   # 多给半小时：开局前拿的券打完一局也还算数
		return {}
	return f


# 跨周了：本周数字清零（上周的牌子已在结算时写进历史）
func _roll_week(p: Dictionary) -> void:
	var w: int = RW.week_of(now())
	if int(p.get("wk", w)) != w:
		p["wk"] = w
		p["wk_games"] = 0
		p["wk_wins"] = 0
		p["wk_cheese"] = 0


# 当前挂着的牌子 = 最近一次结算（上周）拿到的
func _badge_now(p: Dictionary) -> String:
	var h: Array = p.get("hist", [])
	if h.is_empty():
		return ""
	var last: Dictionary = h[h.size() - 1]
	return String(last["b"]) if int(last["w"]) == int(db["settled_week"]) else ""


func _public(pid: String, p: Dictionary, mine: bool) -> Dictionary:
	var w: int = RW.week_of(now())
	var d: Dictionary = {"tag": String(p["tag"]), "name": String(p["name"]), "cc": String(p.get("cc", "")), "pts": int(p["pts"]), "best": int(p.get("best", p["pts"])),
		"games": int(p["games"]), "wins": int(p["wins"]), "cheese": int(p.get("cheese", 0)), "hero": String(p.get("hero", "")),
		"wk_games": int(p["wk_games"]) if int(p.get("wk", w)) == w else 0, "wk_cheese": int(p["wk_cheese"]) if int(p.get("wk", w)) == w else 0,
		"badge": _badge_now(p), "hist": (p.get("hist", []) as Array).slice(-30), "next_settle": RW.week_start(w + 1), "min_games": RW.MIN_WEEK_GAMES,
		"rank": _rank_of(pid, "pts", ""), "rank_cc": _rank_of(pid, "pts", String(p.get("cc", "")))}
	if mine:
		d["id"] = pid
		# 邀请奖励（捏角色的星际英雄套装）：inv_ok = 我填了别人的码并打完第一局；inv_n = 有几个我邀请的人打完了第一局
		d["inv_ok"] = bool(p.get("inv_ok", false))
		d["inv_n"] = int(p.get("inv_n", 0))
		d["ref"] = p.has("ref")
	return d


# ---------------- 榜 ----------------

func _sorted(board: String, cc: String) -> Array:
	var key: String = board + ":" + cc
	var c: Array = top_cache.get(key, [])
	if not c.is_empty() and now() - int(c[0]) < 10:
		return c[1]
	var w: int = RW.week_of(now())
	var rows: Array = []
	var players: Dictionary = db["players"]
	for pid in players:
		var p: Dictionary = players[pid]
		if board == "pts":
			if int(p["games"]) <= 0:
				continue
		elif int(p.get("wk", -1)) != w or int(p["wk_cheese"]) <= 0:
			continue
		if cc != "" and String(p.get("cc", "")) != cc:
			continue
		rows.append(pid)
	var f: String = "pts" if board == "pts" else "wk_cheese"
	rows.sort_custom(func(a, b): return int(players[a][f]) > int(players[b][f]) or (int(players[a][f]) == int(players[b][f]) and String(a) < String(b)))
	top_cache[key] = [now(), rows]
	return rows


func _rank_of(pid: String, board: String, cc: String) -> int:
	var rows: Array = _sorted(board, cc)
	var i: int = rows.find(pid)
	return i + 1 if i >= 0 else 0


func _top(m: Dictionary) -> Dictionary:
	var board: String = "pts" if String(m.get("board", "pts")) == "pts" else "cheese"
	var cc: String = String(m.get("cc", "")).to_upper().left(2)
	var rows: Array = _sorted(board, cc)
	var players: Dictionary = db["players"]
	var out: Array = []
	for i in mini(100, rows.size()):
		var p: Dictionary = players[rows[i]]
		out.append({"tag": String(p["tag"]), "name": String(p["name"]), "cc": String(p.get("cc", "")), "pts": int(p["pts"]),
			"cheese": int(p["wk_cheese"]), "badge": _badge_now(p), "hero": String(p.get("hero", ""))})
	var me: Dictionary = {}
	var pid: String = String(m.get("id", ""))
	if players.has(pid):
		var i2: int = rows.find(pid)
		me = {"pos": i2 + 1 if i2 >= 0 else 0}
	return {"board": board, "cc": cc, "rows": out, "total": rows.size(), "me": me}


func _profile_of(tag: String, pid: String) -> Dictionary:
	var players: Dictionary = db["players"]
	if pid == "":
		pid = String((db.get("tags", {}) as Dictionary).get(tag.trim_prefix("#").to_upper(), ""))
	if not players.has(pid):
		return {"err": "none"}
	return {"p": _public(pid, players[pid], false)}


# ---------------- 对局结果 ----------------
# m = {"rid": 对战服本局编号, "mode", "winner": 0/1/-1, "seats": [{"team", "ai", "ticket", "picks"}]}

# ---------------- 大锅换规则：全球首创菜谱 ----------------

# 对战服报来“某个真人做出了第几号菜”：这道菜还没人做过就记他（返回 true = 他是全世界第一个）。
# 同一个报告重发（rid 一样）照样回 true，不会因为网络重发变成 false。
func _dish(m: Dictionary) -> bool:
	var recipe: int = int(m.get("recipe", 0))
	if recipe <= 0 or recipe > 255:
		return false
	var f: Dictionary = _ticket_ok(String(m.get("ticket", "")))
	if f.is_empty():
		return false
	var pid: String = String(f["id"])
	if not (db["players"] as Dictionary).has(pid):
		return false
	var dishes: Dictionary = db.get("dishes", {})
	db["dishes"] = dishes
	var k: String = str(recipe)
	var rid: String = String(m.get("rid", ""))
	if dishes.has(k):
		return String(dishes[k].get("rid", "")) == rid and rid != "" and String(dishes[k]["pid"]) == pid
	dishes[k] = {"pid": pid, "t": now(), "rid": rid}
	dirty = true
	print("RANK_SERVER dish first recipe=%d by %s" % [recipe, pid])
	return true


# 菜谱：每道菜的首创者（昵称用账号现在的名字：改名要过屏蔽词，被举报重置的也跟着变）
func _book() -> Dictionary:
	var out: Array = []
	var players: Dictionary = db["players"]
	var dishes: Dictionary = db.get("dishes", {})
	for k in dishes:
		var d: Dictionary = dishes[k]
		var p: Dictionary = players.get(String(d["pid"]), {})
		if p.is_empty():
			continue
		out.append({"r": int(k), "name": String(p.get("name", "")), "cc": String(p.get("cc", "")), "tag": String(p.get("tag", "")), "t": int(d["t"])})
	return {"dishes": out}


func _report(m: Dictionary, addr: String) -> bool:
	var rid: String = addr + "#" + String(m.get("rid", ""))
	var reports: Dictionary = db["reports"]
	if reports.has(rid):
		return true   # 重发的同一局，已经算过
	reports[rid] = now()
	if reports.size() > 5000:
		for k in reports.keys():
			if now() - int(reports[k]) > 8 * 86400:
				reports.erase(k)
	var mode: String = String(m.get("mode", ""))
	var winner: int = int(m.get("winner", -2))
	var seats: Array = m.get("seats", [])
	if winner < -1 or seats.is_empty() or seats.size() > 6:
		return false
	var players: Dictionary = db["players"]
	# 先验入场券，同一个人一局里只能出现一次
	var humans: Array = []   # [座位下标, pid]
	var seen: Dictionary = {}
	for i in seats.size():
		var s: Dictionary = seats[i]
		if bool(s.get("ai", true)):
			continue
		var f: Dictionary = _ticket_ok(String(s.get("ticket", "")))
		if f.is_empty() or not players.has(String(f["id"])) or seen.has(String(f["id"])):
			continue
		seen[String(f["id"])] = true
		humans.append([i, String(f["id"])])
	if humans.is_empty():
		return true
	# 只有排位赛改排位分、算本周局数（用户 2026-12-11：单独的排位入口，其余是普通匹配）；奶酪榜所有联机局都算
	var ranked: bool = bool(m.get("ranked", false)) and mode != "guard"   # 新玩法（把对手下锅等）也能打排位（用户 2026-12-11）
	var left: Array = m.get("left", [])
	var avg: float = 0.0
	for h in humans:
		avg += float(players[h[1]]["pts"])
	avg /= float(humans.size())
	var w: int = RW.week_of(now())
	for h in humans:
		var p: Dictionary = players[h[1]]
		_roll_week(p)
		var s: Dictionary = seats[int(h[0])]
		var team: int = int(s.get("team", 0))
		var score: float = 0.5 if winner == -1 else (1.0 if winner == team else 0.0)
		if mode == "guard":
			score = 1.0 if winner == 0 else 0.0   # 守卫战 0 = 守住
		var got_cheese: int = RW.cheese_of(score, int(s.get("picks", 0)))
		p["wk_cheese"] = int(p["wk_cheese"]) + got_cheese
		p["cheese"] = int(p.get("cheese", 0)) + got_cheese
		# 邀请码：被邀请的人打完第一局联机（对战服报上来的才算），两边都记上
		p["mp"] = int(p.get("mp", 0)) + 1
		if p.has("ref") and not bool(p.get("inv_ok", false)):
			p["inv_ok"] = true
			var rp: Variant = players.get(String(p["ref"]))
			if rp is Dictionary:
				rp["inv_n"] = int(rp.get("inv_n", 0)) + 1
			print("RANK_SERVER invite done %s <- %s" % [String(rp["tag"]) if rp is Dictionary else "?", String(p["tag"])])
		if not ranked:
			continue
		# 对面：真人按各自排位分，人机按这局真人平均分
		var foe_sum: float = 0.0
		var foe_n: int = 0
		var foe_h: int = 0
		var foe_ids: Array = []
		for j in seats.size():
			if int((seats[j] as Dictionary).get("team", 0)) == team:
				continue
			foe_n += 1
			var pj: String = ""
			for h2 in humans:
				if int(h2[0]) == j:
					pj = String(h2[1])
			if pj != "":
				foe_h += 1
				foe_sum += float(players[pj]["pts"])
				foe_ids.append(pj)
			else:
				foe_sum += avg
		var foe_avg: float = foe_sum / float(maxi(foe_n, 1))
		var fled: bool = left.has(int(h[0])) or left.has(float(h[0]))
		if fled:
			score = 0.0   # 排位中途走了没回来：按输算，再额外扣分
		var d: int = RW.delta(float(p["pts"]), foe_avg, score, foe_h, foe_n)
		if fled:
			d = mini(d, 0) - RW.LEAVE_PENALTY
			p["fled"] = int(p.get("fled", 0)) + 1
		# 防刷分：同一批真人对手 24 小时内第 4 次起赢了不加分
		if d > 0 and foe_h > 0:
			foe_ids.sort()
			var fk: String = ",".join(PackedStringArray(foe_ids)).sha256_text().left(12)
			var recent: Array = []
			var same: int = 0
			for e in p.get("foes", []):
				if now() - int(e[0]) < 86400:
					recent.append(e)
					if String(e[1]) == fk:
						same += 1
			recent.append([now(), fk])
			p["foes"] = recent.slice(-60)
			if same >= RW.SAME_FOES_FREE:
				d = 0
		p["pts_last"] = d
		p["pts"] = maxi(0, int(p["pts"]) + d)
		p["best"] = maxi(int(p.get("best", 0)), int(p["pts"]))
		p["games"] = int(p["games"]) + 1
		p["wk_games"] = int(p["wk_games"]) + 1
		if score >= 1.0:
			p["wins"] = int(p["wins"]) + 1
			p["wk_wins"] = int(p["wk_wins"]) + 1
		p["wk"] = w
	top_cache.clear()
	dirty = true
	print("RANK_SERVER report %s mode=%s winner=%d humans=%d" % [rid, mode, winner, humans.size()])
	return true


# ---------------- 每周结算 ----------------

func _settle_if_due() -> void:
	var cur: int = RW.week_of(now())
	var last: int = int(db["settled_week"])
	if last < 0:
		db["settled_week"] = cur - 1   # 第一次开机：不补算以前的周
		dirty = true
		return
	while last < cur - 1:
		last += 1
		_settle(last)
		db["settled_week"] = last
		dirty = true


func _settle(w: int) -> void:
	var players: Dictionary = db["players"]
	var rows: Array = []
	for pid in players:
		var p: Dictionary = players[pid]
		if int(p.get("wk", -1)) == w and int(p["wk_games"]) >= RW.MIN_WEEK_GAMES:
			rows.append(pid)
	rows.sort_custom(func(a, b): return int(players[a]["pts"]) > int(players[b]["pts"]) or (int(players[a]["pts"]) == int(players[b]["pts"]) and String(a) < String(b)))
	for i in rows.size():
		var p: Dictionary = players[rows[i]]
		var h: Array = p.get("hist", [])
		h.append({"w": w, "b": RW.badge_for(i, rows.size()), "pts": int(p["pts"]), "pos": i + 1, "of": rows.size(), "g": int(p["wk_games"]), "wins": int(p["wk_wins"])})
		p["hist"] = h.slice(-104)
	(db["history_n"] as Dictionary)[str(w)] = rows.size()
	top_cache.clear()
	print("RANK_SERVER settled week %d: %d players got badges" % [w, rows.size()])


# ---------------- 改名和举报 ----------------

func _auth(m: Dictionary) -> String:
	var pid: String = String(m.get("id", ""))
	var players: Dictionary = db["players"]
	if not players.has(pid):
		return ""
	if String(players[pid]["sh"]) != (pid + ":" + String(m.get("secret", ""))).sha256_text():
		return ""
	return pid


func _rename(m: Dictionary) -> Dictionary:
	var pid: String = _auth(m)
	if pid == "":
		return {"ok": false, "why": "auth"}
	var p: Dictionary = db["players"][pid]
	if now() - int(p.get("renamed_at", 0)) < 30:
		return {"ok": false, "why": "wait"}
	var want: String = String(m.get("name", "")).strip_edges()
	var why: String = NF.check(want)
	if why == "" and _clean_name(want) != want:
		why = "chars"
	if why != "":
		print("RANK_SERVER rename refused %s (%s)" % [String(p["tag"]), why])
		return {"ok": false, "why": why}
	p["name"] = want
	p["renamed_at"] = now()
	p["reports"] = {}
	top_cache.clear()
	dirty = true
	return {"ok": true, "name": want, "me": _public(pid, p, true)}


# 举报昵称：举报人要打过 3 局以上（防小号刷举报）；同一昵称被 5 个不同的人举报 -> 改回默认名，这个昵称记进自学词库
func _report_name(m: Dictionary) -> Dictionary:
	var pid: String = _auth(m)
	if pid == "":
		return {"ok": false, "why": "auth"}
	var me_p: Dictionary = db["players"][pid]
	if int(me_p["games"]) < 3:
		return {"ok": false, "why": "games"}
	var tid: String = String((db.get("tags", {}) as Dictionary).get(String(m.get("tag", "")).trim_prefix("#").to_upper(), ""))
	if tid == "" or tid == pid:
		return {"ok": false, "why": "none"}
	var t: Dictionary = db["players"][tid]
	var reps: Dictionary = t.get("reports", {})
	reps[pid] = now()
	t["reports"] = reps
	dirty = true
	var f := FileAccess.open(dir + "/name_reports.log", FileAccess.READ_WRITE if FileAccess.file_exists(dir + "/name_reports.log") else FileAccess.WRITE)
	if f != null:
		f.seek_end()
		f.store_line("%s\t%s\t%s\treporter=%s\tcount=%d" % [Time.get_datetime_string_from_unix_time(now()), String(t["tag"]), String(t["name"]), String(me_p["tag"]), reps.size()])
		f.close()
	if reps.size() >= REPORTS_TO_BAN:
		var bad: String = NF.norm(String(t["name"]))
		if bad.length() >= 2 and not String(t["name"]).begins_with("厨神"):
			var lf := FileAccess.open(dir + "/learned_block.txt", FileAccess.READ_WRITE if FileAccess.file_exists(dir + "/learned_block.txt") else FileAccess.WRITE)
			if lf != null:
				lf.seek_end()
				lf.store_line(bad)
				lf.close()
			_load_names()
		print("RANK_SERVER name banned by reports: %s '%s'" % [String(t["tag"]), String(t["name"])])
		t["name"] = _default_name()
		t["reports"] = {}
		top_cache.clear()
	return {"ok": true}


# 填邀请码：只有还没打过联机的新账号（7 天内注册）能填，一个账号只能填一次，不能填自己，不能互相填
func _invite(m: Dictionary) -> Dictionary:
	var pid: String = _auth(m)
	if pid == "":
		return {"ok": false, "why": "auth"}
	var p: Dictionary = db["players"][pid]
	if p.has("ref"):
		return {"ok": false, "why": "done"}
	if int(p.get("mp", 0)) > 0 or now() - int(p.get("made", now())) > 7 * 86400:
		return {"ok": false, "why": "old"}
	var tid: String = String((db.get("tags", {}) as Dictionary).get(String(m.get("code", "")).strip_edges().trim_prefix("#").to_upper(), ""))
	if tid == "":
		return {"ok": false, "why": "none"}
	if tid == pid or String((db["players"][tid] as Dictionary).get("ref", "")) == pid:
		return {"ok": false, "why": "self"}
	p["ref"] = tid
	dirty = true
	print("RANK_SERVER invite code %s used by %s" % [String(db["players"][tid]["tag"]), String(p["tag"])])
	return {"ok": true, "me": _public(pid, p, true)}
