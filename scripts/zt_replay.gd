extends RefCounted
# 战绩记录和对局回放的存取（用户 2026-12-11：“要出个战绩的，战绩记录和那一局的录像回放”）。
#
# 存在哪：手机本机 user://zt_battles/（和荒野乱斗一样只留最近 25 局；删掉游戏或换手机就没了，不上传服务器）。
#   log.json      战绩列表（新的在前），每局一条摘要：模式、胜负、奖杯变化、双方阵容和个人数据、时长
#   <id>.rp       这一局的回放（zstd 压缩），没有回放文件的局只显示战绩
# 回放是什么：不是视频文件。对局时每秒 15 次记下场上每个人/老鼠/奶酪/球/炮塔的位置和状态，再加上命中、击倒、进球
#   这类事件；回放时用同一个战斗场景 zt_arena（同一套地图、人物、特效、HUD）按记录重新摆一遍（见 zt_replay_client.gd）。
#   人机局（单机算）和联机局（服务器算）录法不同、格式相同，见 zt_replay_rec.gd。
# 一局约 3–4 分钟，回放文件大约 0.3–1 MB，25 局合计约 10–25 MB。

const DIR: String = "user://zt_battles/"
const LOG: String = "user://zt_battles/log.json"
const KEEP: int = 25
const VERSION: int = 4   # 3：每个座位多一列状态位；4：再多一列队伍（换身汤换身时队伍互换）、每帧多一份新玩法局面（鼠王、汤碗……）。2、3 的旧回放也能读
const HZ: float = 15.0

# 每个座位一帧记这些（int16，乘了倍数）：x z 朝向 血量 倒地 出手次数 大招次数 等级 身上奶酪 击倒 被击倒 弹药 大招能量 经验 藏在草里 状态位 队伍
# 状态位：新玩法的人物开关（下锅模式的汤圆/被扛/扛人……），哪一位是什么记在回放 meta["fl_keys"]，录制时遇到新的就往后加
const SLOT_K: Array = [100.0, 100.0, 1000.0, 10.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 100.0, 1000.0, 10.0, 1.0, 1.0, 1.0]


# 旧版本回放每个座位的列数不同（2：15 列，3：16 列，4：17 列），解码要用当时的列数
static func slot_k(v: int) -> Array:
	return SLOT_K.slice(0, 15 if v <= 2 else (16 if v == 3 else 17))
# 老鼠：编号 x z 朝向 血量比例 叼着奶酪 进化种类(-1=普通) 看得见
const RAT_K: Array = [1.0, 100.0, 100.0, 1000.0, 1000.0, 1.0, 1.0, 1.0]
# 奶酪：编号 x z 起点x 起点z 还在飞
const CH_K: Array = [1.0, 100.0, 100.0, 100.0, 100.0, 100.0]
# 局面（int32，乘 100）：比分×2、拿着奶酪倒数的队、倒数剩余、比赛时间、毒圈半径、波次、总波次、奶酪台血、上限、金币、阶段、持球座位
const WORLD_KEYS: Array = ["score0", "score1", "hold_team", "hold_left", "time", "safe_r", "wave", "waves_n", "lives", "lives_max", "gold", "phase", "ball_holder"]


static func pack16(vals: Array, k: Array) -> PackedByteArray:
	var n: int = k.size()
	var rows: int = vals.size() / n
	var b := PackedByteArray()
	b.resize(rows * n * 2)
	for i in vals.size():
		var v: int = int(round(float(vals[i]) * float(k[i % n])))
		if i % n == 0 and float(k[0]) == 1.0:
			v = posmod(v, 32768)   # 编号：只要同一局里不撞就行
		b.encode_s16(i * 2, clampi(v, -32768, 32767))
	return b


static func unpack16(b: PackedByteArray, k: Array) -> Array:
	var n: int = k.size()
	var out: Array = []
	var cnt: int = b.size() / 2
	var row: Array = []
	for i in cnt:
		row.append(float(b.decode_s16(i * 2)) / float(k[i % n]))
		if row.size() == n:
			out.append(row)
			row = []
	return out


static func pack_world(w: Dictionary) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(WORLD_KEYS.size() * 4)
	for i in WORLD_KEYS.size():
		b.encode_s32(i * 4, int(round(float(w.get(WORLD_KEYS[i], 0.0)) * 100.0)))
	return b


static func unpack_world(b: PackedByteArray) -> Dictionary:
	var w: Dictionary = {}
	for i in WORLD_KEYS.size():
		if i * 4 + 4 <= b.size():
			w[WORLD_KEYS[i]] = float(b.decode_s32(i * 4)) / 100.0
	return w


# ---------------- 战绩列表 ----------------

static func load_log() -> Array:
	if not FileAccess.file_exists(LOG):
		return []
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(LOG))
	return v if v is Array else []


static func _save_log(list: Array) -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	var f := FileAccess.open(LOG, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(list))


static func replay_path(id: String) -> String:
	return DIR + id + ".rp"


static func has_replay(id: String) -> bool:
	return FileAccess.file_exists(replay_path(id))


# 一局打完：摘要写进战绩列表最前面，回放另存一个文件；超过 25 局把最旧的连同回放一起删掉
static func add(entry: Dictionary, replay: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	var id: String = String(entry.get("id", ""))
	if id == "":
		id = str(int(Time.get_unix_time_from_system() * 1000.0))
		entry["id"] = id
	if not replay.is_empty():
		var f := FileAccess.open_compressed(replay_path(id), FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
		if f != null:
			f.store_var(replay)
			f.close()
	var list: Array = load_log()
	list.push_front(entry)
	while list.size() > KEEP:
		var old: Dictionary = list.pop_back()
		var p: String = replay_path(String(old.get("id", "")))
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
	_save_log(list)


static func load_replay(id: String) -> Dictionary:
	var p: String = replay_path(id)
	if not FileAccess.file_exists(p):
		return {}
	var f := FileAccess.open_compressed(p, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	if f == null:
		return {}
	var v: Variant = f.get_var()
	if not (v is Dictionary) or not (int((v as Dictionary).get("v", 0)) in [2, 3, VERSION]):
		return {}
	return v


# 进回放：把这局开打时的设置（模式、地图、名单、每个人用的模型）放回 Engine meta，再切进战斗场景。
# 战斗场景看到 zt_replay 就不开打，改由 zt_replay_client.gd 按记录摆画面；离开回放时 leave() 清掉这些设置。
# hl >= 0：看高光时刻，从第 hl 段开始（回放界面按 entry["hl"] 一段段跳着放）
static func enter(id: String, at: float = 0.0, hl: int = -1) -> bool:
	var rp: Dictionary = load_replay(id)
	if rp.is_empty():
		return false
	var meta: Dictionary = rp.get("meta", {})
	var saved: Dictionary = {}
	for k in _scene_keys(["zt_guard_diff", "zt_match_names", "zt_match_roster", "zt_hero_json", "zt_net_match", "zt_auto_demo"]):
		if Engine.has_meta(k):
			saved[k] = Engine.get_meta(k)
			Engine.remove_meta(k)
	if not Engine.has_meta("zt_replay_saved"):
		Engine.set_meta("zt_replay_saved", saved)
	var em: Dictionary = meta.get("engine", {})
	for k in em:
		Engine.set_meta(String(k), em[k])
	Engine.set_meta("zt_replay", id)
	Engine.set_meta("zt_replay_at", at)
	if hl >= 0:
		Engine.set_meta("zt_replay_hl", hl)
	elif Engine.has_meta("zt_replay_hl"):
		Engine.remove_meta("zt_replay_hl")
	return true


# 战斗场景开打前读的设置：固定几项 + 所有 zt_arena_ 开头的（模式、地图、玩法规则 zt_arena_rule……新模式加了新设置也会一起存/还原）
static func _scene_keys(extra: Array) -> Array:
	var out: Array = extra.duplicate()
	for k in ["zt_arena_mode", "zt_arena_stage", "zt_arena_rule"]:
		if not out.has(k):
			out.append(k)
	for k2 in Engine.get_meta_list():
		if String(k2).begins_with("zt_arena_") and not out.has(String(k2)):
			out.append(String(k2))
	return out


static func leave() -> void:
	for k in _scene_keys(["zt_replay", "zt_replay_at", "zt_replay_hl", "zt_guard_diff", "zt_match_names", "zt_match_roster", "zt_hero_json"]):
		if Engine.has_meta(k):
			Engine.remove_meta(k)
	if Engine.has_meta("zt_replay_saved"):
		var saved: Dictionary = Engine.get_meta("zt_replay_saved")
		Engine.remove_meta("zt_replay_saved")
		for k in saved:
			if String(k) != "zt_net_match":   # 打完的联机局不再算“正在联机”
				Engine.set_meta(String(k), saved[k])


# ---------------- 高光时刻（用户 2026-12-11：“再搞个高光时刻，自动截取高光时刻的影片”） ----------------
# 从回放记录里自动挑出“我”的精彩片段：打完一局时算一次存进战绩（entry["hl"]），旧战绩没有就看的时候补算。
# 挑法：把我做的事按时间排开，彼此相隔不到 4 秒的算一段（一段最长 10 秒），按分数取最好的最多 5 段，每段前留 3 秒、后留 2 秒：
#   我击倒对手 2 分（2 个=双杀、3 个=三杀）；我进球 4 分（最后持球/踢球的是我）；我方进球 1.5 分；
#   我把对手下锅 4 分、扛起汤圆 0.8 分；我做出一道菜 3 分、往锅里扔料 0.3 分；我喂完 5 秒内鼠王倒戈到我方 2.5 分、喂一次 0.5 分；我泼中换身 2.5 分；我打死老鼠 0.7 分（3 只起叫“清场”）；我捡奶酪 0.35 分；我放大招 0.6 分；赢下这局的最后几秒 1 分。
#   一段满 2 分才算高光（也就是至少一次击倒，或者大招连着打死好几只老鼠这种）。
# 结果是 [{a 开始秒, b 结束秒, p 最精彩那一刻, k 标题原文, n 数量, s 分数}]，按时间先后排。
const HL_GAP: float = 4.0
const HL_SPAN: float = 10.0   # 一段里第一件事到最后一件事最多 10 秒，再长就另起一段（片段控制在 15 秒内）
const HL_PRE: float = 3.0
const HL_POST: float = 2.0
const HL_MAX: int = 5
const HL_TOTAL: float = 45.0
const HL_MIN_SCORE: float = 2.0
const HL_W: Dictionary = {"ko": 2.0, "goal": 4.0, "tgoal": 1.5, "rat": 0.7, "pick": 0.35, "ult": 0.6, "win": 1.0, "cook": 4.0, "lift": 0.8, "dish": 3.0, "feed": 0.5, "buy": 2.5, "swap": 2.5, "ingr": 0.3}


static func highlights(rp: Dictionary) -> Array:
	var meta: Dictionary = rp.get("meta", {})
	var info: Dictionary = meta.get("info", {})
	var entry: Dictionary = rp.get("entry", {})
	var frames: Array = rp.get("frames", [])
	var events: Array = rp.get("events", [])
	if frames.size() < 3:
		return []
	var me: int = int(info.get("slot", 0))
	var mode: String = String(info.get("mode", entry.get("mode", "")))
	var my_team: int = 0 if (mode == "guard" or me < 3) else 1
	var t_end: float = float(frames[frames.size() - 1][0])
	var c: Array = []   # [秒, 种类]
	# 我放大招：每 4 帧看一次自己那行的大招次数有没有变多
	var ult0: int = -1
	var fi: int = 0
	while fi < frames.size():
		var rows: Array = unpack16(frames[fi][2], slot_k(int(rp.get("v", VERSION))))
		if me < rows.size() and int(rows[me][4]) >= 0:
			var u: int = int(rows[me][6])
			if ult0 >= 0 and u > ult0:
				c.append([float(frames[fi][0]), "ult"])
			ult0 = u
		fi += 4
	# 事件
	var rat_hit: Dictionary = {}   # 老鼠编号 -> 我最后一次打它的时间
	var last_touch: int = -1       # 足球：最后踢球的人
	var fed_t: float = -99.0       # 收买鼠王：我上次喂鼠王的时间
	for e in events:
		var et: float = float(e[0])
		var k: int = int(e[1])
		var d: Dictionary = e[2] if e[2] is Dictionary else {}
		match k:
			2:   # 击倒
				if int(d.get("by", -1)) == me and int(d.get("slot", -1)) != me:
					c.append([et, "ko"])
			1:   # 命中
				if bool(d.get("rat", false)) and int(d.get("by", -1)) == me:
					rat_hit[int(d.get("id", -1))] = et
			10:  # 老鼠被打死
				var rid: int = int(d.get("id", -1))
				if rat_hit.has(rid) and et - float(rat_hit[rid]) <= 1.5:
					c.append([et, "rat"])
			9:   # 捡奶酪
				if int(d.get("slot", -1)) == me:
					c.append([et, "pick"])
			8:   # 踢球
				last_touch = int(d.get("slot", -1))
			28:  # 大锅换规则：1 = 扔食材进锅，2 = 做出一道菜（slot 是最后放料的人）
				if int(d.get("slot", -1)) == me:
					if int(d.get("k", -1)) == 2:
						c.append([et, "dish"])
					elif int(d.get("k", -1)) == 1:
						c.append([et, "ingr"])
			27:  # 收买鼠王：0 = 喂（a 座位），1 = 鼠王倒戈到 a 这队
				if int(d.get("k", -1)) == 0 and int(d.get("a", -1)) == me:
					c.append([et, "feed"])
					fed_t = et
				elif int(d.get("k", -1)) == 1 and int(d.get("a", -1)) == my_team and et - fed_t <= 5.0:
					c.append([et, "buy"])
			29:  # 换身汤：1 = 换身开始（a 是泼汤的人）
				if int(d.get("k", -1)) == 1 and int(d.get("a", -1)) == me:
					c.append([et, "swap"])
			26:  # 把对手下锅：1 = 扛起来，4 = 下锅（a 是扛人的人）
				if int(d.get("a", -1)) == me:
					if int(d.get("k", -1)) == 4:
						c.append([et, "cook"])
					elif int(d.get("k", -1)) == 1:
						c.append([et, "lift"])
			11:  # 进球
				if int(d.get("team", -1)) == my_team:
					var who: int = _holder_before(frames, et)
					if who < 0:
						who = last_touch
					c.append([et, "goal" if who == me else "tgoal"])
				last_touch = -1
	if bool(entry.get("win", false)):
		c.append([maxf(0.0, t_end - 1.0), "win"])
	if c.is_empty():
		return []
	c.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) < float(y[0]))
	# 分段
	var segs: Array = []
	var cur: Array = [c[0]]
	for i in range(1, c.size()):
		if float(c[i][0]) - float(cur[cur.size() - 1][0]) <= HL_GAP and float(c[i][0]) - float(cur[0][0]) <= HL_SPAN:
			cur.append(c[i])
		else:
			segs.append(cur)
			cur = [c[i]]
	segs.append(cur)
	var out: Array = []
	for sg in segs:
		var n: Dictionary = {}
		var s: float = 0.0
		var peak: float = float(sg[0][0])
		var best_w: float = -1.0
		for x in sg:
			var kd: String = String(x[1])
			n[kd] = int(n.get(kd, 0)) + 1
			s += float(HL_W[kd])
			if float(HL_W[kd]) > best_w:
				best_w = float(HL_W[kd])
				peak = float(x[0])
		if s < HL_MIN_SCORE:
			continue
		var t0: float = float(sg[0][0])
		var t1: float = float(sg[sg.size() - 1][0])
		var a: float = maxf(0.0, t0 - HL_PRE)
		var b: float = minf(t_end, t1 + HL_POST)
		if b - a > 15.0:   # 太长的只留结尾那段（离最精彩那一下最近的 13 秒）
			a = maxf(a, minf(peak, t1) - 11.0)
			b = minf(b, a + 15.0)
		var title: Array = _hl_title(n)
		out.append({"a": snappedf(a, 0.01), "b": snappedf(b, 0.01), "p": snappedf(peak, 0.01), "k": title[0], "n": title[1], "s": snappedf(s, 0.01)})
	out.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return float(x["s"]) > float(y["s"]))
	# 最多 5 段，合计不超过 45 秒（分高的先留）
	var keep: Array = []
	var total: float = 0.0
	for h in out:
		var ln: float = float(h["b"]) - float(h["a"])
		if keep.size() >= HL_MAX or (not keep.is_empty() and total + ln > HL_TOTAL):
			continue
		keep.append(h)
		total += ln
	out = keep
	out.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return float(x["a"]) < float(y["a"]))
	# 相邻两段前后留的时间叠在一起时，后一段从前一段结尾接着放（不合并，免得变成一大段）
	var merged: Array = []
	for h in out:
		if not merged.is_empty():
			h["a"] = maxf(float(h["a"]), float(merged[merged.size() - 1]["b"]))
		if float(h["b"]) - float(h["a"]) >= 2.0:
			merged.append(h)
	return merged


# 进球前最后一个持球的人（足球快照里的 ball_holder）
static func _holder_before(frames: Array, et: float) -> int:
	var i: int = frames.size() - 1
	while i > 0 and float(frames[i][0]) > et:
		i -= 1
	var stop: int = maxi(0, i - int(HZ * 3.0))
	while i >= stop:
		var h: int = int(unpack_world(frames[i][1]).get("ball_holder", -1))
		if h >= 0:
			return h
		i -= 1
	return -1


# 段落标题：用原文（界面上再翻译），n 是数字（模板里的 %d）
static func _hl_title(n: Dictionary) -> Array:
	if int(n.get("dish", 0)) >= 2:
		return ["连出 %d 道菜", int(n["dish"])]
	if int(n.get("dish", 0)) == 1:
		return ["做出一道菜", 0]
	if int(n.get("buy", 0)) > 0:
		return ["收买了鼠王", 0]
	if int(n.get("swap", 0)) > 0:
		return ["泼中换身", 0]
	if int(n.get("cook", 0)) >= 2:
		return ["连下 %d 锅", int(n["cook"])]
	if int(n.get("cook", 0)) == 1:
		return ["把对手下锅", 0]
	if int(n.get("goal", 0)) > 0:
		return ["精彩进球", 0]
	var ko: int = int(n.get("ko", 0))
	if ko >= 3:
		return ["三杀", 0]
	if ko == 2:
		return ["双杀", 0]
	var rat: int = int(n.get("rat", 0))
	if rat >= 3:
		return ["清场 %d 只老鼠", rat]
	if ko == 1:
		return ["漂亮击倒", 0]
	var pick: int = int(n.get("pick", 0))
	if pick >= 3:
		return ["连捡 %d 块奶酪", pick]
	if int(n.get("tgoal", 0)) > 0:
		return ["我方进球", 0]
	if int(n.get("ult", 0)) > 0:
		return ["大招时刻", 0]
	return ["精彩时刻", 0]


# 战绩条目的高光：有就直接用，旧战绩没算过就读回放补算并写回战绩列表
static func hl_of(entry: Dictionary) -> Array:
	if entry.has("hl"):
		return entry["hl"]
	var id: String = String(entry.get("id", ""))
	var rp: Dictionary = load_replay(id)
	var hl: Array = highlights(rp) if not rp.is_empty() else []
	entry["hl"] = hl
	var list: Array = load_log()
	for e in list:
		if String((e as Dictionary).get("id", "")) == id:
			(e as Dictionary)["hl"] = hl
	_save_log(list)
	return hl


# 按编号找这局的高光（以战绩列表里的为准；列表里没有这局就直接从回放算）
static func hl_for_id(id: String, rp_entry: Dictionary = {}) -> Array:
	for e in load_log():
		if String((e as Dictionary).get("id", "")) == id:
			return hl_of(e)
	if rp_entry.has("hl"):
		return rp_entry["hl"]
	var rp: Dictionary = load_replay(id)
	return highlights(rp) if not rp.is_empty() else []
