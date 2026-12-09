extends RefCounted
# 3v3 联机：规则计算层。服务器和手机共用同一份代码，固定每秒 30 步。
# 这里只放“算”的东西（移动、碰撞、攻击、伤害），不放任何画面。手机用它预测自己的角色，服务器用它当裁判，
# 两边跑的是同一个函数、同样量化过的输入，所以预测和裁判结果一致，偏差只来自网络（由对账修正）。

const TICK_RATE: int = 30
const DT: float = 1.0 / 30.0
const CELL: float = 2.0
# 左右、上下都对称的测试地图。I=岛台 C=木箱 P=中央金锅（都挡路）。蓝队在最左列出生，红队在最右列出生
const MAP: Array = [
	".............",
	"..II.....II..",
	".....C.C.....",
	"..C.......C..",
	"......P......",
	"..C.......C..",
	".....C.C.....",
	"..II.....II..",
	"............."]
const COLS: int = 13
const ROWS: int = 9
const HALF_W: float = COLS * CELL * 0.5   # 13 米
const HALF_D: float = ROWS * CELL * 0.5   # 9 米
const RADIUS: float = 0.45
const SPEED: float = 5.2
const HP_MAX: float = 100.0
const AMMO_MAX: float = 3.0
const RELOAD: float = 1.1          # 每 1.1 秒回 1 格
const ATTACK_CD: float = 0.42
const REACH: float = 2.6
const HALF_ARC: float = 0.96       # 约 55 度
const DAMAGE: float = 30.0
const KNOCK: float = 7.0
const KNOCK_DECAY: float = 9.0
const RESPAWN: float = 3.0
const MATCH_TIME: float = 150.0
const REWIND_MAX: int = 12         # 命中判定最多倒回 12 步（0.4 秒）：延迟 250ms 以内的玩家都能“看到打中就是打中”

static var _solid: Dictionary = {}


static func team_of(slot: int) -> int:
	return 0 if slot < 3 else 1


static func spawn_pos(slot: int) -> Vector3:
	var t: int = team_of(slot)
	var k: int = slot % 3
	var col: int = 0 if t == 0 else COLS - 1
	var row: int = [2, 4, 6][k]
	return cell_center(Vector2i(col, row))


static func cell_center(c: Vector2i) -> Vector3:
	return Vector3((float(c.x) + 0.5) * CELL - HALF_W, 0.0, (float(c.y) + 0.5) * CELL - HALF_D)


static func solid_cells() -> Dictionary:
	if _solid.is_empty():
		for y in ROWS:
			var row: String = MAP[y]
			for x in COLS:
				if row[x] != ".":
					_solid[Vector2i(x, y)] = row[x]
	return _solid


static func quant_axis(v: float) -> float:
	# 摇杆量化到 1/100，手机发出去的和本机预测用的完全是同一个数
	return float(clampi(roundi(v * 100.0), -100, 100)) / 100.0


static func quant_yaw(a: float) -> float:
	return float(posmod(roundi(a / TAU * 4096.0), 4096)) / 4096.0 * TAU


static func new_player(slot: int) -> Dictionary:
	return {"slot": slot, "team": team_of(slot), "pos": spawn_pos(slot), "kv": Vector3.ZERO,
		"yaw": PI * 0.5 if team_of(slot) == 0 else -PI * 0.5, "hp": HP_MAX, "ammo": AMMO_MAX, "cd": 0.0,
		"down": 0.0, "atk_n": 0, "kos": 0, "deaths": 0, "moving": false}


static func copy_player(p: Dictionary) -> Dictionary:
	return p.duplicate()


static func _push_out(pos: Vector3) -> Vector3:
	pos.x = clampf(pos.x, -HALF_W + RADIUS, HALF_W - RADIUS)
	pos.z = clampf(pos.z, -HALF_D + RADIUS, HALF_D - RADIUS)
	var cx: int = int(floor((pos.x + HALF_W) / CELL))
	var cz: int = int(floor((pos.z + HALF_D) / CELL))
	var sol: Dictionary = solid_cells()
	for dz in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			var c := Vector2i(cx + dx, cz + dz)
			if not sol.has(c):
				continue
			var mn := Vector2(float(c.x) * CELL - HALF_W, float(c.y) * CELL - HALF_D)
			var mx := mn + Vector2(CELL, CELL)
			var q := Vector2(clampf(pos.x, mn.x, mx.x), clampf(pos.z, mn.y, mx.y))
			var d := Vector2(pos.x, pos.z) - q
			var l: float = d.length()
			if l < RADIUS:
				if l > 0.0001:
					var n: Vector2 = d / l
					pos.x = q.x + n.x * RADIUS
					pos.z = q.y + n.y * RADIUS
				else:
					pos.x = q.x
	return pos


# 推进一个角色一步。input = {"mx","mz","aim","atk"}（已量化）。返回 true 表示这一步出手了。
static func step_player(p: Dictionary, input: Dictionary) -> bool:
	var swung: bool = false
	p["cd"] = maxf(0.0, float(p["cd"]) - DT)
	if float(p["down"]) > 0.0:
		p["down"] = float(p["down"]) - DT
		p["moving"] = false
		if float(p["down"]) <= 0.0:
			p["down"] = 0.0
			p["hp"] = HP_MAX
			p["ammo"] = AMMO_MAX
			p["pos"] = spawn_pos(int(p["slot"]))
			p["kv"] = Vector3.ZERO
		return false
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
	p["pos"] = _push_out(pos)
	p["moving"] = mv.length() > 0.08
	if p["moving"]:
		p["yaw"] = atan2(mv.x, mv.z)
	if bool(input.get("atk", false)) and float(p["cd"]) <= 0.0 and float(p["ammo"]) >= 1.0:
		p["ammo"] = float(p["ammo"]) - 1.0
		p["cd"] = ATTACK_CD
		p["yaw"] = float(input.get("aim", p["yaw"]))
		p["atk_n"] = int(p["atk_n"]) + 1
		swung = true
	return swung


# 扇形命中：from 站位、yaw 朝向，target 位置是否在扇形里
static func in_arc(from: Vector3, yaw: float, target: Vector3) -> bool:
	var d: Vector3 = target - from
	d.y = 0.0
	var l: float = d.length()
	if l > REACH + RADIUS:
		return false
	if l < 0.3:
		return true
	var fwd := Vector3(sin(yaw), 0.0, cos(yaw))
	return fwd.angle_to(d / l) <= HALF_ARC
