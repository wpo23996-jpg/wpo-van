extends RefCounted
# 联机对局中途离开的惩罚（用户 2026-12-11：杀掉游戏再打开要自动回到对局；走了不回来要有惩罚，照荒野乱斗那种合理做法）。
# 规则（数字都在下面的常量里，用户可以改）：
#   · 对局还在进行时重新打开游戏：自动连回这一局，不罚（对局期间你的位置由人机代打）。
#   · 走了以后这局打完了才回来（或一直没回来，下次打开游戏时发现）：算逃跑——
#       按输算（奖杯 -3、玩家水平按输记），再额外扣 LEAVE_TROPHY 个奖杯；记一次逃跑。
#   · 24 小时内逃跑：第 1 次只警告；第 2 次禁止匹配 BAN_2 秒；第 3 次起每次禁止匹配 BAN_3 秒。
#   · 切后台回来时这局已经打完：只按输算，不记逃跑（人在、只是没赶上）。
#   · 排位赛的扣分由排位中心按对战服记录的“结束时仍不在”座位处理，这里不再扣奖杯，只记逃跑次数。
# 存在 user://zt_save.cfg 的 [leave] 段：times（最近逃跑的时间戳数组）、ban_until（禁止匹配到几点，unix 秒）。

const SAVE: String = "user://zt_save.cfg"
const ZT_SKILL = preload("res://scripts/pvp/zt_skill.gd")
const LEAVE_TROPHY: int = 5      # 逃跑额外扣的奖杯（在按输算的 -3 之外）
const LOSS_TROPHY: int = 3       # 按输算扣的奖杯（和 zt_arena 结算输一局一样）
const WINDOW: float = 86400.0    # 逃跑次数统计 24 小时
const BAN_2: float = 180.0       # 第 2 次：禁止匹配 3 分钟
const BAN_3: float = 600.0       # 第 3 次起：禁止匹配 10 分钟


# 按输算：奖杯和玩家水平。extra = 额外扣的奖杯。返回实际扣掉的奖杯数（正数）
static func count_loss(hero_id: String, mode: String, extra: int, ranked: bool) -> int:
	var cfg := ConfigFile.new()
	cfg.load(SAVE)
	var lost: int = 0
	if not ranked and hero_id != "":
		var t_old: int = int(cfg.get_value("trophies", hero_id, 0))
		var t_new: int = maxi(t_old - LOSS_TROPHY - extra, 0)
		lost = t_old - t_new
		cfg.set_value("trophies", hero_id, t_new)
		cfg.save(SAVE)
	if mode != "guard":
		ZT_SKILL.record(false)
	return lost


# 记一次逃跑，返回 {"n": 24 小时内第几次, "ban": 这次禁止匹配几秒}
static func record_leave() -> Dictionary:
	var cfg := ConfigFile.new()
	cfg.load(SAVE)
	var now: int = int(Time.get_unix_time_from_system())   # 存整数秒（ConfigFile 存大小数会丢精度）
	var keep: Array = []
	for t in cfg.get_value("leave", "times", []):
		if float(now - int(t)) < WINDOW:
			keep.append(int(t))
	keep.append(now)
	var n: int = keep.size()
	var ban: float = 0.0 if n <= 1 else (BAN_2 if n == 2 else BAN_3)
	cfg.set_value("leave", "times", keep)
	cfg.set_value("leave", "ban_until", now + int(ban) if ban > 0.0 else int(cfg.get_value("leave", "ban_until", 0)))
	cfg.save(SAVE)
	print("ZTLEAVE n=", n, " ban=", ban)
	return {"n": n, "ban": ban}


# 这一局（按令牌）罚过没有：没罚过就记下并返回 true；罚过返回 false。只留最近 20 个
static func mark_punished(tok: int) -> bool:
	if tok == 0:
		return false
	var cfg := ConfigFile.new()
	cfg.load(SAVE)
	var done: Array = cfg.get_value("leave", "tokens", [])
	var key: String = str(tok)   # 64 位令牌按字符串存，避免存档里的大整数走样
	if done.has(key):
		return false
	done.append(key)
	while done.size() > 20:
		done.pop_front()
	cfg.set_value("leave", "tokens", done)
	cfg.save(SAVE)
	return true


# 还要禁止匹配多少秒（0 = 没被禁）
static func ban_left() -> float:
	var cfg := ConfigFile.new()
	cfg.load(SAVE)
	return maxf(0.0, float(int(cfg.get_value("leave", "ban_until", 0))) - Time.get_unix_time_from_system())


# 给玩家看的一句话（整句模板，方便多语言按模板翻译）
static func notice(lost: int, rec: Dictionary) -> String:
	var ban_m: int = int(round(float(rec.get("ban", 0.0)) / 60.0))
	if ban_m > 0:
		if lost > 0:
			return "你上一局中途离开，按输算，奖杯 -%d；24 小时内第 %d 次，%d 分钟内不能匹配" % [lost, int(rec["n"]), ban_m]
		return "你上一局中途离开，按输算；24 小时内第 %d 次，%d 分钟内不能匹配" % [int(rec["n"]), ban_m]
	if lost > 0:
		return "你上一局中途离开，按输算，奖杯 -%d；再中途离开会暂时不能匹配" % lost
	return "你上一局中途离开，按输算；再中途离开会暂时不能匹配"
