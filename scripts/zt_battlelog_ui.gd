extends Node
# 战绩记录（菜单里的弹窗 "battlelog"）：照荒野乱斗的战斗记录——最近 25 局，新的在上面；每局一张卡：
#   顶条：模式图标、模式名、联机/人机/排位赛、胜负、多久以前、奖杯变化；
#   卡身：左边我方阵容（自己金框）、中间比分和我的击倒/倒地/伤害、右边对手阵容；MVP 头像角上挂奖牌；
#   右边「回放」按钮：进战斗场景重看这一局（scripts/zt_replay.gd、zt_replay_ui.gd）。
# 入口：玩家主页（scripts/zt_rank_ui.gd 自己的主页）「战绩记录」按钮；看完回放回来自动再打开这里。
# 数据只存在这台手机上（user://zt_battles/），见 scripts/zt_replay.gd。

const RP = preload("res://scripts/zt_replay.gd")
const MODE_INFO: Dictionary = {
	"cheese": ["奶酪争霸", "res://assets/zt/ui/hex_cheese.png"],
	"soccer": ["奶酪足球", "res://assets/zt/ui/hex_soccer.png"],
	"guard": ["灶台守卫战", "res://assets/zt/ui/hex_guard.png"]}
const ROW_W: float = 1086.0
const ROW_H: float = 172.0

var m                         # zt_menu.gd
var card: Panel
var body: Control
var portrait: Node


func attach(menu: Node) -> void:
	m = menu
	portrait = load("res://scripts/zt_portrait.gd").new()
	add_child(portrait)
	card = m._popup_root("battlelog", "战绩记录", Vector2(1160, 640))
	for c in card.get_children():
		if c is Label:
			c.set_meta("zl_maxw", 420.0)
			break
	body = Control.new()
	card.add_child(body)
	(m.get("popups")["battlelog"] as Control).z_index = 72
	if Engine.has_meta("zt_open_battlelog"):
		# 从回放退回来：直接回到战绩列表
		Engine.remove_meta("zt_open_battlelog")
		_reopen.call_deferred()


func _reopen() -> void:
	m._open("battlelog")


func owns(name_: String) -> bool:
	return name_ == "battlelog"


func open() -> void:
	m._open("battlelog")


func fill(_name: String) -> void:
	for c in body.get_children():
		body.remove_child(c)
		c.queue_free()
	var list: Array = RP.load_log()
	var note: Label = m._vl("只保存在这台手机上，最多 %d 局" % RP.KEEP, 15, Color(0.75, 0.84, 1.0), 4)
	note.position = Vector2(470, 24)
	note.size = Vector2(560, 26)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	note.set_meta("zl_maxw", 560.0)
	body.add_child(note)
	if list.is_empty():
		var e: Label = m._vl("还没有战绩：打完一局就会记在这里", 26, Color(0.85, 0.9, 1.0), 6)
		e.position = Vector2(40, 280)
		e.size = Vector2(1080, 40)
		e.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		e.set_meta("zl_maxw", 1080.0)
		body.add_child(e)
		return
	var vb: VBoxContainer = m._scroll_list(body, Rect2(30, 76, 1110, 548))
	vb.add_theme_constant_override("separation", 12)
	for i in list.size():
		var row: Control = _row(list[i])
		# 按钮换成图标后没有字：起名字给点击自检用（第 1 行 BattleReplay1 / BattleHL1……）
		var rbn: Node = row.get_meta("rp_btn", null)
		var hbn: Node = row.get_meta("hl_btn", null)
		if rbn != null:
			rbn.name = "BattleReplay%d" % (i + 1)
		if hbn != null:
			hbn.name = "BattleHL%d" % (i + 1)
		vb.add_child(row)
	m._stagger(vb.get_children().slice(0, 4), 0.05)


func _ago(ts: int) -> String:
	var d: int = maxi(0, int(Time.get_unix_time_from_system()) - ts)
	if d < 60:
		return "刚刚"
	if d < 3600:
		return "%d 分钟前" % (d / 60)
	if d < 86400:
		return "%d 小时前" % (d / 3600)
	return "%d 天前" % (d / 86400)


func _lab(parent: Control, s: String, size: int, rect: Rect2, col: Color = Color(1, 1, 1), align: int = HORIZONTAL_ALIGNMENT_LEFT, outline: int = 6) -> Label:
	var l: Label = m._vl(s, size, col, outline)
	l.position = rect.position
	l.size = rect.size
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.clip_text = true
	l.set_meta("zl_maxw", rect.size.x)
	l.set_meta("zl_w0", rect.size.x)
	parent.add_child(l)
	return l


func _pic(parent: Control, path: String, rect: Rect2) -> TextureRect:
	var t := TextureRect.new()
	if ResourceLoader.exists(path):
		t.texture = load(path)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.position = rect.position
	t.size = rect.size
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(t)
	return t


func _panel(parent: Control, rect: Rect2, col: Color, radius: int = 10, edge: Color = Color(0.05, 0.05, 0.09), bw: int = 3, depth: int = 0) -> Panel:
	var p := Panel.new()
	p.add_theme_stylebox_override("panel", m._box(col, radius, edge, bw, depth))
	p.position = rect.position
	p.size = rect.size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	return p


# 模式名和六边形图标：老三种写死；新玩法（把对手下锅……）名字取大厅的 ARENA_TITLE，
# 图标有 hex_<模式>.png 就用，没有就用它借的基础模式（ARENA_BASE）的图标。以后加新模式不用改这里。
func _mode_info(mode: String) -> Array:
	if MODE_INFO.has(mode):
		return MODE_INFO[mode]
	var cm: Dictionary = (load("res://scripts/zt_menu.gd") as Script).get_script_constant_map()
	var nm: String = String((cm.get("ARENA_TITLE", {}) as Dictionary).get(mode, mode))
	var hx: String = "res://assets/zt/ui/hex_%s.png" % mode
	if not ResourceLoader.exists(hx):
		var base: String = String((cm.get("ARENA_BASE", {}) as Dictionary).get(mode, "cheese"))
		hx = String((MODE_INFO.get(base, MODE_INFO["cheese"]) as Array)[1])
	return [nm, hx]


func _row(en: Dictionary) -> Control:
	var win: bool = bool(en.get("win", false))
	var mode: String = String(en.get("mode", "cheese"))
	var mi: Array = _mode_info(mode)
	var row := Control.new()
	row.custom_minimum_size = Vector2(ROW_W, ROW_H)
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	# 卡底：赢了蓝、输了红（荒野乱斗战斗记录同样按胜负上色）
	var base: Color = Color(0.16, 0.40, 0.90) if win else Color(0.78, 0.18, 0.14)
	_panel(row, Rect2(0, 0, ROW_W, ROW_H - 6), base, 12, Color(0.03, 0.04, 0.08), 4, 4)
	_panel(row, Rect2(4, 4, ROW_W - 8, 42), base.darkened(0.38), 9, Color(0, 0, 0, 0), 0)
	_pic(row, String(mi[1]), Rect2(10, 3, 44, 44))
	var head: String = ZtLang.t(String(mi[0]))
	if mode == "guard" and String(en.get("diff_name", "")) != "":
		head += " · " + ZtLang.t(String(en["diff_name"]))
	_lab(row, head, 24, Rect2(60, 6, 300, 36))
	# 只标排位赛；普通局不标“人机/联机”（用户 2026-12-10：任何地方都不显示谁是 AI）
	var rx: float = 360.0
	if bool(en.get("ranked", false)):
		var kp := _panel(row, Rect2(rx, 11, 92, 28), Color(0.86, 0.16, 0.14), 6, Color(0.03, 0.04, 0.08), 2)
		_lab(kp, "排位赛", 16, Rect2(0, 0, 92, 28), Color(1, 1, 1), HORIZONTAL_ALIGNMENT_CENTER, 4)
	_lab(row, "胜利" if win else "战败", 26, Rect2(470, 6, 140, 36), Color(1.0, 0.82, 0.20) if win else Color(1.0, 0.70, 0.55))
	_lab(row, _ago(int(en.get("ts", 0))), 17, Rect2(610, 8, 200, 32), Color(0.85, 0.9, 1.0), HORIZONTAL_ALIGNMENT_LEFT, 4)
	# 奖杯变化胶囊
	var tp := _panel(row, Rect2(826, 8, 108, 34), Color(0.08, 0.09, 0.16, 0.9), 16, Color(0.03, 0.04, 0.08), 2)
	_pic(tp, "res://assets/zt/ui/lobby_c/trophy.png", Rect2(6, 2, 32, 30))
	var tr: int = int(en.get("trophy", 0))
	_lab(tp, ("+%d" % tr) if tr >= 0 else str(tr), 20, Rect2(40, 0, 64, 34), Color(1.0, 0.86, 0.3) if tr >= 0 else Color(1.0, 0.6, 0.55), HORIZONTAL_ALIGNMENT_CENTER, 5)
	_lab(row, "%d:%02d" % [int(en.get("dur", 0)) / 60, int(en.get("dur", 0)) % 60], 17, Rect2(944, 8, 130, 32), Color(0.85, 0.9, 1.0), HORIZONTAL_ALIGNMENT_CENTER, 4)
	# 阵容
	var players: Array = en.get("players", [])
	var mvp: int = int(en.get("mvp", -1))
	var mine: Array = []
	var foes: Array = []
	for i in players.size():
		var p: Dictionary = players[i]
		p["_i"] = i
		(mine if int(p.get("team", 0)) == 0 else foes).append(p)
	var x: float = 12.0
	for p in mine:
		_face(row, p, Vector2(x, 52), int(p["_i"]) == mvp)
		x += 86.0
	if not foes.is_empty():
		var fx: float = 916.0 - 86.0 * float(foes.size())
		for p in foes:
			_face(row, p, Vector2(fx, 52), int(p["_i"]) == mvp)
			fx += 86.0
	# 中间：比分 + 我的数据
	var mid_x: float = 12.0 + 86.0 * float(mine.size()) + 8.0
	var mid_w: float = (916.0 - 86.0 * float(foes.size()) - 8.0) - mid_x if not foes.is_empty() else 916.0 - mid_x
	var sc: Array = en.get("score", [])
	var st: String = ""
	if mode == "soccer" and sc.size() >= 2:
		st = "%d : %d" % [int(sc[0]), int(sc[1])]
	elif mode == "cheese" and sc.size() >= 2:
		st = "奶酪 %d : %d" % [int(sc[0]), int(sc[1])]
	elif mode == "guard" and sc.size() >= 2:
		st = "第 %d/%d 波" % [int(sc[0]), int(sc[1])]
	elif sc.size() >= 2:   # 新玩法：两队比分
		st = "%d : %d" % [int(sc[0]), int(sc[1])]
	_lab(row, st, 30, Rect2(mid_x, 56, mid_w, 44), Color(1, 1, 1), HORIZONTAL_ALIGNMENT_CENTER, 8)
	var me_p: Dictionary = {}
	for p2 in players:
		if bool(p2.get("me", false)):
			me_p = p2
	if not me_p.is_empty():
		var sp := _panel(row, Rect2(mid_x + 8.0, 106, mid_w - 16.0, 46), Color(0.05, 0.07, 0.16, 0.55), 8, Color(0, 0, 0, 0), 0)
		var sw: float = (mid_w - 16.0) / 3.0
		var items: Array = [["res://assets/zt/ui/lobby_c/swords.png", str(int(me_p.get("k", 0)))], ["res://assets/zt/ui/icons/down.png", str(int(me_p.get("d", 0)))], ["", "伤害 %d" % int(me_p.get("dmg", 0))]]
		for j in items.size():
			var ix: float = sw * float(j)
			if String(items[j][0]) != "":
				_pic(sp, String(items[j][0]), Rect2(ix + 8.0, 7, 32, 32))
				_lab(sp, String(items[j][1]), 22, Rect2(ix + 42.0, 4, sw - 48.0, 38), Color(1, 1, 1), HORIZONTAL_ALIGNMENT_LEFT, 5)
			else:
				_lab(sp, String(items[j][1]), 18, Rect2(ix + 4.0, 4, sw - 8.0, 38), Color(1, 1, 1), HORIZONTAL_ALIGNMENT_CENTER, 5)
	# 回放按钮
	var has_rp: bool = bool(en.get("replay", false)) and RP.has_replay(String(en.get("id", "")))
	# 有高光时刻的局：回放按钮变矮，下面加紫色「高光 N」按钮（一段段只放精彩片段）
	var hl: Array = RP.hl_of(en) if has_rp else []
	var rb: Button = m._btn("回放" if has_rp else "无回放", Vector2(138, 98 if hl.is_empty() else 62), Color(1.0, 0.78, 0.16) if has_rp else Color(0.36, 0.38, 0.46), 26, 0.0, 6)
	rb.position = Vector2(934, 54 if hl.is_empty() else 40)
	rb.disabled = not has_rp
	var ic: String = "res://assets/zt/ui/replay/replay.png"
	if has_rp and ResourceLoader.exists(ic):
		rb.text = ""
		_pic(rb, ic, Rect2(14, 6, 110, rb.size.y - 16.0))
	rb.pressed.connect(_watch.bind(String(en.get("id", "")), -1))
	row.add_child(rb)
	row.set_meta("rp_btn", rb)
	if not hl.is_empty():
		var hb: Button = m._btn("高光 %d" % hl.size(), Vector2(138, 50), Color(0.72, 0.36, 1.0), 22, 0.0, 6)
		hb.position = Vector2(934, 112)
		var hic: String = "res://assets/zt/ui/replay/highlight.png"
		if ResourceLoader.exists(hic):
			_pic(hb, hic, Rect2(6, 4, 40, 40))
		hb.pressed.connect(_watch.bind(String(en.get("id", "")), 0))
		row.add_child(hb)
		row.set_meta("hl_btn", hb)
	return row


func _face(row: Control, p: Dictionary, at: Vector2, is_mvp: bool) -> void:
	var me: bool = bool(p.get("me", false))
	var fr := _panel(row, Rect2(at, Vector2(78, 74)), Color(0.10, 0.12, 0.22), 8, Color(1.0, 0.80, 0.16) if me else Color(0.03, 0.04, 0.08), 4 if me else 3)
	var t := _pic(fr, m.ART + "avatar_chef.png", Rect2(3, 3, 72, 68))
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	portrait.call("want", String(p.get("m", "")), t)
	if is_mvp:
		_pic(row, "res://assets/zt/ui/lobby_c/medal.png", Rect2(at + Vector2(52, -8), Vector2(32, 32)))
	_lab(row, String(p.get("n", "")), 14, Rect2(at + Vector2(-4, 76), Vector2(86, 20)), Color(1.0, 0.86, 0.3) if me else Color(1, 1, 1), HORIZONTAL_ALIGNMENT_CENTER, 4)


func _watch(id: String, hl: int) -> void:
	var at: float = 0.0
	if hl >= 0:
		for e in RP.load_log():
			if String((e as Dictionary).get("id", "")) == id:
				var h: Array = RP.hl_of(e)
				if not h.is_empty():
					at = float(h[0]["a"])
	if not RP.enter(id, at, hl):
		m.call("_say", "这局的回放读不出来")
		return
	m._close()
	var fade: Node = m.get_node_or_null("/root/ZtFade")
	if fade != null:
		fade.call("go", "res://zt_arena.tscn")
	else:
		m.get_tree().change_scene_to_file("res://zt_arena.tscn")
