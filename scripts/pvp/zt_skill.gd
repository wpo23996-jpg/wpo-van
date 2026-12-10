extends RefCounted
# 玩家水平（0~1，起始 0.5），按最近的输赢自动调整，用来配人机强弱和联机按水平匹配。
# 用户 2026-12-10：连胜就配和他差不多强的对手，别让他一直碾压没体验；输很多场就配很弱的；有真人就配真人。
#   · 赢一局 +0.06，连胜从第 2 场起每场再多 +0.04（最多多 +0.12）
#   · 输一局 -0.07，连败从第 2 场起每场再多 -0.05（最多多 -0.15）
#   · 守卫战是合作打老鼠，不算进来（它有自己的难度档）
# 存在 user://zt_save.cfg 的 [skill] 段：value、streak（正数=连胜场数，负数=连败场数）、games。

const SAVE: String = "user://zt_save.cfg"


static func value() -> float:
	var cfg := ConfigFile.new()
	cfg.load(SAVE)
	return clampf(float(cfg.get_value("skill", "value", 0.5)), 0.0, 1.0)


static func record(win: bool) -> float:
	var cfg := ConfigFile.new()
	cfg.load(SAVE)
	var v: float = clampf(float(cfg.get_value("skill", "value", 0.5)), 0.0, 1.0)
	var st: int = int(cfg.get_value("skill", "streak", 0))
	if win:
		st = st + 1 if st > 0 else 1
		v += 0.06 + minf(0.12, 0.04 * float(st - 1))
	else:
		st = st - 1 if st < 0 else -1
		v -= 0.07 + minf(0.15, 0.05 * float(-st - 1))
	v = clampf(v, 0.0, 1.0)
	cfg.set_value("skill", "value", v)
	cfg.set_value("skill", "streak", st)
	cfg.set_value("skill", "games", int(cfg.get_value("skill", "games", 0)) + 1)
	cfg.save(SAVE)
	print("ZTSKILL ", "win" if win else "lose", " streak=", st, " skill=", snappedf(v, 0.01))
	return v


# 人机强度倍数：对手 = 跟着玩家水平走（弱 0.5 ~ 强 1.25）；队友反过来一点，输多了队友稍微靠谱些
static func foe_k(s: float) -> float:
	return lerpf(0.5, 1.25, clampf(s, 0.0, 1.0))


static func ally_k(s: float) -> float:
	return lerpf(1.1, 0.85, clampf(s, 0.0, 1.0))
