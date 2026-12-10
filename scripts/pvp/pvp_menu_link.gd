extends Control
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
var code_input: LineEdit = null
var matching: bool = false
var fallback: bool = false
var match_ai: Array = []
var cfg := ConfigFile.new()
var player_name: String = ""
var ping_busy: bool = false


func attach(m: Node) -> void:
	menu = m
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 60
	cfg.load(CLIENT.CFG)
	player_name = String(cfg.get_value("net", "name", ""))
	if player_name == "":
		player_name = "厨神%04d" % (randi() % 10000)
		cfg.set_value("net", "name", player_name)
		cfg.save(CLIENT.CFG)
	region = String(cfg.get_value("net", "region", ""))
	_load_servers()
	_ensure_client()
	_build_chip()
	_build_team_popup()
	_build_region_popup()
	_refresh_chip()
	_ping_all()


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
	# 测试：--net-server=地址:端口 临时加一个“本机测试”服务器
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--net-server="):
			var hp: PackedStringArray = arg.substr(13).split(":")
			servers = [{"id": "test", "name": "测试服", "host": hp[0], "port": int(hp[1]) if hp.size() > 1 else 24680}]
			region = "test"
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
	for sig in [["lobby", _on_lobby], ["matched", _on_matched], ["connection", _on_connection], ["party", _on_party], ["party_error", _on_party_error], ["lobby_cancelled", _on_lobby_cancelled]]:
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
	chip.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed or ev is InputEventScreenTouch and ev.pressed:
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
	var sv: Dictionary = _server()
	chip_flag.texture = art("flag_" + String(sv.get("flag", ""))) if not sv.is_empty() else null
	chip_lab.position.x = 76.0 if chip_flag.texture != null else 38.0
	chip_lab.size.x = 210.0 - chip_lab.position.x
	if servers.is_empty():
		chip_lab.text = "离线 · 人机对战"
		_set_dot("signal_0", Color(0.62, 0.66, 0.74))
	elif ping_busy and not pings.has(region):
		chip_lab.text = "连接中…"
		_set_dot("signal_wait", Color(1.0, 0.8, 0.2))
	elif online_ok:
		var ms: float = float(pings.get(region, -1.0))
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
		if region_card != null and region_card.get_parent().visible:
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
		if best_id != region:
			region = best_id
			var sv2: Dictionary = _server()
			client.host = String(sv2["host"])
			client.port = int(sv2.get("port", 24680))
			if region_card != null and region_card.get_parent().visible:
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
	region_card = menu.call("_popup_root", "net_region", "服务器地区", Vector2(760, 560))
	_card_art(region_card, "panel_region")
	region_body = Control.new()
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
	_fill_region()
	menu.call("_open", "net_region")
	if not ping_busy:
		_ping_all()


func _fill_region() -> void:
	for c in region_body.get_children():
		c.queue_free()
	if servers.is_empty():
		var l: Label = menu.call("_label", "还没有部署联机服务器。\n现在所有对局都是人机（AI 补位），\n服务器上线后这里会列出各地区。", 24, Color(0.85, 0.9, 1.0), 6)
		l.position = Vector2(40, 110)
		l.size = Vector2(640, 220)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		region_body.add_child(l)
		return
	# 用户 2026-12-10：加国旗、做漂亮。每行 = 国旗徽章 + 城市/国家 + 延迟胶囊（信号格）+ 选择；整行可点；超过 4 台可上下滑
	var sub: Label = menu.call("_label", "默认自动连延迟最低的服务器，也可以手动选", 18, Color(0.72, 0.82, 1.0), 5)
	sub.position = Vector2(34, 60)
	region_body.add_child(sub)
	var best_id: String = ""
	var best_ms: float = 99999.0
	for s in servers:
		var bm: float = float(pings.get(String(s["id"]), -1.0))
		if bm >= 0.0 and bm < best_ms:
			best_ms = bm
			best_id = String(s["id"])
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(24, 96)
	scroll.size = Vector2(712, 362)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	region_body.add_child(scroll)
	var list := Control.new()
	list.custom_minimum_size = Vector2(700, servers.size() * 88.0 + 6.0)
	scroll.add_child(list)
	var y: float = 4.0
	for s in servers:
		var id: String = String(s["id"])
		var ms: float = float(pings.get(id, -2.0))
		var sel: bool = id == region
		var row := Panel.new()
		row.add_theme_stylebox_override("panel", menu.call("_box", Color(0.2, 0.42, 0.95) if sel else Color(0.13, 0.2, 0.44), 16, Color(1.0, 0.8, 0.12) if sel else Color(0.03, 0.04, 0.1), 5 if sel else 4, 6))
		row.position = Vector2(8, y)
		row.size = Vector2(684, 78)
		row.mouse_filter = Control.MOUSE_FILTER_STOP
		list.add_child(row)
		var pat: Texture2D = load("res://assets/zt/ui/lobby_c/pattern_kitchen.png") if ResourceLoader.exists("res://assets/zt/ui/lobby_c/pattern_kitchen.png") else null
		if pat != null:   # 卡片上一层淡淡的厨房暗纹，和大厅背景同一套
			var pt := TextureRect.new()
			pt.texture = pat
			pt.stretch_mode = TextureRect.STRETCH_TILE
			pt.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			pt.position = Vector2(6, 6)
			pt.size = row.size - Vector2(12, 18)
			pt.modulate = Color(1, 1, 1, 0.07)
			pt.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(pt)
		var fl: Texture2D = art("flag_" + String(s.get("flag", "")))
		var tx: float = 22.0
		if fl != null:
			var ft := TextureRect.new()
			ft.texture = fl
			ft.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ft.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ft.position = Vector2(10, 5)
			ft.size = Vector2(76, 61)
			ft.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(ft)
			tx = 98.0
		var nm: Label = menu.call("_label", String(s.get("name", id)), 30, Color(1, 1, 1), 7)
		nm.position = Vector2(tx, 2)
		row.add_child(nm)
		if String(s.get("sub", "")) != "":
			var sl: Label = menu.call("_label", String(s["sub"]), 17, Color(0.72, 0.84, 1.0), 4)
			sl.position = Vector2(tx + 2, 42)
			row.add_child(sl)
		if id == best_id and servers.size() > 1:
			var tg: Label = menu.call("_label", "最快", 16, Color(0.1, 0.08, 0.02), 0)
			tg.add_theme_stylebox_override("normal", menu.call("_box", Color(0.45, 0.95, 0.4), 9, Color(0.03, 0.04, 0.1), 3))
			tg.position = Vector2(tx + 4 + nm.get_minimum_size().x, 9)
			row.add_child(tg)
		# 延迟胶囊：绿 <90、黄 <160、红 更慢/连不上
		var good: bool = ms >= 0.0 and ms < 90.0
		var mid: bool = ms >= 90.0 and ms < 160.0
		var pc: Color = Color(0.5, 0.56, 0.7) if ms == -2.0 else (Color(0.3, 0.82, 0.36) if good else (Color(1.0, 0.74, 0.2) if mid else Color(0.95, 0.36, 0.3)))
		var pill := Panel.new()
		pill.add_theme_stylebox_override("panel", menu.call("_box", Color(0.04, 0.06, 0.16, 0.85), 14, pc, 3))
		pill.position = Vector2(338, 17)
		pill.size = Vector2(150, 44)
		pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(pill)
		var t: Texture2D = art(_signal_icon(ms))
		var lx: float = 10.0
		if t != null:
			var tr := TextureRect.new()
			tr.texture = t
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.position = Vector2(8, 5)
			tr.size = Vector2(34, 34)
			pill.add_child(tr)
			lx = 44.0
		var st: String = "测速中…" if ms == -2.0 else ("连不上" if ms < 0.0 else "%d ms" % int(ms))
		var pl: Label = menu.call("_label", st, 22, pc.lightened(0.25), 5)
		pl.position = Vector2(lx, 2)
		pl.size = Vector2(150 - lx - 6, 40)
		pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		pill.add_child(pl)
		if sel:
			var ck: Texture2D = load("res://assets/zt/ui/lobby_c/check.png") if ResourceLoader.exists("res://assets/zt/ui/lobby_c/check.png") else null
			var done: Label = menu.call("_label", "已选择", 24, Color(1.0, 0.86, 0.2), 6)
			done.position = Vector2(548, 18)
			row.add_child(done)
			if ck != null:
				var ct := TextureRect.new()
				ct.texture = ck
				ct.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				ct.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				ct.position = Vector2(506, 17)
				ct.size = Vector2(40, 40)
				row.add_child(ct)
		else:
			var b: Button = menu.call("_btn", "选择", Vector2(150, 56), Color(1.0, 0.78, 0.16), 24, 0.0, 6)
			b.position = Vector2(516, 8)
			b.pressed.connect(_pick_region.bind(id))
			row.add_child(b)
			row.gui_input.connect(func(ev):
				if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT or ev is InputEventScreenTouch and ev.pressed:
					_pick_region(id))
		y += 88.0
	var retest: Button = menu.call("_btn", "重新测速", Vector2(210, 60), Color(0.3, 0.7, 1.0), 24, 0.0, 6)
	retest.position = Vector2(275, 470)
	retest.pressed.connect(_ping_all)
	region_body.add_child(retest)


func _pick_region(id: String) -> void:
	region = id
	cfg.set_value("net", "region", id)
	cfg.set_value("net", "region_manual", true)   # 手动选过就不再自动换
	cfg.save(CLIENT.CFG)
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
			card.add_child(menu.call("_pic", "res://assets/zt/ui/art/avatar_chef.png", Vector2(19, 18), Vector2(100, 100)))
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
	var tip: Label = menu.call("_label", ("队长点「开始对战」，全队一起匹配%s；人不够由 AI 补齐" % ("（同一队）" if mode != "guard" else "")) if not pi.is_empty() else "开一个队，把队伍码发给好友；或输入好友的队伍码加入", 17, Color(0.8, 0.88, 1.0), 4)
	tip.position = Vector2(34, 300)
	tip.size = Vector2(600, 30)
	team_body.add_child(tip)
	# 右：队伍码
	var rx: float = 650.0
	if pi.is_empty():
		var mk: Button = menu.call("_btn", "开一个队", Vector2(290, 74), Color(1.0, 0.78, 0.16), 30, -0.06, 8)
		mk.position = Vector2(rx, 92)
		mk.pressed.connect(func(): client.party_create(); menu.call("_sfx", "upgrade"))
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
		var code_l: Label = menu.call("_label", String(pi["code"]), 46, Color(1.0, 0.86, 0.3), 10)
		code_l.size = plate.size
		code_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		code_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		plate.add_child(code_l)
		var cp: Button = menu.call("_btn", "复制队伍码", Vector2(290, 58), Color(0.3, 0.7, 1.0), 22, 0.0, 6)
		cp.position = Vector2(rx, 204)
		cp.pressed.connect(func():
			DisplayServer.clipboard_set(String(pi["code"]))
			menu.call("_say", "已复制队伍码 %s，发给好友就能进队" % String(pi["code"])))
		team_body.add_child(cp)
		var lv: Button = menu.call("_btn", "离开队伍", Vector2(290, 54), Color(0.93, 0.42, 0.3), 22, 0.0, 6)
		lv.position = Vector2(rx, 500)
		lv.pressed.connect(func(): client.party_leave(); fill_team())
		team_body.add_child(lv)
	# 输入好友的队伍码
	var jl: Label = menu.call("_label", "加入好友的队伍", 22, Color(0.8, 0.88, 1.0), 5)
	jl.position = Vector2(rx, 284)
	team_body.add_child(jl)
	code_input = LineEdit.new()
	code_input.placeholder_text = "输入 6 位队伍码"
	code_input.max_length = 6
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
		var c: String = code_input.text.strip_edges().to_upper()
		if c.length() != 6:
			menu.call("_say", "队伍码是 6 位")
			return
		client.party_join(c))
	team_body.add_child(jb)


func _on_party(pi: Dictionary) -> void:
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
func start_matchmaking() -> bool:
	matching = true
	fallback = false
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
	client.hero_model = String(menu.get("hero_id"))
	client.queue(mode, int(menu.get("cfg").get_value("arena", "guard_diff", 1)))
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
	if not ok:
		online_ok = false
		_refresh_chip()
		if matching and not fallback:
			_to_ai("连不上联机服务器，本局改为人机")


func _to_ai(why: String) -> void:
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
	menu.set("match_found", clampi(found, 1, cap))
	menu.call("_match_count")
	if found > old:
		menu.call("_sfx", "join")
	var lab: Label = menu.get("match_lab")
	if lab != null:
		lab.text = ("正在寻找玩家" if wait_left > 0.5 else "人不够，AI 补位中")


func _on_lobby_cancelled() -> void:
	if menu.get("match_box") != null:
		menu.call("_say", "队长取消了匹配")
		matching = false
		menu.call("_match_cancel")


func _on_matched(info: Dictionary) -> void:
	if bool(info.get("resumed", false)) and menu.get("match_box") == null:
		# 断线重连：直接回到战斗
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
	for s in names.size():
		if s == slot:
			continue
		var same: bool = mode == "guard" or (s < 3) == (slot < 3)
		(mine if same else foes).append(String(names[s]))
		(ai_m if same else ai_f).append(bool(info["ai"][s]))
	var vs_names: Array = [String(names[slot])] + mine + foes
	match_ai = [false] + ai_m + ai_f
	menu.set("match_names", vs_names)
	menu.set("arena_mode", mode)
	menu.set("match_found", int(menu.get("match_total")))
	if menu.get("match_box") != null:
		menu.call("_match_count")
	Engine.set_meta("zt_net_match", true)
	matching = false
	menu.call("_match_done")


# VS 卡片：这个座位是不是 AI（离线人机匹配时全部是 AI）
func is_ai(idx: int) -> bool:
	if match_ai.is_empty() or not Engine.has_meta("zt_net_match"):
		return true
	return idx >= match_ai.size() or bool(match_ai[idx])
