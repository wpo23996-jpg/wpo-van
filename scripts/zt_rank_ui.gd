extends Node
const JellySkin = preload("res://scripts/zt_jelly_skin.gd")
# 全球排行榜、玩家主页、段位牌（菜单这边的界面）。数据来自排位中心（scripts/pvp/pvp_rank_client.gd，挂在 /root/ZtRank）。
# 用户 2026-12-11：全球排行榜配国旗（主榜是排位，奶酪另一个榜）；S/A/B/C/D 牌每周结算、挂主页一周、有历史；
# 做玩家主页；匹配成功的 VS 卡片上也显示牌子。数据存在我们自己的服务器，不用苹果 Game Center。
# 规则（结算时间、比例、人机、防刷分）见 scripts/pvp/pvp_rank_wire.gd。
# 美术：段位牌 assets/zt/ui/rank/badge_<S|A|B|C|D>.png（现在是占位，正式图的提示词见 tools/rank/缺图清单.md），
#       国旗 assets/zt/ui/flags/<国家代码>.png（flag-icons，MIT）。

const RW = preload("res://scripts/pvp/pvp_rank_wire.gd")
const NF = preload("res://scripts/pvp/pvp_name_filter.gd")
const RANK_ART: String = "res://assets/zt/ui/rank/"
const FLAGS: String = "res://assets/zt/ui/flags/"
const ROW_W: float = 1086.0

var m                       # zt_menu.gd（用它的画卡、字、按钮、弹窗那一套，风格统一）
var rk: Node                # /root/ZtRank
var board_card: Panel
var board_body: Control
var board_list: VBoxContainer
var board_me: Control
var board_note: Label
var board_tabs: Dictionary = {}
var board_kind: String = "pts"     # pts 排位榜 / cheese 本周奶酪榜
var board_scope: String = ""       # "" 全球 / 国家代码
var board_seq: int = 0
var board_cc_shown: String = ""
var prof_card: Panel
var prof_body: Control
var prof_seq: int = 0
var plate_badge: TextureRect
var plate_name: Label
var ren_card: Panel
var ren_edit: LineEdit
var ren_msg: Label
var ren_ok: Button
var ren_busy: bool = false


func attach(menu: Node) -> void:
	m = menu
	rk = load("res://scripts/pvp/pvp_rank_client.gd").find(menu.get_tree())
	rk.set("my_hero", String(m.get("hero_id")))
	rk.connect("me_changed", _on_me_changed)
	board_card = m._popup_root("ranking", "排行榜", Vector2(1160, 640))
	for c in board_card.get_children():
		if c is Label:
			c.set_meta("zl_maxw", 180.0)   # 外语标题别压到右边的「排位榜」页签
			break
	board_body = Control.new()
	board_card.add_child(board_body)
	prof_card = m._popup_root("profile", "玩家主页", Vector2(1000, 610))
	prof_body = Control.new()
	prof_card.add_child(prof_body)
	_build_rename()
	_build_ranked()
	# 盖在右上角联机连接牌（z 60）上面，不然它会挡住关闭按钮
	for nm in ["ranking", "profile", "rename"]:
		(m.get("popups")[nm] as Control).z_index = 70


func owns(name_: String) -> bool:
	return name_ == "ranking" or name_ == "profile" or name_ == "rename"


func fill(name_: String) -> void:
	if name_ == "ranking":
		_fill_board()
	elif name_ == "profile":
		_fill_profile(String(m.get_meta("rank_profile_tag", "")))
		m.set_meta("rank_profile_tag", "")
	elif name_ == "rename":
		ren_edit.text = my_name()
		ren_msg.text = "2~16 个字。不能用政治敏感、色情、辱骂、冒充官方的昵称"
		ren_msg.add_theme_color_override("font_color", Color(0.75, 0.84, 1.0))
		ren_busy = false
		ren_ok.disabled = false


func stagger_nodes(name_: String) -> Array:
	return (board_body if name_ == "ranking" else prof_body).get_children()


func open_board() -> void:
	m._open("ranking")


func open_profile(tag: String = "") -> void:
	m.set_meta("rank_profile_tag", tag)
	m._open("profile")


func my_name() -> String:
	var n: String = String(me().get("name", ""))
	if n == "" or n == "玩家":
		n = String((rk.get("cfg") as ConfigFile).get_value("net", "name", ""))
	return n


func me() -> Dictionary:
	return rk.get("me") if rk != null else {}


# ---------------- 小零件 ----------------

static func badge_tex(letter: String) -> Texture2D:
	var p: String = RANK_ART + "badge_" + letter + ".png"
	return load(p) if letter != "" and ResourceLoader.exists(p) else null


# 还没有段位牌时的“未定级”灰问号牌（第十批 21）；没有图就用灰掉的 D 牌
static func _none_badge() -> Texture2D:
	var p: String = RANK_ART + "badge_none.png"
	return load(p) if ResourceLoader.exists(p) else load(RANK_ART + "badge_D.png")


static func flag_tex(cc: String) -> Texture2D:
	var p: String = FLAGS + cc.to_lower() + ".png"
	return load(p) if cc.length() == 2 and ResourceLoader.exists(p) else null


func _tex(parent: Control, tex: Texture2D, pos: Vector2, size: Vector2) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.position = pos
	t.size = size
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(t)
	return t


func _text(parent: Control, s: String, size: int, pos: Vector2, col: Color = Color(1, 1, 1), w: float = 0.0, align: int = HORIZONTAL_ALIGNMENT_LEFT, outline: int = 6) -> Label:
	var l: Label = m._vl(s, size, col, outline)
	l.position = pos
	if w > 0.0:
		l.size = Vector2(w, float(size) + 12.0)
		l.horizontal_alignment = align
		l.clip_text = true
	parent.add_child(l)
	return l


func _panel(parent: Control, rect: Rect2, col: Color, radius: int = 12, edge: Color = Color(0.05, 0.05, 0.09), bw: int = 4, depth: int = 4, jelly: String = "") -> Panel:
	var p := Panel.new()
	# jelly：用果冻图代替代码画的深蓝框（用户 2026-12-12 要所有页面商业级美术）；tile=深紫果冻块，row=深紫长条，gold=金色果冻
	var jsb: StyleBox = null
	if jelly == "tile":
		jsb = JellySkin.tile()
	elif jelly == "row":
		jsb = JellySkin.row()
	elif jelly == "gold":
		jsb = JellySkin._nine("row_gold.png", 22, 20, 22, 26)
	p.add_theme_stylebox_override("panel", jsb if jsb != null else m._box(col, radius, edge, bw, depth))
	p.position = rect.position
	p.size = rect.size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	return p


func _clear(n: Control) -> void:
	for c in n.get_children():
		n.remove_child(c)
		c.queue_free()


# 本地时间的“12月15日 周一 11:00”
static func local_when(unix: int) -> String:
	var bias: int = int(Time.get_time_zone_from_system().get("bias", 0))
	var d: Dictionary = Time.get_datetime_dict_from_unix_time(unix + bias * 60)
	var wd: Array = ["周日", "周一", "周二", "周三", "周四", "周五", "周六"]
	return "%d月%d日 %s %02d:%02d" % [int(d["month"]), int(d["day"]), String(wd[int(d["weekday"])]), int(d["hour"]), int(d["minute"])]


static func week_label(w: int) -> String:
	var bias: int = int(Time.get_time_zone_from_system().get("bias", 0))
	var d: Dictionary = Time.get_datetime_dict_from_unix_time(RW.week_start(w) + bias * 60)
	return "%d/%d 那周" % [int(d["month"]), int(d["day"])]


static func left_text(unix: int) -> String:
	var s: int = maxi(0, unix - int(Time.get_unix_time_from_system()))
	var dd: int = s / 86400
	var hh: int = (s % 86400) / 3600
	return "%d 天 %d 小时" % [dd, hh] if dd > 0 else "%d 小时 %d 分" % [hh, (s % 3600) / 60]


# ---------------- 排行榜 ----------------

func _fill_board() -> void:
	_clear(board_body)
	board_tabs.clear()
	# 顶部：两个榜的页签（荒野乱斗排行榜顶上的页签样式），右边全球/本国
	var tx: float = 220.0
	for it in [["pts", "排位榜"], ["cheese", "本周奶酪榜"]]:
		var on: bool = board_kind == String(it[0])
		var b: Button = m._btn(String(it[1]), Vector2(178, 54), Color(1.0, 0.78, 0.16) if on else Color(0.24, 0.27, 0.37), 22, -0.06, 6)
		b.position = Vector2(tx, 14)
		b.pressed.connect(_set_kind.bind(String(it[0])))
		board_body.add_child(b)
		board_tabs[it[0]] = b
		tx += 192.0
	var my_cc: String = String(me().get("cc", ""))
	board_cc_shown = my_cc
	var sx: float = 650.0
	for it in [["", "全球"], [my_cc, "本国"]]:
		if String(it[1]) == "本国" and my_cc == "":
			continue
		var on2: bool = board_scope == String(it[0])
		var b2: Button = m._btn(String(it[1]), Vector2(150, 54), Color(0.3, 0.75, 1.0) if on2 else Color(0.24, 0.27, 0.37), 22, -0.06, 6)
		b2.position = Vector2(sx, 14)
		b2.pressed.connect(_set_scope.bind(String(it[0])))
		board_body.add_child(b2)
		var ft: Texture2D = flag_tex(String(it[0]))
		if ft != null:
			b2.text = "     " + String(it[1])
			_tex(b2, ft, Vector2(16, 13), Vector2(36, 27))
		sx += 164.0
	# 表头
	var head := _panel(board_body, Rect2(24, 82, 1112, 34), Color(0.1, 0.12, 0.2), 8, Color(0, 0, 0, 0), 0, 0)
	_text(head, "名次", 16, Vector2(14, 4), Color(0.7, 0.78, 0.95))
	_text(head, "玩家", 16, Vector2(150, 4), Color(0.7, 0.78, 0.95))
	_text(head, "段位牌", 16, Vector2(724, 4), Color(0.7, 0.78, 0.95))
	_text(head, "排位分" if board_kind == "pts" else "本周奶酪", 16, Vector2(900, 4), Color(0.7, 0.78, 0.95), 180, HORIZONTAL_ALIGNMENT_RIGHT)
	board_list = m._scroll_list(board_body, Rect2(24, 122, 1112, 400))
	board_list.add_theme_constant_override("separation", 6)
	board_me = Control.new()
	board_me.position = Vector2(24, 530)
	board_body.add_child(board_me)
	board_note = _text(board_body, "", 15, Vector2(24, 604), Color(0.75, 0.84, 1.0), 1112, HORIZONTAL_ALIGNMENT_CENTER, 4)
	_board_note_text()
	_board_status("正在连接排位服务器…")
	_my_row({})
	board_seq += 1
	var seq: int = board_seq
	if OS.get_environment("ZT_FAKE_BOARD") != "":   # 截图自查用：不连服务器，塞 8 行假数据看排版
		var fake: Array = []
		for i in 8:
			fake.append({"tag": "T%d" % i, "name": ["Wobble", "Fizzy", "Floss", "Molten", "Jab", "Scoop", "Brulee", "Cake"][i], "cc": ["us", "gb", "de", "fr", "au", "ca", "jp", "br"][i], "badge": ["S", "A", "A", "B", "C", "C", "D", ""][i], "pts": 1500 - i * 90, "cheese": 40 - i})
		_on_top.call_deferred(seq, {"rows": fake})
		return
	if not bool(rk.call("available")):
		_board_status("排位服务器还没开通，暂时看不到全球榜")
		return
	rk.call("top", board_kind, board_scope, func(r: Dictionary) -> void: _on_top(seq, r))


func _board_note_text() -> void:
	var nx: int = int(me().get("next_settle", RW.week_start(RW.week_of(int(Time.get_unix_time_from_system())) + 1)))
	if board_kind == "pts":
		board_note.text = "段位牌每周结算：%s（还有 %s）· 本周打满 %d 局排位赛才参加结算 · 只有排位赛算分，中途逃跑按输算再扣 %d 分 · 人机不上榜" % [local_when(nx), left_text(nx), RW.MIN_WEEK_GAMES, RW.LEAVE_PENALTY]
	else:
		board_note.text = "本周联机对局拿到的奶酪（赢 90、平 40、输 15，奶酪争霸每捡一块 +5）· %s 清零" % local_when(nx)


func _set_kind(k: String) -> void:
	if board_kind == k:
		return
	board_kind = k
	m._sfx("card")
	_fill_board()


func _set_scope(cc: String) -> void:
	if board_scope == cc:
		return
	board_scope = cc
	m._sfx("card")
	_fill_board()


func _board_status(s: String) -> void:
	for c in board_list.get_children():
		board_list.remove_child(c)
		c.queue_free()
	var box := Control.new()
	box.custom_minimum_size = Vector2(1090, 300)
	board_list.add_child(box)
	_text(box, s, 24, Vector2(0, 130), Color(0.85, 0.9, 1.0), 1090, HORIZONTAL_ALIGNMENT_CENTER)


func _on_top(seq: int, r: Dictionary) -> void:
	if seq != board_seq or m.get("popup") != "ranking":
		return
	if r.has("err"):
		_board_status("连不上排位服务器，过一会儿再试")
		return
	var rows: Array = r.get("rows", [])
	for c in board_list.get_children():
		board_list.remove_child(c)
		c.queue_free()
	if rows.is_empty():
		_board_status("这个榜还没有人，打一局排位赛就能上榜！" if board_kind == "pts" else "本周还没有人拿到奶酪")
	var my_tag: String = String(me().get("tag", ""))
	for i in rows.size():
		var row: Control = _row(i + 1, rows[i], String(rows[i]["tag"]) == my_tag)
		board_list.add_child(row)
		if i < 12:
			row.modulate.a = 0.0
			var tw := row.create_tween()
			tw.tween_property(row, "modulate:a", 1.0, 0.16).set_delay(0.03 * i)
	var mine: Dictionary = me().duplicate()
	mine["pos"] = int((r.get("me", {}) as Dictionary).get("pos", 0))
	_my_row(mine)


# 一行：名次、国旗、头像、名字和 #标签、段位牌、分数。前三名金银铜底
func _row(pos: int, d: Dictionary, mine: bool) -> Control:
	var hold := Control.new()
	hold.custom_minimum_size = Vector2(ROW_W, 66)
	var cols: Array = [Color(0.95, 0.72, 0.18), Color(0.72, 0.78, 0.88), Color(0.82, 0.52, 0.3)]
	var bg: Color = cols[pos - 1].darkened(0.35) if pos >= 1 and pos <= 3 else Color(0.14, 0.2, 0.44)
	var p := _panel(hold, Rect2(0, 0, ROW_W, 62), bg, 12, Color(1.0, 0.78, 0.16) if mine else Color(0.05, 0.05, 0.09), 4, 4)
	var rsb: StyleBox = _row_sb(pos, mine)
	if rsb != null:   # 果冻长条
		p.add_theme_stylebox_override("panel", rsb)
	_row_body(p, pos, d)
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	for sn in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(sn, StyleBoxEmpty.new())
	b.size = Vector2(ROW_W, 62)
	b.mouse_filter = Control.MOUSE_FILTER_PASS   # 让滚动列表还能拖
	b.pressed.connect(open_profile.bind(String(d.get("tag", ""))))
	hold.add_child(b)
	return hold


# 前三名金/银/铜、“我”蓝：深紫果冻长条按亮度重新上色的图（place_batch10.py 生成）
func _row_sb(pos: int, mine: bool) -> StyleBox:
	var nm: String = "dark"
	if pos >= 1 and pos <= 3:
		nm = ["gold", "silver", "bronze"][pos - 1]
	elif mine:
		nm = "blue"
	var sb: StyleBox = JellySkin._nine("row_%s.png" % nm, 22, 20, 22, 26)
	return sb if sb != null else JellySkin.row()


func _row_body(p: Control, pos: int, d: Dictionary) -> void:
	if pos >= 1 and pos <= 3 and ResourceLoader.exists("res://assets/zt/ui/jelly/medal_%d.png" % pos):
		# 前三名：金银铜果冻奖牌垫在名次数字下面（第十批 23）
		_tex(p, load("res://assets/zt/ui/jelly/medal_%d.png" % pos), Vector2(22, -6), Vector2(50, 70))
	_text(p, str(pos) if pos > 0 else "—", 28 if pos <= 3 else 24, Vector2(8, 10), Color(1, 1, 1) if pos > 3 else Color(1.0, 0.95, 0.7), 70, HORIZONTAL_ALIGNMENT_CENTER)
	var ft: Texture2D = flag_tex(String(d.get("cc", "")))
	if ft != null:
		_tex(p, ft, Vector2(90, 14), Vector2(44, 33))
	var av := _panel(p, Rect2(146, 6, 50, 50), Color(0.08, 0.09, 0.14), 8, Color(0.05, 0.05, 0.09), 2, 0)
	_tex(av, load(JellySkin.avatar(String(d.get("name", "")))), Vector2(2, 2), Vector2(46, 46))
	_text(p, String(d.get("name", "玩家")), 24, Vector2(210, 2), Color(1, 1, 1), 480)
	_text(p, "#" + String(d.get("tag", "")), 14, Vector2(212, 34), Color(0.7, 0.8, 1.0), 300, HORIZONTAL_ALIGNMENT_LEFT, 3)
	var bt: Texture2D = badge_tex(String(d.get("badge", "")))
	if bt != null:
		_tex(p, bt, Vector2(726, 2), Vector2(60, 58))
	else:
		_text(p, "—", 22, Vector2(730, 14), Color(0.6, 0.66, 0.8), 52, HORIZONTAL_ALIGNMENT_CENTER)
	var icon: String = m.LC + ("trophy_small.png" if board_kind == "pts" else "cheese.png")
	_tex(p, load(icon), Vector2(918, 14), Vector2(34, 34))
	_text(p, str(int(d.get("pts" if board_kind == "pts" else "cheese", 0))), 26, Vector2(950, 10), Color(1.0, 0.85, 0.3), 124, HORIZONTAL_ALIGNMENT_RIGHT)


# 底部固定一行“我”：名次 / 没上榜
func _my_row(d: Dictionary) -> void:
	_clear(board_me)
	var mine: Dictionary = d if not d.is_empty() else me()
	var p := _panel(board_me, Rect2(0, 0, 1112, 66), Color(0.2, 0.3, 0.62), 12, Color(1.0, 0.78, 0.16), 4, 4)
	var msb: StyleBox = _row_sb(0, true)
	if msb != null:
		p.add_theme_stylebox_override("panel", msb)
	var row: Dictionary = mine.duplicate()
	row["cheese"] = int(mine.get("wk_cheese", 0))
	if row.get("name", "") == "":
		row["name"] = "我"
	_row_body(p, int(mine.get("pos", 0)), row)
	if int(mine.get("pos", 0)) == 0:
		var hint: String = "打一局排位赛就能上榜" if board_kind == "pts" else "本周还没拿到奶酪"
		if not bool(rk.call("available")) or mine.get("tag", "") == "":
			hint = "联网后显示我的名次"
		_text(p, hint, 15, Vector2(212, 34), Color(1.0, 0.85, 0.4), 480, HORIZONTAL_ALIGNMENT_LEFT, 3)
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	for sn in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(sn, StyleBoxEmpty.new())
	b.size = p.size
	b.pressed.connect(open_profile.bind(""))
	p.add_child(b)
	p.mouse_filter = Control.MOUSE_FILTER_PASS


# ---------------- 玩家主页 ----------------

func _fill_profile(tag: String) -> void:
	prof_seq += 1
	var seq: int = prof_seq
	var mine: bool = tag == "" or tag == String(me().get("tag", ""))
	if mine:
		_draw_profile(me(), true)
		if bool(rk.call("available")):
			rk.call("hello", func(r: Dictionary) -> void:
				if seq == prof_seq and m.get("popup") == "profile" and not r.has("err"):
					_draw_profile(me(), true))
		return
	_draw_profile({"tag": tag, "name": "…"}, false)
	rk.call("profile", tag, func(r: Dictionary) -> void:
		if seq != prof_seq or m.get("popup") != "profile":
			return
		if r.has("p"):
			_draw_profile(r["p"], false)
		else:
			_draw_profile({"tag": tag, "name": "连不上排位服务器"}, false))


func _draw_profile(d: Dictionary, mine: bool) -> void:
	_clear(prof_body)
	var synced: bool = d.has("pts")
	# 左：头像、名字、#标签、国旗+国家
	var face := _panel(prof_body, Rect2(34, 78, 170, 170), Color(0.1, 0.12, 0.2), 16, Color(1.0, 0.78, 0.16) if mine else Color(0.05, 0.05, 0.09), 5, 6, "gold" if mine else "tile")
	_tex(face, load(m.ART + "avatar_chef.png"), Vector2(8, 8), Vector2(154, 150))
	var nm: String = String(d.get("name", ""))
	if mine:
		nm = my_name() if my_name() != "" else "我"
	_text(prof_body, nm, 34, Vector2(34, 258), Color(1, 1, 1), 210)
	if String(d.get("tag", "")) != "":
		_text(prof_body, "#" + String(d.get("tag", "")), 20, Vector2(36, 302), Color(0.7, 0.8, 1.0), 180, HORIZONTAL_ALIGNMENT_LEFT, 4)
	# 自己：改名；别人：举报昵称（5 个不同玩家举报就重置，并记进服务器的自学词库）
	if mine:
		var rb: Button = m._btn("改名", Vector2(84, 42), Color(0.3, 0.75, 1.0), 18, 0.0, 5)
		rb.position = Vector2(134, 214)   # 压在头像右下角（荒野乱斗主页的编辑按钮位置）
		rb.pressed.connect(func() -> void: m._open("rename"))
		prof_body.add_child(rb)
	elif synced:
		var rp: Button = m._btn("举报昵称", Vector2(116, 42), Color(0.93, 0.42, 0.3), 16, 0.0, 5)
		rp.position = Vector2(102, 214)
		rp.pressed.connect(_report_tap.bind(String(d.get("tag", "")), rp))
		prof_body.add_child(rp)
	var cc: String = String(d.get("cc", ""))
	var ft: Texture2D = flag_tex(cc)
	if ft != null:
		_tex(prof_body, ft, Vector2(34, 338), Vector2(48, 36))
		_text(prof_body, TranslationServer.get_country_name(cc), 20, Vector2(92, 340), Color(0.9, 0.94, 1.0), 220, HORIZONTAL_ALIGNMENT_LEFT, 4)
	# 中：当前段位牌（挂到下次结算）
	var bc := _panel(prof_body, Rect2(250, 78, 300, 296), Color(0.12, 0.17, 0.38), 16, Color(0.05, 0.05, 0.09), 5, 6, "tile")
	_text(bc, "本周段位牌", 26, Vector2(0, 10), Color(1.0, 0.85, 0.3), 300, HORIZONTAL_ALIGNMENT_CENTER)
	var letter: String = String(d.get("badge", ""))
	var bt: Texture2D = badge_tex(letter)
	var nx: int = int(d.get("next_settle", 0))
	if bt != null:
		var big := _tex(bc, bt, Vector2(64, 40), Vector2(172, 172))
		big.pivot_offset = big.size * 0.5
		big.scale = Vector2(0.6, 0.6)
		var tw := big.create_tween()
		tw.tween_property(big, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		if nx > 0:
			_text(bc, "挂到 " + local_when(nx), 16, Vector2(0, 222), Color(0.85, 0.9, 1.0), 300, HORIZONTAL_ALIGNMENT_CENTER, 4)
	else:
		# 协调者 2026-12-12：主页太空、字太小。没牌时也放一块大的“未定级”果冻牌，不只是一行字
		var nb := _tex(bc, _none_badge(), Vector2(80, 46), Vector2(140, 140))
		nb.modulate = Color(1, 1, 1, 0.9)
		_text(bc, "还没有段位牌", 26, Vector2(0, 192), Color(1, 1, 1), 300, HORIZONTAL_ALIGNMENT_CENTER)
		if nx > 0:
			_text(bc, "下次结算 " + local_when(nx), 18, Vector2(0, 226), Color(0.85, 0.82, 1.0), 300, HORIZONTAL_ALIGNMENT_CENTER, 4)
	if synced:
		var g: int = int(d.get("wk_games", 0))
		var need: int = int(d.get("min_games", RW.MIN_WEEK_GAMES))
		var tip: String = "本周已打 %d/%d 局排位，够了！" % [g, need] if g >= need else "本周已打 %d/%d 局排位" % [g, need]
		_text(bc, tip, 18, Vector2(0, 254), Color(0.6, 1.0, 0.6) if g >= need else Color(1.0, 0.85, 0.4), 300, HORIZONTAL_ALIGNMENT_CENTER, 4)
	# 右：数据格子（荒野乱斗主页右侧的数据块样式）
	var stats: Array = [
		["排位分", str(int(d.get("pts", 0))) if synced else "—", "trophy_small.png"],
		["最高排位分", str(int(d.get("best", 0))) if synced else "—", "trophy_small.png"],
		["全球排名", ("第 %d 名" % int(d["rank"])) if int(d.get("rank", 0)) > 0 else "未上榜", "medal.png"],
		["本国排名", ("第 %d 名" % int(d["rank_cc"])) if int(d.get("rank_cc", 0)) > 0 else "未上榜", "medal.png"],
		["排位胜场", str(int(d.get("wins", 0))) if synced else "—", "swords.png"],
		["排位总局数", str(int(d.get("games", 0))) if synced else "—", "swords.png"],
		["本周奶酪", str(int(d.get("wk_cheese", 0))) if synced else "—", "cheese.png"],
		["累计奶酪", str(int(d.get("cheese", 0))) if synced else "—", "cheese.png"]]
	for i in stats.size():
		var x: float = 578.0 + float(i % 2) * 196.0
		var y: float = 78.0 + float(i / 2) * 76.0
		var t := _panel(prof_body, Rect2(x, y, 188, 72), Color(0.14, 0.2, 0.44), 12, Color(0.05, 0.05, 0.09), 4, 4, "row")
		_tex(t, load(m.LC + String(stats[i][2])), Vector2(8, 12), Vector2(46, 46))
		_text(t, String(stats[i][0]), 16, Vector2(58, 4), Color(0.85, 0.82, 1.0), 124, HORIZONTAL_ALIGNMENT_LEFT, 3)
		_text(t, String(stats[i][1]), 26, Vector2(58, 26), Color(1, 1, 1), 124, HORIZONTAL_ALIGNMENT_LEFT, 5)
	# 自己的主页：战绩记录入口（最近 25 局 + 回放，scripts/zt_battlelog_ui.gd）
	if mine and m.get("battlelog_ui") != null:
		var bl: Button = m._btn("战绩记录", Vector2(196, 46), Color(1.0, 0.78, 0.16), 20, 0.0, 5)
		bl.position = Vector2(770, 382)
		bl.pressed.connect(func() -> void: m.get("battlelog_ui").call("open"))
		prof_body.add_child(bl)
	# 下：历史段位牌（最近的在最左）
	_text(prof_body, "历史段位牌", 26, Vector2(34, 388), Color(1.0, 0.85, 0.3))
	var hist: Array = (d.get("hist", []) as Array).duplicate()
	hist.reverse()
	var sc := ScrollContainer.new()
	sc.position = Vector2(34, 428)
	sc.size = Vector2(932, 160)
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	prof_body.add_child(sc)
	load("res://scripts/zt_drag_scroll.gd").attach(sc)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	sc.add_child(hb)
	if hist.is_empty():
		# 空的时候摆一排半透明“未定级”牌位占位，再压一句大字说明，不留一大片空白
		for i in 7:
			var ph := Control.new()
			ph.custom_minimum_size = Vector2(112, 150)
			hb.add_child(ph)
			var pp := _panel(ph, Rect2(0, 0, 112, 146), Color(0.12, 0.17, 0.38), 12, Color(0.05, 0.05, 0.09), 4, 4, "tile")
			pp.modulate = Color(1, 1, 1, 0.55)
			var pt := _tex(ph, _none_badge(), Vector2(22, 22), Vector2(68, 68))
			pt.modulate = Color(1, 1, 1, 0.35)
		var msg: String = ("还没有历史段位牌：每周打满 %d 局排位赛，周一结算就能拿到第一块" % RW.MIN_WEEK_GAMES) if synced else ("连上排位服务器后显示" if mine else "")
		if msg != "":
			var lb: Label = _text(prof_body, msg, 22, Vector2(34, 520), Color(1, 1, 1), 932, HORIZONTAL_ALIGNMENT_CENTER, 6)
			lb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for h in hist:
		var card := Control.new()
		card.custom_minimum_size = Vector2(112, 150)
		hb.add_child(card)
		_panel(card, Rect2(0, 0, 112, 146), Color(0.12, 0.17, 0.38), 12, Color(0.05, 0.05, 0.09), 4, 4, "tile")
		var t2: Texture2D = badge_tex(String(h.get("b", "")))
		if t2 != null:
			_tex(card, t2, Vector2(18, 4), Vector2(76, 76))
		_text(card, week_label(int(h.get("w", 0))), 14, Vector2(0, 82), Color(0.85, 0.9, 1.0), 112, HORIZONTAL_ALIGNMENT_CENTER, 3)
		_text(card, "第 %d/%d 名" % [int(h.get("pos", 0)), int(h.get("of", 0))], 13, Vector2(0, 104), Color(1.0, 0.85, 0.4), 112, HORIZONTAL_ALIGNMENT_CENTER, 3)
		_text(card, "%d 分" % int(h.get("pts", 0)), 13, Vector2(0, 124), Color(0.75, 0.84, 1.0), 112, HORIZONTAL_ALIGNMENT_CENTER, 3)
	m._stagger(prof_body.get_children(), 0.04)


# ---------------- 排位赛：大厅单独入口 + 单独的排位页 ----------------
# 用户 2026-12-11：排位赛是单独的，不和普通模式放一起；进排位页再选奶酪争霸/奶酪足球/新玩法，其他是普通匹配。
# 大厅：通行证和活动卡之间一块红色「排位赛」牌（荒野乱斗大厅也是排位单独一个入口）。排位页：左边我的段位，右边两张模式卡，
# 点卡 = 选这个模式的排位并回大厅，大厅「开始对战」就排排位队列。守卫战是合作打老鼠，不进排位。
const RANKED_MODES: Array = [
	["cheese", "奶酪争霸", "阻止老鼠搬走奶酪！", Color(0.64, 0.24, 0.98)],
	["soccer", "奶酪足球", "挥锅射门，轰破红烤箱！", Color(0.10, 0.68, 1.0)],
]
var rk_cards: Dictionary = {}      # 排位页的两张模式卡 -> 选中框
var rk_page_badge: TextureRect
var rk_page_none: Label
var rk_page_pts: Label
var rk_page_week: Label
var rk_page_fill: Panel
var rk_page_next: Label
var rk_home: Control               # 大厅的排位入口
var rk_home_week: Label
var rk_home_badge: TextureRect
var rk_home_on: Panel


func _build_ranked() -> void:
	var ink := Color(0.05, 0.05, 0.09)
	var ui: String = "res://assets/zt/ui/"
	# ---- 排位页 ----
	var root: Control = m._page_root("ranked")
	# 左：我的段位
	var info := Panel.new()
	var info_sb: StyleBox = JellySkin.panel("dark")   # 果冻深紫面板（UI 基准图 v2），没有图才用代码画的
	info.add_theme_stylebox_override("panel", info_sb if info_sb != null else m._box(Color(0.10, 0.12, 0.24, 0.94), 18, ink, 6, 10, -0.04))
	info.position = Vector2(46, 108)
	info.size = Vector2(376, 582)
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(info)
	_text(info, "我的段位", 26, Vector2(0, 18), Color(1.0, 0.84, 0.3), 376, HORIZONTAL_ALIGNMENT_CENTER, 6)
	rk_page_badge = _tex(info, null, Vector2(98, 62), Vector2(180, 180))
	rk_page_none = _text(info, "还没有段位牌", 18, Vector2(0, 222), Color(0.85, 0.88, 1.0), 376, HORIZONTAL_ALIGNMENT_CENTER, 5)
	rk_page_pts = _text(info, "", 24, Vector2(0, 256), Color(1, 1, 1), 376, HORIZONTAL_ALIGNMENT_CENTER, 6)
	rk_page_pts.set_meta("zl_maxw", 320.0)   # 外语长句在卡片内缩字，别贴到斜边外
	rk_page_week = _text(info, "", 19, Vector2(30, 296), Color(1, 1, 1), 316, HORIZONTAL_ALIGNMENT_LEFT, 5)
	var track := Panel.new()
	var tsb: StyleBox = JellySkin.bar("track")   # 果冻进度条（第十批 22）
	track.add_theme_stylebox_override("panel", tsb if tsb != null else m._box(Color(0.04, 0.05, 0.1), 8, ink, 2))
	track.position = Vector2(30, 330)
	track.size = Vector2(316, 22)
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(track)
	rk_page_fill = Panel.new()
	var fsb: StyleBox = JellySkin.bar("yellow")
	rk_page_fill.add_theme_stylebox_override("panel", fsb if fsb != null else m._box(Color(1.0, 0.74, 0.16), 8))
	rk_page_fill.position = Vector2(2, 2)
	rk_page_fill.size = Vector2(0, 18)
	rk_page_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	track.add_child(rk_page_fill)
	rk_page_next = _text(info, "", 16, Vector2(30, 362), Color(0.75, 0.84, 1.0), 316, HORIZONTAL_ALIGNMENT_LEFT, 4)
	var rules: Label = _text(info, "· 只有排位赛改排位分\n· 本周打满 %d 局，周一结算段位牌\n· 对面人机越多，赢了加分越少\n· 中途逃跑按输算，再扣 %d 分" % [RW.MIN_WEEK_GAMES, RW.LEAVE_PENALTY], 16, Vector2(30, 396), Color(0.88, 0.92, 1.0), 316, HORIZONTAL_ALIGNMENT_LEFT, 4)
	rules.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rules.size = Vector2(316, 104)
	rules.set_meta("zl_h0", 104.0)   # 外语规则折行后超过这个高度（到「排行榜」按钮上沿）就缩字
	rules.set_deferred("size", Vector2(316, 104))   # 刚设换行的这一帧最小宽度还是整行长，下一帧收回
	var board: Button = m._btn("排行榜", Vector2(200, 56), Color(1.0, 0.80, 0.18), 24, -0.06, 7)
	board.position = Vector2(88, 506)
	board.pressed.connect(open_board)
	info.add_child(board)
	# 右：模式卡。用户 2026-12-11：新玩法也要能打排位 —— 上排两张老模式，下排新玩法（跟大厅「选择战场」的新模式卡同一份列表）
	var all_modes: Array = RANKED_MODES.duplicate()
	var new_ids: Array = []
	for nm in m.NEW_MODE_CARDS:
		var nid: String = String(nm["id"])
		var base: String = String(m.ARENA_BASE.get(nid, "cheese"))
		var ban: String = ui + "banner_%s.jpg" % nid
		var hx: String = ui + "hex_%s.png" % nid
		all_modes.append([nid, String(m.ARENA_TITLE[nid]), String(nm["sub"]), nm["col"],
			ban if ResourceLoader.exists(ban) else ui + "banner_%s.jpg" % base, hx if ResourceLoader.exists(hx) else ui + "hex_%s.png" % base])
		new_ids.append(nid)
	var nn: int = new_ids.size()
	var new_w: float = minf(376.0, (782.0 - 30.0 * float(maxi(nn - 1, 0))) / float(maxi(nn, 1)))
	var x: float = 452.0
	var ni: int = 0
	for it in all_modes:
		var mode: String = String(it[0])
		var is_new: bool = new_ids.has(mode)
		var sz := Vector2(376, 582) if nn == 0 else (Vector2(new_w, 276) if is_new else Vector2(376, 276))
		var cpos := Vector2(x, 108)
		if is_new:
			cpos = Vector2(452.0 + (new_w + 30.0) * float(ni), 414)
			ni += 1
		var card := Button.new()
		card.focus_mode = Control.FOCUS_NONE
		card.position = cpos
		card.size = sz
		card.pivot_offset = sz * 0.5
		for sn in ["normal", "hover", "pressed"]:
			card.add_theme_stylebox_override(sn, m._box(ink, 18, ink, 6, 10, 0.06))
		m.bind_juicy_button(card)
		card.pressed.connect(_pick_ranked.bind(mode))
		root.add_child(card)
		var inner := Control.new()
		inner.position = Vector2(6, 6)
		inner.size = Vector2(sz.x - 12.0, sz.y - 20.0)
		inner.clip_contents = true
		inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(inner)
		var art := TextureRect.new()
		art.texture = load(String(it[4]) if it.size() > 4 else ui + "banner_%s.jpg" % mode)
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		art.position = Vector2(0, 68)
		art.size = Vector2(inner.size.x, inner.size.y - 68.0)
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_child(art)
		var hdr := ColorRect.new()
		hdr.color = it[3]
		hdr.size = Vector2(inner.size.x, 82)
		hdr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_child(hdr)
		var hi := ColorRect.new()
		hi.color = Color(1, 1, 1, 0.25)
		hi.size = Vector2(inner.size.x, 9)
		hi.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_child(hi)
		var div := ColorRect.new()
		div.color = ink
		div.position = Vector2(0, 80)
		div.size = Vector2(inner.size.x, 5)
		div.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_child(div)
		var wide: bool = sz.x > 300.0
		var title: Label = m._label(String(it[1]), 34 if wide else 20, Color(1, 1, 1), 12 if wide else 7)
		title.position = Vector2(106, 6) if wide else Vector2(64, 22)
		title.set_meta("zl_maxw", sz.x - title.position.x - 16.0)   # 窄卡上外语标题缩字，别出卡
		inner.add_child(title)
		var sub: Label = m._label(String(it[2]), 16 if sz.x > 300.0 else 14, Color(1.0, 0.96, 0.9), 5)
		sub.position = Vector2(108, 50) if sz.x > 300.0 else Vector2(86, 48)
		sub.set_meta("zl_maxw", sz.x - sub.position.x - 16.0)
		sub.visible = wide
		inner.add_child(sub)
		var hs: float = 114.0 if wide else 74.0
		_tex(card, load(String(it[5]) if it.size() > 5 else ui + "hex_%s.png" % mode), Vector2(-10, -14), Vector2(hs, hs))
		var pill := Panel.new()
		pill.add_theme_stylebox_override("panel", m._box(Color(0.86, 0.16, 0.28), 10, ink, 3, 3, 0.10))
		pill.position = Vector2(sz.x - 134.0, sz.y - 58.0)
		pill.size = Vector2(120, 34)
		pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(pill)
		var pl: Label = m._label("3v3 排位", 16, Color(1, 1, 1), 5)
		pl.size = pill.size - Vector2(0, 4)
		pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		pill.add_child(pl)
		# 当前选中的排位模式：金色粗框 + 左下「已选择」
		var on := Panel.new()
		var st: StyleBoxFlat = m._box(Color(0, 0, 0, 0), 20, Color(1.0, 0.80, 0.16), 7, 0, 0.06)
		st.draw_center = false
		on.add_theme_stylebox_override("panel", st)
		on.position = Vector2(-5, -5)
		on.size = sz + Vector2(10, 0)
		on.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(on)
		var tag: Label = m._label("✔ 已选择", 18, Color(1.0, 0.86, 0.2), 6)
		tag.position = Vector2(18, sz.y - 54.0)
		on.add_child(tag)
		rk_cards[mode] = on
		if not is_new:
			x += 406.0
	# ---- 大厅入口：通行证和活动卡之间 ----
	var br: Control = m.get("home_br")
	if br == null:
		return
	rk_home = m._vgroup(br, Rect2(474, 605, 210, 95))
	var bgp: Panel = m._vjelly(rk_home, Rect2(474, 605, 210, 95), Color(0.90, 0.21, 0.31))   # 红色果冻按钮图
	if bgp == null:
		bgp = m._vgrad(rk_home, Rect2(474, 605, 210, 95), Color(0.98, 0.32, 0.40), Color(0.80, 0.12, 0.24), 6, ink, 3)
		m._shine(bgp, 2.8)
	rk_home_badge = m._pic(RANK_ART + "badge_S.png", Vector2(2, 4), Vector2(84, 84))
	rk_home.add_child(rk_home_badge)
	m._vlab(rk_home, "排位赛", 30, Rect2(560, 610, 120, 44), HORIZONTAL_ALIGNMENT_CENTER, Color(1, 1, 1), 8)
	rk_home_week = m._vlab(rk_home, "", 15, Rect2(552, 656, 128, 30), HORIZONTAL_ALIGNMENT_CENTER, Color(1.0, 0.94, 0.86), 4)
	rk_home_on = Panel.new()
	var st2: StyleBoxFlat = m._box(Color(0, 0, 0, 0), 9, Color(1.0, 0.82, 0.16), 5)
	st2.draw_center = false
	rk_home_on.add_theme_stylebox_override("panel", st2)
	rk_home_on.position = Vector2(-4, -4)
	rk_home_on.size = Vector2(218, 103)
	rk_home_on.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rk_home.add_child(rk_home_on)
	m._vtap(rk_home, m._show_page.bind("ranked", false))


func refresh_ranked_card() -> void:
	var d: Dictionary = me()
	var on: bool = bool(m.get("ranked"))
	var bd: String = String(d.get("badge", ""))
	var need: int = int(d.get("min_games", RW.MIN_WEEK_GAMES))
	var g: int = int(d.get("wk_games", 0))
	var synced: bool = d.has("pts")
	for k in rk_cards:
		(rk_cards[k] as Control).visible = on and String(m.get("arena_mode")) == String(k)
	if rk_page_badge != null:
		rk_page_badge.texture = badge_tex(bd) if bd != "" else _none_badge()
		rk_page_badge.modulate = Color(1, 1, 1) if bd != "" or ResourceLoader.exists(RANK_ART + "badge_none.png") else Color(0.5, 0.5, 0.58, 0.7)   # 还没牌子：灰问号牌
		rk_page_none.visible = bd == ""
		rk_page_pts.text = ("排位分 %d" % int(d.get("pts", RW.START_POINTS))) if synced else "连上排位服务器后显示"
		rk_page_week.text = ("本周排位 %d/%d 局" % [g, need]) if synced else ""
		rk_page_fill.size.x = 312.0 * clampf(float(g) / float(maxi(need, 1)), 0.0, 1.0) if synced else 0.0
		var nx: int = int(d.get("next_settle", 0))
		rk_page_next.text = ("下次结算 %s（还有 %s）" % [local_when(nx), left_text(nx)]) if nx > 0 else ""
	if rk_home != null:
		rk_home_badge.texture = badge_tex(bd) if bd != "" else _none_badge()
		rk_home_badge.modulate = Color(1, 1, 1) if bd != "" or ResourceLoader.exists(RANK_ART + "badge_none.png") else Color(0.55, 0.55, 0.6, 0.85)   # 还没牌子：灰的
		rk_home_week.text = ("本周 %d/%d 局" % [g, need]) if synced else "3v3 排位"
		rk_home_on.visible = on


func _pick_ranked(mode: String) -> void:
	m.set("arena_mode", mode)
	m.set("ranked", true)
	var cfg: ConfigFile = m.get("cfg")
	cfg.set_value("ui", "arena_mode", mode)
	cfg.set_value("ui", "ranked", true)
	cfg.save(m.SAVE)
	m._sfx("click")
	refresh_ranked_card()
	m._refresh_home()
	m._show_page("home", false)
	m._say("已选择：排位赛 · %s" % String(m.ARENA_TITLE[mode]))


# ---------------- 改名 ----------------

func _build_rename() -> void:
	ren_card = m._popup_root("rename", "修改昵称", Vector2(640, 330))
	ren_edit = LineEdit.new()
	ren_edit.position = Vector2(40, 92)
	ren_edit.size = Vector2(560, 68)
	ren_edit.max_length = NF.MAX_LEN
	ren_edit.placeholder_text = "输入新昵称"
	ren_edit.add_theme_font_override("font", m.get("font"))
	ren_edit.add_theme_font_size_override("font_size", 30)
	ren_edit.add_theme_color_override("font_color", Color(0.05, 0.05, 0.09))
	ren_edit.add_theme_color_override("font_placeholder_color", Color(0.4, 0.42, 0.5))
	ren_edit.add_theme_stylebox_override("normal", m._box(Color(0.97, 0.93, 0.82), 14, Color(0.05, 0.05, 0.09), 5, 0))
	ren_edit.add_theme_stylebox_override("focus", m._box(Color(1.0, 0.97, 0.88), 14, Color(1.0, 0.78, 0.16), 5, 0))
	ren_edit.text_submitted.connect(func(_t: String) -> void: _rename_go())
	ren_card.add_child(ren_edit)
	ren_msg = _text(ren_card, "", 17, Vector2(40, 172), Color(0.75, 0.84, 1.0), 560, HORIZONTAL_ALIGNMENT_LEFT, 4)
	ren_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ren_msg.clip_text = false
	ren_msg.size = Vector2(560, 50)
	ren_ok = m._btn("确定", Vector2(200, 64), Color(1.0, 0.78, 0.16), 28, -0.06, 8)
	ren_ok.position = Vector2(220, 238)
	ren_ok.pressed.connect(_rename_go)
	ren_card.add_child(ren_ok)


func _rename_msg(s: String, bad: bool) -> void:
	ren_msg.text = s
	ren_msg.add_theme_color_override("font_color", Color(1.0, 0.55, 0.45) if bad else Color(0.6, 1.0, 0.6))


func _rename_go() -> void:
	if ren_busy:
		return
	var want: String = ren_edit.text.strip_edges()
	if want == my_name():
		m._close()
		return
	var why: String = NF.check(want)   # 手机先查一遍，服务器还会再查
	NF.unload()   # 查完就放掉词库，不占手机内存
	if why != "":
		_rename_msg(NF.reason_text(why), true)
		m._sfx("card")
		return
	if not bool(rk.call("available")):
		_rename_msg("排位服务器还没开通，暂时不能改名", true)
		return
	ren_busy = true
	ren_ok.disabled = true
	_rename_msg("正在检查…", false)
	rk.call("rename", want, _on_renamed)


func _on_renamed(r: Dictionary) -> void:
	ren_busy = false
	ren_ok.disabled = false
	if bool(r.get("ok", false)):
		var nm: String = String(r["name"])
		var net = m.get("net_ui")
		if net != null:
			net.set("player_name", nm)
			var cl = net.get("client")
			if cl != null:
				cl.set("my_name", nm)
		_set_plate_name()
		m._say("昵称已改成「%s」" % nm)
		open_profile("")
		return
	var why: String = String(r.get("why", r.get("err", "")))
	_rename_msg("连不上排位服务器，过一会儿再改" if why == "timeout" or why == "offline" else NF.reason_text(why), true)


func _report_tap(tag: String, btn: Button) -> void:
	btn.disabled = true
	rk.call("report", tag, func(r: Dictionary) -> void:
		if bool(r.get("ok", false)):
			m._say("已举报，谢谢！被多人举报的昵称会被重置")
		elif String(r.get("why", "")) == "games":
			m._say("打满 3 局联机后才能举报")
			btn.disabled = false
		else:
			m._say("举报没发出去，过一会儿再试")
			btn.disabled = false)


# ---------------- 大厅和 VS 卡片 ----------------

# 大厅左上角名牌：点了打开自己的主页；名牌上的徽章换成自己当前的段位牌（没有牌子保留原来的装饰徽章）
func decorate_home(tl: Control, deco: TextureRect, name_lab: Label) -> void:
	var g: Control = m._vgroup(tl, Rect2(0, 0, 306, 92))
	m._vtap(g, open_profile.bind(""))
	plate_badge = deco
	plate_name = name_lab
	_on_me_changed()


# 名牌上显示玩家自己的昵称（荒野乱斗大厅左上角就是玩家名）
func _set_plate_name() -> void:
	if plate_name != null and is_instance_valid(plate_name) and my_name() != "":
		plate_name.text = my_name()
		plate_name.clip_text = true
		plate_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS


func _on_me_changed() -> void:
	refresh_ranked_card()
	# 排行榜开着、第一次拿到自己的国家：补上“本国”按钮
	if m.get("popup") == "ranking" and board_cc_shown == "" and String(me().get("cc", "")) != "":
		_fill_board()
	_set_plate_name()
	if plate_badge == null or not is_instance_valid(plate_badge):
		return
	var bt: Texture2D = badge_tex(String(me().get("badge", "")))
	if bt != null:
		plate_badge.texture = bt
		plate_badge.size = Vector2(70, 70)
		plate_badge.position = Vector2(102, 8)   # S 牌的帽子和翅膀不顶到屏幕上沿、不压名字


# VS 卡片：右上角挂段位牌，名字条右上小国旗。联机局用服务器给的（人机也给了跟真人相近的牌），
# 离线人机局：自己用自己的，其他人按自己的牌子编一个相近的（每局固定，不会一闪一变）
func vs_rank(me_card: bool, idx: int) -> Dictionary:
	var net = m.get("net_ui")
	if net != null and net.has_method("vs_rank"):
		var r: Dictionary = net.call("vs_rank", idx)
		if not r.is_empty():
			return r
	var mine: Dictionary = {"badge": String(me().get("badge", "")), "pts": int(me().get("pts", RW.START_POINTS)), "cc": String(me().get("cc", ""))}
	if mine["cc"] == "" and OS.get_locale().contains("_"):
		mine["cc"] = OS.get_locale().get_slice("_", 1).left(2).to_upper()
	if me_card:
		return mine
	var rng := RandomNumberGenerator.new()
	var names: Array = m.get("match_names")
	rng.seed = hash(String(names[idx % names.size()]) if not names.is_empty() else str(idx))
	return RW.ghost_rank([mine], rng)


func vs_decorate(hold: Control, plate: Control, name_lab: Label, me_card: bool, idx: int) -> void:
	var r: Dictionary = vs_rank(me_card, idx)
	var bt: Texture2D = badge_tex(String(r.get("badge", "")))
	if bt != null:
		var b := _tex(hold, bt, Vector2(132, 2), Vector2(60, 60))
		b.pivot_offset = b.size * 0.5
		b.rotation_degrees = 6.0
	var ft: Texture2D = flag_tex(String(r.get("cc", "")))
	if ft != null:
		_tex(plate, ft, Vector2(146, 6), Vector2(28, 21))
		name_lab.size.x = 136.0
		name_lab.clip_text = true
