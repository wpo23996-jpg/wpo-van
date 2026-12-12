extends RefCounted
# 界面果冻化（2026-12-12）：按钮、弹窗面板换成用户出的果冻美术图（assets/zt/ui/jelly/，由 tools/jelly_ui/cut_base.py 从
# “UI 基准图”切出来）。九宫格拉伸：圆角、描边、左上角高光、底边厚度带都保持原图大小，只拉中间。
# 图不在时返回 null，调用方照旧用原来的纯色方块，不会出现空白或破图。

const DIR: String = "res://assets/zt/ui/jelly/"
const PLUM := Color(0.169, 0.086, 0.188)   # 规范里的梅子色描边 #2B1630
static var _cache: Dictionary = {}


static func _tex(file: String) -> Texture2D:
	if _cache.has(file):
		return _cache[file]
	var t: Texture2D = null
	if ResourceLoader.exists(DIR + file):
		t = load(DIR + file)
	_cache[file] = t
	return t


static func kind_for(col: Color) -> String:
	# 按原来按钮的底色归到最近的一种果冻按钮
	if col.a < 0.5:
		return ""
	if col.s < 0.22:
		if col.v > 0.85:
			return "cream"
		return "slate"
	var h: float = col.h * 360.0
	if h < 20.0 or h >= 330.0:
		return "red"
	if h < 70.0:
		return "yellow"
	if h < 160.0:
		return "green"
	if h < 250.0:
		return "blue" if col.v > 0.5 else "slate"
	return "purple"


static func button(col: Color, size: Vector2, state: String) -> StyleBox:
	var kind: String = kind_for(col)
	if kind == "":
		return null
	if kind == "cream":
		return panel("cream", state) if size.y >= 72.0 else null
	var hgt: int = 48
	if size.y >= 92.0:
		hgt = 96
	elif size.y >= 68.0:
		hgt = 72
	var t: Texture2D = _tex("btn_%s_%d.png" % [kind, hgt])
	if t == null:
		return null
	var sb := StyleBoxTexture.new()
	sb.texture = t
	var h: float = float(hgt)
	var round_ends: bool = kind in ["yellow", "purple", "slate"]   # 黄/紫/灰是两头全圆的胶囊（紫灰 2026-12-12 换正式图），其余是圆角方
	sb.texture_margin_left = h * (0.56 if round_ends else 0.44)
	sb.texture_margin_right = h * (0.5 if round_ends else 0.34)
	sb.texture_margin_top = h * 0.44
	sb.texture_margin_bottom = h * 0.48
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2 + h * 0.1   # 字放在底边厚度带上面
	if state == "pressed":
		sb.modulate_color = Color(0.86, 0.86, 0.9)
	elif state == "disabled":
		sb.modulate_color = Color(0.55, 0.55, 0.62)
	return sb


static func panel(kind: String, state: String = "normal") -> StyleBox:
	var t: Texture2D = _tex("panel_%s.png" % kind)
	if t == null:
		return null
	var sb := StyleBoxTexture.new()
	sb.texture = t
	if kind == "dark":
		# 基准图第二版：深面板没有标题栏；左上留住高光块，底下留住厚度带和影子
		sb.texture_margin_left = 56
		sb.texture_margin_right = 44
		sb.texture_margin_top = 56
		sb.texture_margin_bottom = 72
	else:
		sb.texture_margin_left = 56
		sb.texture_margin_right = 44
		sb.texture_margin_top = 56
		sb.texture_margin_bottom = 72
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 6
	sb.content_margin_bottom = 10
	if state == "pressed":
		sb.modulate_color = Color(0.88, 0.88, 0.9)
	elif state == "disabled":
		sb.modulate_color = Color(0.6, 0.6, 0.66)
	return sb


static func tile() -> StyleBox:
	# 大厅左右两列小块（情报/厨师/商店/工坊/排行/好友/战队/聊天）的深紫果冻底，第七批 ⑥ 的深色方块
	var t: Texture2D = _tex("tile_dark.png")
	if t == null:
		return null
	var sb := StyleBoxTexture.new()
	sb.texture = t
	sb.texture_margin_left = 22
	sb.texture_margin_right = 22
	sb.texture_margin_top = 22
	sb.texture_margin_bottom = 26
	return sb


static func _nine(file: String, l: int, t: int, r: int, b: int) -> StyleBox:
	var tx: Texture2D = _tex(file)
	if tx == null:
		return null
	var sb := StyleBoxTexture.new()
	sb.texture = tx
	sb.texture_margin_left = l
	sb.texture_margin_top = t
	sb.texture_margin_right = r
	sb.texture_margin_bottom = b
	return sb


static func row() -> StyleBox:
	# 好友/战队/排行列表的一行：⑦ 深紫果冻长条
	return _nine("row_dark.png", 22, 20, 22, 26)


static func bar(kind: String) -> StyleBox:
	# 进度条（第十批 22）：track = 深紫凹槽，yellow/green/red/blue = 填充条；高 32，两头圆的不拉伸
	var sb: StyleBox = _nine("bar_%s.png" % kind, 15, 10, 15, 10)
	if sb != null:
		sb.content_margin_left = 0
		sb.content_margin_right = 0
		sb.content_margin_top = 0
		sb.content_margin_bottom = 0
	return sb


static func input() -> StyleBox:
	# 输入框：⑦ 深紫凹槽
	var sb: StyleBox = _nine("input_box.png", 22, 20, 22, 22)
	if sb != null:
		sb.content_margin_left = 16
		sb.content_margin_right = 12
	return sb


const AVATARS: Array = ["captain_wobble", "fizzy", "madame_brulee", "jelly_jab", "grandpa_fruitcake", "brain_freeze", "molten", "floss"]


static func avatar(seed: String) -> String:
	# 人机/好友/排行的头像：8 个甜品英雄按名字固定挑一个（同一个名字每次都一样）
	return "res://assets/zt/ui/art/avatars/%s.png" % AVATARS[absi(seed.hash()) % AVATARS.size()]


static func close_icon() -> Texture2D:
	return _tex("btn_close.png")
