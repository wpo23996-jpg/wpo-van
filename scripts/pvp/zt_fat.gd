extends RefCounted
# 新玩法 ③「越吃越胖」（2026-12-11 用户选定，规则以图解页 https://claude.ai/artifact/9vB1Bh3pX9RoWvfLert23U 为准）：
#   奶酪争霸 3v3 里每带 1 块奶酪人就胖一圈；胖了血厚（沿用 03c714b 的 +6%/块攻击血量加成，不另加）、能用肚子撞飞人，
#   但走得慢、目标大；地图上的窄门（两块岛台/花坛之间只空一格的通道）胖子挤不过去，要卡两秒左右；被打中会吐出奶酪，对面能捡走。
# 单机 zt_arena、服务器 pvp_match、手机端预测 pvp_rules.step_player 共用这一份数字，三处才不会对不上。
# 这里的具体数字是我定的（图解页没写数字），已在交付时告诉用户。

const MAX_N: int = 10            # 超过 10 块不再变胖、不再变慢（和攻击血量加成同一个上限）
const WIDE_PER: float = 0.09     # 每块奶酪横向（肚子）变宽 9%：10 块时宽 1.9 倍（7% 时实机画面上看不太出胖）
const TALL_PER: float = 0.03     # 每块奶酪变高 3%：10 块时高 1.3 倍（起始大小不变）
const SLOW_PER: float = 0.035    # 每块奶酪慢 3.5%：10 块时只剩 65% 速度
const DOOR_N: int = 6            # 身上 ≥6 块奶酪算“胖子”，进窄门会卡住
const DOOR_K: float = 0.2        # 胖子在窄门格里只有平时 20% 的速度：一格 2 米要挤 2～2.5 秒
const BUMP_N: int = 5            # 身上 ≥5 块奶酪能用肚子撞人
const BUMP_MIN_V: float = 1.5    # 自己在走（速度 > 1.5 米/秒）才撞得出去
const BUMP_KNOCK: float = 9.0    # 撞飞的初速度（普攻击退 6.5、大招 9）
const BUMP_DMG: float = 8.0      # 撞一下的伤害（再乘撞人者的奶酪倍数）
const BUMP_CD: float = 1.0       # 同一个人两次撞人至少隔 1 秒
const SPIT_CD: float = 1.2       # 被打中吐奶酪：同一个人每 1.2 秒最多吐 1 块（被放倒仍是全部掉光）
const SPIT_DIST: float = 2.4     # 吐出的奶酪落在被打的方向后面 2.4 米左右


static func n(carry: int) -> int:
	return clampi(carry, 0, MAX_N)


# 模型缩放（x、z 是肚子宽度，y 是身高）
static func size(carry: int) -> Vector3:
	var k: int = n(carry)
	return Vector3(1.0 + WIDE_PER * k, 1.0 + TALL_PER * k, 1.0 + WIDE_PER * k)


static func speed_k(carry: int) -> float:
	return 1.0 - SLOW_PER * float(n(carry))


# 身体半径倍数：角色之间的最小间距按它放大（胖子占地方，别人挤不进去）
static func body_k(carry: int) -> float:
	return 1.0 + WIDE_PER * float(n(carry))


# 窄门：空格子，左右都是岛台/花坛（或上下都是），而且不是地图最外圈。木箱能打碎，不算门框。
static func doors(solid: Dictionary, cols: int, rows: int) -> Dictionary:
	var out: Dictionary = {}
	for y in range(1, rows - 1):
		for x in range(1, cols - 1):
			var c := Vector2i(x, y)
			if solid.has(c):
				continue
			var lr: bool = _wall(solid, Vector2i(x - 1, y)) and _wall(solid, Vector2i(x + 1, y))
			var ud: bool = _wall(solid, Vector2i(x, y - 1)) and _wall(solid, Vector2i(x, y + 1))
			if lr != ud:
				out[c] = "lr" if lr else "ud"
	return out


static func _wall(solid: Dictionary, c: Vector2i) -> bool:
	return String(solid.get(c, "")) == "island"


# 移动速度倍数：变胖变慢，胖子在窄门格里再乘 DOOR_K
static func move_k(carry: int, in_door: bool) -> float:
	var k: float = speed_k(carry)
	if in_door and carry >= DOOR_N:
		k *= DOOR_K
	return k
