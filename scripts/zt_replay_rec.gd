extends Node
# 对局录像器：挂在战斗场景 zt_arena 下面（_ready 末尾挂上），每秒 15 次记下场上状态，打完（_finish）存进战绩和回放。
# 格式说明见 scripts/zt_replay.gd。回放用的是联机画面层 pvp_arena_link.gd 那一套“按状态摆画面”的代码，
# 所以两种对局都录成联机快照的样子：
#   · 联机局：直接记 /root/ZtNet 正在显示的状态（别人是插值后的位置、自己是本机预测的位置）和服务器发来的事件，和当时屏幕上一致；
#   · 人机局：单机自己算规则，这里每帧比较前后状态，推出同样的事件（掉血=命中、倒地=击倒、老鼠没了=打死/跑掉、
#     奶酪没了=被捡、木箱没了=打碎、比分变了=进球、新刀光/新抛射物=出手……），座位号按联机的排法：0 是自己，1–2 队友，3–5 对手。
# 只在真正打完一局时才存（中途被杀进程、退回大厅的不存）。

const RP = preload("res://scripts/zt_replay.gd")
const W = preload("res://scripts/pvp/pvp_wire.gd")
const R = preload("res://scripts/pvp/pvp_rules.gd")
const EV_HERO_LOB: int = 101    # 自定义事件：英雄的抛射物（联机没有，回放时照画）

var a: Node = null
var online: bool = false
var client: Node = null
var t: float = 0.0
var acc: float = 0.0
var frames: Array = []
var events: Array = []
var meta: Dictionary = {}
var done: bool = false
var my_slot: int = 0
var n_slots: int = 6
# 人机局：上一帧的状态（用来推事件）
var slots: Array = []           # 座位 -> 场上那个人的字典（0 = arena.chef）
var hp0: Dictionary = {}
var down0: Dictionary = {}
var carry0: Dictionary = {}
var atk_n: Dictionary = {}
var ult_n: Dictionary = {}
var rat0: Dictionary = {}       # 编号 -> 字典
var ch0: Dictionary = {}
var bolt0: Dictionary = {}
var shot0: Array = []
var crate0: Dictionary = {}
var tcd0: Dictionary = {}
var next_id: int = 1
var sc0: Array = [0, 0]
var wave0: int = 0
var lv0: int = 1
var lives0: int = 0
var me_k0: int = 0
var me_dmg0: float = 0.0
var evo_names: Array = []
var t0_ms: int = -1
var rule: String = ""           # 新玩法规则（zt_arena.rule，比如 stew 把对手下锅）；战绩里显示的模式 = 规则名
var fl_keys: Array = []         # 人物状态位的名字（第几位是什么），见 _flags_online / _flags_local
var stew0: Dictionary = {}      # 人机局下锅模式：上一帧每个座位的 [汤圆, 被谁扛(-1), 扛着谁(-1)]
# 联机快照里这些开关是老玩法本来就有的（单独记了），其他 true/false 的都当新玩法状态位记下
const BASE_BOOLS: Array = ["down", "moving", "ai", "hid"]


func start(arena: Node) -> void:
	a = arena
	online = arena.get("net") != null and get_node_or_null("/root/ZtNet") != null
	var mode: String = String(a.get("mode"))
	rule = String(a.get("rule")) if a.get("rule") != null else ""
	var names: Array = []
	if online:
		client = get_node("/root/ZtNet")
		my_slot = int(client.info.get("slot", 0))
		names = (client.info.get("names", []) as Array).duplicate()
		n_slots = names.size()
		client.net_event.connect(_on_net_event)
	else:
		my_slot = 0
		var chef: Dictionary = a.get("chef")
		slots = [chef]
		names = [_my_name()]
		var allies: Array = []
		var foes: Array = []
		for b in a.get("bots"):
			if int(b["team"]) == 0:
				allies.append(b)
			else:
				foes.append(b)
		for b in allies:
			slots.append(b)
			names.append(String(b["name"]))
		if mode != "guard":
			while slots.size() < 3:
				slots.append({})
				names.append("")
		for b in foes:
			slots.append(b)
			names.append(String(b["name"]))
		n_slots = slots.size()
		for c in a.get("crate_hp"):
			crate0[c] = true
		if a.get("evo") != null:
			var kd: Variant = (a.get("evo").get_script() as Script).get_script_constant_map().get("KINDS")
			evo_names = (kd as Dictionary).keys() if kd is Dictionary else []
	# 回放时重建同一个场景要用的设置：模式、地图、难度、名单、每个位置的模型、自己用的英雄
	var em: Dictionary = {}
	em["zt_arena_mode"] = mode
	for k in Engine.get_meta_list():   # 玩法规则（zt_arena_rule）和以后新模式加的 zt_arena_ 设置一起存
		if String(k).begins_with("zt_arena_") and not em.has(String(k)):
			em[String(k)] = Engine.get_meta(k)
	em["zt_arena_rule"] = rule
	em["zt_arena_stage"] = int(a.get("stage"))
	em["zt_guard_diff"] = int(a.get("diff"))
	if Engine.has_meta("zt_hero_json"):
		em["zt_hero_json"] = Engine.get_meta("zt_hero_json")
	var roster: Array = [{"name": names[my_slot] if my_slot < names.size() else "", "model": _model_of(a.get("chef"))}]
	var mn: Array = [roster[0]["name"]]
	var al: Array = []
	var fo: Array = []
	for b in a.get("bots"):
		(al if int(b["team"]) == 0 else fo).append(b)
	for i in 3:
		var b2: Dictionary = al[i] if i < al.size() else {}
		roster.append({"name": String(b2.get("name", "")), "model": _model_of(b2)})
		mn.append(String(b2.get("name", "")))
	if mode != "guard":
		roster.pop_back()   # 3v3：位置 1–2 是队友，3–5 是对手（同 zt_arena._make_bot 的编号）
	for i in 3:
		var b3: Dictionary = fo[i] if i < fo.size() else {}
		roster.append({"name": String(b3.get("name", "")), "model": _model_of(b3)})
		mn.append(String(b3.get("name", "")))
	em["zt_match_roster"] = roster
	em["zt_match_names"] = mn
	# 新玩法（rule）：画面层按联机那套认模式名（info.mode = "stew"），和联机局一样
	var info: Dictionary = {"mode": rule if rule != "" else mode, "slot": my_slot, "names": names, "ranked": false}
	var lay: Dictionary = {"cols": int(a.get("COLS")), "rows": int(a.get("ROWS")), "cell": float(a.get("CELL"))}
	if online:
		info = (client.info as Dictionary).duplicate(true)
		if not (client.lay as Dictionary).is_empty():
			lay = (client.lay as Dictionary).duplicate(true)
	meta = {"engine": em, "info": info, "lay": lay, "online": online, "evo": evo_names, "when": int(Time.get_unix_time_from_system())}
	set_process(true)


func _model_of(d: Variant) -> String:
	if d is Dictionary and (d as Dictionary).has("inst") and is_instance_valid((d as Dictionary)["inst"]):
		return String(((d as Dictionary)["inst"] as Node).scene_file_path)
	return ""


func _my_name() -> String:
	var c := ConfigFile.new()
	if c.load("user://zt_net.cfg") == OK:
		var n: String = String(c.get_value("net", "name", ""))
		if n != "" and n != "玩家":
			return n
	return "我"


func _process(dt: float) -> void:
	if done or a == null or not is_instance_valid(a):
		return
	if bool(a.get("over")):
		return
	if online:
		# 联机局按真实时间记（服务器是按真实时间跑的；手机卡顿时 dt 会被引擎截短，按 dt 累加会比实际慢）
		if t0_ms < 0:
			t0_ms = Time.get_ticks_msec()
		t = float(Time.get_ticks_msec() - t0_ms) / 1000.0
	else:
		t += dt
	if not online:
		_detect()
	acc += dt
	if acc >= 1.0 / RP.HZ or frames.is_empty():
		acc = 0.0
		frames.append(_frame_online() if online else _frame_local())
		# 回放文件不要无限长：一局最多 12 分钟
		if frames.size() > int(RP.HZ * 720.0):
			done = true


func _ev(kind: int, d: Dictionary) -> void:
	events.append([snappedf(t, 0.001), kind, d])


func _on_net_event(kind: int, d: Dictionary) -> void:
	if done:
		return
	if kind == W.EV_END:
		return   # 结束事件在 finish() 里统一补（客户端先处理它、先调 _finish）
	_ev(kind, d.duplicate(true))


# ---------------- 一帧 ----------------

func _frame_online() -> Array:
	var w: Dictionary = client.world
	var wd: Dictionary = {}
	var sc: Array = w.get("score", [0, 0])
	wd["score0"] = sc[0]
	wd["score1"] = sc[1]
	for k in ["hold_team", "hold_left", "time", "safe_r", "wave", "waves_n", "lives", "lives_max", "gold", "phase", "ball_holder"]:
		wd[k] = float(w.get(k, -1 if k == "ball_holder" or k == "hold_team" else 0))
	var sv: Array = []
	for s in n_slots:
		var rs: Dictionary = client.render.get(s, {})
		if rs.is_empty():
			sv.append_array([0, 0, 0, 0, -1, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0])
			continue
		var p: Vector3 = rs["pos"]
		sv.append_array([p.x, p.z, wrapf(float(rs.get("yaw", 0.0)), -PI, PI), float(rs.get("hp", 0.0)), 1 if bool(rs.get("down", false)) else 0,
			int(rs.get("atk_n", 0)) % 30000, int(rs.get("ult_n", 0)) % 30000, int(rs.get("lv", 1)), int(rs.get("carry", 0)),
			int(rs.get("kos", 0)), int(rs.get("deaths", 0)), float(rs.get("ammo", 0.0)), float(rs.get("ult", 0.0)), float(rs.get("xp", 0.0)), 1 if bool(rs.get("hid", false)) else 0, _flags_online(rs), int(rs.get("team", 0 if s < 3 else 1))])
	var rv: Array = []
	for id in client.rats_r:
		var r: Dictionary = client.rats_r[id]
		rv.append_array([int(id), (r["pos"] as Vector3).x, (r["pos"] as Vector3).z, wrapf(float(r["yaw"]), -PI, PI), float(r["hp"]), int(r.get("carry", 0)), -1, 1])
	var cv: Array = []
	for ch in client.cheeses_r:
		cv.append_array([int(ch["id"]), (ch["pos"] as Vector3).x, (ch["pos"] as Vector3).z, (ch["from"] as Vector3).x, (ch["from"] as Vector3).z, float(ch["fly"])])
	var tv: PackedByteArray = PackedByteArray()
	for tu in client.turrets_r:
		tv.append_array([int(tu["pad"]), int(tu["kind"]), int(tu["lv"])])
	var bp: Vector3 = client.ball_r
	return [snappedf(t, 0.001), RP.pack_world(wd), RP.pack16(sv, RP.SLOT_K), RP.pack16(rv, RP.RAT_K), RP.pack16(cv, RP.CH_K), Vector2(bp.x, bp.z), tv, _extras_online(w)]


func _slot_of(d: Variant) -> int:
	if not (d is Dictionary) or (d as Dictionary).is_empty():
		return -1
	for i in slots.size():
		if is_same(slots[i], d):
			return i
	return -1


func _bot_hp_k() -> float:
	return R.HP_MAX / float(a.get("BOT_HP"))


func _frame_local() -> Array:
	var mode: String = String(a.get("mode"))
	var wd: Dictionary = {"phase": 2, "ball_holder": _slot_of(a.get("ball_holder")), "hold_team": -1, "hold_left": 0}
	match mode:
		"cheese":
			wd["score0"] = int(a.get("held"))
			wd["score1"] = int(a.get("held_e"))
			var ct: float = float(a.get("count_t"))
			var ce: float = float(a.get("count_e"))
			if ct >= 0.0:
				wd["hold_team"] = 0
				wd["hold_left"] = ct
			elif ce >= 0.0:
				wd["hold_team"] = 1
				wd["hold_left"] = ce
			wd["time"] = float(a.get("match_t"))
			wd["safe_r"] = float(a.get("safe_r"))
		"soccer":
			wd["score0"] = int(a.get("score_p"))
			wd["score1"] = int(a.get("score_e"))
			wd["time"] = float(a.get("soccer_t"))
		"guard":
			wd["wave"] = int(a.get("wave"))
			wd["waves_n"] = int(a.get("waves_n"))
			wd["lives"] = int(a.get("lives"))
			wd["lives_max"] = int(a.get("lives_max"))
			wd["gold"] = int(a.get("gold"))
	var sv: Array = []
	for s in slots.size():
		var d: Dictionary = slots[s]
		if d.is_empty():
			sv.append_array([0, 0, 0, 0, -1, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0])
			continue
		var p: Vector3 = d["pos"]
		if s == 0:
			sv.append_array([p.x, p.z, wrapf(float(d.get("yaw", 0.0)), -PI, PI), float(d["hp"]), 1 if float(d["down"]) > 0.0 else 0,
				int(atk_n.get(0, 0)), int(ult_n.get(0, 0)), int(a.get("lv")), int(d.get("carry", 0)), int(a.get("me_k")), int(a.get("me_d")),
				float(d.get("ammo", 3.0)), clampf(float(d.get("energy", 0.0)) / 100.0, 0.0, 1.0), float(a.get("xp")), 1 if bool(d.get("hid", false)) else 0, _flags_local(d), _team_local(s, d)])
		else:
			sv.append_array([p.x, p.z, wrapf(float(d.get("yaw", 0.0)), -PI, PI), float(d["hp"]) * _bot_hp_k(), 1 if float(d["down"]) > 0.0 else 0,
				int(atk_n.get(s, 0)), 0, int(d.get("lv", 1)), int(d.get("carry", 0)), int(d.get("k", 0)), int(d.get("d", 0)), 3.0, 0.0, 0.0, 1 if bool(d.get("hid", false)) else 0, _flags_local(d), _team_local(s, d)])
	var rv: Array = []
	for r in a.get("rats"):
		if bool(r["dead"]):
			continue
		var ek: int = evo_names.find(String(r.get("evo", ""))) if r.has("evo") else -1
		var vis: int = 0 if bool(r.get("under", false)) or not (r["node"] as Node3D).visible else 1
		rv.append_array([_id(r, "rp_id"), (r["pos"] as Vector3).x, (r["pos"] as Vector3).z, wrapf(float(r.get("yaw", 0.0)), -PI, PI),
			clampf(float(r["hp"]) / maxf(1.0, float(r["max"])), 0.0, 1.0), int(r.get("carry", 0)), ek, vis])
	var cv: Array = []
	for c in a.get("cheeses"):
		var cp: Vector3 = c["pos"]
		cv.append_array([_id(c, "rp_id"), cp.x, cp.z, cp.x, cp.z, 1 if bool(c.get("fly", false)) else 0])
	var tv := PackedByteArray()
	var pads: Array = a.get("pads")
	for i in pads.size():
		var tw: Variant = pads[i].get("tower")
		if tw is Dictionary:
			tv.append_array([i, ["chili", "honey", "meat"].find(String(tw["kind"])), int(tw.get("lv", 1))])
	var bp: Vector3 = a.get("ball_pos")
	return [snappedf(t, 0.001), RP.pack_world(wd), RP.pack16(sv, RP.SLOT_K), RP.pack16(rv, RP.RAT_K), RP.pack16(cv, RP.CH_K), Vector2(bp.x, bp.z), tv, _extras_local()]


func _id(d: Dictionary, key: String) -> int:
	if not d.has(key):
		d[key] = next_id
		next_id += 1
	return int(d[key])


# ---------------- 人机局：前后两帧比较，推出事件 ----------------

func _detect() -> void:
	var me_k: int = int(a.get("me_k"))
	var me_dmg: float = float(a.get("me_dmg"))
	var mine: bool = me_dmg > me_dmg0 + 0.001
	var mode: String = String(a.get("mode"))
	var at_time: float = float(a.get("ATTACK_TIME"))
	if rule == "stew":
		_stew_detect()
	for s in slots.size():
		var d: Dictionary = slots[s]
		if d.is_empty():
			continue
		var hp: float = float(d["hp"]) * (1.0 if s == 0 else _bot_hp_k())
		var dn: bool = float(d["down"]) > 0.0
		var p: Vector3 = d["pos"]
		if hp0.has(s) and hp < float(hp0[s]) - 0.01 and not bool(down0.get(s, false)):
			_ev(W.EV_HIT, {"by": 0 if (mine and s != 0) else -1, "pos": p, "dmg": float(hp0[s]) - hp, "rat": false, "id": s})
		if dn and not bool(down0.get(s, false)):
			_ev(W.EV_KO, {"slot": s, "by": 0 if (me_k > me_k0 and s != 0) else -1})
		hp0[s] = hp
		down0[s] = dn
		# 出手：主厨这一帧刚进入攻击（t 归零），人机这一帧 atk_t 刚设成满值
		if s == 0:
			if String(d.get("state", "")) == "attack" and float(d.get("t", 1.0)) == 0.0:
				if bool(d.get("ult", false)):
					ult_n[0] = int(ult_n.get(0, 0)) + 1
				else:
					atk_n[0] = int(atk_n.get(0, 0)) + 1
		elif is_equal_approx(float(d.get("atk_t", 0.0)), at_time):
			atk_n[s] = int(atk_n.get(s, 0)) + 1
		var cy: int = int(d.get("carry", 0))
		carry0[s] = cy
	# 老鼠
	var now: Dictionary = {}
	var died: Dictionary = {}
	for r in a.get("rats"):
		var id: int = _id(r, "rp_id")
		var dead: bool = bool(r["dead"])
		if not dead:
			now[id] = r
		var hpf: float = float(r["hp"])
		if rat0.has(id):
			var old: Dictionary = rat0[id]
			if hpf < float(old["hp"]) - 0.01:
				_ev(W.EV_HIT, {"by": 0 if mine else -1, "pos": r["pos"], "dmg": float(old["hp"]) - maxf(hpf, 0.0), "rat": true, "id": id})
		if dead and rat0.has(id):
			_ev(W.EV_RATDIE, {"id": id, "pos": r["pos"]})
			died[id] = true
	for id in rat0:
		if now.has(id) or died.has(id):
			continue
		# 不在场上了：被打死的（死掉当帧就从列表里拿走的也算）放死亡特效，没死的是跑掉/被收走
		var ref: Dictionary = rat0[id]["ref"]
		if bool(ref["dead"]):
			_ev(W.EV_RATDIE, {"id": id, "pos": ref["pos"]})
		else:
			_ev(W.EV_RATGONE, {"id": id})
	var nr: Dictionary = {}
	for id in now:
		nr[id] = {"ref": now[id], "hp": float(now[id]["hp"])}
	rat0 = nr
	# 奶酪被捡：看谁身上的奶酪多了
	var cn: Dictionary = {}
	for c in a.get("cheeses"):
		cn[_id(c, "rp_id")] = c
	var held_now: int = int(a.get("held")) if mode == "cheese" else 0
	for id in ch0:
		if not cn.has(id):
			var who: int = -1
			if int(slots[0].get("carry", 0)) > int(ch0[id]["c0"]) or held_now > int(ch0[id]["h0"]):
				who = 0
			_ev(W.EV_PICK, {"id": id, "slot": who})
	ch0 = {}
	for id in cn:
		ch0[id] = {"c0": int(slots[0].get("carry", 0)), "h0": held_now}
	# 木箱
	var crates: Dictionary = a.get("crate_hp")
	for c in crate0.keys():
		if not crates.has(c) or int(crates[c]) <= 0:
			_ev(W.EV_CRATE, {"cell": c})
			crate0.erase(c)
	# 比分、波次、等级、奶酪台血
	if mode == "soccer":
		var sp: int = int(a.get("score_p"))
		var se: int = int(a.get("score_e"))
		if sp > int(sc0[0]) or se > int(sc0[1]):
			_ev(W.EV_GOAL, {"team": 0 if sp > int(sc0[0]) else 1, "a": sp, "b": se})
		sc0 = [sp, se]
	if mode == "guard":
		var wv: int = int(a.get("wave"))
		if wv > wave0:
			_ev(W.EV_WAVE, {"wave": wv})
		wave0 = wv
		var lv_c: int = int(a.get("lives"))
		if lv_c < lives0:
			var cc: Vector3 = a.call("_cheese_center")
			var best: int = -1
			var bd: float = 999.0
			for id in now:
				var dd: float = (now[id]["pos"] as Vector3).distance_to(cc)
				if dd < bd:
					bd = dd
					best = id
			_ev(W.EV_RATBITE, {"id": best, "chew": true, "lives": lv_c})
		lives0 = lv_c
		# 炮塔出手：辣椒塔看冷却刚被重置，蜂蜜/肉丸看新的抛射物
		var pads: Array = a.get("pads")
		for i in pads.size():
			var tw: Variant = pads[i].get("tower")
			if not (tw is Dictionary):
				continue
			var cd: float = float(tw.get("cd", 0.0))
			if String(tw["kind"]) == "chili" and cd > float(tcd0.get(i, 0.0)) + 0.05:
				var tgt: int = -1
				var bd2: float = 999.0
				for id in now:
					var d2: float = (now[id]["pos"] as Vector3).distance_to(pads[i]["pos"])
					if d2 < bd2:
						bd2 = d2
						tgt = id
				if tgt >= 0:
					_ev(W.EV_SHOT, {"pad": i, "id": tgt})
			tcd0[i] = cd
	var lvn: int = int(a.get("lv"))
	if lvn > lv0:
		_ev(W.EV_LEVEL, {"slot": 0})
	lv0 = lvn
	# 抛射物（炮塔的蜂蜜团/肉丸、英雄的投掷）
	var shots: Array = a.get("shots")
	var seen: Array = []
	for s2 in shots:
		if not bool(s2.get("lob", false)):
			continue
		seen.append(s2)
		var known: bool = false
		for o in shot0:
			if is_same(o, s2):
				known = true
				break
		if known:
			continue
		var kind: String = String(s2.get("kind", ""))
		if kind == "honey" or kind == "meat":
			var pads2: Array = a.get("pads")
			var pi: int = 0
			var pd: float = 999.0
			for i in pads2.size():
				var d3: float = (pads2[i]["pos"] as Vector3).distance_to((s2["from"] as Vector3) - Vector3(0, 1.6, 0))
				if d3 < pd:
					pd = d3
					pi = i
			_ev(W.EV_LOB, {"pad": pi, "kind": 2 if kind == "meat" else 1, "to": s2["to"], "dur": float(s2["dur"])})
		else:
			var mdl: String = ""
			var msc: float = 1.0
			var sn: Node3D = s2["node"]
			if is_instance_valid(sn) and sn.get_child_count() > 0:
				mdl = String(sn.get_child(0).scene_file_path)
				msc = (sn.get_child(0) as Node3D).scale.x
			_ev(EV_HERO_LOB, {"from": s2["from"], "to": s2["to"], "dur": float(s2["dur"]), "apex": float(s2.get("apex", 3.6)), "model": mdl, "scale": msc, "blast": float(s2.get("blast", 1.8))})
	shot0 = seen
	# 刀光（近战挥锅同时飞出的、远程英雄的弹道）
	var bn: Dictionary = {}
	for bo in a.get("bolts"):
		var id2: int = _id(bo, "rp_id")
		bn[id2] = bo
		if not bolt0.has(id2):
			var dir: Vector3 = bo["dir"]
			var who2: int = 0 if bool(bo.get("chef", false)) else _slot_of(bo.get("src", {}))
			if who2 < 0:
				who2 = 0 if int(bo.get("team", 0)) == 0 else 3
			_ev(W.EV_BOLT, {"id": id2, "pos": bo["pos"], "yaw": atan2(dir.x, dir.z), "slot": who2})
	for id3 in bolt0:
		if not bn.has(id3):
			_ev(W.EV_BOLTEND, {"id": id3, "pos": bolt0[id3]["pos"]})
	bolt0 = {}
	for id4 in bn:
		bolt0[id4] = {"pos": bn[id4]["pos"]}
	me_k0 = me_k
	me_dmg0 = me_dmg


# ---------------- 打完：存战绩和回放 ----------------

func finish(win: bool) -> void:
	if a == null or Engine.has_meta("zt_replay"):
		return
	var mode: String = String(a.get("mode"))
	if not frames.is_empty() and not done:
		frames.append(_frame_online() if online else _frame_local())
	done = true
	var my_team: int = 0 if (mode == "guard" or my_slot < 3) else 1
	var winner: int = my_team if win else 1 - my_team
	var rows: Array = a.call("_stat_rows")
	var hp_show: float = float(a.get("HP_SHOW"))
	var players: Array = []
	var best: int = -1
	var best_dmg: float = -1.0
	for i in rows.size():
		var r: Dictionary = rows[i]
		var nm: String = String(r["name"])
		if bool(r["me"]):
			nm = _my_name()
		players.append({"n": nm, "team": int(r["team"]), "k": int(r["k"]), "d": int(r["d"]), "dmg": int(float(r["dmg"]) * hp_show), "me": bool(r["me"]), "m": String(r.get("model", ""))})
		if int(r["team"]) == (0 if win else 1) and float(r["dmg"]) > best_dmg:
			best_dmg = float(r["dmg"])
			best = i
	var score: Array = []
	match mode:
		"cheese":
			score = [int(a.get("held")), int(a.get("held_e"))]
		"soccer":
			score = [int(a.get("score_p")), int(a.get("score_e"))]
		"guard":
			score = [int(a.get("wave")), int(a.get("waves_n")), int(a.get("lives")), int(a.get("lives_max"))]
	# 联机两队模式：以服务器结束时报的比分为准（最后一球/最后一锅的比分快照可能还没到，画面上的数会少 1）
	if online and mode != "guard" and client.get("end_data") is Dictionary:
		var ed: Dictionary = client.get("end_data")
		if ed.has("a") and ed.has("b"):
			score = [int(ed["a"]), int(ed["b"])] if my_team == 0 else [int(ed["b"]), int(ed["a"])]
	var ranked: bool = online and bool(client.info.get("ranked", false))
	_ev(W.EV_END, {"winner": winner, "players": []})
	var id: String = str(int(Time.get_unix_time_from_system() * 1000.0))
	var entry: Dictionary = {"id": id, "ts": int(Time.get_unix_time_from_system()), "mode": rule if rule != "" else mode, "win": win, "online": online, "ranked": ranked,
		"diff": int(a.get("diff")), "stage": int(a.get("stage")), "trophy": int(a.get("trophy_delta")), "dur": int(t), "score": score,
		"players": players, "mvp": best, "replay": frames.size() > 2,
		"diff_name": String((a.call("_gd", int(a.get("diff"))) as Dictionary).get("name", "")) if mode == "guard" and bool(a.get("big_map")) else ""}
	var rp: Dictionary = {}
	if frames.size() > 2:
		meta["slots"] = n_slots
		meta["fl_keys"] = fl_keys
		rp = {"v": RP.VERSION, "meta": meta, "frames": frames, "events": events, "entry": entry}
		entry["hl"] = RP.highlights(rp)   # 高光时刻：打完就挑好（rp 里的 entry 是同一份，一起存）
	RP.add(entry, rp)
	print("ZTREPLAY saved id=", id, " frames=", frames.size(), " events=", events.size(), " online=", online, " hl=", entry.get("hl", []))



# ---------------- 新玩法的人物状态位 ----------------

func _bit(key: String) -> int:
	var i: int = fl_keys.find(key)
	if i < 0:
		if fl_keys.size() >= 15:
			return 0
		fl_keys.append(key)
		i = fl_keys.size() - 1
	return 1 << i


# 联机：快照里除老玩法开关以外的 true/false（下锅模式的 dump_on/carried/carrying，以后的新模式加的也自动记）
func _flags_online(rs: Dictionary) -> int:
	var f: int = 0
	for k in rs:
		var v: Variant = rs[k]
		if v is bool and not BASE_BOOLS.has(String(k)):
			var b: int = _bit(String(k))
			if bool(v):
				f |= b
	return f


# 人机局：按规则对象的状态算出和联机快照同名的开关。
# 新玩法规则对象（arena 上和 rule 同名的变量，如 arena.stew）如果有 rp_flags(人) -> {名字: true/false}，就直接用它的；
# 下锅模式没有这个方法，这里按 zt_stew.gd 的字段（dump、carried_by、carry_v）照联机 pvp_stew 的意思算。
func _flags_local(d: Dictionary) -> int:
	if rule == "":
		return 0
	var fd: Dictionary = {}
	var ro: Variant = a.get(rule)
	if ro is Object and (ro as Object).has_method("rp_flags"):
		fd = (ro as Object).call("rp_flags", d)
	elif rule == "stew":
		var cb: Dictionary = d.get("carried_by", {})
		fd = {"dump_on": float(d.get("dump", 0.0)) > 0.0 and cb.is_empty(), "carried": not cb.is_empty(), "carrying": not (d.get("carry_v", {}) as Dictionary).is_empty()}
	var f: int = 0
	for k in fd:
		var b: int = _bit(String(k))
		if bool(fd[k]):
			f |= b
	return f


# 人机局下锅模式：前后两帧比较，推出和联机服务器一样的 EV_STEW 事件（k：0 变汤圆、1 扛起、2 挣脱、3 掉下、4 下锅、5 复活；a、b 见 pvp_arena_link._stew_event）
func _stew_detect() -> void:
	var st: Variant = a.get("stew")
	for s in slots.size():
		var d: Dictionary = slots[s]
		if d.is_empty():
			continue
		var cb: Dictionary = d.get("carried_by", {})
		var now: Array = [float(d.get("dump", 0.0)) > 0.0 and cb.is_empty(), _slot_of(cb) if not cb.is_empty() else -1, _slot_of(d.get("carry_v", {}))]
		var old: Array = stew0.get(s, [false, -1, -1])
		var p: Vector3 = d["pos"]
		if int(now[1]) >= 0 and int(old[1]) < 0:
			_ev(W.EV_STEW, {"k": 1, "a": int(now[1]), "b": s, "pos": p})
		elif int(old[1]) >= 0 and int(now[1]) < 0:
			if bool(now[0]):
				_ev(W.EV_STEW, {"k": 3, "a": s, "b": int(old[1]), "pos": p})
			elif float(d["hp"]) > 0.0 and float(d.get("down", 0.0)) <= 0.0:
				_ev(W.EV_STEW, {"k": 2, "a": s, "b": int(old[1]), "pos": p})
			else:
				var team: int = 0 if int(old[1]) < 3 else 1
				var pp: Vector3 = p
				if st != null and (st.pots as Array).size() > team:
					pp = (st.pots as Array)[team]["pos"]
				_ev(W.EV_STEW, {"k": 4, "a": int(old[1]), "b": s, "pos": pp})
		elif bool(now[0]) and not bool(old[0]) and int(old[1]) < 0:
			_ev(W.EV_STEW, {"k": 0, "a": s, "b": 255, "pos": p})
		elif not bool(now[0]) and bool(old[0]) and int(now[1]) < 0:
			_ev(W.EV_STEW, {"k": 5, "a": s, "b": 255, "pos": p})
		stew0[s] = now


# 给新玩法规则用：人机局里自己发一个和联机服务器同样的事件进录像（联机局不用，服务器事件自动录）
func ev(kind: int, d: Dictionary) -> void:
	if not online and not done:
		_ev(kind, d)



# ---------------- 新玩法的局面（每帧一份，原样存） ----------------
# 联机：快照里老玩法以外的局面字段（鼠王 king、换身汤 swap……以后新模式加的也自动记）
const BASE_WORLD: Array = ["score", "score0", "score1", "hold_team", "hold_left", "time", "safe_r", "wave", "waves_n", "lives", "lives_max", "gold", "phase", "ball_holder", "ball_v", "turrets"]


func _extras_online(w: Dictionary) -> Dictionary:
	var ex: Dictionary = {}
	for k in w:
		if not BASE_WORLD.has(String(k)):
			var v: Variant = w[k]
			ex[k] = (v as Dictionary).duplicate(true) if v is Dictionary else ((v as Array).duplicate(true) if v is Array else v)
	return ex


# 人机局：规则对象有 rp_world() 就用它（返回和联机快照同格式的字典，如 {"king": {...}}）；
# 收买鼠王、换身汤这里按它们的字段照服务器快照（pvp_king / pvp_swap 的 get_snap）拼出来
func _extras_local() -> Dictionary:
	if rule == "":
		return {}
	var ro: Variant = a.get(rule) if rule != "ratking" else a.get("king")
	if ro is Object and (ro as Object).has_method("rp_world"):
		return (ro as Object).call("rp_world")
	if rule == "ratking" and ro != null:
		return {"king": {"pos": ro.pos, "yaw": ro.yaw, "mv": float(ro.moving) > 0.1, "owner": int(ro.owner), "fed": [int(ro.fed[0]), int(ro.fed[1])]}}
	if rule == "swap" and ro != null:
		var shots: Array = []
		for sh in ro.shots:
			shots.append(sh["pos"])
		var prs: Array = []
		for p in ro.pairs:
			prs.append({"a": _slot_of(p["a"]), "b": _slot_of(p["b"]), "t": float(p["t"])})
		return {"swap": {"on": bool(ro.bowl_on), "pos": ro.bowl_pos, "holder": _slot_of(ro.holder), "shots": shots, "pairs": prs}}
	return {}


# 人机局每个座位的队伍（和联机快照一样：换身汤换身中两人队伍互换）
func _team_local(s: int, d: Dictionary) -> int:
	var base: int = 0 if (s < 3 or String(a.get("mode")) == "guard") else 1
	if rule == "swap":
		var ro: Variant = a.get("swap")
		if ro != null and bool(ro.swapped(d)):
			return 1 - base
	return base
