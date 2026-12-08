extends SceneTree
# 奶酪争霸 3D 场景的玩法实测：打开 zt_arena.tscn（自动对战或主角站着不动），逐帧读场景里的真实状态，最后汇总。
#   godot --headless --path . --fixed-fps 30 --script res://tools/zt_check.gd -- --mode=cheese --stage=1 --demo --fast=4 --check-secs=120
# 检查：格子连通（每个空格都能从出生点走到）、出生点和队友出生位没被占、出生点到汤锅的步数；
#       主角第一次走到汤锅边的时间、拾取次数、被抢 / 掉落；每只老鼠从出现到贴身的时间、卡住（2 秒内几乎没动且离主角还远）、贴边卡住。
# 只读数据，不改游戏。输出以 ZTCHECK 开头，最后一行是 JSON。

var secs: float = 120.0
var n: int = 0
var sc: Node = null
var started: bool = false
var res: Dictionary = {}
var rat_info: Array = []          # [{ref, born, born_pos, contact, hist:[[t,pos]], stuck, edge}]
var chef_hist: Array = []
var last_held: int = 0
var last_carry: Dictionary = {}
var walk: bool = false            # --walk：不用自动对战 AI，由本脚本推摇杆，按蛇形顺序走遍每一个空格（贴着边界和障碍物走）
var route: Array = []
var route_i: int = 0
var seg_t: float = 0.0
var walk_log: Dictionary = {"cells_total": 0, "cells_visited": 0, "stalls": 0, "max_seg_s": 0.0}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--check-secs="):
			secs = float(a.substr(13))
		elif a == "--walk":
			walk = true
	change_scene_to_file("res://zt_arena.tscn")


func _process(_dt: float) -> bool:
	n += 1
	sc = current_scene
	if sc == null or not sc.get("chef") is Dictionary or (sc.get("chef") as Dictionary).is_empty():
		return false
	if not started:
		started = true
		_static()
		res["reach_pot_t"] = -1.0
		res["pickups"] = 0
		res["lost_to_down"] = 0
		res["rat_grabs"] = 0
		res["chef_stuck_events"] = 0
		res["rat_stuck_events"] = 0
		res["rat_edge_stuck_events"] = 0
		res["rats_seen"] = 0
		res["contact_times"] = []
		res["held_max"] = 0
	var t: float = float(sc.get("clock"))
	var chef: Dictionary = sc.get("chef")
	if walk:
		return _walk_step(t, chef)
	var cp: Vector3 = chef["pos"]
	var pot: Vector3 = sc.call("_cell_pos", sc.get("pot_cell"))
	if float(res["reach_pot_t"]) < 0.0 and Vector2(cp.x - pot.x, cp.z - pot.z).length() < 2.6:
		res["reach_pot_t"] = snappedf(t, 0.1)
	var held: int = int(sc.get("held"))
	if held > last_held:
		res["pickups"] = int(res["pickups"]) + (held - last_held)
	elif held < last_held:
		res["lost_to_down"] = int(res["lost_to_down"]) + (last_held - held)
	last_held = held
	res["held_max"] = maxi(int(res["held_max"]), held)
	# 主角卡住：摇杆一直推着却 1.5 秒走不出 0.2 米（倒地、挥锅出招、顿帧期间站住是正常的，不算）
	var joy: Vector2 = sc.get("joy")
	chef_hist.append([t, cp, joy.length() > 0.5 and float(chef["down"]) <= 0.0 and String(chef["state"]) != "attack" and float(sc.get("hitstop")) <= 0.0])
	while chef_hist.size() > 2 and float(chef_hist[0][0]) < t - 1.5:
		chef_hist.pop_front()
	if chef_hist.size() > 10 and float(chef_hist[0][0]) <= t - 1.45:
		var all_push: bool = true
		for h in chef_hist:
			all_push = all_push and bool(h[2])
		var walked: float = 0.0
		for i in range(1, chef_hist.size()):
			walked += (chef_hist[i][1] as Vector3).distance_to(chef_hist[i - 1][1])
		if all_push and (chef_hist[0][1] as Vector3).distance_to(cp) < 0.2 and walked > 0.6:
			# 走了不少路却回到原地：自动对战 AI 在两个目标之间来回犹豫，不是被障碍物或边界挡住
			res["chef_dither_events"] = int(res.get("chef_dither_events", 0)) + 1
			print("ZTCHECK chef dither t=%.1f pos=%s walked=%.2f" % [t, cp, walked])
			chef_hist.clear()
		elif all_push and (chef_hist[0][1] as Vector3).distance_to(cp) < 0.2:
			res["chef_stuck_events"] = int(res["chef_stuck_events"]) + 1
			var near_c: Array = []
			for ch in sc.get("cheeses"):
				if (ch["pos"] as Vector3).distance_to(cp) < 3.0:
					near_c.append([snappedf(ch["pos"].x, 0.1), snappedf(ch["pos"].z, 0.1), ch["fly"]])
			print("ZTCHECK chef stuck t=%.1f pos=%s cell=%s joy=%s cheeses_near=%s" % [t, cp, sc.call("_pos_cell", cp), joy, near_c])
			chef_hist.clear()
	# 老鼠
	for r in sc.get("rats"):
		var info: Dictionary = {}
		for ri in rat_info:
			if is_same(ri["ref"], r):
				info = ri
				break
		if info.is_empty():
			info = {"ref": r, "born": t, "born_pos": r["pos"], "contact": -1.0, "hist": [], "stuck_t": -99.0}
			rat_info.append(info)
			res["rats_seen"] = int(res["rats_seen"]) + 1
		if r["dead"]:
			continue
		var rp: Vector3 = r["pos"]
		var d: float = Vector2(rp.x - cp.x, rp.z - cp.z).length()
		if float(info["contact"]) < 0.0 and d < 1.9:
			info["contact"] = t
			res["contact_times"].append(snappedf(t - float(info["born"]), 0.1))
		var key: int = r.get_instance_id() if r is Object else rat_info.find(info)
		var carry: int = int(r["carry"])
		if carry > int(last_carry.get(key, 0)):
			res["rat_grabs"] = int(res["rat_grabs"]) + carry - int(last_carry.get(key, 0))
		last_carry[key] = carry
		var hist: Array = info["hist"]
		hist.append([t, rp])
		while hist.size() > 2 and float(hist[0][0]) < t - 2.0:
			hist.pop_front()
		if float(hist[0][0]) <= t - 1.95 and t - float(info["stuck_t"]) > 2.0:
			var moved: float = (hist[0][1] as Vector3).distance_to(rp)
			if moved < 0.25 and d > 2.6 and float(chef["down"]) <= 0.0:
				info["stuck_t"] = t
				var edge: bool = absf(rp.x) > 11.2 or absf(rp.z) > 6.2
				if edge:
					res["rat_edge_stuck_events"] = int(res["rat_edge_stuck_events"]) + 1
				else:
					res["rat_stuck_events"] = int(res["rat_stuck_events"]) + 1
				print("ZTCHECK rat stuck t=%.1f pos=%s cell=%s edge=%s chef_d=%.1f" % [t, rp, sc.call("_pos_cell", rp), edge, d])
	if t >= secs or bool(sc.get("over")):
		res["end_t"] = snappedf(t, 0.1)
		res["over"] = bool(sc.get("over"))
		res["won"] = bool(sc.get("won"))
		var ct: Array = res["contact_times"]
		var never: int = 0
		for ri in rat_info:
			# 活了 15 秒以上还从没贴到主角身边的老鼠
			if float(ri["contact"]) < 0.0 and t - float(ri["born"]) > 15.0 and not ri["ref"]["dead"]:
				never += 1
		res["rats_never_reached_15s"] = never
		if not ct.is_empty():
			var s: float = 0.0
			for v in ct:
				s += float(v)
			res["contact_avg_s"] = snappedf(s / float(ct.size()), 0.1)
			res["contact_max_s"] = ct.max()
		res.erase("contact_times")
		print("ZTCHECK json " + JSON.stringify(res))
		return true
	return false


func _static() -> void:
	var solid: Dictionary = sc.get("solid")
	var cols: int = 12
	var rows: int = 7
	var start: Vector2i = sc.get("start_cell")
	var pot: Vector2i = sc.get("pot_cell")
	var seen: Dictionary = {start: 0}
	var todo: Array = [start]
	var head: int = 0
	while head < todo.size():
		var c: Vector2i = todo[head]
		head += 1
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var m: Vector2i = c + d
			if m.x >= 0 and m.y >= 0 and m.x < cols and m.y < rows and not solid.has(m) and not seen.has(m):
				seen[m] = int(seen[c]) + 1
				todo.append(m)
	var open: int = 0
	var unreached: Array = []
	var dead_ends: Array = []
	for y in rows:
		for x in cols:
			var c := Vector2i(x, y)
			if solid.has(c):
				continue
			open += 1
			if not seen.has(c):
				unreached.append(c)
			var deg: int = 0
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var m: Vector2i = c + d
				if m.x >= 0 and m.y >= 0 and m.x < cols and m.y < rows and not solid.has(m):
					deg += 1
			if deg <= 1:
				dead_ends.append(c)
	var pot_steps: int = 999
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if seen.has(pot + d):
			pot_steps = mini(pot_steps, int(seen[pot + d]))
	var blocked_near: Array = []
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(-1, -1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(1, 1)]:
		if solid.has(start + d):
			blocked_near.append(start + d)
	var kinds: Dictionary = {}
	for c in solid.keys():
		kinds[solid[c]] = int(kinds.get(solid[c], 0)) + 1
	var map_rows: Array = []
	for y in rows:
		var line: String = ""
		for x in cols:
			var c := Vector2i(x, y)
			line += "H" if c == start else ("O" if c == pot else ({"island": "I", "crate": "C", "pot": "O"}.get(solid.get(c, ""), ".") if solid.has(c) else "."))
		map_rows.append(line)
	res["map"] = map_rows
	res["solid"] = kinds
	res["open_cells"] = open
	res["unreachable_cells"] = unreached.size()
	res["dead_end_cells"] = dead_ends.size()
	res["start_to_pot_steps"] = pot_steps
	res["start_neighbours_blocked"] = blocked_near.size()
	var cheese_ok: int = 0
	for dy in range(-2, 3):
		for dx in range(-3, 4):
			var c := Vector2i(pot.x + dx, pot.y + dy)
			if c != pot and c.x >= 0 and c.y >= 0 and c.x < cols and c.y < rows and not solid.has(c) and seen.has(c):
				cheese_ok += 1
	res["cheese_drop_cells_reachable"] = cheese_ok
	print("ZTCHECK static map=%s open=%d unreachable=%d dead_ends=%d start->pot=%d start_blocked8=%d" % [map_rows, open, unreached.size(), dead_ends.size(), pot_steps, blocked_near.size()])


func _walk_step(t: float, chef: Dictionary) -> bool:
	# 不让老鼠和毒雾打断这次走位测试：主角始终满血、不刷老鼠、比赛时间不走完
	chef["hp"] = 100.0
	chef["safe"] = 5.0
	sc.set("rat_t", 999.0)
	sc.set("match_t", 999.0)
	sc.set("move_id", 77)
	sc.set("held", 0)            # 走位途中捡到 10 块会提前结束比赛，这里清零让它走完全程
	var solid: Dictionary = sc.get("solid")
	if route.is_empty():
		for y in 7:
			for x in 12:
				var c := Vector2i(x if y % 2 == 0 else 11 - x, y)
				if not solid.has(c):
					route.append(c)
		walk_log["cells_total"] = route.size()
	var cp: Vector3 = chef["pos"]
	var here: Vector2i = sc.call("_pos_cell", cp)
	if route_i >= route.size() or t > secs:
		walk_log["end_t"] = snappedf(t, 0.1)
		walk_log["chef_stuck_events"] = res["chef_stuck_events"]
		print("ZTCHECK walk json " + JSON.stringify(walk_log))
		return true
	var goal: Vector2i = route[route_i]
	var gp: Vector3 = sc.call("_cell_pos", goal)
	if here == goal and Vector2(cp.x - gp.x, cp.z - gp.z).length() < 0.5:
		walk_log["cells_visited"] = int(walk_log["cells_visited"]) + 1
		walk_log["max_seg_s"] = maxf(float(walk_log["max_seg_s"]), t - seg_t)
		seg_t = t
		route_i += 1
		return false
	# 走格子：从目标格反向广搜，朝更近的相邻格中心走（和游戏里 _walk_toward 一样只走上下左右）
	var seen: Dictionary = {goal: 0}
	var todo: Array = [goal]
	var head: int = 0
	while head < todo.size() and not seen.has(here):
		var c: Vector2i = todo[head]
		head += 1
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var m: Vector2i = c + d
			if m.x >= 0 and m.y >= 0 and m.x < 12 and m.y < 7 and not seen.has(m) and (not solid.has(m) or m == here):
				seen[m] = int(seen[c]) + 1
				todo.append(m)
	var aim: Vector3 = gp
	if seen.has(here) and here != goal:
		var best: Vector2i = here
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var m: Vector2i = here + d
			if seen.has(m) and int(seen[m]) < int(seen.get(best, 999)):
				best = m
		aim = sc.call("_cell_pos", best)
	var to: Vector3 = aim - cp
	var j := Vector2(to.x, to.z)
	sc.set("joy", j.normalized() if j.length() > 0.05 else Vector2.ZERO)
	# 卡住：推着摇杆，1.5 秒内几乎没动
	chef_hist.append([t, cp, true])
	while chef_hist.size() > 2 and float(chef_hist[0][0]) < t - 1.5:
		chef_hist.pop_front()
	var walked: float = 0.0
	for i in range(1, chef_hist.size()):
		walked += (chef_hist[i][1] as Vector3).distance_to(chef_hist[i - 1][1])
	# 1.5 秒里一共走了不到 0.3 米才算卡住（走一圈回到原处不算）
	if float(chef_hist[0][0]) <= t - 1.45 and walked < 0.3:
		walk_log["stalls"] = int(walk_log["stalls"]) + 1
		print("ZTCHECK walk stall t=%.1f pos=%s cell=%s goal=%s joy=%s vel=%s state=%s down=%.1f" % [t, cp, here, goal, sc.get("joy"), chef["vel"], chef["state"], float(chef["down"])])
		chef_hist.clear()
		route_i += 1
	return false
