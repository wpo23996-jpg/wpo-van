extends Node
# 联机手机端（网络部分）。挂在场景树根上（Engine meta "zt_net"），从匹配界面一直活到战斗结束，切场景不断线。
#  · 大厅：排队、显示找到几个人、匹配成功后拿到对局号、座位、名单、重连令牌。
#  · 对局：自己的角色按下就在本机先动（预测），服务器结果回来后对账、平滑拉回；
#          别人的角色、老鼠、球晚 INTERP_TICKS 步显示，在两个收到的位置之间平滑过渡。
#  · 掉线：自动重连，带令牌回到原座位（期间服务器 AI 代打）。
# 画面由 zt_arena（通过 pvp_arena_link.gd）或测试用的 pvp_view.gd 负责，这里不画任何东西。
# 同时记录实测数据（预测偏差、停顿/瞬移帧、命中判定一致率、最终结果是否和服务器一致），测试时写进日志。

signal lobby(found: int, cap: int, wait_left: float)
signal matched(info: Dictionary)
signal net_event(kind: int, data: Dictionary)
signal gone()
signal connection(ok: bool)
signal party(info: Dictionary)       # 队伍变化：{code, mode, diff, members: [{name, leader, me}]}；code 为空 = 不在队里
signal party_error(msg: String)
signal lobby_cancelled()             # 队长或队友取消了排队

const R = preload("res://scripts/pvp/pvp_rules.gd")
const KING_SV = preload("res://scripts/pvp/pvp_king.gd")
const SWAP_SV = preload("res://scripts/pvp/pvp_swap.gd")
const W = preload("res://scripts/pvp/pvp_wire.gd")
const L = preload("res://scripts/pvp/pvp_layout.gd")
const INTERP_TICKS: float = 3.0
const SEND_REDUNDANT: int = 6
const CFG: String = "user://zt_net.cfg"
const ZT_SKILL = preload("res://scripts/pvp/zt_skill.gd")
const STEW_K = preload("res://scripts/pvp/zt_stew_k.gd")
const BREW_K = preload("res://scripts/pvp/zt_brew_k.gd")
var brew_eff: String = ""     # 大锅换规则：当前全场效果（服务器 EV_BREW 状态），预测走路倍数用
var brew_owner: int = 0
var brew_st: Dictionary = {}  # 大锅换规则：最近一次全量状态（测试机器人找食材用）

var host: String = "127.0.0.1"
var host_locked: bool = false
var port: int = 24680
var my_name: String = "玩家"
var bot: bool = false
var log_path: String = ""
var seed_v: int = 7
var quit_after_end: bool = false
var requeue_n: int = 0              # 测试：打完再排几局（不退出程序，模拟玩家连打几局）
var auto_mode: String = ""          # 测试：启动后直接排这个模式
var auto_diff: int = 1
var party_file: String = ""         # 测试组队：文件不存在就开队并把队伍码写进去，存在就读码进队
var proto: int = W.PROTO            # 发给服务器的协议版本（测试可用 --proto= 装成旧包）
var party_size: int = 0             # 测试组队：队长等队里凑够这么多人再开始排
var use_arena: bool = false         # 匹配成功后进 zt_arena 战斗画面（手机正式流程；测试加 --arena）
var auto_arena: bool = true         # 匹配成功后自己切到战斗场景（菜单接管时关掉，由菜单播 VS 再进）
var hero_model: String = ""         # 自己选的英雄模型（res:// 路径），发给服务器，别人的画面里也用它
var hero_kit: Dictionary = {"style": 0}   # 自己英雄的打法（W.kit_from_def；大厅按选的英雄设，测试可 --hero-json=路径）
var hero_cc: String = ""            # 捏角色的零件（JSON 文本，hero_model = cc_player 时才有）：别人的手机靠它还原外观
var srv_proto: int = 1              # 这局服务器的协议版本（MATCHED 末尾；旧服务器没有 = 1）
var drop_at: float = -1.0           # 测试：对局开始后第几秒主动断线
var drop_for: float = 0.0           # 测试：断多少秒再重连
var lag_ms: float = 0.0
var jitter_ms: float = 0.0
var loss: float = 0.0
var wire: W
var input_source: Callable          # 画面层提供的读操作函数：func(me: Dictionary) -> Dictionary

var state: String = "idle"          # idle / connecting / queued / matched / playing / ended / reconnecting
var want_mode: String = ""
var want_diff: int = 1
var want_ranked: bool = false   # 排位赛队列
var party_info: Dictionary = {}
var pending_ops: Array = []         # 连上服务器之前点的组队操作，连上后补发
var token: int = 0
var info: Dictionary = {}           # 匹配结果：id, mode, stage, slot, names, ai
var lay: Dictionary = {}
var slot: int = -1
var seq: int = 0
var me: Dictionary = {}
var prev_pos: Vector3 = Vector3.ZERO
var vis_off: Vector3 = Vector3.ZERO
var pending: Array = []
var pred_hist: Dictionary = {}
var knock_seqs: Dictionary = {}
var acc: float = 0.0
var last_t: float = 0.0
var tick_scale: float = 1.0
var snaps: Array = []
var last_snap_tick: int = -1
var clock_off: float = 0.0
var clock_set: bool = false
var render_off: float = 0.0
var last_rt: float = 0.0
var server_buf: int = 0
var world: Dictionary = {}          # 最新一张快照里的模式数据（比分、倒计时、生命、波次、金币…）
var render: Dictionary = {}         # slot -> 当前显示状态
var swap_mate: int = -1             # 换身汤：我正在开的身体（换身中 = 对面那人的座位；没换身 = -1）。换身期间本机不预测自己，按快照显示
var rats_r: Dictionary = {}         # id -> 当前显示状态
var cheeses_r: Array = []
var ball_r: Vector3 = Vector3.ZERO
var turrets_r: Array = []
var naive: Dictionary = {}
var ended: bool = false
var end_data: Dictionary = {}
var rng := RandomNumberGenerator.new()
var bot_dir: Vector3 = Vector3.ZERO
var bot_t: float = 0.0
var ping_t: float = 0.0
var rtts: Array = []
var trace: FileAccess = null
var play_t: float = 0.0
var dropped_once: bool = false
var drop_left: float = 0.0
var reconnect_t: float = 0.0
var wall_last: float = 0.0       # 上一帧的系统时间（秒）：两帧之间隔太久 = 手机切后台回来了
var snap_wall: float = 0.0       # 最后一次收到快照的系统时间

# ---- 实测数据 ----
var m_pred_err: Array = []
var m_knock_err: Array = []
var m_vis_max: float = 0.0
var m_frames: int = 0
var m_remote_frames: int = 0
var m_freeze: int = 0
var m_jump: int = 0
var m_naive_freeze: int = 0
var m_naive_jump: int = 0
var m_extrap: int = 0
var m_swings: int = 0
var m_seen: Dictionary = {}
var m_agree_comp: int = 0
var m_agree_now: int = 0
var m_atk_results: int = 0
var m_events: Dictionary = {}
var m_snaps: int = 0
var m_snaps_late: int = 0
var m_start: float = 0.0
var m_reconnects: int = 0
var m_lobby_msgs: int = 0


func _ready() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(CFG) == OK:
		if not host_locked:   # 菜单按所选地区设好了地址，就不用存档里的旧地址
			host = String(cfg.get_value("net", "host", host))
			port = int(cfg.get_value("net", "port", port))
		token = int(cfg.get_value("net", "token", 0))
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--host="):
			host = a.substr(7)
		elif a.begins_with("--port="):
			port = int(a.substr(7))
		elif a == "--bot":
			bot = true
		elif a.begins_with("--name="):
			my_name = a.substr(7)
		elif a.begins_with("--queue="):
			auto_mode = a.substr(8)
		elif a.begins_with("--diff="):
			auto_diff = int(a.substr(7))
		elif a == "--ranked":
			want_ranked = true   # 测试：排排位队列
		elif a.begins_with("--party-file="):
			party_file = a.substr(13)
		elif a.begins_with("--party-size="):
			party_size = int(a.substr(13))
		elif a.begins_with("--hero-json="):
			hero_kit = W.kit_from_def(load("res://assets/zt/heroes/zt_hero.gd").load_def(a.substr(12)))   # 测试：用这个英雄的打法
			Engine.set_meta("zt_hero_json", a.substr(12))   # 带画面测试时战斗场景也换上这个英雄
			hero_model = String(load("res://assets/zt/heroes/zt_hero.gd").load_def(a.substr(12)).get("id", ""))
		elif a == "--look=cc":
			# 测试：用默认捏角色（外观和武器打法都按它）
			var ccs: GDScript = load("res://scripts/zt_cc.gd")
			var cfg0: Dictionary = ccs.default_cfg()
			hero_model = "cc_player"
			hero_cc = JSON.stringify(cfg0)
			hero_kit = W.kit_from_def(ccs.make_def(cfg0))
		elif a.begins_with("--proto="):
			proto = int(a.substr(8))   # 测试：装成旧包（1 = 313d19f 及更早，不带版本号的包）
		elif a.begins_with("--lag="):
			lag_ms = float(a.substr(6))
		elif a.begins_with("--jitter="):
			jitter_ms = float(a.substr(9))
		elif a.begins_with("--loss="):
			loss = float(a.substr(7)) / 100.0
		elif a.begins_with("--log="):
			log_path = a.substr(6)
		elif a.begins_with("--seed="):
			seed_v = int(a.substr(7))
		elif a.begins_with("--drop-at="):
			drop_at = float(a.substr(10))
		elif a.begins_with("--drop-for="):
			drop_for = float(a.substr(11))
		elif a == "--arena":
			use_arena = true
		elif a == "--quit-after-end":
			quit_after_end = true
		elif a.begins_with("--requeue="):
			requeue_n = int(a.substr(10))
		elif a.begins_with("--trace="):
			trace = FileAccess.open(a.substr(8), FileAccess.WRITE)
	if bot:
		token = 0   # 测试机器人不读上次的令牌
	rng.seed = seed_v * 7919 + 13
	last_t = W.now()
	if DisplayServer.get_name() == "headless":
		Engine.max_fps = 60   # 无界面测试时按手机 60 帧刷新
	if party_file != "":
		party.connect(_test_party)
		party_error.connect(func(m: String): _out("PVP_CLIENT party error: " + m))
		if FileAccess.file_exists(party_file):
			party_join(FileAccess.get_file_as_string(party_file).strip_edges())
		else:
			party_create()
	elif auto_mode != "":
		queue(auto_mode, auto_diff, want_ranked)


func _test_party(pi: Dictionary) -> void:
	if pi.is_empty():
		return
	_out("PVP_CLIENT party code=%s members=%d leader=%s" % [pi["code"], (pi["members"] as Array).size(), party_leader()])
	if party_leader() and not FileAccess.file_exists(party_file):
		var f := FileAccess.open(party_file, FileAccess.WRITE)
		f.store_string(String(pi["code"]))
		f.close()
	if party_leader() and (pi["members"] as Array).size() >= party_size and state != "queued" and auto_mode != "":
		queue(auto_mode, auto_diff, want_ranked)


func _out(s: String) -> void:
	print(s)
	if log_path != "":
		var f := FileAccess.open(log_path, FileAccess.READ_WRITE if FileAccess.file_exists(log_path) else FileAccess.WRITE)
		if f != null:
			f.seek_end()
			f.store_line(s)


func _save_token() -> void:
	if bot:
		return
	var cfg := ConfigFile.new()
	cfg.load(CFG)
	cfg.set_value("net", "host", host)
	cfg.set_value("net", "port", port)
	cfg.set_value("net", "token", token)
	cfg.set_value("net", "token_at", int(Time.get_unix_time_from_system()) if token != 0 else 0)   # 存整数：存小数会被写成 1.79692e+09 丢精度
	# 重开游戏时判断“逃跑”要用：这局的模式、用的英雄、是不是排位
	cfg.set_value("net", "token_mode", String(info.get("mode", "")) if token != 0 else "")
	cfg.set_value("net", "token_hero", hero_model if token != 0 else "")
	cfg.set_value("net", "token_ranked", bool(info.get("ranked", false)) if token != 0 else false)
	cfg.save(CFG)


# ---------------- 连接和大厅 ----------------

func _connect() -> bool:
	var peer := ENetMultiplayerPeer.new()
	var err: int = peer.create_client(host, port)
	if err != OK:
		_out("PVP_CLIENT error create_client %d" % err)
		return false
	(multiplayer as SceneMultiplayer).server_relay = false
	multiplayer.multiplayer_peer = peer
	# 断线要快点发现（ENet 默认最长要等 30 秒）：最短 1.5 秒、最长 4 秒没回应就算断
	var sp: ENetPacketPeer = peer.get_peer(1)
	if sp != null:
		sp.set_timeout(32, 1500, 4000)
	if not multiplayer.connected_to_server.is_connected(_on_connected):
		multiplayer.connected_to_server.connect(_on_connected)
		multiplayer.connection_failed.connect(_on_failed)
		multiplayer.server_disconnected.connect(_on_lost)
	if wire == null:
		wire = W.new(multiplayer as SceneMultiplayer, seed_v)
		wire.lag_ms = lag_ms
		wire.jitter_ms = jitter_ms
		wire.loss = loss
	return true


# 匹配界面调用：开始排队（会先连服务器）
func is_online() -> bool:
	return wire != null and multiplayer.multiplayer_peer != null and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer) \
		and multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED


func queue(mode: String, diff: int = 1, ranked: bool = false) -> void:
	want_mode = mode
	want_diff = diff
	want_ranked = ranked and mode != "guard"
	if is_online():
		_send_queue()
	else:
		state = "connecting"
		if not _connect():
			connection.emit(false)


# 组队：先连上服务器再发
func party_create() -> void:
	_party_op(0, [])


func party_join(code: String) -> void:
	_party_op(1, [code])


func party_leave() -> void:
	_party_op(2, [])
	party_info = {}


func party_mode(mode: String, diff: int) -> void:
	_party_op(3, [mode, diff])


func _party_op(op: int, args: Array) -> void:
	if not is_online():
		pending_ops.append([op, args])
		if state == "idle" or state == "ended":
			state = "connecting_party"
			if not _connect():
				connection.emit(false)
		return
	var o := W.buf()
	o.put_u8(W.T_PARTY)
	o.put_u8(op)
	match op:
		0:
			W.put_str(o, my_name)
			if proto > 0:
				o.put_u8(proto)   # 协议版本（旧服务器忽略）；测试 --proto=0 = 完全不带，和旧包一样
		1:
			W.put_str(o, String(args[0]))
			W.put_str(o, my_name)
			if proto > 0:
				o.put_u8(proto)
		3:
			W.put_str(o, String(args[0]))
			o.put_u8(int(args[1]))
	wire.send(1, o.data_array, true)
	if op == 0 or op == 1:
		send_profile()   # 队员不排队：进队时就把自己的英雄报上去


func in_party() -> bool:
	return String(party_info.get("code", "")) != ""


func party_leader() -> bool:
	for m in party_info.get("members", []):
		if bool(m["me"]):
			return bool(m["leader"])
	return true


func cancel() -> void:
	if state == "queued" or state == "connecting":
		var o := W.buf()
		o.put_u8(W.T_CANCEL)
		if wire != null and state == "queued":
			wire.send(1, o.data_array, true)
		state = "idle"


func _on_connected() -> void:
	send_ticket()
	connection.emit(true)
	if state == "connecting_party":
		state = "idle"
	var ops: Array = pending_ops.duplicate()
	pending_ops.clear()
	for op in ops:
		_party_op(int(op[0]), op[1])
	if state == "reconnecting":
		_send_queue(token)
	elif state == "connecting":
		_send_queue()


func _on_failed() -> void:
	_out("PVP_CLIENT connection failed")
	if state == "reconnecting":
		reconnect_t = 2.0
	else:
		state = "idle"
		connection.emit(false)


func _on_lost() -> void:
	_out("PVP_CLIENT server lost")
	party_info = {}
	party.emit(party_info)
	if state == "reconnecting":
		return
	if state == "playing" or state == "matched":
		_begin_reconnect(1.0)
	else:
		state = "idle"
		connection.emit(false)


func _begin_reconnect(after: float) -> void:
	state = "reconnecting"
	reconnect_t = after
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()


# 排位入场券（排位中心签名）：对战服用它在 VS 卡片上显示牌子/排位分/国旗，打完把结果报回排位中心。旧服务器会忽略
func send_ticket() -> void:
	var rk: Node = get_tree().root.get_node_or_null("ZtRank") if is_inside_tree() else null
	if rk == null:
		return
	# 排位中心发了新券（开机先用的是存档里的旧券）就马上补交一次
	if not rk.is_connected("me_changed", _on_rank_me):
		rk.connect("me_changed", _on_rank_me)
	if wire == null:
		return
	var tk: String = String(rk.call("ticket_now"))
	if tk == "":
		return
	var o := W.buf()
	o.put_u8(30)   # pvp_server.T_TICKET
	W.put_str(o, tk)
	wire.send(1, o.data_array, true)


func _on_rank_me() -> void:
	if is_online():
		send_ticket()


func _send_queue(tok: int = 0) -> void:
	send_ticket()
	send_profile()
	var o := W.buf()
	o.put_u8(W.T_QUEUE)
	W.put_str(o, want_mode)
	W.put_str(o, my_name)
	o.put_u64(tok)
	o.put_u8(want_diff)
	o.put_u8(int(round(ZT_SKILL.value() * 200.0)))   # 玩家水平 0~200：服务器按它配人、定补位人机强弱（旧服务器会忽略这个字节）
	o.put_u8(1 if want_ranked else 0)   # 排位赛（只有排位改排位分）
	o.put_u8(_power_lv())   # 局外英雄等级 1~11（战斗 b69f4f0）：服务器按它算这个人的攻击和受伤；旧服务器忽略
	if proto > 0:
		o.put_u8(proto)   # 协议版本：服务器用它挡住不支持所选模式的旧包；旧服务器忽略
	wire.send(1, o.data_array, true)
	if state != "reconnecting":
		state = "queued"


# 版本 5：报自己的英雄打法和局外等级（排队前、开队/进队后、队员换英雄时）。旧服务器不认这个消息，直接忽略
func send_profile() -> void:
	if proto < 5 or wire == null or not is_online():
		return
	var o := W.buf()
	o.put_u8(W.T_PROFILE)
	o.put_u8(proto)
	o.put_u8(_power_lv())
	W.put_kit(o, hero_kit)
	W.put_str(o, hero_model)
	W.put_lstr(o, hero_cc)
	wire.send(1, o.data_array, true)


# 当前英雄的局外等级（存档 zt_save.cfg [power] <hero_id>，1~11）
func _power_lv() -> int:
	if bot or hero_model == "":
		return 1
	var c := ConfigFile.new()
	c.load("user://zt_save.cfg")
	return clampi(int(c.get_value("power", hero_model, 1)), 1, 11)


# 战斗场景搭好后调用：交出碰撞图（和画面同一张），告诉服务器可以开始了
func set_ready(layout: Dictionary) -> void:
	lay = L.copy(layout)
	for c in info.get("gone_crates", []):
		(lay["solid"] as Dictionary).erase(c)
	var o := W.buf()
	o.put_u8(W.T_READY)
	wire.send(1, o.data_array, true)
	if trace != null:
		trace.store_line(JSON.stringify({"hdr": {"slot": slot, "mode": info["mode"], "stage": info["stage"], "lag": lag_ms, "jitter": jitter_ms, "loss": loss}}))


func _on_matched(b: StreamPeerBuffer) -> void:
	brew_eff = ""
	brew_owner = 0
	var resumed: bool = state == "reconnecting"
	var mid: int = b.get_u32()
	var mode: String = W.get_str(b)
	var stage: int = b.get_u8()
	slot = b.get_u8()
	token = b.get_u64()
	var st: int = b.get_u32()
	var n: int = b.get_u8()
	var names: Array = []
	var ai: Array = []
	for i in n:
		names.append(W.get_str(b))
		ai.append(b.get_u8() == 1)
	var gone_c: Array = []
	var g: int = b.get_u8()
	for i in g:
		var x: int = b.get_u8()
		var y: int = b.get_u8()
		gone_c.append(Vector2i(x, y))
	var mdiff: int = b.get_u8() if b.get_available_bytes() > 0 else 1
	# 每个座位的段位牌/排位分/国家（新服务器才有）
	var ranks: Array = []
	if b.get_available_bytes() > 0:
		var rn: int = b.get_u8()
		for i in rn:
			if b.get_available_bytes() < 4:
				break
			var bid: int = b.get_u8()
			var pts: int = b.get_u16()
			ranks.append({"badge": ["", "D", "C", "B", "A", "S"][clampi(bid, 0, 5)], "pts": pts, "cc": W.get_str(b)})
	var m_ranked: bool = (b.get_u8() == 1) if b.get_available_bytes() > 0 else false
	# 版本 5：服务器版本 + 每个座位的英雄打法
	srv_proto = b.get_u8() if b.get_available_bytes() > 0 else 1
	var kits: Array = []
	if b.get_available_bytes() > 0:
		for i in b.get_u8():
			kits.append(W.get_kit(b))
	# 每个座位的外观：英雄编号 + 捏角色零件
	var looks: Array = []
	if b.get_available_bytes() > 0:
		for i in b.get_u8():
			var lh: String = W.get_str(b)
			var ls: String = W.get_lstr(b)
			var lc: Variant = JSON.parse_string(ls) if ls != "" else null
			looks.append({"hero": lh, "cc": lc if lc is Dictionary else {}})
	info = {"id": mid, "mode": mode, "stage": stage, "slot": slot, "names": names, "ai": ai, "gone_crates": gone_c, "resumed": resumed, "diff": mdiff, "ranks": ranks, "ranked": m_ranked, "kits": kits, "looks": looks}
	_save_token()
	clock_off = float(st) - W.now() * float(R.TICK_RATE)
	render_off = clock_off
	clock_set = false
	snap_wall = 0.0
	snaps.clear()
	last_snap_tick = -1
	pending.clear()
	pred_hist.clear()
	seq = 0
	me = {}
	# 用户 2026-12-11 真机：打完一局（ended=true）后不重开游戏再开一局，ended 一直留着 → _local_tick 直接返回、
	# 一条操作都不发，人物站在出生点走不动。每次匹配成功（新局或重连）都清掉上一局的结束状态
	ended = false
	end_data = {}
	if not resumed:
		world = {}
		render.clear()
		rats_r.clear()
		cheeses_r.clear()
		turrets_r.clear()
		knock_seqs.clear()
		play_t = 0.0
		dropped_once = false
	state = "matched"
	if resumed:
		m_reconnects += 1
	_out("PVP_CLIENT matched id=%d mode=%s stage=%d slot=%d resumed=%s names=%s ai=%s" % [mid, mode, stage, slot, resumed, str(names), str(ai)])
	matched.emit(info)
	if use_arena:
		if resumed and Engine.has_meta("zt_net_match") and not lay.is_empty():
			set_ready(lay)   # 战斗画面还在：断线重连后接着打，不重新加载场景
		elif auto_arena:
			goto_arena()
		return
	if bot or input_source.is_null() and DisplayServer.get_name() == "headless":
		# 无界面测试：自己读地图（相当于手机加载战斗场景）
		var layout: Dictionary = await L.extract(get_tree(), mode, stage, mdiff)
		set_ready(layout)


# 战斗场景用的名单：zt_arena 读 zt_match_names（第 0 个是自己，接着我方，第 4 个起是对方）
func arena_names() -> Array:
	var names: Array = info.get("names", [])
	var mine: Array = []
	var foes: Array = []
	for s in names.size():
		if s == slot:
			continue
		var team_s: int = 0 if info["mode"] == "guard" else (0 if s < 3 else 1)
		var my_t: int = 0 if info["mode"] == "guard" else (0 if slot < 3 else 1)
		(mine if team_s == my_t else foes).append(String(names[s]))
	var out: Array = [String(names[slot])] + mine
	while out.size() < 4:
		out.append("")
	return out + foes


func goto_arena() -> void:
	# 新玩法模式（如 stew 把对手下锅）= 基础模式地图 + 玩法规则，和单机 zt_menu.arena_meta 同一套
	load("res://scripts/zt_menu.gd").arena_meta(String(info["mode"]))
	Engine.set_meta("zt_arena_stage", info["stage"])
	Engine.set_meta("zt_guard_diff", clampi(int(info.get("diff", 1)), 1, 14))
	Engine.set_meta("zt_match_names", arena_names())
	Engine.set_meta("zt_net_match", true)
	get_tree().change_scene_to_file("res://zt_arena.tscn")


# ---------------- 每帧 ----------------

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_check_resume(1.0)


# 用户 2026-12-11 真机：对局中切后台再回来，要等十几二十秒才恢复。原因是 iOS 在后台把游戏整个停住，
# 回来时 ENet 还以为连着，要等它自己超时才发现断了。现在回到前台（或两帧之间隔了 3 秒以上、或 2.5 秒没收到快照；加载场景卡一下不算）
# 就立刻丢掉旧连接、马上重连续上这一局（服务器在这期间让 AI 代打）
func _check_resume(limit: float = 3.0) -> void:
	var now_w: float = Time.get_unix_time_from_system()
	var gap: float = now_w - wall_last if wall_last > 0.0 else 0.0
	wall_last = now_w
	if gap > limit and (state == "playing" or state == "matched") and not ended:
		_out("PVP_CLIENT resumed from background after %.1fs -> reconnect now" % gap)
		_begin_reconnect(0.0)


func _process(dt: float) -> void:
	if wire == null:
		return
	_check_resume()
	if state == "playing" and not ended and snap_wall > 0.0 and Time.get_unix_time_from_system() - snap_wall > 2.5:
		_out("PVP_CLIENT no snapshot for 2.5s -> reconnect now")
		snap_wall = 0.0
		_begin_reconnect(0.0)
	if state == "reconnecting":
		reconnect_t -= dt
		drop_left -= dt
		if reconnect_t <= 0.0 and drop_left <= 0.0:
			reconnect_t = 2.0
			_out("PVP_CLIENT reconnecting…")
			_connect()
	for m in wire.pump():
		_handle(m[1])
	if state != "playing" and state != "matched":
		return
	if me.is_empty():
		return
	m_frames += 1
	var t: float = W.now()
	acc += t - last_t
	last_t = t
	tick_scale = 0.95 if server_buf < 1 else (1.05 if server_buf > 3 else 1.0)
	var step_dt: float = R.DT * tick_scale
	var guard: int = 0
	while acc >= step_dt and guard < 4:
		acc -= step_dt
		guard += 1
		_local_tick()
	if acc > step_dt * 4.0:
		acc = 0.0
	ping_t -= dt
	if ping_t <= 0.0 and not ended:
		ping_t = 0.5
		var o := W.buf()
		o.put_u8(W.T_PING)
		o.put_double(W.now())
		wire.send(1, o.data_array, false)
	if int(world.get("phase", 0)) == 2:
		play_t += dt
		if drop_at >= 0.0 and not dropped_once and play_t >= drop_at:
			dropped_once = true
			drop_left = drop_for
			_out("PVP_CLIENT test drop for %.0fs" % drop_for)
			_begin_reconnect(drop_for)
			return
	_render(dt, clampf(acc / step_dt, 0.0, 1.0))


func _make_input() -> Dictionary:
	var inp: Dictionary
	if bot:
		inp = _bot_input()
	elif not input_source.is_null():
		inp = input_source.call(me)
	else:
		inp = {"mx": 0.0, "mz": 0.0, "aim": 0.0, "atk": false}
	if String(info.get("mode", "")) == "stew":
		inp = _stew_input(inp)
	return {"mx": R.quant_axis(float(inp.get("mx", 0.0))), "mz": R.quant_axis(float(inp.get("mz", 0.0))), "aim": R.quant_yaw(float(inp.get("aim", 0.0))),
		"atk": bool(inp.get("atk", false)), "ult": bool(inp.get("ult", false)), "build": bool(inp.get("build", false)),
		"build_h": bool(inp.get("build_h", false)), "build_m": bool(inp.get("build_m", false)), "upg": bool(inp.get("upg", false)),
		"tap": bool(inp.get("tap", false))}


# 把对手下锅（和服务器 pvp_stew.filter_input 一致，预测才不会被拉回）：汤圆 / 被扛着不能动，点攻击 = 挣扎；
# 扛着人不能出手；旁边 1.7 米有敌方汤圆时点攻击 = 扛（不挥锅）
func _stew_input(inp: Dictionary) -> Dictionary:
	var o: Dictionary = inp.duplicate()
	if bool(me.get("dump_on", false)) or bool(me.get("carried", false)):
		o["tap"] = bool(o.get("tap", false)) or bool(o.get("atk", false))
		o["mx"] = 0.0
		o["mz"] = 0.0
		o["atk"] = false
		o["ult"] = false
		return o
	if bool(me.get("carrying", false)):
		o["atk"] = false
		o["ult"] = false
		return o
	if bool(o.get("atk", false)):
		for s in render:
			var rs: Dictionary = render[s]
			if int(s) != slot and int(rs["team"]) != int(me["team"]) and bool(rs.get("dump_on", false)) and not bool(rs.get("carried", false)) \
					and (rs["pos"] as Vector3).distance_to(me["pos"]) < STEW_K.LIFT_R:
				o["atk"] = false
				o["tap"] = true
				break
	return o


# 大锅换规则：按当前效果设走路倍数（服务器 pvp_brew.rules 给每个人设同样的 bspd / bacc）
func _brew_pred() -> void:
	if String(info.get("mode", "")) != "brew" or me.is_empty():
		return
	me["bspd"] = BREW_K.spd_k(brew_eff, brew_owner, int(me.get("team", 0)))
	me["bacc"] = BREW_K.acc_k(brew_eff)


func _local_tick() -> void:
	if ended or lay.is_empty() or int(world.get("phase", 0)) != 2:
		return
	seq += 1
	var inp: Dictionary = _make_input()
	inp["seq"] = seq
	inp["view"] = last_rt
	prev_pos = me["pos"]
	me["hold"] = int(world.get("ball_holder", -1)) == slot   # 足球持球时普攻=踢球，不耗弹药（和服务器一致）
	_brew_pred()
	var kind: int = 0
	if swap_mate < 0:
		kind = R.step_player(lay, me, inp)
	pending.append(inp)
	pred_hist[seq] = me["pos"]
	if (me["kv"] as Vector3).length() > 0.01:
		knock_seqs[seq] = true
	if kind > 0:
		m_swings += 1
		var seen: Array = []
		if info["mode"] != "guard":
			for s in render:
				var rs: Dictionary = render[s]
				if int(rs["team"]) != int(me["team"]) and not bool(rs["down"]):
					var hit: bool = R.in_arc(me["pos"], float(me["yaw"]), rs["pos"]) if kind == 1 else (me["pos"] as Vector3).distance_to(rs["pos"]) <= R.ULT_RADIUS + R.RADIUS
					if hit:
						seen.append(int(s))
		m_seen[seq] = seen
		net_event.emit(-1, {"slot": slot, "ult": kind == 2, "pos": me["pos"], "yaw": me["yaw"], "local": true})
		_trace_ev(["swing", slot, kind, snappedf(me["pos"].x, 0.001), snappedf(me["pos"].z, 0.001), snappedf(float(me["yaw"]), 0.001)])
	var o := W.buf()
	o.put_u8(W.T_INPUT)
	var n: int = mini(SEND_REDUNDANT, pending.size())
	o.put_u8(n)
	for i in range(pending.size() - n, pending.size()):
		W.put_input(o, pending[i], srv_proto >= 5 and proto >= 5)
	wire.send(1, o.data_array, false)
	if pending.size() > 90:
		pending = pending.slice(pending.size() - 90)


func _bot_input() -> Dictionary:
	# 测试机器人（在手机端跑，走完整的预测流程）：按模式找目标，时不时绕一下
	bot_t -= R.DT
	var mypos: Vector3 = me["pos"]
	if bot_t <= 0.0:
		bot_t = rng.randf_range(0.35, 1.0)
		var a: float = rng.randf() * TAU
		bot_dir = Vector3(sin(a), 0, cos(a))
	var target: Vector3 = mypos + bot_dir
	var aim_at: Vector3 = Vector3.INF
	var foe: Dictionary = {}
	var fd: float = 999.0
	for s in render:
		var rs: Dictionary = render[s]
		if int(rs["team"]) == int(me["team"]) or bool(rs["down"]):
			continue
		var d: float = mypos.distance_to(rs["pos"])
		if d < fd:
			fd = d
			foe = rs
	var rat: Dictionary = {}
	var rd: float = 999.0
	for id in rats_r:
		var d2: float = mypos.distance_to(rats_r[id]["pos"])
		if d2 < rd:
			rd = d2
			rat = rats_r[id]
	match _base_mode():
		"brew":
			# 测试机器人：拿着食材就去锅，空手去捡最近的食材，路上有敌人就打
			var hold: Array = brew_st.get("hold", [])
			if slot < hold.size() and int(hold[slot]) > 0:
				target = R.cell_pos(lay, lay["pot"])
			else:
				var bd2: float = 999.0
				for it in brew_st.get("items", []):
					if mypos.distance_to(it["pos"]) < bd2:
						bd2 = mypos.distance_to(it["pos"])
						target = it["pos"]
		"cheese":
			var best: Vector3 = Vector3.INF
			var bd: float = 999.0
			for ch in cheeses_r:
				if float(ch["fly"]) <= 0.0 and mypos.distance_to(ch["pos"]) < bd:
					bd = mypos.distance_to(ch["pos"])
					best = ch["pos"]
			if best != Vector3.INF and (foe.is_empty() or bd < fd):
				target = best
			elif not foe.is_empty():
				target = foe["pos"]
		"soccer":
			var gx: float = R.half_w(lay) if int(me["team"]) == 0 else -R.half_w(lay)
			var bh: int = int(world.get("ball_holder", -1))
			if bh == slot:
				# 自己带球：往对方球门带，9 米内射门
				target = Vector3(gx, 0, 0)
				if mypos.distance_to(target) < 9.0:
					aim_at = target
			else:
				target = ball_r
		"guard":
			if not rat.is_empty():
				target = rat["pos"]
	var shoot_r: float = R.REACH + 0.3 if String(info["mode"]) == "soccer" else 7.5
	if aim_at == Vector3.INF and not foe.is_empty() and fd < shoot_r and int(world.get("ball_holder", -1)) != slot:
		aim_at = foe["pos"]
	if aim_at == Vector3.INF and not rat.is_empty() and rd < shoot_r:
		aim_at = rat["pos"]
	var mv: Vector3 = (target - mypos)
	mv.y = 0.0
	mv = (mv.normalized() * 0.85 + bot_dir * 0.35).normalized() if mv.length() > 0.8 else bot_dir * 0.4
	var aim: float = float(me["yaw"])
	var atk: bool = false
	if aim_at != Vector3.INF:
		aim = atan2(aim_at.x - mypos.x, aim_at.z - mypos.z)
		atk = rng.randf() < 0.5
	return {"mx": mv.x, "mz": mv.z, "aim": aim, "atk": atk, "ult": float(me.get("ult", 0.0)) >= 1.0 and aim_at != Vector3.INF, "build": String(info["mode"]) == "guard" and int(world.get("gold", 0)) >= 60, "build_h": String(info["mode"]) == "guard" and int(world.get("gold", 0)) >= 50, "build_m": String(info["mode"]) == "guard" and int(world.get("gold", 0)) >= 70 and rng.randf() < 0.5}


# ---------------- 收包 ----------------

func _handle(bytes: PackedByteArray) -> void:
	if bytes.is_empty():
		return
	var b := W.rd(bytes)
	var typ: int = b.get_u8()
	match typ:
		W.T_LOBBY:
			var found: int = b.get_u8()
			var cap: int = b.get_u8()
			var wl: float = b.get_float()
			m_lobby_msgs += 1
			if cap == 0:
				if state == "queued":
					state = "idle"
				lobby_cancelled.emit()
				return
			if state == "idle" or state == "ended":
				state = "queued"   # 队长替整队点了开始
				want_mode = String(party_info.get("mode", want_mode))
			lobby.emit(found, cap, wl)
		W.T_PARTYINFO:
			var code: String = W.get_str(b)
			var pmode: String = W.get_str(b)
			var pdiff: int = b.get_u8()
			var mem: Array = []
			for i in b.get_u8():
				var nm: String = W.get_str(b)
				var ld: bool = b.get_u8() == 1
				var mine: bool = b.get_u8() == 1
				mem.append({"name": nm, "leader": ld, "me": mine})
			party_info = {} if code == "" else {"code": code, "mode": pmode, "diff": pdiff, "members": mem}
			party.emit(party_info)
		W.T_PARTYERR:
			party_error.emit(W.get_str(b))
		W.T_MATCHED:
			_on_matched(b)
		W.T_GONE:
			token = 0
			_save_token()
			if state == "reconnecting":
				state = "idle"
			gone.emit()
		W.T_SNAP:
			_on_snap(b)
		W.T_EVENT:
			_on_event(b)
		W.T_PONG:
			var sent: float = b.get_double()
			rtts.append((W.now() - sent) * 1000.0)


func _on_snap(b: StreamPeerBuffer) -> void:
	var tick: int = b.get_u32()
	var ack: int = b.get_u32()
	server_buf = b.get_u8()
	m_snaps += 1
	if tick <= last_snap_tick:
		m_snaps_late += 1
		return
	last_snap_tick = tick
	snap_wall = Time.get_unix_time_from_system()
	var w: Dictionary = {}
	w["phase"] = b.get_u8()
	w["phase_t"] = b.get_float()
	w["time"] = b.get_float()
	w["hold_team"] = b.get_8()
	w["hold_left"] = b.get_float()
	w["score"] = [b.get_16(), b.get_16()]
	w["lives"] = b.get_16()
	w["wave"] = b.get_16()
	w["gold"] = b.get_16()
	w["overtime"] = b.get_u8() == 1
	w["safe_r"] = b.get_float()
	w["lives_max"] = b.get_16()
	w["diff"] = b.get_u8()
	w["waves_n"] = b.get_u8()
	var n: int = b.get_u8()
	var ps: Dictionary = {}
	for i in n:
		var p: Dictionary = W.get_player(b)
		p["ai"] = b.get_u8() == 1
		ps[int(p["slot"])] = p
	var nr: int = b.get_u8()
	var rs: Dictionary = {}
	for i in nr:
		var id: int = b.get_u16()
		var pos: Vector3 = W.get_pos(b)
		var yaw: float = float(b.get_u8()) / 256.0 * TAU
		var hp: float = float(b.get_u8()) / 255.0
		var carry: int = b.get_u8()
		rs[id] = {"id": id, "pos": pos, "yaw": yaw, "hp": hp, "carry": carry}
	var nc: int = b.get_u8()
	var cs: Array = []
	for i in nc:
		var cid: int = b.get_u16()
		var cpos: Vector3 = W.get_pos(b)
		var cfrom: Vector3 = W.get_pos(b)
		var fly: float = float(b.get_u8()) / 100.0
		cs.append({"id": cid, "pos": cpos, "from": cfrom, "fly": fly})
	var ball: Vector3 = W.get_pos(b)
	var ballv: Vector3 = W.get_pos(b)
	var bh: int = b.get_u8()
	w["ball_holder"] = bh if bh != 255 else -1
	var nt: int = b.get_u8()
	var ts: Array = []
	for i in nt:
		ts.append({"pad": b.get_u8(), "kind": b.get_u8(), "lv": b.get_u8()})
	w["ball_v"] = ballv
	if String(info.get("mode", "")) == "ratking" and b.get_available_bytes() > 0:
		w["king"] = KING_SV.get_snap(b)   # 收买鼠王：快照末尾的鼠王
	if String(info.get("mode", "")) == "swap" and b.get_available_bytes() > 0:
		w["swap"] = SWAP_SV.get_snap(b)   # 换身汤：快照末尾的汤碗、换身中的两人
		var mate_was: int = swap_mate
		swap_mate = -1
		for pr in (w["swap"]["pairs"] as Array):
			if int(pr["a"]) == slot:
				swap_mate = int(pr["b"])
			elif int(pr["b"]) == slot:
				swap_mate = int(pr["a"])
		if mate_was >= 0 and swap_mate < 0:
			pending.clear()   # 刚换回：换身期间发的操作是开对面身体的，不拿来重放到自己身上
	world = w
	cheeses_r = cs
	turrets_r = ts
	if state == "matched" and int(w["phase"]) >= 1:
		state = "playing"
		_out("PVP_CLIENT playing tick=%d" % tick)
	snaps.append({"tick": tick, "players": ps, "rats": rs, "ball": ball})
	while snaps.size() > 40:
		snaps.pop_front()
	var sample: float = float(tick) - W.now() * float(R.TICK_RATE)
	if not clock_set:
		clock_off = sample
		render_off = sample
		clock_set = true
	elif sample > clock_off:
		clock_off = lerpf(clock_off, sample, 0.3)
	else:
		clock_off = lerpf(clock_off, sample, 0.02)
	if slot < 0 or not ps.has(slot):
		return
	var srv: Dictionary = ps[slot]
	if me.is_empty():
		me = srv.duplicate()
		me["fat"] = _base_mode() == "cheese"
		prev_pos = me["pos"]
		last_t = W.now()
		acc = 0.0
		if m_start == 0.0:
			m_start = W.now()
		return
	# ---- 对账：服务器说的自己 + 还没被确认的操作重放一遍 ----
	if pred_hist.has(ack) and float(srv["down"]) <= 0.0:
		var e: float = (pred_hist[ack] as Vector3).distance_to(srv["pos"])
		if e > 3.0:
			pass   # 复活、进球后回到出生点这类整体搬位，不算预测偏差
		elif bool(srv.get("carried", false)):
			pass   # 把对手下锅：被扛着时位置跟着扛人的人走（服务器定），手机端不预测，不算偏差
		elif knock_seqs.has(ack) or (srv["kv"] as Vector3).length() > 0.01:
			m_knock_err.append(e)
		else:
			m_pred_err.append(e)
	var old_pos: Vector3 = me["pos"]
	me = srv.duplicate()
	me["fat"] = _base_mode() == "cheese"   # 越吃越胖：预测和服务器同样按奶酪变慢
	var still: Array = []
	if swap_mate >= 0:
		# 换身汤：我的操作在开对面的身体，自己的身体由对面的灵魂开——都按服务器显示，不预测
		for inp in pending:
			if int(inp["seq"]) > ack:
				still.append(inp)
		pending = still
		pred_hist.clear()
		knock_seqs.clear()
		prev_pos = me["pos"]
		vis_off = Vector3.ZERO
		return
	if not lay.is_empty():
		for inp in pending:
			if int(inp["seq"]) > ack:
				still.append(inp)
				me["hold"] = int(world.get("ball_holder", -1)) == slot
				_brew_pred()
				R.step_player(lay, me, inp)
				pred_hist[int(inp["seq"])] = me["pos"]
	pending = still
	for k in pred_hist.keys():
		if int(k) <= ack:
			pred_hist.erase(k)
			knock_seqs.erase(k)
	var shift: Vector3 = (me["pos"] as Vector3) - old_pos
	if shift.length() > 3.0:
		vis_off = Vector3.ZERO
	else:
		vis_off -= shift
	prev_pos += shift
	m_vis_max = maxf(m_vis_max, vis_off.length())


func _on_event(b: StreamPeerBuffer) -> void:
	var _tick: int = b.get_u32()
	var kind: int = b.get_u8()
	var d: Dictionary = {}
	match kind:
		W.EV_HIT:
			d = {"by": b.get_u8(), "rat": b.get_u8() == 1, "id": b.get_u16(), "dmg": b.get_float(), "hp": b.get_float(), "pos": W.get_pos(b)}
		W.EV_KO:
			d = {"slot": b.get_u8(), "by": b.get_u8()}
		W.EV_ATK:
			var sq: int = b.get_u32()
			var comp: Array = []
			for i in b.get_u8():
				comp.append(b.get_u8())
			var now_l: Array = []
			for i in b.get_u8():
				now_l.append(b.get_u8())
			if m_seen.has(sq):
				m_atk_results += 1
				if _same(m_seen[sq], comp):
					m_agree_comp += 1
				if _same(m_seen[sq], now_l):
					m_agree_now += 1
				m_seen.erase(sq)
			return
		W.EV_END:
			var win: int = b.get_8()
			var a: int = b.get_16()
			var c: int = b.get_16()
			var arr: Array = []
			for i in b.get_u8():
				var p: Dictionary = W.get_player(b)
				arr.append({"slot": p["slot"], "kos": p["kos"], "deaths": p["deaths"], "carry": p["carry"]})
			d = {"winner": win, "a": a, "b": c, "players": arr}
			end_data = d
			ended = true
			state = "ended"
			token = 0
			_save_token()
		W.EV_START:
			d = {}
		W.EV_SWING:
			d = {"slot": b.get_u8(), "ult": b.get_u8() == 1, "pos": W.get_pos(b), "yaw": b.get_float()}
		W.EV_CRATE:
			var c2 := Vector2i(b.get_u8(), b.get_u8())
			if not lay.is_empty():
				(lay["solid"] as Dictionary).erase(c2)
			d = {"cell": c2}
		W.EV_KICK:
			d = {"slot": b.get_u8(), "ult": b.get_u8() == 1}
		W.EV_PICK:
			d = {"slot": b.get_u8(), "id": b.get_u16()}
		W.EV_RATDIE:
			d = {"id": b.get_u16(), "pos": W.get_pos(b)}
		W.EV_GOAL:
			d = {"team": b.get_u8(), "a": b.get_u8(), "b": b.get_u8()}
		W.EV_OVERTIME:
			d = {}
		W.EV_TURRET:
			d = {"pad": b.get_u8(), "slot": b.get_u8(), "kind": b.get_u8()}
		W.EV_TURRETUP:
			d = {"pad": b.get_u8(), "lv": b.get_u8()}
		W.EV_BOLT:
			d = {"id": b.get_u16(), "pos": W.get_pos(b), "yaw": b.get_float(), "team": b.get_u8(), "slot": b.get_u8()}
		W.EV_BOLTEND:
			d = {"id": b.get_u16(), "pos": W.get_pos(b)}
		W.EV_LEVEL:
			d = {"slot": b.get_u8(), "lv": b.get_u8()}
		W.EV_SHOT:
			d = {"pad": b.get_u8(), "id": b.get_u16()}
		W.EV_RATBITE:
			d = {"id": b.get_u16(), "chew": b.get_u8() == 1, "lives": b.get_u16()}
		W.EV_LOB:
			d = {"pad": b.get_u8(), "kind": b.get_u8(), "to": W.get_pos(b), "dur": b.get_float()}
		W.EV_WAVE:
			d = {"wave": b.get_u8()}
		W.EV_LEAK:
			d = {"id": b.get_u16(), "lives": b.get_u16()}
		W.EV_RATGONE:
			d = {"id": b.get_u16()}
		W.EV_RATGRAB:
			d = {"id": b.get_u16(), "cheese": b.get_u16()}
		W.EV_AWAY:
			d = {"slot": b.get_u8(), "away": b.get_u8() == 1}
		W.EV_STEW:
			d = {"k": b.get_u8(), "a": b.get_u8(), "b": b.get_u8(), "pos": W.get_pos(b)}
		W.EV_BREW:
			d = BREW_K.read_ev(b)
			if int(d["k"]) == 0:
				brew_st = d
				brew_eff = String(d["eff"])
				brew_owner = int(d["owner"])
		W.EV_KING:
			d = {"k": b.get_u8(), "a": b.get_u8(), "b": b.get_u8()}
		W.EV_SWAP:
			d = {"k": b.get_u8(), "a": b.get_u8(), "b": b.get_u8()}
		W.EV_HLOB:
			d = {"slot": b.get_u8(), "from": W.get_pos(b), "to": W.get_pos(b), "dur": b.get_float()}
	m_events[kind] = int(m_events.get(kind, 0)) + 1
	_trace_ev(["ev", kind, var_to_str(d)])
	net_event.emit(kind, d)
	if kind == W.EV_END:
		_report()
		_out("PVP_CLIENT match end: sent %d inputs this match" % seq)
		if requeue_n > 0:
			requeue_n -= 1
			get_tree().create_timer(2.0).timeout.connect(func(): queue(want_mode, want_diff))
		elif quit_after_end:
			get_tree().create_timer(1.0).timeout.connect(func(): get_tree().quit(0))


func _trace_ev(e: Array) -> void:
	if trace != null:
		trace.store_line(JSON.stringify({"t": snappedf(W.now() - m_start, 0.0001), "ev": e}))


func _same(a: Array, b: Array) -> bool:
	if a.size() != b.size():
		return false
	for x in a:
		if not b.has(x):
			return false
	return true


# ---------------- 显示状态（插值） ----------------

func _snap_pair(rt: float) -> Array:
	for i in range(snaps.size() - 1, 0, -1):
		if float(snaps[i - 1]["tick"]) <= rt:
			return [snaps[i - 1], snaps[i]]
	return []


func _render(dt: float, alpha: float) -> void:
	vis_off = vis_off * exp(-dt * 14.0)
	var my_pos: Vector3 = prev_pos.lerp(me["pos"], alpha) + vis_off
	if swap_mate < 0:
		render[slot] = {"slot": slot, "team": me["team"], "pos": my_pos, "yaw": me["yaw"], "hp": me["hp"], "down": float(me["down"]) > 0.0,
		"moving": me["moving"], "atk_n": me["atk_n"], "ammo": me["ammo"], "ult": me["ult"], "ult_n": me["ult_n"], "carry": me["carry"], "ai": false,
		"dump_on": bool(me.get("dump_on", false)), "carried": bool(me.get("carried", false)), "carrying": bool(me.get("carrying", false)),
		"esc": int(me.get("esc", 0))}
	if snaps.is_empty():
		return
	if absf(clock_off - render_off) > 3.0:
		render_off = clock_off
	else:
		render_off = move_toward(render_off, clock_off, dt * float(R.TICK_RATE) * 0.08)
	var rt: float = W.now() * float(R.TICK_RATE) + render_off - INTERP_TICKS
	last_rt = rt
	var pair: Array = _snap_pair(rt)
	var newest: Dictionary = snaps[snaps.size() - 1]
	if rt > float(newest["tick"]):
		m_extrap += 1
	var a: Dictionary = newest
	var b: Dictionary = newest
	var f: float = 0.0
	if not pair.is_empty():
		a = pair[0]
		b = pair[1]
		f = clampf((rt - float(a["tick"])) / maxf(1.0, float(b["tick"]) - float(a["tick"])), 0.0, 1.0)
	for s in (b["players"] as Dictionary):
		if int(s) == slot and swap_mate < 0:
			continue
		var pb: Dictionary = b["players"][s]
		var pa: Dictionary = (a["players"] as Dictionary).get(s, pb)
		var pos: Vector3 = (pa["pos"] as Vector3).lerp(pb["pos"], f)
		if (pa["pos"] as Vector3).distance_to(pb["pos"]) > 3.0:
			pos = pb["pos"]
		var old: Dictionary = render.get(s, {})
		var rs: Dictionary = pb.duplicate()
		rs["pos"] = pos
		rs["yaw"] = lerp_angle(float(pa["yaw"]), float(pb["yaw"]), f)
		rs["down"] = float(pb["down"]) > 0.0
		render[s] = rs
		# 平滑度实测：和“收到就直接摆过去”的做法同时算
		if not pair.is_empty() and not old.is_empty() and float(pa["down"]) <= 0.0 and float(pb["down"]) <= 0.0:
			var true_speed: float = (pa["pos"] as Vector3).distance_to(pb["pos"]) / (maxf(1.0, float(b["tick"]) - float(a["tick"])) * R.DT)
			if true_speed > 1.5 and true_speed < 20.0 and dt > 0.0:
				var step: float = (old["pos"] as Vector3).distance_to(pos)
				var nv: Vector3 = (newest["players"] as Dictionary).get(s, pb)["pos"]
				var nstep: float = (naive.get(s, nv) as Vector3).distance_to(nv)
				m_remote_frames += 1
				var expect: float = true_speed * dt
				if step < expect * 0.25:
					m_freeze += 1
				elif step > expect * 2.5 + 0.02:
					m_jump += 1
				if nstep < expect * 0.25:
					m_naive_freeze += 1
				elif nstep > expect * 2.5 + 0.02:
					m_naive_jump += 1
		naive[s] = (newest["players"] as Dictionary).get(s, pb)["pos"]
	var nr: Dictionary = {}
	for id in (b["rats"] as Dictionary):
		var rb: Dictionary = b["rats"][id]
		var ra: Dictionary = (a["rats"] as Dictionary).get(id, rb)
		var r2: Dictionary = rb.duplicate()
		r2["pos"] = (ra["pos"] as Vector3).lerp(rb["pos"], f)
		r2["yaw"] = lerp_angle(float(ra["yaw"]), float(rb["yaw"]), f)
		nr[id] = r2
	rats_r = nr
	ball_r = (a["ball"] as Vector3).lerp(b["ball"], f)
	if trace != null:
		var rows: Array = []
		for s2 in render:
			var r3: Dictionary = render[s2]
			rows.append([int(s2), snappedf(r3["pos"].x, 0.001), snappedf(r3["pos"].z, 0.001), snappedf(float(r3["yaw"]), 0.001), 1 if r3["down"] else 0, 1 if r3["moving"] else 0, int(r3["atk_n"]), snappedf(float(r3["hp"]), 0.1), int(r3["carry"])])
		var rr: Array = []
		for id2 in rats_r:
			rr.append([int(id2), snappedf(rats_r[id2]["pos"].x, 0.01), snappedf(rats_r[id2]["pos"].z, 0.01), snappedf(float(rats_r[id2]["yaw"]), 0.01), int(rats_r[id2]["carry"])])
		var cc: Array = []
		for ch in cheeses_r:
			cc.append([int(ch["id"]), snappedf(ch["pos"].x, 0.01), snappedf(ch["pos"].z, 0.01), snappedf(float(ch["fly"]), 0.01)])
		trace.store_line(JSON.stringify({"t": snappedf(W.now() - m_start, 0.0001), "f": rows, "r": rr, "c": cc, "b": [snappedf(ball_r.x, 0.01), snappedf(ball_r.z, 0.01)], "tu": turrets_r, "w": {"phase": world["phase"], "time": snappedf(float(world["time"]), 0.01), "score": world["score"], "hold": world["hold_team"], "hold_left": snappedf(float(world["hold_left"]), 0.01), "lives": world["lives"], "wave": world["wave"], "gold": world["gold"]}, "ping": snappedf(_ping(), 0.1)}))


func ping_ms() -> float:
	return _ping()


func _ping() -> float:
	if rtts.is_empty():
		return 0.0
	var s: float = 0.0
	var k: int = mini(8, rtts.size())
	for i in range(rtts.size() - k, rtts.size()):
		s += float(rtts[i])
	return s / float(k)


static func _pct(arr: Array, q: float) -> float:
	if arr.is_empty():
		return 0.0
	var c: Array = arr.duplicate()
	c.sort()
	return float(c[clampi(int(float(c.size() - 1) * q), 0, c.size() - 1)])


func _report() -> void:
	var secs: float = maxf(0.001, W.now() - m_start)
	var ev: Dictionary = {}
	for k in m_events:
		ev[str(k)] = m_events[k]
	var rep: Dictionary = {
		"slot": slot, "mode": info.get("mode", ""), "match": info.get("id", 0), "secs": snappedf(secs, 0.1), "fps": snappedf(float(m_frames) / secs, 0.1),
		"rtt_ms_avg": snappedf(_avg(rtts), 0.1), "snaps": m_snaps, "snaps_late_dropped": m_snaps_late, "packets_dropped_by_sim": wire.dropped,
		"pred_err_n": m_pred_err.size(), "pred_err_over_10cm": m_pred_err.filter(func(x): return x > 0.1).size(), "pred_err_max": snappedf(_pct(m_pred_err, 1.0), 0.0001),
		"knock_err_n": m_knock_err.size(), "vis_offset_max": snappedf(m_vis_max, 0.001),
		"remote_frames": m_remote_frames, "freeze": m_freeze, "jump": m_jump, "naive_freeze": m_naive_freeze, "naive_jump": m_naive_jump, "extrap_frames": m_extrap,
		"swings": m_swings, "atk_results": m_atk_results, "agree_lagcomp": m_agree_comp, "agree_nocomp": m_agree_now,
		"events": ev, "end": end_data, "reconnects": m_reconnects, "lobby_msgs": m_lobby_msgs,
		"sent_kb": snappedf(float(wire.sent_bytes) / 1024.0, 0.1), "recv_kb": snappedf(float(wire.recv_bytes) / 1024.0, 0.1)}
	_out("PVP_CLIENT_FINAL " + JSON.stringify(rep))


static func _avg(arr: Array) -> float:
	if arr.is_empty():
		return 0.0
	var s: float = 0.0
	for x in arr:
		s += float(x)
	return s / float(arr.size())


# 新玩法里地图和规则底子是哪个老模式（收买鼠王 = 奶酪争霸 + 鼠王，越吃越胖、捡奶酪的预测都照奶酪争霸）
func _base_mode() -> String:
	var md: String = String(info.get("mode", ""))
	return "cheese" if md == "ratking" else ("soccer" if md == "swap" else md)
