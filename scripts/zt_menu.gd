extends Control
# 灶台乱斗 front end: home, game modes, turret workshop and chef's shop, laid out after the UI paintings and built from
# the pieces tools/cut_ui_art.py cuts out of them. Everything the player keeps lives in user://zt_save.cfg.
const NAMES: Array = ["前厅入门竞技场", "烈焰烧烤竞技场", "食材加工工坊", "冰霜冷库竞技场", "中央料理竞技场", "地下酒窖迷宫", "焦糖甜品熔炉", "机械传送厨房", "终极御膳大殿", "首领挑战：鼠王角斗场", "中央抢奶酪 + 跨服偷袭", "主厨自由颠勺（厨神反击）", "无尽鼠潮 + 全球榜冲分"]
const Outfit = preload("res://scripts/zt_skin.gd")
const JellyPress = preload("res://scripts/zt_jelly_press.gd")
const JellySkin = preload("res://scripts/zt_jelly_skin.gd")
const LOBBY: String = "res://assets/zt/ui/lobby/"
const ARENA_NAMES: Dictionary = {
	"guard": ["前厅备餐台", "烧烤后巷", "冷库通道", "面点工坊", "海鲜档口", "深夜总厨房"],
	"cheese": ["金汤大厅", "香料市集", "奶酪地窖"],
	"soccer": ["绿茵厨房", "炙热烤箱场"],
	"stew": ["金汤大厅"],
	"brew": ["金汤大厅"], "ratking": ["鼠王巢穴"], "swap": ["绿茵厨房"]}
const ARENA_TITLE: Dictionary = {"guard": "灶台守卫战", "cheese": "奶酪争霸", "soccer": "奶酪足球", "stew": "把对手下锅", "brew": "大锅换规则", "ratking": "收买鼠王", "swap": "换身汤"}
const ARENA_ABOUT: Dictionary = {"guard": "动作塔防 · 建塔守住 5 波鼠潮", "cheese": "抢奶酪乱斗 · 毒雾缩圈，攒够 10 块", "soccer": "厨房球场 · 挥锅把大奶酪球拍进烤箱球门", "stew": "打成汤圆 · 扛回自家锅里，先下锅 5 个赢", "brew": "往大锅扔食材 · 凑成菜就改全场规则，先做出 5 道菜赢", "ratking": "抢奶酪乱斗 · 喂鼠王奶酪雇它咬对面，价高者得", "swap": "奶酪足球 · 捡换身汤泼中对手，开他的身体 8 秒"}
# 新玩法模式卡（用户 2026-12-11 选：做成独立模式卡）在战斗场景里借用一个基础模式的地图和规则，再挂一个玩法规则
const ARENA_BASE: Dictionary = {"stew": "cheese", "brew": "cheese", "ratking": "cheese", "swap": "soccer"}
const CARD_HUES: Array = [Color(0.2, 0.78, 0.95), Color(1.0, 0.6, 0.2), Color(0.45, 0.85, 0.4), Color(0.95, 0.45, 0.6), Color(0.65, 0.5, 0.98), Color(1.0, 0.8, 0.2)]
const BG_CODE: String = """
shader_type canvas_item;
uniform sampler2D pat : repeat_enable, filter_linear_mipmap;
uniform vec2 view = vec2(1280.0, 720.0);
void fragment() {
	vec2 uv = UV;
	// 2026-12-12 用户：大厅配色要和加载海报一致。改成海报的傍晚色：角色身后暖橙粉逆光，往四周过渡到洋红、深葡萄紫
	float d = length((uv - vec2(0.5, 0.56)) * vec2(1.0, 0.62));
	vec3 col = mix(vec3(0.99, 0.62, 0.44), vec3(0.78, 0.30, 0.52), smoothstep(0.0, 0.34, d));
	col = mix(col, vec3(0.30, 0.14, 0.40), smoothstep(0.30, 0.72, d));
	// 影片里的厨房暗纹（平底锅、奶酪、叉子、厨师帽……），保持斜向匀速滚动
	vec2 q = uv * view / 480.0;
	q -= TIME * vec2(0.012, 0.008);
	float mark = texture(pat, q).a;
	col = mix(col, vec3(1.0, 0.86, 0.92), mark * 0.08);
	COLOR = vec4(col, 1.0);
}
"""
const SAVE: String = "user://zt_save.cfg"
const DRAG_SCROLL = preload("res://scripts/zt_drag_scroll.gd")
const A: String = "res://assets/zt/"
const LOBBY_HERO: String = "hero_chef_lobby.glb"   # 大厅专用：机甲主厨骨骼版 + 照目标影片 C 做的待机动作 lobby_idle
const ART: String = "res://assets/zt/ui/art/"
# title, line under it, level it starts (0 opens the campaign grid), banner colour, map shown on the card
const MODES: Array = [
	["主线战役", "九间厨房，一路打到御膳大殿", 0, Color(1.0, 0.8, 0.22), 1],
	["首领挑战", "鼠王角斗场，三波定胜负", 10, Color(0.95, 0.42, 0.34), 10],
	["夺取奶酪", "中央抢奶酪，提防偷袭", 11, Color(0.4, 0.74, 0.98), 11],
	["厨神反击", "不建塔，只靠主厨一口锅", 12, Color(0.55, 0.86, 0.45), 12],
	["无尽鼠潮", "没有终点，看你撑到第几波", 13, Color(0.74, 0.56, 1.0), 13]]
# kind, name, damage, seconds between shots, range, painting
const TOWERS: Array = [
	["chili", "辣椒喷射器", 24.0, 0.42, 4.6, "art_chili.png"],
	["meat", "肉丸投石机", 54.0, 1.15, 6.3, "art_meat.png"],
	["honey", "蜂蜜罐", 14.0, 0.75, 5.0, "art_honey.png"]]
const SKINS: Array = [
	["classic", "经典白厨", 0, 0, "洁白厨师服 · 银黑铁锅"],
	["gold", "黄金厨神", 60, 2, "黄金铁锅与围巾 · 星光环绕"],
	["flame", "烈焰主厨", 40, 2, "深红战袍 · 铁锅燃着火"]]
# 新英雄（英雄线程按 tools/hero_pipeline 流程交付的）：加一个英雄只在这里加一行 hero.json 的路径。
# 名字、模型、大厅专属动作、朝向都读它的 hero.json；json 里可选写 "price"（宝石）、"rarity"（0 精良 1 史诗 2 传说）、"about"（一句介绍）。
const HERO_DEFS: Array = [
	"res://assets/zt/heroes/wine_cannon/hero.json",
	"res://assets/zt/heroes/captain_wobble/hero.json",   # 甜品英雄（2026-12-12）
	"res://assets/zt/heroes/madame_brulee/hero.json",   # 甜品英雄（2026-12-12）
	"res://assets/zt/heroes/jelly_jab/hero.json",   # 甜品英雄（2026-12-12）
	"res://assets/zt/heroes/fizzy/hero.json",   # 甜品英雄（2026-12-12）
	"res://assets/zt/heroes/grandpa_fruitcake/hero.json",   # 甜品英雄（2026-12-12）
	"res://assets/zt/heroes/brain_freeze/hero.json",   # 甜品英雄（2026-12-12）
	"res://assets/zt/heroes/molten/hero.json",   # 甜品英雄（2026-12-12）
	"res://assets/zt/heroes/floss/hero.json",   # 甜品英雄（2026-12-12）
]
const DESSERT_IDS: Array = ["captain_wobble", "madame_brulee", "jelly_jab", "fizzy", "grandpa_fruitcake", "brain_freeze", "molten", "floss"]
var hero_defs: Dictionary = {}   # 英雄 id -> hero.json 内容
var HEROES: Array = [
	["hero_mech_chef", "星际机甲主厨", 0, 2, "近战击飞 · 光子平底锅", "classic"],
	["hero_chili", "烈焰辣椒妹", 0, 1, "远程灼烧 · 爆辣火球", "flame"],
	["hero_honey", "蜂蜜重装大叔", 0, 1, "坦克减速 · 黄金蜂巢", "gold"],
	["hero_smoothie", "急冻冰沙师", 120, 2, "团队治疗 · 冰霜奶昔", "classic"],
	["hero_sushi", "寿司疾风忍", 180, 2, "高机动刺客 · 疾风瞬斩", "flame"]]
# 这四个还没有自己的模型（现在只是同一个厨师换颜色），用户决定（2026-12-11）先不在英雄页显示，等模型做好再从这里拿掉。数据和存档都保留
const HERO_HIDDEN: Array = ["hero_chili", "hero_honey", "hero_smoothie", "hero_sushi"]
var hero_id: String = "hero_mech_chef"
var owned_heroes: Array = ["hero_mech_chef", "hero_chili", "hero_honey"]
const RARITY: Array = [["精良", Color(0.25, 0.55, 0.98)], ["史诗", Color(0.66, 0.38, 0.98)], ["传说", Color(1.0, 0.72, 0.16)]]
const MODE_ART: Array = ["mode_campaign.png", "mode_boss.png", "mode_steal.png", "mode_chef.png", "mode_endless.png"]
const TIPS: Array = ["蜂蜜减速搭配辣椒火焰可触发焦糖炙烤暴击！", "肉丸砸中着火的老鼠会「铁板爆炒」，溅射更大", "蜂蜜减速后用肉丸砸中，会留下拔丝陷阱", "敲碎木箱能拿奶酪，油桶一敲就炸", "炮塔可以升两级，升满后外形会变"]
# 界面果冻化（2026-12-12）：描边从纯黑换成梅子色，深色面板从藏青换成葡萄紫（画风规范）
const INK := Color(0.169, 0.086, 0.188)
const NAVY := Color(0.227, 0.137, 0.314)
const SLATE := Color(0.306, 0.204, 0.44)
const CREAM := Color(0.97, 0.93, 0.82)
const YELLOW := Color(1.0, 0.78, 0.16)
const CORAL := Color(0.93, 0.42, 0.3)

var font: Font
var cfg := ConfigFile.new()
var cheese: int = 300
var gems: int = 20
var unlocked: int = 1
var stars: Array = []
var wk: Dictionary = {"chili": 1, "honey": 1, "meat": 1}
var skin: String = "classic"
var owned: Array = ["classic"]
var bg: TextureRect
var shade: ColorRect
var cheese_lab: Label
var gem_lab: Label
var back_tab: Button
var home_tab: Button
var help_btn: Button
var title_box: Control
var title_lab: Label
var title_ic: TextureRect   # 页面标题左边的小图标，按页面换（商店=甜品摊、工坊=打蛋器木勺…）
var toast: Label
var toast_t: float = 0.0
var pages: Dictionary = {}
var page: String = ""
var popups: Dictionary = {}
var popup: String = ""
var chef_pivot: Node3D
var chef_anim: AnimationPlayer
var chef_model: Node3D
var wk_sel: int = 0
var wk_root: Control
var wk_art: TextureRect
var wk_t: float = 0.0
var shop_root: Control
var wardrobe_info: Control
var level_grid: GridContainer
var loading: Control
var cur_mode: int = 0
var mode_cards: Array = []
var wk_cards: Array = []
var shop_cards: Array = []
var spin: Array = []
var home_star_fill: Panel
var home_star_lab: Label
var home_mode_pic: TextureRect
var mute_btn: Button
var muted: bool = false
var sfx_streams: Dictionary = {}
var sfx_players: Array = []
var points: int = 0
var home_bg: GradientTexture2D
var pay_info: Control
var gacha: Control
var stage_tex: GradientTexture2D
var live_bg: ColorRect
var live_mat: ShaderMaterial
var gear_btn: TextureButton
var arena_mode: String = "guard"
var arena_stage: int = 1
var home_spin: float = 0.0
var home_sway: float = 0.0
var home_drag: bool = false
var home_moved: float = 0.0
var home_mode_name: Label
var home_lv_lab: Label
var home_lv_fill: Panel
var sel_tabs: Dictionary = {}
var sel_row: HBoxContainer
var sel_scroll: ScrollContainer
var modes_lane: Control = null     # 选择战场页的左右滑动轨道（zt_drag_lane）
var modes_dots: Array = []
var modes_heads: Array = []         # 两个组名（经典模式 / 新玩法），后面的细线跟着译文宽度让开
var sel_info: Label
var sel_cards: Array = []
var pass_root: Control
var pass_cards: Array = []
var pass_buy_btn: Control = null    # 通行证页的「激活豪华版」按钮（点没激活的豪华奖励时让它跳一下，告诉玩家该点哪）
var pass_lane: Control = null       # 通行证的奖励轨道（scripts/zt_drag_lane.gd，可左右拖）
var pass_keep_x: float = NAN         # 重新铺页面（比如领完奖）时保留滑到的位置
var power_tap_ms: int = -100000      # 英雄升级按钮上次生效的时间（防手机双信号）
var home_chef_dot: Control = null   # 大厅「厨师」右上角原来的红色 !
var home_chef_up: Control = null    # 能升级时换成的绿色 +
var drag_block_until: int = 0       # 刚拖完轨道的这一下不算点击
var home_banner: Control
var pass_ult: Control
var guide_hand: TextureRect
var guide_tw: Tween
var demo_mode: bool = false
var vfont: FontVariation
var glow_tex: GradientTexture2D
var home_trophy_lab: Label
var home_pass_fill: Panel
var home_pass_tag: Label
var home_mode_sub: Label
var home_go_lab: Label
var home_go_diff: Label
var home_arr_l: TextureButton
var home_rank_lab: Label
var home_troph_lab: Label
var home_power_lab: Label
var home_diff_bar: Control
var home_diff_name: Label
var home_arr_r: TextureButton
var buy_pill: Control
var board_btn: Control
var pass_xp: int = 1740
var team_info: Control
var ranked: bool = false       # 当前选的是排位赛（只有奶酪争霸/足球有排位；用户 2026-12-11）
var rank_ui: Node = null        # 排行榜 / 玩家主页 / 段位牌（scripts/zt_rank_ui.gd）
var brew_book: Node = null      # 大锅换规则的菜谱弹窗（scripts/zt_brew_book.gd）
var battlelog_ui: Node = null   # 战绩记录 + 对局回放入口（scripts/zt_battlelog_ui.gd）
var home_plate: Array = []
var home_br: Control              # 大厅右下角组（rank_ui 在这里加排位赛入口）
var settings_info: Control


func _load() -> void:
	cfg.load(SAVE)
	cheese = int(cfg.get_value("wallet", "cheese", 300))
	gems = int(cfg.get_value("wallet", "gems", 20))
	unlocked = clampi(int(cfg.get_value("progress", "unlocked", 1)), 1, NAMES.size())
	stars = cfg.get_value("progress", "stars", [])
	while stars.size() < NAMES.size():
		stars.append(0)
	for k in wk.keys():
		wk[k] = clampi(int(cfg.get_value("workshop", k, 1)), 1, 5)
	skin = String(cfg.get_value("chef", "skin", "classic"))
	owned = cfg.get_value("chef", "owned", ["classic"])
	hero_id = String(cfg.get_value("chef", "hero_id", "hero_mech_chef"))
	owned_heroes = cfg.get_value("chef", "owned_heroes", ["hero_mech_chef", "hero_chili", "hero_honey"])
	if HERO_HIDDEN.has(hero_id):
		# 存档里出战的是暂时隐藏的角色：先换回机甲主厨（拥有记录不动，以后放出来还在）
		hero_id = "hero_mech_chef"
		if not owned.has(skin):
			skin = "classic"
	# 果冻改版（2026-12-12，协调者定）：大厅默认英雄换成甜品英雄 Captain Wobble。
	# 新老存档都只换这一次；玩家之后自己换回别的英雄就不再动（标记 chef/jelly_default_v1）
	if not bool(cfg.get_value("chef", "jelly_default_v1", false)):
		if not owned_heroes.has("captain_wobble"):
			owned_heroes.append("captain_wobble")
		hero_id = "captain_wobble"
		cfg.set_value("chef", "jelly_default_v1", true)
	points = int(cfg.get_value("bonus", "points", 0))
	cheese_lab.text = str(cheese)
	gem_lab.text = str(gems)
	_fill_diff_strip()


func _store(roll_from_cheese: int = -1, roll_from_gems: int = -1) -> void:
	cfg.set_value("wallet", "cheese", cheese)
	cfg.set_value("wallet", "gems", gems)
	cfg.set_value("progress", "unlocked", unlocked)
	cfg.set_value("progress", "stars", stars)
	for k in wk.keys():
		cfg.set_value("workshop", k, wk[k])
	cfg.set_value("chef", "skin", skin)
	cfg.set_value("chef", "owned", owned)
	cfg.set_value("chef", "hero_id", hero_id)
	cfg.set_value("chef", "owned_heroes", owned_heroes)
	cfg.set_value("bonus", "points", points)
	cfg.save(SAVE)
	# the counters roll to their new values instead of snapping
	_roll(cheese_lab, roll_from_cheese if roll_from_cheese >= 0 else cheese, cheese)
	_roll(gem_lab, roll_from_gems if roll_from_gems >= 0 else gems, gems)


func _roll(lab: Label, from: int, to: int) -> void:
	if from == to:
		lab.text = str(to)
		return
	var tw := lab.create_tween()
	tw.tween_method(_set_number.bind(lab), float(from), float(to), 0.6).set_ease(Tween.EASE_OUT)
	lab.pivot_offset = lab.size * 0.5
	lab.scale = Vector2(1.3, 1.3)
	var pop := lab.create_tween()
	pop.tween_property(lab, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _set_number(v: float, lab: Label) -> void:
	lab.text = str(int(round(v)))


func _box(col: Color, radius: int, border: Color = INK, bw: int = 5, depth: int = 0, skew: float = 0.0) -> StyleBoxFlat:
	# the house style: a thick dark outline, and for anything pressable a heavier lower edge that reads as thickness
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(radius)
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.border_width_bottom = bw + depth
	sb.skew = Vector2(skew, 0.0)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4 + depth
	sb.anti_aliasing_size = 1.5
	return sb


func _label(text: String, size: int, col: Color, outline: int = 10) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", INK)
	l.add_theme_constant_override("outline_size", outline)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _pic(file: String, pos: Vector2, size: Vector2) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load(file)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.position = pos
	t.size = size
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


func _btn(text: String, size: Vector2, col: Color, font_size: int, skew: float = 0.0, depth: int = 8) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = size
	b.size = size
	b.add_theme_font_override("font", font)
	b.add_theme_font_size_override("font_size", font_size)
	for st in ["normal", "hover", "pressed", "disabled"]:
		var jb: StyleBox = JellySkin.button(col, size, st)   # 有果冻美术图就用图，没有照旧纯色
		if jb != null:
			b.add_theme_stylebox_override(st, jb)
			continue
		var c: Color = col.darkened(0.12) if st == "pressed" else (col.darkened(0.5) if st == "disabled" else col)
		b.add_theme_stylebox_override(st, _box(c, 14, INK, 5, 3 if st == "pressed" else depth, skew))
	if (text == "×" or text == "✕") and JellySkin.close_icon() != null:
		# 关闭键整颗换成基准图里的红色叉叉软糖
		b.text = ""
		var empty := StyleBoxEmpty.new()
		for st in ["normal", "hover", "pressed", "disabled", "focus"]:
			b.add_theme_stylebox_override(st, empty)
		var xi := TextureRect.new()
		xi.texture = JellySkin.close_icon()
		xi.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		xi.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		xi.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		xi.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(xi)
	var bright: bool = col.v > 0.6 and col.s < 0.35
	for st in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color"]:
		b.add_theme_color_override(st, INK if bright else Color(1, 1, 1))
	b.add_theme_color_override("font_outline_color", INK)
	b.add_theme_constant_override("outline_size", 0 if bright else 10)
	b.focus_mode = Control.FOCUS_NONE
	bind_juicy_button(b)
	return b


func bind_juicy_button(b: BaseButton) -> void:
	b.button_down.connect(_btn_down.bind(b))
	b.button_up.connect(_btn_up.bind(b))


func _btn_down(b: Control) -> void:
	JellyPress.press(b)
	# a wash of white over the button while it is held
	if b is Button and not b.has_node("glint") and not ((b as Button).get_theme_stylebox("normal") is StyleBoxTexture) and (b as Button).text != "":
		var glint := Panel.new()
		glint.name = "glint"
		glint.add_theme_stylebox_override("panel", _box(Color(1, 1, 1, 0.22), 14, Color(0, 0, 0, 0), 0))
		glint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		glint.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(glint)


func _btn_up(b: Control) -> void:
	JellyPress.release(b)
	if b.has_node("glint"):
		var glint: Node = b.get_node("glint")
		b.remove_child(glint)
		glint.queue_free()
	_sparks(get_global_mouse_position())
	_sfx("click")


func _sparks(at: Vector2) -> void:
	# a ring of warm dots thrown out from the finger
	for i in 8:
		var dot := Panel.new()
		dot.add_theme_stylebox_override("panel", _box(Color(1.0, 0.86, 0.4), 6, Color(1.0, 0.6, 0.1), 1))
		dot.size = Vector2(10, 10)
		dot.position = at - Vector2(5, 5)
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dot.z_index = 60
		add_child(dot)
		var dir := Vector2.RIGHT.rotated(TAU * float(i) / 8.0 + 0.3)
		var tw := dot.create_tween()
		tw.set_parallel(true)
		tw.tween_property(dot, "position", at + dir * 52.0 - Vector2(5, 5), 0.3).set_ease(Tween.EASE_OUT)
		tw.tween_property(dot, "modulate:a", 0.0, 0.3)
		tw.chain().tween_callback(dot.queue_free)


func _stagger(nodes: Array, first: float = 0.1) -> void:
	# cards arrive one after another instead of all at once
	var i: int = 0
	for n in nodes:
		if not (n is Control) or not is_instance_valid(n):
			continue
		var c: Control = n
		c.pivot_offset = c.size * 0.5
		c.modulate.a = 0.0
		c.scale = Vector2(0.8, 0.8)
		var tw := c.create_tween()
		tw.tween_interval(first + 0.04 * float(i))
		tw.tween_property(c, "modulate:a", 1.0, 0.08)
		tw.parallel().tween_property(c, "scale", Vector2.ONE, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		i += 1


func _sfx_setup() -> void:
	for n in ["click", "upgrade", "coin"]:
		var path: String = "res://assets/zt/sfx/sfx_%s.wav" % n
		if ResourceLoader.exists(path):
			sfx_streams[n] = load(path)
	# 界面音效（Kenney Interface Sounds / Music Jingles，CC0）：匹配、VS、切页用
	var ui: Dictionary = {"join": "select_003.wav", "found": "jingle_found.ogg", "card": "drop_002.wav", "whoosh": "maximize_006.wav", "page": "switch_002.wav", "open": "open_001.wav", "pop": "pluck_002.wav"}
	for k in ui:
		var up: String = "res://assets/zt/sfx/ui/" + String(ui[k])
		if ResourceLoader.exists(up):
			sfx_streams[k] = load(up)
	for i in 6:
		var pl := AudioStreamPlayer.new()
		add_child(pl)
		sfx_players.append(pl)


func _sfx(n: String) -> void:
	if muted or not sfx_streams.has(n):
		return
	for pl in sfx_players:
		if not pl.playing:
			pl.stream = sfx_streams[n]
			pl.pitch_scale = randf_range(0.92, 1.08) if n == "click" else 1.0
			pl.play()
			return


func _toggle_mute() -> void:
	muted = not muted
	mute_btn.text = "静音" if muted else "声音"
	cfg.set_value("settings", "mute", muted)
	cfg.save(SAVE)


func _fx3(col: Color, add: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = col
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if add:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	return m


func _load_hero_defs() -> void:
	for path in HERO_DEFS:
		var d: Dictionary = ZtHero.load_def(String(path))
		var id: String = String(d.get("id", ""))
		if id == "" or hero_defs.has(id) or not ResourceLoader.exists(String(d.get("model", ""))):
			continue
		hero_defs[id] = d
		HEROES.insert(mini(1 + hero_defs.size() - 1, HEROES.size()), [id, String(d.get("name", id)), int(d.get("price", 0)), clampi(int(d.get("rarity", 1)), 0, 2), String(d.get("about", "新英雄")), "classic"])
	# 捏角色（试做）：玩家保存过自己捏的角色，就当一个免费英雄加进来（id = cc_player）
	if ZtCC.has_saved() and not hero_defs.has("cc_player"):
		# 用最新的零件规则重新生成一次（游戏更新后旧存档也跟着用新数值）
		var old: Dictionary = ZtHero.load_def(ZtCC.SAVE_PATH)
		ZtCC.save_def(ZtCC.load_cfg(), String(old.get("name", "我的角色")))
		var cd: Dictionary = ZtHero.load_def(ZtCC.SAVE_PATH)
		if String(cd.get("id", "")) == "cc_player" and ResourceLoader.exists(String(cd.get("model", ""))):
			hero_defs["cc_player"] = cd
			HEROES.insert(mini(1, HEROES.size()), ["cc_player", String(cd.get("name", "我的角色")), 0, 1, String(cd.get("about", "自己捏的角色")), "classic"])
	# 果冻改版（2026-12-12）：英雄页里 8 个甜品英雄排最前（按 DESSERT_IDS 顺序），旧人类英雄留在后面
	var front: Array = []
	for did in DESSERT_IDS:
		for h in HEROES:
			if String(h[0]) == did:
				front.append(h)
	var rest: Array = HEROES.filter(func(h): return not DESSERT_IDS.has(String(h[0])))
	HEROES = front + rest


func _hero_spawn(id: String) -> Node3D:
	# 按 hero.json 生成新英雄：统一成 1.85 米高、脚踩地面，循环播放它的大厅专属动作
	var d: Dictionary = hero_defs[id]
	var model: Node3D = ZtHero.spawn(d)
	if model == null:
		return null
	model.set_meta("lobby_rig", true)
	model.set_meta("hero_def", id)
	return model


func _hero_fit(model: Node3D) -> void:
	# 进场景树之后调用：按网格包围盒归一化高度并贴地，再播大厅动作
	var id: String = String(model.get_meta("hero_def", ""))
	var d: Dictionary = hero_defs.get(id, {})
	var hb := AABB()
	var hf := true
	for hn in model.find_children("*", "MeshInstance3D", true, false):
		var hmi: MeshInstance3D = hn
		if hmi.mesh == null or hmi.get_parent() is BoneAttachment3D:
			continue
		var hab: AABB = hmi.mesh.get_aabb()
		if hmi.skin == null:
			# 没蒙皮的网格跟着父节点的缩放走；蒙了皮的网格由骨骼决定大小，网格包围盒本身就是实际大小
			# （Mixamo 绑骨的英雄 Rig 节点缩放是 0.0059，乘进去会把人物放大三百倍，真机上就是那一大块棕色）
			hab = hmi.transform * hab
			var p: Node = hmi.get_parent()
			while p != null and p != model and p is Node3D:
				hab = (p as Node3D).transform * hab
				p = p.get_parent()
		hb = hab if hf else hb.merge(hab)
		hf = false
	if not hf and hb.size.y > 0.001:
		var sc: float = 1.85 * float(d.get("lobby_k", 1.0)) / hb.size.y
		model.scale = Vector3.ONE * sc
		model.position.y = -hb.position.y * sc
	var anim: AnimationPlayer = model.find_child("AnimationPlayer", true, false)
	if anim != null:
		var anims: Dictionary = d.get("anims", {})
		for key in ["lobby", "idle"]:
			var nm: String = String(anims.get(key, ""))
			if anim.has_animation(nm):
				anim.get_animation(nm).loop_mode = Animation.LOOP_LINEAR
				anim.play(nm)
				anim.advance(0.0)
				break


func _stage(show: float, with_chef: bool, skin_id: String = "classic", close: bool = false, plain: bool = false, lobby: bool = false, who: String = "") -> Dictionary:
	# lobby: the look of the target video, no glowing floor rings, only a soft shadow, and a halo over the head
	# A real 3D stage drawn at 768 px and shown smaller, so it stays sharp on a phone screen:
	# a metal drum with a lit ring, a column of light, three lights, and the chef standing on it.
	var px_size: int = 768
	# 手机屏幕比 1280x720 大（iPhone 横屏约 2532x1170），3D 小窗按真实屏幕倍数渲染，放大后不发糊（最多 2 倍）
	var win: Vector2 = Vector2(get_window().size) if is_inside_tree() else Vector2(1280, 720)
	var dpi_k: float = clampf(minf(win.x / 1280.0, win.y / 720.0), 1.0, 2.0)
	px_size = int(round(768.0 * dpi_k))
	var box := SubViewportContainer.new()
	box.stretch = false
	box.size = Vector2(px_size, px_size)
	box.scale = Vector2.ONE * (show / float(px_size))
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.size = Vector2i(px_size, px_size)
	box.add_child(vp)
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0, 0, 0, 0)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.62, 0.6, 0.85)
	e.ambient_light_energy = 0.55
	we.environment = e
	vp.add_child(we)
	# warm key from the front left, cool fill from the right, a hard cool rim from behind
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-42.0, -32.0, 0.0)
	key.light_color = Color(1.0, 0.93, 0.82)
	key.light_energy = 1.25
	key.shadow_enabled = true
	vp.add_child(key)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-12.0, 58.0, 0.0)
	fill.light_color = Color(0.6, 0.72, 1.0)
	fill.light_energy = 0.45
	vp.add_child(fill)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-28.0, 168.0, 0.0)
	rim.light_color = Color(0.6, 0.9, 1.0)
	rim.light_energy = 1.7
	vp.add_child(rim)
	var cam := Camera3D.new()
	cam.fov = 30.0
	vp.add_child(cam)
	if close:
		cam.look_at_from_position(Vector3(0.0, 1.55, 4.7), Vector3(0.0, 0.84, 0.0), Vector3.UP)
	else:
		cam.look_at_from_position(Vector3(0.0, 1.7, 6.5), Vector3(0.0, 0.74, 0.0), Vector3.UP)
	cam.current = true
	# the drum
	var drum := MeshInstance3D.new()
	var dm := CylinderMesh.new()
	dm.top_radius = 1.08
	dm.bottom_radius = 1.2
	dm.height = 0.26
	dm.radial_segments = 48
	drum.mesh = dm
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.42, 0.46, 0.6)
	metal.metallic = 0.55
	metal.roughness = 0.38
	drum.material_override = metal
	drum.position.y = -0.13
	vp.add_child(drum)
	var plate := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.92
	pm.bottom_radius = 0.92
	pm.height = 0.02
	pm.radial_segments = 48
	plate.mesh = pm
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.12, 0.14, 0.24)
	dark.metallic = 0.3
	dark.roughness = 0.5
	plate.material_override = dark
	plate.position.y = 0.006
	vp.add_child(plate)
	for ring in ([] if lobby else ([[1.12, 0.022, 0.012, 1.0]] if plain else [[0.99, 0.022, 0.012, 1.0], [1.2, 0.03, -0.24, 0.55]])):
		var r := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.outer_radius = float(ring[0])
		tm.inner_radius = float(ring[0]) - 0.07
		tm.rings = 64
		tm.ring_segments = 8
		r.mesh = tm
		r.material_override = _fx3(Color(0.45, 0.95, 1.0, float(ring[3])), false)
		r.scale.y = 0.35
		r.position.y = float(ring[2])
		vp.add_child(r)
	if stage_tex == null:
		var gr := Gradient.new()
		gr.set_color(0, Color(1, 1, 1, 0))
		gr.set_color(1, Color(1, 1, 1, 1))
		stage_tex = GradientTexture2D.new()
		stage_tex.gradient = gr
		stage_tex.fill_from = Vector2(0.5, 0.0)
		stage_tex.fill_to = Vector2(0.5, 1.0)
		stage_tex.width = 8
		stage_tex.height = 64
	var beam := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 1.25
	bm.bottom_radius = 0.95
	bm.height = 2.7
	bm.radial_segments = 48
	bm.cap_top = false
	bm.cap_bottom = false
	beam.mesh = bm
	var bmat: StandardMaterial3D = _fx3(Color(0.4, 0.9, 1.0, 0.13), true)
	bmat.albedo_texture = stage_tex
	beam.material_override = bmat
	beam.position.y = 1.36
	vp.add_child(beam)
	if plain:
		for extra in [drum, plate, beam]:
			vp.remove_child(extra)
			extra.free()
		e.ambient_light_color = Color(0.8, 0.86, 1.0)
		e.ambient_light_energy = 0.85
		key.light_color = Color(1.0, 0.98, 0.94)
		var pool := MeshInstance3D.new()
		var pool_m := CylinderMesh.new()
		pool_m.top_radius = 1.0
		pool_m.bottom_radius = 1.0
		pool_m.height = 0.01
		pool_m.radial_segments = 48
		pool.mesh = pool_m
		pool.material_override = _fx3(Color(0.35, 0.85, 1.0, 0.22), false)
		pool.position.y = 0.005
		if not lobby:
			vp.add_child(pool)
		cam.look_at_from_position(Vector3(0.0, 1.5, 5.9), Vector3(0.0, 0.84, 0.0), Vector3.UP)
	var out: Dictionary = {"box": box, "vp": vp, "pivot": null, "model": null, "anim": null}
	if with_chef:
		var blob := MeshInstance3D.new()
		var qm := PlaneMesh.new()
		qm.size = Vector2(1.5, 1.5)
		blob.mesh = qm
		var sh: StandardMaterial3D = _fx3(Color(0, 0, 0, 0.5), false)
		sh.albedo_texture = Outfit._spark()
		blob.material_override = sh
		blob.position.y = 0.02
		vp.add_child(blob)
		var pivot := Node3D.new()
		vp.add_child(pivot)
		var hid: String = who if who != "" else hero_id
		if hero_defs.has(hid):
			# 新英雄：模型、朝向、大厅专属动作都来自它的 hero.json
			var hm: Node3D = _hero_spawn(hid)
			if hm != null:
				pivot.add_child(hm)
				_hero_fit(hm)
				pivot.rotation.y = deg_to_rad(float(hero_defs[hid].get("lobby_yaw_deg", 20.0)))
				if lobby and LOBBY_HALO:
					_halo(vp)
				out["pivot"] = pivot
				out["model"] = hm
				out["anim"] = hm.find_child("AnimationPlayer", true, false)
				return out
		var want_glb: String = hid + ".glb"
		# 大厅：机甲主厨用带骨骼的版本，播放照目标影片做的待机动作（右手端锅、左手握拳、开步站、重心和上身慢慢换）
		var lobby_rig: bool = lobby and hid == "hero_mech_chef" and ResourceLoader.exists(A + LOBBY_HERO)
		if lobby_rig:
			want_glb = LOBBY_HERO
		var hero: bool = ResourceLoader.exists(A + want_glb)
		var model: Node3D = load(A + (want_glb if hero else "chef.glb")).instantiate()
		pivot.add_child(model)
		if hero:
			# Normalize height to 1.85m, ground to Y=0, and face front (+Z)
			var hb := AABB()
			var hf := true
			for hn in model.find_children("*", "MeshInstance3D", true, false):
				var hmi: MeshInstance3D = hn
				if hmi.mesh != null:
					var hab: AABB = _rel_xf(model, hmi) * hmi.mesh.get_aabb()
					hb = hab if hf else hb.merge(hab)
					hf = false
			if not hf and hb.size.y > 0.001:
				var hsc: float = 1.85 / hb.size.y
				model.scale = Vector3.ONE * hsc
				model.position.y = -hb.position.y * hsc
			if not lobby_rig:
				model.rotation_degrees.y = -90.0
		var anim: AnimationPlayer = model.find_child("AnimationPlayer", true, false)
		if anim != null and lobby_rig and anim.has_animation("lobby_idle"):
			anim.get_animation("lobby_idle").loop_mode = Animation.LOOP_LINEAR
			anim.play("lobby_idle")
			anim.advance(0.0)
			model.set_meta("lobby_rig", true)
			# 骨骼要等进场景后的第一帧才更新，先藏两帧，免得锅在原点闪一下
			model.visible = false
			get_tree().create_timer(0.1).timeout.connect(func() -> void:
				if is_instance_valid(model):
					model.visible = true)
			_pan_swirl(model)
		elif anim != null:
			for an in anim.get_animation_list():
				anim.get_animation(an).loop_mode = Animation.LOOP_LINEAR if (an == "walk" or an == "idle") else Animation.LOOP_NONE
			if anim.has_animation("idle"):
				anim.play("idle")
		if not hero:
			Outfit.apply(model, skin_id)
			Outfit.aura(model, skin_id)
		pivot.rotation.y = 0.35
		if lobby and LOBBY_HALO:
			_halo(vp)
		out["pivot"] = pivot
		out["model"] = model
		out["anim"] = anim
	return out


const PAN_RINGS_SHADER = """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 col : source_color = vec4(0.35, 0.95, 1.0, 1.0);
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float rings = 0.0;
	for (int i = 0; i < 3; i++) {
		float rr = 0.2 + float(i) * 0.28;
		rings += exp(-pow((r - rr) / 0.045, 2.0)) + 0.35 * exp(-pow((r - rr) / 0.12, 2.0));
	}
	float pulse = 0.8 + 0.2 * sin(TIME * 5.0);
	ALBEDO = col.rgb * 1.8;
	ALPHA = clamp(rings * pulse * smoothstep(1.0, 0.85, r), 0.0, 1.0) * col.a;
}
"""

const PAN_ARC_SHADER = """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 col : source_color = vec4(0.45, 1.0, 1.0, 1.0);
uniform float speed = 1.0;
uniform float off = 0.0;
uniform float span = 0.7;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float ang = atan(p.y, p.x) / 6.2831853 + 0.5;
	float head = fract(ang + TIME * speed + off);
	float tail = pow(smoothstep(1.0 - span, 1.0, head), 1.5) * smoothstep(1.0, 0.97, head);
	float band = exp(-pow((r - 0.86) / 0.035, 2.0)) + 0.4 * exp(-pow((r - 0.86) / 0.1, 2.0));
	ALBEDO = col.rgb * 1.8;
	ALPHA = clamp(band * tail * 2.2, 0.0, 1.0) * col.a;
}
"""


func _pan_swirl(model: Node3D) -> void:
	# 照目标影片：锅面上三圈发光同心圆在闪，锅上方两三道青色弧线绕着转（锅面中心是 Blender 里放的 pan_fx 空节点，局部 Y 朝锅口）
	var found: Array[Node] = model.find_children("pan_fx", "MeshInstance3D", true, false)
	if found.is_empty():
		return
	var at: Node3D = found[0]
	var rs := Shader.new()
	rs.code = PAN_RINGS_SHADER
	var disc := MeshInstance3D.new()
	var dm := PlaneMesh.new()
	dm.size = Vector2(0.3, 0.3)
	disc.mesh = dm
	var dmat := ShaderMaterial.new()
	dmat.shader = rs
	disc.material_override = dmat
	disc.position.y = 0.012
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	at.add_child(disc)
	var ars := Shader.new()
	ars.code = PAN_ARC_SHADER
	for i in 3:
		var arc := MeshInstance3D.new()
		var am := PlaneMesh.new()
		var w: float = 0.46 - float(i) * 0.05
		am.size = Vector2(w, w)
		arc.mesh = am
		var amat := ShaderMaterial.new()
		amat.shader = ars
		amat.set_shader_parameter("speed", 0.9 + float(i) * 0.35)
		amat.set_shader_parameter("off", float(i) * 0.37)
		amat.set_shader_parameter("span", 0.85 - float(i) * 0.15)
		amat.set_shader_parameter("col", Color(0.45, 1.0, 1.0, 0.95 - float(i) * 0.2))
		arc.material_override = amat
		arc.position.y = 0.03 + float(i) * 0.05
		arc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		at.add_child(arc)


func _halo(vp: SubViewport) -> void:
	# a glowing ring floating over the chef's head, bobbing gently
	var h := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.205
	tm.outer_radius = 0.225
	tm.rings = 48
	tm.ring_segments = 8
	h.mesh = tm
	h.material_override = _fx3(Color(0.6, 1.0, 1.0, 1.0), true)
	h.position = Vector3(0.0, 1.9, 0.0)
	h.rotation_degrees.x = 24.0
	vp.add_child(h)
	var glow := MeshInstance3D.new()
	var gm := TorusMesh.new()
	gm.inner_radius = 0.18
	gm.outer_radius = 0.255
	gm.rings = 48
	gm.ring_segments = 8
	glow.mesh = gm
	glow.material_override = _fx3(Color(0.3, 0.85, 1.0, 0.55), true)
	h.add_child(glow)
	var tw := h.create_tween().set_loops()
	tw.tween_property(h, "position:y", 1.94, 0.9).set_trans(Tween.TRANS_SINE)
	tw.tween_property(h, "position:y", 1.9, 0.9).set_trans(Tween.TRANS_SINE)


func _spin_kick(pivot: Node3D) -> void:
	if is_instance_valid(pivot):
		pivot.set_meta("kick", TAU)
		_sfx("click")


func _turn(pivot: Node3D, dt: float, idle: float) -> void:
	var kick: float = float(pivot.get_meta("kick", 0.0))
	var step: float = idle * dt
	if kick > 0.0:
		var take: float = minf(kick, TAU / 0.7 * dt)
		pivot.set_meta("kick", kick - take)
		step += take
	pivot.rotation.y += step


func _say(msg: String) -> void:
	toast.text = msg
	toast.visible = true
	toast.modulate.a = 1.0
	toast_t = 1.8
	# 提示条弹出：从 0.7 弹到 1（TRANS_BACK），不一下子出现
	toast.reset_size()
	toast.pivot_offset = toast.get_combined_minimum_size() * 0.5
	toast.scale = Vector2(0.7, 0.7)
	toast.create_tween().tween_property(toast, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _ready() -> void:
	_load_hero_defs()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Engine.time_scale = 1.0
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray(["PingFang SC", "Noto Sans CJK SC", "Microsoft YaHei", "sans-serif"])
	sf.font_weight = 900
	font = sf
	# 美术字：数字和英文用 Lilita One，中文用站酷快乐体（都是 SIL OFL 开源授权，可商用，授权文件在 assets/fonts/）。
	# 字库里没有的字再退回系统字体。
	var f_en: String = "res://assets/fonts/LilitaOne-Regular.ttf"
	var f_cn: String = "res://assets/fonts/ZCOOLKuaiLe-Regular.ttf"
	if ResourceLoader.exists(f_en) and ResourceLoader.exists(f_cn):
		var cn: FontFile = load(f_cn)
		var en: FontFile = load(f_en)
		var mix := FontVariation.new()
		mix.base_font = en
		mix.fallbacks = [cn, sf]
		font = mix
	font = ZtLang.font()   # 按当前语言换字体链（scripts/zt_lang.gd）
	_sfx_setup()
	live_bg = ColorRect.new()
	live_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	live_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	live_mat = ShaderMaterial.new()
	var bg_shader := Shader.new()
	bg_shader.code = BG_CODE
	live_mat.shader = bg_shader
	live_mat.set_shader_parameter("pat", load("res://assets/zt/ui/lobby_c/pattern_kitchen.png"))
	live_bg.material = live_mat
	add_child(live_bg)
	bg = TextureRect.new()
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	shade = ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	evo_ui = load("res://scripts/zt_evo_ui.gd").new()
	evo_ui.m = self
	add_child(evo_ui)
	_build_home()
	_build_pass()
	_build_modes()
	_build_workshop()
	_build_shop()
	_build_top()
	_build_levels()
	_build_wardrobe()
	_build_pay()
	_build_help()
	evo_ui.attach(self)
	_build_team()
	_build_social()
	_build_settings()
	toast = _label("", 26, Color(1, 1, 1), 8)
	# 提示条：深色圆角胶囊 + 粗黑描边，白字，放在屏幕中下方，不再是一行飘着的小黄字
	var tsb: StyleBoxFlat = _box(Color(0.1, 0.12, 0.2, 0.94), 26, INK, 4, 5)
	tsb.content_margin_left = 34
	tsb.content_margin_right = 34
	tsb.content_margin_top = 10
	tsb.content_margin_bottom = 14
	toast.add_theme_stylebox_override("normal", tsb)
	toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	toast.grow_vertical = Control.GROW_DIRECTION_BEGIN
	toast.offset_top = -170
	toast.offset_bottom = -110
	toast.z_index = 90
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.visible = false
	add_child(toast)
	_load()
	# 不要宝石的新英雄直接算已拥有
	for hid in hero_defs:
		if int(hero_defs[hid].get("price", 0)) <= 0 and not owned_heroes.has(hid):
			owned_heroes.append(hid)
	# 存档里选的是新英雄：大厅人物在读完存档后换成它
	if hero_defs.has(hero_id):
		_home_hero_swap()
	_store()
	muted = bool(cfg.get_value("settings", "mute", false))
	mute_btn.text = "静音" if muted else "声音"
	cur_mode = clampi(int(cfg.get_value("ui", "mode", 0)), 0, MODES.size() - 1)
	arena_mode = String(cfg.get_value("ui", "arena_mode", "guard"))
	if not ARENA_NAMES.has(arena_mode):
		arena_mode = "guard"
	arena_stage = clampi(int(cfg.get_value("ui", "arena_stage", 1)), 1, ARENA_NAMES[arena_mode].size())
	ranked = bool(cfg.get_value("ui", "ranked", false)) and arena_mode != "guard"
	if arena_mode == "guard":
		# 上次记下的关卡不能超过已解锁的关卡（旧版 boss / endless 卡会留下第 6 / 第 5 关）
		arena_stage = mini(arena_stage, clampi(int(cfg.get_value("arena", "guard_open", 1)), 1, ARENA_NAMES["guard"].size()))
	pass_xp = int(cfg.get_value("pass", "xp", 1740))
	_pass_migrate()
	_dress_home()
	_refresh_home()
	_show_page("home", true)
	# 刘海 / 灵动岛 / 底部横条：按系统安全区把按钮往里收，背景仍铺满全屏；折叠屏展开合上（窗口尺寸变化）时重新算
	get_viewport().size_changed.connect(_apply_safe)
	var scr: Node = get_node_or_null("/root/ZtScreen")
	if scr != null:
		scr.connect("changed", _apply_safe)
	_apply_safe.call_deferred()
	_home_enter_start.call_deferred()
	# 全球排行榜、玩家主页、段位牌：数据在我们自己的排位服务器（悉尼），见 scripts/pvp/pvp_rank_wire.gd
	rank_ui = load("res://scripts/zt_rank_ui.gd").new()
	add_child(rank_ui)
	rank_ui.attach(self)
	battlelog_ui = load("res://scripts/zt_battlelog_ui.gd").new()
	add_child(battlelog_ui)
	battlelog_ui.attach(self)
	brew_book = load("res://scripts/zt_brew_book.gd").new()
	add_child(brew_book)
	brew_book.attach(self)
	if not home_plate.is_empty():
		rank_ui.decorate_home(home_plate[0], home_plate[1], home_plate[2])
	for a in OS.get_cmdline_user_args():
		if a == "--demo":
			# 录像演示：引导手指会真的按下去，照影片的顺序走一遍
			demo_mode = true
		if a == "--full-tour":
			_run_full_tour()
		if a.begins_with("--page="):
			var want: String = a.substr(7)
			if want == "loading":
				_show_loading(0.78, false)
			elif want == "pay":
				_show_page("shop", true)
				_pay_open("300 宝石", "¥30", 300, "gem_2.png")
			elif want == "gacha":
				_show_page("shop", true)
				_gacha_run(["skin", "gold"], true)
			elif want == "cheese_select":
				arena_mode = "cheese"
				_show_page("modes", true)
			elif pages.has(want):
				_show_page(want, true)
			elif popups.has(want):
				if want == "levels":
					_show_page("modes", true)
				_open(want)
	if Engine.has_meta("zt_reopen_settings"):
		Engine.remove_meta("zt_reopen_settings")
		_open.call_deferred("settings")
	# 联机（scripts/pvp/pvp_menu_link.gd）：连接状态牌、选服务器地区、组队队伍码、真匹配；连不上自动退回人机
	net_ui = load("res://scripts/pvp/pvp_menu_link.gd").new()
	add_child(net_ui)
	net_ui.attach(self)


func _process(dt: float) -> void:
	if modes_lane != null and is_instance_valid(modes_lane) and modes_lane.is_visible_in_tree() and modes_dots.size() == 2:
		# 选择战场页底部两个小圆点：滑到哪一组哪个亮
		var lo_x: float = float(modes_lane.get("lo"))
		var tk: Control = modes_lane.get("track")
		var hi_x: float = float(modes_lane.get("hi"))
		var on_new: bool = lo_x < hi_x and tk != null and tk.position.x < (lo_x + hi_x) * 0.5
		(modes_dots[0] as Control).modulate = Color(1, 1, 1, 0.35 if on_new else 1.0)
		(modes_dots[1] as Control).modulate = Color(1.0, 0.84, 0.2, 1.0) if on_new else Color(1, 1, 1, 0.35)
		for gh in modes_heads:
			var hl: Control = gh as Control
			if is_instance_valid(hl) and hl.has_meta("line"):
				var ln: Control = hl.get_meta("line")
				var lx: float = hl.position.x + hl.size.x + 18.0
				ln.position.x = lx
				ln.size.x = maxf(0.0, float(ln.get_meta("end_x")) - lx)
	if chef_pivot != null:
		var lt: float = float(Time.get_ticks_msec()) * 0.001
		var br: float = sin(lt * 2.2)
		# 照目标影片：脚站稳不跳，只有很轻的呼吸，上身慢慢左右转一点
		var rigged: bool = chef_model != null and chef_model.has_meta("lobby_rig")
		chef_pivot.scale = Vector3(1.0, 1.0 + (0.0 if rigged else br * 0.006), 1.0)
		chef_pivot.position.y = 0.0
		var sway: float = 0.0 if rigged else sin(lt * 2.2) * 0.09
		chef_pivot.rotation.y += sway - home_sway
		home_sway = sway
		if not home_drag:
			chef_pivot.rotation.y += home_spin * dt
			home_spin = lerpf(home_spin, 0.0, 1.0 - exp(-dt * 3.5))
	if match_box != null and match_time_lab != null:
		match_t += dt
		match_time_lab.text = "%d:%02d" % [int(match_t) / 60, int(match_t) % 60]
	if live_bg.visible:
		live_mat.set_shader_parameter("view", get_viewport_rect().size)
	for sp in spin:
		if is_instance_valid(sp):
			_turn(sp, dt, 0.5)
	if wk_art != null and page == "workshop":
		wk_t += dt
		wk_art.position.y = 96.0 + sin(wk_t * 1.8) * 7.0
	if toast_t > 0.0:
		toast_t -= dt
		toast.modulate.a = clampf(toast_t / 0.4, 0.0, 1.0)
		if toast_t <= 0.0:
			toast.visible = false


var home_stage_box: SubViewportContainer


func _home_hero_swap() -> void:
	# 换出战英雄：大厅中间的人物整个换成新英雄（播它自己的大厅专属动作），旧的淡出、新的弹出来
	if home_stage_box == null or not is_instance_valid(home_stage_box):
		return
	var old: SubViewportContainer = home_stage_box
	var holder: Node = old.get_parent()
	var idx: int = old.get_index()
	var st: Dictionary = _stage(760.0, true, "classic", false, true, true)
	var box: SubViewportContainer = st["box"]
	holder.add_child(box)
	holder.move_child(box, idx)
	home_stage_box = box
	chef_pivot = st["pivot"]
	chef_model = st["model"]
	chef_anim = st["anim"]
	# 弹出来的动画绕着人物中心缩放。不能用 pivot_offset：手机上小窗是按屏幕倍数渲染再缩小显示的（scale 约 0.6），
	# 改了缩放中心人物就会整个偏到右下角（真机上切换角色后错位就是这个原因）。这里改成同时动缩放和位置，结束后位置、缩放都回到原值
	var s1: Vector2 = box.scale
	var p1: Vector2 = old.position if not old.has_meta("home_pos") else old.get_meta("home_pos")
	box.set_meta("home_pos", p1)
	box.pivot_offset = Vector2.ZERO
	box.modulate.a = 0.0
	box.scale = s1 * 0.86
	box.position = p1 + box.size * s1 * 0.07
	var tw := box.create_tween()
	tw.set_parallel(true)
	tw.tween_property(box, "modulate:a", 1.0, 0.16).set_delay(0.1)
	tw.tween_property(box, "scale", s1, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(0.1)
	tw.tween_property(box, "position", p1, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(0.1)
	var ot := old.create_tween()
	ot.tween_property(old, "modulate:a", 0.0, 0.12)
	ot.tween_callback(old.queue_free)


func _dress_home() -> void:
	if chef_model != null and not chef_model.has_meta("hero_def"):
		Outfit.apply(chef_model, skin)
		Outfit.aura(chef_model, skin)


# ---------- the bar every page shares

func _build_top() -> void:
	back_tab = _btn("", Vector2(104, 66), SLATE, 20, -0.12, 6)
	back_tab.position = Vector2(-12, -8)
	back_tab.add_child(_pic(ART + "icon_back.png", Vector2(38, 14), Vector2(34, 40)))
	back_tab.pressed.connect(_on_back)
	add_child(back_tab)
	title_box = Control.new()
	title_box.position = Vector2(122, 4)
	title_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(title_box)
	title_ic = _pic(ART + "icon_hat.png", Vector2(8, 6), Vector2(58, 44))
	title_box.add_child(title_ic)
	title_lab = _label("", 40, YELLOW, 12)
	title_lab.position = Vector2(74, -2)
	title_box.add_child(title_lab)
	var underline := ColorRect.new()
	underline.color = YELLOW
	underline.position = Vector2(0, 58)
	underline.size = Vector2(246, 4)
	title_box.add_child(underline)
	# money along the top right, as in the target video: slim dark pills, the coin / gem pictures cut from the video
	var bar := _corner(self, Control.PRESET_TOP_RIGHT, Vector2(1280, 0))
	top_bar = bar.get_parent()
	for it in [["coin", 860.0, 103.0], ["gem", 985.0, 104.0]]:
		var pill := _vpanel(bar, Rect2(float(it[1]), 18, float(it[2]), 32), Color(0.14, 0.24, 0.34, 0.72), 6)
		var num := _vl("0", 23, Color(1, 1, 1), 4)
		num.position = Vector2(22, 0)
		num.size = Vector2(float(it[2]) - 30.0, 32)
		num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		num.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		pill.add_child(num)
		_vs(bar, String(it[0]))
		if it[0] == "coin":
			cheese_lab = num
		else:
			gem_lab = num
	buy_pill = _vgroup(bar, Rect2(1091, 8, 116, 52))
	_vpanel(buy_pill, Rect2(1112, 18, 86, 32), Color(0.14, 0.24, 0.34, 0.72), 6)
	_vs(buy_pill, "gem_b")
	_vs(buy_pill, "plus_green")
	_vtap(buy_pill, _show_page.bind("shop", false))
	home_tab = _btn("", Vector2(100, 66), SLATE, 20, 0.12, 6)
	home_tab.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	home_tab.position = Vector2(-88, -8)
	home_tab.add_child(_pic(ART + "icon_home.png", Vector2(26, 14), Vector2(46, 38)))
	home_tab.pressed.connect(_go_home)
	add_child(home_tab)
	help_btn = _btn("?", Vector2(56, 50), CORAL, 26, 0.0, 6)
	help_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	help_btn.position = Vector2(-72, 8)
	help_btn.pressed.connect(_open.bind("help"))
	add_child(help_btn)
	gear_btn = _tile(LC + "gear.png", Vector2(59, 58), 0.0)
	gear_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	gear_btn.position = Vector2(1208 - 1280, 3)
	gear_btn.pressed.connect(_open.bind("settings"))
	add_child(gear_btn)
	mute_btn = _btn("声音", Vector2(84, 50), SLATE, 20, 0.0, 6)
	mute_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	mute_btn.position = Vector2(-570, 8)
	mute_btn.pressed.connect(_toggle_mute)
	add_child(mute_btn)


var top_bar: Control


func _safe_insets() -> Vector4:
	# 左、上、右、下 要让开的距离（界面坐标），由全局 ZtScreen（scripts/zt_screen.gd）按系统安全区算好
	var scr: Node = get_node_or_null("/root/ZtScreen")
	if scr == null:
		return Vector4.ZERO
	return scr.get("insets")


func _safe_shift(n: Control, dx: float, dy: float = 0.0) -> void:
	if n == null:
		return
	if not n.has_meta("safe_base"):
		n.set_meta("safe_base", n.position)
	n.position = Vector2(n.get_meta("safe_base")) + Vector2(dx, dy)


func _apply_safe() -> void:
	var ins: Vector4 = _safe_insets()
	for k in pages:
		var pr: Control = pages[k]
		pr.offset_left = ins.x
		pr.offset_top = ins.y
		pr.offset_right = -ins.z
		pr.offset_bottom = -ins.w
	_safe_shift(back_tab, ins.x, ins.y)
	_safe_shift(title_box, ins.x, ins.y)
	_safe_shift(home_tab, -ins.z, ins.y)
	_safe_shift(help_btn, -ins.z, ins.y)
	_safe_shift(gear_btn, -ins.z, ins.y)
	_safe_shift(mute_btn, -ins.z, ins.y)
	if top_bar != null:
		_safe_shift(top_bar, -ins.z, ins.y)
	_modes_fit.call_deferred()


func _modes_fit() -> void:
	# 选择战场的滑动轨道铺满整屏宽（宽屏 iPhone 两边不再被 1280 宽硬切），iPad 等高屏上下居中
	if modes_lane == null or not is_instance_valid(modes_lane):
		return
	var root: Control = modes_lane.get_parent()
	var ins: Vector4 = _safe_insets()
	var w: float = root.size.x + ins.x + ins.z
	var dy: float = maxf(0.0, (root.size.y - 720.0) * 0.45)
	modes_lane.position = Vector2(-ins.x, 108.0 + dy)
	modes_lane.size.x = w
	var tk: Control = modes_lane.get("track")
	var sw: float = float(modes_lane.get_meta("strip_w", 1280.0))
	# 卡片左右各留 ins.x / ins.z，滑到头时不会压进刘海
	var lo: float = minf(ins.x, w - sw - ins.z)
	modes_lane.set("lo", lo)
	modes_lane.set("hi", ins.x)
	if tk != null:
		tk.position.x = clampf(tk.position.x if tk.has_meta("fit_once") else ins.x, lo, ins.x)
		tk.set_meta("fit_once", true)
	for di in modes_dots.size():
		(modes_dots[di] as Control).position = Vector2(root.size.x * 0.5 - 48.0 + 56.0 * float(di), 672.0 + dy * 1.6)
	toast.offset_bottom = -110.0 - ins.w
	toast.offset_top = -170.0 - ins.w


func _go_home() -> void:
	if popup != "":
		_close()
	_show_page("home")


func _on_back() -> void:
	if popup != "":
		_close()
	else:
		_show_page("home")


func _page_root(name_: String) -> Control:
	var c := Control.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.visible = false
	add_child(c)
	pages[name_] = c
	return c


func _fade_vis(n: Control, on: bool, soft: bool) -> void:
	# 顶栏按钮跟着切页淡入淡出（0.16 秒），不一下子冒出来或消失
	if n == null:
		return
	if n.has_meta("fade_tw"):
		var old_tw: Tween = n.get_meta("fade_tw")
		if old_tw != null and old_tw.is_valid():
			old_tw.kill()
	if not soft:
		n.visible = on
		n.modulate.a = 1.0
		return
	if on == (n.visible and n.modulate.a > 0.99):
		return
	var tw := n.create_tween()
	n.set_meta("fade_tw", tw)
	if on:
		if not n.visible:
			n.modulate.a = 0.0
		n.visible = true
		tw.tween_property(n, "modulate:a", 1.0, 0.16).set_delay(0.06)
	else:
		tw.tween_property(n, "modulate:a", 0.0, 0.12)
		tw.tween_callback(n.hide)


func _show_page(name_: String, instant: bool = false) -> void:
	if page == name_:
		return
	if not instant:
		_sfx("page")
	var old: Control = pages.get(page, null)
	var bx: float = _safe_insets().x   # 页面的基准左边距（安全区）
	var now: Control = pages[name_]
	page = name_
	# 全游戏 UI 统一：高饱和宝蓝->电光蓝渐变 + 持续斜向滚动厨房暗纹（严禁不同界面配色割裂）
	var looks: Dictionary = {"home": ["", Color(0, 0, 0, 0), ""], "modes": ["", Color(0, 0, 0, 0), "选择战场"], "pass": ["", Color(0, 0, 0, 0), "厨神通行证"],
		"workshop": ["", Color(0.16, 0.05, 0.20, 0.18), "炮塔工坊"], "shop": ["", Color(0.16, 0.05, 0.20, 0.18), "厨神商店"], "ranked": ["", Color(0, 0, 0, 0), "排位赛"]}
	var blue: bool = String(looks[name_][0]) == ""
	live_bg.visible = blue
	bg.visible = not blue
	if not blue:
		bg.texture = load(String(looks[name_][0]))
	shade.color = looks[name_][1]
	if title_lab != null:
		title_lab.text = String(looks[name_][2])
		if title_ic != null:
			var tic: Dictionary = {"shop": LC + "shop_stall.png", "workshop": LC + "tools.png", "modes": LC + "trophy.png", "ranked": LC + "trophy.png"}
			title_ic.texture = load(String(tic.get(name_, ART + "icon_hat.png")))
		# 大厅和通行证照目标影片：通行证页自带「返回大厅」，右上是三个货币条加齿轮
		var lobby_bar: bool = name_ == "home" or name_ == "pass"
		var soft: bool = not instant
		_fade_vis(title_box, not lobby_bar, soft)
		_fade_vis(back_tab, not lobby_bar, soft)
		_fade_vis(home_tab, not lobby_bar, soft)
		help_btn.visible = false
		mute_btn.visible = false
		_fade_vis(gear_btn, lobby_bar, soft)
		_fade_vis(buy_pill, lobby_bar, soft)
	if name_ == "workshop":
		_fill_workshop()
	elif name_ == "shop":
		_fill_shop()
	elif name_ == "home":
		_refresh_home()
		_guide_hand_lobby()
	elif name_ == "modes":
		_fill_select()
	elif name_ == "pass":
		_fill_pass()
	elif name_ == "ranked" and rank_ui != null:
		rank_ui.refresh_ranked_card()
	if instant:
		if old != null:
			old.visible = false
		now.visible = true
		now.modulate.a = 1.0
		now.position.x = bx
		return
	if name_ != "home" and name_ != "pass":
		_hand_off()
	if (name_ == "pass" or name_ == "home") and old != null and (old == pages.get("home") or old == pages.get("pass")):
		# 照目标影片：旧页一下子淡出，新页从中间放大淡入（0.22 秒缩放切屏）
		var fade := create_tween()
		fade.tween_property(old, "modulate:a", 0.0, 0.1)
		fade.tween_callback(old.hide)
		now.visible = true
		now.position.x = bx
		now.modulate.a = 0.0
		now.pivot_offset = now.size * 0.5
		now.scale = Vector2(0.9, 0.9)
		var zin := create_tween()
		zin.set_parallel(true)
		zin.tween_property(now, "modulate:a", 1.0, 0.16).set_delay(0.06)
		zin.tween_property(now, "scale", Vector2.ONE, 0.22).set_delay(0.06).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		return
	# 切页：旧页 0.08 秒快速滑走淡出，新页随后从右边滑进来带一点回弹（0.22 秒），两页不会半透明叠在一起
	var back: bool = name_ == "home"
	if old != null:
		var out := create_tween()
		out.set_parallel(true)
		out.tween_property(old, "modulate:a", 0.0, 0.08)
		out.tween_property(old, "position:x", bx + (80.0 if back else -80.0), 0.08).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		out.chain().tween_callback(old.hide)
		out.chain().tween_callback(func() -> void: old.position.x = bx)
	now.visible = true
	now.modulate.a = 0.0
	now.position.x = bx + (-140.0 if back else 140.0)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(now, "modulate:a", 1.0, 0.1).set_delay(0.08)
	tw.tween_property(now, "position:x", bx, 0.22).set_delay(0.08).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if name_ == "modes":
		_stagger(sel_cards, 0.1)
	elif name_ == "workshop":
		_stagger(wk_cards, 0.1)
	elif name_ == "shop":
		_stagger(shop_cards, 0.1)
	elif name_ == "pass":
		_stagger(pass_root.get_children(), 0.1)


# ---------- home

func _tile(pic: String, size: Vector2, tilt: float) -> TextureButton:
	var b := TextureButton.new()
	b.texture_normal = load(pic)
	b.ignore_texture_size = true
	b.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	b.focus_mode = Control.FOCUS_NONE
	b.size = size
	b.pivot_offset = size * 0.5
	b.rotation_degrees = tilt
	bind_juicy_button(b)
	return b


func _corner(parent: Control, preset: int, origin: Vector2) -> Control:
	# lay pieces out in the 1280x720 coordinates of the target video, pinned to one edge or the middle,
	# so a wider phone only pushes the groups apart instead of stretching them
	var a := Control.new()
	a.set_anchors_preset(preset)
	a.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(a)
	var h := Control.new()
	h.position = -origin
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	a.add_child(h)
	return h


func _red_dot(parent: Control, pos: Vector2, text: String = "!", col: Color = Color(0.93, 0.2, 0.22)) -> void:
	var d := Panel.new()
	d.add_theme_stylebox_override("panel", _box(col, 14, Color(1, 1, 1), 3))
	d.position = pos
	d.size = Vector2(28, 28)
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(d)
	var l := _label(text, 19, Color(1, 1, 1), 4)
	l.size = Vector2(28, 27)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	d.add_child(l)


func _icon_tile(icon: String, text: String, size: Vector2, icon_rect: Rect2) -> Button:
	# small dark square with the picture sticking out of its top and a name along the bottom
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.size = size
	for sn in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(sn, _box(Color(0.13, 0.18, 0.29, 0.95) if sn != "pressed" else Color(0.09, 0.13, 0.22), 10, Color(0.04, 0.06, 0.12), 3, 3))
	b.add_child(_pic(icon, icon_rect.position, icon_rect.size))
	if text != "":
		var l := _label(text, 19, Color(1, 1, 1), 6)
		l.position = Vector2(0, size.y - 32)
		l.size = Vector2(size.x, 26)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.add_child(l)
	bind_juicy_button(b)
	return b


func _hexagon(parent: Control, center: Vector2, r: float, fill: Color, edge: Color) -> void:
	var pts := PackedVector2Array()
	for i in 6:
		pts.append(center + Vector2.RIGHT.rotated(TAU * float(i) / 6.0 + PI / 6.0) * r)
	var out := Polygon2D.new()
	var big := PackedVector2Array()
	for p in pts:
		big.append(center + (p - center) * (1.0 + 4.0 / r))
	out.polygon = big
	out.color = edge
	parent.add_child(out)
	var inner := Polygon2D.new()
	inner.polygon = pts
	inner.color = fill
	parent.add_child(inner)


func _shine(card: Control, every: float) -> void:
	# a pale streak that sweeps across a card now and then
	card.clip_contents = true
	var streak := Panel.new()
	streak.add_theme_stylebox_override("panel", _box(Color(1, 1, 1, 0.45), 0, Color(0, 0, 0, 0), 0, 0, -0.5))
	streak.size = Vector2(36, card.size.y)
	streak.position = Vector2(-80, 0)
	streak.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(streak)
	var tw := streak.create_tween().set_loops()
	tw.tween_interval(every)
	tw.tween_property(streak, "position:x", card.size.x + 60.0, 0.55).from(-80.0).set_trans(Tween.TRANS_SINE)


func _twinkle(parent: Control, at: Vector2, size: float, delay: float) -> void:
	var s := _pic("res://assets/kitchen/ui3/ic_star.png", at - Vector2(size, size) * 0.5, Vector2(size, size))
	s.pivot_offset = Vector2(size, size) * 0.5
	s.modulate = Color(1.0, 1.0, 0.85, 0.0)
	parent.add_child(s)
	var tw := s.create_tween().set_loops()
	tw.tween_interval(delay)
	tw.tween_property(s, "modulate:a", 1.0, 0.25)
	tw.parallel().tween_property(s, "scale", Vector2.ONE * 1.2, 0.25).from(Vector2.ONE * 0.3)
	tw.parallel().tween_property(s, "rotation", 0.8, 0.5).from(0.0)
	tw.tween_property(s, "modulate:a", 0.0, 0.3)
	tw.tween_interval(1.4)


func _build_home() -> void:
	# 大厅：逐项照目标影片 C 摆放（1280x720 坐标），模型以外的图标都取自影片，骷髅换成厨师帽
	var root := _page_root("home")
	var tl: Control = _corner(root, Control.PRESET_TOP_LEFT, Vector2(0, 0))
	var tr: Control = _corner(root, Control.PRESET_TOP_RIGHT, Vector2(1280, 0))
	var lc: Control = _corner(root, Control.PRESET_CENTER_LEFT, Vector2(0, 360))
	var mid: Control = _corner(root, Control.PRESET_CENTER, Vector2(640, 360))
	var bl: Control = _corner(root, Control.PRESET_BOTTOM_LEFT, Vector2(0, 720))
	var br: Control = _corner(root, Control.PRESET_BOTTOM_RIGHT, Vector2(1280, 720))
	# the hero (model), with a soft shadow and a halo
	var st: Dictionary = _stage(760.0, true, "classic", false, true, true)
	var box: SubViewportContainer = st["box"]
	box.position = Vector2(262, 0)
	mid.add_child(box)
	home_stage_box = box
	chef_pivot = st["pivot"]
	chef_model = st["model"]
	chef_anim = st["anim"]
	var touch := Control.new()
	touch.position = Vector2(470, 110)
	touch.size = Vector2(340, 500)
	touch.gui_input.connect(_hero_input)
	mid.add_child(touch)
	# top left: profile plate
	_vpanel(tl, Rect2(-14, -10, 396, 102), Color(0.17, 0.19, 0.24), 8, Color(0.08, 0.09, 0.12), 2, 2, -0.08)
	var face := _vpanel(tl, Rect2(20, 6, 82, 80), Color(0.1, 0.1, 0.13), 4)
	var av := _pic(LOBBY + "avatar.png", Vector2(3, 3), Vector2(76, 74))
	av.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	face.add_child(av)
	var plate_deco: TextureRect = _vs(tl, "rank_badge")
	var plate_name: Label = _vlab(tl, "实习厨神", 25, Rect2(176, 8, 160, 34), HORIZONTAL_ALIGNMENT_LEFT)
	_vs(tl, "trophy_small")
	home_trophy_lab = _vlab(tl, VTXT["trophy_note"], 12, Rect2(194, 42, 60, 18), HORIZONTAL_ALIGNMENT_LEFT, Color(1.0, 0.8, 0.25), 3)
	var track := _vpanel(tl, Rect2(112, 63, 194, 21), Color(0.14, 0.18, 0.27), 2)
	home_lv_fill = _vpanel(track, Rect2(0, 0, 73, 21), Color(0.92, 0.64, 0.26), 2)
	home_star_lab = _vlab(track, "28/52", 16, Rect2(70, 0, 80, 21), HORIZONTAL_ALIGNMENT_CENTER, Color(1, 1, 1), 4)
	home_plate = [tl, plate_deco, plate_name]   # 点名牌开玩家主页、名牌徽章换成段位牌（rank_ui 建好后接上）
	var coins := _vgroup(tl, Rect2(316, 38, 58, 50))
	_vpanel(coins, Rect2(316, 38, 58, 50), Color(0.12, 0.13, 0.18), 4)
	_vs(coins, "coin_stack")
	_vtap(coins, _show_page.bind("shop", false))
	var chest := _vgroup(tl, Rect2(386, -10, 98, 102))
	_vpanel(chest, Rect2(386, -10, 98, 102), Color(0.17, 0.19, 0.24), 8, Color(0.08, 0.09, 0.12), 2, 2, -0.08)
	_vs(chest, "chest_pink")
	_vtap(chest, _show_page.bind("shop", false))
	_twinkle(tl, Vector2(468, 14), 16.0, 0.6)
	# top right under the money: task board, ranking
	var board := _vgroup(tr, Rect2(1193, 73, 69, 71))
	_vs(board, "clipboard")
	_vtap(board, _show_page.bind("pass", false))
	var rank := _vgroup(tr, Rect2(1180, 147, 96, 86))
	_vpanel(rank, Rect2(1180, 160, 84, 72), Color(0.22, 0.27, 0.36), 6, Color(0.08, 0.1, 0.14), 2, 3, -0.06)
	_tile_icon(_vs(rank, "trophy"), Rect2(1180, 160, 84, 72), rank)
	_vlab(rank, VTXT["rank"], 18, Rect2(1180, 200, 84, 26))
	_vs(rank, "red_dot")
	_vtap(rank, _open_ranking)
	# 照荒野乱斗大厅右侧：好友、战队、聊天三块（和左边的块同样式），点进去是 _build_social 的三个弹窗
	var rtiles: Array = [["friends", "好友", LC + "person.png"], ["club", "战队", LC + "row_badge.png"], ["chat", "聊天", ""]]
	var ry: float = 262.0
	for it in rtiles:
		var g := _vgroup(tr, Rect2(1159, ry - 30.0, 110, 100))
		_vpanel(g, Rect2(1159, ry, 104, 66), Color(0.22, 0.26, 0.35), 6, Color(0.08, 0.1, 0.14), 2, 3, -0.06)
		var ip: String = _icon_path(String(it[0]), String(it[2]))
		if ip != "":
			var rti := _pic(ip, Vector2(16, -6), Vector2(76, 62))
			g.add_child(rti)
			_tile_icon(rti, Rect2(1159, ry, 104, 66), g)
		_vlab(g, String(it[1]), 19, Rect2(1159, ry + 38, 104, 26))
		_vtap(g, _open.bind(String(it[0])))
		ry += 92.0
	# 英雄头顶：段位六边形 + 奖杯数黑条 + 战力等级六边形（荒野乱斗是「RANK 25 | 🏆544 | 等级 8」）
	var tb := Control.new()
	tb.position = Vector2(508, 78)
	tb.scale = Vector2(1.2, 1.2)
	tb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid.add_child(tb)
	var bar := _vpanel(tb, Rect2(40, 10, 150, 38), Color(0.16, 0.08, 0.12, 0.92), 4, Color(0.05, 0.03, 0.05), 2)
	bar.add_child(_pic(LC + "trophy_small.png", Vector2(26, 7), Vector2(28, 24)))
	home_troph_lab = _vl("0", 24, Color(1, 1, 1), 5)
	home_troph_lab.position = Vector2(56, 0)
	home_troph_lab.size = Vector2(80, 38)
	home_troph_lab.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bar.add_child(home_troph_lab)
	var rk := _pic(LC + "lv_hex.png", Vector2(0, 0), Vector2(56, 60))
	tb.add_child(rk)
	home_rank_lab = _vl("1", 24, Color(1, 1, 1), 5)
	home_rank_lab.size = Vector2(56, 60)
	home_rank_lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	home_rank_lab.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	rk.add_child(home_rank_lab)
	var pw := _pic(LC + "hex_dark.png", Vector2(176, 2), Vector2(52, 56))
	tb.add_child(pw)
	var pwt := _vl("等级", 11, Color(0.9, 0.9, 0.95), 0)
	pwt.position = Vector2(0, 6)
	pwt.size = Vector2(52, 14)
	pwt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pw.add_child(pwt)
	home_power_lab = _vl("1", 24, Color(1, 1, 1), 5)
	home_power_lab.position = Vector2(0, 14)
	home_power_lab.size = Vector2(52, 40)
	home_power_lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	home_power_lab.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pw.add_child(home_power_lab)
	# left edge: three dark tiles, the picture sticking out of the top
	var tiles: Array = [["chef_hat", VTXT["chef"], 220.0, "wardrobe", true], ["shop_stall", "商店", 325.0, "shop", false], ["tools", "工坊", 430.0, "workshop", true]]
	for it in tiles:
		var ty: float = float(it[2])
		var g := _vgroup(lc, Rect2(17, ty - 34, 118, 100))
		_vpanel(g, Rect2(17, ty, 104, 66), Color(0.22, 0.26, 0.35), 6, Color(0.08, 0.1, 0.14), 2, 3, -0.06)
		_tile_icon(_vs(g, String(it[0])), Rect2(17, ty, 104, 66), g)
		_vlab(g, String(it[1]), 19, Rect2(17, ty + 38, 104, 26))
		if it[4]:
			var rdot: TextureRect = _vs(g, "red_dot", Vector2(96, ty - 15))
			if it[3] == "wardrobe":
				home_chef_dot = rdot
				# 奶酪币够给某个英雄升级时，「厨师」右上角换成绿色「+」并轻轻跳动（照这类手游的可升级提示）
				var up_dot := Panel.new()
				up_dot.add_theme_stylebox_override("panel", _box(Color(0.22, 0.78, 0.25), 16, Color(1, 1, 1), 3))
				up_dot.position = Vector2(92, ty - 20) - (g.position if g.has_meta("v") else Vector2.ZERO)
				up_dot.size = Vector2(38, 38)
				up_dot.pivot_offset = Vector2(19, 19)
				up_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
				var upl := _label("+", 32, Color(1, 1, 1), 6)
				upl.size = Vector2(38, 36)
				upl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				upl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
				up_dot.add_child(upl)
				g.add_child(up_dot)
				var utw := up_dot.create_tween().set_loops()
				utw.tween_property(up_dot, "scale", Vector2(1.18, 1.18), 0.35).set_trans(Tween.TRANS_SINE)
				utw.tween_property(up_dot, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_SINE)
				utw.tween_interval(0.6)
				home_chef_up = up_dot
		if it[3] == "wardrobe":
			_vtap(g, _open.bind("wardrobe"))
		else:
			_vtap(g, _show_page.bind(String(it[3]), false))
	evo_ui.lobby_tile(lc)
	# invite slots either side of the hero
	for cx in [353.0, 917.0]:
		var g := _vgroup(mid, Rect2(cx - 80.0, 188, 160, 214))
		var bub := _vpanel(g, Rect2(cx - 79.0, 212, 158, 53), Color(1, 1, 1), 3, Color(0.82, 0.86, 0.9), 1, 2)
		var tail := Polygon2D.new()
		tail.polygon = PackedVector2Array([Vector2(66, 50), Vector2(84, 50), Vector2(80, 66), Vector2(86, 72), Vector2(72, 86), Vector2(74, 66)])
		tail.color = Color(1, 1, 1)
		bub.add_child(tail)
		if ResourceLoader.exists(LC + "invite_bubble.png"):
			# 果冻版奶油气泡（第十批 24）：图自带尖角，代码画的白框和尖角不要了
			bub.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
			tail.visible = false
			bub.add_child(_pic(LC + "invite_bubble.png", Vector2(0, -3), Vector2(158, 63)))
		var bl2 := _vl("邀请", 26, Color(0.17, 0.18, 0.22), 0)
		bl2.add_theme_constant_override("shadow_offset_y", 0)
		bl2.size = Vector2(158, 53)
		bl2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		bl2.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		bub.add_child(bl2)
		var tag := _vpanel(g, Rect2(cx - 18.0, 190, 101, 22), Color(0.23, 0.68, 0.25), 2)
		var tg := _vl(VTXT["invite_tag"], 13, Color(1, 1, 1), 2)
		tg.size = Vector2(101, 22)
		tg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tg.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		tag.add_child(tg)
		# 荒野乱斗的空位是半透明白色圆角方块，中间一个白色加号（不是圆圈）
		if ResourceLoader.exists(LC + "invite_plus.png"):
			# 果冻版：绿色圆果冻加号（第七批 ⑥），用户 2026-12-12：加号和搜索也要改成果冻
			g.add_child(_pic(LC + "invite_plus.png", Vector2(cx - 40.0, 309) - g.position, Vector2(80, 80)))
		else:
			var ring := _vpanel(g, Rect2(cx - 40.0, 309, 80, 80), Color(1, 1, 1, 0.30), 10, Color(1, 1, 1, 0.75), 3)
			var plus := _vl("+", 54, Color(1, 1, 1), 0)
			plus.position = Vector2(0, -4)
			plus.size = Vector2(80, 80)
			plus.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			plus.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			ring.add_child(plus)
		_vtap(g, _open.bind("team"))
		# 荒野乱斗的空位下面还有一个放大镜方块（搜索玩家）；联机没接，点了只提示
		var sg := _vgroup(mid, Rect2(cx - 40.0, 412, 80, 80))
		if ResourceLoader.exists(LC + "invite_search.png"):
			sg.add_child(_pic(LC + "invite_search.png", Vector2.ZERO, Vector2(80, 80)))
		else:
			var sq := _vpanel(sg, Rect2(cx - 40.0, 412, 80, 80), Color(1, 1, 1, 0.30), 10, Color(1, 1, 1, 0.75), 3)
			sq.add_child(_pic(_icon_path("search"), Vector2(14, 14), Vector2(52, 52)))
		_vtap(sg, func(): set_meta("social_search", true); _open("friends"))
	# bottom left: the pass card
	home_banner = _vgroup(bl, Rect2(10, 556, 354, 140))
	var banner: Panel = _vjelly(home_banner, Rect2(20, 580, 330, 115), YELLOW)
	if banner == null:
		banner = _vgrad(home_banner, Rect2(20, 580, 330, 115), Color(0.98, 0.82, 0.36), Color(0.95, 0.74, 0.25), 6, Color(0.62, 0.4, 0.1), 2)
		_shine(banner, 2.4)
	_vlab(home_banner, "厨神通行证", 30, Rect2(124, 588, 200, 42), HORIZONTAL_ALIGNMENT_LEFT)
	var pbar := _vpanel(home_banner, Rect2(95, 652, 245, 26), Color(0.2, 0.23, 0.31), 2)
	home_pass_fill = _vpanel(pbar, Rect2(0, 0, 57, 26), Color(0.94, 0.64, 0.2), 2)
	if JellySkin.bar("track") != null:   # 果冻进度条（第十批 22）
		pbar.add_theme_stylebox_override("panel", JellySkin.bar("track"))
		home_pass_fill.add_theme_stylebox_override("panel", JellySkin.bar("green"))
	home_lv_lab = _vlab(pbar, "Lv.18", 21, Rect2(62, 0, 80, 26), HORIZONTAL_ALIGNMENT_CENTER, Color(1, 1, 1), 4)
	_vs(home_banner, "hex_dark")
	var lvtag := _vpanel(home_banner, Rect2(280, 567, 82, 30), Color(0.79, 0.27, 0.22), 2, Color(0.45, 0.1, 0.08), 1)
	home_pass_tag = _vlab(lvtag, "Lv.18", 20, Rect2(0, 0, 82, 30), HORIZONTAL_ALIGNMENT_CENTER, Color(1, 1, 1), 4)
	_vs(home_banner, "medal")
	_twinkle(bl, Vector2(30, 572), 20.0, 0.3)
	_vtap(home_banner, _pass_banner_tap)
	# bottom right: current mode, pick button, start button
	home_br = br
	var mg := _vgroup(br, Rect2(988, 480, 282, 118))
	var mode := _vpanel(mg, Rect2(992, 502, 276, 94), Color(0.2, 0.25, 0.34), 3, Color(0.05, 0.06, 0.1), 2)
	var mode_tile: StyleBox = JellySkin.tile()
	if mode_tile != null:   # 模式框：深紫果冻底块，顶上一条半透明深色时间条
		mode.add_theme_stylebox_override("panel", mode_tile)
		_vpanel(mode, Rect2(8, 5, 260, 20), Color(0.10, 0.04, 0.14, 0.55), 6)
	else:
		_vpanel(mode, Rect2(2, 2, 272, 22), Color(0.02, 0.02, 0.04), 2)
	var left_t := _vl("剩余时间：14天", 15, Color(0.82, 0.84, 0.88), 0)
	left_t.position = Vector2(80, 2)
	left_t.size = Vector2(150, 22)
	left_t.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	mode.add_child(left_t)
	if ResourceLoader.exists(LC + "clock.png"):   # 剩余时间前面一个小闹钟（第十批 24）
		left_t.position.x = 64.0
		mode.add_child(_pic(LC + "clock.png", Vector2(220, 1), Vector2(19, 23)))
	home_mode_name = _vl("灶台守卫战", 25, Color(1, 1, 1), 5)
	home_mode_name.position = Vector2(14, 26)
	home_mode_name.set_meta("zl_maxw", 178.0)   # 外语模式名别压到右边的人数框
	mode.add_child(home_mode_name)
	home_mode_sub = _vl("4人联机", 18, Color(1.0, 0.40, 0.22), 4)   # 荒野乱斗活动卡的副标题是红橙色
	home_mode_sub.position = Vector2(14, 58)
	home_mode_sub.set_meta("zl_maxw", 178.0)
	mode.add_child(home_mode_sub)
	if ResourceLoader.exists("res://assets/zt/ui/jelly/sq_purple.png"):   # 右边人数小方块：深紫果冻（第十批 24）
		mode.add_child(_pic("res://assets/zt/ui/jelly/sq_purple.png", Vector2(194, 24), Vector2(76, 66)))
	else:
		_vpanel(mode, Rect2(196, 24, 78, 68), Color(0.15, 0.41, 0.74), 2)
	_vs(mg, "person")
	_vlab(mg, "+45", 21, Rect2(1190, 566, 76, 28))
	home_mode_pic = _vs(mg, "mode_badge")
	_vtap(mg, _show_page.bind("modes", false))
	# 照荒野乱斗大厅：活动卡放在对战按钮左边、和按钮一样高，点活动卡进选模式；没有单独的「选择」按钮。
	# 活动卡右上角压一个蓝色 i 圆标（和它一样）
	mg.position += Vector2(-296.0, 103.0)
	var info_g := _vgroup(br, Rect2(936, 586, 51, 48))
	_vs(info_g, "info", Vector2(948, 589))
	_vtap(info_g, _show_page.bind("modes", false))
	var go := _vgroup(br, Rect2(985, 605, 274, 95))
	# 照荒野乱斗大厅的对战按钮：黄底、白字粗黑边、左边一个奖励图标，底部一条黑底，靠右写「难度：疯狂」
	var gp: Panel = _vjelly(go, Rect2(985, 605, 274, 95), YELLOW)
	var jelly_go: bool = gp != null
	if not jelly_go:
		gp = _vgrad(go, Rect2(985, 605, 274, 95), Color(1.0, 0.88, 0.22), Color(0.98, 0.78, 0.10), 6, Color(0.05, 0.05, 0.07), 3)
		_vpanel(gp, Rect2(3, 66, 268, 26), Color(0.06, 0.06, 0.08), 3)
	# 2026-12-12 去掉按钮上的奶酪图（和果冻主题不符），字居中
	home_go_lab = _vlab(go, "开始对战", 42, Rect2(995, 605, 254, 62), HORIZONTAL_ALIGNMENT_CENTER, Color(1, 1, 1), 10)
	home_go_diff = _vlab(go, "", 18, Rect2(995, 671, 252, 26), HORIZONTAL_ALIGNMENT_RIGHT, INK if jelly_go else Color(0.92, 0.92, 0.95), 0)
	if jelly_go:
		home_go_diff.position.x -= 24.0   # 果冻按钮右下角是圆的，字往里收一点
	else:
		_shine(gp, 3.2)
	_vtap(go, _start_battle)
	# 按钮正上方的难度条：黑底，两头蓝方块白箭头，中间金字写难度
	home_diff_bar = _vgroup(br, Rect2(985, 566, 274, 36))
	_vpanel(home_diff_bar, Rect2(985, 568, 274, 34), Color(0.06, 0.06, 0.08, 0.96), 4)
	home_diff_name = _vlab(home_diff_bar, "", 21, Rect2(1029, 568, 186, 34), HORIZONTAL_ALIGNMENT_CENTER, Color(1.0, 0.76, 0.16), 0)
	for k in 2:
		var bx := _vpanel(home_diff_bar, Rect2(987 + (0 if k == 0 else 228), 568, 42, 34), Color(0.10, 0.34, 0.78), 4, Color(0.03, 0.08, 0.2), 2)
		bx.pivot_offset = Vector2(21, 17)
		var ar := TextureButton.new()
		ar.texture_normal = load(LC + "arrow.png")
		ar.ignore_texture_size = true
		ar.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		ar.flip_h = k == 0
		ar.position = Vector2(4, 3)
		ar.size = Vector2(34, 28)
		ar.focus_mode = Control.FOCUS_NONE
		ar.button_down.connect(_press_scale.bind(bx, true))
		ar.button_up.connect(_press_scale.bind(bx, false))
		ar.pressed.connect(_step_diff.bind(-1 if k == 0 else 1))
		bx.add_child(ar)
		if k == 0:
			home_arr_l = ar
		else:
			home_arr_r = ar
	_fill_diff_strip()
	_guide_hand_lobby()


const LC: String = "res://assets/zt/ui/lobby_c/"
# 荒野乱斗大厅的英雄头顶没有光环（影片 C 有）；用户 2026-12-10 定了以荒野乱斗为准
const LOBBY_HALO: bool = false
# 照荒野乱斗补的图标：用户出图放到这个目录、文件名对上就自动换上；没有图时用下面写的现有美术图或占位
const ICONS: String = "res://assets/zt/ui/icons/"
# where each piece cut from the target video sits on a 1280x720 screen (left, top), at its own pixel size
const VBOX: Dictionary = {"rank_badge": [100, 0], "trophy_small": [166, 36], "coin_stack": [310, 32], "chest_pink": [390, 4], "coin": [835, 8], "gem": [963, 7], "gem_b": [1091, 8], "plus_green": [1158, 13], "gear": [1208, 3], "clipboard": [1193, 73], "trophy": [1188, 147], "red_dot": [1234, 142], "chef_hat": [27, 187], "shop_stall": [34, 297], "tools": [25, 395], "medal": [10, 556], "hex_dark": [276, 627], "mode_badge": [990, 481], "person": [1194, 530], "swords": [874, 606], "info": [936, 586], "pass_badge": [14, 74], "row_badge": [140, 350], "lv_hex": [410, 90], "arrow": [1211, 349]}
# 影片里的几处字（错字按用户决定处理，集中放在这里）
const VTXT: Dictionary = {"chef": "英雄", "rank": "排行", "pick": "选择", "invite_tag": "推荐好友", "done": "已完成", "trophy_note": "卡组"}
const V_INK := Color(0.12, 0.13, 0.2)


func _open_ranking() -> void:
	if rank_ui != null:
		rank_ui.open_board()


func _icon_path(name_: String, fallback: String = "") -> String:
	var p: String = ICONS + name_ + ".png"
	return p if ResourceLoader.exists(p) else fallback


func _hero_trophies() -> int:
	return int(cfg.get_value("trophies", hero_id, 0))


func _vs(parent: Control, name_: String, pos = null) -> TextureRect:
	# a sprite cut from the target video, at its native size; pos defaults to where the video has it
	var tex: Texture2D = load(LC + name_ + ".png")
	var p: Vector2 = pos if pos != null else Vector2(VBOX[name_][0], VBOX[name_][1])
	if parent.has_meta("v"):
		p -= parent.position
	var t := _pic(LC + name_ + ".png", p, tex.get_size())
	parent.add_child(t)
	return t


func _vl(text: String, size: int, col: Color = Color(1, 1, 1), outline: int = 6) -> Label:
	# the video's lettering: heavy white type, a dark rim and a small drop shadow
	var l := _label(text, size, col, outline)
	if vfont == null:
		vfont = FontVariation.new()
		vfont.base_font = font
		vfont.variation_embolden = 0.85
	l.add_theme_font_override("font", vfont)
	l.add_theme_color_override("font_outline_color", V_INK)
	l.add_theme_color_override("font_shadow_color", Color(0.05, 0.06, 0.12, 0.6))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.add_theme_constant_override("shadow_outline_size", outline)
	return l


func _vlab(parent: Control, text: String, size: int, rect: Rect2, align: int = HORIZONTAL_ALIGNMENT_CENTER, col: Color = Color(1, 1, 1), outline: int = 6) -> Label:
	var l := _vl(text, size, col, outline)
	l.position = rect.position - (parent.position if parent.has_meta("v") else Vector2.ZERO)
	l.size = rect.size
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	parent.add_child(l)
	return l


func _vpanel(parent: Control, rect: Rect2, col: Color, radius: int = 8, edge: Color = Color(0, 0, 0, 0), bw: int = 0, depth: int = 0, skew: float = 0.0) -> Panel:
	var p := Panel.new()
	var jt: StyleBox = null
	if col.is_equal_approx(Color(0.22, 0.26, 0.35)) or col.is_equal_approx(Color(0.22, 0.27, 0.36)):
		jt = JellySkin.tile()   # 大厅两侧小块：有果冻美术图就用图（用户 2026-12-12：不要代码画的块）
	if jt != null:
		p.add_theme_stylebox_override("panel", jt)
		rect = Rect2(rect.position - Vector2(2, 4), rect.size + Vector2(4, 10))   # 图带底边厚度和影子，略放大
	else:
		p.add_theme_stylebox_override("panel", _box(col, radius, edge, bw, depth, skew))
	p.position = rect.position - (parent.position if parent.has_meta("v") else Vector2.ZERO)
	p.size = rect.size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	return p


func _vgrad(parent: Control, rect: Rect2, top: Color, bottom: Color, radius: int = 8, edge: Color = Color(0, 0, 0, 0), bw: int = 0) -> Panel:
	# a card whose colour runs from a lighter top to a deeper bottom, as the cards in the video do
	var base := _vpanel(parent, rect, bottom, radius, edge, bw)
	var hi := _vpanel(base, Rect2(Vector2(bw, bw), Vector2(rect.size.x - bw * 2, rect.size.y * 0.55)), top, maxi(0, radius - bw))
	hi.get_theme_stylebox("panel").corner_radius_bottom_left = 0
	hi.get_theme_stylebox("panel").corner_radius_bottom_right = 0
	var mid := _vpanel(base, Rect2(Vector2(bw, rect.size.y * 0.55 - 1.0), Vector2(rect.size.x - bw * 2, rect.size.y * 0.12)), top.lerp(bottom, 0.5), 0)
	mid.modulate.a = 0.9
	return base


func _vjelly(parent: Control, rect: Rect2, col: Color) -> Panel:
	# 大厅大块按钮的果冻版：有果冻美术图就用九宫格图，没有返回 null（调用方照旧画渐变方块）
	var sb: StyleBox = JellySkin.button(col, rect.size, "normal")
	if sb == null:
		return null
	var p := Panel.new()
	p.position = rect.position - parent.position if parent.get_meta("v", false) else rect.position
	p.size = rect.size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", sb)
	parent.add_child(p)
	return p


func _tile_icon(t: TextureRect, tile: Rect2, g: Control) -> void:
	# 大厅两侧小块上的图标：果冻图画得满，按原尺寸会比底块还宽还高（用户 2026-12-12 嫌违和），
	# 统一缩到 64x54，水平居中，只从底块上沿探出 16 像素，下面不压住文字
	t.size = Vector2(64, 54)
	t.position = Vector2(tile.position.x + (tile.size.x - 64.0) * 0.5, tile.position.y - 16.0) - (g.position if g.has_meta("v") else Vector2.ZERO)


func _vgroup(parent: Control, rect: Rect2) -> Control:
	# a pressable piece: everything drawn inside it is laid out in screen (video) coordinates and moves with it
	var g := Control.new()
	g.position = rect.position
	g.size = rect.size
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g.set_meta("v", true)
	parent.add_child(g)
	return g


func _vtap(g: Control, cb: Callable) -> Button:
	# an invisible button over a group; the group itself gets the house press (0.06s to 0.90, 0.18s TRANS_BACK back)
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.flat = true
	b.keep_pressed_outside = true   # 按下时整组缩到 0.9，手指在边缘松开会落到缩小后的按钮外面；不加这个就点不中
	var clear := StyleBoxEmpty.new()
	for sn in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(sn, clear)
	b.position = Vector2.ZERO
	b.size = g.size
	b.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)   # 整组后来变大时，透明按钮跟着盖满整组（否则右边一截点了没反应）
	b.button_down.connect(_press_scale.bind(g, true))
	b.button_up.connect(_press_scale.bind(g, false))
	b.pressed.connect(cb)
	g.add_child(b)
	return b


func _press_scale(n: Control, down: bool) -> void:
	if down:
		JellyPress.press(n)
	else:
		JellyPress.release(n)
		_sparks(get_global_mouse_position())
		_sfx("click")


func _glow_tex() -> GradientTexture2D:
	if glow_tex == null:
		var gr := Gradient.new()
		gr.set_color(0, Color(1, 1, 1, 1))
		gr.set_color(1, Color(1, 1, 1, 0))
		gr.add_point(0.35, Color(1, 1, 1, 0.55))
		glow_tex = GradientTexture2D.new()
		glow_tex.gradient = gr
		glow_tex.fill = GradientTexture2D.FILL_RADIAL
		glow_tex.fill_from = Vector2(0.5, 0.5)
		glow_tex.fill_to = Vector2(1.0, 0.5)
		glow_tex.width = 128
		glow_tex.height = 128
	return glow_tex


func _burst(at: Vector2, size: float = 1.0) -> void:
	# a big warm flash of light and a spray of stars, as when a reward is taken in the target video
	var flash := TextureRect.new()
	flash.texture = _glow_tex()
	flash.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	flash.modulate = Color(1.0, 0.95, 0.6, 1.0)
	flash.size = Vector2(420, 420) * size
	flash.pivot_offset = flash.size * 0.5
	flash.position = at - flash.size * 0.5
	flash.scale = Vector2(0.2, 0.2)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.z_index = 90
	add_child(flash)
	var tw := flash.create_tween()
	tw.tween_property(flash, "scale", Vector2(1.4, 1.4), 0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(flash, "modulate:a", 0.0, 0.45)
	tw.tween_callback(flash.queue_free)
	# a white-hot core and light rays, like the flash in the target video
	var core := TextureRect.new()
	core.texture = _glow_tex()
	core.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	core.size = Vector2(240, 240) * size
	core.pivot_offset = core.size * 0.5
	core.position = at - core.size * 0.5
	core.mouse_filter = Control.MOUSE_FILTER_IGNORE
	core.z_index = 91
	add_child(core)
	var ct := core.create_tween()
	ct.tween_property(core, "scale", Vector2(1.3, 1.3), 0.2).from(Vector2(0.3, 0.3))
	ct.tween_property(core, "modulate:a", 0.0, 0.35)
	ct.tween_callback(core.queue_free)
	for i in 14:
		var ray := Panel.new()
		ray.add_theme_stylebox_override("panel", _box(Color(1.0, 0.97, 0.75, 0.85), 3, Color(0, 0, 0, 0), 0))
		ray.size = Vector2(randf_range(90.0, 170.0) * size, 6)
		ray.pivot_offset = Vector2(0, 3)
		ray.position = at - Vector2(0, 3)
		ray.rotation = TAU * float(i) / 14.0 + randf() * 0.2
		ray.scale = Vector2(0.1, 1.0)
		ray.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ray.z_index = 90
		add_child(ray)
		var rt := ray.create_tween()
		rt.tween_property(ray, "scale", Vector2(1.0, 1.0), 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		rt.tween_property(ray, "modulate:a", 0.0, 0.3)
		rt.tween_callback(ray.queue_free)
	for i in int(10 * size) + 4:
		var s := _pic("res://assets/kitchen/ui3/ic_star.png", at - Vector2(14, 14), Vector2(28, 28))
		s.z_index = 91
		s.pivot_offset = Vector2(14, 14)
		add_child(s)
		var dir := Vector2.RIGHT.rotated(randf() * TAU)
		var t2 := s.create_tween()
		t2.set_parallel(true)
		t2.tween_property(s, "position", at - Vector2(14, 14) + dir * randf_range(70.0, 160.0) * size, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		t2.tween_property(s, "rotation", randf_range(-3.0, 3.0), 0.5)
		t2.tween_property(s, "modulate:a", 0.0, 0.5).set_delay(0.2)
		t2.chain().tween_callback(s.queue_free)


func _confetti(at: Vector2) -> void:
	var cols: Array = [Color(1.0, 0.82, 0.2), Color(0.3, 0.8, 1.0), Color(1.0, 0.4, 0.6), Color(0.5, 0.9, 0.4), Color(1, 1, 1)]
	for i in 36:
		var p := Panel.new()
		p.add_theme_stylebox_override("panel", _box(cols[i % cols.size()], 2, Color(0, 0, 0, 0), 0))
		p.size = Vector2(randf_range(8, 14), randf_range(12, 20))
		p.pivot_offset = p.size * 0.5
		p.position = at
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.z_index = 92
		add_child(p)
		var v := Vector2(randf_range(-320.0, 320.0), randf_range(-420.0, -160.0))
		var tw := p.create_tween()
		tw.set_parallel(true)
		tw.tween_property(p, "position:x", at.x + v.x, 1.2).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tw.tween_property(p, "position:y", at.y + v.y * 0.6, 0.45).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tw.tween_property(p, "position:y", at.y + 240.0, 0.75).set_delay(0.45).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		tw.tween_property(p, "rotation", randf_range(-9.0, 9.0), 1.2)
		tw.tween_property(p, "modulate:a", 0.0, 0.3).set_delay(0.9)
		tw.chain().tween_callback(p.queue_free)


func _hero_input(ev: InputEvent) -> void:
	# a finger arrives here as a mouse press and drag, on a phone as well as on a desktop
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed:
			home_drag = true
			home_moved = 0.0
			home_spin = 0.0
		else:
			home_drag = false
			if home_moved < 12.0:
				_chef_swing()
	elif ev is InputEventMouseMotion and home_drag and chef_pivot != null:
		home_moved += absf(ev.relative.x)
		chef_pivot.rotation.y += ev.relative.x * 0.012
		home_spin = clampf(ev.velocity.x * 0.012, -14.0, 14.0)


# 通行证等级（2026-12-10 用户要求：等级多一点、升级别太容易；不照搬别的游戏的数字，按自己的节奏定）
# 75 级，每级要的经验一点点涨：Lv.1 升 Lv.2 要 165，之后每级多 15，最后一级要 1260，全程共 52725
# 一局赢了给 60–100 经验、每日任务每个 60：一天赢 10 局大约 7 周满级
const PASS_MAX: int = 75


func _pass_need(lv: int) -> int:
	# 从 lv 升到 lv+1 要多少经验
	return 150 + 15 * lv


func _pass_total(lv: int) -> int:
	# 到达 lv 级一共要多少经验
	var t: int = 0
	for i in range(1, lv):
		t += _pass_need(i)
	return t


func _pass_level() -> int:
	var lv: int = 1
	var left: int = pass_xp
	while lv < PASS_MAX and left >= _pass_need(lv):
		left -= _pass_need(lv)
		lv += 1
	return lv


func _pass_into() -> int:
	# 当前这一级已经攒了多少经验（满级后显示满）
	var lv: int = _pass_level()
	if lv >= PASS_MAX:
		return _pass_need(lv)
	return pass_xp - _pass_total(lv)


func _pass_migrate() -> void:
	# 旧存档是每级固定 100 经验、最多 30 级：按原来的等级和进度换算成新曲线下的经验，等级不掉
	if int(cfg.get_value("pass", "curve", 1)) >= 2:
		return
	var old_lv: int = clampi(1 + pass_xp / 100, 1, 30)
	var frac: float = float(pass_xp % 100) / 100.0
	pass_xp = _pass_total(old_lv) + int(frac * float(_pass_need(old_lv)))
	cfg.set_value("pass", "xp", pass_xp)
	cfg.set_value("pass", "curve", 2)
	cfg.save(SAVE)


func _refresh_home() -> void:
	if rank_ui != null:
		rank_ui.refresh_ranked_card()   # 大厅排位入口：本周局数、是否选着排位
	if home_lv_lab == null:
		return
	var lv: int = _pass_level()
	home_lv_lab.text = "Lv.%d" % lv
	if home_troph_lab != null:
		var tro: int = _hero_trophies()
		home_troph_lab.text = str(tro)
		home_rank_lab.text = str(mini(1 + tro / 40, 35))
		var pl: int = 1
		for k in wk.keys():
			pl += int(wk[k]) - 1
		home_power_lab.text = str(pl)
	home_pass_tag.text = "Lv.%d" % lv
	if home_chef_up != null:
		var can_up: bool = _can_power_up()
		home_chef_up.visible = can_up
		if home_chef_dot != null:
			home_chef_dot.visible = not can_up
	home_pass_fill.size.x = maxf(6.0, 245.0 * float(_pass_into()) / float(_pass_need(_pass_level())))
	var got: int = 0
	for v in stars:
		got += int(v)
	var most: int = maxi(1, stars.size() * 3)
	home_trophy_lab.text = str(got)
	home_star_lab.text = "%d/%d" % [got, most]
	home_lv_fill.size.x = maxf(6.0, 194.0 * float(got) / float(most))
	home_mode_name.text = String(ARENA_TITLE[arena_mode])
	if home_mode_sub != null:
		home_mode_sub.text = ("4人合作 · " + _diff_name(clampi(int(cfg.get_value("arena", "guard_diff", 1)), 1, 14))) if arena_mode == "guard" else ("3v3 排位赛" if ranked else "3v3 对战")
	_fill_diff_strip()


func _start_current() -> void:
	_start_battle()


func _tap_ripple(at: Vector2, col: Color = Color(1.0, 0.92, 0.36, 0.95)) -> void:
	# 荒野乱斗风触控点击波纹反馈（外扩发光圆环 + 瞬间闪光）
	var ring := Panel.new()
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.z_index = 120
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(col.r, col.g, col.b, 0.22)
	sb.border_color = col
	sb.set_border_width_all(6)
	sb.set_corner_radius_all(60)
	ring.add_theme_stylebox_override("panel", sb)
	ring.size = Vector2(90, 90)
	ring.pivot_offset = Vector2(45, 45)
	ring.position = at - Vector2(45, 45)
	ring.scale = Vector2(0.35, 0.35)
	add_child(ring)
	var tw := create_tween()
	tw.tween_property(ring, "scale", Vector2(1.45, 1.45), 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(ring, "modulate:a", 0.0, 0.32).set_ease(Tween.EASE_IN)
	tw.tween_callback(ring.queue_free)


func _bounce_ctrl(n: Control) -> void:
	if n == null or not is_instance_valid(n):
		return
	JellyPress.wobble(n)


func _start_battle() -> void:
	# 点「开始对战」：先匹配（荒野乱斗那样一个个找到玩家），满员后 VS 亮相，再进加载和战斗
	_hand_off()
	if loading != null or match_box != null or vs_box != null:
		return
	if net_ui != null and not net_ui.can_start():   # 正在连回上一局 / 中途离开太多次暂时不能匹配（联机层自己提示）
		return
	_matchmaking()


var match_box: Control = null
var match_tw: Tween = null
var match_found: int = 0
var match_total: int = 6
var match_t: float = 0.0
var match_lab: Label = null
var match_time_lab: Label = null
var match_count_lab: Label = null
var match_cancel_btn: Button = null
var match_spin: Control = null
var match_names: Array = []
var evo_ui: Node = null   # 进化鼠的情报本和图鉴，见 scripts/zt_evo_ui.gd
var net_ui: Node = null   # 联机大厅部分，见 scripts/pvp/pvp_menu_link.gd
var vs_box: Control = null
const MATCH_NAMES: Array = ["番茄小厨", "锅铲达人", "辣椒酱酱", "奶酪猎手", "蜂蜜罐罐", "煎蛋侠", "饺子王", "胡椒粉", "寿司卷卷", "炸鸡腿", "芝士球", "小笼包"]
const VS_SHADER = """
shader_type canvas_item;
uniform vec2 view = vec2(1280.0, 720.0);
uniform float split = 0.0;
void fragment() {
	vec2 p = UV;
	// 斜切分界线：左高右低；上蓝下红，中间一道白亮边，背景加斜条纹
	float edge = 0.5 + (p.x - 0.5) * 0.18;
	float d = p.y - edge;
	vec3 blue = mix(vec3(0.16, 0.5, 1.0), vec3(0.05, 0.2, 0.62), p.y / max(edge, 0.01));
	vec3 red = mix(vec3(0.95, 0.25, 0.25), vec3(0.55, 0.06, 0.12), (p.y - edge) / max(1.0 - edge, 0.01));
	vec3 col = d < 0.0 ? blue : red;
	float stripe = step(0.5, fract((p.x * view.x + p.y * view.y) / 90.0 - TIME * 0.4));
	col *= 0.92 + stripe * 0.08;
	float line = 1.0 - smoothstep(0.004, 0.009, abs(d));
	col = mix(col, vec3(1.0), line);
	COLOR = vec4(col, 1.0);
}
"""


func _matchmaking() -> void:
	# 照荒野乱斗：按「开始对战」后大厅不走，顶部落下当前模式牌，底部升起大号匹配条（转圈 + 已找到 x/6 + 计时 + 红色退出）。
	# 满员后切到 VS 亮相：上蓝下红两排队伍卡，中间 VS 砸下来，再进加载。
	# 现在还没有联机服务器：其余位置由电脑（AI）补上并标出 AI；服务器接好后把 _match_tick 换成真实人数即可。
	# 排位赛只能和真人服务器打（没连上就不开，免得以为打了排位却不算分）
	if ranked and (net_ui == null or not net_ui.use_online()):
		_say("排位赛要连上联机服务器，先打普通匹配吧")
		return
	match_total = 4 if arena_mode == "guard" else 6
	match_found = 1
	match_t = 0.0
	match_names = _ghost_names(match_total)
	_vs_pick_roster()
	match_box = Control.new()
	match_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	match_box.z_index = 85
	add_child(match_box)
	var veil := ColorRect.new()
	veil.color = Color(0.02, 0.05, 0.16, 0.38)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	match_box.add_child(veil)
	# 顶部模式牌
	var top: Control = _corner(match_box, Control.PRESET_CENTER_TOP, Vector2(640, 0))
	var card := Panel.new()
	card.add_theme_stylebox_override("panel", _box(Color(0.1, 0.26, 0.72, 0.96), 18, INK, 5, 8, -0.06))
	card.position = Vector2(400, 22)
	card.size = Vector2(480, 96)
	top.add_child(card)
	var ct := _vl(String(ARENA_TITLE[arena_mode]), 40, YELLOW, 12)
	ct.size = Vector2(480, 60)
	ct.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	card.add_child(ct)
	var cs := _vl("4人合作" if match_total == 4 else ("3v3 排位赛" if ranked else "3v3 对战"), 20, Color(1, 1, 1), 6)
	cs.position = Vector2(0, 56)
	cs.size = Vector2(480, 30)
	cs.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	card.add_child(cs)
	card.position.y = -130.0
	var ctw := card.create_tween()
	ctw.tween_property(card, "position:y", 22.0, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# 底部匹配条
	var low: Control = _corner(match_box, Control.PRESET_CENTER_BOTTOM, Vector2(640, 720))
	var bar := Panel.new()
	bar.add_theme_stylebox_override("panel", _box(Color(0.08, 0.1, 0.18, 0.94), 22, INK, 5, 8))
	bar.position = Vector2(330, 556)
	bar.size = Vector2(620, 140)
	low.add_child(bar)
	match_spin = _pic(LC + "chef_hat.png", Vector2(30, 30), Vector2(80, 80))
	match_spin.pivot_offset = Vector2(40, 40)
	bar.add_child(match_spin)
	var stw := match_spin.create_tween().set_loops()
	stw.tween_property(match_spin, "rotation", TAU, 1.0).from(0.0)
	match_lab = _vl("正在寻找玩家", 30, Color(1, 1, 1), 8)
	match_lab.position = Vector2(126, 18)
	match_lab.size = Vector2(300, 44)
	bar.add_child(match_lab)
	match_time_lab = _vl("0:00", 22, Color(0.72, 0.8, 1.0), 4)
	match_time_lab.position = Vector2(128, 66)
	match_time_lab.size = Vector2(200, 34)
	bar.add_child(match_time_lab)
	match_count_lab = _vl("", 64, YELLOW, 14)
	match_count_lab.position = Vector2(400, 14)
	match_count_lab.size = Vector2(200, 100)
	match_count_lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	match_count_lab.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	match_count_lab.pivot_offset = Vector2(150, 50)
	bar.add_child(match_count_lab)
	_match_count()
	var cancel := _btn("退出", Vector2(150, 84), CORAL, 32, -0.1, 8)
	cancel.position = Vector2(150, 586)
	cancel.pressed.connect(_match_cancel)
	low.add_child(cancel)
	match_cancel_btn = cancel
	for n in [bar, cancel]:
		var c: Control = n
		var y0: float = c.position.y
		c.position.y = y0 + 220.0
		var tw := c.create_tween()
		tw.tween_property(c, "position:y", y0, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(0.04 if c == cancel else 0.0)
	match_box.modulate.a = 0.0
	match_box.create_tween().tween_property(match_box, "modulate:a", 1.0, 0.14)
	_lobby_ui_fade(false)
	_sfx("upgrade")
	if net_ui != null and net_ui.start_matchmaking():
		return   # 联机：找到几个人、谁是 AI 由服务器决定
	match_tw = create_tween()
	for i in range(1, match_total):
		match_tw.tween_interval(randf_range(0.45, 1.0))
		match_tw.tween_callback(_match_tick)
	match_tw.tween_interval(0.3)
	match_tw.tween_callback(_match_done)


func _home_enter(wait: float = 0.0) -> void:
	# 进大厅的入场动画：左边的按钮从左滑入、右边的从右、下面的从下，依次错开；人物弹一下；顶栏从上落下
	var home_root: Control = pages.get("home", null)
	if home_root == null or page != "home":
		return
	get_tree().create_timer(wait + 0.05).timeout.connect(_sfx.bind("whoosh"))
	var i: int = 0
	for a in home_root.get_children():
		for h in a.get_children():
			for g in h.get_children():
				if not (g is Control):
					continue
				var c: Control = g
				var tw := c.create_tween()
				tw.set_parallel(true)
				if c is SubViewportContainer:
					c.modulate.a = 0.0
					tw.tween_property(c, "modulate:a", 1.0, 0.18).set_delay(wait)
					continue
				var mid: Vector2 = c.global_position + c.size * 0.5
				var off := Vector2(0, 220)
				if mid.x < 420.0:
					off = Vector2(-320, 0)
				elif mid.x > 860.0 and mid.y < 500.0:
					off = Vector2(320, 0)
				var p0: Vector2 = c.position
				var d: float = wait + 0.05 + 0.035 * float(i % 8)
				c.position = p0 + off
				c.modulate.a = 0.0
				tw.tween_property(c, "position", p0, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(d)
				tw.tween_property(c, "modulate:a", 1.0, 0.14).set_delay(d)
				i += 1
	if top_bar != null:
		var ty: float = top_bar.position.y
		top_bar.position.y = ty - 90.0
		top_bar.create_tween().tween_property(top_bar, "position:y", ty, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(wait + 0.08)


func _home_enter_start() -> void:
	# 有启动动画时等它播完再入场，否则（比如打完一局回来）直接入场
	var fade: Node = get_node_or_null("/root/ZtFade")
	if fade != null and bool(fade.get("splash_on")):
		await fade.splash_done
		# 启动图还在淡出，等它淡得差不多再让按钮滑进来，不然看不到
		_home_enter(0.24)
		return
	_home_enter()


func _lobby_ui_fade(show: bool) -> void:
	# 匹配时像荒野乱斗那样把大厅的按钮收掉，只留人物；退出匹配时再淡回来
	var home_root: Control = pages.get("home", null)
	if home_root == null:
		return
	for a in home_root.get_children():
		for h in a.get_children():
			for g in h.get_children():
				if g is SubViewportContainer or not (g is CanvasItem):
					continue
				var ci: CanvasItem = g
				ci.create_tween().tween_property(ci, "modulate:a", 1.0 if show else 0.0, 0.16)


func _match_count() -> void:
	match_count_lab.text = "%d/%d" % [match_found, match_total]


func _match_tick() -> void:
	if match_box == null:
		return
	match_found += 1
	_match_count()
	match_count_lab.scale = Vector2(1.35, 1.35)
	match_count_lab.create_tween().tween_property(match_count_lab, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_sfx("join")


func _match_done() -> void:
	if match_box == null:
		return
	match_lab.text = "匹配成功！"
	_sfx("found")
	match_lab.add_theme_color_override("font_color", Color(0.5, 1.0, 0.45))
	match_count_lab.add_theme_color_override("font_color", Color(0.5, 1.0, 0.45))
	if match_cancel_btn != null:
		match_cancel_btn.disabled = true
		match_cancel_btn.create_tween().tween_property(match_cancel_btn, "modulate:a", 0.0, 0.14)
	_match_found_band()
	# 每局随机一张地图（守卫战在已解锁的地图里随机）
	if arena_mode == "guard":
		arena_stage = randi_range(1, clampi(int(cfg.get_value("arena", "guard_open", 1)), 1, ARENA_NAMES["guard"].size()))
	else:
		arena_stage = 1
	var tw := create_tween()
	tw.tween_interval(0.85)
	tw.tween_callback(_vs_show)


func _match_found_band() -> void:
	# 用户 2026-12-10 嫌原来的星星迸散不好看。改成 Valorant「MATCH FOUND」那种：
	# 屏幕正中一条全宽深色横带从中线撑开，上下细线（左蓝右红），白光从左扫到右，
	# 大字「匹配成功」字距拉开、从放大落定，下面一行小字写模式；0.85 秒后接 VS 亮相
	var band := Control.new()
	band.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	match_box.add_child(band)
	var mid: Control = _corner(band, Control.PRESET_CENTER, Vector2(640, 360))
	var bar := ColorRect.new()
	bar.color = Color(0.03, 0.05, 0.13, 0.9)
	bar.position = Vector2(-400, 290)
	bar.size = Vector2(2080, 140)
	bar.pivot_offset = Vector2(1040, 70)
	bar.scale = Vector2(1, 0)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid.add_child(bar)
	var lines: Array = []
	for k in 2:
		for side in 2:
			var ln := ColorRect.new()
			ln.color = Color(0.35, 0.75, 1.0) if side == 0 else Color(1.0, 0.4, 0.38)
			ln.position = Vector2(-400 + side * 1040, 290 + k * 137)
			ln.size = Vector2(1040, 3)
			ln.pivot_offset = Vector2(1040 if side == 0 else 0, 1.5)
			ln.scale = Vector2(0, 1)
			ln.mouse_filter = Control.MOUSE_FILTER_IGNORE
			mid.add_child(ln)
			lines.append(ln)
	var sweep := ColorRect.new()   # 扫过的白光
	sweep.color = Color(1, 1, 1, 0.35)
	sweep.size = Vector2(90, 140)
	sweep.position = Vector2(-500, 290)
	sweep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid.add_child(sweep)
	var big := _vl("匹配成功", 72, Color(1, 1, 1), 14)
	big.add_theme_font_override("font", _tfont(10))
	big.size = Vector2(900, 90)
	big.position = Vector2(190, 300)
	big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	big.pivot_offset = big.size * 0.5
	big.scale = Vector2(1.35, 1.35)
	big.modulate.a = 0.0
	mid.add_child(big)
	var sub := _label("%s · %s" % [String(ARENA_TITLE[arena_mode]), "3V3" if match_total == 6 else "4人合作"], 20, Color(1.0, 0.86, 0.3), 5)
	sub.add_theme_font_override("font", _tfont(6))
	sub.size = Vector2(900, 30)
	sub.position = Vector2(190, 388)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.modulate.a = 0.0
	mid.add_child(sub)
	var tw := band.create_tween().set_parallel(true)
	tw.tween_property(bar, "scale:y", 1.0, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for ln in lines:
		tw.tween_property(ln, "scale:x", 1.0, 0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).set_delay(0.06)
	tw.tween_property(big, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(0.08)
	tw.tween_property(big, "modulate:a", 1.0, 0.12).set_delay(0.08)
	tw.tween_property(sub, "modulate:a", 1.0, 0.18).set_delay(0.22)
	tw.tween_property(sweep, "position:x", 1780.0, 0.42).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT).set_delay(0.16)


func _match_cancel() -> void:
	if match_box == null:
		return
	if net_ui != null:
		net_ui.cancel()
	if match_tw != null:
		match_tw.kill()
	var tw := match_box.create_tween()
	tw.tween_property(match_box, "modulate:a", 0.0, 0.16)
	tw.tween_callback(_match_close.bind(false))


func _match_close(go: bool) -> void:
	if match_box != null:
		match_box.queue_free()
		match_box = null
	if go:
		_start_loading(true)
	elif page == "home":
		_lobby_ui_fade(true)
		_guide_hand_lobby()


# 每局上场的人机（和 scripts/zt_arena.gd 的 BOT_ALLY_MODELS / BOT_ENEMY_MODELS 顺序一致）
const VS_ALLIES: Array = [["res://assets/zt/hero_flame.glb", "烈焰辣椒妹"], ["res://assets/zt/bots/cat.glb", "虎斑猫厨师"], ["res://assets/zt/bots/chef_apron.glb", "围裙厨师"]]
const VS_ENEMIES: Array = [["res://assets/zt/bots/king.glb", "盔甲鼠王"], ["res://assets/zt/bots/bomber.glb", "炸弹鼠"], ["res://assets/zt/bots/shield.glb", "盾牌鼠"]]


var vs_roster: Array = []   # 这局每个位置的人机甜品英雄 {model, hero}（0 是玩家自己，留空）


func _vs_pick_roster() -> void:
	# 果冻改版（2026-12-12）：人机都从甜品英雄里抽，不和玩家撞、整局不重复
	var pool: Array = []
	for path in HERO_DEFS:
		var d: Dictionary = ZtHero.load_def(String(path))
		var id: String = String(d.get("id", ""))
		if DESSERT_IDS.has(id) and id != hero_id and ResourceLoader.exists(String(d.get("model", ""))):
			pool.append({"model": String(d["model"]), "hero": String(d.get("name", id))})
	pool.shuffle()
	vs_roster = [{}] + pool


func _vs_card(parent: Control, pos: Vector2, blue: bool, me: bool, idx: int) -> Control:
	# 一张队伍卡：队伍色厚边框、3D 人物（自己是当前英雄，电脑随机英雄）、底部名字条和奖杯
	var hold := Control.new()
	hold.position = pos
	hold.size = Vector2(196, 262)
	hold.pivot_offset = hold.size * 0.5
	hold.rotation_degrees = -4.0
	hold.scale = Vector2(0.92, 0.92)
	parent.add_child(hold)
	var col: Color = Color(0.2, 0.5, 1.0) if blue else Color(0.95, 0.27, 0.27)
	var frame := Panel.new()
	frame.add_theme_stylebox_override("panel", _box(col.darkened(0.35), 18, YELLOW if me else INK, 6, 8))
	frame.size = hold.size
	hold.add_child(frame)
	var glow := Panel.new()
	glow.add_theme_stylebox_override("panel", _box(col.lightened(0.15), 12, INK, 0))
	glow.position = Vector2(10, 10)
	glow.size = Vector2(176, 186)
	glow.clip_contents = true
	hold.add_child(glow)
	var hero: Array = HEROES[0]
	var cast_file: String = ""
	var cast_name: String = ""
	if me:
		for h in HEROES:
			if String(h[0]) == hero_id:
				hero = h
	else:
		# 卡片上的角色 = 这一局真正上场的角色（和战斗里的人机顺序一致）
		var cast: Array = VS_ALLIES[(idx - 1) % VS_ALLIES.size()] if blue else VS_ENEMIES[(idx - 3) % VS_ENEMIES.size()]
		if idx < vs_roster.size() and not (vs_roster[idx] as Dictionary).is_empty():
			cast = [String(vs_roster[idx]["model"]), String(vs_roster[idx]["hero"])]
		if ResourceLoader.exists(String(cast[0])):
			cast_file = String(cast[0])
			cast_name = String(cast[1])
		else:
			hero = HEROES[randi() % HEROES.size()]
	# 卡底两道斜向亮带，人物后面不再是一块平色
	for bi in 2:
		var band := ColorRect.new()
		band.color = Color(1, 1, 1, 0.16 - bi * 0.06)
		band.size = Vector2(46.0 - bi * 20.0, 320)
		band.position = Vector2(40.0 + bi * 70.0, -60)
		band.rotation_degrees = 24.0
		band.mouse_filter = Control.MOUSE_FILTER_IGNORE
		glow.add_child(band)
	# 机甲主厨有手绘立绘就用立绘（蓝队用蓝甲、红队用红甲），其他英雄还没有立绘，先用 3D 模型
	var art_path: String = ART + ("vs_hero_blue.png" if blue else "vs_hero_red.png")
	if cast_file == "" and String(hero[0]) == "hero_mech_chef" and ResourceLoader.exists(art_path):
		var pic := TextureRect.new()
		pic.texture = load(art_path)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_SCALE
		pic.size = Vector2(250, 250)
		pic.position = Vector2(-37, -14)
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		glow.add_child(pic)
	else:
		var view: SubViewportContainer = _vs_model(String(hero[0]), String(hero[5]), Vector2(176, 186), 18.0 if blue else -18.0, cast_file)
		glow.add_child(view)
	var plate := Panel.new()
	plate.add_theme_stylebox_override("panel", _box(Color(0.06, 0.07, 0.12), 10, INK, 0))
	plate.position = Vector2(8, 198)
	plate.size = Vector2(180, 56)
	hold.add_child(plate)
	var nm := _vl("我" if me else String(match_names[idx % match_names.size()]), 22, Color(1, 1, 1) if not me else YELLOW, 6)
	nm.position = Vector2(8, 0)
	nm.size = Vector2(164, 30)
	plate.add_child(nm)
	var hn := _vl(cast_name if cast_name != "" else String(hero[1]), 14, Color(0.75, 0.82, 1.0), 4)
	hn.position = Vector2(8, 28)
	hn.size = Vector2(120, 22)
	plate.add_child(hn)
	if rank_ui != null:
		rank_ui.vs_decorate(hold, plate, nm, me, idx)   # 段位牌 + 国旗（scripts/zt_rank_ui.gd）
	var my_t: int = int(home_trophy_lab.text) if home_trophy_lab != null else 0
	var tro := _vl(str(my_t if me else maxi(0, my_t + randi_range(-40, 40))), 16, YELLOW, 4)   # 对手奖杯和自己差不多
	tro.position = Vector2(110, 28)
	tro.size = Vector2(62, 22)
	tro.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	plate.add_child(tro)
	if false:   # 用户 2026-12-10：不标 AI（人少时人机补位，看起来和真人一样，像幽灵模式）
		var tag := Panel.new()
		tag.add_theme_stylebox_override("panel", _box(Color(0.12, 0.13, 0.2, 0.9), 8, INK, 2))
		tag.position = Vector2(142, 14)
		tag.size = Vector2(42, 26)
		hold.add_child(tag)
		var tl := _vl("AI", 16, Color(0.85, 0.9, 1.0), 3)
		tl.size = tag.size
		tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		tag.add_child(tl)
	return hold


func _vs_model(hid: String, skin: String, sz: Vector2, face: float = 18.0, cast_file: String = "") -> SubViewportContainer:
	# 卡里的 3D 人物：有这个英雄自己的模型就用（assets/zt/<英雄>.glb），没有就用厨师模型换对应配色
	var k: float = clampf(float(get_window().size.y) / 720.0, 1.0, 2.0)
	var box := SubViewportContainer.new()
	box.stretch = false
	box.size = sz * k
	box.scale = Vector2.ONE / k
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.size = Vector2i(sz * k)
	box.add_child(vp)
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0, 0, 0, 0)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.75, 0.78, 1.0)
	e.ambient_light_energy = 0.75
	we.environment = e
	vp.add_child(we)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-35.0, -30.0, 0.0)
	key.light_energy = 1.3
	vp.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-20.0, 160.0, 0.0)
	rim.light_color = Color(0.7, 0.9, 1.0)
	rim.light_energy = 1.4
	vp.add_child(rim)
	var cam := Camera3D.new()
	cam.fov = 30.0
	vp.add_child(cam)
	# 半身特写：人物撑满卡片（腰以上），不是小小一个全身
	cam.look_at_from_position(Vector3(0.0, 1.48, 2.75), Vector3(0.0, 1.30, 0.0), Vector3.UP)
	cam.current = true
	var file: String = A + hid + ".glb"
	var own: bool = ResourceLoader.exists(file)
	if hid == "hero_mech_chef" and ResourceLoader.exists(A + LOBBY_HERO):
		file = A + LOBBY_HERO
	elif not own:
		file = A + "chef.glb"
	if cast_file != "":
		file = cast_file
	if cast_file == "" and hero_defs.has(hid):
		# 新英雄：按 hero.json 生成并播它的大厅动作
		var hm: Node3D = _hero_spawn(hid)
		if hm != null:
			vp.add_child(hm)
			_hero_fit(hm)
			hm.rotation_degrees.y = face
			return box
	var model: Node3D = load(file).instantiate()
	vp.add_child(model)
	if file != A + "chef.glb":
		var hb := AABB()
		var hf := true
		for hn in model.find_children("*", "MeshInstance3D", true, false):
			var hmi: MeshInstance3D = hn
			if hmi.mesh != null and not (hmi.get_parent() is BoneAttachment3D):
				var hab: AABB = hmi.transform * hmi.mesh.get_aabb()
				var p: Node = hmi.get_parent()
				while p != null and p != model and p is Node3D:
					hab = (p as Node3D).transform * hab
					p = p.get_parent()
				hb = hab if hf else hb.merge(hab)
				hf = false
		if not hf and hb.size.y > 0.001:
			var sc: float = 1.85 / hb.size.y
			model.scale = Vector3.ONE * sc
			model.position.y = -hb.position.y * sc
		if file == A + hid + ".glb" and hid == "hero_mech_chef":
			model.rotation_degrees.y = -90.0
	else:
		Outfit.apply(model, skin)
	model.rotation_degrees.y += face
	if file == A + LOBBY_HERO:
		# 机甲主厨右手端锅伸在身侧：人往右挪一点
		model.position.x += 0.12
	var anim: AnimationPlayer = model.find_child("AnimationPlayer", true, false)
	if anim != null:
		for an in ["lobby_idle", "idle"]:
			if anim.has_animation(an):
				anim.get_animation(an).loop_mode = Animation.LOOP_LINEAR
				anim.play(an)
				anim.advance(randf() * 2.0)
				break
	return box


const VS_PANEL_SHADER = """
shader_type canvas_item;
uniform vec4 c1 : source_color = vec4(0.16, 0.5, 1.0, 1.0);
uniform vec4 c2 : source_color = vec4(0.05, 0.22, 0.66, 1.0);
uniform sampler2D rays : filter_linear;
uniform float use_rays = 0.0;
void fragment() {
	// 有手绘放射光芒底图就铺底图（按屏幕位置取样），没有就用队伍色斜条纹
	float stripe = step(0.5, fract((FRAGCOORD.x + FRAGCOORD.y) / 70.0 - TIME * 0.35));
	vec3 col = mix(c2.rgb, c1.rgb, 0.55 + 0.45 * stripe);
	vec3 art = texture(rays, SCREEN_UV).rgb;
	COLOR = vec4(mix(col, art, use_rays), 1.0);
}
"""


func _vs_panel(parent: Control, pts: PackedVector2Array, edge: PackedVector2Array, c1: Color, c2: Color, art: String = "") -> Control:
	# 一块斜切队伍色面板：多边形 + 条纹 + 沿闪电边的白亮描边
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(holder)
	var poly := Polygon2D.new()
	poly.polygon = pts
	var sh := Shader.new()
	sh.code = VS_PANEL_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("c1", c1)
	mat.set_shader_parameter("c2", c2)
	if art != "" and ResourceLoader.exists(ART + art):
		mat.set_shader_parameter("rays", load(ART + art))
		mat.set_shader_parameter("use_rays", 1.0)
	poly.material = mat
	holder.add_child(poly)
	var glow := Line2D.new()
	glow.points = edge
	glow.width = 22.0
	glow.default_color = Color(1, 1, 1, 0.25)
	glow.joint_mode = Line2D.LINE_JOINT_SHARP
	holder.add_child(glow)
	var line := Line2D.new()
	line.points = edge
	line.width = 8.0
	line.default_color = Color(1, 1, 1)
	line.joint_mode = Line2D.LINE_JOINT_SHARP
	holder.add_child(line)
	return holder


func _commit_match() -> void:
	# 把这一局的模式、地图、对局名单交给战斗场景
	cfg.set_value("ui", "arena_mode", arena_mode)
	cfg.set_value("ui", "arena_stage", arena_stage)
	cfg.save(SAVE)
	arena_meta(arena_mode)
	Engine.set_meta("zt_arena_stage", arena_stage)
	Engine.set_meta("zt_ranked", ranked)
	Engine.set_meta("zt_guard_diff", clampi(int(cfg.get_value("arena", "guard_diff", 1)), 1, 4))
	# 战斗场景的名单格式（和 pvp_client.arena_names 一致）：[我, 队友1, 队友2, 空, 对手1, 对手2, 对手3]，
	# 和 VS 卡片顺序（0 我、1-2 队友、3-5 对手）对上；之前直接传会让联机局对手名字越界报错
	var mn: Array = match_names.duplicate()
	if match_total == 6 and mn.size() >= 6:
		mn = mn.slice(0, 3) + [""] + mn.slice(3, 6)
	Engine.set_meta("zt_match_names", mn)
	# 人机用哪个甜品英雄：和 VS 卡片上画的一致（位置顺序同 zt_arena._make_bot：0 我、1.. 队友、再对手）
	var ro: Array = []
	for i in match_total:
		var rd: Dictionary = vs_roster[i] if i < vs_roster.size() else {}
		ro.append({"name": String(match_names[i]) if i < match_names.size() else "", "model": String(rd.get("model", ""))})
	Engine.set_meta("zt_match_roster", ro)
	# 玩家选的英雄：新英雄给出 hero.json 路径，战斗场景可据此换上场模型
	Engine.set_meta("zt_hero_id", hero_id)
	Engine.set_meta("zt_hero_json", "")
	for path in HERO_DEFS:
		if hero_defs.has(hero_id) and String(ZtHero.load_def(String(path)).get("id", "")) == hero_id:
			Engine.set_meta("zt_hero_json", String(path))
	if hero_id == "cc_player" and hero_defs.has("cc_player"):
		Engine.set_meta("zt_hero_json", ZtCC.SAVE_PATH)


func _vs_show() -> void:
	# 照用户给的参考影片：大厅还在，左上蓝色斜面板、右下红色斜面板（闪电白边）从两角插进来，
	# 巨大的 VS 先出现再砸到中间迸火花，蓝队卡从左、红队卡从右飞入，「我」的卡金光扫过；
	# 停一下后直接切战斗，两块面板往两角退开露出战场（战场自己的 3 / 开始！倒计时接着播）
	if match_box != null:
		match_box.queue_free()
		match_box = null
	vs_box = Control.new()
	vs_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vs_box.z_index = 96
	add_child(vs_box)
	var mid: Control = _corner(vs_box, Control.PRESET_CENTER, Vector2(640, 360))
	var blue := _vs_panel(mid,
		PackedVector2Array([Vector2(-700, -400), Vector2(1110, -400), Vector2(865, 0), Vector2(790, 120), Vector2(812, 132), Vector2(722, 248), Vector2(744, 258), Vector2(650, 348), Vector2(-700, 238)]),
		PackedVector2Array([Vector2(1110, -400), Vector2(865, 0), Vector2(790, 120), Vector2(812, 132), Vector2(722, 248), Vector2(744, 258), Vector2(650, 348), Vector2(-700, 238)]),
		Color(0.2, 0.55, 1.0), Color(0.07, 0.27, 0.75), "vs_rays_blue.jpg")
	var red := _vs_panel(mid,
		PackedVector2Array([Vector2(720, 368), Vector2(1980, 486), Vector2(1980, 1120), Vector2(80, 1120), Vector2(420, 720), Vector2(520, 600), Vector2(497, 590), Vector2(600, 470), Vector2(578, 460), Vector2(720, 368)]),
		PackedVector2Array([Vector2(80, 1120), Vector2(420, 720), Vector2(520, 600), Vector2(497, 590), Vector2(600, 470), Vector2(578, 460), Vector2(720, 368), Vector2(1980, 486)]),
		Color(0.98, 0.3, 0.28) if match_total == 6 else Color(0.16, 0.74, 0.86), Color(0.72, 0.1, 0.14) if match_total == 6 else Color(0.05, 0.42, 0.62), "vs_rays_red.jpg" if match_total == 6 else "vs_rays_blue.jpg")
	# 地图名大标题（借 Valorant 对战名单页的做法：大字地图名 + 字距拉开的模式行 + 本局服务器），放在右上空处
	var title := _vs_title(mid)
	if net_ui != null and net_ui.get("chip") != null:
		_fade_vis(net_ui.get("chip"), false, true)   # 右上连接牌让位给地图名标题
	var cards: Array = []
	var me_card: Control = null
	if match_total == 6:
		for i in 3:
			var cb := _vs_card(blue, Vector2(70.0 + i * 200.0, 64.0 + i * 6.0), true, i == 0, i)
			cards.append([cb, -1])
			if i == 0:
				me_card = cb
		for i in 3:
			cards.append([_vs_card(red, Vector2(650.0 + i * 200.0, 446.0 + i * 6.0), false, false, 3 + i), 1])
	else:
		for i in 4:
			var cb4 := _vs_card(blue if i < 2 else red, Vector2(116.0 + i * 270.0, 236.0 + (i % 2) * 14.0), true, i == 0, i)
			cards.append([cb4, -1 if i < 2 else 1])
			if i == 0:
				me_card = cb4
	# 队名行（借 Valorant「进攻 / 防守」那条：字距拉开的小字 + 细线 + 小菱形），只在 3v3 时有对手
	if match_total == 6:
		_vs_team_tag(blue, "我方", Vector2(84, 22), Color(0.55, 0.95, 1.0))
		_vs_team_tag(red, "对手", Vector2(660, 404), Color(1.0, 0.62, 0.58))
	if top_bar != null:
		_fade_vis(top_bar, false, true)
	# 两块面板从两角插进来
	_sfx("whoosh")
	blue.position = Vector2(-900, -520)
	red.position = Vector2(900, 520)
	var ptw := vs_box.create_tween()
	ptw.set_parallel(true)
	ptw.tween_property(blue, "position", Vector2.ZERO, 0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	ptw.tween_property(red, "position", Vector2.ZERO, 0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	# 卡片：蓝队从左、红队从右依次飞入
	var t0: float = 0.32
	for c in cards:
		var cc: Control = c[0]
		var side: int = c[1]
		var p0: Vector2 = cc.position
		cc.position = p0 + Vector2(700.0 * side, 0.0)
		cc.modulate.a = 0.0
		var tw := cc.create_tween()
		tw.set_parallel(true)
		tw.tween_property(cc, "position", p0, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(t0)
		tw.tween_property(cc, "modulate:a", 1.0, 0.1).set_delay(t0)
		tw.tween_callback(_sfx.bind("card")).set_delay(t0)
		t0 += 0.07
	# VS：先在右上方巨大出现，再砸到中间
	var vs := _vl("VS" if match_total == 6 else "出发！", 120, Color(1.0, 0.86, 0.2), 24)
	vs.size = Vector2(420, 170)
	vs.position = Vector2(430, 296)
	vs.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vs.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	vs.pivot_offset = vs.size * 0.5
	vs.scale = Vector2(2.6, 2.6)
	vs.position += Vector2(260, -220)
	vs.modulate.a = 0.0
	mid.add_child(vs)
	var vtw := vs.create_tween()
	vtw.tween_property(vs, "modulate:a", 1.0, 0.06)
	vtw.tween_interval(0.12)
	vtw.tween_property(vs, "position", Vector2(430, 296), 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	vtw.parallel().tween_property(vs, "scale", Vector2(0.9, 0.9), 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	vtw.tween_property(vs, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	vtw.tween_callback(_vs_slam.bind(vs, mid))
	if me_card != null:
		_vs_shine(me_card, 1.0)
	vs_box.set_meta("blue", blue)
	vs_box.set_meta("red", red)
	vs_box.set_meta("vs", vs)
	vs_box.set_meta("title", title)
	var ftw := vs_box.create_tween()
	ftw.tween_interval(2.0)
	ftw.tween_callback(_vs_done)


var title_font: Font = null


func _tfont(spacing: int = 0) -> Font:
	# 标题美术字（用户 2026-12-10 嫌匹配成功/VS 标题字体不好看）：中文界面用站酷庆科黄油体（粗、方、有冲击感，OFL），
	# 缺的字退回 ZtLang 的字体链；其它语言直接用 ZtLang 的字体链。字距直接加在主字体上才对中文生效
	var base: Font = ZtLang.font()
	if String(ZtLang.locale).begins_with("zh") and ResourceLoader.exists("res://assets/fonts/ZCOOLQingKeHuangYou-Regular.ttf"):
		if title_font == null:
			var v := FontVariation.new()
			v.base_font = load("res://assets/fonts/ZCOOLQingKeHuangYou-Regular.ttf")
			v.fallbacks = [ZtLang.font()]
			title_font = v
		base = title_font
	var sv := FontVariation.new()
	sv.base_font = base
	sv.fallbacks = [ZtLang.font()]
	sv.spacing_glyph = spacing
	return sv


func _ghost_names(n: int) -> Array:
	# 补位人机的名字要像真人：一半是和玩家默认名一样的「厨神1234」，一半是昵称；第 0 个是自己
	var pool: Array = MATCH_NAMES.duplicate() + ["奶油泡芙", "锅巴", "小汤圆", "大胃王", "芝麻糊", "糖醋排骨", "麻辣烫", "酸菜鱼", "番茄炒蛋", "红烧肉"]
	pool.shuffle()
	var out: Array = ["我"]
	for i in maxi(n, 6) + 6 - 1:
		out.append("厨神%04d" % randi_range(1000, 9999) if randf() < 0.5 else String(pool.pop_back()))
	return out


func _vs_team_tag(parent: Control, text: String, pos: Vector2, col: Color) -> void:
	var l := _label(text, 22, col, 5)
	l.add_theme_font_override("font", _tfont(12))
	l.position = pos
	l.size = Vector2(560, 28)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(l)
	var ln := ColorRect.new()
	ln.color = Color(col, 0.8)
	ln.position = pos + Vector2(0, 30)
	ln.size = Vector2(560, 2)
	ln.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(ln)
	var dm := ColorRect.new()
	dm.color = col
	dm.size = Vector2(9, 9)
	dm.pivot_offset = Vector2(4.5, 4.5)
	dm.rotation_degrees = 45.0
	dm.position = pos + Vector2(275.5, 26.5)
	dm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(dm)


func _vs_title(mid: Control) -> Control:
	var t := Control.new()
	t.position = Vector2(874, 22)
	t.size = Vector2(380, 190)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid.add_child(t)
	var plate := Panel.new()   # 深色斜卡托底：后面是亮的大厅/战场，字要压得住
	plate.add_theme_stylebox_override("panel", _box(Color(0.05, 0.07, 0.17, 0.97), 16, INK, 5, 6))
	plate.position = Vector2(6, 6)
	plate.size = Vector2(368, 178)
	plate.pivot_offset = plate.size * 0.5
	plate.rotation_degrees = -4.0
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.add_child(plate)
	var mp := _vl(String(ARENA_NAMES[arena_mode][arena_stage - 1]), 68, Color(1, 1, 1), 12)
	mp.add_theme_font_override("font", _tfont(4))
	mp.position = Vector2(0, 8)
	mp.size = Vector2(380, 80)
	mp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mp.set_meta("zl_maxw", 330.0)   # 外语地图名按斜卡里能放下的宽度缩字
	mp.set_meta("zl_w0", 380.0)
	t.add_child(mp)
	var spaced: Font = _tfont(5)   # 字距拉开的细行
	var md := _label("%s · %s" % [String(ARENA_TITLE[arena_mode]), "3V3" if match_total == 6 else "4人合作"], 20, Color(0.92, 0.95, 1.0), 5)
	md.add_theme_font_override("font", spaced)
	md.position = Vector2(0, 84)
	md.size = Vector2(380, 30)
	md.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_child(md)
	# 服务器行（照 Valorant：模式行下面一行写服务器城市，同样拉开字距）：国旗 + 城市 + 延迟
	var info: Dictionary = net_ui.call("vs_server_info") if net_ui != null and net_ui.has_method("vs_server_info") else {}
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	row.position = Vector2(0, 116)
	row.size = Vector2(380, 30)
	t.add_child(row)
	if info.is_empty():
		var off := _label("本地人机", 18, Color(0.8, 0.85, 0.95), 5)
		off.add_theme_font_override("font", spaced)
		row.add_child(off)
	else:
		if info["flag"] != null:
			var f := TextureRect.new()
			f.texture = info["flag"]
			f.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			f.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			f.custom_minimum_size = Vector2(32, 24)
			row.add_child(f)
		var city := _label(String(info["name"]), 20, Color(1, 1, 1), 5)
		city.add_theme_font_override("font", spaced)
		row.add_child(city)
		var ms: int = int(info["ms"])
		if bool(info.get("online", false)) and ms >= 0:
			row.add_child(_label("%dms" % ms, 18, Color(0.45, 0.95, 0.5) if ms < 90 else (Color(1.0, 0.85, 0.3) if ms < 160 else Color(1.0, 0.5, 0.4)), 5))
	var ln := ColorRect.new()   # 细线 + 中间小菱形
	ln.color = Color(1, 1, 1, 0.7)
	ln.position = Vector2(40, 160)
	ln.size = Vector2(300, 2)
	t.add_child(ln)
	var dm := ColorRect.new()
	dm.color = Color(1, 1, 1)
	dm.size = Vector2(10, 10)
	dm.position = Vector2(185, 156)
	dm.pivot_offset = Vector2(5, 5)
	dm.rotation_degrees = 45.0
	t.add_child(dm)
	# 从右上滑入
	t.modulate.a = 0.0
	t.position.x += 120.0
	var tw := t.create_tween().set_parallel(true)
	tw.tween_property(t, "position:x", t.position.x - 120.0, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).set_delay(0.18)
	tw.tween_property(t, "modulate:a", 1.0, 0.22).set_delay(0.18)
	return t


func _vs_slam(vs: Control, mid: Control) -> void:
	_burst(vs.global_position + vs.size * 0.5, 2.4)
	_sparks(vs.global_position + vs.size * 0.5)
	_sfx("upgrade")
	var base: Vector2 = mid.position
	var sk := mid.create_tween()
	for j in 4:
		sk.tween_property(mid, "position", base + Vector2(randf_range(-9, 9), randf_range(-7, 7)), 0.03)
	sk.tween_property(mid, "position", base, 0.04)


func _vs_shine(card: Control, delay: float) -> void:
	# 「我」的卡：金光闪一下并弹一下
	var g := card.create_tween()
	g.tween_interval(delay)
	g.tween_property(card, "scale", card.scale * 1.08, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	g.parallel().tween_property(card, "modulate", Color(1.7, 1.5, 0.9), 0.12)
	g.tween_property(card, "scale", card.scale, 0.18)
	g.parallel().tween_property(card, "modulate", Color(1, 1, 1), 0.22)


const GO_RAYS_SHADER = """
shader_type canvas_item;
uniform float k = 1.0;
void fragment() {
	// 「开战！」背后的放射光芒
	vec2 p = UV - 0.5;
	float a = atan(p.y, p.x);
	float ray = step(0.5, fract(a * 14.0 / 6.2831853 + TIME * 0.15));
	float d = length(p) * 2.0;
	float fade = smoothstep(0.12, 0.3, d) * (1.0 - smoothstep(0.75, 1.0, d));
	COLOR = vec4(1.0, 0.95, 0.7, ray * fade * 0.55 * k);
}
"""

const MODE_RULE: Dictionary = {"guard": "4 人合作，守住灶台，击退鼠潮！", "cheese": "抢到 10 块奶酪并守住就获胜！", "soccer": "把奶酪球踢进对方球门！", "stew": "打成汤圆扛回锅，下锅 5 个就赢！", "brew": "食材扔进大锅凑成菜，先做出 5 道菜赢！", "ratking": "喂奶酪雇鼠王，攒够 10 块就赢！", "swap": "泼换身汤开对手身体，先进 2 球赢！"}


static func arena_meta(m: String) -> void:
	# 交给战斗场景：新玩法卡 = 基础模式 + 玩法规则（zt_arena.gd 读 zt_arena_rule）
	Engine.set_meta("zt_arena_mode", String(ARENA_BASE.get(m, m)))
	Engine.set_meta("zt_arena_rule", m if ARENA_BASE.has(m) else "")


func _vs_intro(box: Control) -> Dictionary:
	# 进战场后的开场：先亮出模式名和获胜规则，再 3、2、1 倒数，最后「开战！」放射光芒。
	# 这里只把字搭好（先藏着），由 ZtFade 在换完场景、面板退开后按顺序播。
	var mid: Control = _corner(box, Control.PRESET_CENTER, Vector2(640, 360))
	var info := Control.new()
	info.modulate.a = 0.0
	mid.add_child(info)
	# 和两队卡片同屏：字放在两块面板中间那条斜带上，不压卡片
	var t1 := _vl(String(ARENA_TITLE[arena_mode]), 58, Color(1, 1, 1), 16)
	t1.position = Vector2(240, 322)
	t1.size = Vector2(800, 80)
	t1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.add_child(t1)
	var t2 := _vl(String(MODE_RULE[arena_mode]), 28, YELLOW, 8)
	t2.position = Vector2(240, 398)
	t2.size = Vector2(800, 44)
	t2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.add_child(t2)
	var rays := ColorRect.new()
	var sh := Shader.new()
	sh.code = GO_RAYS_SHADER
	var rm := ShaderMaterial.new()
	rm.shader = sh
	rays.material = rm
	rays.position = Vector2(640 - 700, 360 - 700)
	rays.size = Vector2(1400, 1400)
	rays.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rays.modulate.a = 0.0
	mid.add_child(rays)
	var num := _vl("3", 130, Color(1, 1, 1), 24)
	num.position = Vector2(440, 292)
	num.size = Vector2(400, 170)
	num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	num.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	num.pivot_offset = num.size * 0.5
	num.modulate.a = 0.0
	mid.add_child(num)
	return {"info": info, "num": num, "rays": rays, "go": "开战！"}


func _vs_done() -> void:
	# 不再进加载页：VS 面板留在最上层（交给全局 ZtFade），后台加载战场，好了以后两块面板往两角退开
	_commit_match()
	var box: Control = vs_box
	vs_box = null
	var fade: Node = get_node_or_null("/root/ZtFade")
	if fade != null and box != null and fade.has_method("carry"):
		var vs: Control = box.get_meta("vs")
		fade.call("carry", box, [[box.get_meta("blue"), Vector2(-1100, -640)], [box.get_meta("red"), Vector2(1100, 640)], [vs, Vector2(0, 0)], [box.get_meta("title"), Vector2(700, -420)]], "res://zt_arena.tscn", _vs_intro(box))
	else:
		_start_loading(true)


func _start_loading(keep_stage: bool = false) -> void:
	_hand_off()   # 引导手指不跟到加载画面上
	# 备战加载过场：展示模式大牌 + 地图名 + 奶酪进度条，再丝滑进入 3D 战场
	if loading != null:
		return
	# 没有第几关：每局随机一张地图（守卫战在已解锁的地图里随机）；匹配时已经选好就沿用
	if keep_stage:
		pass
	elif arena_mode == "guard":
		arena_stage = randi_range(1, clampi(int(cfg.get_value("arena", "guard_open", 1)), 1, ARENA_NAMES["guard"].size()))
	else:
		arena_stage = 1
	cfg.set_value("ui", "arena_mode", arena_mode)
	cfg.set_value("ui", "arena_stage", arena_stage)
	cfg.save(SAVE)
	arena_meta(arena_mode)
	Engine.set_meta("zt_arena_stage", arena_stage)
	Engine.set_meta("zt_ranked", ranked)
	Engine.set_meta("zt_guard_diff", clampi(int(cfg.get_value("arena", "guard_diff", 1)), 1, 4))
	loading = Control.new()
	loading.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	loading.z_index = 90
	add_child(loading)
	var pic := TextureRect.new()
	pic.texture = load(ART + "bg_loading_1.jpg")
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	loading.add_child(pic)
	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.10, 0.28, 0.42)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	loading.add_child(dim)
	# 顶部模式与关卡横幅
	var banner := Panel.new()
	banner.add_theme_stylebox_override("panel", _box(Color(0.10, 0.26, 0.72, 0.94), 20, YELLOW, 5, 6, 0.08))
	banner.position = Vector2(310, 44)
	banner.size = Vector2(660, 128)
	banner.pivot_offset = Vector2(330, 64)
	banner.scale = Vector2(0.7, 0.7)
	# 横幅跟着屏幕中线走，宽屏 / iPad 上也居中
	_corner(loading, Control.PRESET_CENTER_TOP, Vector2(640, 0)).add_child(banner)
	var title := _label(String(ARENA_TITLE[arena_mode]), 48, YELLOW, 14)
	title.position = Vector2(0, 8)
	title.size = Vector2(660, 62)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.add_child(title)
	var sub := _label("地图 · %s" % String(ARENA_NAMES[arena_mode][arena_stage - 1]), 22, Color(1, 1, 1), 8)
	sub.position = Vector2(0, 74)
	sub.size = Vector2(660, 38)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.add_child(sub)
	# 底部进度条与奶酪小骑手
	var low := Control.new()
	low.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	low.position = Vector2(-640, -210)
	low.size = Vector2(1280, 210)
	loading.add_child(low)
	var cap := _label("正在热锅备战… 0%", 40, Color(1.0, 0.88, 0.42), 14)
	cap.position = Vector2(0, 4)
	cap.size = Vector2(1280, 56)
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	low.add_child(cap)
	var track := Panel.new()
	track.add_theme_stylebox_override("panel", _box(Color(0.1, 0.08, 0.08), 22, Color(0.86, 0.82, 0.76), 5, 4))
	track.position = Vector2(232, 68)
	track.size = Vector2(816, 52)
	low.add_child(track)
	var fill := Panel.new()
	fill.add_theme_stylebox_override("panel", _box(Color(1.0, 0.64, 0.1), 16, Color(1.0, 0.90, 0.34), 4))
	fill.position = Vector2(10, 9)
	fill.size = Vector2(20, 32)
	track.add_child(fill)
	var rider := _pic(ART + "cheese_1.png", Vector2(0, -48), Vector2(62, 54))
	track.add_child(rider)
	var tip := Panel.new()
	tip.add_theme_stylebox_override("panel", _box(Color(0.08, 0.12, 0.22, 0.92), 12, INK, 4))
	tip.position = Vector2(290, 140)
	tip.size = Vector2(700, 46)
	low.add_child(tip)
	var tl := _label("小提示：" + String(TIPS[randi() % TIPS.size()]), 21, Color(1, 1, 1), 8)
	tl.size = Vector2(700, 42)
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tip.add_child(tl)
	_sfx("upgrade")
	loading.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(loading, "modulate:a", 1.0, 0.16)
	tw.parallel().tween_property(banner, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_method(_loading_step.bind(cap, fill, rider), 0.0, 1.0, 1.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(_go_scene.bind("res://zt_arena.tscn"))


func _chef_swing() -> void:
	if chef_anim != null and chef_anim.has_animation("attack"):
		chef_anim.play("attack", 0.05)
		chef_anim.seek(0.0, true)
		if chef_anim.has_animation("idle"):
			chef_anim.queue("idle")


# ---------- modes: two wide cards over three narrow ones

# 新玩法卡：标题用 ARENA_TITLE，卡面图 banner_<id>.jpg / hex_<id>.png（没有就先借基础模式的）
const NEW_MODE_CARDS: Array = [
	{"id": "stew", "col": Color(0.96, 0.38, 0.16), "sub": "打成汤圆扛回锅！"},
	{"id": "brew", "col": Color(0.55, 0.30, 0.92), "sub": "扔食材，换全场规则！"},
	{"id": "ratking", "col": Color(0.42, 0.36, 0.30), "sub": "喂奶酪雇鼠王咬对面！"},
	{"id": "swap", "col": Color(0.30, 0.72, 0.32), "sub": "泼中对手，换他的身体！"},
]

var td_popup: Control = null
var guard_star_lab: Label = null

func _build_modes() -> void:
	# 上2下3 倾斜六边形徽章商业模式页（保留明亮蓝底厨房水印与潮玩 3D 美术风格，内置塔防主线 6 关战役）
	var root := _page_root("modes")
	var UI_DIR: String = "res://assets/zt/ui/"
	var specs: Array = [
		# 上排 2 张宽卡
		{
			"id": "guard", "pos": Vector2(46, 108), "sz": Vector2(578, 276),
			"hdr_col": Color(1.0, 0.72, 0.08), "title": "灶台守卫战", "sub": "4人合作，守住灶台击退鼠潮！",
			"banner": UI_DIR + "banner_guard.jpg", "hex": UI_DIR + "hex_guard.png", "stars": false,
		},
		{
			"id": "boss", "pos": Vector2(654, 108), "sz": Vector2(578, 276),
			"hdr_col": Color(0.94, 0.20, 0.40), "title": "特殊关卡", "sub": "守卫战 · 第 6 关 " + String(ARENA_NAMES["guard"][5]),
			"banner": UI_DIR + "banner_boss.jpg", "hex": UI_DIR + "hex_boss.png", "stars": false,
		},
		# 下排 3 张中卡
		{
			"id": "cheese", "pos": Vector2(46, 412), "sz": Vector2(376, 278),
			"hdr_col": Color(0.64, 0.24, 0.98), "title": "奶酪争霸", "sub": "阻止老鼠搬走奶酪！",
			"banner": UI_DIR + "banner_cheese.jpg", "hex": UI_DIR + "hex_cheese.png", "stars": false,
		},
		{
			"id": "soccer", "pos": Vector2(452, 412), "sz": Vector2(376, 278),
			"hdr_col": Color(0.10, 0.68, 1.0), "title": "奶酪足球", "sub": "挥锅射门，轰破红烤箱！",
			"banner": UI_DIR + "banner_soccer.jpg", "hex": UI_DIR + "hex_soccer.png", "stars": false,
		},
		{
			"id": "endless", "pos": Vector2(858, 412), "sz": Vector2(376, 278),
			"hdr_col": Color(0.54, 0.28, 0.98), "title": "极限关卡", "sub": "守卫战 · 第 5 关 " + String(ARENA_NAMES["guard"][4]),
			"banner": UI_DIR + "banner_endless.jpg", "hex": UI_DIR + "hex_endless.png", "stars": false,
		},
	]
	# 目前没有独立玩法的两个入口先不显示（代码、资源、点击逻辑都保留，从这个数组里去掉就恢复）
	var hidden_modes: Array = ["boss", "endless"]
	# 上排三张老模式，下排新玩法卡（每张 280 宽，居中排开）
	var shown_pos: Dictionary = {"guard": Vector2(46, 108), "cheese": Vector2(452, 108), "soccer": Vector2(858, 108)}
	var new_modes: Array = []
	for nm in NEW_MODE_CARDS:
		var nid: String = String(nm["id"])
		var ban: String = UI_DIR + "banner_%s.jpg" % nid
		var hx: String = UI_DIR + "hex_%s.png" % nid
		# 还没有自己的卡面图：先借用基础模式的图（临时，等用户出图后放进同名文件自动换上）
		var base: String = String(ARENA_BASE[nid])
		specs.append({"id": nid, "pos": Vector2.ZERO, "sz": Vector2(280, 278), "hdr_col": nm["col"], "title": ARENA_TITLE[nid], "sub": nm["sub"],
			"banner": ban if ResourceLoader.exists(ban) else UI_DIR + "banner_%s.jpg" % base,
			"hex": hx if ResourceLoader.exists(hx) else UI_DIR + "hex_%s.png" % base, "stars": false})
		new_modes.append(nid)
	# 用户 2026-12-11 嫌两排 7 张卡太挤：改成一行大卡、左右滑动，分「经典模式」「新玩法」两组，
	# 第一屏露出新玩法第一张的一条边，提示后面还有（拖动轨道和通行证/英雄页同一套 zt_drag_lane）
	const CW: float = 360.0
	const CH: float = 440.0
	const GAP: float = 30.0
	const GROUP_GAP: float = 64.0
	var lane: Control = load("res://scripts/zt_drag_lane.gd").new()
	lane.position = Vector2(0, 108)
	lane.size = Vector2(1280, CH + 76.0)
	lane.clip_contents = true
	lane.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(lane)
	var strip := Control.new()
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lane.add_child(strip)
	var x0: float = 40.0
	var classic: Array = ["guard", "cheese", "soccer"]
	for i in classic.size():
		shown_pos[classic[i]] = Vector2(x0 + (CW + GAP) * float(i), 52)
	var nx: float = x0 + (CW + GAP) * 3.0 - GAP + GROUP_GAP
	for i in new_modes.size():
		shown_pos[new_modes[i]] = Vector2(nx + (CW + GAP) * float(i), 52)
	var strip_w: float = nx + (CW + GAP) * float(new_modes.size()) - GAP + x0
	strip.size = Vector2(strip_w, CH + 70.0)
	lane.track = strip
	lane.menu = self
	lane.lo = minf(0.0, 1280.0 - strip_w)
	lane.hi = 0.0
	modes_heads = []
	for gi in 2:
		var gl := _label("经典模式" if gi == 0 else "新玩法", 30, YELLOW if gi == 1 else Color(1, 1, 1), 10)
		gl.position = Vector2(x0 + 4.0 if gi == 0 else nx + 4.0, 0)
		gl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		strip.add_child(gl)
		var gline := ColorRect.new()
		gline.color = Color(1, 1, 1, 0.35) if gi == 0 else Color(1.0, 0.84, 0.2, 0.55)
		gline.position = Vector2((x0 if gi == 0 else nx) + 150.0, 22)
		gline.size = Vector2((CW + GAP) * float(3 if gi == 0 else new_modes.size()) - GAP - 150.0, 4)
		gline.mouse_filter = Control.MOUSE_FILTER_IGNORE
		gline.set_meta("end_x", gline.position.x + gline.size.x)
		gl.set_meta("line", gline)
		modes_heads.append(gl)
		strip.add_child(gline)
	# 底部滑动提示：小圆点（第一屏 / 新玩法），跟着轨道位置亮
	modes_lane = lane
	lane.set_meta("strip_w", strip_w)
	modes_dots = []
	for di in 2:
		var dot := Panel.new()
		var dsb := StyleBoxFlat.new()
		dsb.bg_color = Color(1, 1, 1)
		dsb.set_corner_radius_all(9)
		dsb.border_color = INK
		dsb.set_border_width_all(3)
		dot.add_theme_stylebox_override("panel", dsb)
		dot.size = Vector2(40, 18)
		dot.position = Vector2(592.0 + 56.0 * float(di), 672)
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(dot)
		modes_dots.append(dot)
	for sp in specs:
		var mid: String = String(sp["id"])
		if hidden_modes.has(mid):
			continue
		if shown_pos.has(mid):
			sp["pos"] = shown_pos[mid]
			sp["sz"] = Vector2(CW, CH)
		var sz: Vector2 = sp["sz"]
		var card := Button.new()
		card.focus_mode = Control.FOCUS_NONE
		card.position = sp["pos"]
		card.size = sz
		card.pivot_offset = sz * 0.5
		card.clip_contents = false
		for sn in ["normal", "hover", "pressed"]:
			card.add_theme_stylebox_override(sn, _box(INK, 18, INK, 6, 10, 0.06))
		bind_juicy_button(card)
		card.pressed.connect(_on_mode_card_click.bind(mid))
		strip.add_child(card)
		# 内部裁切容器
		var inner := Control.new()
		inner.position = Vector2(6, 6)
		inner.size = Vector2(sz.x - 12.0, sz.y - 20.0)
		inner.clip_contents = true
		inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(inner)
		# 下半满幅明亮 3D 动作插画
		var art := TextureRect.new()
		art.texture = load(String(sp["banner"]))
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		art.position = Vector2(0, 68)
		art.size = Vector2(inner.size.x, inner.size.y - 68.0)
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_child(art)
		# 顶部高饱和主题色条 + 顶边高光
		var hdr := ColorRect.new()
		hdr.color = sp["hdr_col"]
		hdr.position = Vector2(0, 0)
		hdr.size = Vector2(inner.size.x, 82)
		hdr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_child(hdr)
		var hi := ColorRect.new()
		hi.color = Color(1, 1, 1, 0.25)
		hi.position = Vector2(0, 0)
		hi.size = Vector2(inner.size.x, 9)
		hi.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_child(hi)
		var div := ColorRect.new()
		div.color = INK
		div.position = Vector2(0, 80)
		div.size = Vector2(inner.size.x, 5)
		div.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_child(div)
		# 标题与副标题（左侧留出六边形徽章位置）
		var title := _label(String(sp["title"]), 36 if sz.x > 340.0 else 30, Color(1, 1, 1), 12)
		title.position = Vector2(106 if sz.x > 340.0 else 92, 6)
		if sz.x < 450.0:
			# 外语标题太长就缩字（ZtLang 读这个宽度，要在进树前设好）
			title.set_meta("zl_maxw", sz.x - 126.0)
		inner.add_child(title)
		var sub := _label(String(sp["sub"]), 17 if sz.x > 340.0 else 15, Color(0.10, 0.08, 0.14) if mid == "guard" else Color(1.0, 0.96, 0.90), 0 if mid == "guard" else 5)
		if mid == "boss" or mid == "endless":
			# 这两张卡进入的是守卫战关卡，说明文字用黄色并加大一档，避免被当成独立玩法
			sub.add_theme_color_override("font_color", YELLOW)
			sub.add_theme_font_size_override("font_size", 19 if sz.x > 450.0 else 16)
			sub.add_theme_constant_override("outline_size", 6)
		sub.position = Vector2(108 if sz.x > 340.0 else 94, 52 if sz.x > 340.0 else 48)
		if sz.x < 450.0:
			sub.set_meta("zl_maxw", sz.x - 128.0)
		inner.add_child(sub)
		if mid == "brew":
			# 大锅换规则：卡左下角「菜谱」按钮（看自己试出来的菜和全球首创者；右下角是「3v3 对战」角标）
			var bk: Button = _btn("菜谱", Vector2(104, 46), YELLOW, 22, -0.06, 6)
			bk.position = Vector2(16.0, sz.y - 64.0)
			bk.pressed.connect(func() -> void:
				if brew_book != null:
					brew_book.open())
			card.add_child(bk)
			bk.set_meta("zl_maxw", 92.0)
		# 左上跨边框六边形主题徽章（突破卡片边缘，立体感拉满！）
		var hex := TextureRect.new()
		hex.texture = load(String(sp["hex"]))
		hex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		hex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		var hsz: float = 114.0 if sz.x > 340.0 else 102.0
		hex.position = Vector2(-10, -14)
		hex.size = Vector2(hsz, hsz)
		hex.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(hex)
		# 塔防主线右上角星数：已获得 / 18，数字在 _fill_select() 里按存档 arena/guard_stars 刷新
		if bool(sp["stars"]):
			guard_star_lab = _label("★ 0/18", 30, Color(1, 1, 1), 10)
			guard_star_lab.position = Vector2(sz.x - 168.0, 6)
			guard_star_lab.size = Vector2(154, 66)
			guard_star_lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			guard_star_lab.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			guard_star_lab.mouse_filter = Control.MOUSE_FILTER_IGNORE
			card.add_child(guard_star_lab)
		# 角标只写真实状态：这一版全部是单人；boss / endless 实际进入的是守卫战第 6 / 第 5 关
		# 和荒野乱斗一样：模式都是联机匹配，没有第几关（守卫战 4 人合作，奶酪争霸 / 足球 3v3）
		var net_txt: Dictionary = {"guard": "4人合作", "boss": "单人 · 守卫战第6关", "cheese": "3v3 对战", "soccer": "3v3 对战", "endless": "单人 · 守卫战第5关", "stew": "3v3 对战", "brew": "3v3 对战", "ratking": "3v3 对战", "swap": "3v3 对战"}
		var net_w: Dictionary = {"guard": 100.0, "boss": 176.0, "cheese": 110.0, "soccer": 110.0, "endless": 176.0, "stew": 110.0, "brew": 110.0, "ratking": 110.0, "swap": 110.0}
		var npill := Panel.new()
		npill.add_theme_stylebox_override("panel", _box(Color(0.10, 0.38, 0.88), 10, INK, 3, 3, 0.10))
		npill.position = Vector2(sz.x - (float(net_w[mid]) + 14.0), sz.y - 54.0)
		npill.size = Vector2(float(net_w[mid]), 32)
		npill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(npill)
		var nl := _label(String(net_txt[mid]), 15, Color(1, 1, 1), 5)
		nl.size = npill.size - Vector2(0, 4)
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		npill.add_child(nl)
		sel_tabs[mid] = card
	# 构建「塔防主线」6关战役选关浮层
	_build_td_popup(root)


func _build_td_popup(parent: Control) -> void:
	td_popup = Control.new()
	td_popup.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	td_popup.visible = false
	td_popup.z_index = 40
	parent.add_child(td_popup)
	var veil_bg := ColorRect.new()
	veil_bg.color = Color(0.03, 0.08, 0.24, 0.72)
	veil_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	td_popup.add_child(veil_bg)
	var box := Panel.new()
	box.name = "Box"
	box.add_theme_stylebox_override("panel", _box(Color(0.07, 0.20, 0.56, 0.98), 24, YELLOW, 6, 12))
	box.position = Vector2(110, 96)
	box.size = Vector2(1060, 540)
	box.pivot_offset = Vector2(530, 270)
	td_popup.add_child(box)
	var hdr := Panel.new()
	hdr.add_theme_stylebox_override("panel", _box(Color(1.0, 0.70, 0.08), 18, INK, 4, 5))
	hdr.position = Vector2(20, 16)
	hdr.size = Vector2(1020, 74)
	box.add_child(hdr)
	var ht := _label("塔防主线 · 守卫厨房战役 (共 6 关)", 34, Color(1, 1, 1), 11)
	ht.position = Vector2(24, 12)
	hdr.add_child(ht)
	var close_b := _btn("✕", Vector2(58, 54), Color(0.92, 0.26, 0.24), 28, 0.0, 6)
	close_b.position = Vector2(948, 8)
	close_b.pressed.connect(_td_close)
	hdr.add_child(close_b)
	sel_scroll = ScrollContainer.new()
	sel_scroll.position = Vector2(28, 108)
	sel_scroll.size = Vector2(1004, 290)
	sel_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	sel_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(sel_scroll)
	sel_row = HBoxContainer.new()
	sel_row.add_theme_constant_override("separation", 16)
	sel_scroll.add_child(sel_row)
	sel_info = _label("", 22, YELLOW, 7)
	sel_info.position = Vector2(36, 434)
	box.add_child(sel_info)
	var go := _btn("开始守卫！", Vector2(288, 92), YELLOW, 38, 0.08, 10)
	go.position = Vector2(736, 418)
	go.add_theme_color_override("font_color", Color(1, 1, 1))
	go.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	go.add_theme_color_override("font_pressed_color", Color(1, 1, 1))
	go.add_theme_constant_override("outline_size", 12)
	go.pressed.connect(func():
		_td_close()
		_start_battle()
	)
	box.add_child(go)


func _diff_name(n: int) -> String:
	# 和 zt_arena.gd 的 _gd() 同一套名字：普通、困难、专家、大师，之后疯狂 I … 疯狂 X
	var names: Array = ["普通", "困难", "专家", "大师"]
	if n <= names.size():
		return String(names[n - 1])
	return "疯狂 " + String(["I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X"][n - names.size() - 1])


func _diff_col(n: int) -> Color:
	var cols: Array = [Color(0.30, 0.74, 0.30), Color(0.98, 0.70, 0.10), Color(0.96, 0.46, 0.10), Color(0.88, 0.20, 0.24)]
	return cols[n - 1] if n <= cols.size() else Color(0.58, 0.20, 0.84)


func _diff_info(n: int) -> String:
	var holes: int = mini(n, 4)
	var waves: int = mini(4 + n, 8)
	return "%d 个鼠洞 · %d 波" % [holes, waves] if n <= 4 else "4 个鼠洞 · 老鼠更强"


func _fill_diff_strip() -> void:
	# 大厅：对战按钮上方的 ◀ 难度 ▶ 条只在守卫战出现（淡入淡出）；按钮底部黑条守卫战写「难度：xx」，其他模式写「3v3 对战」
	if home_go_diff == null:
		return
	var g: bool = arena_mode == "guard"
	var open: int = clampi(int(cfg.get_value("arena", "guard_diff_open", 1)), 1, 14)
	var cur: int = clampi(int(cfg.get_value("arena", "guard_diff", 1)), 1, open)
	home_go_diff.text = ("难度：" + _diff_name(cur)) if g else ("3v3 排位" if ranked else "3v3 对战")
	home_diff_name.text = _diff_name(cur)
	# 大厅入场动画会把整组的透明度拉回 1，所以淡入淡出做在组里的每一块上
	var want: float = 1.0 if g else 0.0
	for c in home_diff_bar.get_children():
		if c is CanvasItem and not is_equal_approx((c as CanvasItem).modulate.a, want):
			c.create_tween().tween_property(c, "modulate:a", want, 0.22)
	home_arr_l.disabled = not g
	home_arr_r.disabled = not g
	home_arr_l.modulate = Color(1, 1, 1) if cur > 1 else Color(0.45, 0.45, 0.5, 0.6)
	home_arr_r.modulate = Color(1, 1, 1) if cur < open else Color(0.45, 0.45, 0.5, 0.6)


func _step_diff(step: int) -> void:
	var open: int = clampi(int(cfg.get_value("arena", "guard_diff_open", 1)), 1, 14)
	var cur: int = clampi(int(cfg.get_value("arena", "guard_diff", 1)), 1, open)
	var nxt: int = clampi(cur + step, 1, open)
	if nxt == cur:
		if step > 0:
			_say("赢下「%s」解锁「%s」" % [_diff_name(cur), _diff_name(mini(cur + 1, 14))])
		return
	_sfx("click")
	cfg.set_value("arena", "guard_diff", nxt)
	cfg.save(SAVE)
	Engine.set_meta("zt_guard_diff", nxt)
	_bounce_ctrl(home_diff_name)
	_refresh_home()


func _td_close() -> void:
	# 选关弹窗收起：淡出 + 卡片缩小，不硬关
	var box: Control = td_popup.get_node("Box")
	var tw := td_popup.create_tween()
	tw.set_parallel(true)
	tw.tween_property(td_popup, "modulate:a", 0.0, 0.16)
	tw.tween_property(box, "scale", Vector2(0.88, 0.88), 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(td_popup.hide)


func _on_mode_card_click(mid: String) -> void:
	if Time.get_ticks_msec() < drag_block_until:
		return   # 手指刚在卡片上左右拖过，不算点卡
	if sel_tabs.has(mid):
		var tb: Control = sel_tabs[mid]
		_bounce_ctrl(tb)
		_tap_ripple(tb.global_position + tb.size * 0.5)
	_sfx("click")
	if mid == "guard" or mid == "cheese" or mid == "soccer" or ARENA_BASE.has(mid):
		# 荒野乱斗的做法：选好模式就回大厅，大厅右下显示这个模式，点「开始对战」去匹配；不选关卡
		arena_mode = mid
		ranked = false   # 普通卡 = 普通匹配（不改排位分）；排位赛在大厅单独的排位入口里选
		cfg.set_value("ui", "arena_mode", arena_mode)
		cfg.set_value("ui", "ranked", false)
		cfg.save(SAVE)
		_refresh_home()
		_show_page("home", false)
		_say("已选择：" + String(ARENA_TITLE[mid]))
	elif mid == "boss":
		if not _guard_stage_open(6):
			return
		arena_mode = "guard"
		arena_stage = 6
		_refresh_home()
		_start_battle()
	elif mid == "endless":
		if not _guard_stage_open(5):
			return
		arena_mode = "guard"
		arena_stage = 5
		_refresh_home()
		_start_battle()
	else:
		arena_mode = mid
		arena_stage = 1
		_refresh_home()
		_start_battle()


func _guard_stage_open(n: int) -> bool:
	# 与选关弹窗同一条规则：第 n 关要求 arena/guard_open >= n；只读存档，不写
	var open: int = int(cfg.get_value("arena", "guard_open", 1))
	if n <= open:
		return true
	_say("先通关守卫战第 %d 关，才能进入第 %d 关" % [n - 1, n])
	return false


func _pick_mode_tab(m: String) -> void:
	_on_mode_card_click(m)


func _fill_select() -> void:
	for c in sel_row.get_children():
		c.get_parent().remove_child(c)
		c.queue_free()
	sel_cards = []
	var names: Array = ARENA_NAMES["guard"]
	var open: int = int(cfg.get_value("arena", "guard_open", 1))
	var got: Array = cfg.get_value("arena", "guard_stars", [])
	if guard_star_lab != null:
		var star_sum: int = 0
		for i in mini(got.size(), names.size()):
			star_sum += clampi(int(got[i]), 0, 3)
		guard_star_lab.text = "★ %d/%d" % [star_sum, names.size() * 3]
	for i in names.size():
		var n: int = i + 1
		var locked: bool = n > open
		var chosen: bool = n == arena_stage
		var card := Button.new()
		card.focus_mode = Control.FOCUS_NONE
		card.custom_minimum_size = Vector2(182, 260)
		card.pivot_offset = Vector2(91, 130)
		var bg_c: Color = Color(0.14, 0.44, 0.98) if chosen else (Color(0.10, 0.22, 0.52) if not locked else Color(0.08, 0.13, 0.28, 0.85))
		for sn in ["normal", "hover", "pressed", "disabled"]:
			card.add_theme_stylebox_override(sn, _box(bg_c, 16, YELLOW if chosen else INK, 5 if chosen else 4, 9 if chosen else 6))
		sel_row.add_child(card)
		var top_b := ColorRect.new()
		top_b.color = Color(1.0, 0.70, 0.10) if chosen else Color(0.18, 0.34, 0.68)
		top_b.position = Vector2(8, 8)
		top_b.size = Vector2(166, 38)
		top_b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(top_b)
		var num := _label("第 %d 关" % n, 22, Color(1, 1, 1), 7)
		num.position = Vector2(8, 10)
		num.size = Vector2(166, 34)
		num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		card.add_child(num)
		var pic := TextureRect.new()
		pic.texture = load("res://assets/zt/ui/banner_guard.jpg")
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		pic.position = Vector2(10, 52)
		pic.size = Vector2(162, 102)
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if locked:
			pic.modulate = Color(0.38, 0.44, 0.58)
		card.add_child(pic)
		var nm := _label(String(names[i]), 19, YELLOW if chosen else Color(1, 1, 1), 6)
		nm.position = Vector2(4, 160)
		nm.size = Vector2(174, 28)
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		card.add_child(nm)
		if locked:
			var lock := _label("通关上一关解锁", 14, Color(0.68, 0.76, 0.94), 4)
			lock.position = Vector2(4, 200)
			lock.size = Vector2(174, 26)
			lock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			card.add_child(lock)
		else:
			var have: int = int(got[i]) if i < got.size() else 0
			for k in 3:
				var star := _label("★", 34, YELLOW if k < have else Color(0.24, 0.34, 0.58), 6)
				star.position = Vector2(36 + 38 * k, 192)
				card.add_child(star)
		card.disabled = locked
		card.button_down.connect(_btn_down.bind(card))
		card.button_up.connect(_btn_up.bind(card))
		card.pressed.connect(_pick_stage.bind(n))
		sel_cards.append(card)
	sel_info.text = "塔防主线 · 第 %d 关 %s  |  5波鼠潮 · 辣椒/蜂蜜炮塔" % [arena_stage, String(names[arena_stage - 1])]
	_refresh_home()
	if rank_ui != null:
		rank_ui.refresh_ranked_card()


func _pick_stage(n: int) -> void:
	if n == arena_stage:
		return
	arena_stage = n
	_sfx("click")
	_fill_select()
	var card: Control = sel_cards[n - 1]
	_bounce_ctrl(card)
	_tap_ripple(card.global_position + card.size * 0.5)


func _pick_mode(_i: int) -> void:
	_show_page("modes")


# ---------- the pass: two reward tracks, thirty levels, three daily jobs

func _build_pass() -> void:
	var root := _page_root("pass")
	pass_root = Control.new()
	pass_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pass_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(pass_root)


func _pass_reward(lv: int, plus: bool) -> Array:
	# [kind, amount or skin id, toast text, picture, number on the card]
	# 每 5 级一轮，Lv.17–21 正好对上目标影片的格子
	var r: int = lv % 5
	if plus:
		if lv == 10:
			return ["skin", "flame", "烈焰主厨", "gift", ""]
		if lv == 30:
			return ["skin", "gold", "黄金厨神", "gift", ""]
		if r == 2:
			return ["cheese", 300, "2 个宝箱（300 奶酪）", "chest", ""]
		if r == 0:
			return ["cheese", 300, "2 个宝箱（300 奶酪）", "chest_gray", ""]
		if r == 3 or r == 1:
			return ["gems", 50, "50 宝石", "gems_pink", "50"]
		return ["box", 0, "颠勺盲盒", "gift", ""]
	if r == 2:
		return ["cheese", 100, "100 奶酪", "cheese", "100"]
	if r == 3:
		return ["cheese", 150, "150 奶酪", "cheese", "150"]
	if r == 0:
		return ["gems", 10, "10 宝石", "sack", ""]
	if r == 4:
		return ["xp", 100, "厨师帽（通行证经验 +100）", "hat_white", ""]
	return ["xp", 100, "厨师帽（通行证经验 +100）", "hat_cream", "100"]


func _pass_open(n: int) -> bool:
	# 照目标影片：Lv.18 时 Lv.19 的奖励已经可以领
	return n <= _pass_level() + 1


# where the picture sits inside a card, as in the video
const PASS_ICON_AT: Dictionary = {"cheese": [20, 12], "hat_white": [26, -6], "sack": [15, 6], "hat_cream": [19, 12], "chest": [10, 10], "gems_pink": [18, 20], "gift": [26, 4], "chest_gray": [8, 10]}


func _pass_card(parent: Control, pos: Vector2, n: int, plus: bool, done: bool, ready: bool) -> Control:
	var rw: Array = _pass_reward(n, plus)
	var milestone: bool = n % 5 == 0
	var kind: String = String(rw[0])
	var top: Color
	var bot: Color
	var edge: Color
	var strip: Color
	if kind == "box":
		top = Color(0.8, 0.52, 0.97)
		bot = Color(0.7, 0.4, 0.9)
		edge = Color(1.0, 0.92, 0.6)
		strip = Color(0.56, 0.3, 0.75)
	elif ready:
		top = Color(0.62, 0.9, 1.0)
		bot = Color(0.42, 0.78, 0.95)
		edge = Color(0.95, 1.0, 1.0)
		strip = Color(0.4, 0.62, 0.8)
	elif milestone and not plus:
		top = Color(0.68, 0.53, 0.3)
		bot = Color(0.6, 0.45, 0.25)
		edge = Color(0.36, 0.25, 0.12)
		strip = Color(0.48, 0.36, 0.2)
	elif milestone:
		top = Color(0.56, 0.53, 0.5)
		bot = Color(0.48, 0.46, 0.44)
		edge = Color(0.28, 0.27, 0.26)
		strip = Color(0.4, 0.39, 0.38)
	elif plus:
		top = Color(0.38, 0.78, 0.95)
		bot = Color(0.27, 0.64, 0.87)
		edge = Color(0.13, 0.36, 0.6)
		strip = Color(0.22, 0.5, 0.74)
	else:
		top = Color(0.97, 0.8, 0.42)
		bot = Color(0.94, 0.72, 0.33)
		edge = Color(0.72, 0.47, 0.16)
		strip = Color(0.74, 0.56, 0.26)
	# 已领取的条：影片里一张绿、一张深色，交替出现
	if done and (n + (1 if plus else 0)) % 2 == 0:
		strip = Color(0.36, 0.7, 0.24)
	var g := Control.new()
	g.position = pos
	g.size = Vector2(135, 144)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(g)
	if ready:
		var halo := TextureRect.new()
		halo.texture = _glow_tex()
		halo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		halo.modulate = Color(1.0, 0.95, 0.65, 0.0)
		halo.size = Vector2(300, 300)
		halo.position = Vector2(67, 72) - Vector2(150, 150)
		halo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		g.add_child(halo)
		var ht := halo.create_tween().set_loops()
		ht.tween_property(halo, "modulate:a", 0.95, 0.5).set_trans(Tween.TRANS_SINE)
		ht.tween_property(halo, "modulate:a", 0.35, 0.7).set_trans(Tween.TRANS_SINE)
		var glow := _vpanel(g, Rect2(-5, -5, 145, 154), Color(1, 1, 0.9, 0.0), 12, Color(1.0, 1.0, 0.85, 0.95), 4)
		glow.get_theme_stylebox("panel").shadow_color = Color(1.0, 0.95, 0.6, 0.9)
		glow.get_theme_stylebox("panel").shadow_size = 12
	_vgrad(g, Rect2(0, 0, 135, 144), top, bot, 8, edge, 2)
	_vpanel(g, Rect2(5, 104, 125, 34), strip, 4)
	if kind == "box":
		var cap := _vl("颠勺盲盒", 17, Color(1, 1, 1), 4)
		cap.position = Vector2(0, 2)
		cap.size = Vector2(135, 22)
		cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		g.add_child(cap)
	var pic: String = String(rw[3])
	var at: Array = PASS_ICON_AT[pic]
	var tex: Texture2D = load(LC + pic + ".png")
	g.add_child(_pic(LC + pic + ".png", Vector2(float(at[0]), float(at[1])), tex.get_size()))
	if String(rw[4]) != "":
		var al := _vl(String(rw[4]), 21, Color(1, 1, 1), 5)
		al.position = Vector2(0, 74)
		al.size = Vector2(135, 28)
		al.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		g.add_child(al)
	var st := _vl("已领取" if done else ("点击领取" if ready else "待解锁"), 19, Color(1, 1, 1), 5)
	st.position = Vector2(5, 104)
	st.size = Vector2(125, 34)
	st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	st.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	g.add_child(st)
	# 绿勾：已领取的卡打勾（免费行的里程碑卡照影片不打）。以前照影片给没解锁的卡也打了勾，
	# 现在 30 级都能滑着看，没解锁的打勾会让人误会，所以去掉
	if done and not (milestone and not plus):
		g.add_child(_pic(LC + "check.png", Vector2(84, -14), Vector2(51, 46)))
	var b := _vtap(g, _pass_take.bind(n, plus, g))
	if ready:
		# 影片里可领取的卡比别的卡大一圈，并轻轻起伏
		g.pivot_offset = g.size * 0.5
		g.scale = Vector2(1.1, 1.1)
		b.button_up.connect(func(): g.scale = Vector2(1.1, 1.1))
		pass_cards.append(b)
	return g


func _fill_pass() -> void:
	for c in pass_root.get_children():
		c.get_parent().remove_child(c)
		c.queue_free()
	pass_cards.clear()
	pass_ult = null
	var lv: int = _pass_level()
	var free_got: Array = cfg.get_value("pass", "free", [])
	var plus_got: Array = cfg.get_value("pass", "plus_took", [])
	var tl: Control = _corner(pass_root, Control.PRESET_TOP_LEFT, Vector2(0, 0))
	var mid: Control = _corner(pass_root, Control.PRESET_CENTER, Vector2(640, 360))
	var tr: Control = _corner(pass_root, Control.PRESET_TOP_RIGHT, Vector2(1280, 0))
	# 返回大厅
	var back := _vgroup(tl, Rect2(-14, -10, 262, 74))
	_vpanel(back, Rect2(-14, -10, 262, 74), Color(0.21, 0.24, 0.32), 8, Color(0.08, 0.09, 0.12), 2, 2, -0.15)
	var arw := Polygon2D.new()
	arw.polygon = PackedVector2Array([Vector2(26, 29), Vector2(46, 11), Vector2(52, 17), Vector2(42, 25), Vector2(66, 25), Vector2(66, 33), Vector2(42, 33), Vector2(52, 41), Vector2(46, 47)])
	arw.color = Color(1, 1, 1)
	arw.position = Vector2(2, 7) - back.position
	back.add_child(arw)
	_vlab(back, "返回大厅", 30, Rect2(80, 6, 150, 46), HORIZONTAL_ALIGNMENT_LEFT)
	_vtap(back, _go_home)
	var board := _vgroup(tr, Rect2(1199, 86, 69, 71))
	_vs(board, "clipboard", Vector2(1199, 86))
	# badge, title tag, level
	var tag := _vpanel(mid, Rect2(118, 102, 222, 60), Color(0.94, 0.76, 0.28), 4, Color(0.75, 0.52, 0.14), 2, 0, -0.08)
	_vlab(tag, "厨神通行证", 30, Rect2(34, 0, 180, 58), HORIZONTAL_ALIGNMENT_CENTER)
	_vs(mid, "pass_badge")
	_vlab(mid, "实习厨神", 15, Rect2(36, 160, 90, 22), HORIZONTAL_ALIGNMENT_CENTER, Color(0.86, 0.42, 0.78), 4)
	var xbar := _vpanel(mid, Rect2(466, 110, 390, 38), Color(0.19, 0.22, 0.31), 3)
	_vpanel(xbar, Rect2(0, 0, maxf(30.0, 52.0 + 240.0 * float(_pass_into()) / float(_pass_need(lv))), 38), Color(0.94, 0.68, 0.24), 3)
	_vlab(xbar, "Lv.%d (%d/%d XP)" % [lv, _pass_into(), _pass_need(lv)], 21, Rect2(70, 0, 300, 38), HORIZONTAL_ALIGNMENT_CENTER, Color(1, 1, 1), 4)
	_vs(mid, "lv_hex")
	_vlab(mid, str(lv), 27, Rect2(410, 104, 75, 52))
	# the reward track
	_vpanel(mid, Rect2(128, 182, 880, 392), Color(0.22, 0.46, 0.62, 0.55), 8)
	_vpanel(mid, Rect2(128, 182, 118, 392), Color(0.2, 0.4, 0.55, 0.6), 8)
	var dash := Line2D.new()
	dash.points = PackedVector2Array([Vector2(136, 340), Vector2(240, 340)])
	dash.width = 2
	dash.default_color = Color(0.55, 0.72, 0.82, 0.6)
	mid.add_child(dash)
	_vlab(mid, "免费\n奖励", 25, Rect2(128, 228, 118, 80))
	_vlab(mid, "豪华\n通行证", 25, Rect2(128, 440, 118, 80))
	_vs(mid, "row_badge")
	var lane: Control = load("res://scripts/zt_drag_lane.gd").new()
	lane.position = Vector2(246, 182)
	lane.size = Vector2(760, 392)
	lane.clip_contents = true
	lane.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid.add_child(lane)
	# 所有等级全部铺在一条长轨道上，手指左右拖着看；打开时停在当前等级前一级（和原来固定显示的 6 级是同一个位置）
	var start_lv: int = clampi(lv - 1, 1, PASS_MAX - 5)
	var track_w: float = 12.0 + 148.0 * float(PASS_MAX)
	var track := Control.new()
	track.size = Vector2(track_w, 392)
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lane.add_child(track)
	lane.track = track
	lane.menu = self
	lane.lo = 760.0 - track_w
	lane.hi = 0.0
	if pass_lane != null and is_instance_valid(pass_lane) and not is_nan(pass_keep_x):
		lane.scroll_to(pass_keep_x)
	else:
		lane.scroll_to(-148.0 * float(start_lv - 1))
	pass_keep_x = NAN
	pass_lane = lane
	_vpanel(track, Rect2(0, 188, track_w, 22), Color(0.21, 0.23, 0.3), 0)
	var open_to: float = 12.0 + 148.0 * float(lv) + 40.0
	_vpanel(track, Rect2(0, 188, clampf(open_to, 0.0, track_w), 22), Color(0.96, 0.7, 0.24), 0)
	lane = track
	var cards: Array = []
	for n in range(1, PASS_MAX + 1):
		var cx: float = 12.0 + float(n - 1) * 148.0
		_vpanel(lane, Rect2(cx, 6, 135, 22), Color(0.25, 0.42, 0.55), 2)
		_vlab(lane, "Lv.%d" % n, 17, Rect2(cx, 6, 135, 22), HORIZONTAL_ALIGNMENT_CENTER, Color(1, 1, 1), 4)
		var dia := Polygon2D.new()
		dia.polygon = PackedVector2Array([Vector2(cx + 67, 182), Vector2(cx + 75, 188), Vector2(cx + 59, 188)])
		dia.color = Color(0.96, 0.7, 0.24) if n <= lv + 1 else Color(0.21, 0.23, 0.3)
		lane.add_child(dia)
		_vlab(lane, "Lv.%d" % n, 17, Rect2(cx, 188, 135, 22), HORIZONTAL_ALIGNMENT_CENTER, Color(1, 1, 1), 4)
		var f_done: bool = free_got.has(n)
		var p_done: bool = plus_got.has(n)
		cards.append([Vector2(cx, 36), n, false, f_done, _pass_open(n) and not f_done])
		cards.append([Vector2(cx, 233), n, true, p_done, _pass_open(n) and not p_done])
	# cards that can be taken go on top so their glow spills over the others
	for c in cards:
		if not c[4]:
			_pass_card(lane, c[0], c[1], c[2], c[3], c[4])
	for c in cards:
		if c[4]:
			_pass_card(lane, c[0], c[1], c[2], c[3], c[4])
	# the top prize
	pass_ult = _vgroup(mid, Rect2(1036, 170, 234, 400))
	_vgrad(pass_ult, Rect2(1036, 170, 234, 400), Color(0.97, 0.8, 0.4), Color(0.95, 0.73, 0.31), 8, Color(0.72, 0.5, 0.16), 3)
	_vlab(pass_ult, "Lv.%d" % PASS_MAX, 25, Rect2(1036, 178, 234, 30))
	_vlab(pass_ult, "终极奖励", 27, Rect2(1036, 208, 234, 36))
	var stg: Dictionary = _stage(330.0, true, "classic", true, true, true)
	var sbox: SubViewportContainer = stg["box"]
	sbox.position = Vector2(-48, 74)
	pass_ult.add_child(sbox)
	_vlab(pass_ult, "黄金果冻皮肤", 21, Rect2(1036, 484, 234, 30))
	var us := _vpanel(pass_ult, Rect2(1046, 520, 214, 38), Color(0.69, 0.52, 0.25), 3)
	_vlab(us, "终极奖励 +45", 20, Rect2(0, 0, 214, 38))
	_vs(pass_ult, "arrow")
	_vtap(pass_ult, _say.bind("Lv.%d 解锁：黄金果冻皮肤" % PASS_MAX))
	# daily tasks
	_vpanel(mid, Rect2(222, 583, 130, 32), Color(0.22, 0.3, 0.4), 3, Color(0, 0, 0, 0), 0, 0, -0.2)
	_vlab(mid, "每日任务", 19, Rect2(222, 583, 130, 32))
	var tasks: Array = [
		["在灶台守卫战中击败15只老鼠", mini(15, int(cfg.get_value("stats", "kills", 15))), 15],
		["累计获得50块奶酪", mini(50, int(cfg.get_value("stats", "cheese_got", 32))), 50],
		["放置4座防御炮塔", mini(4, int(cfg.get_value("stats", "built", 1))), 4]]
	for i in tasks.size():
		var t: Array = tasks[i]
		var x0: float = [215.0, 467.0, 715.0][i]
		var card := _vpanel(mid, Rect2(x0, 615, 243, 68), Color(0.89, 0.93, 0.96), 8, Color(0.6, 0.7, 0.8), 2, 2)
		var tl2 := _vl(String(t[0]), 15, Color(0.25, 0.3, 0.4), 0)
		tl2.add_theme_constant_override("shadow_offset_y", 0)
		tl2.position = Vector2(12, 6)
		card.add_child(tl2)
		var bar := _vpanel(card, Rect2(12, 44, 220, 20), Color(0.2, 0.23, 0.31), 3)
		_vpanel(bar, Rect2(0, 0, maxf(8.0, 220.0 * float(t[1]) / float(t[2])), 20), Color(0.5, 0.8, 0.27), 3)
		var done_txt: String = " " + String(VTXT["done"]) if int(t[1]) >= int(t[2]) else ""
		_vlab(bar, "%d/%d%s" % [int(t[1]), int(t[2]), done_txt], 15, Rect2(0, 0, 220, 20), HORIZONTAL_ALIGNMENT_CENTER, Color(1, 1, 1), 4)
	_vs(mid, "info", Vector2(939, 594))
	# 激活豪华版（影片里豪华奖励已在领，按钮仍显示「激活豪华版」）
	var buy := _vgroup(mid, Rect2(995, 607, 264, 93))
	var bp := _vgrad(buy, Rect2(995, 607, 264, 93), Color(0.97, 0.82, 0.3), Color(0.94, 0.75, 0.2), 6, Color(0.42, 0.28, 0.08), 2)
	_vpanel(bp, Rect2(2, 78, 260, 13), Color(0.92, 0.66, 0.2), 4)
	_vlab(buy, "激活豪华版", 32, Rect2(995, 612, 264, 48))
	_vlab(buy, "剩余时间：14天", 16, Rect2(995, 660, 264, 26), HORIZONTAL_ALIGNMENT_CENTER, Color(0.33, 0.22, 0.08), 0)
	_shine(bp, 2.6)
	_vtap(buy, _pass_buy.bind(buy))
	pass_buy_btn = buy
	# sparkles at the lower left as the page opens, and a sparkle trail that sweeps over the track now and then
	for i in 6:
		_twinkle(mid, Vector2(20 + randf() * 120.0, 470 + randf() * 120.0), 14.0 + randf() * 10.0, randf() * 1.5)
	var comet := Control.new()
	comet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid.add_child(comet)
	var ct := comet.create_tween().set_loops()
	ct.tween_interval(1.8)
	ct.tween_callback(_comet.bind(comet, Vector2(30, 320), Vector2(1130, 330)))
	ct.tween_interval(2.8)
	_guide_hand_pass()


func _pass_buy(btn: Control) -> void:
	if bool(cfg.get_value("pass", "plus", false)):
		_say("豪华版已激活，剩余时间：14天")
		return
	cfg.set_value("pass", "plus", true)
	cfg.save(SAVE)
	_sfx("win")
	_burst(btn.global_position + btn.size * 0.5, 1.0)
	_fill_pass()
	_say("豪华通行证已激活！")


func _comet(parent: Control, from: Vector2, to: Vector2) -> void:
	if page != "pass":
		return
	# 影片里那道星光：从左边徽章附近起，弧形掠过两排卡，落到终极奖励
	var bend: Vector2 = Vector2((from.x + to.x) * 0.5, 560.0)
	for i in 18:
		var sz: float = 30.0 - float(i) * 1.3
		var s := _pic("res://assets/kitchen/ui3/ic_star.png", from - Vector2(sz, sz) * 0.5, Vector2(sz, sz))
		s.modulate = Color(1.0, 0.95, 0.7, 0.0)
		parent.add_child(s)
		var tw := s.create_tween()
		tw.tween_interval(0.03 * float(i))
		tw.tween_property(s, "modulate:a", 1.0 - float(i) * 0.04, 0.05)
		tw.tween_method(_comet_step.bind(s, from, bend, to, sz), 0.0, 1.0, 1.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.tween_property(s, "modulate:a", 0.0, 0.2)
		tw.tween_callback(s.queue_free)


func _comet_step(t: float, s: Control, from: Vector2, bend: Vector2, to: Vector2, sz: float) -> void:
	var p: Vector2 = from.lerp(bend, t).lerp(bend.lerp(to, t), t)
	s.position = p - Vector2(sz, sz) * 0.5
	s.rotation = t * 4.0


func _pass_take(n: int, plus: bool, card: Control = null) -> void:
	var key: String = "plus_took" if plus else "free"
	var took: Array = cfg.get_value("pass", key, [])
	if took.has(n) or not _pass_open(n):
		return
	if Time.get_ticks_msec() < drag_block_until:
		return   # 这一下是在拖轨道，不是点卡片
	if pass_lane != null and is_instance_valid(pass_lane) and pass_lane.track != null:
		pass_keep_x = pass_lane.track.position.x
	if plus and not bool(cfg.get_value("pass", "plus", false)):
		_say("激活豪华版后才能领取")
		_sfx("pop")
		# 光有一行小字容易看漏：让「激活豪华版」按钮连跳三下，玩家一眼知道该点哪
		if pass_buy_btn != null and is_instance_valid(pass_buy_btn):
			pass_buy_btn.pivot_offset = pass_buy_btn.size * 0.5
			var bt := pass_buy_btn.create_tween()
			for i in 3:
				bt.tween_property(pass_buy_btn, "scale", Vector2(1.16, 1.16), 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
				bt.tween_property(pass_buy_btn, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		return
	took.append(n)
	cfg.set_value("pass", key, took)
	var rw: Array = _pass_reward(n, plus)
	var was_c: int = cheese
	var was_g: int = gems
	var got: String = String(rw[2])
	if rw[0] == "box":
		var roll: int = 0 if demo_mode else randi() % 3
		if roll == 0:
			rw = ["cheese", 400]
			got = "颠勺盲盒：400 奶酪"
		elif roll == 1:
			rw = ["gems", 30]
			got = "颠勺盲盒：30 宝石"
		else:
			rw = ["xp", 150]
			got = "颠勺盲盒：通行证经验 +150"
	if rw[0] == "cheese":
		cheese += int(rw[1])
	elif rw[0] == "gems":
		gems += int(rw[1])
	elif rw[0] == "xp":
		pass_xp += int(rw[1])
		cfg.set_value("pass", "xp", pass_xp)
	elif not owned.has(rw[1]):
		owned.append(String(rw[1]))
	if card != null and is_instance_valid(card):
		var c: Vector2 = card.global_position + card.size * 0.5
		_burst(c, 2.0)
		_confetti(c)
		_swirl(c)
	_sfx("coin")
	_say("领到：%s" % got)
	_store(was_c, was_g)
	# 影片里卡片在特效散开后才变成已领取
	var tw := create_tween()
	tw.tween_interval(1.2)
	tw.tween_callback(func():
		if page == "pass":
			_fill_pass()
	)


func _swirl(at: Vector2) -> void:
	# a ring of golden sparks that spins once around the card
	var holder := Control.new()
	holder.position = at
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.z_index = 93
	add_child(holder)
	for i in 16:
		var a: float = TAU * float(i) / 16.0
		var s := _pic("res://assets/kitchen/ui3/ic_star.png", Vector2(cos(a) * 90.0, sin(a) * 40.0) - Vector2(9, 9), Vector2(18, 18))
		s.modulate = Color(1.0, 0.9, 0.45, 0.9)
		holder.add_child(s)
	var tw := holder.create_tween()
	tw.set_parallel(true)
	tw.tween_property(holder, "rotation", 0.0, 0.01)
	tw.tween_property(holder, "scale", Vector2(1.3, 1.3), 0.8).from(Vector2(0.4, 0.4)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(holder, "modulate:a", 0.0, 0.4).set_delay(0.5)
	tw.chain().tween_callback(holder.queue_free)


func _hand() -> TextureRect:
	if guide_hand == null:
		guide_hand = _pic(LC + "hand.png", Vector2.ZERO, Vector2(98, 98))
		guide_hand.z_index = 110
		guide_hand.pivot_offset = Vector2(6, 6)
		guide_hand.modulate.a = 0.0
		add_child(guide_hand)
	return guide_hand


func _hand_tap(tw: Tween, tip: Vector2, from: Vector2, press: Callable) -> void:
	# 影片里的引导手指：飘到位置、按下、松开；press 只在录像演示时真的点下去
	var h: TextureRect = _hand()
	tw.tween_callback(func():
		h.position = from - Vector2(6, 6)
		h.scale = Vector2.ONE
	)
	tw.tween_property(h, "modulate:a", 1.0, 0.17)
	tw.parallel().tween_property(h, "position", tip - Vector2(6, 6), 0.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(h, "scale", Vector2(0.84, 0.84), 0.17)
	tw.tween_callback(func(): _tap_ripple(tip))
	tw.tween_callback(press)
	tw.tween_property(h, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _hand_off() -> void:
	# 离开大厅或打开弹窗：引导手指立刻停下并淡出，不会跑到别的界面上
	if guide_tw != null:
		guide_tw.kill()
		guide_tw = null
	if guide_hand != null:
		var tw := guide_hand.create_tween()
		tw.tween_property(guide_hand, "modulate:a", 0.0, 0.1)


func _guide_hand_lobby() -> void:
	if guide_tw != null:
		guide_tw.kill()
	guide_tw = create_tween()
	guide_tw.tween_interval(2.0)
	guide_tw.tween_callback(_guide_hand_lobby_go)


func _guide_hand_lobby_go() -> void:
	if page != "home" or popup != "" or not _pass_has_ready():
		_hand().modulate.a = 0.0
		return
	guide_tw = create_tween()
	var tip: Vector2 = home_banner.global_position + Vector2(205, 56)
	_hand_tap(guide_tw, tip, tip + Vector2(40, 60), func():
		if demo_mode:
			_pass_banner_tap()
	)
	guide_tw.tween_interval(0.25)
	guide_tw.tween_property(_hand(), "modulate:a", 0.0, 0.15)
	guide_tw.tween_callback(func():
		if page == "home" and not demo_mode:
			_guide_hand_lobby()
	)


func _guide_hand_pass() -> void:
	if guide_tw != null:
		guide_tw.kill()
	_hand().modulate.a = 0.0
	if pass_cards.is_empty():
		_hand().modulate.a = 0.0
		return
	guide_tw = create_tween()
	guide_tw.tween_interval(4.4)
	guide_tw.tween_callback(_guide_hand_pass_go)


func _guide_hand_pass_go() -> void:
	if page != "pass" or pass_cards.is_empty() or pass_ult == null:
		return
	var card: Control = pass_cards[pass_cards.size() - 1].get_parent()
	# 轨道现在能滑：引导手只指当前看得见的可领卡片
	if pass_lane != null and is_instance_valid(pass_lane):
		var seen_rect: Rect2 = pass_lane.get_global_rect()
		var found: bool = false
		for i in range(pass_cards.size() - 1, -1, -1):
			var pc: Control = pass_cards[i].get_parent()
			if seen_rect.has_point(pc.global_position + Vector2(60, 60) * pc.get_global_transform().get_scale()):
				card = pc
				found = true
				break
		if not found:
			return
	guide_tw = create_tween()
	var ult_tip: Vector2 = pass_ult.global_position + Vector2(184, 360)
	_hand_tap(guide_tw, ult_tip, ult_tip + Vector2(40, 40), func(): pass)
	guide_tw.tween_interval(0.1)
	var tip: Vector2 = card.global_position + Vector2(115, 105)
	guide_tw.tween_property(_hand(), "position", tip - Vector2(6, 6), 0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	guide_tw.tween_property(_hand(), "scale", Vector2(0.84, 0.84), 0.17)
	guide_tw.tween_callback(func():
		_tap_ripple(tip)
		if demo_mode and is_instance_valid(card):
			_pass_take_card(card)
	)
	guide_tw.tween_property(_hand(), "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	guide_tw.tween_interval(0.5)
	guide_tw.tween_property(_hand(), "modulate:a", 0.0, 0.2)
	guide_tw.tween_callback(func():
		if page == "pass" and not demo_mode:
			_guide_hand_pass()
	)


func _pass_take_card(card: Control) -> void:
	for ch in card.get_children():
		if ch is Button:
			ch.emit_signal("pressed")
			return


func _pass_has_ready() -> bool:
	var free_got: Array = cfg.get_value("pass", "free", [])
	var plus_got: Array = cfg.get_value("pass", "plus_took", [])
	var plus_on: bool = bool(cfg.get_value("pass", "plus", false))
	for n in range(1, mini(PASS_MAX, _pass_level() + 1) + 1):
		if not free_got.has(n) or (plus_on and not plus_got.has(n)):
			return true
	return false


func _pass_banner_tap() -> void:
	# 影片：手指按下通行证卡 -> 卡上一团金光 -> 大厅退去，通行证从中间放大出来
	if page != "home":
		return
	_burst(home_banner.global_position + Vector2(170, 80), 0.9)
	var tw := create_tween()
	tw.tween_interval(0.3)
	tw.tween_callback(_show_page.bind("pass", false))


func _task_take(id: String) -> void:
	cfg.set_value("tasks", id + "_took", true)
	pass_xp += 60
	cfg.set_value("pass", "xp", pass_xp)
	cfg.save(SAVE)
	_sfx("upgrade")
	_say("通行证经验 +60")
	_fill_pass()


# ---------- team and settings

func _build_team() -> void:
	var card := _popup_root("team", "组队", Vector2(760, 440))
	team_info = Control.new()
	card.add_child(team_info)


func _fill_team() -> void:
	for c in team_info.get_children():
		c.get_parent().remove_child(c)
		c.queue_free()
	var ai: int = int(cfg.get_value("team", "ai", 0))
	for i in 4:
		var slot := Panel.new()
		var mine: bool = i == 0
		var bot: bool = i >= 1 and i <= ai
		# 用户 2026-12-12：代码画的深蓝格子不够商业，换果冻图：自己=金色果冻块，队友=深紫果冻块，空位=深紫凹槽
		var slot_sb: StyleBox = JellySkin._nine("row_gold.png", 22, 20, 22, 26) if mine else (JellySkin.tile() if bot else JellySkin.input())
		slot.add_theme_stylebox_override("panel", slot_sb if slot_sb != null else _box(Color(0.14, 0.22, 0.5) if (mine or bot) else Color(0.1, 0.14, 0.3), 16, YELLOW if mine else INK, 5, 5))
		slot.position = Vector2(30 + 178 * i, 84)
		slot.size = Vector2(164, 210)
		team_info.add_child(slot)
		if mine or bot:
			var face := _pic(LOBBY + "avatar.png" if mine else JellySkin.avatar("slot%d" % i), Vector2(32, 18), Vector2(100, 100))
			slot.add_child(face)
		else:
			if ResourceLoader.exists(LC + "invite_plus.png"):
				slot.add_child(_pic(LC + "invite_plus.png", Vector2(37, 24), Vector2(90, 90)))
			else:
				var plus := _label("+", 80, Color(0.6, 0.72, 1.0), 0)
				plus.size = Vector2(164, 130)
				plus.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				plus.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
				slot.add_child(plus)
		var nm := _label("实习厨神" if mine else ("AI 厨师 %d" % i if bot else "空位"), 20, Color(1, 1, 1), 6)
		nm.position = Vector2(0, 128)
		nm.size = Vector2(164, 30)
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		slot.add_child(nm)
		var role := _label("队长" if mine else ("AI 队友" if bot else "等待加入"), 15, Color(0.75, 0.85, 1.0), 4)
		role.position = Vector2(0, 162)
		role.size = Vector2(164, 24)
		role.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		slot.add_child(role)
	var add := _btn("添加 AI 队友" if ai < 3 else "AI 队友已满", Vector2(220, 60), Color(0.3, 0.7, 1.0), 24)
	add.position = Vector2(40, 318)
	add.disabled = ai >= 3
	add.pressed.connect(_team_set.bind(ai + 1))
	team_info.add_child(add)
	var clear := _btn("清空队伍", Vector2(170, 60), SLATE, 24)
	clear.position = Vector2(276, 318)
	clear.pressed.connect(_team_set.bind(0))
	team_info.add_child(clear)
	# 用户 2026-12-12：给玩家看的“开发中/说明”字样不像商业游戏，换成能用的“邀请好友”（打开好友页）
	var friend := _btn("邀请好友", Vector2(190, 60), YELLOW, 24)
	friend.position = Vector2(462, 318)
	friend.pressed.connect(_open.bind("friends"))
	team_info.add_child(friend)


func _team_set(n: int) -> void:
	cfg.set_value("team", "ai", clampi(n, 0, 3))
	cfg.save(SAVE)
	_fill_team()
	_stagger(team_info.get_children(), 0.0)


func _build_settings() -> void:
	var card := _popup_root("settings", "设置", Vector2(520, 556))
	settings_info = Control.new()
	card.add_child(settings_info)
	# 画质页：四档画质 + 自动，帧率（scripts/zt_gfx.gd）
	var gc := _popup_root("gfx", "画质", Vector2(960, 600))
	gfx_info = Control.new()
	gc.add_child(gfx_info)
	# 语言列表：21 种语言，每个按钮写这门语言自己的名字（不翻译）
	var lc := _popup_root("lang", "语言", Vector2(960, 600))
	lang_grid = GridContainer.new()
	lang_grid.columns = 3
	lang_grid.add_theme_constant_override("h_separation", 16)
	lang_grid.add_theme_constant_override("v_separation", 10)
	lang_grid.position = Vector2(42, 84)
	lc.add_child(lang_grid)


var lang_grid: GridContainer
var gfx_info: Control


func _fill_lang() -> void:
	for c in lang_grid.get_children():
		c.get_parent().remove_child(c)
		c.queue_free()
	for e in ZtLang.LANGS:
		var code: String = String(e[0])
		var cur: bool = code == ZtLang.locale
		var b := _btn(String(e[1]), Vector2(280, 60), YELLOW if cur else SLATE, 26, 0.0, 6)
		b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		# 每个名字用它自己语言的字体，选之前就能认出来
		b.add_theme_font_override("font", ZtLang.font_for(code))
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		b.pressed.connect(_pick_lang.bind(code))
		lang_grid.add_child(b)


func _pick_lang(code: String) -> void:
	if code == ZtLang.locale:
		_open("settings")
		return
	ZtLang.set_locale(code)
	# 换语言后整个大厅重建一次（字体、排版都按新语言来），回来时自动打开设置
	Engine.set_meta("zt_reopen_settings", true)
	_go_scene("res://zt_menu.tscn")


func _fill_settings() -> void:
	# 设置面板：一行一项的深色条（标签在左、开关在右），开关是绿/灰胶囊，圆钮滑动带回弹；下面是大号黄色按钮
	for c in settings_info.get_children():
		c.get_parent().remove_child(c)
		c.queue_free()
	var row := Panel.new()
	row.add_theme_stylebox_override("panel", _box(SLATE, 16, INK, 4, 5))
	row.position = Vector2(40, 84)
	row.size = Vector2(440, 84)
	settings_info.add_child(row)
	var lab := _label("声音", 30, Color(1, 1, 1), 8)
	lab.position = Vector2(28, 18)
	row.add_child(lab)
	var on: bool = not muted
	var sw := Panel.new()
	sw.add_theme_stylebox_override("panel", _box(Color(0.3, 0.82, 0.32) if on else Color(0.42, 0.44, 0.52), 26, INK, 4))
	sw.position = Vector2(300, 16)
	sw.size = Vector2(112, 52)
	sw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(sw)
	var knob := Panel.new()
	knob.add_theme_stylebox_override("panel", _box(Color(1, 1, 1), 20, INK, 3))
	knob.size = Vector2(40, 40)
	knob.position = Vector2(66 if on else 6, 6)
	knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sw.add_child(knob)
	var state := _label("开" if on else "关", 22, Color(1, 1, 1), 6)
	state.position = Vector2(16 if on else 62, 10)
	state.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sw.add_child(state)
	var hit := _vgroup(settings_info, Rect2(40, 84, 440, 84))
	_vtap(hit, _settings_mute_anim.bind(sw, knob, state))
	# 语言：左边写「语言」，右边是当前语言的名字和箭头，点开语言列表
	var lrow := Panel.new()
	lrow.add_theme_stylebox_override("panel", _box(SLATE, 16, INK, 4, 5))
	lrow.position = Vector2(40, 184)
	lrow.size = Vector2(440, 84)
	settings_info.add_child(lrow)
	var llab := _label("语言", 30, Color(1, 1, 1), 8)
	llab.position = Vector2(28, 18)
	lrow.add_child(llab)
	var pill := Panel.new()
	pill.add_theme_stylebox_override("panel", _box(NAVY, 22, INK, 4))
	pill.position = Vector2(196, 14)
	pill.size = Vector2(228, 56)
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lrow.add_child(pill)
	var cur := _label(ZtLang.native_name(ZtLang.locale), 24, YELLOW, 6)
	cur.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	cur.position = Vector2(10, 8)
	cur.size = Vector2(170, 40)
	cur.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cur.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cur.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	pill.add_child(cur)
	var arr := _label("›", 40, Color(1, 1, 1), 6)
	arr.position = Vector2(186, -2)
	pill.add_child(arr)
	var lhit := _vgroup(settings_info, Rect2(40, 184, 440, 84))
	_vtap(lhit, _open.bind("lang"))
	# 画质：左边写「画质」，右边是当前档位，点开画质页
	var grow := Panel.new()
	grow.add_theme_stylebox_override("panel", _box(SLATE, 16, INK, 4, 5))
	grow.position = Vector2(40, 284)
	grow.size = Vector2(440, 84)
	settings_info.add_child(grow)
	var glab := _label("画质", 30, Color(1, 1, 1), 8)
	glab.position = Vector2(28, 18)
	grow.add_child(glab)
	var gpill := Panel.new()
	gpill.add_theme_stylebox_override("panel", _box(NAVY, 22, INK, 4))
	gpill.position = Vector2(196, 14)
	gpill.size = Vector2(228, 56)
	gpill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grow.add_child(gpill)
	var gcur := _label(("自动 · %s" % ZtGfx.tier_name()) if ZtGfx.auto_mode else ZtGfx.tier_name(), 24, YELLOW, 6)
	gcur.position = Vector2(10, 8)
	gcur.size = Vector2(170, 40)
	gcur.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	gcur.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	gcur.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	gcur.set_meta("zl_maxw", 170.0)
	gpill.add_child(gcur)
	var garr := _label("›", 40, Color(1, 1, 1), 6)
	garr.position = Vector2(186, -2)
	gpill.add_child(garr)
	var ghit := _vgroup(settings_info, Rect2(40, 284, 440, 84))
	_vtap(ghit, _open.bind("gfx"))
	var how := _btn("玩法说明", Vector2(440, 78), YELLOW, 30)
	how.position = Vector2(40, 390)
	how.pressed.connect(_open.bind("help"))
	settings_info.add_child(how)
	var ver := _label("果冻大乱斗 V1 测试版", 16, Color(0.75, 0.82, 1.0), 4)
	ver.position = Vector2(0, 492)
	ver.size = Vector2(520, 24)
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	settings_info.add_child(ver)


const GFX_BLUE := Color(0.231, 0.655, 0.941)


func _fill_gfx() -> void:
	# 画质页：上面一排五个果冻按钮（自动 + 四档），中间说明当前档，下面一排帧率
	for c in gfx_info.get_children():
		c.get_parent().remove_child(c)
		c.queue_free()
	var head := _label("画面质量", 26, Color(1, 1, 1), 6)
	head.position = Vector2(40, 78)
	head.size = Vector2(880, 36)
	head.set_meta("zl_maxw", 880.0)
	gfx_info.add_child(head)
	var opts: Array = [-1, 0, 1, 2, 3]
	for i in opts.size():
		var t: int = opts[i]
		var sel: bool = (t == -1 and ZtGfx.auto_mode) or (t >= 0 and not ZtGfx.auto_mode and t == ZtGfx.manual_tier)
		# 自动模式下，自动选中的那一档用蓝色标出来
		var picked: bool = t >= 0 and ZtGfx.auto_mode and t == ZtGfx.tier
		var col: Color = YELLOW if sel else (GFX_BLUE if picked else SLATE)
		var b := _btn("自动" if t == -1 else ZtGfx.tier_name(t), Vector2(168, 76), col, 28, 0.0, 6)
		b.position = Vector2(36 + i * 180, 118)
		b.pressed.connect(_gfx_pick.bind(t))
		gfx_info.add_child(b)
	# 说明条
	var box := Panel.new()
	var gbox_sb: StyleBox = JellySkin.input()
	box.add_theme_stylebox_override("panel", gbox_sb if gbox_sb != null else _box(NAVY, 18, INK, 4))
	box.position = Vector2(36, 212)
	box.size = Vector2(888, 132)
	gfx_info.add_child(box)
	var desc_by: Dictionary = {
		0: "最省电、最不卡，适合老手机。",
		1: "清晰和流畅兼顾，大多数手机都稳。",
		2: "原生高清画面，柔和阴影，抗锯齿。",
		3: "最高清：4 倍抗锯齿、超清阴影、最细模型，更耗电。",
	}
	var d1: String = ("按手机性能自动选画质，打起来掉帧就自动调低。现在：%s" % ZtGfx.tier_name()) if ZtGfx.auto_mode else String(desc_by[ZtGfx.tier])
	var l1 := _label(d1, 24, YELLOW if ZtGfx.auto_mode else Color(1, 1, 1), 5)
	l1.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l1.position = Vector2(24, 14)
	l1.size = Vector2(840, 64)
	l1.set_meta("zl_h0", 64.0)
	box.add_child(l1)
	var l2 := _label("3D 画面 %dP · 界面和文字始终原生高清" % ZtGfx.render_height(), 20, Color(0.75, 0.82, 1.0), 4)
	l2.position = Vector2(24, 86)
	l2.size = Vector2(840, 30)
	l2.set_meta("zl_maxw", 840.0)
	box.add_child(l2)
	# 帧率
	var fh := _label("帧率", 26, Color(1, 1, 1), 6)
	fh.position = Vector2(40, 362)
	fh.size = Vector2(880, 36)
	fh.set_meta("zl_maxw", 880.0)
	gfx_info.add_child(fh)
	var fo: Array = ZtGfx.fps_options()
	for i in fo.size():
		var f: int = int(fo[i])
		var fb := _btn("%d 帧" % f, Vector2(200, 76), YELLOW if f == ZtGfx.fps else SLATE, 28, 0.0, 6)
		fb.position = Vector2(36 + i * 212, 402)
		fb.pressed.connect(_gfx_fps.bind(f))
		gfx_info.add_child(fb)
	var fn := _label("帧率越高越顺滑，也更耗电、更容易发热。", 20, Color(0.75, 0.82, 1.0), 4)
	fn.position = Vector2(40, 496)
	fn.size = Vector2(880, 30)
	fn.set_meta("zl_maxw", 880.0)
	gfx_info.add_child(fn)
	var back := _btn("返回设置", Vector2(240, 60), GFX_BLUE, 24, 0.0, 6)
	back.position = Vector2(684, 518)
	back.pressed.connect(_open.bind("settings"))
	gfx_info.add_child(back)


func _gfx_pick(t: int) -> void:
	if t == -1:
		ZtGfx.set_auto(true)
	else:
		ZtGfx.set_manual(t)
	# 换完档等一帧再填（3D 分辨率在这一帧才生效，说明里的像素数要用新值）
	await get_tree().process_frame
	if popup == "gfx":
		_fill_gfx()


func _gfx_fps(f: int) -> void:
	ZtGfx.set_fps(f)
	_fill_gfx()


func _settings_mute_anim(sw: Panel, knob: Panel, state: Label) -> void:
	_toggle_mute()
	var on: bool = not muted
	sw.add_theme_stylebox_override("panel", _box(Color(0.3, 0.82, 0.32) if on else Color(0.42, 0.44, 0.52), 26, INK, 4))
	state.text = "开" if on else "关"
	state.position.x = 16 if on else 62
	var tw := knob.create_tween()
	tw.tween_property(knob, "position:x", 66.0 if on else 6.0, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _settings_mute() -> void:
	_toggle_mute()
	_fill_settings()


func _popup_root(name_: String, title: String, size: Vector2) -> Panel:
	var veil := ColorRect.new()
	veil.color = Color(0.03, 0.02, 0.08, 0.72)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.visible = false
	add_child(veil)
	var card := Panel.new()
	var jp: StyleBox = JellySkin.panel("dark")
	card.add_theme_stylebox_override("panel", jp if jp != null else _box(NAVY, 22, INK, 6, 8))
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.position = -size * 0.5 + Vector2(0, 24)
	card.size = size
	card.pivot_offset = size * 0.5
	veil.add_child(card)
	var head := _label(title, 36, YELLOW, 12)
	head.position = Vector2(30, 10)
	card.add_child(head)
	var x := _btn("×", Vector2(56, 52), CORAL, 30, 0.0, 6)
	x.position = Vector2(size.x - 74, 12)
	x.pressed.connect(_close)
	card.add_child(x)
	popups[name_] = veil
	return card


func _open(name_: String) -> void:
	if popup != "":
		var prev: ColorRect = popups[popup]
		var ptw := prev.create_tween()
		ptw.tween_property(prev, "modulate:a", 0.0, 0.12)
		ptw.tween_callback(prev.hide)
	if name_ == "team" and net_ui != null:
		name_ = net_ui.team_popup_name()   # 联机在线时换成组队（队伍码）面板
	popup = name_
	_hand_off()
	if name_ == "levels":
		_fill_levels()
	elif name_ == "wardrobe":
		_fill_wardrobe()
	elif name_ == "team":
		_fill_team()
	elif name_ == "settings":
		_fill_settings()
	elif name_ == "lang":
		_fill_lang()
	elif name_ == "gfx":
		_fill_gfx()
	elif name_ == "evo_news" or name_ == "evo_dex":
		evo_ui.fill(name_)
	elif name_ == "friends":
		_fill_friends(bool(get_meta("social_search", false)))
		set_meta("social_search", false)
	elif name_ == "club":
		_fill_club()
	elif name_ == "chat":
		_fill_chat()
	elif rank_ui != null and rank_ui.owns(name_):
		rank_ui.fill(name_)
	elif battlelog_ui != null and battlelog_ui.owns(name_):
		battlelog_ui.fill(name_)
	elif brew_book != null and brew_book.owns(name_):
		brew_book.fill(name_)
	var veil: ColorRect = popups[name_]
	veil.visible = true
	veil.modulate.a = 0.0
	var card: Control = veil.get_child(0)
	var tw := create_tween()
	tw.tween_property(veil, "modulate:a", 1.0, 0.14)
	JellyPress.pop_in(card)
	if name_ == "levels":
		_stagger(level_grid.get_children(), 0.08)
	elif name_ == "wardrobe":
		_stagger(wardrobe_info.get_children(), 0.08)
	elif name_ == "team":
		_stagger(team_info.get_children(), 0.08)
	elif name_ == "settings":
		_stagger(settings_info.get_children(), 0.08)
	elif name_ == "lang":
		_stagger(lang_grid.get_children(), 0.06)
	elif name_ == "gfx":
		_stagger(gfx_info.get_children(), 0.05)


func _close() -> void:
	if popup == "":
		return
	var veil: ColorRect = popups[popup]
	var card: Control = veil.get_child(0)
	popup = ""
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(veil, "modulate:a", 0.0, 0.16).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(card, "scale", Vector2(0.88, 0.88), 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(veil.hide)
	if page == "home":
		_guide_hand_lobby()


func _build_levels() -> void:
	var card := _popup_root("levels", "主线战役", Vector2(900, 600))
	level_grid = GridContainer.new()
	level_grid.columns = 3
	level_grid.add_theme_constant_override("h_separation", 18)
	level_grid.add_theme_constant_override("v_separation", 12)
	level_grid.position = Vector2(42, 74)
	card.add_child(level_grid)


func _fill_levels() -> void:
	for c in level_grid.get_children():
		c.get_parent().remove_child(c)
		c.queue_free()
	for n in range(1, 10):
		var open: bool = n <= unlocked
		var b := _btn("", Vector2(260, 160), CREAM if open else Color(0.4, 0.42, 0.5), 18, 0.0, 8)
		level_grid.add_child(b)
		var thumb := _pic(A + "map%02d.jpg" % n, Vector2(10, 10), Vector2(240, 92))
		thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		thumb.modulate = Color(1, 1, 1) if open else Color(0.35, 0.35, 0.4)
		b.add_child(thumb)
		var nm := _label("%d  %s" % [n, NAMES[n - 1]], 18, INK, 0)
		nm.position = Vector2(14, 104)
		nm.size = Vector2(160, 40)
		nm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		nm.set_meta("zl_maxw", 156.0)   # 右边是星星 / 未解锁，外语关卡名别压上去
		b.add_child(nm)
		var got: int = int(stars[n - 1])
		var sl := _label(("★".repeat(got) + "☆".repeat(3 - got)) if open else "未解锁", 20 if open else 16, Color(0.85, 0.5, 0.05) if open else CREAM, 0)
		sl.position = Vector2(170, 104)
		sl.size = Vector2(80, 40)
		sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		sl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		b.add_child(sl)
		if open:
			b.pressed.connect(_pick.bind(n))
		else:
			b.pressed.connect(_say.bind("先通关第 %d 关" % (n - 1)))


func _build_help() -> void:
	var card := _popup_root("help", "玩法指南", Vector2(820, 520))
	var body := _label("· 左手拖动移动主厨，右手点平底锅挥锅\n· 点空地建炮塔，点炮塔升级或回收\n· 老鼠走到金门会偷走奶酪，20 块奶酪丢光就输\n· 敲碎木箱能拿奶酪；油桶一敲就炸\n· 蜂蜜减速后用辣椒点燃，触发焦糖炙烤\n· 蜂蜜减速后用肉丸砸中，留下拔丝陷阱\n· 通关按剩余奶酪给 1–3 星，星越多奖励越多\n· 奶酪在工坊里永久升级炮塔", 22, CREAM, 6)
	body.position = Vector2(40, 86)
	body.size = Vector2(740, 400)
	body.add_theme_constant_override("line_spacing", 10)
	card.add_child(body)


func _build_wardrobe() -> void:
	var card := _popup_root("wardrobe", "英雄", Vector2(1010, 560))
	wardrobe_info = Control.new()
	wardrobe_info.position = Vector2(34, 84)
	card.add_child(wardrobe_info)


func _fill_wardrobe() -> void:
	# 选了角色会重铺这一页：记住横向滑到哪了，铺完放回去，卡片不会跳回开头
	var keep_x: float = 0.0
	for c in wardrobe_info.get_children():
		if c.get("track") != null and c.get("track") is Control:
			keep_x = (c.get("track") as Control).position.x
		c.get_parent().remove_child(c)
		c.queue_free()
	# 角色卡片排成一条可以用手指左右拖的轨道（和通行证同一套：跟手、惯性、边缘回弹）。
	# 以前用 ScrollContainer，手指按在卡片的按钮上拖不动，手机上后面的角色根本滑不出来
	var sc: Control = load("res://scripts/zt_drag_lane.gd").new()
	sc.size = Vector2(944, 462)
	sc.clip_contents = true
	sc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wardrobe_info.add_child(sc)
	var strip := Control.new()
	var shown_n: int = 0
	for hs in HEROES:
		if not HERO_HIDDEN.has(String(hs[0])):
			shown_n += 1
	var strip_w: float = float(shown_n) * 321.0 + 220.0 - 21.0
	strip.size = Vector2(strip_w, 452)
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sc.add_child(strip)
	sc.track = strip
	sc.menu = self
	sc.lo = minf(0.0, 944.0 - strip_w)
	sc.hi = 0.0
	if strip_w < 944.0:
		# 卡片排不满一行时居中，右边不留一块空
		sc.lo = (944.0 - strip_w) * 0.5
		sc.hi = sc.lo
	sc.scroll_to(keep_x)
	# 第一张：进捏角色界面（试做）
	var mk := _btn("捏角色", Vector2(200, 448), Color(0.64, 0.38, 0.96), 32)
	mk.position = Vector2(0, 0)
	mk.pressed.connect(func() -> void:
		if Time.get_ticks_msec() >= drag_block_until:
			_go_scene("res://zt_cc.tscn"))
	strip.add_child(mk)
	var mk_t := _label("自己搭配\n发型 衣服 帽子\n武器 颜色", 17, Color(1, 1, 1), 6)
	mk_t.position = Vector2(0, 280)
	mk_t.size = Vector2(200, 100)
	mk_t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mk.add_child(mk_t)
	var x: float = 220.0
	spin = []
	for s in HEROES:
		var id: String = String(s[0])
		if HERO_HIDDEN.has(id):
			continue
		var rare: Array = RARITY[int(s[3])]
		var hue: Color = rare[1]
		var plate := Panel.new()
		# 用户 2026-12-12：英雄卡换果冻底（选中=金色果冻），模型脚下不再放蓝色金属圆台
		var plate_sb: StyleBox = JellySkin._nine("row_gold.png", 22, 20, 22, 26) if id == hero_id else JellySkin.tile()
		plate.add_theme_stylebox_override("panel", plate_sb if plate_sb != null else _box(Color(0.1, 0.11, 0.18), 16, YELLOW if id == hero_id else hue.darkened(0.35), 5, 6))
		plate.position = Vector2(x, 0)
		plate.size = Vector2(300, 448)
		strip.add_child(plate)
		var halo := TextureRect.new()
		halo.texture = Outfit._spark()
		halo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		halo.modulate = Color(hue.r, hue.g, hue.b, 0.4)
		halo.position = Vector2(-10, 10)
		halo.size = Vector2(320, 320)
		halo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		plate.add_child(halo)
		var st: Dictionary = _stage(292.0, true, String(s[5]), true, true, true, id)
		var show_box: SubViewportContainer = st["box"]
		show_box.position = Vector2(4, 22)
		plate.add_child(show_box)
		spin.append(st["pivot"])
		var turn_btn := Button.new()
		turn_btn.flat = true
		turn_btn.focus_mode = Control.FOCUS_NONE
		turn_btn.position = Vector2(10, 40)
		turn_btn.size = Vector2(280, 262)
		turn_btn.pressed.connect(func() -> void:
			if Time.get_ticks_msec() >= drag_block_until:
				_spin_kick(st["pivot"]))
		plate.add_child(turn_btn)
		var tag := Panel.new()
		tag.add_theme_stylebox_override("panel", _box(hue, 6, INK, 3, 3, 0.25))
		tag.position = Vector2(-8, 10)
		tag.size = Vector2(96, 34)
		plate.add_child(tag)
		var tl := _label(String(rare[0]), 19, Color(1, 1, 1), 6)
		tl.size = Vector2(96, 30)
		tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		tag.add_child(tl)
		var hint := _label("点模型旋转", 14, Color(0.75, 0.8, 0.95), 4)
		hint.position = Vector2(204, 16)
		plate.add_child(hint)
		# 英雄等级（用户 2026-12-11：角色要能升级，像荒野乱斗的英雄等级）：1–11 级，每级攻击、血量 +8%，花奶酪币；战斗里 zt_arena 读 [power] <id>
		var plv: int = clampi(int(cfg.get_value("power", id, 1)), 1, POWER_MAX)
		var lvt := _label("Lv %d" % plv, 22, YELLOW, 6)
		lvt.position = Vector2(110, 10)
		plate.add_child(lvt)
		if owned_heroes.has(id):
			var cost: int = _power_cost(plv)
			var up := _btn("已满级" if plv >= POWER_MAX else "升级 %d 奶酪币" % cost, Vector2(200, 44), Color(0.36, 0.80, 0.36), 18)
			up.position = Vector2(50, 254)
			up.disabled = plv >= POWER_MAX
			up.pressed.connect(_power_up.bind(id))
			plate.add_child(up)
		var nm := _label(String(s[1]), 27, Color(1, 1, 1), 8)
		nm.position = Vector2(0, 306)
		nm.size = Vector2(300, 40)
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		plate.add_child(nm)
		var about := _label(String(s[4]), 15, Color(0.82, 0.86, 1.0), 4)
		about.position = Vector2(0, 342)
		about.size = Vector2(300, 24)
		about.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		plate.add_child(about)
		var have: bool = owned_heroes.has(id)
		var text: String = "出战中" if id == hero_id else ("选择出战" if have else "%d 宝石" % int(s[2]))
		var go := _btn(text, Vector2(210, 56), CREAM if have else Color(0.72, 0.42, 0.98), 23)
		go.position = Vector2(45, 374)
		go.disabled = id == hero_id
		go.pressed.connect(_hero_press.bind(id, int(s[2]), String(s[5])))
		plate.add_child(go)
		x += 321.0


func _claim_daily() -> void:
	cfg.set_value("daily", "day", Time.get_date_string_from_system())
	var was: int = cheese
	cheese += 100
	_store(was, -1)
	_fill_shop()
	_say("奶酪 +100")
	_sfx("coin")


const POWER_MAX: int = 11
const POWER_STEP_PCT: int = 8


func _power_cost(lv: int) -> int:
	# 暂定：从 lv 升到 lv+1 要 100×lv 奶酪币（1→2 要 100，10→11 要 1000，满级共 5500）
	return 100 * lv


func _can_power_up() -> bool:
	# 有没有哪个已拥有的英雄，奶酪币够升下一级
	for id in owned_heroes:
		if not hero_defs.has(String(id)):
			continue
		var plv: int = clampi(int(cfg.get_value("power", String(id), 1)), 1, POWER_MAX)
		if plv < POWER_MAX and cheese >= _power_cost(plv):
			return true
	return false


func _power_up(id: String) -> void:
	if Time.get_ticks_msec() < drag_block_until:
		return   # 这一下是在拖角色列表，不是点按钮
	if Time.get_ticks_msec() - power_tap_ms < 400:
		return   # 手机上一次点击会来两个信号（触摸 + 模拟鼠标），不能一下扣两次钱升两级
	power_tap_ms = Time.get_ticks_msec()
	var plv: int = clampi(int(cfg.get_value("power", id, 1)), 1, POWER_MAX)
	if plv >= POWER_MAX:
		return
	var cost: int = _power_cost(plv)
	if cheese < cost:
		_say("奶酪币不够")
		return
	var was: int = cheese
	cheese -= cost
	cfg.set_value("power", id, plv + 1)
	_store(was, -1)
	_sfx("coin")
	_fill_wardrobe()
	_refresh_home()   # 大厅「厨师」上的可升级提示跟着变
	_say("升到 %d 级！攻击和血量都 +%d%%" % [plv + 1, POWER_STEP_PCT])


func _hero_press(id: String, price: int, fallback_skin: String) -> void:
	if Time.get_ticks_msec() < drag_block_until:
		return   # 这一下是在拖角色列表，不是点按钮
	if id == hero_id:
		return   # 已经是出战角色（手机上一次点击会来两个信号，第二个不能再触发一次切换）
	var was: int = gems
	if not owned_heroes.has(id):
		if gems < price:
			_say("宝石不够")
			return
		gems -= price
		owned_heroes.append(id)
	hero_id = id
	skin = fallback_skin
	_store(-1, was)
	_home_hero_swap()
	_dress_home()
	_fill_wardrobe()
	_say("已切换出战主角")


func _skin_press(id: String, price: int) -> void:
	var was: int = gems
	if not owned.has(id):
		if gems < price:
			_say("宝石不够")
			return
		gems -= price
		owned.append(id)
	skin = id
	_store(-1, was)
	_dress_home()
	_fill_wardrobe()
	_say("已换上新外观")


# ---------- workshop: three turret cards, the painting on its stand, the bars, the recipe, the upgrade

func _build_workshop() -> void:
	var root := _page_root("workshop")
	wk_root = Control.new()
	wk_root.set_anchors_preset(Control.PRESET_CENTER)
	wk_root.position = Vector2(-640, -360)
	wk_root.size = Vector2(1280, 720)
	wk_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(wk_root)


func _fill_workshop() -> void:
	for c in wk_root.get_children():
		c.get_parent().remove_child(c)
		c.queue_free()
	var t: Array = TOWERS[wk_sel]
	var kind: String = String(t[0])
	var lv: int = int(wk[kind])
	wk_cards = []
	var shelf := Panel.new()
	shelf.add_theme_stylebox_override("panel", _box(Color(0.1, 0.1, 0.2, 0.72), 22, Color(0, 0, 0, 0), 0))
	shelf.position = Vector2(30, 102)
	shelf.size = Vector2(432, 578)
	wk_root.add_child(shelf)
	for i in TOWERS.size():
		var on: bool = i == wk_sel
		var card := Button.new()
		card.focus_mode = Control.FOCUS_NONE
		card.position = Vector2(18, 16 + 186 * i)
		card.size = Vector2(396, 172)
		var sb := _box(Color(0.5, 0.31, 0.16) if on else Color(0.2, 0.23, 0.33), 18, Color(1.0, 0.66, 0.2) if on else Color(0.36, 0.42, 0.58), 5, 6)
		if on:
			sb.shadow_color = Color(1.0, 0.6, 0.15, 0.55)
			sb.shadow_size = 14
		for st in ["normal", "hover", "pressed"]:
			card.add_theme_stylebox_override(st, sb)
		bind_juicy_button(card)
		wk_cards.append(card)
		card.pressed.connect(_pick_tower.bind(i))
		shelf.add_child(card)
		card.add_child(_pic(ART + String(TOWERS[i][5]), Vector2(12, 10), Vector2(170, 146)))
		var nm := _label(String(TOWERS[i][1]), 30, Color(1, 1, 1), 10)
		nm.position = Vector2(186, 36)
		card.add_child(nm)
		var lvl := _label("Lv.%d" % int(wk[String(TOWERS[i][0])]), 28, Color(1, 1, 1), 10)
		lvl.position = Vector2(190, 86)
		card.add_child(lvl)
		if on:
			var picked := _label("已选择", 22, Color(1.0, 0.72, 0.2), 8)
			picked.position = Vector2(70, 124)
			card.add_child(picked)
	# the stand: a cone of light, a glowing disc, the painting bobbing above it
	var drum: Dictionary = _stage(640.0, false)
	var drum_box: SubViewportContainer = drum["box"]
	drum_box.position = Vector2(400, 86)
	# 用户线程 2026-12-12：炮塔下面的蓝色金属圆台和果冻画风不搭；果冻炮塔图自带底座，圆台不再放
	drum_box.queue_free()
	wk_art = _pic(ART + String(t[5]), Vector2(492, 96), Vector2(456, 420))
	wk_root.add_child(wk_art)
	var dmg_k: float = 1.0 + 0.08 * float(lv - 1)
	var rng_k: float = 1.0 + 0.03 * float(lv - 1)
	var rows: Array = [["攻击力", float(t[2]) * dmg_k, 72.0], ["射速", 60.0 / float(t[3]), 150.0], ["射程", float(t[4]) * rng_k * 10.0, 72.0]]
	var y: float = 130.0
	for r in rows:
		var cap := _label(String(r[0]), 28, Color(1, 1, 1), 10)
		cap.position = Vector2(958, y)
		wk_root.add_child(cap)
		var lit: int = clampi(int(round(float(r[1]) / float(r[2]) * 8.0)), 1, 8)
		for c in 8:
			var cell := Panel.new()
			cell.add_theme_stylebox_override("panel", _box(YELLOW if c < lit else Color(0.09, 0.1, 0.2), 3, INK if c < lit else Color(0.2, 0.22, 0.36), 2, 2 if c < lit else 0))
			cell.position = Vector2(958 + 31 * c, y + 42)
			cell.size = Vector2(28, 20)
			wk_root.add_child(cell)
		var val := _label(str(int(round(float(r[1])))), 28, Color(1, 1, 1), 10)
		val.position = Vector2(1212, y + 30)
		wk_root.add_child(val)
		y += 76.0
	var recipe := Panel.new()
	recipe.add_theme_stylebox_override("panel", _box(Color(0.1, 0.1, 0.22, 0.92), 18, Color(0, 0, 0, 0), 0))
	recipe.position = Vector2(946, 376)
	recipe.size = Vector2(314, 150)
	wk_root.add_child(recipe)
	var meat: bool = kind == "meat"
	var left := _label("蜂蜜+肉丸 = " if meat else "蜂蜜+辣椒 = ", 21, Color(1, 1, 1), 8)
	left.position = Vector2(14, 12)
	recipe.add_child(left)
	var right := _label("拔丝陷阱" if meat else "焦糖炙烤暴击", 21, YELLOW, 8)
	right.position = Vector2(150, 12)
	recipe.add_child(right)
	if ZtLang.locale != "zh_CN":
		# 外语：右半句紧跟在左半句后面，两段合起来超出面板就一起缩字
		var lt: String = ZtLang.t(left.text)
		var rt: String = ZtLang.t(right.text)
		var wl: float = font.get_string_size(lt, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x
		var wr: float = font.get_string_size(rt, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x
		var rk: float = minf(1.0, 286.0 / maxf(1.0, wl + wr + 6.0))
		for lb in [left, right]:
			lb.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			lb.add_theme_font_size_override("font_size", maxi(11, int(21.0 * rk)))
		left.text = lt
		right.text = rt
		right.position.x = 14.0 + (wl + 6.0) * rk
	recipe.add_child(_pic(ART + ("art_meat.png" if meat else "combo_chili.png"), Vector2(16, 62), Vector2(72, 72)))
	recipe.add_child(_pic(ART + "combo_honey.png", Vector2(122, 62), Vector2(72, 72)))
	recipe.add_child(_pic(ART + "combo_burst.png", Vector2(222, 58), Vector2(82, 78)))
	for mark in [["+", 94.0], ["=", 198.0]]:
		var sl := _label(String(mark[0]), 30, Color(1, 1, 1), 8)
		sl.position = Vector2(float(mark[1]), 76)
		recipe.add_child(sl)
	var note := _label("工坊等级 %d/5 · 每级攻击 +8%% 射程 +3%%" % lv, 15, Color(0.8, 0.85, 1.0), 5)
	note.position = Vector2(948, 536)
	wk_root.add_child(note)
	var cost: int = 150 * lv
	var by_point: bool = points > 0 and lv < 5
	var up := _btn("已满级" if lv >= 5 else ("强化点升级 ×%d" % points if by_point else "升级 (%d      )" % cost), Vector2(316, 96), YELLOW, 32 if by_point else 38, 0.0, 12)
	up.add_theme_color_override("font_color", Color(1, 1, 1))
	up.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	up.add_theme_color_override("font_pressed_color", Color(1, 1, 1))
	up.add_theme_constant_override("outline_size", 12)
	up.position = Vector2(944, 574)
	up.disabled = lv >= 5
	up.pressed.connect(_upgrade.bind(kind, cost))
	wk_root.add_child(up)
	if lv < 5 and not by_point:
		var ico := _pic(ART + "icon_cheese.png", Vector2(214, 18), Vector2(52, 46))
		up.add_child(ico)
		# 奶酪图标放进文字里留的空格处（各语言「升级」长短不同，按实际译文和字号量位置）
		up.draw.connect(_wk_icon_place.bind(up, ico))


func _wk_icon_place(up: Button, ico: Control) -> void:
	var shown: String = tr(up.text)
	var gap: int = shown.find("      ")
	if gap < 0:
		return
	var f: Font = up.get_theme_font("font")
	var fs: int = up.get_theme_font_size("font_size")
	var total: float = f.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var pre: float = f.get_string_size(shown.substr(0, gap), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var sp: float = f.get_string_size("      ", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var h: float = 46.0 * float(fs) / 38.0
	ico.size = Vector2(h * 52.0 / 46.0, h)
	ico.position = Vector2((up.size.x - total) * 0.5 + pre + (sp - ico.size.x) * 0.5, (up.size.y - h) * 0.5 - 6.0)


func _pick_tower(i: int) -> void:
	wk_sel = i
	_fill_workshop()


func _upgrade(kind: String, cost: int) -> void:
	if int(wk[kind]) >= 5:
		return
	var was: int = cheese
	if points > 0:
		points -= 1
	elif cheese < cost:
		_say("奶酪不够，去打一关或到商店看看")
		return
	else:
		cheese -= cost
	wk[kind] = int(wk[kind]) + 1
	_store(was, -1)
	_fill_workshop()
	_say("升级成功，下一场战斗生效")
	_sfx("upgrade")


# ---------- shop

func _build_shop() -> void:
	var root := _page_root("shop")
	shop_root = Control.new()
	shop_root.set_anchors_preset(Control.PRESET_CENTER)
	shop_root.position = Vector2(-640, -360)
	shop_root.size = Vector2(1280, 720)
	shop_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(shop_root)


func _ribbon(parent: Control, text: String, pos: Vector2, size: Vector2, font_size: int) -> void:
	var rb := Panel.new()
	rb.add_theme_stylebox_override("panel", _box(Color(0.9, 0.42, 0.2), 6, Color(0.5, 0.2, 0.08), 4, 4))
	rb.position = pos
	rb.size = size
	parent.add_child(rb)
	var l := _label(text, font_size, Color(1, 1, 1), 10)
	l.size = size - Vector2(0, 6)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	rb.add_child(l)


func _fill_shop() -> void:
	for c in shop_root.get_children():
		c.get_parent().remove_child(c)
		c.queue_free()
	shop_cards = []
	var today: String = Time.get_date_string_from_system()
	# left: today's box, and the free cheese under it
	var deal := Panel.new()
	deal.add_theme_stylebox_override("panel", _box(Color(0.17, 0.19, 0.27), 16, Color(0.9, 0.68, 0.3), 4, 6))
	deal.position = Vector2(60, 104)
	deal.size = Vector2(372, 392)
	shop_root.add_child(deal)
	shop_cards.append(deal)
	deal.add_child(_pic(ART + "shop_chest.png", Vector2(46, 62), Vector2(280, 200)))
	_ribbon(deal, "每日特惠礼盒", Vector2(-10, 10), Vector2(392, 56), 30)
	var what := _label("300 宝石 + 500 奶酪", 24, Color(1, 1, 1), 10)
	what.position = Vector2(0, 262)
	what.size = Vector2(372, 36)
	what.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	deal.add_child(what)
	var got_deal: bool = String(cfg.get_value("daily", "deal", "")) == today
	var buy := _btn("今日已购" if got_deal else "¥12  限购 3 折", Vector2(264, 66), YELLOW, 26, 0.0, 10)
	buy.add_theme_color_override("font_color", Color(1, 1, 1))
	buy.add_theme_constant_override("outline_size", 10)
	buy.position = Vector2(54, 306)
	buy.disabled = got_deal
	buy.pressed.connect(_pay_open.bind("每日特惠礼盒", "¥12", -1, "shop_chest.png"))
	deal.add_child(buy)
	var free := Panel.new()
	free.add_theme_stylebox_override("panel", _box(Color(0.2, 0.22, 0.14), 16, Color(0.75, 0.85, 0.35), 4, 6))
	free.position = Vector2(60, 512)
	free.size = Vector2(372, 172)
	shop_root.add_child(free)
	shop_cards.append(free)
	free.add_child(_pic(ART + "cheese_1.png", Vector2(10, 30), Vector2(140, 110)))
	var ft := _label("每日免费奶酪", 26, Color(1, 1, 1), 10)
	ft.position = Vector2(152, 14)
	free.add_child(ft)
	var fn := _label("+100", 34, YELLOW, 10)
	fn.position = Vector2(152, 48)
	free.add_child(fn)
	var claimed: bool = String(cfg.get_value("daily", "day", "")) == today
	var take := _btn("明天再来" if claimed else "免费领取", Vector2(190, 56), CREAM if claimed else Color(0.55, 0.85, 0.3), 24, 0.0, 8)
	take.position = Vector2(156, 100)
	take.disabled = claimed
	take.pressed.connect(_claim_daily)
	free.add_child(take)
	# picture, title, price text, gem price (0 = paid with money), what it gives, gems granted
	var goods: Array = [
		["gem_1.png", "60 宝石", "¥6", 0, "", 60], ["gem_2.png", "300 宝石", "¥30", 0, "", 300], ["gem_3.png", "980 宝石", "¥98", 0, "", 980],
		["cheese_1.png", "1000 奶酪", "50", 50, "cheese1000", 0], ["cheese_2.png", "3000 奶酪", "120", 120, "cheese3000", 0], ["mystery_box.png", "颠勺盲盒", "200", 200, "box", 0]]
	for row in 2:
		var tab := Panel.new()
		tab.add_theme_stylebox_override("panel", _box(Color(0.15, 0.17, 0.25), 8, Color(0, 0, 0, 0), 0, 0, -0.3))
		tab.position = Vector2(478, 88 + 312 * row)
		tab.size = Vector2(250 if row == 0 else 190, 44)
		shop_root.add_child(tab)
		var tl := _label("宝石充值" if row == 0 else "奶酪与盲盒", 26, Color(1, 1, 1), 8)
		tl.position = Vector2(20, 0)
		tl.size = Vector2(230, 40)
		tl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		tab.add_child(tl)
		for col in 3:
			var g: Array = goods[row * 3 + col]
			var is_box: bool = String(g[4]) == "box"
			var card := Panel.new()
			card.add_theme_stylebox_override("panel", _box(Color(0.24, 0.16, 0.36) if is_box else Color(0.17, 0.19, 0.27), 14, Color(0.8, 0.5, 1.0) if is_box else INK, 5, 6, 0.04))
			card.position = Vector2(470 + 256 * col, 134 + 312 * row)
			card.size = Vector2(236, 250)
			shop_root.add_child(card)
			shop_cards.append(card)
			var name_lab := _label(String(g[1]), 28 if String(g[1]).length() <= 6 else 24, Color(1, 1, 1), 10)
			name_lab.position = Vector2(0, 8)
			name_lab.size = Vector2(236, 40)
			name_lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			card.add_child(name_lab)
			card.add_child(_pic(ART + String(g[0]), Vector2(32, 52), Vector2(172, 124)))
			if is_box:
				var odds := _label("传说皮肤 · 奶酪 · 强化点", 14, Color(0.9, 0.82, 1.0), 4)
				odds.position = Vector2(0, 46)
				odds.size = Vector2(236, 20)
				odds.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				card.add_child(odds)
			var price := _btn(String(g[2]) + ("      " if int(g[3]) > 0 else ""), Vector2(136, 50), YELLOW, 26, 0.0, 6)
			price.add_theme_color_override("font_color", Color(1, 1, 1))
			price.add_theme_color_override("font_hover_color", Color(1, 1, 1))
			price.add_theme_color_override("font_pressed_color", Color(1, 1, 1))
			price.add_theme_constant_override("outline_size", 10)
			price.position = Vector2(50, 186)
			card.add_child(price)
			if is_box:
				price.add_child(_pic(ART + "icon_gem.png", Vector2(78, 6), Vector2(34, 32)))
				price.pressed.connect(_gacha_buy)
			elif int(g[3]) > 0:
				price.add_child(_pic(ART + "icon_gem.png", Vector2(78, 6), Vector2(34, 32)))
				price.pressed.connect(_buy.bind(String(g[4]), int(g[3])))
			else:
				price.pressed.connect(_pay_open.bind(String(g[1]), String(g[2]), int(g[5]), String(g[0])))


func _buy(what: String, price: int) -> void:
	if gems < price:
		_say("宝石不够，可以在上面充值")
		return
	var was_c: int = cheese
	var was_g: int = gems
	gems -= price
	cheese += 1000 if what == "cheese1000" else 3000
	_say("奶酪 +%d" % (cheese - was_c))
	_sfx("coin")
	_fly(ART + "icon_cheese.png", cheese_lab)
	_store(was_c, was_g)


# ---------- pretend checkout: nothing is charged, the gems simply arrive

func _build_pay() -> void:
	var card := _popup_root("pay", "模拟支付", Vector2(560, 430))
	pay_info = Control.new()
	card.add_child(pay_info)


func _pay_open(title: String, price: String, amount: int, pic: String) -> void:
	for c in pay_info.get_children():
		c.get_parent().remove_child(c)
		c.queue_free()
	pay_info.add_child(_pic(ART + pic, Vector2(40, 84), Vector2(170, 140)))
	var nm := _label(title, 34, Color(1, 1, 1), 10)
	nm.position = Vector2(230, 96)
	pay_info.add_child(nm)
	var pr := _label(price, 44, YELLOW, 12)
	pr.position = Vector2(230, 144)
	pay_info.add_child(pr)
	var note := _label("测试版模拟支付：不会真的扣钱，确认后直接到账。\n正式上架前要换成 App Store 内购。", 17, Color(0.82, 0.86, 1.0), 5)
	note.position = Vector2(40, 238)
	note.size = Vector2(480, 60)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pay_info.add_child(note)
	var no := _btn("取消", Vector2(190, 66), SLATE, 28)
	no.position = Vector2(50, 326)
	no.pressed.connect(_close)
	pay_info.add_child(no)
	var yes := _btn("确认支付", Vector2(230, 66), Color(0.4, 0.8, 0.35), 28)
	yes.position = Vector2(280, 326)
	yes.pressed.connect(_pay_confirm.bind(amount))
	pay_info.add_child(yes)
	_open("pay")


func _pay_confirm(amount: int) -> void:
	var was_c: int = cheese
	var was_g: int = gems
	if amount == -2:
		cfg.set_value("pass", "plus", true)
		cfg.save(SAVE)
		_close()
		_sfx("upgrade")
		_say("豪华通行证已解锁")
		_fill_pass()
		return
	if amount < 0:
		# the daily box
		gems += 300
		cheese += 500
		cfg.set_value("daily", "deal", Time.get_date_string_from_system())
	else:
		gems += amount
	_close()
	_sfx("coin")
	_fly(ART + "icon_gem.png", gem_lab)
	_store(was_c, was_g)
	_fill_shop()
	_say("宝石 +%d 已到账" % (gems - was_g))


func _fly(pic: String, to: Control) -> void:
	# a handful of icons leave the middle of the screen and land on the counter in the top bar
	var from: Vector2 = get_viewport_rect().size * 0.5
	var goal: Vector2 = to.global_position + to.size * 0.5 - Vector2(60, 0)
	for i in 12:
		var ic := _pic(pic, from + Vector2(randf_range(-90, 90), randf_range(-60, 60)) - Vector2(24, 24), Vector2(48, 48))
		ic.z_index = 50
		add_child(ic)
		ic.pivot_offset = Vector2(24, 24)
		ic.scale = Vector2.ZERO
		var tw := ic.create_tween()
		tw.tween_interval(0.04 * float(i))
		tw.tween_property(ic, "scale", Vector2.ONE * 1.2, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(ic, "position", goal - Vector2(24, 24), 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(ic, "scale", Vector2.ONE * 0.5, 0.42)
		tw.tween_callback(_sparks.bind(goal))
		tw.tween_callback(ic.queue_free)


# ---------- the tossed blind box

func _gacha_buy() -> void:
	if gacha != null:
		return
	if gems < 200:
		_say("宝石不够，可以在上面充值")
		return
	var was_c: int = cheese
	var was_g: int = gems
	gems -= 200
	# the prize is decided and saved before the show starts, so closing the game mid-way loses nothing
	var missing: Array = []
	for s in SKINS:
		if int(s[3]) == 2 and not owned.has(s[0]):
			missing.append(String(s[0]))
	var roll: float = randf()
	var prize: Array = []
	if roll < 0.12 and not missing.is_empty():
		var id: String = missing[randi() % missing.size()]
		owned.append(id)
		prize = ["skin", id]
	elif roll < 0.45:
		var n: int = 2 if roll < 0.2 else 1
		points += n
		prize = ["points", n]
	else:
		var n2: int = [800, 1200, 2500][randi() % 3]
		cheese += n2
		prize = ["cheese", n2]
	_store(was_c if prize[0] != "cheese" else cheese, was_g)
	_gacha_run(prize, false)


func _gacha_run(prize: Array, held: bool) -> void:
	var gold: bool = prize[0] == "skin"
	var hue: Color = Color(1.0, 0.76, 0.2) if gold else Color(0.72, 0.42, 1.0)
	gacha = Control.new()
	gacha.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	gacha.z_index = 40
	add_child(gacha)
	var veil := ColorRect.new()
	veil.color = Color(0.04, 0.02, 0.1, 0.94)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	gacha.add_child(veil)
	var mid := Control.new()
	mid.set_anchors_preset(Control.PRESET_CENTER)
	gacha.add_child(mid)
	var head := _label("颠勺盲盒", 46, YELLOW, 14)
	head.position = Vector2(-300, -330)
	head.size = Vector2(600, 60)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mid.add_child(head)
	# the pillar of light, hidden until the box bursts
	var pillar := Polygon2D.new()
	pillar.polygon = PackedVector2Array([Vector2(-150, -420), Vector2(150, -420), Vector2(70, 260), Vector2(-70, 260)])
	var top_c := Color(hue.r, hue.g, hue.b, 0.0)
	var low_c := Color(hue.r, hue.g, hue.b, 0.75)
	pillar.vertex_colors = PackedColorArray([top_c, top_c, low_c, low_c])
	pillar.scale = Vector2(0.0, 1.0)
	mid.add_child(pillar)
	var halo := TextureRect.new()
	halo.texture = Outfit._spark()
	halo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	halo.modulate = Color(hue.r, hue.g, hue.b, 0.0)
	halo.position = Vector2(-330, -390)
	halo.size = Vector2(660, 660)
	mid.add_child(halo)
	var pan := _pic(A + "ui/pan.png", Vector2(-130, 60), Vector2(260, 260))
	pan.name = "pan"
	head.name = "head"
	pan.pivot_offset = Vector2(130, 130)
	mid.add_child(pan)
	var box := _pic(ART + "mystery_box.png", Vector2(-95, -40), Vector2(190, 160))
	box.pivot_offset = Vector2(95, 80)
	mid.add_child(box)
	var tw := gacha.create_tween()
	# 1. the pan winds up: shakes that grow
	for i in 10:
		var amp: float = 4.0 + 2.2 * float(i)
		var side: float = -1.0 if i % 2 == 0 else 1.0
		tw.tween_property(pan, "position:x", -130.0 + amp * side, 0.07)
		tw.parallel().tween_property(box, "position:x", -95.0 + amp * side * 0.8, 0.07)
		tw.parallel().tween_property(pan, "rotation", 0.03 * side * float(i) * 0.3, 0.07)
	tw.tween_property(pan, "position", Vector2(-130, 96), 0.12).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(box, "position", Vector2(-95, -4), 0.12)
	tw.parallel().tween_property(pan, "rotation", 0.0, 0.12)
	# 2. the toss
	tw.tween_callback(_sfx.bind("upgrade"))
	tw.tween_property(pan, "position:y", -10.0, 0.1).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(box, "position:y", -300.0, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(box, "rotation", TAU * 2.0, 0.42)
	tw.parallel().tween_property(box, "scale", Vector2.ONE * 1.25, 0.42)
	tw.tween_property(pan, "position:y", 60.0, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# 3. the burst
	tw.tween_callback(_gacha_burst.bind(mid, box, pillar, halo, prize, hue, held))


func _gacha_burst(mid: Control, box: Control, pillar: Polygon2D, halo: Control, prize: Array, hue: Color, held: bool) -> void:
	_sfx("coin")
	box.visible = false
	mid.get_node("pan").visible = false
	mid.get_node("head").visible = false
	var flash := ColorRect.new()
	flash.color = Color(1, 1, 1, 0.9)
	flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gacha.add_child(flash)
	var tw := gacha.create_tween()
	tw.set_parallel(true)
	tw.tween_property(flash, "color:a", 0.0, 0.35)
	tw.tween_property(pillar, "scale:x", 1.0, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(halo, "modulate:a", 0.75, 0.2)
	# the whole screen jolts
	var jolt := gacha.create_tween()
	for i in 6:
		jolt.tween_property(gacha, "position", Vector2(randf_range(-16, 16), randf_range(-12, 12)) * (1.0 - float(i) / 6.0), 0.04)
	jolt.tween_property(gacha, "position", Vector2.ZERO, 0.04)
	var centre: Vector2 = get_viewport_rect().size * 0.5 + Vector2(0, -220)
	for i in 5:
		_sparks(centre + Vector2(randf_range(-120, 120), randf_range(-80, 80)))
	# 4. the prize card
	var names: Dictionary = {"skin": "传说主厨外观", "points": "炮塔强化点", "cheese": "一大堆奶酪"}
	var title: String = String(names[prize[0]])
	var detail: String = ""
	var pic: String = ART + "cheese_2.png"
	var rare: int = 1
	if prize[0] == "skin":
		rare = 2
		for s in SKINS:
			if s[0] == prize[1]:
				detail = "%s · 已放进主厨外观" % String(s[1])
		pic = ART + "avatar_chef.png"
	elif prize[0] == "points":
		detail = "×%d · 到炮塔工坊免费升一级" % int(prize[1])
		pic = ART + "art_chili.png"
	else:
		detail = "+%d 奶酪" % int(prize[1])
	var card := Panel.new()
	card.add_theme_stylebox_override("panel", _box(NAVY, 22, hue, 6, 8))
	card.position = Vector2(-210, -300)
	card.size = Vector2(420, 330)
	card.pivot_offset = Vector2(210, 165)
	card.scale = Vector2(0.2, 0.2)
	card.modulate.a = 0.0
	mid.add_child(card)
	var tag := Panel.new()
	tag.add_theme_stylebox_override("panel", _box(RARITY[rare][1], 6, INK, 3, 3, 0.25))
	tag.position = Vector2(-10, 14)
	tag.size = Vector2(110, 38)
	card.add_child(tag)
	var tl := _label(String(RARITY[rare][0]), 21, Color(1, 1, 1), 6)
	tl.size = Vector2(110, 34)
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tag.add_child(tl)
	if prize[0] == "skin":
		var st: Dictionary = _stage(230.0, true, String(prize[1]), true, true, true)
		var sb: SubViewportContainer = st["box"]
		sb.position = Vector2(95, 4)
		card.add_child(sb)
		spin.append(st["pivot"])
	else:
		card.add_child(_pic(pic, Vector2(120, 34), Vector2(180, 150)))
	var nm := _label(title, 32, hue, 10)
	nm.position = Vector2(0, 196)
	nm.size = Vector2(420, 44)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	card.add_child(nm)
	var dl := _label(detail, 20, Color(1, 1, 1), 6)
	dl.position = Vector2(0, 242)
	dl.size = Vector2(420, 30)
	dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	card.add_child(dl)
	var ok := _btn("收下", Vector2(220, 64), YELLOW, 30)
	ok.position = Vector2(-110, 70)
	ok.modulate.a = 0.0
	ok.pressed.connect(_gacha_done)
	mid.add_child(ok)
	var pop := gacha.create_tween()
	pop.tween_interval(0.22)
	pop.tween_property(card, "modulate:a", 1.0, 0.08)
	pop.parallel().tween_property(card, "scale", Vector2.ONE, 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	pop.tween_property(ok, "modulate:a", 1.0, 0.15)
	if held:
		ok.disabled = true


func _gacha_done() -> void:
	if gacha == null:
		return
	var g: Control = gacha
	gacha = null
	var tw := g.create_tween()
	tw.tween_property(g, "modulate:a", 0.0, 0.15)
	tw.tween_callback(g.queue_free)
	_fill_shop()
	_roll(cheese_lab, cheese, cheese)


# ---------- the loading card between the menu and a battle

func _show_loading(until: float, then_go: bool) -> void:
	_hand_off()   # 引导手指不跟到加载画面上
	loading = Control.new()
	loading.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(loading)
	var pic := TextureRect.new()
	pic.texture = load(ART + "bg_loading_1.jpg")
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	loading.add_child(pic)
	var low := Control.new()
	low.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	low.position = Vector2(-640, -210)
	low.size = Vector2(1280, 210)
	loading.add_child(low)
	var cap := _label("正在热锅备战… 0%", 46, Color(1.0, 0.86, 0.45), 16)
	cap.position = Vector2(0, 0)
	cap.size = Vector2(1280, 64)
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	low.add_child(cap)
	var track := Panel.new()
	track.add_theme_stylebox_override("panel", _box(Color(0.1, 0.08, 0.08), 22, Color(0.72, 0.68, 0.62), 6, 4))
	track.position = Vector2(232, 70)
	track.size = Vector2(816, 56)
	low.add_child(track)
	var fill := Panel.new()
	fill.add_theme_stylebox_override("panel", _box(Color(1.0, 0.62, 0.1), 16, Color(1.0, 0.86, 0.3), 4))
	fill.position = Vector2(10, 9)
	fill.size = Vector2(20, 34)
	track.add_child(fill)
	var rider := _pic(ART + "cheese_1.png", Vector2(0, -50), Vector2(64, 56))
	track.add_child(rider)
	var tip := Panel.new()
	tip.add_theme_stylebox_override("panel", _box(Color(0.1, 0.13, 0.2, 0.95), 10, INK, 4))
	tip.position = Vector2(290, 144)
	tip.size = Vector2(700, 48)
	low.add_child(tip)
	var tl := _label("小提示：" + String(TIPS[randi() % TIPS.size()]), 22, Color(1, 1, 1), 8)
	tl.size = Vector2(700, 44)
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tip.add_child(tl)
	loading.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(loading, "modulate:a", 1.0, 0.12)
	tw.tween_method(_loading_step.bind(cap, fill, rider), 0.0, until, 1.0 * until).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if then_go:
		tw.tween_callback(_go_scene.bind("res://zt_game.tscn"))


func _go_scene(path: String) -> void:
	# 换场景走全局光圈过场（scripts/zt_fade.gd），不硬切
	var fade: Node = get_node_or_null("/root/ZtFade")
	if fade != null:
		fade.call("go", path)
	else:
		get_tree().change_scene_to_file(path)


func _loading_step(v: float, cap: Label, fill: Panel, rider: Control) -> void:
	cap.text = "正在热锅备战… %d%%" % int(v * 100.0)
	fill.size.x = 20.0 + 776.0 * v
	rider.position = Vector2(fill.size.x - 22.0, -48.0 + sin(v * 26.0) * 7.0)


func _pick(n: int) -> void:
	Engine.set_meta("zt_level", n)
	_show_loading(1.0, true)


func _run_full_tour() -> void:
	# 完整实机录屏：主大厅 -> 上2下3六边形模式页 -> 点击塔防主线弹出6关战役 -> 选关开战 -> 备战加载 -> 实机战斗
	Engine.set_meta("zt_auto_demo", true)
	home_spin = 1.6
	var tw := create_tween()
	tw.tween_interval(1.5)
	# 1. 点击右下模式卡进入「游戏模式」
	tw.tween_callback(func():
		_tap_ripple(Vector2(820, 635))
		_sfx("click")
	)
	tw.tween_interval(0.22)
	tw.tween_callback(func(): _show_page("modes"))
	# 2. 在上2下3模式页停留 2.2 秒充分展示五张亮色 3D 卡片与六边形徽章
	tw.tween_interval(2.2)
	# 3. 点击左上「塔防主线」大卡 -> 弹出 6 关塔防战役选关界面
	tw.tween_callback(func(): _on_mode_card_click("guard"))
	tw.tween_interval(1.8)
	# 4. 点击「开始守卫！」进入备战加载 -> 无缝切入 3D 战场
	tw.tween_callback(func():
		_tap_ripple(Vector2(990, 560), Color(1.0, 0.86, 0.24, 1.0))
		td_popup.visible = false
		_start_battle()
	)


# ---------- 好友 / 战队 / 聊天（照荒野乱斗大厅右侧三个入口）----------
# 联机服务器还没接：好友、战队成员、聊天对象都是本地 AI 厨师，存档在 [social]。界面上写明「AI」，不假装是真人。
const SOCIAL_CLUBS: Array = [["铁锅联盟", 24, 1200], ["芝士骑士团", 18, 800], ["辣味小分队", 30, 2400], ["蜂蜜工坊", 12, 300], ["深夜食堂", 27, 1600]]
const QUICK_CHAT: Array = ["来一局！", "守住奶酪台！", "我来开团", "谢谢！", "打得好！", "再来一把"]
const AI_REPLY: Array = ["好嘞，马上来！", "冲冲冲！", "我刚打完一局，等我一下", "今天守卫战到疯狂几了？", "打得好！", "奶酪台交给我", "我去开个房间"]
var friends_info: Control
var club_info: Control
var chat_info: Control
var chat_box: VBoxContainer
var chat_scroll: ScrollContainer
var chat_input: LineEdit
var chat_ch: String = "club"
var search_input: LineEdit
var search_res: VBoxContainer


func _build_social() -> void:
	var c1 := _popup_root("friends", "好友", Vector2(900, 580))
	friends_info = Control.new()
	c1.add_child(friends_info)
	var c2 := _popup_root("club", "战队", Vector2(900, 580))
	club_info = Control.new()
	c2.add_child(club_info)
	var c3 := _popup_root("chat", "聊天", Vector2(900, 580))
	chat_info = Control.new()
	c3.add_child(chat_info)


func _social_name_trophy(nm: String) -> int:
	# 每个 AI 厨师的奖杯数按名字固定算出来，每次打开都一样
	return 200 + absi(hash(nm)) % 1800


func _social_clear(n: Control) -> void:
	for c in n.get_children():
		c.get_parent().remove_child(c)
		c.queue_free()


func _social_row(parent: Control, w: float, nm: String, sub: String, btns: Array) -> Panel:
	var row := Panel.new()
	var rsb: StyleBox = JellySkin.row()
	row.add_theme_stylebox_override("panel", rsb if rsb != null else _box(Color(0.14, 0.2, 0.44), 12, INK, 4, 4))
	row.custom_minimum_size = Vector2(w, 78)
	parent.add_child(row)
	row.add_child(_pic(JellySkin.avatar(nm), Vector2(10, 7), Vector2(64, 64)))
	var a := _label(nm, 24, Color(1, 1, 1), 7)
	a.position = Vector2(86, 6)
	row.add_child(a)
	var b := _label(sub, 17, Color(0.75, 0.86, 1.0), 4)
	b.position = Vector2(86, 42)
	row.add_child(b)
	var bx: float = w - 12.0
	for it in btns:
		var bt := _btn(String(it[0]), Vector2(float(it[3]), 54), it[1], 21, 0.0, 5)
		bx -= float(it[3])
		bt.position = Vector2(bx, 10)
		bt.pressed.connect(it[2])
		bt.set_meta("zl_minf", 0.45)   # 外语按钮字（如法语「奖杯不够」）较长，允许多缩一点
		row.add_child(bt)
		bx -= 10.0
	# 外语较长时，名字和小字不要盖到右边的按钮上（ZtLang 按这个宽度缩字）
	a.set_meta("zl_maxw", bx - 86.0)
	b.set_meta("zl_maxw", bx - 86.0)
	b.set_meta("zl_minf", 0.45)
	return row


func _scroll_list(parent: Control, rect: Rect2) -> VBoxContainer:
	var sc := ScrollContainer.new()
	sc.position = rect.position
	sc.size = rect.size
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(sc)
	DRAG_SCROLL.attach(sc)   # 手指按在行里的按钮上也能拖（真机上以前滑不动）
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	v.custom_minimum_size = Vector2(rect.size.x - 14.0, 0)
	sc.add_child(v)
	return v


func _friends() -> Array:
	return cfg.get_value("social", "friends", ["饺子王", "辣椒酱酱", "奶酪猎手"])


func _fill_friends(focus_search: bool = false) -> void:
	_social_clear(friends_info)
	var fl: Array = _friends()
	var t := _label("我的好友 %d" % fl.size(), 22, Color(1, 1, 1), 6)
	t.position = Vector2(30, 66)
	friends_info.add_child(t)
	var list := _scroll_list(friends_info, Rect2(26, 100, 500, 400))
	for nm in fl:
		_social_row(list, 486, String(nm), "奖杯 %d  ·  在线（AI）" % _social_name_trophy(String(nm)), [["邀请", YELLOW, _social_invite.bind(String(nm)), 92], ["私聊", Color(0.3, 0.7, 1.0), _social_dm.bind(String(nm)), 92]])
	if fl.is_empty():
		var e := _label("还没有好友，去右边搜索添加吧", 20, Color(0.8, 0.86, 1.0), 4)
		list.add_child(e)
	# 右侧：搜索玩家（荒野乱斗邀请位下面的放大镜就是这个）
	var st := _label("搜索玩家", 22, YELLOW, 6)
	st.position = Vector2(548, 66)
	friends_info.add_child(st)
	search_input = LineEdit.new()
	search_input.placeholder_text = "输入名字，比如：寿司"
	search_input.position = Vector2(548, 102)
	search_input.size = Vector2(230, 54)
	search_input.add_theme_font_override("font", font)
	search_input.add_theme_font_size_override("font_size", 20)
	_jelly_input(search_input)
	search_input.text_submitted.connect(func(_t): _social_search())
	friends_info.add_child(search_input)
	var go := _btn("", Vector2(80, 54), Color(0.3, 0.7, 1.0), 20, 0.0, 5)
	go.position = Vector2(788, 102)
	go.add_child(_pic(_icon_path("search", LC + "info.png"), Vector2(16, 6), Vector2(46, 40)))
	go.pressed.connect(_social_search)
	friends_info.add_child(go)
	search_res = _scroll_list(friends_info, Rect2(548, 168, 330, 300))
	_social_search()
	if focus_search:
		search_input.grab_focus()


func _social_search() -> void:
	if search_res == null:
		return
	_social_clear(search_res)
	var q: String = search_input.text.strip_edges() if search_input != null else ""
	var fl: Array = _friends()
	var n: int = 0
	for nm in MATCH_NAMES:
		if q != "" and not String(nm).contains(q):
			continue
		if fl.has(nm):
			continue
		var row := Panel.new()
		var rsb: StyleBox = JellySkin.row()
		row.add_theme_stylebox_override("panel", rsb if rsb != null else _box(Color(0.14, 0.2, 0.44), 10, INK, 3, 3))
		row.custom_minimum_size = Vector2(316, 62)
		search_res.add_child(row)
		row.add_child(_pic(JellySkin.avatar(String(nm)), Vector2(6, 6), Vector2(50, 50)))
		var a := _label(String(nm), 20, Color(1, 1, 1), 6)
		a.position = Vector2(64, 4)
		row.add_child(a)
		var b := _label("奖杯 %d" % _social_name_trophy(String(nm)), 15, Color(0.75, 0.86, 1.0), 4)
		b.position = Vector2(64, 34)
		row.add_child(b)
		var add := _btn("添加", Vector2(84, 46), Color(0.3, 0.8, 0.4), 19, 0.0, 4)
		add.position = Vector2(222, 8)
		add.pressed.connect(_social_add.bind(String(nm)))
		row.add_child(add)
		n += 1
	if n == 0:
		search_res.add_child(_label("没有找到「%s」" % q if q != "" else "都已经是好友了", 18, Color(0.8, 0.86, 1.0), 4))


func _social_add(nm: String) -> void:
	var fl: Array = _friends()
	if not fl.has(nm):
		fl.append(nm)
	cfg.set_value("social", "friends", fl)
	cfg.save(SAVE)
	_sfx("click")
	_say("已添加好友「%s」" % nm)
	_fill_friends()


func _social_invite(nm: String) -> void:
	var ai: int = int(cfg.get_value("team", "ai", 0))
	if ai >= 3:
		_say("队伍已满")
		return
	cfg.set_value("team", "ai", ai + 1)
	cfg.save(SAVE)
	_say("「%s」加入了队伍（AI 队友）" % nm)


func _jelly_input(e: LineEdit) -> void:
	var sb: StyleBox = JellySkin.input()
	if sb == null:
		return
	for sn in ["normal", "focus", "read_only"]:
		e.add_theme_stylebox_override(sn, sb)
	e.add_theme_color_override("font_color", Color(1, 1, 1))
	e.add_theme_color_override("font_placeholder_color", Color(0.78, 0.7, 0.86, 0.8))


func _social_dm(nm: String) -> void:
	chat_ch = "dm:" + nm
	_open("chat")


func _club() -> String:
	return String(cfg.get_value("social", "club", ""))


func _fill_club() -> void:
	_social_clear(club_info)
	var cl: String = _club()
	if cl == "":
		# 没有战队：左边创建，右边推荐（荒野乱斗的「加入战队」页也是推荐列表 + 创建）
		var t := _label("创建战队", 22, YELLOW, 6)
		t.position = Vector2(30, 66)
		club_info.add_child(t)
		club_info.add_child(_pic(_icon_path("club", LC + "row_badge.png"), Vector2(90, 110), Vector2(150, 150)))
		var inp := LineEdit.new()
		inp.placeholder_text = "战队名字"
		inp.max_length = 8
		inp.position = Vector2(30, 280)
		inp.size = Vector2(270, 56)
		inp.add_theme_font_override("font", font)
		inp.add_theme_font_size_override("font_size", 22)
		_jelly_input(inp)
		club_info.add_child(inp)
		var mk := _btn("创建", Vector2(270, 62), YELLOW, 26)
		mk.position = Vector2(30, 350)
		mk.pressed.connect(func(): _club_join(inp.text.strip_edges() if inp.text.strip_edges() != "" else "我的厨房"))
		club_info.add_child(mk)
		var r := _label("推荐战队", 22, YELLOW, 6)
		r.position = Vector2(340, 66)
		club_info.add_child(r)
		var list := _scroll_list(club_info, Rect2(336, 100, 540, 410))
		for c in SOCIAL_CLUBS:
			var ok: bool = _hero_trophies() >= int(c[2])
			_social_row(list, 526, String(c[0]), "成员 %d/30  ·  需要 奖杯 %d" % [int(c[1]), int(c[2])], [["加入" if ok else "奖杯不够", Color(0.3, 0.8, 0.4) if ok else SLATE, _club_join.bind(String(c[0])) if ok else _say.bind("还差 %d 个奖杯" % (int(c[2]) - _hero_trophies())), 120]])
	else:
		club_info.add_child(_pic(_icon_path("club", LC + "row_badge.png"), Vector2(30, 66), Vector2(110, 110)))
		var nm := _label(cl, 34, Color(1, 1, 1), 10)
		nm.position = Vector2(156, 72)
		club_info.add_child(nm)
		var mem: Array = _club_members()
		var tot: int = _hero_trophies()
		for m in mem:
			tot += _social_name_trophy(String(m))
		var info := _label("成员 %d/30  ·  战队奖杯 %d" % [mem.size() + 1, tot], 20, Color(0.8, 0.88, 1.0), 5)
		info.position = Vector2(156, 122)
		club_info.add_child(info)
		var ct := _btn("战队聊天", Vector2(190, 60), Color(0.3, 0.7, 1.0), 24)
		ct.position = Vector2(30, 200)
		ct.pressed.connect(func(): chat_ch = "club"; _open("chat"))
		club_info.add_child(ct)
		var lv := _btn("退出战队", Vector2(190, 60), CORAL, 24)
		lv.position = Vector2(30, 274)
		lv.pressed.connect(_club_leave)
		club_info.add_child(lv)
		var list := _scroll_list(club_info, Rect2(250, 190, 626, 320))
		_social_row(list, 612, "我（实习厨神）", "奖杯 %d  ·  队长" % _hero_trophies(), [])
		for m in mem:
			_social_row(list, 612, String(m), "奖杯 %d  ·  成员（AI）" % _social_name_trophy(String(m)), [["私聊", Color(0.3, 0.7, 1.0), _social_dm.bind(String(m)), 92]])


func _club_members() -> Array:
	var cl: String = _club()
	var out: Array = []
	var h: int = absi(hash(cl))
	for i in 6:
		out.append(MATCH_NAMES[(h + i * 5) % MATCH_NAMES.size()])
	var uniq: Array = []
	for n in out:
		if not uniq.has(n):
			uniq.append(n)
	return uniq


func _club_join(nm: String) -> void:
	cfg.set_value("social", "club", nm)
	cfg.save(SAVE)
	_sfx("click")
	_say("已加入战队「%s」" % nm)
	_fill_club()
	_stagger(club_info.get_children(), 0.0)


func _club_leave() -> void:
	cfg.set_value("social", "club", "")
	cfg.save(SAVE)
	_say("已退出战队")
	_fill_club()
	_stagger(club_info.get_children(), 0.0)


func _fill_chat() -> void:
	_social_clear(chat_info)
	if chat_ch == "club" and _club() == "":
		chat_ch = "dm:" + String(_friends()[0]) if not _friends().is_empty() else "club"
	# 左侧频道：战队 + 每个好友
	var chs: Array = []
	if _club() != "":
		chs.append(["club", ZtLang.t("战队") + " · " + ZtLang.t(_club())])
	for f in _friends():
		chs.append(["dm:" + String(f), String(f)])
	var left := _scroll_list(chat_info, Rect2(20, 70, 230, 440))
	for c in chs:
		var on: bool = String(c[0]) == chat_ch
		# 协调者 2026-12-12：聊天页字太小、太空；频道按钮加大并带头像
		var b := _btn(String(c[1]), Vector2(216, 68), YELLOW if on else Color(0.56, 0.36, 0.94), 21, 0.0, 4)
		b.custom_minimum_size = Vector2(216, 68)
		b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		if String(c[0]).begins_with("dm:"):
			var av := _pic(JellySkin.avatar(String(c[1])), Vector2(8, 8), Vector2(50, 50))
			b.add_child(av)
			b.text = ""
			var bl := _label(ZtLang.t(String(c[1])), 20, Color(0.08, 0.08, 0.12) if on else Color(1, 1, 1), 0 if on else 4)
			bl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			bl.position = Vector2(64, 0)
			bl.size = Vector2(144, 60)
			bl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			bl.clip_text = true
			bl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(bl)
		b.pressed.connect(func(): chat_ch = String(c[0]); _fill_chat())
		left.add_child(b)
	if chs.is_empty():
		left.add_child(_label("先加好友或战队", 22, Color(0.8, 0.86, 1.0), 4))
	# 右侧：消息列表 + 快捷短语 + 输入框
	var bg := Panel.new()
	var cbg: StyleBox = JellySkin.input()
	bg.add_theme_stylebox_override("panel", cbg if cbg != null else _box(Color(0.06, 0.1, 0.24), 12, INK, 3, 0))
	bg.position = Vector2(266, 70)
	bg.size = Vector2(614, 330)
	chat_info.add_child(bg)
	chat_scroll = ScrollContainer.new()
	chat_scroll.position = Vector2(276, 78)
	chat_scroll.size = Vector2(596, 314)
	chat_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	chat_info.add_child(chat_scroll)
	DRAG_SCROLL.attach(chat_scroll)
	chat_box = VBoxContainer.new()
	chat_box.custom_minimum_size = Vector2(580, 0)
	chat_box.add_theme_constant_override("separation", 10)
	chat_scroll.add_child(chat_box)
	var clog: Array = _chat_log()
	for m in clog:
		_chat_bubble(String(m[0]), String(m[1]))
	if clog.is_empty():
		# 没聊过：中间放对方头像 + 一句大字招呼，不留一大片空白
		var who0: String = chat_ch.substr(3) if chat_ch.begins_with("dm:") else ""
		var hi := _pic(JellySkin.avatar(who0) if who0 != "" else LC + "person.png", Vector2(266 + 307 - 60, 110), Vector2(120, 120))
		hi.name = "ChatHello"
		chat_info.add_child(hi)
		var hl := _label("打个招呼，约一局吧！", 26, CREAM, 6)
		hl.name = "ChatHelloText"
		hl.position = Vector2(266, 246)
		hl.size = Vector2(614, 40)
		hl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		chat_info.add_child(hl)
		var hl2 := _label("点下面的快捷语，一下就能发出去", 18, Color(0.82, 0.78, 1.0), 4)
		hl2.name = "ChatHelloText2"
		hl2.position = Vector2(266, 290)
		hl2.size = Vector2(614, 30)
		hl2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		chat_info.add_child(hl2)
	var qx: float = 266.0
	# 快捷语按译文长度排宽度：中文仍是 6 个 96 宽；外语按字宽分配，总宽超出就整体缩字
	var qws: Array = []
	var qsum: float = 0.0
	for q in QUICK_CHAT:
		var qw: float = 96.0
		if ZtLang.locale != "zh_CN":
			qw = maxf(96.0, font.get_string_size(ZtLang.t(String(q)), HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 20.0)
		qws.append(qw)
		qsum += qw
	var qk: float = minf(1.0, (96.0 * 6.0) / qsum)
	for qi in QUICK_CHAT.size():
		var q: String = String(QUICK_CHAT[qi])
		var qw2: float = floorf(float(qws[qi]) * qk)
		var qb := _btn(ZtLang.t(q), Vector2(qw2, 48), Color(0.56, 0.36, 0.94), maxi(11, int(17.0 * qk)), 0.0, 3)
		qb.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		qb.position = Vector2(qx, 408)
		qb.pressed.connect(_chat_send.bind(q))
		chat_info.add_child(qb)
		qx += qw2 + 7.0
	chat_input = LineEdit.new()
	chat_input.placeholder_text = "说点什么…"
	chat_input.max_length = 40
	chat_input.position = Vector2(266, 466)
	chat_input.size = Vector2(480, 56)
	chat_input.add_theme_font_override("font", font)
	chat_input.add_theme_font_size_override("font_size", 22)
	_jelly_input(chat_input)
	chat_input.text_submitted.connect(func(t): _chat_send(t))
	chat_info.add_child(chat_input)
	var send := _btn("发送", Vector2(124, 56), YELLOW, 24, 0.0, 5)
	send.position = Vector2(756, 466)
	send.pressed.connect(func(): _chat_send(chat_input.text))
	chat_info.add_child(send)
	_chat_scroll_end()


func _chat_log() -> Array:
	return cfg.get_value("social", "chat_" + chat_ch.replace(":", "_"), [])


func _chat_bubble(who: String, txt: String) -> void:
	var me: bool = who == "我"
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END if me else BoxContainer.ALIGNMENT_BEGIN
	chat_box.add_child(row)
	for nm_ in ["ChatHello", "ChatHelloText", "ChatHelloText2"]:
		if chat_info != null and chat_info.has_node(nm_):
			chat_info.get_node(nm_).queue_free()
	if not me:
		var av := _pic(JellySkin.avatar(who), Vector2.ZERO, Vector2(52, 52))
		av.custom_minimum_size = Vector2(52, 52)
		av.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(av)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	row.add_child(col)
	if not me:
		var wl := _label(ZtLang.t(who), 16, YELLOW, 4)
		wl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		col.add_child(wl)
	var l := _label(ZtLang.t(txt), 22, Color(0.08, 0.08, 0.12) if me else Color(1, 1, 1), 0)
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	# 聊天气泡换果冻长条：自己=金色，对方=蓝色
	var sb: StyleBox = JellySkin._nine("row_gold.png" if me else "row_blue.png", 22, 20, 22, 26)
	if sb == null:
		sb = _box(YELLOW if me else Color(0.2, 0.3, 0.6), 14, INK, 3, 0)
	else:
		sb = sb.duplicate()
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 8
	sb.content_margin_bottom = 12
	l.add_theme_stylebox_override("normal", sb)
	col.add_child(l)
	if me:
		var mav := _pic(LOBBY + "avatar.png", Vector2.ZERO, Vector2(52, 52))
		mav.custom_minimum_size = Vector2(52, 52)
		mav.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(mav)


func _chat_scroll_end() -> void:
	await get_tree().process_frame
	if chat_scroll != null and is_instance_valid(chat_scroll):
		chat_scroll.scroll_vertical = int(chat_scroll.get_v_scroll_bar().max_value)


func _chat_push(who: String, txt: String) -> void:
	var key: String = "chat_" + chat_ch.replace(":", "_")
	var lg: Array = cfg.get_value("social", key, [])
	lg.append([who, txt])
	while lg.size() > 40:
		lg.pop_front()
	cfg.set_value("social", key, lg)
	cfg.save(SAVE)
	if chat_box != null and is_instance_valid(chat_box):
		_chat_bubble(who, txt)
		_chat_scroll_end()


func _chat_send(t: String) -> void:
	t = t.strip_edges()
	if t == "":
		return
	if chat_input != null:
		chat_input.text = ""
	_sfx("click")
	_chat_push("我", t)
	# AI 过一会儿回一句（战队频道随机一个成员回）
	var ch: String = chat_ch
	var who: String = ch.substr(3) if ch.begins_with("dm:") else String(_club_members().pick_random()) if _club() != "" else ""
	if who == "":
		return
	await get_tree().create_timer(randf_range(0.8, 1.6)).timeout
	if chat_ch == ch:
		_chat_push(who, String(AI_REPLY.pick_random()))


static func _rel_xf(root: Node3D, n: Node3D) -> Transform3D:
	# n 相对 root 的变换（逐级乘本地变换）：模型还没进场景树时也能量，不会报 get_global_transform 的 !is_inside_tree
	var xf := Transform3D.IDENTITY
	var c: Node = n
	while c != null and c != root:
		if c is Node3D:
			xf = (c as Node3D).transform * xf
		c = c.get_parent()
	return xf
