# 人机"演员"性格（用户 2026-12-12：早期匹配不到真人时，人机要像真人玩家，不能一眼被识破）
# 单机 zt_arena 和联机服务器 pvp_match 共用。这里只放数字和纯函数，不碰场景。
#
# 每个人机开局抽一份性格，整局不变，所以同一局里六个人机的打法不一样：
#   react    看到新目标到第一次出手的反应时间（秒），真人大约 0.2~0.45
#   aggro    0~1，越大越爱追、越晚撤退
#   flee_hp  血量低于这个比例且附近有敌人就撤退回血（照荒野乱斗玩家的习惯：躲进草或往后撤）
#   back_hp  撤退后血回到这个比例才重新上
#   aim      出手时朝向的随机偏差（弧度，每次出手重抽一次，不是每帧抖）
#   miss     近战挥空的概率（真人不会每刀都中）
#   juke     打架时左右横移的幅度（米），0 = 不横移
#   juke_t   横移换方向的间隔（秒）
#   rhythm   出手间隔的随机放大上限（真人不会掐着冷却秒按）
#   pause    每隔一段时间停顿一下（看地图、犹豫）的概率
#   hunter   追残血的倾向：选目标时残血目标看起来更近多少米
#   flair    打倒人后原地转圈/蹦一下的概率（真人常这样）
#   ult_hold 大招充满后先攒着的时间（秒），等有好时机再放
static func persona(rng: RandomNumberGenerator, skill: float = 0.5) -> Dictionary:
	# skill 0~1：越高反应越快、越准。同一 skill 下每人仍有差别
	var s: float = clampf(skill, 0.0, 1.0)
	var aggro: float = rng.randf_range(0.15, 0.95)
	return {
		"react": rng.randf_range(0.20, 0.42) * lerpf(1.25, 0.8, s),
		"aggro": aggro,
		"flee_hp": lerpf(0.42, 0.20, aggro) + rng.randf_range(-0.04, 0.04),
		"back_hp": rng.randf_range(0.70, 0.92),
		"aim": rng.randf_range(0.07, 0.16) * lerpf(1.35, 0.75, s),
		"miss": rng.randf_range(0.06, 0.16) * lerpf(1.3, 0.7, s),
		"juke": rng.randf_range(0.6, 1.9) if rng.randf() < 0.85 else 0.0,
		"juke_t": rng.randf_range(0.35, 0.9),
		"rhythm": rng.randf_range(0.15, 0.55),
		"pause": rng.randf_range(0.10, 0.35),
		"hunter": rng.randf_range(1.0, 4.0),
		"flair": rng.randf_range(0.15, 0.6),
		"ult_hold": rng.randf_range(0.6, 3.5),
	}


# 选目标的打分：越小越想打。dist 实际距离，hp_frac 目标血量比例，same 是不是正在打的那个（不随便换目标）
static func target_score(ps: Dictionary, dist: float, hp_frac: float, same: bool) -> float:
	var sc: float = dist - float(ps.get("hunter", 2.0)) * (1.0 - clampf(hp_frac, 0.0, 1.0))
	if same:
		sc -= 1.6
	return sc


# 出手间隔：冷却 × (1 ~ 1+rhythm)，偶尔走神多等一会儿
static func gap(ps: Dictionary, base: float, rng_f: float, rng_g: float) -> float:
	var k: float = 1.0 + float(ps.get("rhythm", 0.3)) * rng_f
	if rng_g < 0.08:
		k += 0.6
	return base * k


# 补位人机的名字：真人玩家里一半是默认名（default_fmt % 四位数），其余是各种语言的游戏昵称。
# 游戏主要卖欧美（用户 2026-12-12），全球服里真人名字五花八门，只用中文菜名一眼就假
const TAGS: Array = [
	"Wobbles", "jellybean_07", "xXPuddingXx", "Lukas", "mia.k", "SirSquish", "noobmaster", "Kev1n", "toffee_tom", "Mochi",
	"LeoGamer", "BigWob", "Ana_22", "Jakub", "sneaky pete", "ChefBoi", "Gummy", "Lilou", "Mateo10", "Tomasz",
	"Hugo", "emmaa", "Bruno", "Pudding", "Yuki", "Haruto", "minjun", "Sakura", "Ahmed", "Omar_7",
	"Ivan", "Sasha", "Pedro", "Lucía", "Giulia", "Finn", "Noah", "Olivia", "TTVwobble", "jelly_god",
	"Flan", "Custardo", "Kiki", "Bao", "Ming", "小汤圆", "Nils", "Elif", "Can", "Duy",
]


static func names(rng: RandomNumberGenerator, n: int, default_fmt: String) -> Array:
	var pool: Array = TAGS.duplicate()
	var out: Array = []
	for i in n:
		if rng.randf() < 0.4 or pool.is_empty():
			out.append(default_fmt % rng.randi_range(1000, 9999))
		else:
			var j: int = rng.randi() % pool.size()
			var nm: String = String(pool[j])
			pool.remove_at(j)
			# 有的真人名字后面带数字
			if rng.randf() < 0.3 and not nm.right(1).is_valid_int():
				nm += str(rng.randi_range(1, 99))
			out.append(nm)
	return out
