extends Control
const JellySkin = preload("res://scripts/zt_jelly_skin.gd")
# 大厅里的联机部分（挂在 zt_menu 下面）。zt_menu.gd 里只有几处挂钩：
#   _ready 末尾挂上本节点；_matchmaking 开头问这里要不要走真匹配；_match_cancel 通知这里；
#   _open("team") 联机时改开这里的组队面板；VS 卡片的 AI 标记问这里哪个座位是 AI。
# 做的事（照组队乱斗手游的做法，美术用我们自己的）：
#   · 右上角连接状态牌：在线（服务器地区 + 延迟）/ 连接中 / 离线（人机）。点开选服务器地区，每个地区实测延迟。
#   · 组队面板：开队拿 6 位队伍码、复制发给好友；输入好友的码进队；队员名单、队长皇冠；离开队伍。
#   · 开始对战：在线就真匹配（找到几个人是服务器给的真人数，人不够由服务器 AI 补齐，VS 卡上只有 AI 座位标 AI）；
#     连不上服务器就自动退回人机匹配（和原来一样），并提示一句。
#   · 队长点开始，队员的手机也自动进入匹配画面。
# 所有图都先找 assets/zt/ui/online/<名>.png，有就用美术图；没有就用大厅现有的面板样式顶着（缺图清单见 tools/pvp_art/缺图清单.md）。

const ART_DIR: String = "res://assets/zt/ui/online/"
const SERVERS_FILE: String = "res://pvp_servers.json"
const CLIENT = preload("res://scripts/pvp/pvp_client.gd")
const ZT_LEAVE = preload("res://scripts/pvp/zt_leave.gd")
const WIRE = preload("res://scripts/pvp/pvp_wire.gd")
const REJOIN_MAX: float = 600.0     # 上一局开始后 10 分钟内重开游戏才尝试连回去（再久那局肯定打完了，直接按逃跑算）
const REJOIN_WAIT: float = 8.0      # 连回上一局最多等几秒，连不上就算了（服务器挂了不算玩家逃跑）
const MODE_NAMES: Dictionary = {"cheese": "奶酪争霸", "soccer": "奶酪足球", "guard": "灶台守卫战"}

var menu: Node = null
var client: Node = null
var servers: Array = []            # [{id, name, host, port}]
var pings: Dictionary = {}         # id -> 毫秒（-1 = 连不上）
var region: String = ""
var online_ok: bool = false        # 选中的服务器能连上
var chip: Control = null
var chip_dot: Control = null
var chip_flag: TextureRect = null
var chip_lab: Label = null
var team_card: Control = null
var team_body: Control = null
var region_card: Control = null
var region_body: Control = null
var region_catch: Control = null
var region_open_ms: int = 0
var code_input: LineEdit = null
var matching: bool = false
var fallback: bool = false
var lobby_wait0: float = 0.0   # 这次排队服务器给的最长等待（秒），用来让人数慢慢涨
var lobby_t0: float = 0.0
var chip_on: bool = true


# 用户 2026-12-10：服务器/延迟牌只在大厅主页（选模式、开始对战那页）出现；通行证、宝物、英雄、商店等其它页面和弹窗都不显示
func _chip_vis(dt: float) -> void:
	if chip == null:
		return
	var want: bool = String(menu.get("page")) == "home" and String(menu.get("popup")) == "" and menu.get("vs_box") == null and menu.get("loading") == null
	if want != chip_on:
		chip_on = want
		chip.mouse_filter = Control.MOUSE_FILTER_STOP if want else Control.MOUSE_FILTER_IGNORE
		if not want:
			_close_region()
	chip.modulate.a = move_toward(chip.modulate.a, 1.0 if want else 0.0, dt / 0.16)
	chip.visible = chip.modulate.a > 0.01
var lobby_real: int = 1


func _process(dt: float) -> void:
	_chip_vis(dt)
	_rejoin_tick(dt)
	_hero_watch(dt)
	if not matching or fallback or lobby_wait0 <= 0.0 or menu.get("match_box") == null:
		return
	var cap: int = int(menu.get("match_total"))
	var prog: float = clampf((Time.get_ticks_msec() / 1000.0 - lobby_t0) / lobby_wait0, 0.0, 1.0)
	var show: int = maxi(lobby_real, mini(cap - 1, 1 + int(floor(prog * float(cap - 1) * 1.1))))
	if show > int(menu.get("match_found")):
		menu.set("match_found", show)
		menu.call("_match_count")
		menu.call("_sfx", "join")
var match_ai: Array = []
var match_ranks: Array = []
var cfg := ConfigFile.new()
var player_name: String = ""
var ping_busy: bool = false
var rejoining: bool = false        # 重开游戏后正在连回上一局
var rejoin_t: float = 0.0
var rejoin_info: Dictionary = {}   # 上一局的模式、英雄、是否排位（判逃跑用）


func attach(m: Node) -> void:
	menu = m
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 60
	cfg.load(CLIENT.CFG)
	player_name = String(cfg.get_value("net", "name", ""))
	if player_name == "":
		player_name = "厨神%04d" % (randi() % 10000)
		_cfg_put({"name": player_name})
	region = String(cfg.get_value("net", "region", ""))
	_load_servers()
	_ensure_client()
	_build_chip()
	_build_team_popup()
	_build_region_popup()
	_refresh_chip()
	_ping_all()
	_try_rejoin.call_deferred()


# 用户 2026-12-11：对局中把游戏杀掉再打开，要自动回到还在进行的那一局；走了不回来要罚（规则见 zt_leave.gd）
func _try_rejoin() -> void:
	if client == null or not is_instance_valid(client) or String(client.state) != "idle":
		return
	var c := ConfigFile.new()
	c.load(CLIENT.CFG)
	var tok: int = int(c.get_value("net", "token", 0))
	if tok == 0:
		return
	rejoin_info = {"tok": tok, "mode": String(c.get_value("net", "token_mode", "")), "hero": String(c.get_value("net", "token_hero", "")), "ranked": bool(c.get_value("net", "token_ranked", false))}
	if int(c.get_value("net", "token_at", 0)) <= 0:
		# 旧版本留下的令牌（没有记时间）：不知道是哪一局，直接丢掉，不罚
		_forget_token()
		return
	var age: float = Time.get_unix_time_from_system() - float(c.get_value("net", "token_at", 0.0))
	if age > REJOIN_MAX or age < 0.0:
		_forget_token()
		_punish_leave(tok)
		return
	print("PVP_MENU rejoin last match token age=%.0fs host=%s" % [age, String(c.get_value("net", "host", ""))])
	rejoining = true
	rejoin_t = REJOIN_WAIT
	client.host = String(c.get_value("net", "host", client.host))
	client.port = int(c.get_value("net", "port", client.port))
	client.token = tok
	client.state = "reconnecting"
	client.set("reconnect_t", 2.0)
	_say_later("正在回到上一局对战…")
	if not client._connect():
		client.set("reconnect_t", 0.5)


func _rejoin_tick(dt: float) -> void:
	if not rejoining:
		return
	var st: String = String(client.state)
	if st == "matched" or st == "playing":
		rejoining = false
		return
	rejoin_t -= dt
	if rejoin_t <= 0.0:
		# 连不上那台服务器（多半是服务器重启了）：这局作废，不算玩家逃跑
		print("PVP_MENU rejoin timed out")
		rejoining = false
		client.state = "idle"
		_forget_token()
		_restore_host()
		_say_later("上一局已无法连接")


func _on_gone() -> void:
	# 服务器说这局已经不在了（打完了）。只有“重开游戏连回去”时才算逃跑；战斗里切后台回来晚了由战斗那边按输算
	if not rejoining:
		return
	rejoining = false
	_restore_host()
	_punish_leave(int(rejoin_info.get("tok", 0)))


func _forget_token() -> void:
	client.token = 0
	client.call("_save_token")


func _punish_leave(tok: int) -> void:
	# 每一局最多罚一次：记下罚过的那局令牌，同一个令牌再出现（文件被别处写回旧内容等）不再罚
	if not ZT_LEAVE.mark_punished(tok):
		print("PVP_MENU leave already punished for this match, skip")
		return
	var lost: int = ZT_LEAVE.count_loss(String(rejoin_info.get("hero", "")), String(rejoin_info.get("mode", "")), ZT_LEAVE.LEAVE_TROPHY, bool(rejoin_info.get("ranked", false)))
	var rec: Dictionary = ZT_LEAVE.record_leave()
	if menu != null and is_instance_valid(menu):
		(menu.get("cfg") as ConfigFile).load(ZT_LEAVE.SAVE)   # 菜单手里的存档是旧的，重读后刷新奖杯数
		menu.call("_refresh_home")
	_say_later(ZT_LEAVE.notice(lost, rec), 4.0)


# 换回大厅选的那台服务器（连回上一局时临时连的是那局所在的服务器）
func _restore_host() -> void:
	var sv: Dictionary = _server()
	if sv.is_empty():
		return
	if String(sv["host"]) != String(client.host) or int(sv.get("port", 24680)) != int(client.port):
		client.host = String(sv["host"])
		client.port = int(sv.get("port", 24680))
		var mp: MultiplayerPeer = client.multiplayer.multiplayer_peer
		if mp != null and not (mp is OfflineMultiplayerPeer):
			own_close_until = Time.get_ticks_msec() + 3000
			mp.close()
		# 关掉旧连接会让连接牌以为断网：按测速结果改回来
		(func() -> void:
			online_ok = float(pings.get(region, -1.0)) >= 0.0
			_refresh_chip()).call_deferred()


# 开场动画还在放时先等它放完再弹提示 / 进战斗
func _wait_splash() -> void:
	var fade: Node = get_node_or_null("/root/ZtFade")
	if fade != null and bool(fade.get("splash_on")) and fade.has_signal("splash_done"):
		await fade.splash_done


func _say_later(msg: String, hold: float = 1.8) -> void:
	await _wait_splash()
	if menu == null or not is_instance_valid(menu):
		return
	menu.call("_say", msg)
	if hold > 1.8:
		menu.set("toast_t", hold)


# 写 zt_net.cfg 的 [net] 段：先重读整份文件再改再存。这个文件对战端（重连令牌）和排位端也在写，
# 拿进大厅时读的旧副本整份存回去，会把已经清掉的上一局令牌写回来（用户真机：退出游戏重开又被罚一次）
func _cfg_put(kv: Dictionary) -> void:
	cfg.load(CLIENT.CFG)
	for k in kv:
		cfg.set_value("net", k, kv[k])
	cfg.save(CLIENT.CFG)


static func art(name_: String) -> Texture2D:
	var p: String = ART_DIR + name_ + ".png"
	return load(p) if ResourceLoader.exists(p) else null


func _load_servers() -> void:
	servers.clear()
	if FileAccess.file_exists(SERVERS_FILE):
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(SERVERS_FILE))
		if d is Dictionary:
			for s in (d as Dictionary).get("servers", []):
				if s is Dictionary and String(s.get("host", "")) != "":
					servers.append(s)
	# 测试：--net-server=地址:端口 临时换成“本机测试”服务器（可写多个，测跨地区队伍码；第一个是自己的地区）
	var tests: Array = []
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--net-server="):
			var hp: PackedStringArray = arg.substr(13).split(":")
			var n: int = tests.size()
			tests.append({"id": "test%d" % n, "code": "TWXY"[mini(n, 3)], "name": "测试服%d" % (n + 1), "host": hp[0], "port": int(hp[1]) if hp.size() > 1 else 24680})
	if not tests.is_empty():
		servers = tests
		region = "test0"
	if region == "" and not servers.is_empty():
		region = String(servers[0]["id"])


func _server() -> Dictionary:
	for s in servers:
		if String(s["id"]) == region:
			return s
	return servers[0] if not servers.is_empty() else {}


func _ensure_client() -> void:
	client = get_node_or_null("/root/ZtNet")
	if client == null:
		client = CLIENT.new()
		client.name = "ZtNet"
		client.process_mode = Node.PROCESS_MODE_ALWAYS   # 菜单暂停播倒数时网络也不停
		client.use_arena = true
		client.auto_arena = false
		get_tree().root.add_child.call_deferred(client)
	client.my_name = player_name
	var sv: Dictionary = _server()
	if not sv.is_empty():
		client.host = String(sv["host"])
		client.port = int(sv.get("port", 24680))
		client.host_locked = true
	for sig in [["lobby", _on_lobby], ["matched", _on_matched], ["connection", _on_connection], ["party", _on_party], ["party_error", _on_party_error], ["lobby_cancelled", _on_lobby_cancelled], ["gone", _on_gone]]:
		if not client.is_connected(sig[0], sig[1]):
			client.connect(sig[0], sig[1])


func use_online() -> bool:
	return not servers.is_empty() and online_ok


# ---------------- 连接状态牌（右上角，金币一排下面） ----------------

func _build_chip() -> void:
	chip = Control.new()
	chip.position = Vector2(984, 62)
	chip.size = Vector2(214, 34)
	chip.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(chip)
	var bg_t: Texture2D = art("chip_bg")
	if bg_t != null:
		var bg := TextureRect.new()
		bg.texture = bg_t
		bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg.size = chip.size
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.add_child(bg)
	else:
		var p := Panel.new()
		p.add_theme_stylebox_override("panel", menu.call("_box", Color(0.08, 0.12, 0.26, 0.86), 17, Color(0.03, 0.04, 0.1), 3))
		p.size = chip.size
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.add_child(p)
	chip_dot = Control.new()
	chip_dot.position = Vector2(8, 5)
	chip_dot.size = Vector2(24, 24)
	chip_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_child(chip_dot)
	chip_flag = TextureRect.new()
	chip_flag.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	chip_flag.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	chip_flag.position = Vector2(34, 2)
	chip_flag.size = Vector2(38, 30)
	chip_flag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_child(chip_flag)
	chip_lab = menu.call("_label", "", 17, Color(1, 1, 1), 5)
	chip_lab.position = Vector2(38, 3)
	chip_lab.size = Vector2(172, 28)
	chip_lab.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	chip.add_child(chip_lab)
	# 真机修正（用户 2026-12-11 录屏：点了列表一闪就没）：iPhone 上一次点击会同时送来触摸事件和系统模拟的鼠标事件，
	# 第一个事件打开了下拉框，第二个落在刚盖上来的「点外面收起」层上又把它关了。现在只认鼠标左键（触摸会被模拟成它），
	# 而且打开后 0.3 秒内不许收起
	chip.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and ev.pressed and not _region_open():
			_open_region())


func _signal_icon(ms: float) -> String:
	if ms < 0.0:
		return "signal_0"
	return "signal_3" if ms < 90.0 else ("signal_2" if ms < 160.0 else "signal_1")


func _set_dot(name_: String, col: Color) -> void:
	for c in chip_dot.get_children():
		c.queue_free()
	var t: Texture2D = art(name_)
	if t != null:
		var tr := TextureRect.new()
		tr.texture = t
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.size = chip_dot.size
		chip_dot.add_child(tr)
	else:
		var d := Panel.new()
		d.add_theme_stylebox_override("panel", menu.call("_box", col, 12, Color(0.03, 0.04, 0.1), 3))
		d.position = Vector2(3, 3)
		d.size = Vector2(18, 18)
		chip_dot.add_child(d)


func _refresh_chip() -> void:
	if chip_lab == null:
		return
	var sv: Dictionary = _play_server()
	var sid: String = String(sv.get("id", region))
	chip_flag.texture = art("flag_" + String(sv.get("flag", ""))) if not sv.is_empty() else null
	chip_lab.position.x = 76.0 if chip_flag.texture != null else 38.0
	chip_lab.size.x = 210.0 - chip_lab.position.x
	if servers.is_empty():
		chip_lab.text = "离线 · 人机对战"
		_set_dot("signal_0", Color(0.62, 0.66, 0.74))
	elif ping_busy and not pings.has(sid):
		chip_lab.text = "连接中…"
		_set_dot("signal_wait", Color(1.0, 0.8, 0.2))
	elif online_ok:
		var ms: float = float(pings.get(sid, -1.0))
		chip_lab.text = "%s %dms" % [String(sv.get("name", "")), int(ms)]
		_set_dot(_signal_icon(ms), Color(0.35, 0.9, 0.35) if ms < 90.0 else (Color(1.0, 0.8, 0.2) if ms < 160.0 else Color(1.0, 0.4, 0.3)))
	else:
		chip_lab.text = "连不上 · 人机" if chip_flag.texture != null else "%s 连不上 · 人机" % String(sv.get("name", "服务器"))
		_set_dot("signal_0", Color(1.0, 0.4, 0.3))


# 每个地区测一次延迟：用 ENet 直接握手（不占用正式连接），握手往返时间就是延迟
func _ping_all() -> void:
	if servers.is_empty() or ping_busy:
		return
	ping_busy = true
	_refresh_chip()
	for s in servers:
		pings[String(s["id"])] = await _ping_one(String(s["host"]), int(s.get("port", 24680)))
		if _region_open():
			_fill_region()
	ping_busy = false
	# 玩家没手动选过地区：自动用延迟最低的那台（连不上的不算）
	if not bool(cfg.get_value("net", "region_manual", false)):
		var best_id: String = region
		var best_ms: float = INF
		for s2 in servers:
			var ms2: float = float(pings.get(String(s2["id"]), -1.0))
			if ms2 >= 0.0 and ms2 < best_ms:
				best_ms = ms2
				best_id = String(s2["id"])
		if best_id != region and not rejoining and not client.in_party():
			region = best_id
			var sv2: Dictionary = _server()
			client.host = String(sv2["host"])
			client.port = int(sv2.get("port", 24680))
			if _region_open():
				_fill_region()
	online_ok = float(pings.get(region, -1.0)) >= 0.0
	_refresh_chip()


func _ping_one(host: String, port: int) -> float:
	var c := ENetConnection.new()
	if c.create_host(1, 1) != OK:
		return -1.0
	var p: ENetPacketPeer = c.connect_to_host(host, port, 1)
	if p == null:
		c.destroy()
		return -1.0
	var t0: int = Time.get_ticks_msec()
	var got: float = -1.0
	while Time.get_ticks_msec() - t0 < 2500:
		var ev: Array = c.service(0)
		if int(ev[0]) == ENetConnection.EVENT_CONNECT:
			got = float(Time.get_ticks_msec() - t0)
			break
		if int(ev[0]) == ENetConnection.EVENT_ERROR or int(ev[0]) == ENetConnection.EVENT_DISCONNECT:
			break
		await get_tree().process_frame
	if got >= 0.0:
		p.peer_disconnect_now()
	c.flush()
	c.destroy()
	# 握手要来回一趟半，换算成一个往返
	return got / 1.5 if got >= 0.0 else -1.0


# ---------------- 选服务器地区 ----------------

func _build_region_popup() -> void:
	# 用户 2026-12-10：整屏弹窗太大不好看，照 Valorant 的做法改成连接牌下面的小下拉框：
	# 深色半透明窄面板，一行一个服务器（国旗 + 城市 + 右侧彩色延迟 + 已选勾），点一行就选，点外面收起
	region_catch = Control.new()
	region_catch.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	region_catch.mouse_filter = Control.MOUSE_FILTER_STOP
	region_catch.visible = false
	add_child(region_catch)
	region_catch.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and ev.pressed and Time.get_ticks_msec() - region_open_ms > 300:
			_close_region())
	region_card = Panel.new()
	region_card.add_theme_stylebox_override("panel", menu.call("_box", Color(0.06, 0.08, 0.17, 0.95), 12, Color(0.02, 0.03, 0.08), 3, 4))
	region_card.mouse_filter = Control.MOUSE_FILTER_STOP
	region_catch.add_child(region_card)
	region_body = Control.new()
	region_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	region_card.add_child(region_body)


func _card_art(card: Control, name_: String) -> void:
	var t: Texture2D = art(name_)
	if t == null:
		return
	var tr := TextureRect.new()
	tr.texture = t
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.size = card.size
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(tr)
	card.move_child(tr, 0)
	card.add_theme_stylebox_override("panel", StyleBoxEmpty.new())


func _open_region() -> void:
	region_open_ms = Time.get_ticks_msec()
	_fill_region()
	region_catch.visible = true
	region_catch.move_to_front()
	region_card.pivot_offset = Vector2(region_card.size.x - 40.0, 0.0)
	region_card.scale = Vector2(0.86, 0.86)
	region_card.modulate.a = 0.0
	var tw := region_card.create_tween().set_parallel(true)
	tw.tween_property(region_card, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(region_card, "modulate:a", 1.0, 0.16)
	menu.call("_sfx", "open")
	if not ping_busy:
		_ping_all()


func _close_region() -> void:
	if not region_catch.visible:
		return
	var tw := region_card.create_tween().set_parallel(true)
	tw.tween_property(region_card, "scale", Vector2(0.9, 0.9), 0.12)
	tw.tween_property(region_card, "modulate:a", 0.0, 0.12)
	tw.chain().tween_callback(func(): region_catch.visible = false)


func _region_open() -> bool:
	return region_catch != null and region_catch.visible


func _fill_region() -> void:
	# 照用户给的 Valorant 服务器列表截图（/mnt/project-files/zt_pvp_p3/参考/valorant_服务器列表.jpg）：
	# 深灰表头「服务器 | 自动最快 | 延迟」→ 浅色列表，每行 勾选框 + 国旗 + 城市 + 右侧彩色延迟 + 信号格 → 深灰说明框
	for c in region_body.get_children():
		c.queue_free()
	const W: float = 268.0
	const HEAD: float = 26.0
	const ROW: float = 28.0
	const NOTE: float = 48.0
	var shown: int = maxi(1, mini(servers.size(), 8))
	var h: float = HEAD + shown * ROW + NOTE
	region_card.size = Vector2(W, h)
	region_card.position = Vector2(chip.position.x + chip.size.x - W, chip.position.y + chip.size.y + 6.0)
	region_card.add_theme_stylebox_override("panel", menu.call("_box", Color(0.27, 0.28, 0.3, 0.97), 1, Color(0.17, 0.18, 0.2), 1))
	var auto: bool = not bool(cfg.get_value("net", "region_manual", false))
	var h1: Label = menu.call("_label", "服务器", 12, Color(0.62, 0.65, 0.7), 0)
	h1.position = Vector2(10, 6)
	region_body.add_child(h1)
	var tab: Button = Button.new()   # 「自动最快」= Valorant 的 OPTIMAL：选中时白字
	tab.flat = true
	tab.text = "自动最快"
	tab.add_theme_font_override("font", menu.get("font"))
	tab.add_theme_font_size_override("font_size", 12)
	tab.add_theme_color_override("font_color", Color(1, 1, 1) if auto else Color(0.66, 0.68, 0.72))
	tab.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	tab.position = Vector2(62, 0)
	tab.size = Vector2(72, HEAD)
	tab.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS   # 同上：按下就生效，不怕松手前列表重建
	tab.pressed.connect(_pick_auto)
	region_body.add_child(tab)
	if auto:
		var ul := ColorRect.new()
		ul.color = Color(1, 1, 1, 0.85)
		ul.position = Vector2(70, HEAD - 4)
		ul.size = Vector2(56, 2)
		ul.mouse_filter = Control.MOUSE_FILTER_IGNORE
		region_body.add_child(ul)
	var h3: Label = menu.call("_label", "延迟", 12, Color(0.62, 0.65, 0.7), 0)
	h3.position = Vector2(W - 36, 6)
	region_body.add_child(h3)
	var listbg := ColorRect.new()
	listbg.color = Color(0.84, 0.85, 0.86, 0.98)
	listbg.position = Vector2(2, HEAD)
	listbg.size = Vector2(W - 4, shown * ROW)
	listbg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	region_body.add_child(listbg)
	if servers.is_empty():
		var l: Label = menu.call("_label", "还没有联机服务器，现在都是人机", 13, Color(0.25, 0.27, 0.32), 0)
		l.position = Vector2(12, HEAD + 5)
		region_body.add_child(l)
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(2, HEAD)
	scroll.size = Vector2(W - 4, shown * ROW)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	region_body.add_child(scroll)
	var list := Control.new()
	list.custom_minimum_size = Vector2(W - 4, servers.size() * ROW)
	scroll.add_child(list)
	var ck: Texture2D = load("res://assets/zt/ui/lobby_c/check.png") if ResourceLoader.exists("res://assets/zt/ui/lobby_c/check.png") else null
	var y: float = 0.0
	for s in servers:
		var id: String = String(s["id"])
		var ms: float = float(pings.get(id, -2.0))
		var sel: bool = id == region
		var row := Control.new()
		row.position = Vector2(0, y)
		row.size = Vector2(W - 4, ROW)
		row.mouse_filter = Control.MOUSE_FILTER_STOP
		list.add_child(row)
		if sel:
			var hl := ColorRect.new()
			hl.color = Color(0.66, 0.73, 0.7)
			hl.size = row.size
			hl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(hl)
		if y > 0.0:
			var sep := ColorRect.new()
			sep.color = Color(0, 0, 0, 0.07)
			sep.position = Vector2(6, 0)
			sep.size = Vector2(row.size.x - 12, 1)
			sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(sep)
		# 勾选框
		var box := Panel.new()
		box.add_theme_stylebox_override("panel", menu.call("_box", Color(0.2, 0.21, 0.24), 2, Color(0.2, 0.21, 0.24), 0))
		box.position = Vector2(8, 7)
		box.size = Vector2(14, 14)
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(box)
		if sel and ck != null:
			var ct := TextureRect.new()
			ct.texture = ck
			ct.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ct.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ct.position = Vector2(7, 5)
			ct.size = Vector2(16, 16)
			ct.modulate = Color(3, 3, 3)
			ct.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(ct)
		var fl: Texture2D = art("flag_s_" + String(s.get("flag", "")))   # 小尺寸用细边国旗，粗描边徽章只在大图用
		var tx: float = 30.0
		if fl != null:
			var ft := TextureRect.new()
			ft.texture = fl
			ft.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ft.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ft.position = Vector2(30, 6)
			ft.size = Vector2(22, 16)
			ft.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(ft)
			tx = 60.0
		var nm: Label = menu.call("_label", String(s.get("name", id)), 14, Color(0.2, 0.21, 0.24), 0)
		nm.position = Vector2(tx, 3)
		nm.size = Vector2(130, 22)
		nm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(nm)
		# 延迟数字 + 信号格（绿 <90、黄 <160、红 更慢/连不上）
		var lvl: int = 0 if ms < 0.0 else (4 if ms < 60.0 else (3 if ms < 90.0 else (2 if ms < 160.0 else 1)))
		var pc: Color = Color(0.5, 0.52, 0.58) if ms == -2.0 else (Color(0.12, 0.62, 0.26) if lvl >= 3 else (Color(0.86, 0.62, 0.04) if lvl == 2 else Color(0.86, 0.2, 0.2)))
		var st: String = "…" if ms == -2.0 else ("连不上" if ms < 0.0 else "%dms" % int(ms))
		var pl: Label = menu.call("_label", st, 13, Color(0.86, 0.2, 0.2) if ms < 0.0 and ms != -2.0 else Color(0.2, 0.21, 0.24), 0)   # 照 Valorant：数字深灰，颜色只在信号格上
		pl.position = Vector2(150, 3)
		pl.size = Vector2(70, 22)
		pl.set_meta("zl_w0", 70.0)   # 外语「连不上」较长：在这 70 宽里缩字，别压到右边的信号格
		pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		pl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(pl)
		var sig: Texture2D = art(_signal_icon(ms))
		if sig != null:
			var si := TextureRect.new()
			si.texture = sig
			si.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			si.position = Vector2(226, 5)
			si.size = Vector2(18, 18)
			si.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(si)
		else:   # 信号格图还没出：先用 4 根小竖条
			for k in 4:
				var bar := ColorRect.new()
				bar.color = pc if k < lvl else Color(0.62, 0.63, 0.66)
				bar.size = Vector2(3, 4 + k * 3)
				bar.position = Vector2(229 + k * 5, 21 - bar.size.y)
				bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
				row.add_child(bar)
		if not sel:
			row.gui_input.connect(func(ev):
				# 按下就选：列表打开后每测完一台延迟就整张重建，等松手时原来那一行已经被换掉，点击会丢
				if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
					_pick_region(id)
					menu.call("_sfx", "click")
					_close_after_pick())
		y += ROW
	var note: Label = menu.call("_label", "自动最快：帮你连延迟最低的服务器。\n手动勾选：只连你选的那台，可能更难匹配到人。", 11, Color(0.82, 0.84, 0.88), 0)
	note.position = Vector2(10, HEAD + shown * ROW + 6)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.size = Vector2(W - 20, NOTE - 10)
	note.set_meta("zl_h0", NOTE - 10.0)   # 外语说明折行后超过这个高度就缩字
	region_body.add_child(note)
	note.set_deferred("size", Vector2(W - 20, NOTE - 10))   # 刚设换行的这一帧最小宽度还是整行长度，外语长句会把框撑宽；下一帧再收回


func _pick_auto() -> void:
	_cfg_put({"region_manual": false})
	var best_id: String = region
	var best_ms: float = INF
	for s in servers:
		var m: float = float(pings.get(String(s["id"]), -1.0))
		if m >= 0.0 and m < best_ms:
			best_ms = m
			best_id = String(s["id"])
	if best_id != region:
		_pick_region(best_id)
		_cfg_put({"region_manual": false})   # _pick_region 会记成手动，这里改回自动
	_fill_region()
	menu.call("_sfx", "click")
	if not ping_busy:
		_ping_all()
	_close_after_pick()


# 选完服务器自动收起下拉框（先停 0.2 秒让人看到勾打上了）
func _close_after_pick() -> void:
	get_tree().create_timer(0.2).timeout.connect(func():
		if _region_open():
			_close_region())


func _pick_region(id: String) -> void:
	region = id
	_cfg_put({"region": id, "region_manual": true})   # 手动选过就不再自动换
	var sv: Dictionary = _server()
	client.host = String(sv["host"])
	client.port = int(sv.get("port", 24680))
	online_ok = float(pings.get(id, -1.0)) >= 0.0
	if client.is_online():
		client.multiplayer.multiplayer_peer.close()   # 换地区：断开旧服务器，下次用到时连新的
	_fill_region()
	_refresh_chip()


# ---------------- 组队 ----------------

func _build_team_popup() -> void:
	team_card = menu.call("_popup_root", "net_team", "组队", Vector2(980, 600))
	_card_art(team_card, "panel_team")
	team_body = Control.new()
	team_card.add_child(team_body)


# zt_menu._open("team") 时调用：在线就换成联机组队面板
func team_popup_name() -> String:
	if not use_online():
		return "team"
	fill_team()
	return "net_team"


func fill_team() -> void:
	for c in team_body.get_children():
		c.queue_free()
	var pi: Dictionary = client.party_info
	var mode: String = String(menu.get("arena_mode"))
	var cap: int = 4 if mode == "guard" else 3
	var mem: Array = pi.get("members", [])
	# 左：队员卡（自己在第一个；空位是加号）
	for i in cap:
		var x: float = 34.0 + 150.0 * float(i)
		var has: bool = i < mem.size()
		var m: Dictionary = mem[i] if has else {}
		var card := Control.new()
		card.position = Vector2(x, 84)
		card.size = Vector2(138, 200)
		team_body.add_child(card)
		var frame_t: Texture2D = art("member_card" if has else "member_empty")
		if frame_t != null:
			var fr := TextureRect.new()
			fr.texture = frame_t
			fr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			fr.size = card.size
			card.add_child(fr)
		else:
			var p := Panel.new()
			p.add_theme_stylebox_override("panel", menu.call("_box", Color(0.16, 0.3, 0.7) if has else Color(1, 1, 1, 0.18), 14, Color(1.0, 0.78, 0.16) if has and bool(m.get("me", false)) else Color(0.03, 0.04, 0.1), 4, 4, -0.06))
			p.size = card.size
			card.add_child(p)
		if has:
			card.add_child(menu.call("_pic", JellySkin.avatar(String(m["name"])), Vector2(19, 18), Vector2(100, 100)))
			var nl: Label = menu.call("_label", String(m["name"]), 18, Color(1, 1, 1), 6)
			nl.position = Vector2(0, 128)
			nl.size = Vector2(138, 28)
			nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			card.add_child(nl)
			var rl: Label = menu.call("_label", "队长" if bool(m["leader"]) else "队员", 15, Color(1.0, 0.85, 0.3) if bool(m["leader"]) else Color(0.75, 0.85, 1.0), 4)
			rl.position = Vector2(0, 160)
			rl.size = Vector2(138, 24)
			rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			card.add_child(rl)
			if bool(m["leader"]):
				var crown: Texture2D = art("crown")
				if crown != null:
					var cr := TextureRect.new()
					cr.texture = crown
					cr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
					cr.position = Vector2(44, -26)
					cr.size = Vector2(50, 40)
					card.add_child(cr)
		else:
			var pl: Label = menu.call("_label", "+", 72, Color(1, 1, 1, 0.85), 0)
			pl.size = Vector2(138, 160)
			pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			pl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			card.add_child(pl)
	var tip: Label = menu.call("_label", ("队长点「开始对战」，全队一起匹配%s" % ("（同一队）" if mode != "guard" else "")) if not pi.is_empty() else "开一个队，把队伍码发给好友；或输入好友的队伍码加入", 17, Color(0.8, 0.88, 1.0), 4)
	tip.position = Vector2(34, 300)
	tip.size = Vector2(600, 30)
	team_body.add_child(tip)
	# 右：队伍码
	var rx: float = 650.0
	if pi.is_empty():
		var mk: Button = menu.call("_btn", "开一个队", Vector2(290, 74), Color(1.0, 0.78, 0.16), 30, -0.06, 8)
		mk.position = Vector2(rx, 92)
		mk.pressed.connect(func(): _sync_hero(); client.party_create(); menu.call("_sfx", "upgrade"))
		team_body.add_child(mk)
	else:
		var cl: Label = menu.call("_label", "队伍码", 22, Color(0.8, 0.88, 1.0), 5)
		cl.position = Vector2(rx, 78)
		team_body.add_child(cl)
		var plate := Control.new()
		plate.position = Vector2(rx, 108)
		plate.size = Vector2(290, 84)
		team_body.add_child(plate)
		var pt: Texture2D = art("code_plate")
		if pt != null:
			var ptr := TextureRect.new()
			ptr.texture = pt
			ptr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ptr.size = plate.size
			plate.add_child(ptr)
		else:
			var pp := Panel.new()
			pp.add_theme_stylebox_override("panel", menu.call("_box", Color(0.05, 0.07, 0.16), 16, Color(1.0, 0.78, 0.16), 4))
			pp.size = plate.size
			plate.add_child(pp)
		var show_code: String = party_code_shown()
		var code_l: Label = menu.call("_label", show_code, 46, Color(1.0, 0.86, 0.3), 10)
		code_l.size = plate.size
		code_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		code_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		plate.add_child(code_l)
		var cp: Button = menu.call("_btn", "复制队伍码", Vector2(290, 58), Color(0.3, 0.7, 1.0), 22, 0.0, 6)
		cp.position = Vector2(rx, 204)
		cp.pressed.connect(func():
			DisplayServer.clipboard_set(show_code)
			menu.call("_say", "已复制队伍码 %s，发给好友就能进队" % show_code))
		team_body.add_child(cp)
		var lv: Button = menu.call("_btn", "离开队伍", Vector2(290, 54), Color(0.93, 0.42, 0.3), 22, 0.0, 6)
		lv.position = Vector2(rx, 500)
		lv.pressed.connect(func():
			client.party_leave()
			fill_team()
			# 进的是别的地区的队：离队后换回自己的服务器（稍等一下让离队消息先发出去）
			get_tree().create_timer(0.3).timeout.connect(func(): if not client.in_party(): _restore_host()))
		team_body.add_child(lv)
	# 输入好友的队伍码
	var jl: Label = menu.call("_label", "加入好友的队伍", 22, Color(0.8, 0.88, 1.0), 5)
	jl.position = Vector2(rx, 284)
	team_body.add_child(jl)
	code_input = LineEdit.new()
	code_input.placeholder_text = "输入 7 位队伍码"
	code_input.max_length = 9
	code_input.position = Vector2(rx, 318)
	code_input.size = Vector2(290, 62)
	code_input.alignment = HORIZONTAL_ALIGNMENT_CENTER
	code_input.add_theme_font_size_override("font_size", 30)
	code_input.add_theme_font_override("font", menu.get("font"))
	code_input.add_theme_stylebox_override("normal", menu.call("_box", Color(1, 1, 1), 14, Color(0.03, 0.04, 0.1), 4))
	code_input.add_theme_stylebox_override("focus", menu.call("_box", Color(1, 1, 1), 14, Color(1.0, 0.78, 0.16), 4))
	code_input.add_theme_color_override("font_color", Color(0.08, 0.08, 0.14))
	team_body.add_child(code_input)
	var jb: Button = menu.call("_btn", "加入", Vector2(290, 62), Color(0.35, 0.8, 0.35), 26, 0.0, 6)
	jb.position = Vector2(rx, 392)
	jb.pressed.connect(func():
		_join_code(code_input.text))
	team_body.add_child(jb)


# ---------------- 英雄打法（版本 5：联机按英雄区分攻击） ----------------
# 选的英雄 -> hero.json -> kit（近战 / 远程 / 投掷、射程、伤害…），排队前和在队里换英雄时报给服务器

var hero_seen: String = ""
var hero_watch_t: float = 0.0


func _hero_json(hid: String) -> String:
	if hid == "cc_player":
		return String(load("res://scripts/zt_cc.gd").SAVE_PATH)
	var defs: Array = (menu.get_script() as Script).get_script_constant_map().get("HERO_DEFS", [])
	for path in defs:
		if String(ZtHero.load_def(String(path)).get("id", "")) == hid:
			return String(path)
	return ""


func _sync_hero() -> void:
	var hid: String = String(menu.get("hero_id"))
	client.hero_model = hid
	var hj: String = _hero_json(hid)
	client.hero_kit = WIRE.kit_from_def(ZtHero.load_def(hj)) if hj != "" else WIRE.default_kit()
	client.hero_cc = JSON.stringify(load("res://scripts/zt_cc.gd").load_cfg()) if hid == "cc_player" else ""
	hero_seen = hid


# 在队里换了英雄（队员不排队）：重新报一次
func _hero_watch(dt: float) -> void:
	hero_watch_t -= dt
	if hero_watch_t > 0.0 or client == null:
		return
	hero_watch_t = 1.0
	if String(menu.get("hero_id")) != hero_seen:
		_sync_hero()
		if client.in_party():
			client.send_profile()


# ---------------- 跨地区队伍码 ----------------
# 队伍只存在开队的那台服务器上。显示给玩家的码 = 服务器字母 + 服务器发的 6 位码（共 7 位），
# 好友输入后先换到队长那台服务器再进队，所以不同国家的人也能进同一个队。
# 服务器字母：pvp_servers.json 每台的 code 字段（没有就用 id 首字母）；不能和别的服务器重复

var far_join_until: int = 0
var own_close_until: int = 0


func _server_letter(sv: Dictionary) -> String:
	var l: String = String(sv.get("code", ""))
	if l == "":
		l = String(sv.get("id", "?")).left(1)
	return l.to_upper()


# 现在连着（或要连）的那台服务器
func _current_server() -> Dictionary:
	for s in servers:
		if String(s["host"]) == String(client.host) and int(s.get("port", 24680)) == int(client.port):
			return s
	return {}


# 实际在打的那台：进了别的地区的队就是队长那台，否则是自己选的地区
func _play_server() -> Dictionary:
	if client != null and client.in_party():
		var cur: Dictionary = _current_server()
		if not cur.is_empty():
			return cur
	return _server()


func party_code_shown() -> String:
	var raw: String = String(client.party_info.get("code", ""))
	var sv: Dictionary = _current_server()
	if raw.length() != 6 or sv.is_empty():
		return raw
	return _server_letter(sv) + raw


func _join_code(text: String) -> void:
	_sync_hero()
	var c: String = ""
	for ch in text.strip_edges().to_upper():
		if (ch >= "A" and ch <= "Z") or (ch >= "0" and ch <= "9"):
			c += ch
	if c.length() == 6:
		# 旧版的 6 位码：只能在自己这台服务器上找
		client.party_join(c)
		return
	if c.length() != 7:
		menu.call("_say", "队伍码是 7 位")
		return
	var target: Dictionary = {}
	for s in servers:
		if _server_letter(s) == c.left(1):
			target = s
			break
	if target.is_empty():
		menu.call("_say", "没有这个队伍码")
		return
	var cur: Dictionary = _current_server()
	if cur.is_empty() or String(cur["id"]) != String(target["id"]):
		# 队长在别的地区：断开现在的服务器，换到队长那台（断开时会收到“队散了”，这几秒别把服务器换回来）
		far_join_until = Time.get_ticks_msec() + 10000
		client.host = String(target["host"])
		client.port = int(target.get("port", 24680))
		var mp: MultiplayerPeer = client.multiplayer.multiplayer_peer
		if mp != null and not (mp is OfflineMultiplayerPeer):
			own_close_until = Time.get_ticks_msec() + 3000
			mp.close()
		var ms: float = float(pings.get(String(target["id"]), -1.0))
		if ms >= 0.0:
			menu.call("_say", "好友的队在%s服务器，已为你换过去（延迟 %d 毫秒）" % [String(target.get("name", "")), int(round(ms))])
		else:
			menu.call("_say", "好友的队在%s服务器，已为你换过去" % String(target.get("name", "")))
		(func() -> void:
			online_ok = float(pings.get(region, -1.0)) >= 0.0
			_refresh_chip()).call_deferred()
	client.party_join(c.substr(1))


func _on_party(pi: Dictionary) -> void:
	_refresh_chip()
	# 队散了 / 断开了，人还在别的地区的服务器上：空闲时换回自己的服务器
	if not pi.is_empty():
		far_join_until = 0
	elif not matching and not rejoining and Time.get_ticks_msec() > far_join_until and String(client.state) in ["idle", "ended"]:
		_restore_host()
	if not pi.is_empty() and String(pi.get("mode", "")) != "" and not client.party_leader():
		# 队员跟着队长的模式走
		if MODE_NAMES.has(String(pi["mode"])):
			menu.set("arena_mode", String(pi["mode"]))
	if String(menu.get("popup")) == "net_team":
		fill_team()


func _on_party_error(msg: String) -> void:
	menu.call("_say", msg)


# ---------------- 匹配 ----------------

# zt_menu._matchmaking 搭好匹配条后调用：返回 true = 这里接管（真匹配），false = 走原来的人机匹配
# 大厅点「开始对战」前问一下：正在连回上一局、或因中途离开被暂时禁止匹配时不让开
func can_start() -> bool:
	if rejoining:
		menu.call("_say", "正在回到上一局对战…")
		return false
	var ban: float = ZT_LEAVE.ban_left()
	if ban > 0.0:
		var sec: int = int(ceil(ban))
		menu.call("_say", "你最近多次中途离开对局，%d:%02d 后才能匹配" % [sec / 60, sec % 60])
		return false
	return true


func start_matchmaking() -> bool:
	matching = true
	fallback = false
	lobby_wait0 = 0.0
	match_ai = []
	if not use_online():
		return false
	if client.in_party() and not client.party_leader():
		if client.state != "queued":
			menu.call("_say", "等队长点开始")
			menu.call("_match_cancel")
		return true
	var mode: String = String(menu.get("arena_mode"))
	if client.in_party():
		client.party_mode(mode, int(menu.get("cfg").get_value("arena", "guard_diff", 1)))
	_sync_hero()
	client.queue(mode, int(menu.get("cfg").get_value("arena", "guard_diff", 1)), bool(menu.get("ranked")))
	var lab: Label = menu.get("match_lab")
	if lab != null:
		lab.text = "正在寻找玩家"
	# 10 秒内服务器没有任何回音：退回人机匹配
	get_tree().create_timer(10.0).timeout.connect(func():
		if matching and client.state == "connecting":
			_to_ai("联机服务器没有响应，本局改为人机"))
	return true


func cancel() -> void:
	if matching and not fallback:
		client.cancel()
	matching = false


func _on_connection(ok: bool) -> void:
	if not ok and not matching and Time.get_ticks_msec() < own_close_until:
		return   # 是自己换服务器时主动断开的，不算连不上
	if not ok:
		online_ok = false
		_refresh_chip()
		if matching and not fallback:
			_to_ai("连不上联机服务器，本局改为人机")


func _to_ai(why: String) -> void:
	# 排位赛不退回人机（不算分会让玩家白打）：直接取消匹配
	if bool(menu.get("ranked")):
		menu.call("_say", "排位赛连不上联机服务器，先打普通匹配吧")
		menu.call("_match_cancel")
		return
	# 退回原来的人机匹配：空位逐个由 AI 补上
	fallback = true
	menu.call("_say", why)
	var total: int = int(menu.get("match_total"))
	var tw: Tween = menu.create_tween()
	for i in range(int(menu.get("match_found")), total):
		tw.tween_interval(randf_range(0.35, 0.7))
		tw.tween_callback(Callable(menu, "_match_tick"))
	tw.tween_interval(0.3)
	tw.tween_callback(Callable(menu, "_match_done"))
	menu.set("match_tw", tw)


func _on_lobby(found: int, cap: int, wait_left: float) -> void:
	if menu.get("match_box") == null:
		# 队长替全队点了开始：队员这边也打开匹配画面
		if client.in_party() and not client.party_leader():
			menu.set("arena_mode", String(client.party_info.get("mode", menu.get("arena_mode"))))
			menu.call("_close")
			menu.call("_matchmaking")
		else:
			return
	menu.set("match_total", cap)
	var old: int = int(menu.get("match_found"))
	# 幽灵补位：人不够时服务器等满就用人机补齐；人数显示跟着等待进度慢慢涨（_process 里每帧算），看起来像陆续有人进来
	lobby_real = found
	if lobby_wait0 <= 0.0 and wait_left > 0.5:
		lobby_wait0 = wait_left
		lobby_t0 = Time.get_ticks_msec() / 1000.0
	menu.set("match_found", clampi(maxi(found, old), 1, cap))
	menu.call("_match_count")
	if found > old:
		menu.call("_sfx", "join")
	var lab: Label = menu.get("match_lab")
	if lab != null:
		lab.text = "正在寻找玩家"


func _on_lobby_cancelled() -> void:
	if menu.get("match_box") != null:
		menu.call("_say", "队长取消了匹配")
		matching = false
		menu.call("_match_cancel")


func _on_matched(info: Dictionary) -> void:
	if bool(info.get("resumed", false)) and menu.get("match_box") == null:
		# 断线重连 / 重开游戏连回上一局：直接回到战斗（开场动画在放就等它放完）
		rejoining = false
		await _wait_splash()
		if String(client.state) == "matched" or String(client.state) == "playing":
			client.goto_arena()
		return
	# VS 卡片按“我、我方、对方”的顺序；记下哪些座位是 AI
	var names: Array = info["names"]
	var slot: int = int(info["slot"])
	var mode: String = String(info["mode"])
	var mine: Array = []
	var foes: Array = []
	var ai_m: Array = []
	var ai_f: Array = []
	var rk: Array = info.get("ranks", [])
	var rk_m: Array = []
	var rk_f: Array = []
	for s in names.size():
		if s == slot:
			continue
		var same: bool = mode == "guard" or (s < 3) == (slot < 3)
		(mine if same else foes).append(String(names[s]))
		(ai_m if same else ai_f).append(bool(info["ai"][s]))
		(rk_m if same else rk_f).append(rk[s] if s < rk.size() else {})
	var vs_names: Array = [String(names[slot])] + mine + foes
	match_ai = [false] + ai_m + ai_f
	# VS 卡片上的段位牌/排位分/国旗（同样按“我、我方、对方”的顺序；旧服务器没发就是空的）
	match_ranks = ([rk[slot] if slot < rk.size() else {}] + rk_m + rk_f) if not rk.is_empty() else []
	menu.set("match_names", vs_names)
	menu.set("arena_mode", mode)
	menu.set("ranked", bool(info.get("ranked", false)))   # 队员跟着队长：这局是不是排位赛
	menu.set("match_found", int(menu.get("match_total")))
	if menu.get("match_box") != null:
		menu.call("_match_count")
	Engine.set_meta("zt_net_match", true)
	matching = false
	menu.call("_match_done")


# VS 卡片：这个座位的段位牌/排位分/国家（联机局服务器给的；离线人机局返回空，由菜单自己按玩家水平编）
func vs_rank(idx: int) -> Dictionary:
	if not Engine.has_meta("zt_net_match") or idx < 0 or idx >= match_ranks.size():
		return {}
	return match_ranks[idx]


# VS 卡片：这个座位是不是 AI（离线人机匹配时全部是 AI）
func is_ai(idx: int) -> bool:
	if match_ai.is_empty() or not Engine.has_meta("zt_net_match"):
		return true
	return idx >= match_ai.size() or bool(match_ai[idx])


# VS 画面用：这局的服务器（国旗、城市、延迟）；online=false 表示没连上、这局是人机；没有服务器返回空
func vs_server_info() -> Dictionary:
	if servers.is_empty():
		return {}
	var sv: Dictionary = _play_server()
	var on: bool = use_online() and not fallback
	return {"flag": art("flag_s_" + String(sv.get("flag", ""))), "name": String(sv.get("name", "")), "ms": int(float(pings.get(String(sv.get("id", region)), -1.0))) if on else -1, "online": on}
