extends Node
const JellySkin = preload("res://scripts/zt_jelly_skin.gd")
# 大锅换规则的「菜谱」弹窗（大厅 → 选战场 → 大锅换规则卡上的「菜谱」按钮）。
#   · 20 道菜：自己做过/见过的菜显示食材、效果；没见过的只显示「？？？」（菜谱是隐藏的，要自己在锅里试出来）。
#   · 全球首创：联机对局里全世界第一个做出这道菜的玩家（排位中心记录，全服一样），显示国旗和昵称；
#     别人做出过、自己还没做过的菜，能看到菜名和首创者，但看不到食材。
# 本机记录在 user://zt_save.cfg [brew] r<编号>（2 = 自己队做出过，1 = 见过对手做）。界面风格用 zt_menu 的弹窗、卡片、字。

const K = preload("res://scripts/pvp/zt_brew_k.gd")
const ICON_DIR: String = "res://assets/zt/ui/brew/"
const FLAGS: String = "res://assets/zt/ui/flags/"

var m                      # zt_menu.gd
var rk: Node               # /root/ZtRank
var card: Panel
var body: Control
var list: VBoxContainer
var note: Label
var firsts: Dictionary = {}   # 菜谱编号 -> {name, cc}
var seq: int = 0


func attach(menu: Node) -> void:
	m = menu
	rk = load("res://scripts/pvp/pvp_rank_client.gd").find(menu.get_tree())
	card = m._popup_root("brew_book", "菜谱", Vector2(1120, 630))
	body = Control.new()
	card.add_child(body)
	(m.get("popups")["brew_book"] as Control).z_index = 70


func owns(name_: String) -> bool:
	return name_ == "brew_book"


func open() -> void:
	m._open("brew_book")


func _known() -> Dictionary:
	var out: Dictionary = {}
	var cfg := ConfigFile.new()
	if cfg.load("user://zt_save.cfg") == OK:
		for r in K.RECIPES:
			out[int(r["id"])] = int(cfg.get_value("brew", "r%d" % int(r["id"]), 0))
	return out


func fill(_name: String) -> void:
	for c in body.get_children():
		body.remove_child(c)
		c.queue_free()
	var known: Dictionary = _known()
	var n_known: int = 0
	for k in known:
		if int(known[k]) > 0:
			n_known += 1
	var cnt: Label = m._vl("%d / %d" % [n_known, K.RECIPES.size()], 26, Color(1, 1, 1), 6)
	cnt.position = Vector2(170, 18)
	body.add_child(cnt)
	note = m._vl("", 15, Color(0.75, 0.84, 1.0), 4)
	note.position = Vector2(30, 588)
	note.size = Vector2(1060, 26)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.clip_text = true
	body.add_child(note)
	_status("联机对局里全世界第一个做出这道菜的人，名字永久挂在菜谱上")
	list = m._scroll_list(body, Rect2(24, 76, 1078, 500))
	list.add_theme_constant_override("separation", 10)
	_rows(known)
	seq += 1
	var my: int = seq
	if rk == null or not bool(rk.call("available")):
		_status("排位服务器还没开通，暂时看不到全球首创")
		return
	rk.call("book", func(r: Dictionary) -> void:
		if my != seq or not is_instance_valid(list):
			return
		if r.has("err"):
			_status("连不上排位服务器，全球首创暂时看不到")
			return
		firsts.clear()
		for d in r.get("dishes", []):
			firsts[int(d["r"])] = d
		_rows(known))


func _status(s: String) -> void:
	if note != null and is_instance_valid(note):
		note.text = s


func _rows(known: Dictionary) -> void:
	for c in list.get_children():
		list.remove_child(c)
		c.queue_free()
	var row: HBoxContainer = null
	for i in K.RECIPES.size():
		if i % 2 == 0:
			row = HBoxContainer.new()
			row.add_theme_constant_override("separation", 12)
			list.add_child(row)
		row.add_child(_card(K.RECIPES[i], int(known.get(int(K.RECIPES[i]["id"]), 0))))


func _icon(path: String) -> Texture2D:
	return load(path) if ResourceLoader.exists(path) else null


func _tex(parent: Control, tex: Texture2D, pos: Vector2, size: Vector2) -> void:
	if tex == null:
		return
	var t := TextureRect.new()
	t.texture = tex
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.position = pos
	t.size = size
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(t)


func _card(r: Dictionary, how: int) -> Control:
	var id: int = int(r["id"])
	var mine: bool = how > 0
	var f: Dictionary = firsts.get(id, {})
	var p := Panel.new()
	p.custom_minimum_size = Vector2(526, 104)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var col: Color = Color(0.30, 0.22, 0.48) if mine else Color(0.20, 0.22, 0.31)
	# 果冻美术：深紫果冻长条（和好友/排行列表同一张图），做出过的菜亮一点；缺图照旧代码画
	var jrow: StyleBox = JellySkin.row()
	if jrow != null:
		p.add_theme_stylebox_override("panel", jrow)
		if mine:
			p.self_modulate = Color(1.25, 1.12, 1.35)
	else:
		p.add_theme_stylebox_override("panel", m._box(col, 14, Color(0.05, 0.05, 0.09), 4, 4))
	# 左边：菜的图（缺图时用两样食材的图；没做过就是问号框）
	var slot := Panel.new()
	slot.position = Vector2(10, 10)
	slot.size = Vector2(84, 84)
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var jtile: StyleBox = JellySkin.tile()
	slot.add_theme_stylebox_override("panel", jtile if jtile != null else m._box(Color(0.10, 0.11, 0.18), 12, Color(0, 0, 0, 0), 0, 0))
	p.add_child(slot)
	var dish_tex: Texture2D = _icon(ICON_DIR + "dish_%d.png" % id)
	if mine and dish_tex != null:
		_tex(slot, dish_tex, Vector2(2, 2), Vector2(80, 80))
	elif mine:
		_tex(slot, _icon(ICON_DIR + "ing_%s.png" % String(K.ING[int(r["a"])])), Vector2(2, 14), Vector2(42, 42))
		_tex(slot, _icon(ICON_DIR + "ing_%s.png" % String(K.ING[int(r["b"])])), Vector2(40, 28), Vector2(42, 42))
	else:
		var q: Label = m._vl("？", 46, Color(0.6, 0.66, 0.84), 6)
		q.position = Vector2(0, 8)
		q.size = Vector2(84, 66)
		q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		slot.add_child(q)
	# 菜名：自己做过或者全世界有人做出过才显示
	var title: String = String(r["name"]) if mine or not f.is_empty() else "？？？"
	var t: Label = m._vl(title, 24, Color(1.0, 0.86, 0.3) if mine else Color(1, 1, 1), 6)
	t.position = Vector2(106, 6)
	t.set_meta("zl_maxw", 230.0)
	p.add_child(t)
	var ing: String = ("%s + %s" % [ZtLang.t(String(K.ING_NAME[int(r["a"])])), ZtLang.t(String(K.ING_NAME[int(r["b"])]))]) if mine else ZtLang.t("还没做出过")
	var l2: Label = m._vl(ing, 16, Color(0.85, 0.9, 1.0), 4)
	l2.position = Vector2(108, 40)
	l2.set_meta("zl_maxw", 230.0)
	p.add_child(l2)
	var l3: Label = m._vl(String(r["desc"]) if mine else "在锅里试出这道菜就能看到效果", 14, Color(0.75, 0.8, 0.92), 4)
	l3.position = Vector2(108, 66)
	l3.size = Vector2(240, 22)
	l3.clip_text = true
	l3.set_meta("zl_maxw", 240.0)
	p.add_child(l3)
	# 右边：全球首创
	var h: Label = m._vl("全球首创", 14, Color(1.0, 0.78, 0.16), 4)
	h.position = Vector2(360, 12)
	h.set_meta("zl_maxw", 150.0)
	p.add_child(h)
	if f.is_empty():
		var none: Label = m._vl("还没人做出", 16, Color(0.6, 0.66, 0.8), 4)
		none.position = Vector2(360, 40)
		none.set_meta("zl_maxw", 150.0)
		p.add_child(none)
	else:
		var cc: String = String(f.get("cc", "")).to_lower()
		var x0: float = 360.0
		if cc.length() == 2 and ResourceLoader.exists(FLAGS + cc + ".png"):
			_tex(p, load(FLAGS + cc + ".png"), Vector2(360, 42), Vector2(30, 22))
			x0 = 396.0
		var nm := Label.new()   # 玩家昵称不翻译（和排行榜一样当名字原样显示）
		nm.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		nm.text = String(f.get("name", ""))
		nm.add_theme_font_override("font", ZtLang.font())
		nm.add_theme_font_size_override("font_size", 18)
		nm.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.09))
		nm.add_theme_constant_override("outline_size", 5)
		nm.position = Vector2(x0, 38)
		nm.size = Vector2(516.0 - x0, 28)
		nm.clip_text = true
		p.add_child(nm)
		var when := Label.new()
		when.text = Time.get_date_string_from_unix_time(int(f.get("t", 0)))
		when.add_theme_font_override("font", ZtLang.font())
		when.add_theme_font_size_override("font_size", 13)
		when.add_theme_color_override("font_color", Color(0.7, 0.76, 0.9))
		when.position = Vector2(360, 70)
		p.add_child(when)
	return p
