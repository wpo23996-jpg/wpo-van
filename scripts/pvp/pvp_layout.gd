extends RefCounted
# 联机用的地图碰撞图：直接把单机战斗场景 zt_arena.tscn 实例化一帧，读出它搭好的格子、金锅、出生点、老鼠路线、炮塔位，
# 然后释放。这样服务器、手机预测和画面用的是同一张图，zt_arena 那边改了地图这里自动跟上，不用抄两份。

const R = preload("res://scripts/pvp/pvp_rules.gd")
# 3v3 和守卫战现在都是单张大地图（zt_arena big_map），关卡号只影响老鼠血量这类数值，联机统一用 1。
# 守卫战的鼠洞个数跟难度走（难度 ≥ 洞的编号才开），所以按难度 1–4 各读一张（疯狂档和大师一样 4 个洞）。
const STAGES: Dictionary = {"cheese": 1, "soccer": 1, "guard": 1, "stew": 1, "brew": 1}
# 新玩法模式 = 基础模式的地图 + 玩法规则（和 zt_menu.ARENA_BASE 一致）：stew 把对手下锅 = 奶酪争霸大地图，中间没金锅、两队各一口锅
const BASE: Dictionary = {"stew": "cheese", "brew": "cheese"}   # brew 大锅换规则 = 奶酪争霸大地图，中间金锅换成大锅
# 地图和基础模式完全一样的新玩法：不另烤，直接用基础模式那张（ratking 收买鼠王 = 奶酪争霸大地图原样，鼠王不占格）
const SAME_MAP: Dictionary = {"ratking": "cheese", "swap": "soccer"}


static func stages(mode: String) -> int:
	return int(STAGES[String(SAME_MAP.get(mode, mode))])

static var cache: Dictionary = {}
# 精简服务器包（只有 scripts/pvp，没有战斗场景和美术）用这份事先烤好的地图；完整工程里永远现读 zt_arena，不用它。
# 重新烤：godot --headless --path . res://zt_pvp.tscn -- --pvp=bake
const BAKED: String = "res://scripts/pvp/pvp_layouts.txt"


static func key(mode: String, stage: int, diff: int = 1) -> String:
	mode = String(SAME_MAP.get(mode, mode))
	return "%s:%d:%d" % [mode, stage, clampi(diff, 1, 4) if mode == "guard" else 1]


static func extract(tree: SceneTree, mode: String, stage: int, diff: int = 1) -> Dictionary:
	var k: String = key(mode, stage, diff)
	if cache.has(k):
		return cache[k]
	if not ResourceLoader.exists("res://zt_arena.tscn") and FileAccess.file_exists(BAKED):
		var all: Variant = str_to_var(FileAccess.get_file_as_string(BAKED))
		if all is Dictionary and (all as Dictionary).has(k):
			cache[k] = all[k]
			return cache[k]
	var had_net: bool = Engine.has_meta("zt_net_match")
	var net_v: Variant = Engine.get_meta("zt_net_match") if had_net else null
	if had_net:
		Engine.remove_meta("zt_net_match")
	var old_mode: Variant = Engine.get_meta("zt_arena_mode") if Engine.has_meta("zt_arena_mode") else null
	var old_stage: Variant = Engine.get_meta("zt_arena_stage") if Engine.has_meta("zt_arena_stage") else null
	var old_diff: Variant = Engine.get_meta("zt_guard_diff") if Engine.has_meta("zt_guard_diff") else null
	var old_rule: Variant = Engine.get_meta("zt_arena_rule") if Engine.has_meta("zt_arena_rule") else null
	Engine.set_meta("zt_arena_mode", String(BASE.get(mode, mode)))
	Engine.set_meta("zt_arena_rule", mode if BASE.has(mode) else "")
	Engine.set_meta("zt_arena_stage", stage)
	Engine.set_meta("zt_guard_diff", clampi(diff, 1, 4))
	var arena: Node = (load("res://zt_arena.tscn") as PackedScene).instantiate()
	arena.set_process(false)
	tree.root.add_child(arena)
	await tree.process_frame
	# 场景的 _ready 里可能还有 await（例如等全局过场层），最多再等 30 帧，直到地图格子搭好
	for i in 30:
		if not (arena.get("solid") as Dictionary).is_empty():
			break
		await tree.process_frame
	var lay: Dictionary = from_arena(arena)
	lay["stage"] = stage
	lay["mode"] = mode
	arena.queue_free()
	Engine.time_scale = 1.0
	if old_mode != null:
		Engine.set_meta("zt_arena_mode", old_mode)
	else:
		Engine.remove_meta("zt_arena_mode")
	if old_stage != null:
		Engine.set_meta("zt_arena_stage", old_stage)
	else:
		Engine.remove_meta("zt_arena_stage")
	if old_diff != null:
		Engine.set_meta("zt_guard_diff", old_diff)
	else:
		Engine.remove_meta("zt_guard_diff")
	if old_rule != null:
		Engine.set_meta("zt_arena_rule", old_rule)
	else:
		Engine.remove_meta("zt_arena_rule")
	if had_net:
		Engine.set_meta("zt_net_match", net_v)
	cache[k] = lay
	return lay


# 从一个已经搭好的 zt_arena 读出碰撞图（手机端进入对局后也用它，保证和画面一致）
static func from_arena(arena: Node) -> Dictionary:
	var solid: Dictionary = {}
	var src: Dictionary = arena.get("solid")
	for c in src:
		solid[c] = String(src[c])
	var crates: Array = []
	var ch: Dictionary = arena.get("crate_hp")
	for c in ch:
		crates.append(c)
	var pads: Array = []
	for p in arena.get("pads"):
		pads.append(p["pos"])
	var path: Array = []
	for w in arena.get("td_path"):
		path.append(w)
	# 草丛格（能走、不挡球，藏人用；58b655f）
	var grass: Array = []
	var gs: Variant = arena.get("grass")
	if gs is Dictionary:
		for c in gs:
			grass.append(c)
	return {"cols": int(arena.get("COLS")), "rows": int(arena.get("ROWS")), "cell": float(arena.get("CELL")),
		"solid": solid, "crates": crates, "pot": arena.get("pot_cell"), "start": arena.get("start_cell"),
		"spawns": (arena.get("spawns") as Array).duplicate(), "goals": (arena.get("goals") as Array).duplicate(),
		"path": path, "pads": pads, "grass": grass}


static func copy(lay: Dictionary) -> Dictionary:
	var d: Dictionary = lay.duplicate()
	d["solid"] = (lay["solid"] as Dictionary).duplicate()
	d["crates"] = (lay["crates"] as Array).duplicate()
	return d


# 出生点：3v3 蓝队在左、红队在右（各 3 个，最靠边且不被挡住的格子）；守卫战 4 人围在主角出生格旁
static func spawn_points(lay: Dictionary, mode: String) -> Array:
	var out: Array = []
	if mode == "guard":
		var s: Vector2i = lay["start"]
		for d in [Vector2i(0, 0), Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0)]:
			out.append(R.cell_pos(lay, _free_near(lay, s + d)))
		return out
	var rows: int = lay["rows"]
	var cols: int = lay["cols"]
	var mid: int = rows / 2
	for team in 2:
		var col: int = 0 if team == 0 else cols - 1
		for r in [mid, mid - 2, mid + 2]:
			out.append(R.cell_pos(lay, _free_near(lay, Vector2i(col, r))))
	return out


static func _free_near(lay: Dictionary, c: Vector2i) -> Vector2i:
	var solid: Dictionary = lay["solid"]
	for rad in 4:
		for dx in range(-rad, rad + 1):
			for dz in range(-rad, rad + 1):
				var n := Vector2i(c.x + dx, c.y + dz)
				if n.x >= 0 and n.y >= 0 and n.x < int(lay["cols"]) and n.y < int(lay["rows"]) and not solid.has(n):
					return n
	return c


static func free_cells(lay: Dictionary) -> Array:
	var out: Array = []
	var solid: Dictionary = lay["solid"]
	for y in int(lay["rows"]):
		for x in int(lay["cols"]):
			if not solid.has(Vector2i(x, y)):
				out.append(Vector2i(x, y))
	return out


# 把所有模式/难度的地图一次读出来写进 BAKED（给精简服务器包用）
static func bake(tree: SceneTree) -> int:
	await tree.process_frame   # 等主场景 _ready 跑完，否则第一张图加不进场景树
	var all: Dictionary = {}
	for m in STAGES:
		for d in ([1, 2, 3, 4] if m == "guard" else [1]):
			all[key(m, STAGES[m], d)] = await extract(tree, m, STAGES[m], d)
	var f := FileAccess.open(BAKED, FileAccess.WRITE)
	f.store_string(var_to_str(all))
	f.close()
	return all.size()
