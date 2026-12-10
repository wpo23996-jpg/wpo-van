extends RefCounted
# 排位中心（全球排行榜 + 每周段位牌）的公用规则和收发格式。服务器、对战服、手机三边都用这一个文件。
#
# 一台服务器（悉尼）跑排位中心：godot --headless --path . res://zt_pvp.tscn -- --pvp=rank [--rank-port=24690] [--rank-dir=/var/lib/ztrank]
# 手机 <-> 排位中心：ENet（UDP 24690），每个包是一段 JSON 文字（{"t": 种类, ...}）。
# 对战服 -> 排位中心：打完一局把结果报上去；排位中心只收 ALLOWED_REPORTERS 里那几台对战服的报告。
# 大锅换规则的全球首创：对战服报 {"t":"dish", rid, recipe, ticket}（做出菜的真人的入场券），排位中心记下每道菜第一个做出的人，
# 回 ack 带 first；手机发 {"t":"book"} 拿菜谱（每道菜的首创者昵称、国家、时间）。昵称用账号当前的名字（改名、举报重置都经过屏蔽词）。
#
# 段位牌 S/A/B/C/D：每周一 00:00 UTC（墨尔本 11:00）结算一次。本周打满 MIN_WEEK_GAMES 局排位（奶酪争霸/足球）的玩家
# 按排位分排名：前 5% S、接下来 15% A、30% B、30% C、最后 20% D。牌子挂到下次结算；每周的牌子都留在历史里。
# 人机：不上榜、不拿牌子。对面全是人机时加分减半（对面真人越多加得越足）；输了照扣。
# 只有排位赛（单独入口，奶酪争霸/足球）改排位分；普通匹配和守卫战只算奶酪榜。排位中途走了没回来：按输算再扣 15。
# 防刷分：只认对战服算出来的结果；入场券由排位中心签名，冒充不了别人；同一批真人对手 24 小时内第 4 次起不加分。

const PORT: int = 24690
const MIN_WEEK_GAMES: int = 10
const START_POINTS: int = 1000
const K: float = 40.0
const WEEK_ZERO: int = 345600        # 1970-01-05 00:00 UTC 是星期一
const WEEK_SEC: int = 604800
const TICKET_LIFE: int = 6 * 3600    # 入场券 6 小时内有效（手机会定时换新的）
const LEAVE_PENALTY: int = 15       # 排位赛打完时还掉线没回来：按输算再扣 15
const SAME_FOES_FREE: int = 3        # 同一批真人对手 24 小时内前 3 局正常算分
const BADGES: Array = ["", "D", "C", "B", "A", "S"]   # 编号 0 = 还没有牌子
const CUTS: Array = [[0.05, "S"], [0.20, "A"], [0.50, "B"], [0.80, "C"], [1.01, "D"]]
# 只收这些对战服的结果（和根目录 pvp_servers.json 的四台一致；本机 127.0.0.1 给测试用）
const ALLOWED_REPORTERS: Array = ["207.148.83.66", "45.77.34.211", "139.180.207.58", "66.42.65.76", "155.138.156.78", "127.0.0.1"]   # 155.138.156.78 = 多伦多（2026-12-11 加）


static func week_of(unix: int) -> int:
	return int(floor(float(unix - WEEK_ZERO) / float(WEEK_SEC)))


static func week_start(w: int) -> int:
	return WEEK_ZERO + w * WEEK_SEC


static func badge_id(letter: String) -> int:
	return maxi(0, BADGES.find(letter))


# 第 pos 名（从 0 起）/ 共 n 人 -> 牌子字母
static func badge_for(pos: int, n: int) -> String:
	var q: float = float(pos + 1) / float(maxi(n, 1))
	for c in CUTS:
		if q <= float(c[0]) + 0.000001:
			return String(c[1])
	return "D"


# 一局的排位分变化。me/foe = 双方排位分（人机按同局真人平均分算），score 1 赢 / 0.5 平 / 0 输，
# foe_humans/foe_n = 对面真人数/对面总人数
static func delta(me: float, foe: float, score: float, foe_humans: int, foe_n: int) -> int:
	var e: float = 1.0 / (1.0 + pow(10.0, (foe - me) / 400.0))
	var d: float = K * (score - e)
	if d > 0.0:
		d *= 0.5 + 0.5 * float(foe_humans) / float(maxi(foe_n, 1))
		return maxi(3, int(round(d))) if score >= 1.0 else int(round(d))
	return int(round(d))


# 一局拿到的奶酪（奶酪榜用）：赢 90 / 平 40 / 输 15，奶酪争霸里自己捡到的每块再加 5
static func cheese_of(score: float, picks: int) -> int:
	return (90 if score >= 1.0 else (40 if score > 0.0 else 15)) + 5 * maxi(0, picks)


static func pack(d: Dictionary) -> PackedByteArray:
	return JSON.stringify(d).to_utf8_buffer()


static func unpack(b: PackedByteArray) -> Dictionary:
	if b.size() > 65536:
		return {}
	var v: Variant = JSON.parse_string(b.get_string_from_utf8())
	return v if v is Dictionary else {}


# 入场券：“玩家ID|国家|牌子|排位分|到期时间|签名”。对战服只读前几段拿来显示，签名由排位中心验
static func ticket_fields(t: String) -> Dictionary:
	var p: PackedStringArray = t.split("|")
	if p.size() != 6:
		return {}
	return {"id": p[0], "cc": p[1], "badge": p[2], "pts": int(p[3]), "exp": int(p[4])}


const GHOST_CC: Array = ["US", "AU", "JP", "SG", "CN", "KR", "GB", "DE", "FR", "BR", "ID", "PH", "MY", "TH", "VN", "CA", "NZ", "TW", "HK", "MX"]


# 补位人机在 VS 上显示的牌子和分数：跟着同局真人走（取一个真人，分数上下浮动一点），不随机乱给，免得穿帮
static func ghost_rank(humans: Array, rng: RandomNumberGenerator) -> Dictionary:
	# 国家：三成多跟同局某个真人一样，其余从常见国家里挑（真人都有国旗，人机没有就穿帮了）
	var cc: String = String(GHOST_CC[rng.randi() % GHOST_CC.size()])
	if humans.is_empty():
		return {"badge": "", "pts": START_POINTS + rng.randi_range(-60, 60), "cc": cc}
	var h: Dictionary = humans[rng.randi() % humans.size()]
	if rng.randf() < 0.35 and String(h.get("cc", "")) != "":
		cc = String(h["cc"])
	# 牌子：六成和这个真人一样，其余上下差一档（全场清一色同一个牌子也会显得假）
	var bid: int = badge_id(String(h.get("badge", "")))
	if bid > 0 and rng.randf() >= 0.6:
		bid = clampi(bid + (1 if rng.randf() < 0.5 else -1), 1, 5)
	return {"badge": String(BADGES[bid]), "pts": maxi(0, int(h.get("pts", START_POINTS)) + rng.randi_range(-45, 45)), "cc": cc}
