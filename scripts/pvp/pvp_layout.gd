extends RefCounted
# 联机用的地图碰撞图：直接把单机战斗场景 zt_arena.tscn 实例化一帧，读出它搭好的格子、金锅、出生点、老鼠路线、炮塔位，
# 然后释放。这样服务器、手机预测和画面用的是同一张图，zt_arena 那边改了地图这里自动跟上，不用抄两份。

const R = preload("res://scripts/pvp/pvp_rules.gd")
const STAGES: Dictionary = {"cheese": 3, "soccer": 2, "guard": 6}

static var cache: Dictionary = {}


static func key(mode: String, stage: int) -> String:
	return "%s:%d" % [mode, stage]


static func extract(tree: SceneTree, mode: String, stage: int) -> Dictionary:
	var k: String = key(mode, stage)
	if cache.has(k):
		return cache[k]
	var had_net: bool = Engine.has_meta("zt_net")
	var net_v: Variant = Engine.get_meta("zt_net") if had_net else null
	if had_net:
		Engine.remove_meta("zt_net")
	var old_mode: Variant = Engine.get_meta("zt_arena_mode") if Engine.has_meta("zt_arena_mode") else null
	var old_stage: Variant = Engine.get_meta("zt_arena_stage") if Engine.has_meta("zt_arena_stage") else null
	Engine.set_meta("zt_arena_mode", mode)
	Engine.set_meta("zt_arena_stage", stage)
	var arena: Node = (load("res://zt_arena.tscn") as PackedScene).instantiate()
	arena.set_process(false)
	tree.root.add_child(arena)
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
	if had_net:
		Engine.set_meta("zt_net", net_v)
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
	return {"cols": int(arena.get("COLS")), "rows": int(arena.get("ROWS")), "cell": float(arena.get("CELL")),
		"solid": solid, "crates": crates, "pot": arena.get("pot_cell"), "start": arena.get("start_cell"),
		"spawns": (arena.get("spawns") as Array).duplicate(), "goals": (arena.get("goals") as Array).duplicate(),
		"path": path, "pads": pads}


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
