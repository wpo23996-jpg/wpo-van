extends RefCounted
# 新玩法 ②「大锅换规则 + 全球首创」的数字和菜谱：单机 scripts/zt_brew.gd、联机服务器 scripts/pvp/pvp_brew.gd、
# 手机预测 pvp_rules.gd 共用这一份（联机服务器精简包也要下载本文件，见 tools/pvp_server/install.sh）。
# 规则以图解页 https://claude.ai/artifact/9vB1Bh3pX9RoWvfLert23U 第 ② 条为准；页面没写的数字是我定的暂定值，交付时已告诉用户。
#
# 玩法：3v3，地图中间一口大锅。场上随机刷 8 种食材，走过去自动捡（一次拿 1 个），走到锅边自动扔进锅。
#   锅里凑满 2 样就开始煮（COOK_T 秒），煮好按“最后两样”出菜：菜谱里有的菜改变全场规则 EFF_T 秒，没有的是黑暗料理（白忙一场）。
#   煮的时候谁再扔一样进去，最早那样被挤出去、重新计时，菜归最后扔的那一队 —— 对手可以冲过来扔一样把你的菜搅黄或抢走。
#   计分：击倒对手 1 分，做出一道菜 2 分（黑暗料理 0 分）。先到 WIN 分赢；时间到分高的赢，平分加时，下一个得分的队赢。
#   全球首创：联机对局里第一个做出某道菜的真人玩家，名字永久记在菜谱上（排位中心记录，全服可见）。

const WIN: int = 5
const TIME: float = 180.0
const COOK_T: float = 3.0          # 锅里凑满 2 样后煮 3 秒出菜（给对手留出冲过来搅局的时间）
const EFF_T: float = 30.0          # 一道菜改变规则 30 秒（图解页写的 30 秒）
const ITEM_MAX: int = 4            # 地上最多同时 4 个食材
const ITEM_EVERY: float = 3.5      # 每 3.5 秒补 1 个
const PICK_R: float = 1.1          # 走到 1.1 米内自动捡起
const TOSS_R: float = 2.6          # 拿着食材走到锅中心 2.6 米内自动扔进锅
const POT_CLEAR: float = 4.5       # 刷食材时离锅至少 4.5 米（别一刷出来就在锅边）
const DISH_PTS: int = 1
const KO_PTS: int = 0          # 击倒不算分（让大锅才是胜负关键）

# 食材编号从 1 开始（0 = 没有）。名字是界面文字（会翻译）
const ING: Array = ["", "chili", "ice", "honey", "cheese", "mushroom", "carrot", "lettuce", "garlic"]
const ING_NAME: Array = ["", "辣椒", "冰块", "蜂蜜", "奶酪", "蘑菇", "胡萝卜", "生菜", "大蒜"]

# 菜谱（两样不分先后）。eff = 效果编号，见下面 EFFECTS。who：all 全场、own 做菜的那队、foe 另一队
const RECIPES: Array = [
	{"id": 1, "a": 1, "b": 2, "name": "冰火溜冰场", "eff": "slide", "who": "all", "desc": "全场地板变冰，一跑就停不下来"},
	{"id": 2, "a": 4, "b": 3, "name": "拔丝奶酪", "eff": "slow", "who": "all", "desc": "全场粘地，走路变慢"},
	{"id": 3, "a": 1, "b": 1, "name": "地板着火", "eff": "fire", "who": "all", "desc": "地上随机着火，站上去掉血"},
	{"id": 4, "a": 5, "b": 5, "name": "巨人蘑菇汤", "eff": "giant", "who": "own", "desc": "做菜的一队变巨人：打人更疼、更耐打"},
	{"id": 5, "a": 5, "b": 2, "name": "缩小冰沙", "eff": "tiny", "who": "foe", "desc": "对面一队变小：打人没劲"},
	{"id": 6, "a": 6, "b": 6, "name": "兔子快跑", "eff": "fast", "who": "all", "desc": "全场跑得飞快"},
	{"id": 7, "a": 3, "b": 3, "name": "甜蜜疗愈", "eff": "regen", "who": "all", "desc": "全场一直回血"},
	{"id": 8, "a": 1, "b": 3, "name": "焦糖炙烤", "eff": "crit", "who": "own", "desc": "做菜的一队每一下都是暴击"},
	{"id": 9, "a": 7, "b": 7, "name": "清淡沙拉", "eff": "soft", "who": "all", "desc": "全场打人只有一半伤害"},
	{"id": 10, "a": 8, "b": 1, "name": "蒜香爆炒", "eff": "knock", "who": "all", "desc": "全场打中就把人炒飞"},
	{"id": 11, "a": 2, "b": 3, "name": "蜂蜜冰淇淋", "eff": "shield", "who": "own", "desc": "做菜的一队挨打减伤"},
	{"id": 12, "a": 8, "b": 8, "name": "大蒜力量", "eff": "power", "who": "all", "desc": "全场伤害变大，一碰就倒"},
	{"id": 13, "a": 2, "b": 2, "name": "冰山刨冰", "eff": "slide", "who": "all", "desc": "全场地板变冰，一跑就停不下来"},
	{"id": 14, "a": 4, "b": 4, "name": "双倍芝士", "eff": "shield", "who": "own", "desc": "做菜的一队挨打减伤"},
	{"id": 15, "a": 6, "b": 3, "name": "蜜汁胡萝卜", "eff": "fast", "who": "all", "desc": "全场跑得飞快"},
	{"id": 16, "a": 7, "b": 8, "name": "蒜蓉生菜", "eff": "regen", "who": "all", "desc": "全场一直回血"},
	{"id": 17, "a": 4, "b": 8, "name": "蒜香芝士", "eff": "crit", "who": "own", "desc": "做菜的一队每一下都是暴击"},
	{"id": 18, "a": 5, "b": 8, "name": "蒜香蘑菇", "eff": "giant", "who": "own", "desc": "做菜的一队变巨人：打人更疼、更耐打"},
	{"id": 19, "a": 6, "b": 2, "name": "冰镇胡萝卜", "eff": "tiny", "who": "foe", "desc": "对面一队变小：打人没劲"},
	{"id": 20, "a": 7, "b": 1, "name": "麻辣沙拉", "eff": "power", "who": "all", "desc": "全场伤害变大，一碰就倒"},
]
const DARK_NAME: String = "黑暗料理"

# 效果的数字
const SLIDE_SPD: float = 1.1
const SLIDE_ACC: float = 0.12      # 起步/松手的“抓地”只剩 12%：冰面上滑
const SLOW_SPD: float = 0.6
const FAST_SPD: float = 1.35
const FIRE_CELLS: int = 7          # 同时着火的格子
const FIRE_MOVE: float = 8.0       # 每 8 秒换一批着火的地方
const FIRE_DPS: float = 14.0       # 站在火上每秒掉 14 血（按 100 血算）
const REGEN_PS: float = 0.08       # 每秒回 8% 最大血
const GIANT_SIZE: float = 1.35
const GIANT_ATK: float = 1.3
const GIANT_DEF: float = 0.8
const TINY_SIZE: float = 0.7
const TINY_ATK: float = 0.75
const CRIT_ATK: float = 1.5
const SOFT_ALL: float = 0.5
const KNOCK_K: float = 2.2
const SHIELD_DEF: float = 0.6
const POWER_ALL: float = 1.6


static func recipe_for(x: int, y: int) -> Dictionary:
	for r in RECIPES:
		if (int(r["a"]) == x and int(r["b"]) == y) or (int(r["a"]) == y and int(r["b"]) == x):
			return r
	return {}


static func recipe_by_id(id: int) -> Dictionary:
	for r in RECIPES:
		if int(r["id"]) == id:
			return r
	return {}


# ---- 效果倍数（eff 当前效果编号字符串，owner 做菜那队；team 是被问的那个人的队）----

static func spd_k(eff: String, owner: int, team: int) -> float:
	match eff:
		"slide":
			return SLIDE_SPD
		"slow":
			return SLOW_SPD
		"fast":
			return FAST_SPD
	return 1.0


static func acc_k(eff: String) -> float:
	return SLIDE_ACC if eff == "slide" else 1.0


static func size_k(eff: String, owner: int, team: int) -> float:
	if eff == "giant" and team == owner:
		return GIANT_SIZE
	if eff == "tiny" and team != owner:
		return TINY_SIZE
	return 1.0


# 伤害倍数：att_team 出手的一队（-1 = 不是人打的，比如着火）、vic_team 挨打的一队
static func dmg_k(eff: String, owner: int, att_team: int, vic_team: int) -> float:
	var k: float = 1.0
	match eff:
		"giant":
			if att_team == owner:
				k *= GIANT_ATK
			if vic_team == owner:
				k *= GIANT_DEF
		"tiny":
			if att_team >= 0 and att_team != owner:
				k *= TINY_ATK
		"crit":
			if att_team == owner:
				k *= CRIT_ATK
		"soft":
			if att_team >= 0:
				k *= SOFT_ALL
		"shield":
			if vic_team == owner:
				k *= SHIELD_DEF
		"power":
			if att_team >= 0:
				k *= POWER_ALL
	return k


static func knock_k(eff: String) -> float:
	return KNOCK_K if eff == "knock" else 1.0


# ---- 联机事件 EV_BREW 的格式（服务器写、手机读，两边共用这两个函数）----
# kind 0 全量状态（有变化就发，另外每 1 秒补发一次，断线重连也对得上）：
#   效果 eff(u8 编号, 0=无)、owner(u8)、剩余秒(f)、锅里两格(u8,u8)、煮的剩余秒(f, <0=没在煮)、煮的一队(u8)、
#   每个座位手里的食材(u8 × 人数)、地上食材 n(u8) × [编号 u16, 种类 u8, pos]、着火格 n(u8) × [x u8, y u8]
# kind 1 扔进锅：座位、种类、位置
# kind 2 出菜：菜谱编号(0=黑暗料理)、做菜座位、做菜一队、位置
# kind 3 全球首创：菜谱编号、座位（排位中心确认是全世界第一个之后才发）
const EFF_IDS: Array = ["", "slide", "slow", "fire", "giant", "tiny", "fast", "regen", "crit", "soft", "knock", "shield", "power"]


static func eff_code(eff: String) -> int:
	return maxi(0, EFF_IDS.find(eff))


static func eff_name(code: int) -> String:
	return String(EFF_IDS[code]) if code >= 0 and code < EFF_IDS.size() else ""


# 手机端读 EV_BREW（服务器 pvp_brew 按同样的顺序写）
static func read_ev(b: StreamPeerBuffer) -> Dictionary:
	var W = load("res://scripts/pvp/pvp_wire.gd")
	var k: int = b.get_u8()
	var d: Dictionary = {"k": k}
	match k:
		0:
			d["eff"] = eff_name(b.get_u8())
			d["owner"] = b.get_u8()
			d["eff_left"] = b.get_float()
			d["pot"] = [b.get_u8(), b.get_u8()]
			d["cook"] = b.get_float()
			d["cook_team"] = b.get_u8()
			var hold: Array = []
			for i in b.get_u8():
				hold.append(b.get_u8())
			d["hold"] = hold
			var items: Array = []
			for i in b.get_u8():
				items.append({"id": b.get_u16(), "kind": b.get_u8(), "pos": W.get_pos(b)})
			d["items"] = items
			var fire: Array = []
			for i in b.get_u8():
				fire.append(Vector2i(b.get_u8(), b.get_u8()))
			d["fire"] = fire
		1:
			d["slot"] = b.get_u8()
			d["kind"] = b.get_u8()
			d["pos"] = W.get_pos(b)
		2:
			d["recipe"] = b.get_u8()
			d["slot"] = b.get_u8()
			d["team"] = b.get_u8()
			d["pos"] = W.get_pos(b)
		3:
			d["recipe"] = b.get_u8()
			d["slot"] = b.get_u8()
	return d
