extends RefCounted
# 联机对局（服务器上的一局）。一台服务器可以同时跑很多局，每局一个 Match。
# 三个模式的规则都在这里，只在服务器上算：
# 数值和单机 zt_arena 对齐（2026-12-10）：主厨满速 6.2、近身一锅 34 + 同时飞出 9 米刀光 26、大招 5.6 米 90、局内等级 1–10 级伤害 58%–112%。
#   cheese 奶酪争霸 3v3：金锅每 7 秒吐 1 块奶酪（地上最多 9 块），走过去自动拾取；被击倒掉一半；毒雾从 30 米收到 11 米；
#          一队手上合计 ≥10 块且领先，开始 15 秒倒计时，守住就赢；3 分 30 秒到时奶酪多的一方赢，平局加时 30 秒；
#          场边不断钻出老鼠：咬人、偷地上的奶酪（最多叼 2 块），打死掉出来。
#   soccer 奶酪足球 3v3：碰到球带球，挥锅射门、大招大力射门；先进 2 球或 3 分 30 秒到时进球多的一方赢，平局加时金球。
#   stew   把对手下锅 3v3（新玩法 ①）：血打空变汤圆，扛回自家锅里得分，先到 5 分；规则在 pvp_stew.gd。
#   brew   大锅换规则 3v3（新玩法 ②）：食材扔进中间大锅，凑成菜改全场规则 30 秒，先做出 5 道菜赢；规则在 pvp_brew.gd。
#   guard  灶台守卫战 4 人合作：难度（普通…疯狂 X）决定开几个鼠洞、几波、老鼠血量速度、奶酪台血量；老鼠按格子寻路冲向奶酪台，
#          每只到达扣 1 点；打老鼠得奶酪币，站在炮塔位旁造辣椒炮（60）或蜂蜜炮（50，减速），站在炮塔旁可升级（最多 3 级）。
# 空位和掉线玩家由服务器 AI 代打。

const R = preload("res://scripts/pvp/pvp_rules.gd")
const W = preload("res://scripts/pvp/pvp_wire.gd")
const L = preload("res://scripts/pvp/pvp_layout.gd")
const MIND = preload("res://scripts/pvp/zt_bot_mind.gd")   # 补位人机"演员"性格（和单机 zt_arena 共用；2026-12-12 用户：人机要像真人）
const FAT = preload("res://scripts/pvp/zt_fat.gd")   # 新玩法「越吃越胖」（和单机 zt_arena、手机预测共用数字）
const KING = preload("res://scripts/pvp/pvp_king.gd")   # 新玩法「收买鼠王」（模式 id ratking：mode 按 cheese 跑，rule == "ratking"）
const SWAP = preload("res://scripts/pvp/pvp_swap.gd")   # 新玩法「换身汤」（模式 id swap：mode 按 soccer 跑，rule == "swap"）
const STEW = preload("res://scripts/pvp/pvp_stew.gd")   # 新玩法「把对手下锅」（mode == "stew"）
const BREW = preload("res://scripts/pvp/pvp_brew.gd")   # 新玩法「大锅换规则」（mode == "brew"）

const PH_WAIT: int = 0     # 等手机加载完（最多 12 秒）
const PH_COUNT: int = 1    # 开局倒数 3 秒
const PH_PLAY: int = 2
const PH_END: int = 3

const CHEESE_EVERY: float = 7.0
const CHEESE_WIN: int = 10
const HOLD_TIME: float = 15.0
const CHEESE_MAX: int = 9
const MATCH_TIME: float = 210.0
const OVERTIME: float = 30.0
const GOALS_WIN: int = 2
const GRASS_SEE_R: float = 3.2     # 草丛：敌人（含老鼠）走到这么近就能看见草里的人（和单机 58b655f 一致）
const GRASS_SHOW_T: float = 1.0    # 草丛：出手或挨打后这段时间里会暴露
const BALL_DRAG: float = 0.8       # 足球：比例阻力（/秒）
const BALL_FRICTION: float = 3.0   # 足球：恒定摩擦（米/秒²）
const BALL_BOUNCE: float = 0.45    # 足球：撞墙/实心格反弹系数
const BALL_R: float = 0.504        # 足球：和实心格的碰撞半径（单机 BALL_D × 0.42）
const BODY_GAP: float = 1.4
const SAFE_AFTER: float = 2.0
# 守卫战难度：和 zt_arena.GUARD_DIFFS / _gd() 同一张表
const GUARD_DIFFS: Array = [
	{"name": "普通", "holes": 1, "hp": 0.80, "spd": 0.95, "waves": 5, "cheese": 60, "gold": 200},
	{"name": "困难", "holes": 2, "hp": 1.00, "spd": 1.00, "waves": 6, "cheese": 80, "gold": 240},
	{"name": "专家", "holes": 3, "hp": 1.25, "spd": 1.06, "waves": 7, "cheese": 100, "gold": 280},
	{"name": "大师", "holes": 4, "hp": 1.55, "spd": 1.12, "waves": 8, "cheese": 120, "gold": 320}]
# 和单机 zt_arena TOWER_KINDS 一致（2026-12-10 每种塔专属攻击）：0 辣椒塔扇形喷火+着火、1 蜂蜜罐抛蜂蜜团留蜂蜜滩、2 肉丸投石机范围爆炸震退
const TURRET_KINDS: Array = ["chili", "honey", "meat"]
const TURRET_COST: Array = [60, 50, 70]
const TURRET_REACH: Array = [4.8, 5.8, 7.4]
const TURRET_CD: Array = [0.5, 1.7, 2.3]
const CHILI_DMG: float = 7.0
const CHILI_CONE: float = 0.55
const CHILI_BURN: float = 2.0
const CHILI_BURN_DPS: float = 5.0
const HONEY_DMG: float = 6.0
const HONEY_POOL_R: float = 1.7
const HONEY_POOL_T: float = 3.5
const HONEY_POOL_DPS: float = 2.5
const MEAT_DMG: float = 34.0
const MEAT_BLAST_R: float = 2.0
const MEAT_PUSH: float = 6.0
const LIVES: int = 20

var id: int = 0
var mode: String = "cheese"
var mode_id: String = "cheese"   # 排队和发给手机的模式名（新玩法 ratking 在这里 mode = cheese、rule = ratking）
var rule: String = ""
var king: Dictionary = {}        # 收买鼠王的状态（pvp_king.gd）
var swap: Dictionary = {}        # 换身汤的状态（pvp_swap.gd）
var stage: int = 1
var lay: Dictionary = {}
var size: int = 6
var players: Array = []
var names: Array = []
var is_ai: Array = []          # 这个座位是不是 AI（开局时定下：匹配时没人来就是 AI）
var away: Dictionary = {}      # slot -> true：真人掉线中，AI 临时代打
var ai_k: Array = [1.0, 1.0]   # 每队补位人机的强度倍数（服务器按真人水平定，见 pvp_server._start_match）
var foe_team: Array = [false, false]   # 这队全是人机、对面有真人 = 真人的“对手人机”（出手慢些、伤害低些，对齐单机；队友人机不变）
# 对手人机（战斗线程 168cf0d 对比单机：单机对手出手间隔 1.3/k 秒、伤害低；服务器原来弹药一回来就打、k 高时几乎不偏）
# 只在对真人出手时生效：打人机队友照常（不然输赢全看两边人机互打）
const FOE_GAP: float = 1.0         # 打真人时两次出手至少隔 FOE_GAP / k 秒（最少 0.7 秒）
const FOE_RATE: float = 2.5        # 冷却好了以后平均每秒出手的倾向 × k（按每秒算，不随 30Hz 变）
const FOE_DMG: float = 0.75        # 打真人的伤害 × FOE_DMG × k
const FOE_AIM: float = 0.10        # 瞄真人至少偏 ±0.10 弧度（约 6°）
var tick: int = 0
var phase: int = PH_WAIT
var phase_t: float = 12.0
var time_left: float = MATCH_TIME
var overtime: bool = false
var rng := RandomNumberGenerator.new()
var next_id: int = 1
var rats: Array = []
var cheeses: Array = []
var ball_pos: Vector3 = Vector3.ZERO
var ball_vel: Vector3 = Vector3.ZERO
var ball_holder: int = -1            # 足球持球人座位，-1 = 球在地上（照单机 zt_arena 的 ball_holder）
var ball_lock: float = 0.0           # 踢出后：0.25 秒内谁都拿不到，踢球的人自己 0.45 秒内拿不到
var ball_kicker: int = -1
const BALL_GRAB_R: float = 1.15
const BALL_HOLD_FWD: float = 1.0
var turrets: Array = []        # [{pad, cd}]
var lobs: Array = []           # 飞行中的蜂蜜团/肉丸 {kind, to, t, dur, mult}
var hlobs: Array = []          # 飞行中的英雄投掷物（kit style 2）{slot, team, to, t, blast, dmg}
var pools: Array = []          # 地上的蜂蜜滩 {pos, r, t, dps, tick}
var score: Array = [0, 0]      # 奶酪：两队手上奶酪合计；足球：进球数；守卫：未用
var hold_team: int = -1
var hold_left: float = 0.0
var pot_t: float = 3.0
var rat_t: float = 4.0
const CHEESE_RATS := false   # 用户 2026-12-12：奶酪争霸先不刷小怪老鼠（单机 zt_arena.gd 同名常量要一起改）
var reset_t: float = 0.0       # 足球进球后的停顿
var lives: int = LIVES
var lives_max: int = LIVES
var wave: int = 0
var waves_n: int = 5
var diff: int = 1
var gd: Dictionary = {}
var gold: int = 60
var clock: float = 0.0
var safe_r: float = 30.0
var bolts: Array = []
var flow: Dictionary = {}
var to_spawn: int = 0
var spawn_t: float = 0.0
var gap_t: float = 3.0
var crate_hp: Dictionary = {}
var winner: int = -2           # -2 未结束，-1 平局，0/1 获胜队伍（守卫战 0 = 守住，1 = 失守）
var inq: Dictionary = {}
var last_seq: Dictionary = {}
var rewind_cap: Dictionary = {}     # 座位 -> 这个人最多能倒回几步（服务器按真实延迟算，见 pvp_server._rewind_cap）
var last_in: Dictionary = {}
var starved: Dictionary = {}
var skipped: Dictionary = {}
var ready: Dictionary = {}
var history: Array = []
var out_events: Array = []     # [slot 或 -1 表示全体, PackedByteArray]
var bot_state: Dictionary = {}
var brew_st: Dictionary = {}    # 大锅换规则的状态（pvp_brew.gd）
var brew_claims: Array = []     # 大锅：真人做出的菜，等 pvp_server 去问排位中心是不是全球首创 [{recipe, slot}]
var stats: Dictionary = {"hits": 0, "kos": 0, "swings": 0, "goals": 0, "picks": 0, "rat_kills": 0, "leaks": 0, "crates": 0, "turrets": 0, "fat_bump": 0, "fat_spit": 0}


static func guard_diff(d: int) -> Dictionary:
	if d <= GUARD_DIFFS.size():
		return GUARD_DIFFS[maxi(1, d) - 1]
	var k: int = d - GUARD_DIFFS.size()
	var g: Dictionary = (GUARD_DIFFS[GUARD_DIFFS.size() - 1] as Dictionary).duplicate()
	g["hp"] = float(g["hp"]) * (1.0 + 0.12 * float(k))
	g["spd"] = minf(1.30, float(g["spd"]) + 0.01 * float(k))
	return g


func setup(match_id: int, m: String, st: int, layout: Dictionary, seat_names: Array, seat_ai: Array, seed_v: int, difficulty: int = 1) -> void:
	id = match_id
	diff = maxi(1, difficulty)
	mode_id = m
	mode = "cheese" if m == "ratking" else ("soccer" if m == "swap" else m)
	rule = m if (m == "ratking" or m == "swap") else ""
	stage = st
	lay = L.copy(layout)
	size = 4 if mode == "guard" else 6
	names = seat_names
	is_ai = seat_ai
	rng.seed = seed_v
	var homes: Array = L.spawn_points(lay, mode)
	for i in size:
		var team: int = 0 if (mode == "guard" or i < 3) else 1
		players.append(R.new_player(i, team, homes[i]))
		players[i]["fat"] = mode == "cheese"
		inq[i] = {}
		last_seq[i] = 0
		last_in[i] = {"mx": 0.0, "mz": 0.0, "aim": 0.0, "atk": false, "ult": false, "build": false, "build_h": false, "upg": false, "view": 0.0}
		starved[i] = 0
		skipped[i] = 0
		bot_state[i] = {"t": 0.0, "dir": Vector3.ZERO, "last": homes[i], "stuck": 0.0}
		if is_ai[i]:
			ready[i] = true
	for c in lay["crates"]:
		crate_hp[c] = 3
	if mode == "soccer":
		time_left = MATCH_TIME
		if rule == "swap":
			SWAP.setup(self)
	elif mode == "guard":
		time_left = 0.0
		gd = guard_diff(diff)
		waves_n = int(gd["waves"])
		lives_max = int(gd["cheese"])
		lives = lives_max
		gold = int(gd["gold"])
		_make_flow()
		# 和单机一样先送两座炮塔：离出生点最近的两个炮塔位，一座辣椒、一座蜂蜜
		var order: Array = range((lay["pads"] as Array).size())
		var sp0: Vector3 = R.cell_pos(lay, lay["start"])
		order.sort_custom(func(a, b): return (lay["pads"][a] as Vector3).distance_to(sp0) < (lay["pads"][b] as Vector3).distance_to(sp0))
		for k in mini(2, order.size()):
			turrets.append({"pad": int(order[k]), "cd": 0.3, "kind": k, "lv": 1})
	elif mode == "stew":
		STEW.setup(self)
	elif mode == "brew":
		BREW.setup(self)
	elif mode == "cheese":
		# 开场金锅左右各一块，两队离得一样远
		var pp: Vector3 = R.cell_pos(lay, lay["pot"])
		for k in 2:
			var ang: float = TAU * float(k) / 2.0
			_spawn_cheese(pp, pp + Vector3(cos(ang) * 2.1, 0.0, sin(ang) * 1.9))
		if rule == "ratking":
			KING.setup(self)
	ball_pos = Vector3.ZERO


func human_slots() -> Array:
	var out: Array = []
	for i in size:
		if not is_ai[i]:
			out.append(i)
	return out


func controlled_by_ai(slot: int) -> bool:
	return is_ai[slot] or away.has(slot)


func push_input(slot: int, inp: Dictionary) -> void:
	var q: Dictionary = inq[slot]
	var s: int = int(inp["seq"])
	# seq 一下子跳太远（>120 步，比如手机切后台几秒）：不把中间的空洞当缺包等，直接从这条接上，队列清空，防止伪造序号把队列撑大
	if s > int(last_seq[slot]) + 120:
		q.clear()
		last_seq[slot] = s - 1
	if s > int(last_seq[slot]) and not q.has(s) and q.size() < 64:
		q[s] = inp


func _next_input(slot: int) -> Dictionary:
	if controlled_by_ai(slot):
		return _bot_input(slot)
	var q: Dictionary = inq[slot]
	if q.size() > 5:
		var keys: Array = q.keys()
		keys.sort()
		var cut: int = int(keys[keys.size() - 3])
		for k in keys:
			if int(k) < cut:
				q.erase(k)
				skipped[slot] = int(skipped[slot]) + 1
		last_seq[slot] = cut - 1
	var want: int = int(last_seq[slot]) + 1
	if q.has(want):
		var inp: Dictionary = q[want]
		q.erase(want)
		last_seq[slot] = want
		last_in[slot] = inp
		return inp
	if int(last_seq[slot]) > 0:
		starved[slot] = int(starved[slot]) + 1
	var rep: Dictionary = (last_in[slot] as Dictionary).duplicate()
	rep["atk"] = false
	rep["ult"] = false
	rep["build"] = false
	rep["build_h"] = false
	rep["build_m"] = false
	rep["upg"] = false
	rep["tap"] = false
	return rep


# ---------------- 每一步 ----------------

func step() -> void:
	tick += 1
	if phase == PH_WAIT:
		phase_t -= R.DT
		var all_ready: bool = true
		for i in size:
			if not ready.has(i):
				all_ready = false
		if all_ready or phase_t <= 0.0:
			for i in size:
				if not ready.has(i):
					away[i] = true   # 加载太久还没进来：先由 AI 代打，进来后接管
			phase = PH_COUNT
			phase_t = 3.0
		return
	if phase == PH_COUNT:
		phase_t -= R.DT
		if phase_t <= 0.0:
			phase = PH_PLAY
			_ev_all(_ev(W.EV_START))
		return
	if phase == PH_END:
		phase_t += R.DT
		return
	if reset_t > 0.0:
		# 进球后的停顿：人照常能走（和手机端预测保持一致），但不结算攻击、球不动。
		# 手机端这时在播进球演出（进球方欢呼、丢球方低头），自己不给移动；人机也站着不动
		reset_t -= R.DT
		for p in players:
			var rin: Dictionary = _next_input(int(p["slot"]))
			if controlled_by_ai(int(p["slot"])):
				rin = rin.duplicate()
				rin["mx"] = 0.0
				rin["mz"] = 0.0
			R.step_player(lay, p, rin)
		_record_history()
		return
	clock += R.DT
	var swings: Array = []
	for p in players:
		var s: int = int(p["slot"])
		var inp: Dictionary = SWAP.input_for(self, s) if rule == "swap" else _next_input(s)   # 换身汤：身体吃对面灵魂的输入
		if rule == "swap":
			inp = SWAP.filter_input(self, p, inp)   # 拿着汤按攻击 = 泼汤
		if mode == "stew":
			inp = STEW.filter_input(self, p, inp)
		elif rule == "ratking" and bool(inp.get("tap", false)):
			KING.feed(self, p)   # 收买鼠王：点「喂鼠王」
		var was_down: bool = float(p["down"]) > 0.0
		p["hold"] = mode == "soccer" and ball_holder == s
		var kind: int = R.step_player(lay, p, inp)
		_regen(p)
		if was_down and float(p["down"]) <= 0.0:
			p["safe"] = SAFE_AFTER
		p["safe"] = maxf(0.0, float(p.get("safe", 0.0)) - R.DT)
		if kind > 0:
			swings.append([p, inp, kind])
		if mode == "guard":
			if bool(inp.get("build", false)):
				_try_build(p, 0)
			elif bool(inp.get("build_h", false)):
				_try_build(p, 1)
			elif bool(inp.get("build_m", false)):
				_try_build(p, 2)
			elif bool(inp.get("upg", false)):
				_try_upgrade(p)
		# 局内等级：每秒都有一点经验
		_xp(p, R.DT * (1.0 if mode == "soccer" else 0.6))
	_bodies()
	_record_history()
	for sw in swings:
		_resolve_swing(sw[0], sw[1], sw[2])
	_bolts_step()
	_hlobs_step()
	match mode:
		"cheese":
			_cheese_rules()
			if rule == "ratking":
				KING.rules(self)
		"soccer":
			_soccer_rules()
			if rule == "swap":
				SWAP.rules(self)
		"guard":
			_guard_rules()
		"stew":
			STEW.rules(self)
		"brew":
			BREW.rules(self)
	_rats_step()
	_grass_tick()


# 草丛隐身（和单机 zt_arena._grass_tick 一致）：在草格里、没倒地、1 秒内没出手没挨打、不是足球持球人、
# 3.2 米内没有敌方的人或老鼠 → hid。快照里随“moving”字节下发，手机端把隐身的对手藏起来
func _grass_tick() -> void:
	var grass: Dictionary = lay.get("grass_set", {})
	if grass.is_empty():
		for g in lay.get("grass", []):
			grass[g] = true
		lay["grass_set"] = grass
	for u in players:
		var hid: bool = not grass.is_empty() and float(u["down"]) <= 0.0 and grass.has(R.pos_cell(lay, u["pos"])) and float(u.get("calm", 9.0)) >= GRASS_SHOW_T
		if hid and mode == "soccer" and ball_holder == int(u["slot"]):
			hid = false
		if hid and mode != "guard":
			for o in players:
				if int(o["team"]) != int(u["team"]) and float(o["down"]) <= 0.0 and (o["pos"] as Vector3).distance_to(u["pos"]) < GRASS_SEE_R:
					hid = false
					break
		if hid:
			for r in rats:
				if (r["pos"] as Vector3).distance_to(u["pos"]) < GRASS_SEE_R:
					hid = false
					break
		u["hid"] = hid
		if hid:
			stats["hid_ticks"] = int(stats.get("hid_ticks", 0)) + 1   # 测试统计：有人隐身的步数
		if not hid:
			u["seen_at"] = u["pos"]


func _hid(p: Dictionary) -> bool:
	return bool(p.get("hid", false))


# 脱战回血：出手或挨打把 calm 清零；倒地不回；满血停
func _regen(p: Dictionary) -> void:
	if float(p["down"]) > 0.0:
		p["calm"] = 0.0
		return
	p["calm"] = float(p.get("calm", 0.0)) + R.DT
	if float(p["hp"]) >= R.HP_MAX or float(p["calm"]) < R.REGEN_DELAY:
		p["regen_t"] = 0.0
		return
	p["regen_t"] = float(p.get("regen_t", 0.0)) - R.DT
	if float(p["regen_t"]) > 0.0:
		return
	p["regen_t"] = R.REGEN_TICK
	p["hp"] = minf(R.HP_MAX, float(p["hp"]) + R.HP_MAX * R.REGEN_PCT)


func _record_history() -> void:
	var frame: Dictionary = {}
	for p in players:
		frame[int(p["slot"])] = [p["pos"], float(p["down"]) > 0.0]
	var rf: Dictionary = {}
	for r in rats:
		rf[int(r["id"])] = r["pos"]
	history.append([tick, frame, rf])
	if history.size() > R.REWIND_MAX + 4:
		history.pop_front()


func _hist_at(t: int) -> Array:
	for h in history:
		if int(h[0]) == t:
			return h
	return []


# ---------------- 出手判定 ----------------

func _resolve_swing(att: Dictionary, inp: Dictionary, kind: int) -> void:
	stats["swings"] = int(stats["swings"]) + 1
	var ult: bool = kind == 2
	var apos: Vector3 = att["pos"]
	var ayaw: float = float(att["yaw"])
	att["calm"] = 0.0
	# 足球持球人：普攻/大招都只是把球踢出去，不打人
	var kicking: bool = mode == "soccer" and ball_holder == int(att["slot"])
	# 英雄打法（版本 5）：远程 / 投掷英雄普攻不挥砍，只打出自己的弹道（和单机 zt_arena 一致；足球里大家都是踢和刀光）。大招照旧
	var style: int = _style(att)
	var melee: bool = ult or style == 0
	_ev_all(_ev(W.EV_SWING, [["u8", int(att["slot"])], ["u8", 1 if ult else 0], ["pos", apos], ["f", ayaw]]))
	# 倒回到出手玩家画面上看到的那一刻（AI 不需要倒回）
	var view_f: float = float(tick)
	if not controlled_by_ai(int(att["slot"])):
		view_f = clampf(float(inp.get("view", tick)), float(tick - int(rewind_cap.get(int(att["slot"]), R.REWIND_MAX))), float(tick))
	var t0: int = int(floor(view_f))
	var fr: float = view_f - float(t0)
	var ha: Array = _hist_at(t0)
	var hb: Array = _hist_at(mini(t0 + 1, tick))
	var hit_comp: Array = []
	var hit_now: Array = []
	var any_hit: bool = false
	if mode != "guard" and not kicking and melee:
		for v in players:
			if int(v["team"]) == int(att["team"]) or float(v["down"]) > 0.0 or STEW.is_dump(v):
				continue
			var vs: int = int(v["slot"])
			var then_pos: Vector3 = v["pos"]
			var then_down: bool = false
			if not ha.is_empty() and not hb.is_empty() and (ha[1] as Dictionary).has(vs) and (hb[1] as Dictionary).has(vs):
				then_pos = (ha[1][vs][0] as Vector3).lerp(hb[1][vs][0], fr)
				if (ha[1][vs][0] as Vector3).distance_to(hb[1][vs][0]) > 3.0:
					then_pos = hb[1][vs][0]
				then_down = ha[1][vs][1] or hb[1][vs][1]
			if not then_down and _hits(apos, ayaw, then_pos, ult):
				hit_comp.append(vs)
			if _hits(apos, ayaw, v["pos"], ult):
				hit_now.append(vs)
		for vs in hit_comp:
			_damage_player(att, players[vs], (R.ULT_DAMAGE if ult else R.DAMAGE) * R.lv_k(att), R.ULT_KNOCK if ult else R.KNOCK)
			any_hit = true
	for r in (rats.duplicate() if not kicking and melee else []):
		var rp: Vector3 = r["pos"]
		if not ha.is_empty() and not hb.is_empty() and (ha[2] as Dictionary).has(int(r["id"])) and (hb[2] as Dictionary).has(int(r["id"])):
			rp = (ha[2][int(r["id"])] as Vector3).lerp(hb[2][int(r["id"])], fr)
		if _hits(apos, ayaw, rp, ult):
			_damage_rat(att, r, (R.ULT_DAMAGE if ult else R.DAMAGE) * R.lv_k(att))
			any_hit = true
	if any_hit:
		att["ult"] = minf(1.0, float(att["ult"]) + R.ULT_PER_HIT)
	# 木箱：扇形内的木箱掉 1 格耐久（大招 3 格），打碎后通行
	for c in (crate_hp.keys() if not kicking and melee else []):
		var cp: Vector3 = R.cell_pos(lay, c)
		if _hits(apos, ayaw, cp, ult, 0.9):
			crate_hp[c] = int(crate_hp[c]) - (3 if ult else 1)
			if int(crate_hp[c]) <= 0:
				crate_hp.erase(c)
				(lay["solid"] as Dictionary).erase(c)
				if mode == "guard":
					_make_flow()
					gold += 20
				stats["crates"] = int(stats["crates"]) + 1
				_ev_all(_ev(W.EV_CRATE, [["u8", c.x], ["u8", c.y]]))
	if mode == "soccer":
		if kicking:
			var dir: Vector3 = Vector3(sin(ayaw), 0, cos(ayaw))
			ball_holder = -1
			ball_kicker = int(att["slot"])
			ball_lock = 0.45
			ball_pos = R.push_out(lay, apos + dir * BALL_HOLD_FWD, 0.5)
			ball_pos.y = 0.0
			ball_vel = dir * (24.0 if ult else 16.5)
			_xp(att, 4.0)
			_ev_all(_ev(W.EV_KICK, [["u8", int(att["slot"])], ["u8", 1 if ult else 0]]))
		elif not ult and controlled_by_ai(int(att["slot"])):
			# 和单机一致（战斗线程 1a7d9d9）：足球里人机没带球时出手也飞远程刀光，能把持球人打倒抢球
			_spawn_bolt(att)
	elif not ult:
		if style == 2:
			_spawn_hlob(att, inp)
		else:
			_spawn_bolt(att)
	if not controlled_by_ai(int(att["slot"])):
		var e: StreamPeerBuffer = _ev_buf(W.EV_ATK)
		e.put_u32(int(inp.get("seq", 0)))
		e.put_u8(hit_comp.size())
		for vs in hit_comp:
			e.put_u8(vs)
		e.put_u8(hit_now.size())
		for vs in hit_now:
			e.put_u8(vs)
		out_events.append([int(att["slot"]), e.data_array])


func _hits(apos: Vector3, ayaw: float, target: Vector3, ult: bool, extra: float = R.RADIUS) -> bool:
	if ult:
		var d: Vector3 = target - apos
		d.y = 0.0
		return d.length() <= R.ULT_RADIUS + extra
	return R.in_arc(apos, ayaw, target, extra)


# ---------------- 经验、身体边界、刀光 ----------------

func _xp(p: Dictionary, amt: float) -> void:
	if not p.has("lv"):
		return
	var up: int = R.add_xp(p, amt)
	if up > 0:
		p["hp"] = minf(R.HP_MAX, float(p["hp"]) + 15.0 * float(up))   # 升级回一点血（和单机一样）
		_ev_all(_ev(W.EV_LEVEL, [["u8", int(p["slot"])], ["u8", int(p["lv"])]]))


# 角色之间的边界（单机 BODY_GAP 1.4）：中心距不小于 1.4 米，每步最多推 0.3 米
func _bodies() -> void:
	for i in players.size():
		var a: Dictionary = players[i]
		if float(a["down"]) > 0.0 or STEW.is_dump(a):
			continue
		for j in range(i + 1, players.size()):
			var b: Dictionary = players[j]
			if float(b["down"]) > 0.0 or STEW.is_dump(b):
				continue
			var gap: Vector3 = (a["pos"] as Vector3) - (b["pos"] as Vector3)
			gap.y = 0.0
			var body: float = BODY_GAP
			if mode == "cheese":
				body = BODY_GAP * 0.5 * (FAT.body_k(int(a["carry"])) + FAT.body_k(int(b["carry"])))
			if gap.length() < body:
				var gn: Vector3 = gap.normalized() if gap.length() > 0.001 else Vector3(1, 0, 0).rotated(Vector3.UP, float(i) * 2.1)
				var ov: float = minf(body - gap.length(), 0.3)
				if mode == "cheese" and int(a["team"]) != int(b["team"]):
					_fat_bump(a, b, -gn)
					_fat_bump(b, a, gn)
				# 真人和 AI 挤在一起时只推 AI（真人的手机预测里没有别人，推真人会让他的角色被拉回）；同类各让一半
				var ka: float = 0.5
				var ai_a: bool = controlled_by_ai(i)
				var ai_b: bool = controlled_by_ai(j)
				if ai_a != ai_b:
					ka = 1.0 if ai_a else 0.0
				a["pos"] = R.push_out(lay, (a["pos"] as Vector3) + gn * ov * ka, R.RADIUS)
				b["pos"] = R.push_out(lay, (b["pos"] as Vector3) - gn * ov * (1.0 - ka), R.RADIUS)


# 这个人的英雄打法：0 近战、1 远程直线、2 投掷（足球里都按 0）
func _style(p: Dictionary) -> int:
	if mode == "soccer":
		return 0
	return int((p.get("kit", {}) as Dictionary).get("style", 0))


func _spawn_bolt(att: Dictionary) -> void:
	var yaw: float = float(att["yaw"])
	var bo: Dictionary = {"id": next_id, "pos": att["pos"], "dir": Vector3(sin(yaw), 0, cos(yaw)), "left": R.BOLT_RANGE,
		"team": int(att["team"]), "slot": int(att["slot"]), "dmg": R.BOLT_DAMAGE * R.lv_k(att)}
	if _style(att) == 1:
		# 远程英雄：自己的射程、弹速、伤害（hero.json / 捏角色 projectile；捏角色已打 75 折）
		var kit: Dictionary = att["kit"]
		bo["left"] = float(kit["range"])
		bo["speed"] = float(kit["speed"])
		bo["dmg"] = float(kit["dmg"]) * R.lv_k(att)
	next_id += 1
	bolts.append(bo)
	_ev_all(_ev(W.EV_BOLT, [["u16", int(bo["id"])], ["pos", bo["pos"]], ["f", yaw], ["u8", int(bo["team"])], ["u8", int(bo["slot"])]]))


func _bolts_step() -> void:
	var hw: float = R.half_w(lay)
	var hd: float = R.half_d(lay)
	for bo in bolts.duplicate():
		var step_l: float = float(bo.get("speed", R.BOLT_SPEED)) * R.DT
		var pos: Vector3 = (bo["pos"] as Vector3) + (bo["dir"] as Vector3) * step_l
		bo["pos"] = pos
		bo["left"] = float(bo["left"]) - step_l
		var done: bool = float(bo["left"]) <= 0.0 or absf(pos.x) > hw or absf(pos.z) > hd or (lay["solid"] as Dictionary).has(R.pos_cell(lay, pos))
		var att: Dictionary = players[int(bo["slot"])]
		if not done:
			for r in rats:
				if pos.distance_to(r["pos"]) < R.BOLT_HIT_R:
					_damage_rat(att, r, float(bo["dmg"]))
					done = true
					break
		if not done and mode != "guard":
			for v in players:
				if int(v["team"]) != int(bo["team"]) and float(v["down"]) <= 0.0 and float(v.get("safe", 0.0)) <= 0.0 and pos.distance_to(v["pos"]) < R.BOLT_HIT_R:
					_damage_player(att, v, float(bo["dmg"]), 4.0, bo["dir"])
					att["ult"] = minf(1.0, float(att["ult"]) + R.ULT_PER_HIT)
					done = true
					break
		if done:
			bolts.erase(bo)
			_ev_all(_ev(W.EV_BOLTEND, [["u16", int(bo["id"])], ["pos", pos]]))


# 投掷英雄（和单机 zt_arena._hero_lob 一致）：高抛到前方 射程 × 摇杆推的距离；点一下（aimk 无）就落到射程内、朝向前方的最近敌人，没有就扔满射程
func _spawn_hlob(att: Dictionary, inp: Dictionary) -> void:
	var kit: Dictionary = att["kit"]
	var yaw: float = float(att["yaw"])
	var fw := Vector3(sin(yaw), 0.0, cos(yaw))
	var rng: float = float(kit["range"])
	var base: Vector3 = att["pos"]
	base.y = 0.0
	var to: Vector3 = base + fw * rng
	var best: float = rng + 0.01
	var ak: float = float(inp.get("aimk", -1.0))
	if ak > 0.0 and not controlled_by_ai(int(att["slot"])):
		to = base + fw * rng * clampf(ak, 0.15, 1.0)
		best = -1.0
	if best > 0.0:
		var cands: Array = []
		for r in rats:
			cands.append(r["pos"])
		for v in players:
			if int(v["team"]) != int(att["team"]) and float(v["down"]) <= 0.0 and not _hid(v) and not STEW.is_dump(v):
				cands.append(v["pos"])
		for cp in cands:
			var d: Vector3 = (cp as Vector3) - base
			d.y = 0.0
			if d.length() < best and d.length() > 0.5 and fw.dot(d.normalized()) > 0.8:
				best = d.length()
				to = Vector3((cp as Vector3).x, 0.0, (cp as Vector3).z)
	to = R.push_out(lay, to, 0.1)
	hlobs.append({"slot": int(att["slot"]), "team": int(att["team"]), "to": to, "t": float(kit["flight"]), "blast": float(kit["blast"]), "dmg": float(kit["dmg"]) * R.lv_k(att)})
	_ev_all(_ev(W.EV_HLOB, [["u8", int(att["slot"])], ["pos", base], ["pos", to], ["f", float(kit["flight"])]]))


func _hlobs_step() -> void:
	for lb in hlobs.duplicate():
		lb["t"] = float(lb["t"]) - R.DT
		if float(lb["t"]) > 0.0:
			continue
		hlobs.erase(lb)
		var att: Dictionary = players[int(lb["slot"])]
		var at: Vector3 = lb["to"]
		var br: float = float(lb["blast"])
		var any_hit: bool = false
		for r in rats.duplicate():
			var v: Vector3 = (r["pos"] as Vector3) - at
			v.y = 0.0
			if v.length() < br:
				_damage_rat(att, r, float(lb["dmg"]) * lerpf(1.0, 0.6, v.length() / br))
				any_hit = true
		if mode != "guard":
			for p in players:
				if int(p["team"]) == int(lb["team"]) or float(p["down"]) > 0.0 or STEW.is_dump(p):
					continue
				var v2: Vector3 = (p["pos"] as Vector3) - at
				v2.y = 0.0
				if v2.length() < br:
					_damage_player(att, p, float(lb["dmg"]) * lerpf(1.0, 0.6, v2.length() / br), 4.0, v2.normalized() if v2.length() > 0.05 else Vector3(1, 0, 0))
					any_hit = true
		if any_hit:
			att["ult"] = minf(1.0, float(att["ult"]) + R.ULT_PER_HIT)


func _damage_player(att: Dictionary, v: Dictionary, dmg: float, knock: float = R.KNOCK, dir_in: Vector3 = Vector3.ZERO) -> void:
	if float(v.get("safe", 0.0)) > 0.0 or float(v["down"]) > 0.0:
		return
	# 奶酪争霸：身上奶酪越多越强（和单机 03c714b 一致）——出手乘攻击者的倍数，挨打除以自己的倍数
	if not att.is_empty():
		dmg *= _carry_k(att) * _power_k(att)
		if _foe_bot(int(att["slot"])) and not controlled_by_ai(int(v["slot"])):
			dmg *= FOE_DMG * float(ai_k[int(att["team"])])
	dmg /= _carry_k(v) * _power_k(v)   # 局外英雄等级：每级攻击、血量 +8%（和单机 _power_k 一致）
	if mode == "brew":
		dmg *= BREW.dmg_k(self, att, v)   # 大锅换规则：当前这道菜的伤害倍数
		knock *= BREW.knock_k(self)
	v["hp"] = float(v["hp"]) - dmg
	v["calm"] = 0.0
	var dir: Vector3 = dir_in
	if dir == Vector3.ZERO and not att.is_empty():
		dir = (v["pos"] as Vector3) - (att["pos"] as Vector3)
	dir.y = 0.0
	dir = dir.normalized() if dir.length() > 0.01 else Vector3(sin(float(v["yaw"])), 0, cos(float(v["yaw"])))
	v["kv"] = dir * knock
	if not att.is_empty():
		_xp(att, dmg * 0.08)
	stats["hits"] = int(stats["hits"]) + 1
	_ev_all(_ev(W.EV_HIT, [["u8", int(att["slot"]) if not att.is_empty() else 255], ["u8", 0], ["u16", int(v["slot"])], ["f", dmg], ["f", maxf(0.0, float(v["hp"]))], ["pos", v["pos"]]]))
	if mode == "stew":
		STEW.hurt(self, v, dmg)
	if float(v["hp"]) <= 0.0:
		if mode == "stew":
			STEW.zero(self, v, int(att["slot"]) if not att.is_empty() else -1)   # 把对手下锅：不倒地，变汤圆
		else:
			_ko(v, int(att["slot"]) if not att.is_empty() else -1)
	elif dmg >= 1.0:
		_fat_spit(v, dir)


func _ko(v: Dictionary, by: int) -> void:
	v["hp"] = 0.0
	v["down"] = R.RESPAWN
	v["kv"] = Vector3.ZERO
	v["deaths"] = int(v["deaths"]) + 1
	if by >= 0 and by < players.size():
		players[by]["kos"] = int(players[by]["kos"]) + 1
	stats["kos"] = int(stats["kos"]) + 1
	_ev_all(_ev(W.EV_KO, [["u8", int(v["slot"])], ["u8", by if by >= 0 else 255]]))
	if mode == "brew":
		BREW.ko(self, v)
	# 奶酪争霸 3v3：被放倒掉自己身上的全部奶酪，撒在原地（和单机 03c714b 一致；以前掉一半）
	var n: int = int(v["carry"])
	v["carry"] = int(v["carry"]) - n
	for i in n:
		var a: float = rng.randf() * TAU
		var to: Vector3 = R.push_out(lay, (v["pos"] as Vector3) + Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.6, 2.2), 0.4)
		_spawn_cheese(v["pos"], to)


# 越吃越胖：a 用肚子撞 b（dir 是 a 指向 b）。a 身上 ≥5 块奶酪、正在走、1 秒冷却
func _fat_bump(a: Dictionary, b: Dictionary, dir: Vector3) -> void:
	if int(a["carry"]) < FAT.BUMP_N or float(a.get("bump_t", -9.0)) > clock - FAT.BUMP_CD:
		return
	if (a.get("vel", Vector3.ZERO) as Vector3).length() < FAT.BUMP_MIN_V or float(b.get("safe", 0.0)) > 0.0:
		return
	a["bump_t"] = clock
	stats["fat_bump"] = int(stats.get("fat_bump", 0)) + 1
	_damage_player(a, b, FAT.BUMP_DMG, FAT.BUMP_KNOCK, dir)


# 越吃越胖：被打中（没被放倒）吐出 1 块奶酪，落在挨打方向后面；每人 1.2 秒最多 1 块
func _fat_spit(v: Dictionary, dir: Vector3) -> void:
	if mode != "cheese" or int(v["carry"]) <= 0 or float(v.get("spit_t", -9.0)) > clock - FAT.SPIT_CD:
		return
	v["spit_t"] = clock
	stats["fat_spit"] = int(stats.get("fat_spit", 0)) + 1
	v["carry"] = int(v["carry"]) - 1
	var d: Vector3 = dir.rotated(Vector3.UP, rng.randf_range(-0.5, 0.5))
	_spawn_cheese(v["pos"], R.push_out(lay, (v["pos"] as Vector3) + d * FAT.SPIT_DIST, 0.4))


# 奶酪争霸 3v3：k = 1 + 0.06 × min(身上奶酪, 10)；其他模式 1
func _carry_k(p: Dictionary) -> float:
	if mode != "cheese":
		return 1.0
	return 1.0 + 0.06 * float(mini(int(p.get("carry", 0)), 10))


# 真人的对手人机（掉线代打的真人座位不算）
func _foe_bot(slot: int) -> bool:
	if mode == "guard" or slot < 0 or slot >= players.size() or not is_ai[slot]:
		return false
	return bool(foe_team[int(players[slot]["team"])])


# 局外英雄等级（存档 [power]，1~11）：1 + 0.08 × (等级 - 1)
func _power_k(p: Dictionary) -> float:
	return 1.0 + 0.08 * float(clampi(int(p.get("power", 1)), 1, 11) - 1)


func _damage_rat(att: Dictionary, r: Dictionary, dmg: float) -> void:
	if not att.is_empty():
		dmg *= _carry_k(att) * _power_k(att)
	r["hp"] = float(r["hp"]) - dmg
	if not att.is_empty():
		_xp(att, dmg * 0.08)
	var dir: Vector3 = Vector3.ZERO if att.is_empty() else (r["pos"] as Vector3) - (att["pos"] as Vector3)
	dir.y = 0.0
	if dir.length() > 0.01:
		r["pos"] = R.push_out(lay, (r["pos"] as Vector3) + dir.normalized() * 0.5, 0.45)
	_ev_all(_ev(W.EV_HIT, [["u8", int(att["slot"]) if not att.is_empty() else 255], ["u8", 1], ["u16", int(r["id"])], ["f", dmg], ["f", maxf(0.0, float(r["hp"]))], ["pos", r["pos"]]]))
	if float(r["hp"]) <= 0.0:
		_rat_die(r, att)


func _rat_die(r: Dictionary, att: Dictionary) -> void:
	rats.erase(r)
	stats["rat_kills"] = int(stats["rat_kills"]) + 1
	_ev_all(_ev(W.EV_RATDIE, [["u16", int(r["id"])], ["pos", r["pos"]]]))
	if mode == "guard":
		gold += 5
	if not att.is_empty() and att.has("ult"):
		att["ult"] = minf(1.0, float(att["ult"]) + R.ULT_PER_HIT)
	for i in int(r["carry"]):
		_spawn_cheese(r["pos"], R.push_out(lay, (r["pos"] as Vector3) + Vector3(rng.randf_range(-1.2, 1.2), 0, rng.randf_range(-1.2, 1.2)), 0.4))


# ---------------- 奶酪争霸 ----------------

func _spawn_cheese(from: Vector3, to: Vector3) -> void:
	cheeses.append({"id": next_id, "pos": to, "from": from, "fly": 0.5})
	next_id += 1


func _cheese_rules() -> void:
	time_left -= R.DT
	pot_t -= R.DT
	var on_floor: int = 0
	for ch in cheeses:
		if float(ch["fly"]) <= 0.0:
			on_floor += 1
	if pot_t <= 0.0:
		pot_t = CHEESE_EVERY
		if on_floor < CHEESE_MAX:
			var pot: Vector2i = lay["pot"]
			for tries in 16:
				var c := Vector2i(pot.x + rng.randi_range(-3, 3), pot.y + rng.randi_range(-2, 2))
				if c.x >= 0 and c.y >= 0 and c.x < int(lay["cols"]) and c.y < int(lay["rows"]) and not (lay["solid"] as Dictionary).has(c):
					_spawn_cheese(R.cell_pos(lay, pot), R.cell_pos(lay, c) + Vector3(rng.randf_range(-0.4, 0.4), 0, rng.randf_range(-0.4, 0.4)))
					break
	for ch in cheeses.duplicate():
		if float(ch["fly"]) > 0.0:
			ch["fly"] = float(ch["fly"]) - R.DT
			continue
		for p in players:
			if float(p["down"]) <= 0.0 and (p["pos"] as Vector3).distance_to(ch["pos"]) < 1.1:
				p["carry"] = int(p["carry"]) + 1
				p["picks"] = int(p.get("picks", 0)) + 1   # 奶酪榜：这局自己捡到几块
				_xp(p, 4.0)
				cheeses.erase(ch)
				stats["picks"] = int(stats["picks"]) + 1
				_ev_all(_ev(W.EV_PICK, [["u8", int(p["slot"])], ["u16", int(ch["id"])]]))
				break
	score = [0, 0]
	for p in players:
		score[int(p["team"])] += int(p["carry"])
	var lead: int = -1
	if score[0] >= CHEESE_WIN and score[0] > score[1]:
		lead = 0
	elif score[1] >= CHEESE_WIN and score[1] > score[0]:
		lead = 1
	if lead != hold_team:
		hold_team = lead
		hold_left = HOLD_TIME
	if hold_team >= 0:
		hold_left -= R.DT
		if hold_left <= 0.0:
			_finish(hold_team)
			return
	# 场边钻出老鼠（和单机一样：越往后越密，最多 5 + 关卡号 只）
	rat_t -= R.DT
	if CHEESE_RATS and rat_t <= 0.0 and rats.size() < 5 + stage:
		rat_t = maxf(2.2, 4.5 - clock * 0.02)
		var ang: float = rng.randf() * TAU
		var rad: float = minf(safe_r - 0.5, 15.0)
		var at: Vector3 = R.push_out(lay, Vector3(cos(ang) * rad, 0, sin(ang) * rad * 0.6), 0.5)
		if not (lay["solid"] as Dictionary).has(R.pos_cell(lay, at)):
			_spawn_rat(at, 60.0 + 8.0 * float(stage), 2.9)
	# 毒雾：3v3 大地图 150 秒内从 30 米收到 11 米，站在雾里每 0.5 秒掉 7 点
	safe_r = lerpf(30.0, 11.0, clampf(clock / 150.0, 0.0, 1.0))
	for p in players:
		if float(p["down"]) <= 0.0 and Vector2(p["pos"].x, p["pos"].z).length() > safe_r:
			p["fog"] = float(p.get("fog", 0.0)) + R.DT
			if float(p["fog"]) >= 0.5:
				p["fog"] = 0.0
				_damage_player({}, p, 7.0, 0.0)
		else:
			p["fog"] = 0.0
	if time_left <= 0.0:
		if score[0] != score[1]:
			_finish(0 if score[0] > score[1] else 1)
		elif not overtime:
			overtime = true
			time_left = OVERTIME
			_ev_all(_ev(W.EV_OVERTIME))
		else:
			_finish(-1)


# ---------------- 足球 ----------------

func _soccer_rules() -> void:
	time_left -= R.DT
	ball_lock = maxf(0.0, ball_lock - R.DT)
	if ball_holder >= 0:
		var hp_: Dictionary = players[ball_holder]
		if float(hp_["down"]) > 0.0:
			# 持球人被击倒：球原地掉，随机方向轻轻弹开
			var a: float = rng.randf() * TAU
			ball_holder = -1
			ball_kicker = -1
			ball_lock = 0.0
			ball_vel = Vector3(cos(a), 0.0, sin(a)) * 2.5
		else:
			# 球在人物身前 1 米；朝北（远离镜头）时再往前最多 0.9 米，和单机一样
			var hy: float = float(hp_["yaw"])
			var hf := Vector3(sin(hy), 0.0, cos(hy))
			ball_pos = (hp_["pos"] as Vector3) + hf * (BALL_HOLD_FWD + 0.9 * maxf(0.0, -hf.z))
			ball_pos.y = 0.0
			ball_vel = Vector3.ZERO
	if ball_holder < 0:
		ball_pos += ball_vel * R.DT
		# 和单机一致（战斗线程 6adc734）：比例阻力 0.8/秒 + 恒定摩擦 3 米/秒²，普通一脚约 12.7 米、大招约 20 米
		var bsp: float = ball_vel.length()
		if bsp > 0.0001:
			ball_vel *= maxf(0.0, bsp - (BALL_DRAG * bsp + BALL_FRICTION) * R.DT) / bsp
	var lim_x: float = R.half_w(lay) - 0.8
	var lim_z: float = R.half_d(lay) - 0.8
	if absf(ball_pos.z) > lim_z:
		ball_pos.z = clampf(ball_pos.z, -lim_z, lim_z)
		ball_vel.z = -ball_vel.z * BALL_BOUNCE
	var scored: int = -1
	if ball_pos.x > lim_x and absf(ball_pos.z) < 2.8:
		scored = 0
	elif ball_pos.x < -lim_x and absf(ball_pos.z) < 2.8:
		scored = 1
	elif absf(ball_pos.x) > lim_x:
		ball_pos.x = clampf(ball_pos.x, -lim_x, lim_x)
		ball_vel.x = -ball_vel.x * BALL_BOUNCE
	# 球碰到实心格（木箱、岛台、台面）弹开，不穿进去（和单机一致，战斗线程 b69f4f0）：
	# 推出半径 0.504，推出方向上的速度分量按 BALL_BOUNCE 反弹
	if ball_holder < 0 and scored < 0:
		var bp1: Vector3 = R.push_out(lay, ball_pos, BALL_R)
		var bn: Vector3 = bp1 - ball_pos
		bn.y = 0.0
		if bn.length() > 0.001:
			bn = bn.normalized()
			var vn: float = ball_vel.dot(bn)
			if vn < 0.0:
				ball_vel -= bn * vn * (1.0 + BALL_BOUNCE)
			ball_pos = bp1
			ball_pos.y = 0.0
	if scored >= 0:
		ball_holder = -1
		ball_kicker = -1
		ball_lock = 0.0
		score[scored] += 1
		stats["goals"] = int(stats["goals"]) + 1
		for p in players:
			if int(p["team"]) == scored:
				_xp(p, 25.0)
		_ev_all(_ev(W.EV_GOAL, [["u8", scored], ["u8", score[0]], ["u8", score[1]]]))
		if score[scored] >= GOALS_WIN or overtime:
			_finish(scored)
			return
		ball_pos = Vector3.ZERO
		ball_vel = Vector3.ZERO
		for p in players:
			p["pos"] = p["home"]
			p["kv"] = Vector3.ZERO
		reset_t = 2.0
		return
	if ball_holder < 0:
		# 球在地上：1.15 米内最近的人拿到（刚踢出 0.2 秒谁都拿不到，踢球的人自己 0.45 秒内拿不到）
		var best: int = -1
		var best_d: float = BALL_GRAB_R
		for p in players:
			if float(p["down"]) > 0.0:
				continue
			if ball_lock > 0.25 or (ball_lock > 0.0 and int(p["slot"]) == ball_kicker):
				continue
			var d: Vector3 = (p["pos"] as Vector3) - ball_pos
			d.y = 0.0
			if d.length() < best_d:
				best_d = d.length()
				best = int(p["slot"])
		if best >= 0:
			ball_holder = best
			ball_vel = Vector3.ZERO
	if time_left <= 0.0:
		if score[0] != score[1]:
			_finish(0 if score[0] > score[1] else 1)
		elif not overtime:
			overtime = true
			time_left = OVERTIME
			_ev_all(_ev(W.EV_OVERTIME))
		else:
			_finish(-1)


# ---------------- 守卫战 ----------------

func _pad_free(i: int) -> bool:
	for t in turrets:
		if int(t["pad"]) == i:
			return false
	return true


func _try_build(p: Dictionary, kind: int) -> void:
	if float(p["down"]) > 0.0 or gold < int(TURRET_COST[kind]):
		return
	var pads: Array = lay["pads"]
	for i in pads.size():
		if _pad_free(i) and (pads[i] as Vector3).distance_to(p["pos"]) < 2.3:
			gold -= int(TURRET_COST[kind])
			turrets.append({"pad": i, "cd": 0.3, "kind": kind, "lv": 1})
			stats["turrets"] = int(stats["turrets"]) + 1
			_ev_all(_ev(W.EV_TURRET, [["u8", i], ["u8", int(p["slot"])], ["u8", kind]]))
			return


func up_cost(t: Dictionary) -> int:
	return 80 * int(t["lv"])


func _try_upgrade(p: Dictionary) -> void:
	if float(p["down"]) > 0.0:
		return
	var pads: Array = lay["pads"]
	for t in turrets:
		if int(t["lv"]) < 3 and (pads[int(t["pad"])] as Vector3).distance_to(p["pos"]) < 2.3 and gold >= up_cost(t):
			gold -= up_cost(t)
			t["lv"] = int(t["lv"]) + 1
			_ev_all(_ev(W.EV_TURRETUP, [["u8", int(t["pad"])], ["u8", int(t["lv"])]]))
			return


# 守卫战老鼠的格子寻路：从奶酪台往外数步数，老鼠每格往步数更小的邻格走（木箱打碎后重算）
func _make_flow() -> void:
	flow.clear()
	var solid: Dictionary = lay["solid"]
	var q: Array = []
	for g in lay["goals"]:
		flow[g] = 0
		q.append(g)
	var cols: int = lay["cols"]
	var rows: int = lay["rows"]
	while not q.is_empty():
		var c: Vector2i = q.pop_front()
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if n.x < 0 or n.y < 0 or n.x >= cols or n.y >= rows or flow.has(n) or (solid.has(n) and not (lay["goals"] as Array).has(n)):
				continue
			flow[n] = int(flow[c]) + 1
			q.append(n)


func _flow_next(c: Vector2i) -> Vector2i:
	var best: Vector2i = c
	var bd: int = int(flow.get(c, 9999))
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var n: Vector2i = c + d
		if flow.has(n) and int(flow[n]) < bd:
			bd = int(flow[n])
			best = n
	return best


func _guard_rules() -> void:
	time_left += R.DT
	var holes: Array = lay["spawns"]
	if to_spawn > 0:
		spawn_t -= R.DT
		if spawn_t <= 0.0:
			spawn_t = maxf(0.45, 1.1 - 0.08 * float(wave)) * 1.25
			for h in holes:
				if to_spawn <= 0:
					break
				to_spawn -= 1
				_spawn_rat(R.cell_pos(lay, h) + Vector3(rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.3, 0.3)),
					(52.0 + 16.0 * float(wave) + 10.0 * float(stage)) * float(gd["hp"]), (2.3 + 0.12 * float(wave)) * float(gd["spd"]))
	elif rats.is_empty():
		if wave >= waves_n:
			_finish(0)
			return
		gap_t -= R.DT
		if gap_t <= 0.0:
			wave += 1
			to_spawn = (4 + wave * 2 + stage / 2) * maxi(1, holes.size())
			spawn_t = 0.3
			gap_t = 4.0
			if wave > 1:
				gold += 30
				for p in players:
					_xp(p, 10.0)
			_ev_all(_ev(W.EV_WAVE, [["u8", wave]]))
	_turrets_step()
	if lives <= 0:
		_finish(1)


func _turrets_step() -> void:
	var pads: Array = lay["pads"]
	for t in turrets:
		t["cd"] = float(t["cd"]) - R.DT
		if float(t["cd"]) > 0.0:
			continue
		var tp: Vector3 = pads[int(t["pad"])]
		var kind: int = int(t["kind"])
		var lvl: int = int(t["lv"])
		var reach: float = float(TURRET_REACH[kind]) + 0.6 * float(lvl - 1)
		var best: Dictionary = {}
		var bd: float = reach
		for r in rats:
			var real_d: float = tp.distance_to(r["pos"])
			if real_d >= reach:
				continue
			var d: float = real_d
			if kind == 1 and float(r.get("slow", 0.0)) > 0.2:
				d += 3.0      # 蜂蜜罐优先挑还没被粘住的
			if kind == 2:
				d = reach - real_d   # 肉丸投石机优先砸射程内离塔最远的
			if d < bd:
				bd = d
				best = r
		if best.is_empty():
			continue
		t["cd"] = float(TURRET_CD[kind]) * pow(0.85, float(lvl - 1))
		var k: float = 1.0 + 0.6 * float(lvl - 1)
		if kind == 0:
			# 扇形喷火：扇形内（加 0.4 米余量，0.8 米内不论方向）所有老鼠吃伤害并着火
			var dir: Vector3 = (best["pos"] as Vector3) - tp
			dir.y = 0.0
			dir = dir.normalized() if dir.length() > 0.01 else Vector3(1, 0, 0)
			_ev_all(_ev(W.EV_SHOT, [["u8", int(t["pad"])], ["u16", int(best["id"])]]))
			for r in rats.duplicate():
				var v: Vector3 = (r["pos"] as Vector3) - tp
				v.y = 0.0
				if v.length() < reach + 0.4 and (v.length() < 0.8 or v.normalized().dot(dir) > cos(CHILI_CONE)):
					r["burn"] = CHILI_BURN
					r["burn_dps"] = maxf(float(r.get("burn_dps", 0.0)), CHILI_BURN_DPS * k)
					_damage_rat({}, r, CHILI_DMG * k)
		else:
			# 高抛：落点按老鼠当前速度提前 0.6 倍飞行时间
			var flight: float = 0.75 if kind == 1 else 0.95
			var vel: Vector3 = ((best["pos"] as Vector3) - (best.get("last_pos", best["pos"]) as Vector3)) / R.DT
			var to: Vector3 = (best["pos"] as Vector3) + Vector3(vel.x, 0, vel.z) * flight * 0.6
			to.y = 0.0
			lobs.append({"kind": kind, "to": to, "t": flight, "mult": k})
			_ev_all(_ev(W.EV_LOB, [["u8", int(t["pad"])], ["u8", kind], ["pos", to], ["f", flight]]))
	for lb in lobs.duplicate():
		lb["t"] = float(lb["t"]) - R.DT
		if float(lb["t"]) > 0.0:
			continue
		lobs.erase(lb)
		var at: Vector3 = lb["to"]
		var k2: float = float(lb["mult"])
		if int(lb["kind"]) == 1:
			for r in rats.duplicate():
				if (r["pos"] as Vector3).distance_to(at) < HONEY_POOL_R:
					r["slow"] = maxf(float(r.get("slow", 0.0)), 0.6)
					_damage_rat({}, r, HONEY_DMG * k2)
			pools.append({"pos": at, "r": HONEY_POOL_R, "t": HONEY_POOL_T, "dps": HONEY_POOL_DPS * k2, "tick": 0.0})
		else:
			for r in rats.duplicate():
				var v2: Vector3 = (r["pos"] as Vector3) - at
				v2.y = 0.0
				if v2.length() < MEAT_BLAST_R:
					var f: float = lerpf(1.0, 0.5, v2.length() / MEAT_BLAST_R)
					var away: Vector3 = v2.normalized() if v2.length() > 0.05 else Vector3(1, 0, 0)
					r["push"] = away * MEAT_PUSH
					_damage_rat({}, r, MEAT_DMG * k2 * f)
	for pl in pools.duplicate():
		pl["t"] = float(pl["t"]) - R.DT
		if float(pl["t"]) <= 0.0:
			pools.erase(pl)
			continue
		pl["tick"] = float(pl["tick"]) - R.DT
		var tick_now: bool = float(pl["tick"]) <= 0.0
		if tick_now:
			pl["tick"] = 0.5
		for r in rats.duplicate():
			if (r["pos"] as Vector3).distance_to(pl["pos"]) < float(pl["r"]):
				r["slow"] = maxf(float(r.get("slow", 0.0)), 0.3)
				if tick_now:
					_damage_rat({}, r, float(pl["dps"]) * 0.5)
	# 着火：每 0.5 秒掉 burn_dps × 0.5
	for r in rats.duplicate():
		if float(r.get("burn", 0.0)) <= 0.0:
			continue
		r["burn"] = float(r["burn"]) - R.DT
		r["burn_tick"] = float(r.get("burn_tick", 0.0)) - R.DT
		if float(r["burn_tick"]) <= 0.0:
			r["burn_tick"] = 0.5
			_damage_rat({}, r, float(r.get("burn_dps", 0.0)) * 0.5)
		if float(r.get("burn", 0.0)) <= 0.0:
			r["burn_dps"] = 0.0


# ---------------- 老鼠 ----------------

func _spawn_rat(at: Vector3, hp: float, speed: float) -> void:
	rats.append({"id": next_id, "pos": at, "home": at, "yaw": 0.0, "hp": hp, "max": hp, "speed": speed, "carry": 0, "stuck": 0.0, "detour": Vector3.ZERO, "bite": 0.0, "slow": 0.0})
	next_id += 1


const RAT_SIGHT: float = 4.5
const RAT_LEASH: float = 7.0
const RAT_BITE_R: float = 1.6
const RAT_BITE_CD: float = 0.9
const RAT_BITE_DMG: float = 7.0
const RAT_CHEW_CD: float = 1.5


func _cheese_center() -> Vector3:
	var gs: Array = lay["goals"]
	if gs.is_empty():
		return Vector3.ZERO
	var c := Vector3.ZERO
	for g in gs:
		c += R.cell_pos(lay, g)
	return c / float(gs.size())


func _rat_at_cheese(pos: Vector3) -> bool:
	var gs: Array = lay["goals"]
	if gs.has(R.pos_cell(lay, pos)):
		return true
	for g in gs:
		if pos.distance_to(R.cell_pos(lay, g)) < float(lay["cell"]) * 1.05:
			return true
	return false


func _rats_step() -> void:
	for r in rats.duplicate():
		r["last_pos"] = r["pos"]
		# 肉丸爆炸把老鼠往外震（和单机一样按 9/秒衰减）
		var pv: Vector3 = r.get("push", Vector3.ZERO)
		if pv.length() > 0.05:
			r["pos"] = R.push_out(lay, (r["pos"] as Vector3) + pv * R.DT, 0.45)
			r["push"] = pv.lerp(Vector3.ZERO, 1.0 - exp(-R.DT * 9.0))
		r["slow"] = maxf(0.0, float(r.get("slow", 0.0)) - R.DT)
		r["bite"] = maxf(0.0, float(r["bite"]) - R.DT)
		var rpos: Vector3 = r["pos"]
		var target: Vector3 = rpos
		if mode == "guard":
			# 和单机 zt_arena._rats 一样（2026-12-10）：4.5 米内看到人就追去咬（追着的人跑出 7 米才放弃），
			# 1.6 米内每 0.9 秒咬 7；看不到人就沿寻路去奶酪台，到了停在台边每 1.5 秒啃一口扣 1，一直啃到被打死
			var c: Vector2i = R.pos_cell(lay, rpos)
			var foe: Dictionary = {}
			var fd: float = RAT_LEASH if bool(r.get("aggro", false)) else RAT_SIGHT
			for p in players:
				if float(p["down"]) <= 0.0 and float(p.get("safe", 0.0)) <= 0.0 and not _hid(p) and rpos.distance_to(p["pos"]) < fd:
					fd = rpos.distance_to(p["pos"])
					foe = p
			r["aggro"] = not foe.is_empty()
			if not foe.is_empty():
				target = foe["pos"]
				if fd < RAT_BITE_R - 0.25:
					target = rpos
					var fv: Vector3 = (foe["pos"] as Vector3) - rpos
					r["yaw"] = lerp_angle(float(r["yaw"]), atan2(fv.x, fv.z), 1.0 - exp(-R.DT * 12.0))
				if fd < RAT_BITE_R and float(r["bite"]) <= 0.0:
					r["bite"] = RAT_BITE_CD
					_damage_player({}, foe, RAT_BITE_DMG, 1.5, (foe["pos"] as Vector3) - rpos)
					_ev_all(_ev(W.EV_RATBITE, [["u16", int(r["id"])], ["u8", 0], ["u16", maxi(0, lives)]]))
			elif _rat_at_cheese(rpos):
				target = rpos
				if float(r["bite"]) <= 0.0:
					r["bite"] = RAT_CHEW_CD
					lives -= 1
					stats["leaks"] = int(stats["leaks"]) + 1
					var cc: Vector3 = _cheese_center()
					r["yaw"] = atan2(cc.x - rpos.x, cc.z - rpos.z)
					_ev_all(_ev(W.EV_RATBITE, [["u16", int(r["id"])], ["u8", 1], ["u16", maxi(0, lives)]]))
			else:
				target = R.cell_pos(lay, _flow_next(c))
		else:
			# 奶酪争霸（和单机一致，战斗线程 f949106）：小怪老鼠“扶弱”——咬奶酪多的那队 16 米内最近的人（领先换了就换），
			# 两队一样多时咬 6 米内谁都行；每 0.9 秒一口 9 点。没目标就叼 12 米内地上的奶酪（最多 2 块），否则往场中间晃
			var lead: int = 0 if score[0] > score[1] else (1 if score[1] > score[0] else -1)
			var prey: Dictionary = {}
			var pd: float = 16.0 if lead >= 0 else 6.0
			for p in players:
				if float(p["down"]) > 0.0 or float(p.get("safe", 0.0)) > 0.0 or _hid(p) or (lead >= 0 and int(p["team"]) != lead):
					continue
				if rpos.distance_to(p["pos"]) < pd:
					pd = rpos.distance_to(p["pos"])
					prey = p
			r["foe_team"] = lead
			if not prey.is_empty():
				target = prey["pos"]
				if pd < RAT_BITE_R and float(r["bite"]) <= 0.0:
					r["bite"] = 0.9
					_damage_player({}, prey, 9.0, 1.5, (prey["pos"] as Vector3) - rpos)
					_ev_all(_ev(W.EV_RATBITE, [["u16", int(r["id"])], ["u8", 0], ["u16", 0]]))
			else:
				target = Vector3.ZERO
				var best: Dictionary = _nearest_cheese(rpos)
				if int(r["carry"]) < 2 and not best.is_empty() and rpos.distance_to(best["pos"]) < 12.0:
					target = best["pos"]
					if rpos.distance_to(best["pos"]) < 0.9:
						cheeses.erase(best)
						r["carry"] = int(r["carry"]) + 1
						_ev_all(_ev(W.EV_RATGRAB, [["u16", int(r["id"])], ["u16", int(best["id"])]]))
				elif rpos.distance_to(target) < 1.5:
					target = rpos
		var dir: Vector3 = target - rpos
		dir.y = 0.0
		if (r["detour"] as Vector3) != Vector3.ZERO:
			dir = r["detour"]
			r["stuck"] = float(r["stuck"]) - R.DT
			if float(r["stuck"]) <= 0.0:
				r["detour"] = Vector3.ZERO
		if dir.length() > 0.05:
			var spd: float = float(r["speed"]) * (0.45 if float(r["slow"]) > 0.0 else 1.0)
			var step_v: Vector3 = dir.normalized() * minf(spd * R.DT, dir.length())
			var np: Vector3 = R.push_out(lay, rpos + step_v, 0.45)
			r["yaw"] = lerp_angle(float(r["yaw"]), atan2(dir.x, dir.z), 1.0 - exp(-R.DT * 12.0))
			if mode != "guard" and np.distance_to(rpos) < step_v.length() * 0.3 and (r["detour"] as Vector3) == Vector3.ZERO:
				r["detour"] = Vector3(-dir.z, 0, dir.x).normalized() * (1.0 if rng.randf() < 0.5 else -1.0)
				r["stuck"] = 0.6
			rpos = np
		# 老鼠之间互相让开（单机 1.05 米）
		for o in rats:
			if not is_same(o, r):
				var gap: Vector3 = rpos - (o["pos"] as Vector3)
				gap.y = 0.0
				if gap.length() < 1.05 and gap.length() > 0.001:
					rpos += gap.normalized() * (1.05 - gap.length()) * 0.65
		r["pos"] = R.push_out(lay, rpos, 0.45)


# ---------------- AI 代打 ----------------

func _bot_input(slot: int) -> Dictionary:
	var me: Dictionary = players[slot]
	var bs: Dictionary = bot_state[slot]
	var pos: Vector3 = me["pos"]
	var target: Vector3 = pos
	var aim_at: Vector3 = Vector3.INF
	var atk: bool = false
	var build: bool = false
	var build_h: bool = false
	var build_m: bool = false
	var upg: bool = false
	var k0: float = 1.0 if away.has(slot) else float(ai_k[int(me["team"]) if mode != "guard" else 0])
	if not bs.has("ps"):
		bs["ps"] = MIND.persona(rng, clampf((k0 - 0.5) / 0.75, 0.0, 1.0))
	var ps: Dictionary = bs["ps"]
	var enemy: Dictionary = _bot_enemy(me, bs)
	_bot_mind(me, bs, enemy)
	var rat: Dictionary = _nearest_rat(pos)
	var fight: bool = false   # 足球：这一步要打人（不是射门）
	var engage: float = -1.0  # 奶酪争霸：敌人进了这个距离才出手（<0 = 用默认 7.5）
	var stew_tap: bool = false # 把对手下锅：去扛旁边的汤圆
	var king_tap: bool = false # 收买鼠王：站在鼠王旁边喂奶酪
	match mode:
		"cheese":
			# 看局势出手（和单机 _cheese_plan 一致，战斗线程 f949106）
			var plan: Dictionary = _cheese_plan(me, enemy)
			target = plan["goal"]
			engage = float(plan["engage"])
			if bool(plan["chase"]) and not enemy.is_empty() and pos.distance_to(enemy["pos"]) < engage:
				target = enemy["pos"]
			if plan.has("prey"):
				enemy = plan["prey"]
			if not rat.is_empty() and pos.distance_to(rat["pos"]) < R.REACH + 0.3:
				aim_at = rat["pos"]
			if rule == "ratking":
				var kp: Dictionary = KING.bot_plan(self, me)
				if not kp.is_empty():
					target = kp["goal"]
					king_tap = bool(kp["tap"])
		"stew":
			var sp: Dictionary = STEW.bot_plan(self, me)
			target = sp["goal"]
			engage = float(sp["engage"])
			if sp.has("prey"):
				enemy = sp["prey"]
			if bool(sp.get("tap", false)):
				stew_tap = true
			if bool(me["carrying"]):
				enemy = {}
		"brew":
			var bp: Dictionary = BREW.bot_plan(self, me)
			target = bp["goal"]
			engage = float(bp["engage"])
			if bool(bp["chase"]) and not enemy.is_empty() and pos.distance_to(enemy["pos"]) < engage:
				target = enemy["pos"]
			if bp.has("prey"):
				enemy = bp["prey"]
		"soccer":
			var goal_x: float = R.half_w(lay) if int(me["team"]) == 0 else -R.half_w(lay)
			var goal: Vector3 = Vector3(goal_x, 0, 0)
			var own_x: float = -goal_x
			if ball_holder == slot:
				# 自己带球：往对方球门带，离门 9 米内或前面有人挡就射门
				target = goal
				var near_foe: bool = not enemy.is_empty() and pos.distance_to(enemy["pos"]) < 2.2
				if pos.distance_to(goal) < 9.0 or (near_foe and rng.randf() < 0.08):
					aim_at = goal
					atk = rng.randf() < 0.3
			elif ball_holder >= 0 and int(players[ball_holder]["team"]) != int(me["team"]):
				# 对方带球：去抢（打倒持球人球就掉）；守门的回门前
				target = players[ball_holder]["pos"]
				if slot % 3 == 2:
					target = Vector3(own_x * 0.82, 0, clampf(ball_pos.z * 0.5, -2.4, 2.4))
			elif ball_holder >= 0:
				# 队友带球：往前插上接应
				target = (players[ball_holder]["pos"] as Vector3) + Vector3(signf(goal_x) * 3.0, 0, 3.0 if slot % 2 == 0 else -3.0)
				if slot % 3 == 2:
					target = Vector3(own_x * 0.6, 0, 0)
			else:
				target = ball_pos
				# 每队一个守门（座位 2 / 5）：球不在自己半场时守在球门前
				if slot % 3 == 2 and signf(ball_pos.x) != signf(own_x):
					target = Vector3(own_x * 0.82, 0, clampf(ball_pos.z * 0.5, -2.4, 2.4))
			if ball_holder != slot:
				# 和单机一致（战斗线程 1a7d9d9，用户说人机只抢球不打人）：没带球时先打 10 米内的对方持球人，
				# 其次打 4.5 米内的对手（球在地上时每队 1 号去追球，不分心）；4 米内就出手（远程刀光 / 近战）
				var foe_c: Dictionary = {}
				var carrier: bool = false
				if ball_holder >= 0 and int(players[ball_holder]["team"]) != int(me["team"]) and pos.distance_to(players[ball_holder]["pos"]) < 10.0:
					foe_c = players[ball_holder]
					carrier = true
				elif not enemy.is_empty() and pos.distance_to(enemy["pos"]) < 4.5 and not (ball_holder < 0 and slot % 3 == 0):
					foe_c = enemy
				if not foe_c.is_empty():
					var fdist: float = pos.distance_to(foe_c["pos"])
					if carrier or fdist < 4.5:
						target = foe_c["pos"]
					if fdist < 4.0:
						aim_at = foe_c["pos"]
						fight = true
		"guard":
			# 座位 0、2 的 AI 负责造炮塔（钱够辣椒炮就造辣椒炮，否则蜂蜜炮），其余追老鼠
			var pads: Array = lay["pads"]
			var want_pad: int = -1
			if gold >= int(TURRET_COST[1]) and turrets.size() < pads.size() and slot % 2 == 0 and (rat.is_empty() or pos.distance_to(rat["pos"]) > 4.0):
				var bdp: float = 999.0
				for i in pads.size():
					if _pad_free(i) and pos.distance_to(pads[i]) < bdp:
						bdp = pos.distance_to(pads[i])
						want_pad = i
			if want_pad >= 0:
				target = pads[want_pad]
				if pos.distance_to(pads[want_pad]) < 2.0:
					# 轮流造三种塔（按炮塔位编号），钱不够就造便宜的
					var pick: int = want_pad % 3
					if gold < int(TURRET_COST[pick]):
						pick = 1
					build = pick == 0
					build_h = pick == 1
					build_m = pick == 2
			elif not rat.is_empty():
				target = rat["pos"]
			for t in turrets:
				if pos.distance_to(pads[int(t["pad"])]) < 2.2 and int(t["lv"]) < 3 and gold >= up_cost(t) + 60:
					upg = true
	# 演员层：残血撤退（贴脸才还手）、没敌人时偶尔停顿
	var fleeing: bool = bool(bs.get("flee", false)) and ball_holder != slot and not bool(me.get("carrying", false))
	if fleeing:
		target = bs.get("flee_goal", target)
		if not enemy.is_empty() and pos.distance_to(enemy["pos"]) > 3.0:
			enemy = {}
			if mode == "soccer":
				aim_at = Vector3.INF
				fight = false
	elif float(bs.get("pz", 0.0)) > 0.0 and (enemy.is_empty() or pos.distance_to(enemy["pos"]) > 9.0) and ball_holder != slot:
		target = pos
	# 远程刀光 9 米：敌人或老鼠进了 7.5 米就出手
	var shoot_r: float = R.REACH + 0.3 if mode == "soccer" else (engage if engage > 0.0 else 7.5)
	if aim_at == Vector3.INF and not enemy.is_empty() and pos.distance_to(enemy["pos"]) < shoot_r:
		aim_at = enemy["pos"]
	if mode == "stew" and (bool(me["carrying"]) or stew_tap):
		aim_at = Vector3.INF
		enemy = {}
	if aim_at == Vector3.INF and mode != "soccer" and not rat.is_empty() and pos.distance_to(rat["pos"]) < shoot_r:
		aim_at = rat["pos"]
	var aim: float = float(me["yaw"])
	# 强度倍数 k：越强出手越勤、瞄得越准、走得越快；掉线代打的真人座位用 1.0
	var k: float = k0
	var react_ok: bool = float(bs.get("react", 0.0)) <= 0.0
	if aim_at != Vector3.INF:
		# 只在打真人时手下留情（对面人机打我方人机照常，否则整局输赢全被人机互打决定）
		var foe: bool = _foe_bot(slot) and not enemy.is_empty() and aim_at == (enemy["pos"] as Vector3) and not controlled_by_ai(int(enemy["slot"]))
		# 演员层：瞄准偏差每次出手才重抽（以前每帧乱抖），准星跟着目标转有一点滞后，像手指在拖
		var e: float = maxf(FOE_AIM if foe else 0.0, maxf(float(ps["aim"]), maxf(0.0, 1.2 - k) * 0.3))
		if not bs.has("ae"):
			bs["ae"] = rng.randf_range(-e, e)
		var want_aim: float = atan2(aim_at.x - pos.x, aim_at.z - pos.z) + float(bs["ae"])
		aim = lerp_angle(float(bs.get("aimv", want_aim)), want_aim, 0.45)
		bs["aimv"] = aim
		var vs_player: bool = not enemy.is_empty() and aim_at == (enemy["pos"] as Vector3)
		if (mode != "soccer" or fight) and (react_ok or not vs_player):
			if foe:
				if float(bs.get("cd", 0.0)) <= 0.0 and rng.randf() < 1.0 - exp(-FOE_RATE * k * R.DT):
					atk = true
					bs["cd"] = MIND.gap(ps, maxf(0.7, FOE_GAP / maxf(0.3, k)), rng.randf(), rng.randf())
			elif float(bs.get("cd", 0.0)) <= 0.0:
				atk = rng.randf() < clampf(0.35 * k, 0.12, 0.5)
				if atk:
					bs["cd"] = MIND.gap(ps, 0.3, rng.randf(), rng.randf())   # 真人连按也有间隔
		if atk:
			bs["ae"] = rng.randf_range(-e, e) * (2.5 if rng.randf() < 0.1 else 1.0)   # 下一发重新抽偏差，偶尔明显打偏
	else:
		bs.erase("aimv")
	bs["cd"] = float(bs.get("cd", 0.0)) - R.DT
	var mv: Vector3 = target - pos
	mv.y = 0.0
	# 卡住就往侧面绕一下
	bs["t"] = float(bs["t"]) - R.DT
	if float(bs["t"]) <= 0.0:
		bs["t"] = 0.5
		if (bs["last"] as Vector3).distance_to(pos) < 0.4 and mv.length() > 1.0:
			bs["dir"] = Vector3(-mv.z, 0, mv.x).normalized() * (1.0 if rng.randf() < 0.5 else -1.0)
			bs["stuck"] = 0.6
		bs["last"] = pos
	bs["stuck"] = float(bs["stuck"]) - R.DT
	# 越吃越胖：胖子（≥6 块）前面 1.6 米是窄门就往侧面绕开，除非目标就在门里
	if mode == "cheese" and int(me["carry"]) >= FAT.DOOR_N and float(bs["stuck"]) <= 0.0 and mv.length() > 0.5:
		R.fat_k(lay, me)
		var doors: Dictionary = lay.get("fat_doors", {})
		var ahead: Vector2i = R.pos_cell(lay, pos + mv.normalized() * 1.6)
		if doors.has(ahead) and not doors.has(R.pos_cell(lay, pos)) and R.pos_cell(lay, target) != ahead:
			var sd := Vector3(-mv.z, 0, mv.x).normalized()
			bs["dir"] = sd if sd.dot(target - pos) >= 0.0 else -sd
			bs["stuck"] = 0.6
	if float(bs["stuck"]) > 0.0:
		mv = bs["dir"]
	if mv.length() < 0.6:
		mv = Vector3.ZERO
	elif mv.length() > 1.0:
		mv = mv.normalized()
	mv *= lerpf(0.86, 1.0, clampf((k - 0.5) / 0.6, 0.0, 1.0))
	# 演员层：打架时左右横移（搓摇杆躲子弹），隔一会儿换方向
	if not fleeing and not enemy.is_empty() and float(ps["juke"]) > 0.0 and float(bs.get("stuck", 0.0)) <= 0.0 and ball_holder != slot:
		var te: Vector3 = (enemy["pos"] as Vector3) - pos
		te.y = 0.0
		if te.length() < 6.5 and te.length() > 0.1:
			bs["jk_t"] = float(bs.get("jk_t", 0.0)) - R.DT
			if float(bs["jk_t"]) <= 0.0:
				bs["jk_t"] = float(ps["juke_t"]) * rng.randf_range(0.7, 1.4)
				bs["jk_s"] = -float(bs.get("jk_s", 1.0)) if rng.randf() < 0.8 else float(bs.get("jk_s", 1.0))
			var side: Vector3 = Vector3(-te.z, 0, te.x).normalized() * float(bs.get("jk_s", 1.0))
			mv = (mv + side * clampf(float(ps["juke"]) * 0.6, 0.0, 1.0)).limit_length(1.0)
	# 打倒人后原地转一圈（真人玩家常搓摇杆转圈得意一下）
	if float(bs.get("spin", 0.0)) > 0.0:
		bs["spin"] = float(bs["spin"]) - R.DT
		var sa: float = (0.5 - float(bs["spin"])) / 0.5 * TAU + float(bs.get("spin0", 0.0))
		mv = Vector3(sin(sa), 0, cos(sa)) * 0.35
		atk = false
	# 摇杆有惯性：方向是拐过去的，不是一帧折返
	var mv_s: Vector3 = (bs.get("mvs", mv) as Vector3).lerp(mv, 0.35)
	bs["mvs"] = mv_s
	mv = mv_s if mv.length() > 0.05 or mv_s.length() > 0.2 else mv
	var ult_ok: bool = aim_at != Vector3.INF and pos.distance_to(aim_at) < R.ULT_RADIUS
	# 大招满了不是立刻放：攒一会儿等时机（ult_hold 秒），附近有两个以上敌人或目标残血就早点放
	if float(me["ult"]) >= 1.0:
		bs["ult_w"] = float(bs.get("ult_w", 0.0)) + R.DT
	else:
		bs["ult_w"] = 0.0
	var ult_go: bool = float(me["ult"]) >= 1.0 and ult_ok and react_ok and (float(bs["ult_w"]) >= float(ps["ult_hold"]) or (not enemy.is_empty() and float(enemy["hp"]) < R.HP_MAX * 0.35) or _enemies_near(me, R.ULT_RADIUS) >= 2)
	var out: Dictionary = {"mx": R.quant_axis(mv.x), "mz": R.quant_axis(mv.z), "aim": R.quant_yaw(aim), "atk": atk, "ult": ult_go, "build": build, "build_h": build_h, "build_m": build_m, "upg": upg, "tap": stew_tap or king_tap, "view": float(tick)}
	if rule == "swap":
		out = SWAP.bot_mod(self, me, out)   # 换身汤：去捡汤、拿着汤找人泼
	return out


# 奶酪争霸人机的打法（照单机 zt_arena._cheese_plan）：返回 {goal, engage(敌人多近才打), chase(要不要追过去), prey(要盯的人，可选)}
func _cheese_plan(me: Dictionary, enemy: Dictionary) -> Dictionary:
	var team: int = int(me["team"])
	var pos: Vector3 = me["pos"]
	var slot: int = int(me["slot"])
	var mine: int = int(score[team])
	if hold_team == team:
		# 自己队凑够 10 块在倒计时：带奶酪最多的（或身上 ≥3 块的）往远离最近敌人的方向躲，其他人护在他和最近敌人之间
		var keeper: Dictionary = _cheese_keeper(team)
		var kp: Vector3 = keeper["pos"] if not keeper.is_empty() else pos
		var near_e: Dictionary = {}
		var nd: float = 1e9
		for p in players:
			if int(p["team"]) != team and float(p["down"]) <= 0.0 and not _hid(p) and kp.distance_to(p["pos"]) < nd:
				nd = kp.distance_to(p["pos"])
				near_e = p
		if is_same(keeper, me) or int(me["carry"]) >= 3:
			# 先找 7 米内、离最近敌人 ≥4 米、在毒圈里的草丛躲进去（和单机一致）
			var hide: Vector3 = Vector3.INF
			var hd0: float = 7.0
			for g in lay.get("grass", []):
				var gp: Vector3 = R.cell_pos(lay, g)
				var gd: float = pos.distance_to(gp)
				if gd < hd0 and Vector2(gp.x, gp.z).length() < safe_r - 1.0 and (near_e.is_empty() or gp.distance_to(near_e["pos"]) >= 4.0):
					hd0 = gd
					hide = gp
			if hide != Vector3.INF:
				return {"goal": hide, "engage": 2.3, "chase": false}
			var away: Vector3 = me["home"]
			if not near_e.is_empty() and nd < 9.0:
				var dv: Vector3 = pos - (near_e["pos"] as Vector3)
				dv.y = 0.0
				if dv.length() > 0.1:
					away = pos + dv.normalized() * 4.0
			var hw: float = R.half_w(lay) - 1.5
			var hd: float = R.half_d(lay) - 1.5
			away = Vector3(clampf(away.x, -hw, hw), 0.0, clampf(away.z, -hd, hd))
			if Vector2(away.x, away.z).length() > safe_r - 1.5:
				away = away.normalized() * maxf(1.0, safe_r - 1.5)   # 别躲进毒雾里
			return {"goal": away, "engage": 2.3, "chase": false}
		if not near_e.is_empty() and nd < 9.0:
			return {"goal": kp + ((near_e["pos"] as Vector3) - kp).normalized() * 2.4, "engage": 5.0, "chase": nd < 5.5, "prey": near_e}
		return {"goal": kp + Vector3(-1.8 if team == 0 else 1.8, 0.0, (float(slot % 3) - 1.0) * 3.0), "engage": 4.0, "chase": false}
	if hold_team == 1 - team:
		# 对方在倒计时：全队去追他们带奶酪最多的人
		var tk: Dictionary = _cheese_keeper(1 - team)
		if not tk.is_empty():
			if _hid(tk):
				# 藏进草里了：去他最后被看到的地方搜
				return {"goal": tk.get("seen_at", tk["pos"]), "engage": 6.0, "chase": true}
			return {"goal": tk["pos"], "engage": 6.0, "chase": false, "prey": tk}
	# 平时：每队 1 号偷偷绕开打架去捡离敌人远的奶酪、只还手；其他人边捡边打。身上奶酪多（≥4）且本队领先（≥6）的也躲着点
	var sneak: bool = slot % 3 == 1 or (int(me["carry"]) >= 4 and mine >= 6)
	var best: Vector3 = me["home"]
	var best_d: float = 30.0 if sneak else 14.0
	for ch in cheeses:
		if float(ch["fly"]) > 0.0:
			continue
		var d: float = pos.distance_to(ch["pos"])
		if sneak:
			for p in players:
				if int(p["team"]) != team and float(p["down"]) <= 0.0 and not _hid(p) and (p["pos"] as Vector3).distance_to(ch["pos"]) < 4.0:
					d += 8.0
		if d < best_d:
			best_d = d
			best = ch["pos"]
	if sneak:
		return {"goal": best, "engage": 2.3, "chase": false}
	return {"goal": best, "engage": 4.0, "chase": true}


func _cheese_keeper(team: int) -> Dictionary:
	var best: Dictionary = {}
	for p in players:
		if int(p["team"]) == team and float(p["down"]) <= 0.0 and (best.is_empty() or int(p["carry"]) > int(best["carry"])):
			best = p
	return best


# ---------- 补位人机"演员"层（2026-12-12 用户：匹配不到真人时人机要像真人，不能一眼被识破；单机 zt_arena 同一套）
# 选目标：残血的看起来更近（会追残血），正在打的不随便换
func _bot_enemy(me: Dictionary, bs: Dictionary) -> Dictionary:
	var best: Dictionary = {}
	var bsc: float = INF
	if mode == "guard":
		return best
	var ps: Dictionary = bs["ps"]
	for p in players:
		if int(p["team"]) == int(me["team"]) or float(p["down"]) > 0.0 or _hid(p) or STEW.is_dump(p):
			continue
		var d: float = (me["pos"] as Vector3).distance_to(p["pos"])
		var sc: float = MIND.target_score(ps, d, float(p["hp"]) / R.HP_MAX, int(bs.get("tgt", -1)) == int(p["slot"]))
		if sc < bsc:
			bsc = sc
			best = p
	return best


func _enemies_near(me: Dictionary, r: float) -> int:
	var n: int = 0
	for p in players:
		if int(p["team"]) != int(me["team"]) and float(p["down"]) <= 0.0 and (me["pos"] as Vector3).distance_to(p["pos"]) < r:
			n += 1
	return n


func _bot_mind(me: Dictionary, bs: Dictionary, enemy: Dictionary) -> void:
	var ps: Dictionary = bs["ps"]
	var pos: Vector3 = me["pos"]
	# 反应时间：7.5 米内出现新目标，要先"看见"一会儿才开火
	bs["react"] = maxf(0.0, float(bs.get("react", 0.0)) - R.DT)
	var near: bool = not enemy.is_empty() and pos.distance_to(enemy["pos"]) < 8.0
	if not near:
		bs["lost"] = float(bs.get("lost", 0.0)) + R.DT
		if float(bs["lost"]) > 1.0:
			bs["tgt"] = -1
	else:
		bs["lost"] = 0.0
		if int(bs.get("tgt", -1)) != int(enemy["slot"]):
			bs["react"] = float(ps["react"]) * rng.randf_range(0.8, 1.3) if int(bs.get("tgt", -1)) < 0 else maxf(float(bs["react"]), float(ps["react"]) * 0.5)
			bs["tgt"] = int(enemy["slot"])
	# 打倒了正在打的人：有机会原地转一圈
	var kos: int = int(me["kos"])
	if kos > int(bs.get("kos", 0)) and rng.randf() < float(ps["flair"]):
		bs["spin"] = 0.5
		bs["spin0"] = float(me["yaw"])
	bs["kos"] = kos
	# 残血撤退：血少、附近有敌人就往后撤（优先钻草），回到 back_hp 再上；守卫战不撤
	var hpf: float = float(me["hp"]) / R.HP_MAX
	if mode == "guard" or float(me["down"]) > 0.0:
		bs["flee"] = false
	elif bool(bs.get("flee", false)):
		if hpf >= float(ps["back_hp"]):
			bs["flee"] = false
		else:
			bs["fre"] = float(bs.get("fre", 0.0)) - R.DT
			if float(bs["fre"]) <= 0.0:
				bs["fre"] = 0.6
				bs["flee_goal"] = _bot_flee_goal(me, enemy)
	elif hpf < float(ps["flee_hp"]) and near and pos.distance_to(enemy["pos"]) < 7.0:
		bs["flee"] = true
		bs["fre"] = 0.6
		bs["flee_goal"] = _bot_flee_goal(me, enemy)
	# 偶尔犹豫：每隔几秒有机会站住 0.3~0.8 秒
	bs["pz"] = float(bs.get("pz", 0.0)) - R.DT
	bs["pzn"] = float(bs.get("pzn", rng.randf_range(2.0, 6.0))) - R.DT
	if float(bs["pzn"]) <= 0.0:
		bs["pzn"] = rng.randf_range(3.0, 7.0)
		if rng.randf() < float(ps["pause"]):
			bs["pz"] = rng.randf_range(0.3, 0.8)


func _bot_flee_goal(me: Dictionary, enemy: Dictionary) -> Vector3:
	var pos: Vector3 = me["pos"]
	var away: Vector3 = me["home"]
	if not enemy.is_empty():
		var dv: Vector3 = pos - (enemy["pos"] as Vector3)
		dv.y = 0.0
		if dv.length() > 0.1:
			away = pos + dv.normalized() * 5.0
	for g in lay.get("grass", []):
		var gp: Vector3 = R.cell_pos(lay, g)
		if gp.distance_to(pos) > 7.0 or Vector2(gp.x, gp.z).length() > safe_r - 1.0:
			continue
		if not enemy.is_empty() and gp.distance_to(enemy["pos"]) < pos.distance_to(enemy["pos"]):
			continue
		away = gp
		break
	var hw: float = R.half_w(lay) - 1.5
	away.x = clampf(away.x, -hw, hw)
	away.y = 0.0
	return away


func _nearest_enemy(me: Dictionary) -> Dictionary:
	var best: Dictionary = {}
	var bd: float = 999.0
	if mode == "guard":
		return best
	for p in players:
		if int(p["team"]) == int(me["team"]) or float(p["down"]) > 0.0 or _hid(p) or STEW.is_dump(p):
			continue
		var d: float = (me["pos"] as Vector3).distance_to(p["pos"])
		if d < bd:
			bd = d
			best = p
	return best


func _nearest_rat(pos: Vector3) -> Dictionary:
	var best: Dictionary = {}
	var bd: float = 999.0
	for r in rats:
		var d: float = pos.distance_to(r["pos"])
		if d < bd:
			bd = d
			best = r
	return best


func _nearest_cheese(pos: Vector3) -> Dictionary:
	var best: Dictionary = {}
	var bd: float = 999.0
	for ch in cheeses:
		if float(ch["fly"]) > 0.0:
			continue
		var d: float = pos.distance_to(ch["pos"])
		if d < bd:
			bd = d
			best = ch
	return best


# ---------------- 结束 ----------------

func _finish(win: int) -> void:
	if phase == PH_END:
		return
	if rule == "swap":
		SWAP.end_all(self)   # 换身汤：结算前全部换回，队伍按原样算
	phase = PH_END
	phase_t = 0.0
	winner = win
	var e: StreamPeerBuffer = _ev_buf(W.EV_END)
	e.put_8(win)
	e.put_16(score[0] if mode != "guard" else maxi(0, lives))
	e.put_16(score[1] if mode != "guard" else wave)
	e.put_u8(players.size())
	for p in players:
		W.put_player(e, p)
	_ev_all(e.data_array)


func board() -> Dictionary:
	var arr: Array = []
	for p in players:
		arr.append({"slot": p["slot"], "kos": p["kos"], "deaths": p["deaths"], "carry": p["carry"], "picks": int(p.get("picks", 0))})
	return {"winner": winner, "score": score.duplicate(), "lives": lives, "wave": wave, "players": arr}


# ---------------- 编码 ----------------

func _ev_buf(kind: int) -> StreamPeerBuffer:
	var b := W.buf()
	b.put_u8(W.T_EVENT)
	b.put_u32(tick)
	b.put_u8(kind)
	return b


func _ev(kind: int, fields: Array = []) -> PackedByteArray:
	var b: StreamPeerBuffer = _ev_buf(kind)
	for f in fields:
		match String(f[0]):
			"u8":
				b.put_u8(int(f[1]))
			"u16":
				b.put_u16(int(f[1]))
			"f":
				b.put_float(float(f[1]))
			"pos":
				W.put_pos(b, f[1])
	return b.data_array


func _ev_all(bytes: PackedByteArray) -> void:
	out_events.append([-1, bytes])


func snapshot_body() -> PackedByteArray:
	var b := W.buf()
	b.put_u8(phase)
	b.put_float(phase_t if phase != PH_PLAY else time_left)
	b.put_float(time_left)
	b.put_8(hold_team)
	b.put_float(hold_left)
	b.put_16(score[0])
	b.put_16(score[1])
	b.put_16(lives)
	b.put_16(wave)
	b.put_16(gold)
	b.put_u8(1 if overtime else 0)
	b.put_float(safe_r)
	b.put_16(lives_max)
	b.put_u8(diff)
	b.put_u8(waves_n)
	b.put_u8(players.size())
	for p in players:
		W.put_player(b, p)
		b.put_u8(1 if controlled_by_ai(int(p["slot"])) else 0)
	b.put_u8(mini(255, rats.size()))
	for i in mini(255, rats.size()):
		var r: Dictionary = rats[i]
		b.put_u16(int(r["id"]))
		W.put_pos(b, r["pos"])
		b.put_u8(posmod(roundi(float(r["yaw"]) / TAU * 256.0), 256))
		b.put_u8(clampi(roundi(float(r["hp"]) / maxf(1.0, float(r["max"])) * 255.0), 0, 255))
		b.put_u8(int(r["carry"]))
	b.put_u8(mini(255, cheeses.size()))
	for i in mini(255, cheeses.size()):
		var ch: Dictionary = cheeses[i]
		b.put_u16(int(ch["id"]))
		W.put_pos(b, ch["pos"])
		W.put_pos(b, ch["from"])
		b.put_u8(clampi(roundi(float(ch["fly"]) * 100.0), 0, 255))
	W.put_pos(b, ball_pos)
	W.put_pos(b, ball_vel)
	b.put_u8(ball_holder if ball_holder >= 0 else 255)
	b.put_u8(turrets.size())
	for t in turrets:
		b.put_u8(int(t["pad"]))
		b.put_u8(int(t["kind"]))
		b.put_u8(int(t["lv"]))
	if rule == "ratking":
		KING.put_snap(self, b)   # 收买鼠王：快照末尾多鼠王的位置、雇主、两队喂数
	if rule == "swap":
		SWAP.put_snap(self, b)   # 换身汤：汤碗、拿汤的人、飞行中的汤、换身中的两人
	return b.data_array
