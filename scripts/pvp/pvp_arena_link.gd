extends Node
# 联机对局的画面接口：把服务器的结果摆进单机战斗场景 zt_arena（同一套地图、人物、特效、HUD），
# 联机时 zt_arena 只负责“画”，不再自己算规则（伤害、刷怪、计分都听服务器的）。
#   · 自己的角色 = arena.chef：位置来自本机预测（pvp_client），按下就动，不等服务器；
#   · 其他座位 = arena.bots：队友在 bots 的我方、对手在对方，位置是服务器结果平滑插值后的显示位置；
#   · 老鼠、奶酪、球、刀光、炮塔、比分、倒计时、毒雾：按服务器快照和事件摆放；
#   · 出手手感：本机按下立刻播挥锅动作、刀光和扇形提示，命中数字、击倒等等服务器确认后再出。
# zt_arena.gd 里只有三处挂钩：_ready 末尾挂上本节点、_process 里交给 frame()、一个 net 变量。

const R = preload("res://scripts/pvp/pvp_rules.gd")
const W = preload("res://scripts/pvp/pvp_wire.gd")
const L = preload("res://scripts/pvp/pvp_layout.gd")
const ZT_LEAVE = preload("res://scripts/pvp/zt_leave.gd")
const STEW_K = preload("res://scripts/pvp/zt_stew_k.gd")
const BOLT_SPEED: float = 20.0

var arena: Node = null
var client: Node = null
var info: Dictionary = {}
var mode: String = "cheese"
var my_slot: int = 0
var my_team: int = 0
var slot_bot: Dictionary = {}       # 座位 -> arena.bots 里的那个人
var rat_map: Dictionary = {}        # 服务器老鼠编号 -> arena.rats 里的那只
var cheese_map: Dictionary = {}     # 服务器奶酪编号 -> arena.cheeses 里的那块
var bolt_map: Dictionary = {}       # 服务器刀光编号 -> {node, pos, dir}
var my_pending_bolts: Array = []    # 本机先放出去、还没对上服务器编号的刀光
var turret_seen: Dictionary = {}    # 炮塔位 -> 等级
var last_atk: Dictionary = {}       # 座位 -> 上次看到的出手次数
var last_ult: Dictionary = {}
var was_down: Dictionary = {}
var my_prev: Vector3 = Vector3.ZERO
var my_speed: float = 0.0
var want_build: String = ""
var want_upg: bool = false
var ended: bool = false
var hud_names: Dictionary = {}
var last_hp: Dictionary = {}
var lob_vis: Array = []             # 画面上飞行中的蜂蜜团/肉丸（落地效果服务器算，这里只画）
var pool_vis: Array = []            # 画面上的蜂蜜滩 [节点, 剩余秒]
var burn_vis: Dictionary = {}       # 老鼠编号 -> 剩余着火秒数（只用来冒火苗）
var burn_tick: float = 0.0       # 座位 -> 上次看到的血量（看到回血就飘绿色 +N）
var ping_box: Control = null       # 右上角“退出”左边的小延迟（半透明、小字，不抢眼）
var ping_t: float = 0.0
var net_tip: Control = null         # 网络断开时屏幕中上方的“重新连接中”提示
var snap_seen: int = -1
var snap_quiet: float = 0.0
var overtime: bool = false        # 加时了：下一球直接结束，不播停顿
var replay: bool = false          # 回放模式：客户端换成 scripts/zt_replay_client.gd（按录像出数据），不收操作、不连网
var stew_shells: Dictionary = {}   # 把对手下锅：座位 -> 画面上的汤圆壳（服务器快照说他是汤圆 / 被扛着时显示）
var stew_taps: int = 0             # 把对手下锅：已经发给服务器的点屏幕次数
var king_on: bool = false          # 收买鼠王（服务器模式 ratking；这里 mode 按 cheese 走，鼠王另画）
var king_taps: int = 0             # 收买鼠王：已经发给服务器的「喂鼠王」次数
var king_pos: Vector3 = Vector3.INF
var swap_on: bool = false          # 换身汤（服务器模式 swap；这里 mode 按 soccer 走，汤碗和换身另画）


func attach(a: Node) -> void:
	arena = a
	if bool(a.get("replay_mode")):
		# 战绩里的对局回放：同一套“按状态摆画面”的代码，数据换成录像
		replay = true
		client = load("res://scripts/zt_replay_client.gd").new()
		client.name = "ReplayClient"
		add_child(client)
		client.set("link", self)
		if not client.call("open", String(Engine.get_meta("zt_replay", ""))):
			push_warning("replay file unreadable")
	else:
		client = get_node_or_null("/root/ZtNet")
	if client == null:
		push_warning("联机对局没有找到 /root/ZtNet，按单机进行")
		arena.set("net", null)
		queue_free()
		return
	info = client.info
	mode = String(info.get("mode", "cheese"))
	king_on = mode == "ratking"
	if king_on:
		mode = "cheese"   # 奶酪争霸的显示（奶酪、比分、毒雾、老鼠）原样用
	swap_on = mode == "swap"
	if swap_on:
		mode = "soccer"   # 奶酪足球的显示（球、比分、进球演出）原样用
	my_slot = int(info.get("slot", 0))
	my_team = 0 if mode == "guard" else (0 if my_slot < 3 else 1)
	# 座位和场景里人物的对应：我方其他人按座位号依次对应队友，对方依次对应对手
	var allies: Array = []
	var enemies: Array = []
	for b in arena.get("bots"):
		if int(b["team"]) == 0:
			allies.append(b)
		else:
			enemies.append(b)
	var size: int = (info.get("names", []) as Array).size()
	var ai: int = 0
	var ei: int = 0
	for s in size:
		if s == my_slot:
			continue
		var team: int = 0 if mode == "guard" else (0 if s < 3 else 1)
		if team == my_team and ai < allies.size():
			slot_bot[s] = allies[ai]
			ai += 1
		elif team != my_team and ei < enemies.size():
			slot_bot[s] = enemies[ei]
			ei += 1
	# 头顶名字用服务器名单（真人的名字、AI 的名字）
	var nl: Array = info.get("names", [])
	for s2 in slot_bot:
		if s2 < nl.size():
			slot_bot[s2]["name"] = String(nl[s2])
		# 多出来的人机（人数对不上时）藏起来
	for b in allies.slice(ai) + enemies.slice(ei):
		(b["node"] as Node3D).visible = false
		b["down"] = 9999.0
	_apply_looks()
	# 场景开场自己摆的奶酪、老鼠清掉，全部以服务器为准；炮塔按快照对齐
	for ch in arena.get("cheeses"):
		if is_instance_valid(ch["node"]):
			(ch["node"] as Node3D).queue_free()
	(arena.get("cheeses") as Array).clear()
	for r in arena.get("rats"):
		if is_instance_valid(r["node"]):
			(r["node"] as Node3D).queue_free()
	(arena.get("rats") as Array).clear()
	# 重连时已经打碎的木箱
	for c in info.get("gone_crates", []):
		_break_crate(c, false)
	if replay:
		if not client.net_event.is_connected(_on_event):
			client.net_event.connect(_on_event)
		my_prev = arena.get("chef")["pos"]
		if mode == "stew" and arena.get("stew") != null:
			arena.get("stew").recolor(my_team)   # 和下面联机开局一样：自家锅显示蓝圈
		var at0: float = float(Engine.get_meta("zt_replay_at", 0.0))
		if at0 > 0.0:
			client.call("jump", at0)
		return
	# 守卫战的造炮塔、升级按钮：改成发给服务器
	_rewire_buttons()
	client.input_source = Callable(self, "_input_for")
	if not client.net_event.is_connected(_on_event):
		client.net_event.connect(_on_event)
	if not client.gone.is_connected(_on_gone):
		client.gone.connect(_on_gone)
	client.set_ready(L.from_arena(arena))
	# 对局中不能中途退出（zt_arena 已对所有模式隐藏「退出」，这里再保险一次）；结算页有自己的返回按钮
	var ui_l: Node = arena.get("ui")
	if ui_l != null:
		for c in ui_l.get_children():
			if c is Button and (c as Button).text == "退出":
				(c as Button).visible = false
				(c as Button).disabled = true
	my_prev = arena.get("chef")["pos"]
	if mode == "stew" and arena.get("stew") != null:
		arena.get("stew").recolor(my_team)


func _exit_tree() -> void:
	if replay:
		return
	if client != null and is_instance_valid(client):
		client.input_source = Callable()
		if client.net_event.is_connected(_on_event):
			client.net_event.disconnect(_on_event)
		if client.gone.is_connected(_on_gone):
			client.gone.disconnect(_on_gone)
	if Engine.has_meta("zt_net_match"):
		Engine.remove_meta("zt_net_match")


func _rewire_buttons() -> void:
	var row: Control = arena.get("build_row")
	if row != null:
		for btn in row.find_children("*", "BaseButton", true, false):
			for c in (btn as BaseButton).get_signal_connection_list("pressed"):
				var cb: Callable = c["callable"]
				var args: Array = cb.get_bound_arguments()
				if cb.get_method() == "_build" and not args.is_empty():
					(btn as BaseButton).pressed.disconnect(cb)
					(btn as BaseButton).pressed.connect(func(): want_build = String(args[0]))
	var up: BaseButton = arena.get("up_btn")
	if up != null:
		for c in up.get_signal_connection_list("pressed"):
			var cb2: Callable = c["callable"]
			if cb2.get_method() == "_upgrade_tower":
				up.pressed.disconnect(cb2)
				up.pressed.connect(func(): want_upg = true)


# pvp_client 每一步来要操作：读 zt_arena 的双摇杆（_input 已经把触摸、键盘写进 joy / atk_buf / atk_dir / want_ult）
func _input_for(me: Dictionary) -> Dictionary:
	if swap_on and _ctl_slot() != my_slot:
		me = client.render.get(_ctl_slot(), me)   # 换身汤：按我正在开的那个身体判断能不能出手、往哪瞄
	var joy: Vector2 = arena.get("joy")
	if mode == "soccer" and float(arena.get("goal_show_t")) > 0.0:
		joy = Vector2.ZERO   # 进球演出时自己也站着（服务器这 2 秒也不结算出手）
	var out: Dictionary = {"mx": joy.x, "mz": joy.y, "aim": float(me.get("yaw", 0.0)), "atk": false, "ult": false}
	var atk_buf: float = arena.get("atk_buf")
	# 0.12 秒输入缓冲：按下后 0.12 秒内只要能出手就出（和单机一样）
	var soup: bool = swap_on and arena.get("swap") != null and arena.get("swap").has_soup(arena.get("chef")) and _ctl_slot() == my_slot
	if atk_buf > 0.0 and float(me.get("cd", 0.0)) <= 0.0 and (float(me.get("ammo", 0.0)) >= 1.0 or soup) and float(me.get("down", 0.0)) <= 0.0:
		arena.set("atk_buf", 0.0)
		var dir: Vector3 = arena.get("atk_dir")
		if dir.length() < 0.1:
			dir = _auto_aim(me)
		out["aim"] = atan2(dir.x, dir.z)
		out["atk"] = true
		out["aimk"] = float(arena.get("aim_k"))   # 投掷英雄：摇杆推多远就扔多远（-1 = 点一下，服务器自动瞄）
	if bool(arena.get("want_ult")):
		arena.set("want_ult", false)
		if float(me.get("ult", 0.0)) >= 1.0:
			out["ult"] = true
	if want_build != "":
		out[{"chili": "build", "honey": "build_h", "meat": "build_m"}.get(want_build, "build")] = true
		want_build = ""
	if want_upg:
		out["upg"] = true
		want_upg = false
	var stew: Variant = arena.get("stew")
	var kg: Variant = arena.get("king")
	if king_on and kg != null and int(kg.taps) != king_taps:
		# 点了「喂鼠王」：发 tap，服务器判断够不够近、有没有奶酪
		king_taps = int(kg.taps)
		out["tap"] = true
	if mode == "stew" and stew != null and int(stew.taps) != stew_taps:
		# 被扛着狂点屏幕：发 tap（服务器数满 20 下挣脱）；旁边有敌方汤圆时 pvp_client 把攻击也换成 tap（扛）
		stew_taps = int(stew.taps)
		out["tap"] = true
		var rs: Dictionary = client.render.get(my_slot, {})
		if bool(rs.get("carried", false)):
			arena.call("_pop", (me["pos"] as Vector3) + Vector3(randf_range(-0.6, 0.6), 2.8, 0), "挣！", Color(1, 1, 1), false)
			stew.punch(stew_shells.get(my_slot))
			stew.tap_flash = 1.0
	return out


func _auto_aim(me: Dictionary) -> Vector3:
	# 轻点攻击：自动瞄最近的敌人或老鼠（8.5 米内），没有就朝面前
	var pos: Vector3 = me["pos"]
	# 足球带球时没拉摇杆：朝对方球门踢（和单机地上的白色踢球线一致）
	if mode == "soccer" and int(client.world.get("ball_holder", -1)) == _ctl_slot():
		var gx: float = R.half_w(client.lay) * (1.0 if my_team == 0 else -1.0)
		return Vector3(gx, 0, 0) - pos
	var best: Vector3 = Vector3.INF
	var bd: float = 8.5
	for s in client.render:
		var rs: Dictionary = client.render[s]
		if int(s) == _ctl_slot() or bool(rs["down"]) or _team_of(int(s)) == my_team or bool(rs.get("hid", false)):
			continue
		var d: float = pos.distance_to(rs["pos"])
		if d < bd:
			bd = d
			best = rs["pos"]
	for id in client.rats_r:
		var d2: float = pos.distance_to(client.rats_r[id]["pos"])
		if d2 < minf(bd, 4.5):
			bd = d2
			best = client.rats_r[id]["pos"]
	if best != Vector3.INF:
		return best - pos
	var yaw: float = float(me.get("yaw", 0.0))
	return Vector3(sin(yaw), 0, cos(yaw))


func _team_of(s: int) -> int:
	if swap_on and client.render.has(s):
		return int(client.render[s]["team"])   # 换身汤：换身中的两个人队伍互换（控制跟着灵魂走），按服务器给的
	return 0 if mode == "guard" else (0 if s < 3 else 1)


func _local_team(s: int) -> int:
	return 0 if _team_of(s) == my_team else 1


# ---------------- 每帧（zt_arena._process 交过来） ----------------

func frame(dt: float, real: float) -> void:
	if replay:
		client.call("step", dt)
	var w: Dictionary = client.world
	if _goal_pause(dt, real):
		return
	if float(arena.get("start_t")) > 0.0:
		arena.set("start_t", float(arena.get("start_t")) - real)
	arena.set("clock", float(arena.get("clock")) + dt)
	_me(dt)
	_others(dt)
	_rats(dt)
	_cheeses()
	_bolts(dt)
	if mode == "soccer":
		_ball(dt)
	if mode == "guard":
		_turrets()
	if mode == "guard" or replay or not lob_vis.is_empty():   # 联机英雄投掷物在各模式都要飞和落地
		_tower_fx(dt)
	if mode == "brew" and arena.get("brew") != null:
		arena.get("brew").net_frame(dt)
	if not w.is_empty():
		_hud_values(w)
		if king_on:
			_king_frame(w, dt)
		if swap_on:
			_swap_frame(w, dt)
	arena.call("_camera", real)
	arena.call("_hud_text")
	if not replay:
		_net_tip(real)
		_ping_show(real)
	_grass_see()


# 我方的人站在草里：1.9 米内的草变半透明，看得到自己人（和单机 _grass_tick 的画面部分一致）
func _grass_see() -> void:
	var grass: Variant = arena.get("grass")
	if not (grass is Dictionary) or (grass as Dictionary).is_empty():
		return
	var mine: Array = []
	var ch: Dictionary = arena.get("chef")
	if float(ch.get("down", 0.0)) <= 0.0:
		mine.append(ch["pos"])
	for s in slot_bot:
		var b: Dictionary = slot_bot[s]
		if int(b["team"]) == 0 and float(b.get("down", 0.0)) <= 0.0:
			mine.append(b["pos"])
	for c in grass:
		var gh: Node3D = grass[c]
		var see: bool = false
		for p in mine:
			if (p as Vector3).distance_to(gh.position) < 1.9:
				see = true
				break
		var want: float = 0.55 if see else 0.0
		if absf(float(gh.get_meta("tp", 0.0)) - want) > 0.01:
			gh.set_meta("tp", want)
			for mi in gh.find_children("*", "GeometryInstance3D", true, false):
				(mi as GeometryInstance3D).transparency = want


# 进球演出的 1.9 秒：画面停在进球那一刻（人物播欢呼/低头），不按快照挪人；结束后由快照把大家放回开球位
func _goal_pause(dt: float, real: float) -> bool:
	if mode != "soccer":
		return false
	var gs: float = float(arena.get("goal_show_t"))
	if gs <= 0.0:
		return false
	gs -= dt
	arena.set("goal_show_t", maxf(gs, 0.0))
	if gs <= 0.0:
		arena.call("_goal_show_end")
		my_prev = client.me.get("pos", my_prev) if client.me is Dictionary else my_prev
		return false
	arena.call("_camera", real)
	arena.call("_hud_text")
	if not replay:
		_net_tip(real)
		_ping_show(real)
	return true


# 延迟：每 0.5 秒刷新；绿 <80ms、黄 <150ms、红 ≥150ms；整体半透明
func _ping_show(real: float) -> void:
	ping_t -= real
	if ping_t > 0.0:
		return
	ping_t = 0.5
	if ping_box == null:
		var layer: Node = arena.get("ui")
		if layer == null:
			return
		ping_box = Control.new()
		ping_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ping_box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		ping_box.position = Vector2(-100, 28)
		ping_box.size = Vector2(80, 24)
		ping_box.modulate.a = 0.6
		var dot := Panel.new()
		dot.name = "Dot"
		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(5)
		dot.add_theme_stylebox_override("panel", sb)
		dot.position = Vector2(4, 7)
		dot.size = Vector2(10, 10)
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ping_box.add_child(dot)
		var l := Label.new()
		l.name = "Ms"
		var f: Variant = arena.get("font")
		if f is Font:
			l.add_theme_font_override("font", f)
		l.add_theme_font_size_override("font_size", 16)
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
		l.add_theme_constant_override("outline_size", 4)
		l.position = Vector2(18, 0)
		l.size = Vector2(62, 24)
		ping_box.add_child(l)
		layer.add_child(ping_box)
	var ms: float = float(client.call("ping_ms"))
	var lab: Label = ping_box.get_node("Ms")
	var col: Color = Color(0.4, 0.9, 0.45) if ms < 80.0 else (Color(1.0, 0.82, 0.25) if ms < 150.0 else Color(1.0, 0.4, 0.35))
	if String(client.get("state")) == "reconnecting" or ms <= 0.0:
		lab.text = "--"
		col = Color(0.7, 0.7, 0.75)
	else:
		lab.text = "%dms" % roundi(ms)
	((ping_box.get_node("Dot") as Panel).get_theme_stylebox("panel") as StyleBoxFlat).bg_color = col


# 切后台太久，回来重连时这局已经打完了：按输算（不记逃跑，人是回来了的），提示后回大厅。以前这里会一直卡在“重新连接中”
func _on_gone() -> void:
	if ended:
		return
	ended = true
	var lost: int = ZT_LEAVE.count_loss(String(client.get("hero_model")), mode, 0, bool(info.get("ranked", false)))
	print("PVP_ARENA match gone while away -> count as loss, trophies -%d" % lost)
	arena.call("_say", "你离开太久，这局已经结束，按输算")
	arena.get_tree().create_timer(2.2, true, false, true).timeout.connect(func() -> void:
		if is_instance_valid(arena):
			arena.call("_go", "res://zt_menu.tscn"))


# 服务器 1.2 秒没新画面，或客户端正在重连：显示提示；恢复后淡出
func _net_tip(real: float) -> void:
	var tick: int = int(client.get("last_snap_tick"))
	if tick != snap_seen:
		snap_seen = tick
		snap_quiet = 0.0
	else:
		snap_quiet += real
	var bad: bool = not ended and (String(client.get("state")) == "reconnecting" or snap_quiet > 1.2)
	if bad and net_tip == null:
		net_tip = _make_net_tip()
	if net_tip != null:
		var a: float = net_tip.modulate.a
		net_tip.modulate.a = move_toward(a, 1.0 if bad else 0.0, real * 4.0)
		if not bad and net_tip.modulate.a <= 0.0:
			net_tip.queue_free()
			net_tip = null
		else:
			var ic: Node = net_tip.get_node_or_null("Icon")
			if ic is Control:
				(ic as Control).rotation += real * 4.0


func _make_net_tip() -> Control:
	var layer: Node = arena.get("ui")
	if layer == null:
		return null
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.size = Vector2(380, 64)
	c.position = Vector2(640 - 190, 120)
	c.modulate.a = 0.0
	var bg_t: Texture2D = load("res://scripts/pvp/pvp_menu_link.gd").art("net_reconnect_bar")
	if bg_t != null:
		var bg := TextureRect.new()
		bg.texture = bg_t
		bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg.size = c.size
		c.add_child(bg)
	else:
		var p := Panel.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.06, 0.08, 0.18, 0.88)
		sb.set_corner_radius_all(14)
		sb.border_color = Color(0.02, 0.02, 0.06)
		sb.set_border_width_all(3)
		p.add_theme_stylebox_override("panel", sb)
		p.size = c.size
		c.add_child(p)
	var ic_t: Texture2D = load("res://scripts/pvp/pvp_menu_link.gd").art("signal_wait")
	if ic_t != null:
		var ic := TextureRect.new()
		ic.name = "Icon"
		ic.texture = ic_t
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.size = Vector2(40, 40)
		ic.pivot_offset = Vector2(20, 20)
		ic.position = Vector2(16, 12)
		c.add_child(ic)
	var l := Label.new()
	l.text = "网络不稳，正在重新连接…"
	var f: Variant = arena.get("font")
	if f is Font:
		l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", 24)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 6)
	l.position = Vector2(66, 14)
	l.size = Vector2(300, 36)
	c.add_child(l)
	layer.add_child(c)
	return c


func _me(dt: float) -> void:
	var chef: Dictionary = arena.get("chef")
	if not client.render.has(my_slot):
		return
	var rs: Dictionary = client.render[my_slot]
	var pos: Vector3 = rs["pos"]
	var v: Vector3 = (pos - my_prev) / maxf(dt, 0.0001)
	v.y = 0.0
	my_prev = pos
	my_speed = lerpf(my_speed, v.length(), 1.0 - exp(-dt * 12.0))
	chef["pos"] = pos
	chef["vel"] = v
	chef["hp"] = float(rs["hp"])
	chef["carry"] = int(rs.get("carry", 0))   # 血条下「攻击 +N%  血量 +N%」读它（奶酪争霸身上奶酪越多越强）
	_heal_check(my_slot, float(rs["hp"]), bool(rs["down"]), pos, 1.0)
	chef["ammo"] = float(rs["ammo"])
	chef["energy"] = float(rs["ult"]) * 100.0
	arena.set("lv", int(rs.get("lv", 1)))
	arena.set("xp", float(rs.get("xp", 0.0)))
	var holder: Node3D = chef["node"]
	var anim: AnimationPlayer = chef["anim"]
	var down: bool = bool(rs["down"])
	if mode == "stew" and _stew_vis(my_slot, rs, holder, pos):
		arena.set("joy", Vector2.ZERO)
		return
	if down != bool(was_down.get(my_slot, false)):
		was_down[my_slot] = down
		if down:
			chef["down"] = 3.0
			_die(anim, holder, my_slot)
		else:
			chef["down"] = 0.0
			holder.visible = true
			if anim != null and anim.has_animation("idle"):
				anim.speed_scale = 1.0
				anim.play("idle")
	if down:
		return
	_ensure_alive(holder, anim)
	chef["hid"] = bool(rs.get("hid", false))
	# 出手：本机预测出手的那一步就播（不等服务器）
	var an_n: int = int(rs["atk_n"])
	var un_n: int = int(rs["ult_n"])
	var atk_prog: float = -1.0
	if an_n != int(last_atk.get(my_slot, an_n)):
		chef["state"] = "attack"
		chef["t"] = 0.0
		if anim != null and anim.has_animation("attack"):
			anim.speed_scale = anim.get_animation("attack").length / float(arena.get("ATTACK_TIME"))
			anim.play("attack", 0.03)
		arena.call("_sfx", "swing")
		var yaw: float = float(rs["yaw"])
		if _style(my_slot) != 0:
			pass   # 远程 / 投掷英雄：不挥砍，弹道和投掷物等服务器的 EV_BOLT / EV_HLOB 再画
		elif mode != "soccer" and not replay:
			arena.call("_ground_fx", pos, yaw, R.REACH + 1.0, 0.70, Color(1.0, 0.84, 0.30, 0.72), 0.55)
			# 本机先飞出自己的刀光，服务器的编号到了再对上（回放时刀光照录像里的事件飞，不预先放）
			arena.call("_bolt", pos, yaw, 0, 0.0, {}, true)
			var bl: Array = arena.get("bolts")
			if not bl.is_empty():
				var bo: Dictionary = bl.pop_back()   # 从 arena 的列表里拿出来自己管（arena 不再算刀光）
				my_pending_bolts.append({"node": bo["node"], "pos": pos, "dir": Vector3(sin(yaw), 0, cos(yaw)), "t": 0.0})
		if _style(my_slot) == 0:
			arena.call("_fx_crescent", pos, yaw, 2.7, 0.95, 0.26)
	last_atk[my_slot] = an_n
	if un_n != int(last_ult.get(my_slot, un_n)):
		chef["state"] = "attack"
		chef["t"] = 0.0
		if anim != null and anim.has_animation("attack"):
			anim.play("attack", 0.03)
		arena.call("_ult_fx", pos, R.ULT_RADIUS)
		arena.call("_sfx", "boom")
	last_ult[my_slot] = un_n
	if String(chef.get("state", "idle")) == "attack":
		chef["t"] = float(chef["t"]) + dt
		atk_prog = float(chef["t"]) / 0.36
		if float(chef["t"]) >= 0.36:
			chef["state"] = "idle"
			atk_prog = -1.0
	var stride_proxy: Dictionary = {"anim": anim, "inst": chef["inst"], "stride": {}}
	if String(chef.get("state", "idle")) != "attack":
		arena.call("_bot_anim", stride_proxy, "walk" if my_speed > 0.9 else "idle", my_speed)
	chef["yaw"] = float(rs["yaw"])
	chef["yaw_show"] = lerp_angle(float(chef.get("yaw_show", chef["yaw"])), float(chef["yaw"]), 1.0 - exp(-dt * 13.0))
	holder.position = pos
	arena.call("_lively", chef, chef["turn"], dt, my_speed, float(chef["yaw_show"]), atk_prog)
	var dust: CPUParticles3D = arena.get("dust")
	if dust != null:
		dust.emitting = my_speed > 2.2
	if mode == "guard" and not replay:
		arena.call("_pad_check")


func _die(anim: AnimationPlayer, holder: Node3D, s: int) -> void:
	if anim != null and anim.has_animation("die"):
		anim.speed_scale = anim.get_animation("die").length / 1.05
		anim.play("die", 0.05)
		var tw := holder.create_tween()
		tw.tween_interval(1.1)
		# 1.1 秒后藏起来——但这期间如果已经复活（重连后快照来回跳会这样），就不能再藏（用户真机：重连后自己的人物消失，直到被打死复活才出现）
		tw.tween_callback(func():
			if bool(was_down.get(s, false)):
				holder.visible = false)
	else:
		holder.visible = false
	arena.call("_burst", holder.position + Vector3(0, 0.8, 0), Color(1, 1, 1), 20, 6.0)


# 活着的人一定要看得见、不能停在倒地动作上（重连、切后台回来后的保险）
func _ensure_alive(holder: Node3D, anim: AnimationPlayer) -> void:
	if not holder.visible:
		holder.visible = true
	if anim != null and anim.assigned_animation == "die" and anim.has_animation("idle"):
		anim.speed_scale = 1.0
		anim.play("idle", 0.1)


func _others(dt: float) -> void:
	var bot_hp: float = float(arena.get("BOT_HP"))
	for s in slot_bot:
		var b: Dictionary = slot_bot[s]
		if not client.render.has(s):
			continue
		var rs: Dictionary = client.render[s]
		var node: Node3D = b["node"]
		var pos: Vector3 = rs["pos"]
		var spd: float = ((pos - (b["pos"] as Vector3)) / maxf(dt, 0.0001)).length()
		b["v"] = lerpf(float(b.get("v", 0.0)), spd, 1.0 - exp(-dt * 10.0))
		b["pos"] = pos
		b["hp"] = float(rs["hp"]) * bot_hp / R.HP_MAX
		_heal_check(s, float(rs["hp"]), bool(rs["down"]), pos, 1.72)
		b["lv"] = int(rs.get("lv", 1))
		b["carry"] = int(rs["carry"])
		b["k"] = int(rs["kos"])
		b["d"] = int(rs["deaths"])
		if swap_on:
			b["team"] = _local_team(s)   # 换身汤：换身中队伍互换（头顶血条、脚下圈颜色跟着变）
		var down: bool = bool(rs["down"])
		if mode == "stew" and _stew_vis(s, rs, node, pos):
			continue
		if down != bool(was_down.get(s, false)):
			was_down[s] = down
			if down:
				b["down"] = 3.0
				_die(b["anim"], node, s)
			else:
				b["down"] = 0.0
				b["safe"] = 0.0
				node.visible = true
				node.scale = Vector3.ONE
				arena.call("_bot_anim", b, "idle", 0.0)
		if down:
			continue
		_ensure_alive(node, b["anim"])
		# 草丛隐身（服务器算好下发）：对手藏进草里就看不见，头顶血条 zt_arena 按 b["hid"] 不画
		b["hid"] = bool(rs.get("hid", false))
		if int(b["team"]) == 1 and bool(b["hid"]):
			node.visible = false
		b["down"] = 0.0
		node.position = pos
		b["yaw"] = float(rs["yaw"])
		b["yaw_show"] = lerp_angle(float(b.get("yaw_show", b["yaw"])), float(b["yaw"]), 1.0 - exp(-dt * 13.0))
		var an_n: int = int(rs["atk_n"])
		if an_n != int(last_atk.get(s, an_n)):
			b["atk_t"] = float(arena.get("ATTACK_TIME"))
			arena.call("_bot_anim", b, "attack", 0.0)
			if mode != "soccer" and _style(s) == 0:
				arena.call("_fx_crescent", pos, float(b["yaw"]), 2.7, 0.95, 0.26)
		last_atk[s] = an_n
		var un_n: int = int(rs["ult_n"])
		if un_n != int(last_ult.get(s, un_n)):
			arena.call("_ult_fx", pos, R.ULT_RADIUS)
		last_ult[s] = un_n
		b["atk_t"] = maxf(0.0, float(b.get("atk_t", 0.0)) - dt)
		var at: float = float(arena.get("ATTACK_TIME"))
		arena.call("_lively", b, b["turn"], dt, float(b["v"]), float(b["yaw_show"]), (1.0 - float(b["atk_t"]) / at) if float(b["atk_t"]) > 0.0 else -1.0)
		if float(b["atk_t"]) <= 0.0:
			arena.call("_bot_anim", b, "walk" if float(b["v"]) > 0.8 else "idle", float(b["v"]))


func _rats(dt: float) -> void:
	var rats: Array = arena.get("rats")
	for id in client.rats_r:
		var rs: Dictionary = client.rats_r[id]
		if not rat_map.has(id):
			arena.call("_spawn_rat", rs["pos"], 100.0, 3.0)
			var r: Dictionary = rats[rats.size() - 1]
			r["nid"] = id
			rat_map[id] = r
			if replay and int(rs.get("evo", -1)) >= 0:
				# 回放：守卫战进化鼠照录像换上它的配件（湿身、锅盖、叠罗汉…）
				var ek: String = String(client.call("evo_name", int(rs["evo"])))
				if ek != "":
					r["evo"] = ek
					load("res://scripts/zt_rat_evo.gd").dress(r["inst"], ek)
		var r2: Dictionary = rat_map[id]
		var pos: Vector3 = rs["pos"]
		var spd: float = Vector2(pos.x - (r2["pos"] as Vector3).x, pos.z - (r2["pos"] as Vector3).z).length() / maxf(dt, 0.0001)
		r2["v_show"] = lerpf(float(r2.get("v_show", spd)), spd, 1.0 - exp(-dt * 10.0))
		r2["pos"] = pos
		r2["yaw"] = float(rs["yaw"])
		r2["hp"] = float(rs["hp"]) * float(r2["max"])
		(r2["node"] as Node3D).position = pos
		if rs.has("vis"):
			(r2["node"] as Node3D).visible = bool(rs["vis"])   # 回放：钻地鼠在地下时看不见
		(r2["turn"] as Node3D).rotation = Vector3(0.0, float(rs["yaw"]), 0.0)
		var an: AnimationPlayer = r2["anim"]
		if an != null:
			var cur: String = String(an.current_animation)
			if cur != "attack" and cur != "die":
				var want: String = "walk" if float(r2["v_show"]) > 0.35 else "idle"
				if an.has_animation(want) and cur != want:
					an.play(want, 0.2)
		_rat_badge(r2, int(rs["carry"]))
	# 服务器上已经没有的老鼠（被打死、叼着奶酪跑掉、钻进奶酪台）
	for id in rat_map.keys():
		if not client.rats_r.has(id):
			_rat_remove(id, false)


func _rat_badge(r: Dictionary, n: int) -> void:
	if int(r.get("carry_show", 0)) == n:
		return
	r["carry_show"] = n
	var old: Node = (r["node"] as Node3D).get_node_or_null("carry_badge")
	if old != null:
		old.queue_free()
	if n > 0:
		var badge := Node3D.new()
		badge.name = "carry_badge"
		badge.position.y = 2.4
		(r["node"] as Node3D).add_child(badge)
		arena.call("_cheese_mesh", badge, 0.5)


func _rat_remove(id: int, killed: bool) -> void:
	if not rat_map.has(id):
		return
	var r: Dictionary = rat_map[id]
	rat_map.erase(id)
	(arena.get("rats") as Array).erase(r)
	var node: Node3D = r["node"]
	if not is_instance_valid(node):
		return
	if killed:
		var an: AnimationPlayer = r["anim"]
		arena.call("_burst", node.position + Vector3(0, 0.6, 0), Color(1.0, 0.9, 0.6), 12, 5.0)
		if an != null and an.has_animation("die"):
			an.play("die", 0.05)
			var tw := node.create_tween()
			tw.tween_interval(0.7)
			tw.tween_property(node, "scale", Vector3(0.01, 0.01, 0.01), 0.18)
			tw.tween_callback(node.queue_free)
			return
	node.queue_free()


func _cheeses() -> void:
	var have: Dictionary = {}
	for ch in client.cheeses_r:
		var id: int = int(ch["id"])
		have[id] = true
		if not cheese_map.has(id):
			var from: Vector3 = ch["from"] if float(ch["fly"]) > 0.0 else ch["pos"]
			arena.call("_drop_cheese", from, ch["pos"])
			var cl: Array = arena.get("cheeses")
			cheese_map[id] = cl[cl.size() - 1]
	for id in cheese_map.keys():
		if not have.has(id):
			var c: Dictionary = cheese_map[id]
			cheese_map.erase(id)
			(arena.get("cheeses") as Array).erase(c)
			if is_instance_valid(c["node"]):
				(c["node"] as Node3D).queue_free()
	for c in arena.get("cheeses"):
		if is_instance_valid(c["node"]) and not bool(c["fly"]):
			(c["node"] as Node3D).rotation.y += get_process_delta_time() * 2.0


func _bolts(dt: float) -> void:
	for k in bolt_map.keys():
		var bo: Dictionary = bolt_map[k]
		_move_bolt(bo, dt)
	for bo in my_pending_bolts.duplicate():
		_move_bolt(bo, dt)
		bo["t"] = float(bo["t"]) + dt
		if float(bo["t"]) > 1.5:
			_free_bolt(bo, false)
			my_pending_bolts.erase(bo)


func _move_bolt(bo: Dictionary, dt: float) -> void:
	bo["pos"] = (bo["pos"] as Vector3) + (bo["dir"] as Vector3) * float(bo.get("speed", BOLT_SPEED)) * dt
	if is_instance_valid(bo["node"]):
		(bo["node"] as Node3D).position = (bo["pos"] as Vector3) + Vector3(0, 1.0, 0)


func _free_bolt(bo: Dictionary, spark: bool) -> void:
	if spark:
		arena.call("_fx_parts", "spark", (bo["pos"] as Vector3) + Vector3(0.0, 1.0, 0.0), 5, 6.0, 0.6, 0.2, 0.0, 180.0, 0.0)
	if is_instance_valid(bo["node"]):
		(bo["node"] as Node3D).queue_free()


# 脱战回血：服务器血量涨了（不是复活）就照单机飘绿色 +N（数字换算同单机 _regen）
func _heal_check(s: int, hp: float, down: bool, pos: Vector3, k: float) -> void:
	if down:
		last_hp[s] = -1.0
		return
	var old: float = float(last_hp.get(s, -1.0))
	last_hp[s] = hp
	if old >= 0.0 and hp > old + 1.0:
		arena.call("_pop_heal", pos + Vector3(0, 1.5, 0), "+" + str(int((hp - old) * float(arena.get("HP_SHOW")) * k)))


func _ball(dt: float) -> void:
	var ball: Node3D = arena.get("soccer_ball")
	var bp: Vector3 = client.ball_r
	# 持球人：服务器下发座位号；设成 arena.ball_holder 后白圈、攻击键图标、带球颠球都由单机代码处理
	var hs: int = int(client.world.get("ball_holder", -1))
	var holder: Dictionary = {}
	if hs == my_slot:
		holder = arena.get("chef")
		# 自己带球：球跟着本机预测的位置走，不等服务器（否则球落后半拍）
		var yw: float = float(holder.get("yaw_show", holder.get("yaw", 0.0)))
		var hf := Vector3(sin(yw), 0.0, cos(yw))
		bp = (holder["pos"] as Vector3) + hf * (1.0 + 0.9 * maxf(0.0, -hf.z))
		bp.y = 0.0
	elif hs >= 0 and slot_bot.has(hs):
		holder = slot_bot[hs]
	arena.set("ball_holder", holder)
	var old: Vector3 = arena.get("ball_pos")
	arena.set("ball_pos", bp)
	arena.set("ball_vel", (bp - old) / maxf(dt, 0.0001))
	if ball != null:
		ball.position = bp


func _tower_face(pp: Dictionary, at: Vector3) -> void:
	var t: Variant = pp.get("tower")
	if t is Dictionary and is_instance_valid((t as Dictionary).get("inst")):
		var inst: Node3D = (t as Dictionary)["inst"]
		inst.look_at(Vector3(at.x, inst.global_position.y, at.z), Vector3.UP, true)


func _lob_start(pad: int, kind: int, to: Vector3, dur: float) -> void:
	var pads: Array = arena.get("pads")
	if pad >= pads.size():
		return
	var pp: Dictionary = pads[pad]
	_tower_face(pp, to)
	var node := Node3D.new()
	arena.add_child(node)
	var file: String = "res://assets/zt/fx/meatball.glb" if kind == 2 else "res://assets/zt/fx/honey_glob.glb"
	if ResourceLoader.exists(file):
		var m: Node3D = load(file).instantiate()
		node.add_child(m)
		arena.call("_fit", m, 0.6 if kind == 2 else 0.5)
	else:
		var s := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.32 if kind == 2 else 0.26
		sm.height = sm.radius * 2.0
		s.mesh = sm
		s.material_override = arena.call("_mat", Color(0.55, 0.27, 0.16) if kind == 2 else Color(1.0, 0.72, 0.12), 0.25)
		node.add_child(s)
	var from: Vector3 = (pp["pos"] as Vector3) + Vector3(0, 1.6, 0)
	node.position = from
	lob_vis.append({"node": node, "kind": kind, "from": from, "to": to, "t": 0.0, "dur": maxf(0.1, dur), "apex": 3.2 if kind == 1 else 4.6})
	arena.call("_sfx_k", "impactWood_heavy" if kind == 2 else "impactSoft_medium", -12.0 if kind == 2 else -14.0)


# ---------------- 别人的英雄外观（服务器在匹配成功时下发每个座位的英雄编号 / 捏角色零件） ----------------

func _apply_looks() -> void:
	var looks: Array = info.get("looks", [])
	if looks.is_empty():
		return   # 旧服务器：照旧用场景自带的人机模型
	for s in slot_bot:
		if int(s) < looks.size():
			_swap_model(slot_bot[s], _look_def(looks[int(s)], String(slot_bot[s].get("name", ""))))
			print("PVP_LOOK slot=%d hero=%s model=%s" % [int(s), String(looks[int(s)].get("hero", "")), String((slot_bot[s].get("hero", {}) as Dictionary).get("model", "默认主厨"))])


# 英雄编号 -> hero.json 内容；捏角色用零件还原；空 / 不认识（比如机甲主厨）= {} 用默认主厨
func _look_def(lk: Dictionary, nm: String) -> Dictionary:
	var hid: String = String(lk.get("hero", ""))
	if hid == "cc_player":
		var cc: Dictionary = (lk.get("cc", {}) as Dictionary).duplicate()
		if cc.is_empty():
			return {}
		var ccs: GDScript = load("res://scripts/zt_cc.gd")
		# 对面是旧版本包：还是人头 / 收起的零件，照本机存档的换法换成果冻头（不按本机解锁情况改别人的套装）
		var base: Dictionary = ccs.default_cfg()
		for k in ccs.CFG_KEYS:
			if ccs.JELLY_HIDE.has(String(cc.get(k, ""))):
				cc[k] = base[k]
		if ccs.dessert_row(String(cc.get("head", ""))).is_empty():
			cc["head"] = base["head"]
		cc["face"] = "none"
		if not ccs.hat_ok(String(cc.get("head", "")), String(cc.get("hat", "none"))):
			cc["hat"] = "none"
		return ccs.make_def(cc, nm)
	if hid == "":
		return {}
	for hp in (arena.get_script() as Script).get_script_constant_map().get("HERO_DEFS", []):
		var d: Dictionary = ZtHero.load_def(String(hp))
		if String(d.get("id", "")) == hid:
			return d
	return {}


# 换掉人物模型（照 zt_arena._make_bot 的做法：归一化身高、动作循环、步幅）
func _swap_model(b: Dictionary, def: Dictionary) -> void:
	var turn: Node3D = b.get("turn")
	if turn == null:
		return
	var inst: Node3D = ZtHero.spawn(def) if not def.is_empty() else null
	ZtHero.battle_head(inst, def)   # 甜品大头英雄：战斗里头缩小，和他自己屏幕上一样
	if inst == null:
		def = {}
		var consts: Dictionary = (arena.get_script() as Script).get_script_constant_map()
		var path: String = String(consts.get("A", "res://assets/zt/")) + String(consts.get("HERO_V5", "hero_chef_v5.glb"))
		if not ResourceLoader.exists(path):
			return
		inst = (load(path) as PackedScene).instantiate()
		arena.call("_polish_pbr", inst, 0.94, 0.0, 0.70)
	var old: Variant = b.get("inst")
	if old is Node3D and is_instance_valid(old):
		(old as Node3D).queue_free()
	turn.add_child(inst)
	arena.call("_fit", inst, float(arena.call("_hero_h")) * 0.94 * float(def.get("fit_k", 1.0)))
	var an: AnimationPlayer = inst.find_child("AnimationPlayer", true, false)
	if an != null:
		for nm in an.get_animation_list():
			an.get_animation(nm).loop_mode = Animation.LOOP_LINEAR if (nm == "walk" or nm == "idle" or nm == "run") else Animation.LOOP_NONE
		arena.call("_ensure_idle", an)
		if an.has_animation("idle"):
			an.play("idle")
	b["inst"] = inst
	b["anim"] = an
	b["hero"] = def
	b["stride"] = arena.call("_measure_stride", inst, an)


# 这个座位的英雄打法（服务器在匹配成功时下发；旧服务器没有 = 近战）。足球里都按近战
func _kit(s: int) -> Dictionary:
	var ks: Array = info.get("kits", [])
	if mode == "soccer" or s < 0 or s >= ks.size():
		return {"style": 0}
	return ks[s]


func _style(s: int) -> int:
	return int(_kit(s).get("style", 0))


# 远程英雄的弹体模型（照单机 _hero_shot：卡通着色、按 1 米归一再乘 size_m）
func _kit_node(kt: Dictionary) -> Node3D:
	var mdl: String = String(kt.get("model", ""))
	if mdl == "" or not ResourceLoader.exists(mdl):
		return null
	var node: Node3D = (load(mdl) as PackedScene).instantiate()
	arena.add_child(node)
	load("res://assets/zt/heroes/zt_hero.gd").apply_toon(node, {})
	arena.call("_fit", node, 1.0)
	node.scale *= float(kt.get("size", 0.6))
	return node


func _lob_from(d: Dictionary) -> void:
	# 和 zt_arena._hero_lob 同一个投掷物模型、同样的高抛
	var node := Node3D.new()
	arena.add_child(node)
	var mdl: String = String(d.get("model", ""))
	if mdl != "" and ResourceLoader.exists(mdl):
		var m: Node3D = (load(mdl) as PackedScene).instantiate()
		node.add_child(m)
		load("res://assets/zt/heroes/zt_hero.gd").apply_toon(m, {})
		if d.has("fit"):
			arena.call("_fit", m, float(d["fit"]))   # 联机投掷：和单机 _hero_lob 一样按 size_m 定大小
		else:
			m.scale = Vector3.ONE * float(d.get("scale", 1.0))
	node.position = d["from"]
	arena.call("_sfx", "swing")
	lob_vis.append({"node": node, "kind": 3, "from": d["from"], "to": d["to"], "t": 0.0, "dur": maxf(0.1, float(d["dur"])), "apex": float(d.get("apex", 3.6)), "blast": float(d.get("blast", 1.8))})


func _tower_fx(dt: float) -> void:
	for s in lob_vis.duplicate():
		s["t"] = float(s["t"]) + dt
		var u: float = clampf(float(s["t"]) / float(s["dur"]), 0.0, 1.0)
		var node: Node3D = s["node"]
		if is_instance_valid(node):
			node.position = (s["from"] as Vector3).lerp((s["to"] as Vector3) + Vector3(0, 0.3, 0), u) + Vector3(0, 4.0 * float(s["apex"]) * u * (1.0 - u) * 0.5, 0)
			node.rotation.x += dt * 9.0
		if u < 1.0:
			continue
		lob_vis.erase(s)
		if is_instance_valid(node):
			node.queue_free()
		var at: Vector3 = s["to"]
		if int(s["kind"]) == 3:
			var br: float = float(s.get("blast", 1.8))
			arena.call("_fx_parts", "smoke", at + Vector3(0, 0.4, 0), 12, 4.0, 2.0, 0.8, 1.2, 85.0, br * 0.5)
			arena.call("_fx_parts", "spark", at + Vector3(0, 0.6, 0), 12, 9.0, 0.6, 0.35, -4.0, 80.0, 0.2)
			arena.call("_hit_star", at + Vector3(0, 0.6, 0), 2.6)
			arena.call("_sfx_k", "impactWood_heavy", -12.0)
		elif int(s["kind"]) == 1:
			var pools: Array = arena.get("pools")
			var n0: int = pools.size()
			arena.call("_honey_pool", at, 1.7, 3.5, 0.0)
			if pools.size() > n0:
				var pl: Dictionary = pools.pop_back()   # 单机的 _pools 联机时不跑，这里自己管消失
				pool_vis.append([pl["node"], 3.5])
			arena.call("_sfx_k", "impactSoft_heavy", -10.0)
		else:
			arena.call("_fx_parts", "smoke", at + Vector3(0, 0.4, 0), 14, 4.5, 2.2, 0.9, 1.2, 85.0, 1.0)
			arena.call("_fx_parts", "crumb", at + Vector3(0, 0.5, 0), 16, 8.0, 0.55, 0.8, -14.0, 70.0, 0.3)
			arena.call("_fx_parts", "spark", at + Vector3(0, 0.6, 0), 12, 9.0, 0.6, 0.35, -4.0, 80.0, 0.2)
			arena.call("_hit_star", at + Vector3(0, 0.6, 0), 3.2)
			arena.call("_wave_ring", at, Color(1.0, 0.62, 0.30), 2.0)
			arena.set("shake", maxf(float(arena.get("shake")), 0.10))
			arena.call("_sfx", "boom")
	for pv in pool_vis.duplicate():
		pv[1] = float(pv[1]) - dt
		if float(pv[1]) <= 0.0:
			pool_vis.erase(pv)
			var pn: Node3D = pv[0]
			if is_instance_valid(pn):
				var tw := pn.create_tween()
				tw.tween_property(pn, "scale", Vector3.ONE * 0.2, 0.3)
				tw.tween_callback(pn.queue_free)
	burn_tick -= dt
	var puff: bool = burn_tick <= 0.0
	if puff:
		burn_tick = 0.5
	for rid in burn_vis.keys():
		burn_vis[rid] = float(burn_vis[rid]) - dt
		if float(burn_vis[rid]) <= 0.0 or not rat_map.has(rid):
			burn_vis.erase(rid)
		elif puff:
			arena.call("_fx_parts", "flame", (rat_map[rid]["pos"] as Vector3) + Vector3(0, 0.7, 0), 3, 1.2, 0.55, 0.45, 2.5, 30.0, 0.25)


func _turrets() -> void:
	var pads: Array = arena.get("pads")
	var want: Dictionary = {}
	for t in client.turrets_r:
		want[int(t["pad"])] = t
	for i in pads.size():
		var p: Dictionary = pads[i]
		if want.has(i) and p["tower"] == null:
			var gold: int = arena.get("gold")
			arena.set("gold", 99999)
			arena.set("build_pad", i)
			arena.call("_build", ["chili", "honey", "meat"][clampi(int(want[i]["kind"]), 0, 2)])
			arena.set("build_pad", -1)
			arena.set("gold", gold)
			turret_seen[i] = 1
		elif not want.has(i) and p["tower"] != null:
			var t0: Dictionary = p["tower"]
			if is_instance_valid(t0["inst"]):
				(t0["inst"] as Node3D).queue_free()
			p["tower"] = null
		if want.has(i) and p["tower"] != null:
			turret_seen[i] = int(want[i]["lv"])
			for _k in 4:   # 最多补 4 次，防止单机升级函数拒绝时死循环
				if int((p["tower"] as Dictionary).get("lv", 1)) >= int(want[i]["lv"]):
					break
				var gold2: int = arena.get("gold")
				arena.set("gold", 99999)
				arena.set("up_pad", i)
				arena.call("_upgrade_tower")
				arena.set("gold", gold2)


func _hud_values(w: Dictionary) -> void:
	var score: Array = w.get("score", [0, 0])
	match mode:
		"cheese":
			arena.set("held", int(score[my_team]))
			arena.set("held_e", int(score[1 - my_team]))
			var ht: int = int(w["hold_team"])
			arena.set("count_t", float(w["hold_left"]) if ht == my_team else -1.0)
			arena.set("count_e", float(w["hold_left"]) if ht >= 0 and ht != my_team else -1.0)
			arena.set("match_t", float(w["time"]))
			arena.set("safe_r", float(w["safe_r"]))
			var fm: ShaderMaterial = arena.get("fog_mat")
			if fm != null:
				fm.set_shader_parameter("safe", float(w["safe_r"]))
		"stew", "brew":
			arena.set("held", int(score[my_team]))
			arena.set("held_e", int(score[1 - my_team]))
			arena.set("count_t", -1.0)
			arena.set("count_e", -1.0)
			arena.set("match_t", float(w["time"]))
			var st: Variant = arena.get("stew") if mode == "stew" else arena.get("brew")
			if st != null:
				st.overtime = bool(w.get("overtime", false))
		"soccer":
			arena.set("score_p", int(score[my_team]))
			arena.set("score_e", int(score[1 - my_team]))
			arena.set("soccer_t", float(w["time"]))
		"guard":
			arena.set("wave", int(w["wave"]))
			arena.set("waves_n", int(w["waves_n"]))
			arena.set("lives", int(w["lives"]))
			arena.set("lives_max", maxi(1, int(w["lives_max"])))
			arena.set("gold", int(w["gold"]))
			arena.set("to_spawn", 0)
	if int(w["phase"]) < 2:
		# 等人加载、开局倒数：主角不动（服务器也不动）
		arena.set("joy", arena.get("joy"))


# ---------------- 事件（服务器确认的命中、击倒、进球、结束…） ----------------

func _pos_of(s: int) -> Vector3:
	if s == my_slot:
		return arena.get("chef")["pos"]
	if slot_bot.has(s):
		return slot_bot[s]["pos"]
	return Vector3.ZERO


func _on_event(kind: int, d: Dictionary) -> void:
	if arena == null or not is_instance_valid(arena):
		return
	match kind:
		W.EV_HIT:
			var by: int = int(d["by"])
			var at: Vector3 = d["pos"]
			var dmg: float = float(d["dmg"])
			# 结算页“伤害”：联机时单机那套记账不跑，按服务器的命中事件累计（用户 iPhone 录屏里全是“伤害 0”）
			if by == my_slot:
				arena.set("me_dmg", float(arena.get("me_dmg")) + dmg)
			elif slot_bot.has(by):
				slot_bot[by]["dmg"] = float(slot_bot[by].get("dmg", 0.0)) + dmg
			if bool(d["rat"]):
				var rid: int = int(d["id"])
				arena.call("_hit_star", at + Vector3(0, 0.8, 0), 1.3 if by == my_slot else 0.9)
				if by == my_slot:
					arena.call("_pop_dmg", at + Vector3(0, 1.3, 0), "-" + str(int(dmg * float(arena.get("HP_SHOW")))))
					arena.call("_sfx", "hit")
					_hitstop()
				if rat_map.has(rid):
					_flash((rat_map[rid] as Dictionary)["inst"])
			else:
				var v: int = int(d["id"])
				if v == my_slot:
					arena.set("shake", maxf(float(arena.get("shake")), 0.18))
					arena.call("_pop", at + Vector3(0, 1.6, 0), "-" + str(int(dmg * float(arena.get("HP_SHOW")))), Color(1.0, 0.4, 0.35), false)
					_flash(arena.get("chef")["inst"])
				else:
					if by == my_slot:
						arena.call("_pop_dmg", at + Vector3(0, 1.6, 0), "-" + str(int(dmg * float(arena.get("HP_SHOW")))))
						arena.call("_hit_star", at + Vector3(0.0, 1.0, 0.0), 1.7 if dmg < 60.0 else 2.2)
						arena.call("_fx_parts", "spark", at + Vector3(0.0, 1.0, 0.0), 7, 9.0, 0.9, 0.22, 0.0, 180.0, 0.0)
						arena.call("_sfx", "hit")
						_hitstop()
					else:
						arena.call("_hit_star", at + Vector3(0.0, 1.0, 0.0), 1.1)
					if slot_bot.has(v):
						_flash(slot_bot[v]["inst"])
		W.EV_KO:
			var vs: int = int(d["slot"])
			if int(d["by"]) == my_slot and vs != my_slot:
				arena.call("_ko_badge", _pos_of(vs) + Vector3(0, 1.6, 0))
				arena.set("me_k", int(arena.get("me_k")) + 1)
			if vs == my_slot:
				arena.set("me_d", int(arena.get("me_d")) + 1)
				arena.call("_say", "被放倒了，3 秒后回场")
		W.EV_RATDIE:
			_rat_remove(int(d["id"]), true)
			arena.set("kills", int(arena.get("kills")) + 1)
		W.EV_RATGONE:
			_rat_remove(int(d["id"]), false)
		W.EV_RATBITE:
			var rid4: int = int(d["id"])
			if rat_map.has(rid4):
				var rr: Dictionary = rat_map[rid4]
				arena.call("_rat_bite_anim", rr)
				if bool(d["chew"]):
					arena.set("lives", int(d["lives"]))
					arena.set("shake", maxf(float(arena.get("shake")), 0.06))
					arena.call("_pop", (rr["pos"] as Vector3) + Vector3(0, 0.6, 0), "-1", Color(1.0, 0.35, 0.3), false)
					var ccv: Vector3 = arena.call("_cheese_center")
					arena.call("_fx_parts", "crumb", ccv.lerp(rr["pos"], 0.35) + Vector3(0, 0.6, 0), 3, 3.0, 0.35, 0.4, -12.0, 60.0, 0.1)
		W.EV_LEAK:
			_rat_remove(int(d["id"]), false)
			arena.set("shake", 0.2)
			arena.call("_pop", arena.call("_cell_pos", arena.get("goals")[0]) if not (arena.get("goals") as Array).is_empty() else Vector3.ZERO, "-1", Color(1.0, 0.35, 0.3), true)
		W.EV_PICK:
			var cid: int = int(d["id"])
			if int(d["slot"]) == my_slot:
				var cp: Vector3 = arena.get("chef")["pos"]
				arena.call("_sfx", "coin")
				arena.call("_pop", cp, "+1", Color(1.0, 0.9, 0.3), false)
				arena.call("_fx_parts", "crumb", cp + Vector3(0.0, 1.0, 0.0), 5, 4.5, 0.4, 0.5, -12.0, 50.0, 0.0)
				arena.call("_wave_ring", cp, Color(1.0, 0.9, 0.35), 1.4)
			if cheese_map.has(cid):
				var c: Dictionary = cheese_map[cid]
				cheese_map.erase(cid)
				(arena.get("cheeses") as Array).erase(c)
				if is_instance_valid(c["node"]):
					(c["node"] as Node3D).queue_free()
		W.EV_CRATE:
			_break_crate(d["cell"], true)
		W.EV_KICK:
			arena.call("_burst", (arena.get("ball_pos") as Vector3) + Vector3(0, 0.6, 0), Color(1.0, 0.85, 0.2), 10, 5.0)
			arena.call("_sfx", "hit")
		W.EV_GOAL:
			# 和单机一样的进球演出（战斗线程 1a7d9d9 的 _goal_show）：两边都有，进球方欢呼、丢球方低头，
			# 镜头看球门停 1.9 秒（服务器同时停顿 2 秒、把所有人放回开球位），最后一球直接结算不停顿
			var sc: int = int(d["team"])
			var lim: float = R.half_w(client.lay) - 0.4
			var bp: Vector3 = arena.get("ball_pos")
			var gp := Vector3(lim if sc == 0 else -lim, 1.0, clampf(bp.z, -2.4, 2.4))
			var fin: bool = overtime or maxi(int(d["a"]), int(d["b"])) >= 2
			if arena.has_method("_goal_show"):
				arena.call("_goal_show", 0 if sc == my_team else 1, gp, not fin)
			else:
				arena.call("_big_banner", "GOAL!!", Color(1.0, 0.78, 0.16), 104.0, 112)
		W.EV_OVERTIME:
			overtime = true
			arena.call("_say", "加时赛！" if mode == "cheese" else ("平分！加时：下一道菜定胜负" if mode == "brew" else "加时赛：下一球定胜负！"))
		W.EV_WAVE:
			if int(d["wave"]) > 1:
				arena.call("_say", "第 %d 波来了！" % int(d["wave"]))
		W.EV_BOLT:
			var id: int = int(d["id"])
			var yaw: float = float(d["yaw"])
			var dir := Vector3(sin(yaw), 0, cos(yaw))
			if int(d["slot"]) == my_slot and not my_pending_bolts.is_empty():
				# 自己的刀光本机已经放出去了：对上编号，不再重复放
				var mine2: Dictionary = my_pending_bolts.pop_front()
				bolt_map[id] = mine2
				return
			var kt: Dictionary = _kit(int(d["slot"]))
			if int(kt.get("style", 0)) == 1:
				# 远程英雄：画它自己的弹道模型（和单机 _hero_shot 一样大小），按它的弹速飞
				var hn: Node3D = _kit_node(kt)
				if hn != null:
					hn.position = (d["pos"] as Vector3) + Vector3(0, 1.0, 0)
					hn.rotation.y = yaw
					arena.call("_sfx", "swing")
					var spd: float = float(kt.get("speed", BOLT_SPEED))
					var ahead2: float = clampf(float(client.ping_ms()) * 0.5 / 1000.0, 0.0, 0.25) * spd
					bolt_map[id] = {"node": hn, "pos": (d["pos"] as Vector3) + dir * ahead2, "dir": dir, "speed": spd}
					return
			arena.call("_bolt", d["pos"], yaw, _local_team(int(d["slot"])), 0.0, {}, false)
			var bl: Array = arena.get("bolts")
			if not bl.is_empty():
				var bo: Dictionary = bl.pop_back()
				# 补上网络延迟里刀光本该飞过的距离
				var ahead: float = clampf(float(client.ping_ms()) * 0.5 / 1000.0, 0.0, 0.25) * BOLT_SPEED
				bolt_map[id] = {"node": bo["node"], "pos": (d["pos"] as Vector3) + dir * ahead, "dir": dir}
		W.EV_BOLTEND:
			var id2: int = int(d["id"])
			if bolt_map.has(id2):
				var bo2: Dictionary = bolt_map[id2]
				bo2["pos"] = d["pos"]
				_free_bolt(bo2, true)
				bolt_map.erase(id2)
		W.EV_SHOT:
			# 辣椒塔喷火（伤害服务器算好了，这里只画：喷火粒子、地上橙色扇形、扇形里的老鼠身上着火 2 秒）
			var rid2: int = int(d["id"])
			var pads2: Array = arena.get("pads")
			if rat_map.has(rid2) and int(d["pad"]) < pads2.size():
				var pp: Dictionary = pads2[int(d["pad"])]
				var tp: Vector3 = pp["pos"]
				var dir2: Vector3 = (rat_map[rid2]["pos"] as Vector3) - tp
				dir2.y = 0.0
				dir2 = dir2.normalized() if dir2.length() > 0.01 else Vector3(1, 0, 0)
				var reach2: float = 4.8 + 0.6 * float(int(turret_seen.get(int(d["pad"]), 1)) - 1)
				_tower_face(pp, tp + dir2)
				arena.call("_fx_jet", "flame", tp + Vector3(0, 0.8, 0) + dir2 * 0.5, dir2, reach2, 0.95, 0.55 * 0.7)
				arena.call("_ground_fx", tp, atan2(dir2.x, dir2.z), reach2, 0.55, Color(1.0, 0.45, 0.10, 0.30), 0.30)
				arena.call("_sfx", "swing")
				for rid3 in rat_map:
					var v3: Vector3 = (rat_map[rid3]["pos"] as Vector3) - tp
					v3.y = 0.0
					if v3.length() < reach2 + 0.4 and (v3.length() < 0.8 or v3.normalized().dot(dir2) > cos(0.55)):
						burn_vis[rid3] = 2.0
		W.EV_LOB:
			_lob_start(int(d["pad"]), int(d["kind"]), d["to"], float(d["dur"]))
		W.EV_LEVEL:
			if int(d["slot"]) == my_slot:
				arena.call("_level_up")
		W.EV_AWAY:
			var nm: String = String((info.get("names", []) as Array)[int(d["slot"])]) if int(d["slot"]) < (info.get("names", []) as Array).size() else "队友"
			arena.call("_say", ("%s 掉线了，AI 先替他打" % nm) if bool(d["away"]) else ("%s 回来了" % nm))
		W.EV_STEW:
			_stew_event(d)
		W.EV_BREW:
			var br: Variant = arena.get("brew")
			if br != null:
				br.net_ev(d, Callable(self, "_brew_unit"), Callable(self, "_brew_team"), Callable(self, "_slot_name"), my_slot)
		W.EV_KING:
			_king_event(d)
		W.EV_SWAP:
			if arena.get("swap") != null:
				arena.get("swap").net_event(d, _swap_units())
		W.EV_HLOB:
			# 英雄投掷（服务器算落点和伤害，这里画高抛和落地爆炸）
			var kh: Dictionary = _kit(int(d["slot"]))
			_lob_from({"model": String(kh.get("model", "")), "fit": float(kh.get("size", 0.5)), "from": (d["from"] as Vector3) + Vector3(0, 1.2, 0), "to": d["to"], "dur": float(d["dur"]),
				"apex": float(kh.get("apex", 3.6)), "blast": float(kh.get("blast", 1.8))})
		W.EV_END:
			if not replay:
				_end(d)
		101:
			# 回放：英雄的投掷物（单机局才有；只画飞行和落地，伤害已经在录像的血量里）
			_lob_from(d)


# ---------------- 把对手下锅（服务器 pvp_stew.gd 算规则，这里只画） ----------------

# 这个座位是汤圆 / 被扛着：藏起人物，显示汤圆壳（被扛着就举在扛人的人头顶上）。返回 true 表示这一帧不用再摆人物
func _stew_vis(s: int, rs: Dictionary, holder: Node3D, pos: Vector3) -> bool:
	var on: bool = bool(rs.get("dump_on", false)) or bool(rs.get("carried", false))
	var sh: Node3D = stew_shells.get(s) as Node3D if stew_shells.has(s) else null
	if sh != null and not is_instance_valid(sh):
		sh = null
		stew_shells.erase(s)
	var stew: Variant = arena.get("stew")
	if not on:
		if sh != null:
			sh.queue_free()
			stew_shells.erase(s)
		if stew != null:
			stew.net_bars.erase(s)
		return false
	if sh == null and stew != null:
		sh = stew._shell(pos)
		stew_shells[s] = sh
	holder.visible = false
	holder.position = pos
	var clock: float = float(arena.get("clock"))
	if sh != null:
		if bool(rs.get("carried", false)):
			sh.position = pos + Vector3(0, float(arena.call("_hero_h")) * 0.72 + sin(clock * 18.0) * 0.06, 0)
			stew.wobble(sh, true, clock)
			# 挣扎进度（服务器下发的挣扎次数）：涨了就让汤圆扭一下（别人挣扎也看得出来），头顶画挣扎条
			var esc: int = int(rs.get("esc", 0))
			var old: Dictionary = stew.net_bars.get(s, {})
			if s != my_slot and esc > int(old.get("n", 0)):
				stew.punch(sh)
			stew.net_bars[s] = {"sh": sh, "f": clampf(float(esc) / float(STEW_K.ESC_TAPS), 0.0, 1.0), "me": s == my_slot, "n": esc}
		else:
			sh.position = sh.position.lerp(pos, 0.35)
			stew.wobble(sh, false, clock + float(s) * 0.7)
			stew.net_bars.erase(s)
	return true


# 换身汤：我现在开的是哪个座位的身体（没换身 = 自己）
func _ctl_slot() -> int:
	var mt: Variant = client.get("swap_mate")
	return int(mt) if mt != null and int(mt) >= 0 else my_slot


func _swap_units() -> Dictionary:
	var u: Dictionary = {my_slot: arena.get("chef")}
	for s in slot_bot:
		u[s] = slot_bot[s]
	return u


# 换身汤：服务器快照里的汤碗、换身 -> 画面（zt_swap.net_frame，和单机同一套画法）
func _swap_frame(w: Dictionary, dt: float) -> void:
	var sw: Variant = arena.get("swap")
	if sw == null or not w.has("swap"):
		return
	var mt: Variant = client.get("swap_mate")
	sw.net_frame(w["swap"], _swap_units(), int(mt) if mt != null else -1, dt)


# 收买鼠王：服务器快照里的鼠王 -> 画面（zt_ratking 的 view_*，单机同一套画法）。队伍换成本机视角（0 = 我方）
func _king_frame(w: Dictionary, dt: float) -> void:
	var kg: Variant = arena.get("king")
	if kg == null or not w.has("king"):
		return
	var k: Dictionary = w["king"]
	var to: Vector3 = k["pos"]
	king_pos = to if king_pos == Vector3.INF or king_pos.distance_to(to) > 4.0 else king_pos.lerp(to, 1.0 - exp(-dt * 14.0))
	kg.pos = king_pos
	var own: int = int(k["owner"])
	var fed: Array = k["fed"]
	kg.fed = [int(fed[my_team]), int(fed[1 - my_team])]
	kg.owner = -1 if own < 0 else (0 if own == my_team else 1)
	kg.view_body(king_pos, float(k["yaw"]), 4.4 if bool(k["mv"]) else 0.0, dt)
	kg.view_tag(int(fed[my_team]), int(fed[1 - my_team]), kg.owner)
	kg.view_button(arena.get("chef"))


func _king_event(d: Dictionary) -> void:
	var kg: Variant = arena.get("king")
	if kg == null:
		return
	var k: int = int(d["k"])
	var a: int = int(d["a"])
	var b: int = int(d["b"])
	match k:
		0:
			kg.view_feed(_pos_of(a), 0 if b == my_team else 1)
			if a == my_slot:
				arena.call("_sfx", "coin")
		1:
			var now_l: int = 0 if a == my_team else 1
			var was_l: int = -1 if b == 255 else (0 if b == my_team else 1)
			kg.view_flip(now_l, was_l, true)
		2:
			kg.view_bite(_pos_of(a))


# 大锅换规则：座位 -> 场景里的人；服务器队伍 -> 本机队伍（自己队 = 0）
func _brew_unit(s: int) -> Dictionary:
	if s == my_slot:
		return arena.get("chef")
	return slot_bot.get(s, {})


func _brew_team(t: int) -> int:
	return 0 if t == my_team else 1


func _slot_name(s: int) -> String:
	if s == my_slot:
		return "你"
	var nl: Array = info.get("names", [])
	return String(nl[s]) if s >= 0 and s < nl.size() else "?"


func _stew_event(d: Dictionary) -> void:
	var k: int = int(d["k"])
	var a: int = int(d["a"])
	var b: int = int(d["b"]) if int(d["b"]) != 255 else -1
	var at: Vector3 = d["pos"]
	match k:
		0:
			arena.call("_fx_parts", "smoke", at + Vector3(0, 0.6, 0), 6, 3.0, 1.1, 0.45, 1.0, 180.0, 0.3)
			arena.call("_pop", at + Vector3(0, 2.0, 0), "变成汤圆了！", Color(1.0, 0.95, 0.85), true)
			arena.call("_sfx", "boom")
			if a == my_slot:
				arena.call("_say", "你被打成汤圆了！5 秒内被扛走就会被下锅，狂点屏幕挣脱")
		1:
			arena.call("_pop", at + Vector3(0, 2.6, 0), "扛起来了！", Color(1.0, 0.9, 0.4), true)
			if b == my_slot:
				arena.call("_say", "你被扛走了！狂点屏幕挣脱")
		2:
			arena.call("_pop", at + Vector3(0, 2.2, 0), "挣脱了！", Color(0.6, 1.0, 0.6), true)
		3:
			arena.call("_pop", at + Vector3(0, 2.0, 0), "掉下来了！", Color(1.0, 0.86, 0.3), true)
		4:
			var stew: Variant = arena.get("stew")
			var team: int = _local_team(a)
			if stew != null and b >= 0:
				var sh: Variant = stew_shells.get(b)
				stew_shells.erase(b)
				stew.cook_fx(sh, (stew.pots as Array)[_team_of(a)] if (stew.pots as Array).size() > _team_of(a) else {"pos": at, "node": null})
			arena.call("_pop", at + Vector3(0, 3.0, 0), "下锅！+1", Color(1.0, 0.86, 0.3) if team == 0 else Color(1.0, 0.5, 0.45), true)
			arena.call("_say", "%s 把 %s 下锅了！" % [_slot_name(a), _slot_name(b)])
			if a == my_slot:
				arena.set("me_k", int(arena.get("me_k")) + 1)
				arena.set("kills", int(arena.get("kills")) + 1)
				arena.call("_ko_badge", at)
			elif b == my_slot:
				arena.set("me_d", int(arena.get("me_d")) + 1)
		5:
			arena.call("_pop", at + Vector3(0, 2.2, 0), "复活了！", Color(0.6, 1.0, 0.6), true)


func _break_crate(c: Vector2i, fx: bool) -> void:
	var crate_hp: Dictionary = arena.get("crate_hp")
	var blocks: Dictionary = arena.get("blocks")
	if blocks.has(c):
		var node: Node3D = blocks[c]
		if fx:
			arena.call("_burst", (arena.call("_cell_pos", c) as Vector3) + Vector3(0, 0.7, 0), Color(0.85, 0.58, 0.3), 16, 5.0)
		node.queue_free()
		blocks.erase(c)
	crate_hp.erase(c)
	(arena.get("solid") as Dictionary).erase(c)


func _flash(inst: Variant) -> void:
	if inst == null or not is_instance_valid(inst):
		return
	var fm: StandardMaterial3D = arena.get("flash_mat")
	if fm == null:
		fm = StandardMaterial3D.new()
		fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fm.albedo_color = Color(1.0, 0.96, 0.85)
		arena.set("flash_mat", fm)
	var lit: Array = (inst as Node3D).find_children("*", "MeshInstance3D", true, false)
	for mi in lit:
		(mi as MeshInstance3D).material_overlay = fm
	var tw := create_tween()
	tw.tween_interval(0.08)
	tw.tween_callback(func():
		for mi in lit:
			if is_instance_valid(mi):
				(mi as MeshInstance3D).material_overlay = null)


func _hitstop() -> void:
	# 0.035 秒顿帧只在本机画面里做（不影响服务器和别人）
	arena.set("shake", maxf(float(arena.get("shake")), 0.22))


func _end(d: Dictionary) -> void:
	if ended:
		return
	ended = true
	# 把对手下锅：还举在头顶上的汤圆收掉（结算镜头拉近时不顶着汤圆）
	for s in stew_shells.keys():
		if client.render.has(s) and bool(client.render[s].get("carried", false)) and is_instance_valid(stew_shells[s]):
			(stew_shells[s] as Node3D).queue_free()
			stew_shells.erase(s)
	if arena.get("brew") != null:
		arena.get("brew").end_clean()   # 结算镜头拉近时头顶不顶着食材
	var win: int = int(d["winner"])
	var me_won: bool = win == my_team if mode != "guard" else win == 0
	for p in d.get("players", []):
		if int(p["slot"]) == my_slot:
			arena.set("me_k", int(p["kos"]))
			arena.set("me_d", int(p["deaths"]))
		elif slot_bot.has(int(p["slot"])):
			# 结算页其他人的击倒/被击倒也用服务器的数
			slot_bot[int(p["slot"])]["k"] = int(p["kos"])
			slot_bot[int(p["slot"])]["d"] = int(p["deaths"])
	arena.call("_finish", me_won)
