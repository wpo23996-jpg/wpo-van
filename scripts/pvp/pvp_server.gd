extends Node
# 联机服务器（裁判 + 大厅 + 组队）。在海外云服务器上以无界面方式运行同一个 Godot 工程：
#   godot --headless --path . res://zt_pvp.tscn -- --pvp=server [--port=24680] [--fill-wait=8]
# 大厅：手机按模式排队（守卫战再按难度分开排）；凑满（3v3 6 人、守卫战 4 人）立刻开局，等了 --fill-wait 秒还不满就用 AI 补齐开局。
# 组队：队长开队拿到 6 位队伍码，好友输入码进队；队长点开始，整队一起排，开局时同一队的人一定分在同一边。
# 一台服务器同时跑多局，每局固定每秒算 30 步。伤害、比分、随机数只在这里算；没有任何一台手机当房主。
# 掉线：座位一直保留到这局结束，期间 AI 代打；手机重新连上并带上令牌就回到原座位继续打。

const R = preload("res://scripts/pvp/pvp_rules.gd")
const W = preload("res://scripts/pvp/pvp_wire.gd")
const L = preload("res://scripts/pvp/pvp_layout.gd")
const M = preload("res://scripts/pvp/pvp_match.gd")
const RW = preload("res://scripts/pvp/pvp_rank_wire.gd")
const BREW = preload("res://scripts/pvp/pvp_brew.gd")
const NF = preload("res://scripts/pvp/pvp_name_filter.gd")
const SK = preload("res://scripts/pvp/zt_skill.gd")
const AI_NAMES: Array = ["番茄小厨", "锅铲达人", "辣椒酱酱", "奶酪猎手", "蜂蜜罐罐", "煎蛋侠", "饺子王", "胡椒粉", "寿司卷卷", "炸鸡腿", "芝士球", "小笼包"]
const MODES: Array = ["cheese", "soccer", "guard", "stew", "brew", "ratking", "swap"]   # stew = 新玩法「把对手下锅」（3v3，规则在 pvp_match）
const CODE_CHARS: String = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"   # 去掉容易看错的 0/O、1/I

var port: int = 24680
var fill_wait: float = 8.0
var quit_after: int = 0           # 测试用：结束这么多局后退出
var log_path: String = ""
var status_path: String = ""      # --status=文件：每 5 秒写一次正在打的局数和连着的人数（自动更新据此等空闲再重启）
var status_t: float = 0.0
var wire: W
var acc: float = 0.0
var last_t: float = 0.0
var layouts_ready: bool = false
var peers: Dictionary = {}        # peer -> {name, at, match, slot, party}
var queues: Dictionary = {}       # 排队键（cheese / soccer / guard:难度）-> [{peers, at, mode, diff}]
var parties: Dictionary = {}      # 队伍码 -> {leader, members: [peer], mode, diff}
var matches: Dictionary = {}      # id -> Match
var match_peers: Dictionary = {}  # id -> {slot: peer}
var tokens: Dictionary = {}       # token -> [match id, slot]
var match_tokens: Dictionary = {} # id -> {slot: token}
var ended_at: Dictionary = {}     # id -> 结束后经过的秒数
var next_match: int = 1
var finished: int = 0
var rng := RandomNumberGenerator.new()
var max_tick_ms: float = 0.0
# 防外挂（服务器只收操作，伤害、比分都在这里算；下面几项再堵几个口子）
var rtt_extra_ms: float = 0.0     # 测试用：弱网模拟的延迟在应用层，ENet 量不到，压测时补上
var rate: Dictionary = {}         # peer -> {"t": 本秒开始, "in": 操作包数, "lobby": 大厅包数, "bad": 连续超限秒数}
const RATE_INPUT: int = 120       # 每秒最多收这么多条操作包（正常 30）
const RATE_LOBBY: int = 6         # 每秒最多这么多次排队/组队操作
const RATE_BAD_KICK: int = 3      # 连续 3 秒超限就断开
const NAME_MAX: int = 16
# 排位：手机连上后发 T_TICKET 交入场券（排位中心签名），开局时卡片上的牌子/排位分/国旗取自它，打完把结果报给排位中心
const T_TICKET: int = 30
var rank_host: String = ""        # --rank=地址:端口（安装脚本填悉尼那台）
var rank_port: int = RW.PORT
var rank_conn: ENetConnection
var rank_peer: ENetPacketPeer
var rank_ok: bool = false
var rank_retry: float = 0.0
var rank_outbox: Array = []       # [rid, 包]，收到 ack 才删
var rank_sent_t: float = 0.0
var rank_wait: float = 0.0
var boot_id: String = ""
var seat_rank: Dictionary = {}    # 对局 -> [{badge, pts, cc}]（每个座位，人机是跟着真人编的）
var seat_ticket: Dictionary = {}  # 对局 -> {座位: 入场券}
var match_ranked: Dictionary = {} # 对局 -> 是不是排位赛


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--port="):
			port = int(a.substr(7))
		elif a.begins_with("--fill-wait="):
			fill_wait = float(a.substr(12))
		elif a.begins_with("--quit-after-matches="):
			quit_after = int(a.substr(21))
		elif a.begins_with("--log="):
			log_path = a.substr(6)
		elif a.begins_with("--status="):
			status_path = a.substr(9)
		elif a.begins_with("--rtt-extra="):
			rtt_extra_ms = float(a.substr(12))
		elif a.begins_with("--rank="):
			var hp: PackedStringArray = a.substr(7).split(":")
			rank_host = hp[0]
			rank_port = int(hp[1]) if hp.size() > 1 else RW.PORT
	boot_id = str(int(Time.get_unix_time_from_system()))
	rng.randomize()
	Engine.max_fps = 240
	var peer := ENetMultiplayerPeer.new()
	var err: int = peer.create_server(port, 256)
	if err != OK:
		_out("PVP_SERVER error create_server %d" % err)
		get_tree().quit(1)
		return
	# 不让服务器替手机互相转发，也不广播谁进谁出：手机之间不直接通信，只和裁判说话
	(multiplayer as SceneMultiplayer).server_relay = false
	multiplayer.multiplayer_peer = peer
	multiplayer.peer_disconnected.connect(_on_left)
	wire = W.new(multiplayer as SceneMultiplayer, 1)
	last_t = W.now()
	_out("PVP_SERVER listening port=%d fill_wait=%.0fs" % [port, fill_wait])
	# 预先读好所有地图（从 zt_arena 场景读，和画面同一张图）
	await get_tree().process_frame   # 根节点搭好后才能往里加临时的战斗场景
	for m in MODES:
		for st in range(1, L.stages(m) + 1):
			for d in (range(1, 5) if m == "guard" else [1]):
				var lay: Dictionary = await L.extract(get_tree(), m, st, d)
				_out("PVP_SERVER layout %s:%d:%d %dx%d solid=%d crates=%d pads=%d holes=%d" % [m, st, d, int(lay["cols"]), int(lay["rows"]), (lay["solid"] as Dictionary).size(), (lay["crates"] as Array).size(), (lay["pads"] as Array).size(), (lay["spawns"] as Array).size()])
	layouts_ready = true
	last_t = W.now()
	acc = 0.0
	_out("PVP_SERVER ready")


func _out(s: String) -> void:
	print(s)
	if log_path != "":
		var f := FileAccess.open(log_path, FileAccess.READ_WRITE if FileAccess.file_exists(log_path) else FileAccess.WRITE)
		if f != null:
			f.seek_end()
			f.store_line(s)


func _on_left(id: int) -> void:
	if not peers.has(id):
		return
	var info: Dictionary = peers[id]
	_unqueue(id)
	_party_leave(id)
	peers.erase(id)
	if info.has("match") and matches.has(int(info["match"])):
		var mid: int = int(info["match"])
		var slot: int = int(info["slot"])
		var mt: M = matches[mid]
		if (match_peers[mid] as Dictionary).get(slot, -1) == id:
			(match_peers[mid] as Dictionary).erase(slot)
			if mt.phase != M.PH_END:
				mt.away[slot] = true
				mt._ev_all(mt._ev(W.EV_AWAY, [["u8", slot], ["u8", 1]]))
				_out("PVP_SERVER match %d slot %d disconnected -> AI takes over" % [mid, slot])


func _process(_dt: float) -> void:
	if wire == null:
		return
	for m in wire.pump():
		_handle(int(m[0]), m[1])
	var t: float = W.now()
	acc += t - last_t
	last_t = t
	var guard: int = 0
	while acc >= R.DT and guard < 5:
		acc -= R.DT
		guard += 1
		var t0: int = Time.get_ticks_usec()
		_tick()
		if layouts_ready:
			max_tick_ms = maxf(max_tick_ms, float(Time.get_ticks_usec() - t0) / 1000.0)
	if acc > R.DT * 5.0:
		acc = 0.0
	_rank_pump(_dt)
	if status_path != "":
		status_t -= _dt
		if status_t <= 0.0:
			status_t = 5.0
			_write_status()


# 给自动更新看的：没打完的局数、连着的手机数（先写临时文件再改名，读的一方不会读到半截）
func _write_status() -> void:
	var live: int = 0
	for mid in matches:
		if (matches[mid] as M).phase != M.PH_END:
			live += 1
	var f := FileAccess.open(status_path + ".tmp", FileAccess.WRITE)
	if f == null:
		return
	f.store_string("matches=%d\npeers=%d\nready=%d\nt=%d\n" % [live, peers.size(), 1 if layouts_ready else 0, int(Time.get_unix_time_from_system())])
	f.close()
	DirAccess.rename_absolute(status_path + ".tmp", status_path)


func _peer(id: int, nm: String = "") -> Dictionary:
	if not peers.has(id):
		peers[id] = {"name": "玩家", "at": W.now()}
	if nm != "":
		peers[id]["name"] = nm
	return peers[id]


# 名字：去掉控制字符、换行，最多 16 个字
static func _clean_name(nm: String) -> String:
	var out: String = ""
	for i in nm.length():
		var c: int = nm.unicode_at(i)
		if c < 32 or c == 127 or (c >= 0x200B and c <= 0x200F) or (c >= 0x202A and c <= 0x202E):
			continue
		out += nm[i]
		if out.length() >= NAME_MAX:
			break
	out = out.strip_edges()
	# 屏蔽词（政治敏感、色情、辱骂等，见 pvp_name_filter.gd）：不让别人在 VS 和结算上看到，换成默认名
	if out != "" and NF.check(out) == "bad":
		return "厨神%04d" % (absi(hash(out)) % 10000)
	return out if out != "" else "玩家"


# 每个连接每秒的包数：超了就丢，连续几秒都超就断开（防刷包卡服务器）
func _rate_ok(from: int, kind: String, cap: int) -> bool:
	var now: float = W.now()
	if not rate.has(from):
		rate[from] = {"t": now, "in": 0, "lobby": 0, "bad": 0, "over": false}
	var r: Dictionary = rate[from]
	if now - float(r["t"]) >= 1.0:
		r["bad"] = int(r["bad"]) + 1 if bool(r["over"]) else 0
		r["t"] = now
		r["in"] = 0
		r["lobby"] = 0
		r["over"] = false
		if int(r["bad"]) >= RATE_BAD_KICK:
			_out("PVP_SERVER peer %d kicked: flooding" % from)
			rate.erase(from)
			(multiplayer.multiplayer_peer as ENetMultiplayerPeer).disconnect_peer(from)
			return false
	r[kind] = int(r[kind]) + 1
	if int(r[kind]) > cap:
		r["over"] = true
		return false
	return true


# 命中倒回上限按这个人的真实延迟算：单程延迟的步数 + 画面插值 3 步 + 2 步余量，不超过 REWIND_MAX。
# 这样谎报“我看到的是 0.4 秒前”也拿不到比真实网络更多的便宜
func _rewind_cap(pid: int) -> int:
	var ep := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if ep == null:
		return R.REWIND_MAX
	var pp: ENetPacketPeer = ep.get_peer(pid)
	if pp == null:
		return R.REWIND_MAX
	var rtt: float = pp.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME) + rtt_extra_ms
	var one_way: int = ceili(rtt * 0.5 / (1000.0 / float(R.TICK_RATE)))
	return clampi(one_way + 3 + 2, 3, R.REWIND_MAX)


func _handle(from: int, bytes: PackedByteArray) -> void:
	if bytes.is_empty():
		return
	var b := W.rd(bytes)
	var typ: int = b.get_u8()
	if typ == W.T_INPUT:
		if not _rate_ok(from, "in", RATE_INPUT):
			return
	elif typ == W.T_QUEUE or typ == W.T_PARTY or typ == W.T_CANCEL:
		if not _rate_ok(from, "lobby", RATE_LOBBY):
			return
	match typ:
		W.T_QUEUE:
			var mode: String = W.get_str(b)
			var nm: String = _clean_name(W.get_str(b))
			var tok: int = b.get_u64()
			var diff: int = b.get_u8() if b.get_available_bytes() > 0 else 1
			var skill: float = clampf(float(b.get_u8()) / 200.0, 0.0, 1.0) if b.get_available_bytes() > 0 else 0.5
			# 排位赛（用户 2026-12-11：单独的排位入口，只有排位改排位分）；旧手机没有这个字节 = 普通匹配；守卫战没有排位
			var ranked: bool = (b.get_u8() == 1) if b.get_available_bytes() > 0 else false
			if mode == "guard":
				ranked = false
			# 局外英雄等级 1~11（旧手机没有这个字节 = 1）；只影响伤害倍数，范围卡死防乱报
			var power: int = clampi(b.get_u8(), 1, 11) if b.get_available_bytes() > 0 else 1
			var ver: int = b.get_u8() if b.get_available_bytes() > 0 else 1   # 协议版本；旧包没有 = 1
			_peer(from, nm)
			peers[from]["skill"] = skill
			peers[from]["power"] = power
			peers[from]["ver"] = ver
			if tok != 0 and _resume(from, tok, nm):
				return
			if tok != 0:
				var g := W.buf()
				g.put_u8(W.T_GONE)
				wire.send(from, g.data_array, true)
			if not MODES.has(mode):
				return
			_unqueue(from)
			var group: Array = [from]
			var pc: String = String(peers[from].get("party", ""))
			if pc != "" and parties.has(pc):
				var pt: Dictionary = parties[pc]
				if int(pt["leader"]) != from:
					return   # 只有队长能开始排队
				pt["mode"] = mode
				pt["diff"] = diff
				group = (pt["members"] as Array).duplicate()
			if _ver_block(from, group, mode):
				return
			if group.size() > 1:
				for pid in group:
					_unqueue(pid)
			var cap: int = 4 if mode == "guard" else 6
			if group.size() > (cap if mode == "guard" else 3):
				group = group.slice(0, cap if mode == "guard" else 3)
			var qk: String = ("r:" if ranked else "") + _qkey(mode, diff)
			if not queues.has(qk):
				queues[qk] = []
			var gsk: float = 0.0
			for pid in group:
				gsk += float(peers[pid].get("skill", 0.5)) if peers.has(pid) else 0.5
			(queues[qk] as Array).append({"peers": group, "at": W.now(), "mode": mode, "diff": diff, "skill": gsk / float(group.size()), "ranked": ranked})
			for pid in group:
				peers[pid]["queue"] = qk
			_out("PVP_SERVER queue %s peers=%s name=%s" % [qk, str(group), nm])
			_lobby_updates()
		W.T_CANCEL:
			_unqueue(from)
			_lobby_updates()
		W.T_PROFILE:
			# 版本 5 起：自己的英雄打法和局外等级（队员不排队，也靠它报）；数字卡在合理范围里
			if _rate_ok(from, "lobby", RATE_LOBBY):
				var pf: Dictionary = _peer(from)
				pf["ver"] = maxi(int(pf.get("ver", 1)), b.get_u8())
				pf["power"] = clampi(b.get_u8(), 1, 11)
				pf["kit"] = W.clamp_kit(W.get_kit(b)) if b.get_available_bytes() > 0 else W.default_kit()
				# 外观：英雄编号 + 捏角色的零件（JSON 文本）；只转发给同局的人画模型，不参与规则
				if b.get_available_bytes() > 0:
					pf["look"] = {"hero": W.get_str(b).left(40), "cc": W.get_lstr(b).left(1500) if b.get_available_bytes() > 0 else ""}
		T_TICKET:
			if _rate_ok(from, "lobby", RATE_LOBBY):
				var tk: String = W.get_str(b)
				if not RW.ticket_fields(tk).is_empty():
					_peer(from)["ticket"] = tk
		W.T_PARTY:
			var op: int = b.get_u8()
			match op:
				0:
					var nm0: String = _clean_name(W.get_str(b))
					_peer(from)["ver"] = b.get_u8() if b.get_available_bytes() > 0 else 1
					if _ver_of(from) < W.MIN_VER:
						_party_err(from, "请更新游戏")
						return
					_party_create(from, nm0)
				1:
					var code: String = W.get_str(b).strip_edges().to_upper()
					var nm1: String = _clean_name(W.get_str(b))
					_peer(from)["ver"] = b.get_u8() if b.get_available_bytes() > 0 else 1
					if _ver_of(from) < W.MIN_VER:
						_party_err(from, "请更新游戏")
						return
					_party_join(from, code.left(8), nm1)
				2:
					_unqueue(from)
					_party_leave(from)
				3:
					var pc2: String = String(_peer(from).get("party", ""))
					if parties.has(pc2) and int(parties[pc2]["leader"]) == from:
						parties[pc2]["mode"] = W.get_str(b)
						parties[pc2]["diff"] = b.get_u8()
						_party_send(pc2)
						_ver_warn(pc2)
		W.T_READY:
			if peers.has(from) and peers[from].has("match"):
				var mt: M = matches.get(int(peers[from]["match"]))
				if mt != null:
					var s: int = int(peers[from]["slot"])
					mt.ready[s] = true
					if mt.phase != M.PH_WAIT and mt.away.has(s):
						mt.away.erase(s)
						mt._ev_all(mt._ev(W.EV_AWAY, [["u8", s], ["u8", 0]]))
		W.T_INPUT:
			if not peers.has(from) or not peers[from].has("match"):
				return
			var mt2: M = matches.get(int(peers[from]["match"]))
			if mt2 == null:
				return
			var slot2: int = int(peers[from]["slot"])
			var n: int = mini(b.get_u8(), 8)   # 一包最多 8 条（正常是本条 + 几条重发）
			mt2.rewind_cap[slot2] = _rewind_cap(from)
			for i in n:
				if b.get_available_bytes() <= 0:
					break
				mt2.push_input(slot2, W.get_input(b, _ver_of(from) >= 5))
		W.T_PING:
			var o2 := W.buf()
			o2.put_u8(W.T_PONG)
			o2.put_double(b.get_double())
			wire.send(from, o2.data_array, false)


static func _qkey(mode: String, diff: int) -> String:
	return "guard:%d" % maxi(1, diff) if mode == "guard" else mode


# 把某人（和他所在的整组）从排队里拿出来
func _unqueue(pid: int) -> void:
	for qk in queues:
		var q: Array = queues[qk]
		for g in q.duplicate():
			if (g["peers"] as Array).has(pid):
				q.erase(g)
				for o in g["peers"]:
					if peers.has(o):
						peers[o].erase("queue")
						if o != pid:
							var c := W.buf()
							c.put_u8(W.T_LOBBY)
							c.put_u8(0)
							c.put_u8(0)
							c.put_float(-1.0)   # 被队友取消了
							wire.send(o, c.data_array, true)


# ---------------- 组队 ----------------

func _new_code() -> String:
	for tries in 50:
		var c: String = ""
		for i in 6:
			c += CODE_CHARS[rng.randi() % CODE_CHARS.length()]
		if not parties.has(c):
			return c
	return str(rng.randi())


func _party_create(pid: int, nm: String) -> void:
	_peer(pid, nm)
	_party_leave(pid)
	var code: String = _new_code()
	parties[code] = {"leader": pid, "members": [pid], "mode": "cheese", "diff": 1}
	peers[pid]["party"] = code
	_out("PVP_SERVER party %s created by %d" % [code, pid])
	_party_send(code)


func _party_join(pid: int, code: String, nm: String) -> void:
	_peer(pid, nm)
	if not parties.has(code):
		_party_err(pid, "没有这个队伍码")
		return
	var pt: Dictionary = parties[code]
	if (pt["members"] as Array).has(pid):
		_party_send(code)
		return
	var cap: int = 4 if String(pt["mode"]) == "guard" else 3
	if (pt["members"] as Array).size() >= cap:
		_party_err(pid, "队伍满了")
		return
	_party_leave(pid)
	_unqueue(int(pt["leader"]))
	(pt["members"] as Array).append(pid)
	peers[pid]["party"] = code
	_party_send(code)
	_ver_warn(code)


func _party_leave(pid: int) -> void:
	if not peers.has(pid):
		return
	var code: String = String(peers[pid].get("party", ""))
	peers[pid].erase("party")
	if code == "" or not parties.has(code):
		return
	var pt: Dictionary = parties[code]
	(pt["members"] as Array).erase(pid)
	_send_partyinfo(pid, "", {})
	if (pt["members"] as Array).is_empty():
		parties.erase(code)
		return
	if int(pt["leader"]) == pid:
		pt["leader"] = (pt["members"] as Array)[0]
	_party_send(code)


# ---------------- 版本防呆 ----------------
# 旧包（313d19f 及更早）不带版本号 = 1。所选模式要的版本（W.MODE_VER）有人不够：取消这次排队并提示更新

func _ver_of(pid: int) -> int:
	return int(peers[pid].get("ver", 1)) if peers.has(pid) else 1


# 返回 true = 不让排（已经提示过）
func _ver_block(from: int, group: Array, mode: String) -> bool:
	var need: int = maxi(W.MIN_VER, int(W.MODE_VER.get(mode, 1)))
	if _ver_of(from) < need:
		_deny(from, "请更新游戏")
		return true
	var old: Array = []
	for pid in group:
		if pid != from and _ver_of(pid) < need:
			old.append(pid)
	if old.is_empty():
		return false
	_deny(from, "队友需要更新游戏")
	for pid in old:
		_party_err(pid, "请更新游戏才能和队友玩这个模式")
	_out("PVP_SERVER queue %s refused: old version peers=%s" % [mode, str(old)])
	return true


# 让手机退出匹配界面（旧包也认：T_LOBBY 人数上限 0 = 取消），再显示原因
func _deny(pid: int, why: String) -> void:
	var c := W.buf()
	c.put_u8(W.T_LOBBY)
	c.put_u8(0)
	c.put_u8(0)
	c.put_float(-1.0)
	wire.send(pid, c.data_array, true)
	_party_err(pid, why)


# 队长选的模式有队友的版本玩不了：先提醒队长（真正拦在开始排队时）
func _ver_warn(code: String) -> void:
	if not parties.has(code):
		return
	var pt: Dictionary = parties[code]
	var need: int = int(W.MODE_VER.get(String(pt["mode"]), 1))
	for pid in pt["members"]:
		if _ver_of(int(pid)) < need:
			_party_err(int(pt["leader"]), "队友需要更新游戏")
			return


func _party_err(pid: int, why: String) -> void:
	var o := W.buf()
	o.put_u8(W.T_PARTYERR)
	W.put_str(o, why)
	wire.send(pid, o.data_array, true)


func _party_send(code: String) -> void:
	var pt: Dictionary = parties[code]
	for pid in pt["members"]:
		_send_partyinfo(pid, code, pt)


func _send_partyinfo(to: int, code: String, pt: Dictionary) -> void:
	var o := W.buf()
	o.put_u8(W.T_PARTYINFO)
	W.put_str(o, code)
	W.put_str(o, String(pt.get("mode", "")))
	o.put_u8(int(pt.get("diff", 1)))
	var mem: Array = pt.get("members", [])
	o.put_u8(mem.size())
	for pid in mem:
		W.put_str(o, String(peers[pid]["name"]) if peers.has(pid) else "?")
		o.put_u8(1 if int(pt["leader"]) == int(pid) else 0)
		o.put_u8(1 if int(pid) == to else 0)
	wire.send(to, o.data_array, true)


# ---------------- 对局 ----------------

func _resume(from: int, tok: int, nm: String) -> bool:
	if not tokens.has(tok):
		return false
	var mid: int = int(tokens[tok][0])
	var slot: int = int(tokens[tok][1])
	var mt: M = matches.get(mid)
	if mt == null or mt.phase == M.PH_END:
		return false
	var old: int = (match_peers[mid] as Dictionary).get(slot, -1)
	if old != -1 and old != from and peers.has(old):
		peers[old].erase("match")
	match_peers[mid][slot] = from
	_peer(from, nm)
	peers[from]["match"] = mid
	peers[from]["slot"] = slot
	# 新连接的操作序号从 1 重新开始；手机重新加载完场景发 READY 后才收回 AI 的控制
	mt.last_seq[slot] = 0
	mt.inq[slot] = {}
	_send_matched(from, mt, slot, tok)
	_out("PVP_SERVER match %d slot %d resumed (peer %d)" % [mid, slot, from])
	return true


func _lobby_updates() -> void:
	for qk in queues:
		var q: Array = queues[qk]
		if q.is_empty():
			continue
		var cap: int = 4 if String(qk).begins_with("guard") else 6
		var oldest: float = W.now()
		var n: int = 0
		for g in q:
			oldest = minf(oldest, float(g["at"]))
			n += (g["peers"] as Array).size()
		for g in q:
			for pid in g["peers"]:
				var o := W.buf()
				o.put_u8(W.T_LOBBY)
				o.put_u8(mini(cap, n))
				o.put_u8(cap)
				o.put_float(maxf(0.0, _fill_wait_for(String(qk)) - (W.now() - oldest)))
				wire.send(pid, o.data_array, true)


func _tick() -> void:
	if layouts_ready:
		_form_matches()
	for mid in matches.keys():
		var mt: M = matches[mid]
		mt.step()
		if not mt.brew_claims.is_empty():
			_brew_claims(mid, mt)
		for ev in mt.out_events:
			var to: int = int(ev[0])
			var mp: Dictionary = match_peers[mid]
			if to < 0:
				for s in mp:
					wire.send(int(mp[s]), ev[1], true)
			elif mp.has(to):
				wire.send(int(mp[to]), ev[1], true)
		mt.out_events.clear()
		if mt.phase == M.PH_END:
			if not ended_at.has(mid):
				ended_at[mid] = 0.0
				finished += 1
				var st: Dictionary = mt.stats.duplicate()
				st["tick"] = mt.tick
				st["starved"] = mt.starved.duplicate()
				st["skipped"] = mt.skipped.duplicate()
				st["max_tick_ms"] = snappedf(max_tick_ms, 0.01)
				_rank_report(mid, mt)
				_out("PVP_MATCH_FINAL " + JSON.stringify({"id": mid, "mode": mt.mode_id, "diff": mt.diff, "names": mt.names, "ai": mt.is_ai, "away": mt.away.keys(), "board": mt.board(), "stats": st}))
			ended_at[mid] = float(ended_at[mid]) + R.DT
			if float(ended_at[mid]) > 0.5:
				if float(ended_at[mid]) > 8.0:
					_close_match(mid)
				continue
		_send_snaps(mid, mt)
	if quit_after > 0 and finished >= quit_after and matches.is_empty():
		_out("PVP_SERVER done")
		get_tree().quit(0)


func _close_match(mid: int) -> void:
	for s in (match_tokens.get(mid, {}) as Dictionary):
		tokens.erase(match_tokens[mid][s])
	for s in (match_peers.get(mid, {}) as Dictionary):
		var pid: int = match_peers[mid][s]
		if peers.has(pid):
			peers[pid].erase("match")
	matches.erase(mid)
	match_peers.erase(mid)
	match_tokens.erase(mid)
	ended_at.erase(mid)
	seat_rank.erase(mid)
	seat_ticket.erase(mid)
	match_ranked.erase(mid)


static func _avg(a: Array) -> float:
	var t: float = 0.0
	for v in a:
		t += float(v)
	return t / maxf(1.0, float(a.size()))


func _form_matches() -> void:
	var changed: bool = false
	for qk in queues:
		var q: Array = queues[qk]
		if q.is_empty():
			continue
		var guard: bool = String(qk).begins_with("guard")
		var cap: int = 4 if guard else 6
		# 按水平配人（用户 2026-12-10）：以等得最久的那组为准，只拉水平接近的组；等得越久范围越宽。
		# 凑满立刻开；等够 fill_wait 秒还不满，就带着已拉到的人开局，空位由人机补（人机强弱按真人水平定）
		var anchor: Dictionary = q[0]
		for g in q:
			if float(g["at"]) < float(anchor["at"]):
				anchor = g
		var waited: float = W.now() - float(anchor["at"])
		var win_sk: float = 0.15 + 0.08 * waited
		var pick: Array = []
		for g in q:
			if absf(float(g.get("skill", 0.5)) - float(anchor.get("skill", 0.5))) <= win_sk:
				pick.append(g)
		pick.sort_custom(func(x, y): return absf(float(x.get("skill", 0.5)) - float(anchor.get("skill", 0.5))) < absf(float(y.get("skill", 0.5)) - float(anchor.get("skill", 0.5))))
		pick.erase(anchor)
		pick.push_front(anchor)
		var n: int = 0
		for g in pick:
			n += (g["peers"] as Array).size()
		if n < cap and waited < _fill_wait_for(String(qk)):
			continue
		# 按排队先后把整组放进两队（3v3 每队 3 个座位，一组人一定在同一队）；放不下的组留着等下一局
		var room: Array = [4, 0] if guard else [3, 3]
		var teams: Array = [[], []]
		for g in pick:
			var sz: int = (g["peers"] as Array).size()
			var t: int = 0 if int(room[0]) >= int(room[1]) else 1
			if sz > int(room[t]):
				t = 1 - t
			if sz > int(room[t]):
				continue
			room[t] = int(room[t]) - sz
			(teams[t] as Array).append_array(g["peers"])
			q.erase(g)
		if (teams[0] as Array).is_empty() and (teams[1] as Array).is_empty():
			continue
		var g0: Dictionary = {"mode": "guard" if guard else String(qk).trim_prefix("r:"), "diff": int(String(qk).get_slice(":", 1)) if guard else 1}
		for pid in teams[0] + teams[1]:
			if peers.has(pid):
				peers[pid].erase("queue")
		_start_match(String(g0["mode"]), int(g0["diff"]), teams, String(qk).begins_with("r:"))
		changed = true
	if changed:
		_lobby_updates()


# 排位队列多等一会儿真人（普通匹配的 2.5 倍），还不满才用人机补
func _fill_wait_for(qk: String) -> float:
	return fill_wait * (2.5 if qk.begins_with("r:") else 1.0)


func _start_match(mode: String, diff: int, teams: Array, ranked: bool = false) -> void:
	var cap: int = 4 if mode == "guard" else 6
	var stage: int = rng.randi_range(1, L.stages(mode))
	var lay: Dictionary = L.cache[L.key(mode, stage, diff)]
	var seat_names: Array = []
	var seat_ai: Array = []
	var seat_peer: Dictionary = {}
	var ai_names: Array = AI_NAMES.duplicate()
	for i in cap:
		seat_names.append("")
		seat_ai.append(true)
	for t in 2:
		var base: int = 0 if t == 0 else 3
		for k in (teams[t] as Array).size():
			var s: int = base + k
			var pid: int = teams[t][k]
			seat_ai[s] = false
			seat_names[s] = String(peers[pid]["name"]) if peers.has(pid) else "玩家"
			seat_peer[s] = pid
	for i in cap:
		if seat_ai[i]:
			# 补位人机的名字要像真人（幽灵补位）：一半用和玩家默认名一样的「厨神1234」，一半用昵称
			if rng.randf() < 0.5:
				seat_names[i] = "厨神%04d" % rng.randi_range(1000, 9999)
			else:
				seat_names[i] = String(ai_names[rng.randi() % ai_names.size()])
				ai_names.erase(seat_names[i])
	var mid: int = next_match
	next_match += 1
	var mt := M.new()
	mt.setup(mid, mode, stage, lay, seat_names, seat_ai, rng.randi(), diff)
	# 补位人机强弱：对手按对面真人的水平（连胜就强、连败就弱），队友稍微反过来一点（同 scripts/pvp/zt_skill.gd）
	var tsk: Array = [[], []]
	for s2 in seat_peer:
		var pid2: int = seat_peer[s2]
		(tsk[0 if (mode == "guard" or int(s2) < 3) else 1] as Array).append(float(peers[pid2].get("skill", 0.5)) if peers.has(pid2) else 0.5)
	for t2 in 2:
		var foes: Array = tsk[1 - t2]
		var own: Array = tsk[t2]
		if not foes.is_empty():
			mt.ai_k[t2] = SK.foe_k(_avg(foes))
			mt.foe_team[t2] = own.is_empty() and mode != "guard"
		elif not own.is_empty():
			mt.ai_k[t2] = SK.ally_k(_avg(own))
	# 局外英雄等级：真人用自己报的；补位人机取这局真人的平均（幽灵补位，看不出差别）
	var pw_sum: float = 0.0
	for s3 in seat_peer:
		var pw: int = int(peers[seat_peer[s3]].get("power", 1)) if peers.has(seat_peer[s3]) else 1
		mt.players[int(s3)]["power"] = pw
		pw_sum += float(pw)
	var pw_ai: int = clampi(roundi(pw_sum / maxf(1.0, float(seat_peer.size()))), 1, 11)
	# 英雄打法（版本 5）：真人用自己报的 kit；旧包和人机按主厨近战
	for s4 in seat_peer:
		mt.players[int(s4)]["kit"] = (peers[seat_peer[s4]].get("kit", W.default_kit()) as Dictionary).duplicate() if peers.has(seat_peer[s4]) else W.default_kit()
		mt.players[int(s4)]["look"] = (peers[seat_peer[s4]].get("look", {}) as Dictionary).duplicate() if peers.has(seat_peer[s4]) else {}
	# 补位人机也按各自的英雄打（足球里大家都一样，只换外观）
	for i5 in cap:
		if not seat_peer.has(i5):
			var ah: Dictionary = W.AI_HEROES[rng.randi() % W.AI_HEROES.size()]
			mt.players[i5]["kit"] = (ah["kit"] as Dictionary).duplicate()
			mt.players[i5]["look"] = {"hero": String(ah["hero"]), "cc": ""}
	for i2 in cap:
		if not seat_peer.has(i2):
			mt.players[i2]["power"] = pw_ai
	var styles: Array = []
	for pl in mt.players:
		styles.append(int((pl.get("kit", {}) as Dictionary).get("style", 0)))
	_out("PVP_SERVER match %d ai_k=%s kit_style=%s" % [mid, str(mt.ai_k), str(styles)])
	matches[mid] = mt
	match_peers[mid] = seat_peer
	_seat_ranks(mid, cap, seat_peer)
	match_ranked[mid] = ranked
	match_tokens[mid] = {}
	for s in seat_peer:
		var tok: int = absi((rng.randi() << 31) ^ rng.randi() ^ (mid << 8) ^ s) + 1
		tokens[tok] = [mid, s]
		match_tokens[mid][s] = tok
		var pid: int = seat_peer[s]
		peers[pid]["match"] = mid
		peers[pid]["slot"] = s
		_send_matched(pid, mt, s, tok)
	_out("PVP_SERVER match %d start ranked=%s mode=%s diff=%d humans=%d names=%s ai=%s" % [mid, str(ranked), mode, diff, seat_peer.size(), str(seat_names), str(seat_ai)])


func _send_matched(pid: int, mt: M, slot: int, tok: int) -> void:
	var o := W.buf()
	o.put_u8(W.T_MATCHED)
	o.put_u32(mt.id)
	W.put_str(o, mt.mode_id)   # 手机看到的模式名（收买鼠王在服务器里按奶酪争霸跑，mode 是 cheese）
	o.put_u8(mt.stage)
	o.put_u8(slot)
	o.put_u64(tok)
	o.put_u32(mt.tick)
	o.put_u8(mt.size)
	for i in mt.size:
		W.put_str(o, String(mt.names[i]))
		o.put_u8(1 if mt.is_ai[i] else 0)
	# 已经打碎的木箱（重连时用）
	var gone: Array = []
	for c in mt.lay["crates"]:
		if not mt.crate_hp.has(c):
			gone.append(c)
	o.put_u8(gone.size())
	for c in gone:
		o.put_u8(c.x)
		o.put_u8(c.y)
	o.put_u8(mt.diff)
	# 每个座位的段位牌（0 无，1~5 = D~S）、排位分、国家；旧手机读不到这段也没关系
	var sr: Array = seat_rank.get(mt.id, [])
	o.put_u8(sr.size())
	for r in sr:
		o.put_u8(RW.badge_id(String(r["badge"])))
		o.put_u16(clampi(int(r["pts"]), 0, 65535))
		W.put_str(o, String(r["cc"]))
	o.put_u8(1 if bool(match_ranked.get(mt.id, false)) else 0)   # 这局是不是排位赛（队员的手机靠它显示“排位赛”）
	# 版本 5：服务器版本（手机据此决定操作里带不带 aimk）+ 每个座位的英雄打法（画别人的弹道/投掷物）；旧手机读不到这段也没关系
	o.put_u8(W.PROTO)
	o.put_u8(mt.size)
	for i in mt.size:
		W.put_kit(o, mt.players[i].get("kit", W.default_kit()))
	# 每个座位的外观（英雄编号、捏角色零件）：手机按它换别人的模型
	o.put_u8(mt.size)
	for i in mt.size:
		var lk: Dictionary = mt.players[i].get("look", {})
		W.put_str(o, String(lk.get("hero", "")))
		W.put_lstr(o, String(lk.get("cc", "")))
	wire.send(pid, o.data_array, true)


func _send_snaps(mid: int, mt: M) -> void:
	var mp: Dictionary = match_peers[mid]
	if mp.is_empty():
		return
	var tail: PackedByteArray = mt.snapshot_body()
	for s in mp:
		var o := W.buf()
		o.put_u8(W.T_SNAP)
		o.put_u32(mt.tick)
		o.put_u32(int(mt.last_seq[s]))
		o.put_u8(mini(255, (mt.inq[s] as Dictionary).size()))
		o.put_data(tail)
		wire.send(int(mp[s]), o.data_array, false)


# ---------------- 排位 ----------------

func _seat_ranks(mid: int, cap: int, seat_peer: Dictionary) -> void:
	var humans: Array = []
	var tick: Dictionary = {}
	var out: Array = []
	for i in cap:
		out.append({})
	for s in seat_peer:
		var pid: int = seat_peer[s]
		var tk: String = String(peers[pid].get("ticket", "")) if peers.has(pid) else ""
		var f: Dictionary = RW.ticket_fields(tk)
		if f.is_empty():
			out[s] = {"badge": "", "pts": RW.START_POINTS, "cc": ""}
		else:
			tick[s] = tk
			out[s] = {"badge": String(f["badge"]), "pts": int(f["pts"]), "cc": String(f["cc"])}
			humans.append(out[s])
	for i in cap:
		if (out[i] as Dictionary).is_empty():
			out[i] = RW.ghost_rank(humans, rng)
	seat_rank[mid] = out
	seat_ticket[mid] = tick


func _rank_report(mid: int, mt: M) -> void:
	if rank_host == "":
		return
	var seats: Array = []
	var bd: Dictionary = mt.board()
	var picks: Dictionary = {}
	for pl in bd["players"]:
		picks[int(pl["slot"])] = int(pl.get("picks", 0))
	var tick: Dictionary = seat_ticket.get(mid, {})
	for i in mt.size:
		seats.append({"team": 0 if mt.mode == "guard" else (0 if i < 3 else 1), "ai": bool(mt.is_ai[i]) or not tick.has(i), "ticket": String(tick.get(i, "")), "picks": int(picks.get(i, 0))})
	var rid: String = boot_id + "-" + str(mid)
	# left = 打完时还掉线没回来的座位（排位里按逃跑算：输 + 额外扣分）
	rank_outbox.append([rid, RW.pack({"t": "report", "rid": rid, "mode": mt.mode_id, "winner": int(mt.winner), "seats": seats,
		"ranked": bool(match_ranked.get(mid, false)), "left": mt.away.keys()})])
	rank_sent_t = 0.0


# 大锅换规则：真人做出一道菜 → 问排位中心是不是全世界第一个（带这个人的入场券，排位中心验签名拿到玩家ID、用他的昵称记录）
var brew_wait: Dictionary = {}   # rid -> [对局号, 菜谱, 座位]


func _brew_claims(mid: int, mt: M) -> void:
	var tick: Dictionary = seat_ticket.get(mid, {})
	for c in mt.brew_claims:
		var slot: int = int(c["slot"])
		if rank_host == "" or not tick.has(slot):
			continue   # 没连排位中心 / 这个人没有入场券（离线账号）：不能记首创
		var rid: String = "dish-%s-%d-%d-%d" % [boot_id, mid, int(c["recipe"]), mt.tick]
		brew_wait[rid] = [mid, int(c["recipe"]), slot]
		rank_outbox.append([rid, RW.pack({"t": "dish", "rid": rid, "recipe": int(c["recipe"]), "ticket": String(tick[slot])})])
		rank_sent_t = 0.0
	mt.brew_claims.clear()


func _brew_ack(m: Dictionary) -> void:
	var rid: String = String(m.get("rid", ""))
	if not brew_wait.has(rid):
		return
	var w: Array = brew_wait[rid]
	brew_wait.erase(rid)
	if bool(m.get("first", false)) and matches.has(int(w[0])):
		var mt: M = matches[int(w[0])]
		if mt.phase != M.PH_END:
			BREW.announce_first(mt, int(w[1]), int(w[2]))
		_out("PVP_SERVER brew first recipe=%d match=%d slot=%d" % [int(w[1]), int(w[0]), int(w[2])])


func _rank_pump(dt: float) -> void:
	if rank_host == "":
		return
	if rank_conn == null:
		if rank_outbox.is_empty():
			return
		rank_retry -= dt
		if rank_retry > 0.0:
			return
		rank_conn = ENetConnection.new()
		if rank_conn.create_host(1, 2) != OK:
			rank_conn = null
			rank_retry = 10.0
			return
		rank_peer = rank_conn.connect_to_host(rank_host, rank_port, 2)
		rank_ok = false
		rank_sent_t = 0.0
		rank_wait = 0.0
		return
	for guard in 32:
		var ev: Array = rank_conn.service(0)
		var typ: int = int(ev[0])
		if typ == ENetConnection.EVENT_NONE or typ == ENetConnection.EVENT_ERROR:
			break
		if typ == ENetConnection.EVENT_CONNECT:
			rank_ok = true
			rank_sent_t = 0.0
		elif typ == ENetConnection.EVENT_DISCONNECT:
			rank_conn = null
			rank_peer = null
			rank_ok = false
			rank_retry = 10.0
			return
		elif typ == ENetConnection.EVENT_RECEIVE:
			var m: Dictionary = RW.unpack((ev[1] as ENetPacketPeer).get_packet())
			if String(m.get("t", "")) == "ack":
				for r in rank_outbox.duplicate():
					if String(r[0]) == String(m.get("rid", "")):
						rank_outbox.erase(r)
				_brew_ack(m)
				_out("PVP_SERVER rank ack %s ok=%s" % [String(m.get("rid", "")), str(m.get("ok", false))])
	if not rank_ok:
		rank_wait += dt
		if rank_wait > 8.0:   # 连不上：断开稍后重试
			rank_conn.destroy()
			rank_conn = null
			rank_retry = 20.0
		return
	rank_sent_t -= dt
	if rank_sent_t <= 0.0 and not rank_outbox.is_empty():
		rank_sent_t = 15.0   # 没收到 ack 的每 15 秒重发一次（排位中心按编号去重）
		for r in rank_outbox:
			rank_peer.send(0, r[1], ENetPacketPeer.FLAG_RELIABLE)
	if rank_outbox.size() > 500:
		rank_outbox = rank_outbox.slice(-500)
