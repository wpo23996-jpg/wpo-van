extends Node
# 手机这边的排位中心连接（挂在 /root/ZtRank，切场景不断）。规则见 pvp_rank_wire.gd。
# - 第一次打开游戏随机生成玩家ID和密钥（存 user://zt_net.cfg 的 [rank] 段），之后一直用它们登录。
# - 登录（hello）拿回：自己的排位分、国家、牌子、历史、入场券。入场券排队时交给对战服，打完由对战服报给排位中心。
# - 连不上时用上次存下的数据显示主页；排行榜显示“连不上排位服务器”。

signal me_changed

const RW = preload("res://scripts/pvp/pvp_rank_wire.gd")
const CFG: String = "user://zt_net.cfg"
const SERVERS_FILE: String = "res://pvp_servers.json"

var host_addr: String = ""
var host_port: int = RW.PORT
var conn: ENetConnection
var peer: ENetPacketPeer
var connected: bool = false
var connecting_t: float = 0.0
var retry_t: float = 0.0
var hello_t: float = 0.0
var my_id: String = ""
var my_secret: String = ""
var my_name: String = ""
var my_hero: String = ""
var me: Dictionary = {}          # 最近一次登录拿到的自己的数据
var ticket: String = ""
var next_rq: int = 1
var waiting: Dictionary = {}     # rq -> [回调, 发出时间]
var outbox: Array = []           # 还没连上时先攒着的请求
var cfg := ConfigFile.new()
var sec: String = "rank"


var set_up: bool = false


func _ready() -> void:
	setup()


func setup() -> void:
	if set_up:
		return
	set_up = true
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--rank-profile="):   # 测试：一台电脑开好几个手机端，各用各的账号
			sec = "rank_" + a.substr(15)
	cfg.load(CFG)
	my_id = String(cfg.get_value(sec, "id", ""))
	my_secret = String(cfg.get_value(sec, "secret", ""))
	if my_id == "" or my_secret == "":
		var c := Crypto.new()
		my_id = c.generate_random_bytes(16).hex_encode()
		my_secret = c.generate_random_bytes(16).hex_encode()
		cfg.set_value(sec, "id", my_id)
		cfg.set_value(sec, "secret", my_secret)
		cfg.save(CFG)
	var cached: Variant = JSON.parse_string(String(cfg.get_value(sec, "me", "{}")))
	me = cached if cached is Dictionary else {}
	ticket = String(cfg.get_value(sec, "ticket", ""))
	my_name = String(cfg.get_value("net", "name", ""))
	_load_host()


func _load_host() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--rank-server="):
			var hp: PackedStringArray = a.substr(14).split(":")
			host_addr = hp[0]
			host_port = int(hp[1]) if hp.size() > 1 else RW.PORT
			return
	if FileAccess.file_exists(SERVERS_FILE):
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(SERVERS_FILE))
		if d is Dictionary and (d as Dictionary).get("rank") is Dictionary:
			host_addr = String(d["rank"].get("host", ""))
			host_port = int(d["rank"].get("port", RW.PORT))


func available() -> bool:
	return host_addr != ""


func _process(dt: float) -> void:
	if host_addr == "":
		return
	if conn == null:
		retry_t -= dt
		if retry_t <= 0.0:
			_connect()
		return
	for guard in 64:
		var ev: Array = conn.service(0)
		var typ: int = int(ev[0])
		if typ == ENetConnection.EVENT_NONE or typ == ENetConnection.EVENT_ERROR:
			break
		if typ == ENetConnection.EVENT_CONNECT:
			connected = true
			hello()
			for o in outbox:
				peer.send(0, o, ENetPacketPeer.FLAG_RELIABLE)
			outbox.clear()
		elif typ == ENetConnection.EVENT_DISCONNECT:
			_drop()
			return
		elif typ == ENetConnection.EVENT_RECEIVE:
			_on_msg(RW.unpack((ev[1] as ENetPacketPeer).get_packet()))
	if not connected:
		connecting_t += dt
		if connecting_t > 6.0:
			_drop()
			return
	else:
		hello_t += dt
		if hello_t > 1800.0:   # 半小时换一次入场券
			hello()
	var t: float = Time.get_ticks_msec() / 1000.0
	for rq in waiting.keys():
		if t - float(waiting[rq][1]) > 7.0:
			var cb: Callable = waiting[rq][0]
			waiting.erase(rq)
			if cb.is_valid():
				cb.call({"err": "timeout"})


func _connect() -> void:
	conn = ENetConnection.new()
	if conn.create_host(1, 2) != OK:
		conn = null
		retry_t = 10.0
		return
	peer = conn.connect_to_host(host_addr, host_port, 2)
	connected = false
	connecting_t = 0.0
	if peer == null:
		conn = null
		retry_t = 10.0


func _drop() -> void:
	if conn != null:
		conn.destroy()
	conn = null
	peer = null
	connected = false
	retry_t = 15.0
	outbox.clear()
	for rq in waiting.keys():
		var cb: Callable = waiting[rq][0]
		if cb.is_valid():
			cb.call({"err": "offline"})
	waiting.clear()


func _send(d: Dictionary, cb: Callable = Callable()) -> void:
	if host_addr == "":
		if cb.is_valid():
			cb.call({"err": "offline"})
		return
	d["rq"] = next_rq
	if cb.is_valid():
		waiting[next_rq] = [cb, Time.get_ticks_msec() / 1000.0]
	next_rq += 1
	var b: PackedByteArray = RW.pack(d)
	if connected and peer != null:
		peer.send(0, b, ENetPacketPeer.FLAG_RELIABLE)
	else:
		outbox.append(b)
		if conn == null:
			_connect()


func _on_msg(m: Dictionary) -> void:
	if m.is_empty():
		return
	var rq: int = int(m.get("rq", 0))
	if String(m.get("t", "")) == "me" and not m.has("err"):
		_set_me(m.duplicate())
	if waiting.has(rq):
		var cb: Callable = waiting[rq][0]
		waiting.erase(rq)
		if cb.is_valid():
			cb.call(m)


func _set_me(m: Dictionary) -> void:
	ticket = String(m.get("ticket", ticket))
	m.erase("ticket")
	m.erase("rq")
	m.erase("t")
	me = m
	cfg.load(CFG)   # 先重读：这个文件对战端也在写（上一局的重连令牌），拿开机时的旧内容整份存回去会把令牌写回来，导致重复判逃跑
	cfg.set_value(sec, "me", JSON.stringify(me))
	cfg.set_value(sec, "ticket", ticket)
	cfg.save(CFG)
	me_changed.emit()


# ---------------- 给界面用 ----------------

func hello(cb: Callable = Callable()) -> void:
	hello_t = 0.0
	var cc: String = OS.get_locale().get_slice("_", 1).left(2).to_upper() if OS.get_locale().contains("_") else ""
	cfg.load(CFG)
	var nm: String = String(cfg.get_value("net", "name", my_name))
	_send({"t": "hello", "id": my_id, "secret": my_secret, "name": nm, "hero": my_hero, "cc": cc}, cb)


func top(board: String, cc: String, cb: Callable) -> void:
	_send({"t": "top", "board": board, "cc": cc, "id": my_id}, cb)


func profile(tag: String, cb: Callable) -> void:
	_send({"t": "profile", "tag": tag}, cb)


# 改名：服务器检查通过才算数（回调拿到 {"ok": true/false, "why": 原因}）；成功后本机昵称（联机排队用的名字）也一起换
func rename(nm: String, cb: Callable) -> void:
	_send({"t": "rename", "id": my_id, "secret": my_secret, "name": nm}, func(r: Dictionary) -> void:
		if bool(r.get("ok", false)):
			cfg.load(CFG)
			cfg.set_value("net", "name", String(r["name"]))
			cfg.save(CFG)
			my_name = String(r["name"])
			if r.get("me") is Dictionary:
				var d: Dictionary = r["me"]
				d["ticket"] = ticket
				_set_me(d)
		cb.call(r))


# 填好友的邀请码（回调 {"ok": true/false, "why": none/self/old/done/auth/offline/timeout}）
func invite(code: String, cb: Callable) -> void:
	_send({"t": "invite", "id": my_id, "secret": my_secret, "code": code}, func(r: Dictionary) -> void:
		if bool(r.get("ok", false)) and r.get("me") is Dictionary:
			var d: Dictionary = r["me"]
			d["ticket"] = ticket
			_set_me(d)
		cb.call(r))


# 大锅换规则的菜谱：每道菜的全球首创者（回调 {"dishes": [{r, name, cc, tag, t}]} 或 {"err": ...}）
func book(cb: Callable) -> void:
	_send({"t": "book"}, cb)


func report(tag: String, cb: Callable) -> void:
	_send({"t": "report_name", "id": my_id, "secret": my_secret, "tag": tag}, cb)


# 入场券过期就不交（交了也会被排位中心拒），这局只是不算分
func ticket_now() -> String:
	var f: Dictionary = RW.ticket_fields(ticket)
	if f.is_empty() or int(f["exp"]) < int(Time.get_unix_time_from_system()):
		return ""
	return ticket


static func find(tree: SceneTree) -> Node:
	var n: Node = tree.root.get_node_or_null("ZtRank")
	if n == null:
		n = load("res://scripts/pvp/pvp_rank_client.gd").new()
		n.name = "ZtRank"
		n.setup()
		tree.root.add_child.call_deferred(n)
	return n
