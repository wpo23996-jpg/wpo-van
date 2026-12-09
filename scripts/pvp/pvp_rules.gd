extends RefCounted
# 3v3 联机：规则计算层。服务器和手机共用同一份代码，固定每秒 30 步。
# 这里只放“算”的东西（移动、碰撞、攻击），不放任何画面。手机用它预测自己的角色，服务器用它当裁判，
# 两边跑的是同一个函数、同样量化过的输入、同一张碰撞图，所以预测和裁判结果一致，偏差只来自网络（由对账修正）。
# 碰撞图 lay 来自 pvp_layout.gd：直接从 zt_arena 场景读出来的格子（和单机画面完全同一张图）。

const TICK_RATE: int = 30
const DT: float = 1.0 / 30.0
const RADIUS: float = 0.55
const SPEED: float = 5.2
const HP_MAX: float = 100.0
const AMMO_MAX: float = 3.0
const RELOAD: float = 1.1          # 每 1.1 秒回 1 格
const ATTACK_CD: float = 0.42
const REACH: float = 3.0           # 与单机 zt_arena.REACH 相同
const HALF_ARC: float = 0.87       # 与单机攻击扇形相同（约 50 度）
const DAMAGE: float = 30.0
const ULT_DAMAGE: float = 60.0
const ULT_RADIUS: float = 3.6
const ULT_PER_HIT: float = 0.25    # 打中 4 下充满大招
const KNOCK: float = 7.0
const KNOCK_DECAY: float = 9.0
const RESPAWN: float = 3.0
const REWIND_MAX: int = 12         # 命中判定最多倒回 12 步（0.4 秒）：延迟 250ms 以内的玩家都能“看到打中就是打中”


static func quant_axis(v: float) -> float:
	# 摇杆量化到 1/100，手机发出去的和本机预测用的完全是同一个数
	return float(clampi(roundi(v * 100.0), -100, 100)) / 100.0


static func quant_yaw(a: float) -> float:
	return float(posmod(roundi(a / TAU * 4096.0), 4096)) / 4096.0 * TAU


static func new_player(slot: int, team: int, pos: Vector3) -> Dictionary:
	return {"slot": slot, "team": team, "pos": pos, "home": pos, "kv": Vector3.ZERO,
		"yaw": PI * 0.5 if team == 0 else -PI * 0.5, "hp": HP_MAX, "ammo": AMMO_MAX, "cd": 0.0,
		"down": 0.0, "atk_n": 0, "ult": 0.0, "ult_n": 0, "kos": 0, "deaths": 0, "moving": false, "carry": 0}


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
		return 0
	p["ammo"] = minf(AMMO_MAX, float(p["ammo"]) + DT / RELOAD)
	var mv := Vector3(float(input.get("mx", 0.0)), 0.0, float(input.get("mz", 0.0)))
	if mv.length() > 1.0:
		mv = mv.normalized()
	var kv: Vector3 = p["kv"]
	var pos: Vector3 = p["pos"] + (mv * SPEED + kv) * DT
	kv = kv * maxf(0.0, 1.0 - KNOCK_DECAY * DT)
	if kv.length() < 0.05:
		kv = Vector3.ZERO
	p["kv"] = kv
	p["pos"] = push_out(lay, pos, RADIUS)
	p["moving"] = mv.length() > 0.08
	if p["moving"]:
		p["yaw"] = atan2(mv.x, mv.z)
	if bool(input.get("ult", false)) and float(p["ult"]) >= 1.0 and float(p["cd"]) <= 0.0:
		p["ult"] = 0.0
		p["cd"] = ATTACK_CD
		p["ult_n"] = int(p["ult_n"]) + 1
		p["yaw"] = float(input.get("aim", p["yaw"]))
		return 2
	if bool(input.get("atk", false)) and float(p["cd"]) <= 0.0 and float(p["ammo"]) >= 1.0:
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
