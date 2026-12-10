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
const VERSION: int = 1
const HZ: float = 15.0

# 每个座位一帧记这些（int16，乘了倍数）：x z 朝向 血量 倒地 出手次数 大招次数 等级 身上奶酪 击倒 被击倒 弹药 大招能量 经验
const SLOT_K: Array = [100.0, 100.0, 1000.0, 10.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 100.0, 1000.0, 10.0]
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
	if not (v is Dictionary) or int((v as Dictionary).get("v", 0)) != VERSION:
		return {}
	return v


# 进回放：把这局开打时的设置（模式、地图、名单、每个人用的模型）放回 Engine meta，再切进战斗场景。
# 战斗场景看到 zt_replay 就不开打，改由 zt_replay_client.gd 按记录摆画面；离开回放时 leave() 清掉这些设置。
static func enter(id: String, at: float = 0.0) -> bool:
	var rp: Dictionary = load_replay(id)
	if rp.is_empty():
		return false
	var meta: Dictionary = rp.get("meta", {})
	var saved: Dictionary = {}
	for k in ["zt_arena_mode", "zt_arena_stage", "zt_guard_diff", "zt_match_names", "zt_match_roster", "zt_hero_json", "zt_net_match", "zt_auto_demo"]:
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
	return true


static func leave() -> void:
	for k in ["zt_replay", "zt_replay_at", "zt_arena_mode", "zt_arena_stage", "zt_guard_diff", "zt_match_names", "zt_match_roster", "zt_hero_json"]:
		if Engine.has_meta(k):
			Engine.remove_meta(k)
	if Engine.has_meta("zt_replay_saved"):
		var saved: Dictionary = Engine.get_meta("zt_replay_saved")
		Engine.remove_meta("zt_replay_saved")
		for k in saved:
			if String(k) != "zt_net_match":   # 打完的联机局不再算“正在联机”
				Engine.set_meta(String(k), saved[k])
