extends RefCounted
# 3v3 联机：规则计算层。服务器和手机共用同一份代码，固定每秒 30 步。
# 这里只放“算”的东西（移动、碰撞、攻击），不放任何画面。手机用它预测自己的角色，服务器用它当裁判，
# 两边跑的是同一个函数、同样量化过的输入、同一张碰撞图，所以预测和裁判结果一致，偏差只来自网络（由对账修正）。
# 碰撞图 lay 来自 pvp_layout.gd：直接从 zt_arena 场景读出来的格子（和单机画面完全同一张图）。

const TICK_RATE: int = 30
const DT: float = 1.0 / 30.0
const RADIUS: float = 0.6         # 与单机主厨 _push_out(…, 0.6) 相同
const SPEED: float = 6.2          # 与单机主厨满速相同
const ACCEL: float = 11.0          # 起步（单机 _chef 同一公式）
const DECEL: float = 14.0          # 松手
const HP_MAX: float = 100.0
# 脱战回血（照荒野乱斗、和单机 zt_arena 一样）：3 秒不出手也不挨打，之后每秒回 13% 最大血量
const REGEN_DELAY: float = 3.0
const REGEN_TICK: float = 1.0
const REGEN_PCT: float = 0.13
const AMMO_MAX: float = 3.0
const RELOAD: float = 1.1          # 每 1.1 秒回 1 格
const ATTACK_CD: float = 0.36     # 单机主厨一次普攻 0.36 秒
const REACH: float = 3.0           # 与单机 zt_arena.REACH 相同
const HALF_ARC: float = 1.0472     # 与单机 _swing_lands 相同（前方左右各 60°）
const DAMAGE: float = 34.0         # 单机近身一锅 34（再乘局内等级倍数）
const BOLT_DAMAGE: float = 26.0    # 单机普攻同时飞出的刀光
const BOLT_RANGE: float = 9.0
const BOLT_SPEED: float = 20.0
const BOLT_HIT_R: float = 1.0
const ULT_DAMAGE: float = 90.0
const ULT_RADIUS: float = 5.6
const ULT_PER_HIT: float = 0.14    # 单机每打中一下 +14 能量，满 100 放大招
const KNOCK: float = 6.5
const ULT_KNOCK: float = 9.0
const KNOCK_DECAY: float = 9.0
const RESPAWN: float = 3.0
const REWIND_MAX: int = 12
# 局内等级（和单机 zt_arena 的 LV_NEED / LV_DMG 同一张表）：1 级伤害六成，10 级 112%
const LV_MAX: int = 10
const LV_NEED: Array = [0, 60, 90, 120, 150, 180, 210, 240, 270, 300]
const LV_DMG: Array = [0.0, 0.58, 0.64, 0.70, 0.76, 0.82, 0.88, 0.94, 1.00, 1.06, 1.12]         # 命中判定最多倒回 12 步（0.4 秒）：延迟 250ms 以内的玩家都能“看到打中就是打中”


const FAT = preload("res://scripts/pvp/zt_fat.gd")
const STEW_K = preload("res://scripts/pvp/zt_stew_k.gd")   # 把对手下锅：扛着人走得慢（预测和服务器一致）


# 越吃越胖：p["fat"] 为真（奶酪争霸）时按身上奶酪变慢、胖子挤窄门更慢。窄门表按碰撞图算一次存在 lay 里
static func fat_k(lay: Dictionary, p: Dictionary) -> float:
	if not bool(p.get("fat", false)):
		return 1.0
	if not lay.has("fat_doors"):
		lay["fat_doors"] = FAT.doors(lay["solid"], int(lay["cols"]), int(lay["rows"]))
	return FAT.move_k(int(p.get("carry", 0)), (lay["fat_doors"] as Dictionary).has(pos_cell(lay, p["pos"])))


static func quant_axis(v: float) -> float:
	# 摇杆量化到 1/100，手机发出去的和本机预测用的完全是同一个数
	return float(clampi(roundi(v * 100.0), -100, 100)) / 100.0


static func quant_yaw(a: float) -> float:
	return float(posmod(roundi(a / TAU * 4096.0), 4096)) / 4096.0 * TAU


static func new_player(slot: int, team: int, pos: Vector3) -> Dictionary:
	return {"slot": slot, "team": team, "pos": pos, "home": pos, "kv": Vector3.ZERO,
		"yaw": PI * 0.5 if team == 0 else -PI * 0.5, "hp": HP_MAX, "ammo": AMMO_MAX, "cd": 0.0,
		"down": 0.0, "atk_n": 0, "ult": 0.0, "ult_n": 0, "kos": 0, "deaths": 0, "moving": false, "carry": 0,
		"vel": Vector3.ZERO, "lv": 1, "xp": 0.0}


static func lv_k(p: Dictionary) -> float:
	return float(LV_DMG[clampi(int(p.get("lv", 1)), 1, LV_MAX)])


# 加经验，返回升了几级（服务器调用；手机只显示）
static func add_xp(p: Dictionary, amt: float) -> int:
	var up: int = 0
	var lv: int = int(p.get("lv", 1))
	var xp: float = float(p.get("xp", 0.0)) + amt
	while lv < LV_MAX and xp >= float(LV_NEED[lv]):
		xp -= float(LV_NEED[lv])
		lv += 1
		up += 1
	if lv >= LV_MAX:
		xp = 0.0
	p["lv"] = lv
	p["xp"] = xp
	return up


static func cell_pos(lay: Dictionary, c: Vector2i) -> Vector3:
	var cols: int = lay["cols"]
	var rows: int = lay["rows"]
	var cell: float = lay["cell"]
	return Vector3((float(c.x) - float(cols) * 0.5 + 0.5) * cell, 0.0, (float(c.y) - float(rows) * 0.5 + 0.5) * cell)


static func pos_cell(lay: Dictionary, p: Vector3) -> Vector2i:
	var cols: int = lay["cols"]
	var rows: int = lay["rows"]
	var cell: float = lay["cell"]
	return Vector2i(int(floor(p.x / cell + float(cols) * 0.5)), int(floor(p.z / cell + float(rows) * 0.5)))


static func half_w(lay: Dictionary) -> float:
	return float(lay["cols"]) * float(lay["cell"]) * 0.5


static func half_d(lay: Dictionary) -> float:
	return float(lay["rows"]) * float(lay["cell"]) * 0.5


# 与单机 zt_arena._push_out 同一算法：把圆形身体推出每个实心格，并留在房间里
static func push_out(lay: Dictionary, p: Vector3, radius: float) -> Vector3:
	var solid: Dictionary = lay["solid"]
	var cell: float = lay["cell"]
	var c: Vector2i = pos_cell(lay, p)
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			var n := Vector2i(c.x + dx, c.y + dz)
			if not solid.has(n):
				continue
			var mid: Vector3 = cell_pos(lay, n)
			var half: float = cell * 0.5 - 0.06
			var near := Vector3(clampf(p.x, mid.x - half, mid.x + half), 0.0, clampf(p.z, mid.z - half, mid.z + half))
			var off: Vector3 = p - near
			off.y = 0.0
			var gap_len: float = off.length()
			if gap_len < radius:
				if gap_len < 0.001:
					off = (p - mid)
					off.y = 0.0
					if off.length() < 0.001:
						off = Vector3(1, 0, 0)
					p = mid + off.normalized() * (half + radius)
				else:
					p = near + off / gap_len * radius
	p.x = clampf(p.x, -half_w(lay) + radius, half_w(lay) - radius)
	p.z = clampf(p.z, -half_d(lay) + radius, half_d(lay) - radius)
	return p


# 推进一个角色一步。input = {"mx","mz","aim","atk","ult"}（已量化）。返回 1 = 普通出手，2 = 放大招，0 = 没出手。
static func step_player(lay: Dictionary, p: Dictionary, input: Dictionary) -> int:
	p["cd"] = maxf(0.0, float(p["cd"]) - DT)
	if float(p["down"]) > 0.0:
		p["down"] = float(p["down"]) - DT
		p["moving"] = false
		if float(p["down"]) <= 0.0:
			p["down"] = 0.0
			p["hp"] = HP_MAX
			p["ammo"] = AMMO_MAX
			p["pos"] = p["home"]
			p["kv"] = Vector3.ZERO
			p["vel"] = Vector3.ZERO
		return 0
	p["ammo"] = minf(AMMO_MAX, float(p["ammo"]) + DT / RELOAD)
	var mv := Vector3(float(input.get("mx", 0.0)), 0.0, float(input.get("mz", 0.0)))
	if mv.length() > 1.0:
		mv = mv.normalized()
	# 和单机 _chef 同一个手感：速度朝目标速度指数逼近（起步 11、松手 14）
	var vel: Vector3 = p.get("vel", Vector3.ZERO)
	# 大锅换规则：bspd 走速倍数、bacc 抓地倍数（溜冰时很小），服务器和手机预测都按当前菜的效果设（pvp_brew / pvp_client）
	vel = vel.lerp(mv * SPEED * fat_k(lay, p) * (STEW_K.CARRY_SPD if bool(p.get("carrying", false)) else 1.0) * float(p.get("bspd", 1.0)), 1.0 - exp(-DT * (ACCEL if mv.length() > 0.05 else DECEL) * float(p.get("bacc", 1.0))))
	if vel.length() < 0.01:
		vel = Vector3.ZERO
	p["vel"] = vel
	var kv: Vector3 = p["kv"]
	var pos: Vector3 = p["pos"] + (vel + kv) * DT
	kv = kv * maxf(0.0, 1.0 - KNOCK_DECAY * DT)
	if kv.length() < 0.05:
		kv = Vector3.ZERO
	p["kv"] = kv
	p["pos"] = push_out(lay, pos, RADIUS)
	p["moving"] = vel.length() > 0.9
	if mv.length() > 0.1 and float(p["cd"]) <= 0.0:
		p["yaw"] = atan2(mv.x, mv.z)
	if bool(input.get("ult", false)) and float(p["ult"]) >= 1.0 and float(p["cd"]) <= 0.0:
		p["ult"] = 0.0
		p["cd"] = ATTACK_CD
		p["ult_n"] = int(p["ult_n"]) + 1
		p["yaw"] = float(input.get("aim", p["yaw"]))
		return 2
	# 足球持球人普攻 = 踢球，不耗弹药（hold 由服务器/手机端按持球人设置）
	var hold: bool = bool(p.get("hold", false))
	if bool(input.get("atk", false)) and float(p["cd"]) <= 0.0 and (hold or float(p["ammo"]) >= 1.0):
		if not hold:
			p["ammo"] = float(p["ammo"]) - 1.0
		p["cd"] = ATTACK_CD
		p["yaw"] = float(input.get("aim", p["yaw"]))
		p["atk_n"] = int(p["atk_n"]) + 1
		return 1
	return 0


# 扇形命中：from 站位、yaw 朝向，target 位置是否在扇形里
static func in_arc(from: Vector3, yaw: float, target: Vector3, extra: float = RADIUS) -> bool:
	var d: Vector3 = target - from
	d.y = 0.0
	var l: float = d.length()
	if l > REACH + extra:
		return false
	if l < 0.3:
		return true
	var fwd := Vector3(sin(yaw), 0.0, cos(yaw))
	return fwd.angle_to(d / l) <= HALF_ARC
