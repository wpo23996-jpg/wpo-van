extends RefCounted
# 3v3 联机：网络收发 + 弱网模拟器。
# 真实网络用 Godot 自带的 ENet（UDP）。弱网模拟器只在测试时打开：把发出和收到的包都按设定的延迟、抖动、丢包压一遍，
# “必达”的包只加延迟不丢、保持顺序；“快速”的包会被延迟、乱序、丢掉，和真实手机网络一样。

const T_INPUT: int = 1
const T_SNAP: int = 4
const T_EVENT: int = 5
const T_PING: int = 6
const T_PONG: int = 7
# 大厅（全部走“必达”）
const T_QUEUE: int = 10      # 手机 -> 服务器：排队（模式、名字、重连令牌）
const T_LOBBY: int = 11      # 服务器 -> 手机：已找到几个人
const T_MATCHED: int = 12    # 服务器 -> 手机：匹配成功（对局号、模式、地图、座位、令牌、名单）
const T_CANCEL: int = 13     # 手机 -> 服务器：取消排队
const T_READY: int = 14      # 手机 -> 服务器：战斗场景加载完了
const T_GONE: int = 15       # 服务器 -> 手机：令牌对应的对局已经结束
# 组队（队伍码，照组队乱斗手游的“队伍代码”：队长开队，把 6 位码发给好友，好友输入码进队，队长点开始一起排）
const T_PARTY: int = 16      # 手机 -> 服务器：0 开队 / 1 进队（码）/ 2 退队 / 3 队长改模式
const T_PARTYINFO: int = 17  # 服务器 -> 手机：队伍码、模式、难度、成员（名字、是否队长、是不是自己）
const T_PARTYERR: int = 18   # 服务器 -> 手机：进队失败的原因
const T_PROFILE: int = 19    # 手机 -> 服务器（版本 5 起）：版本、局外英雄等级、英雄打法 kit（排队前、进队后、换英雄时发；队员也靠它报自己的英雄）

# 协议版本（版本防呆）：手机在排队 T_QUEUE 和开队/进队 T_PARTY 的末尾带一个字节 PROTO；
# 313d19f 及更早的旧包不带 = 1。服务器发现某人版本不够玩所选模式，就取消这次排队并提示更新。
# 规则：协议只做加法（新字节只往末尾加，旧的不改不删）；加了新模式就把 PROTO 加 1，并在 MODE_VER 写上它要的最低版本。
# 3 = 加了 brew（大锅换规则）；4 = 加了 ratking（收买鼠王）
# 5 = 按英雄区分攻击（T_PROFILE、MATCHED 末尾服务器版本 + 每个座位的 kit、EV_HLOB、操作末尾多 1 字节投掷距离 aimk）
const PROTO: int = 6   # 6 = 加了 swap（换身汤）
const MIN_VER: int = 1                      # 服务器还接受的最低版本：低于它连匹配和组队都不让，提示「请更新游戏」
const MODE_VER: Dictionary = {"stew": 2, "brew": 3, "ratking": 4, "swap": 6}    # 模式 -> 最低版本；没写的模式（cheese / soccer / guard）= 1，旧包也能玩

const EV_HIT: int = 1
const EV_KO: int = 2
const EV_ATK: int = 3
const EV_END: int = 4
const EV_START: int = 5
const EV_SWING: int = 6
const EV_CRATE: int = 7
const EV_KICK: int = 8
const EV_PICK: int = 9
const EV_RATDIE: int = 10
const EV_GOAL: int = 11
const EV_OVERTIME: int = 12
const EV_TURRET: int = 13
const EV_SHOT: int = 14
const EV_WAVE: int = 15
const EV_LEAK: int = 16
const EV_RATGONE: int = 17
const EV_RATGRAB: int = 18
const EV_AWAY: int = 19     # 某个座位掉线（AI 代打）/ 回来了
const EV_BOLT: int = 20     # 飞出一道远程刀光（编号、起点、朝向、队伍、出手座位）
const EV_BOLTEND: int = 21  # 刀光结束（打中或飞到头）
const EV_LEVEL: int = 22    # 某人升级
const EV_TURRETUP: int = 23 # 炮塔升级
const EV_RATBITE: int = 25   # 守卫战老鼠咬了一口（编号、0=咬人 1=啃奶酪台、剩余奶酪血）
const EV_HLOB: int = 40      # 英雄投掷（版本 5；27–29 已被新玩法占用）：座位、起点、落点、飞行时间；落地伤害服务器算，走 EV_HIT
const EV_STEW: int = 26      # 把对手下锅：kind(0 变汤圆 1 扛起 2 挣脱 3 掉下 4 下锅 5 复活)、座位 a、座位 b(255=无)、位置
const EV_KING: int = 27      # 收买鼠王：kind(0 喂 a=座位 b=队伍；1 倒戈 a=新雇主 b=原雇主(255=没人)；2 咬人 a=被咬座位)
const EV_SWAP: int = 29      # 换身汤：k(0 泼出 a=座位 b=方向/256；1 换身开始 a b；2 换回 a b；3 没泼中 a；4 捡到 a)，255 = 没有
const EV_BREW: int = 28      # 大锅换规则（按约定占 28；27=鼠王 29=换身汤）：格式见 scripts/pvp/zt_brew_k.gd（read_ev）
const EV_LOB: int = 24       # 蜂蜜罐/肉丸投石机抛出一发（炮塔位、种类、落点、飞行时间）；落地效果由服务器结算

var mp: SceneMultiplayer
var lag_ms: float = 0.0       # 往返延迟（每个方向一半）
var jitter_ms: float = 0.0    # 每个方向 ±
var loss: float = 0.0         # 每个方向的丢包率（只丢“快速”包）
var rng := RandomNumberGenerator.new()
var out_q: Array = []
var in_q: Array = []
var last_rel_out: float = 0.0
var last_rel_in: float = 0.0
var inbox: Array = []          # [from_id, PackedByteArray]
var sent_bytes: int = 0
var recv_bytes: int = 0
var dropped: int = 0


func _init(m: SceneMultiplayer, seed_v: int) -> void:
	mp = m
	rng.seed = seed_v
	mp.peer_packet.connect(_on_packet)


func simulating() -> bool:
	return lag_ms > 0.0 or jitter_ms > 0.0 or loss > 0.0


static func now() -> float:
	return float(Time.get_ticks_usec()) / 1000000.0


func _delay(reliable: bool, last: float) -> float:
	var t: float = now() + (lag_ms * 0.5 + rng.randf_range(-jitter_ms, jitter_ms)) / 1000.0
	if reliable:
		t = maxf(t, last)
	return t


func send(to: int, bytes: PackedByteArray, reliable: bool) -> void:
	sent_bytes += bytes.size()
	if not simulating():
		_raw_send(to, bytes, reliable)
		return
	if not reliable and rng.randf() < loss:
		dropped += 1
		return
	var t: float = _delay(reliable, last_rel_out)
	if reliable:
		last_rel_out = t
	out_q.append([t, to, bytes, reliable])


func _raw_send(to: int, bytes: PackedByteArray, reliable: bool) -> void:
	if to > 1 and not mp.get_peers().has(to):
		return   # 对方已经断开（服务器收尾时）
	mp.send_bytes(bytes, to, MultiplayerPeer.TRANSFER_MODE_RELIABLE if reliable else MultiplayerPeer.TRANSFER_MODE_UNRELIABLE, 0)


func _on_packet(from: int, bytes: PackedByteArray) -> void:
	recv_bytes += bytes.size()
	var reliable: bool = bytes.size() > 0 and (bytes[0] == T_EVENT or bytes[0] >= T_QUEUE)
	if not simulating():
		inbox.append([from, bytes])
		return
	if not reliable and rng.randf() < loss:
		dropped += 1
		return
	var t: float = _delay(reliable, last_rel_in)
	if reliable:
		last_rel_in = t
	in_q.append([t, from, bytes])


# 每帧调用：把到点的包真正发出 / 交给上层
func pump() -> Array:
	var t: float = now()
	if not out_q.is_empty():
		var keep: Array = []
		for e in out_q:
			if float(e[0]) <= t:
				_raw_send(int(e[1]), e[2], bool(e[3]))
			else:
				keep.append(e)
		out_q = keep
	if not in_q.is_empty():
		var keep2: Array = []
		var ready: Array = []
		for e in in_q:
			if float(e[0]) <= t:
				ready.append(e)
			else:
				keep2.append(e)
		in_q = keep2
		ready.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
		for e in ready:
			inbox.append([e[1], e[2]])
	var got: Array = inbox
	inbox = []
	return got


# ---------- 编码 ----------

static func buf() -> StreamPeerBuffer:
	var b := StreamPeerBuffer.new()
	b.big_endian = false
	return b


static func rd(bytes: PackedByteArray) -> StreamPeerBuffer:
	var b := StreamPeerBuffer.new()
	b.big_endian = false
	b.data_array = bytes
	return b


# ---------------- 英雄打法 kit（版本 5） ----------------
# style 0 = 近战（主厨：扇形 + 刀光）、1 = 远程直线弹、2 = 投掷（高抛、落地范围伤害）。数字照单机 hero.json / 捏角色的 projectile
const KIT_DMG_MAX: float = 32.0   # 远程和投掷的单发伤害上限：永远低于近战 34（用户：近战伤害始终比远程高）


static func default_kit() -> Dictionary:
	return {"style": 0}


# 从 hero.json（或捏角色 make_def 的结果）得出 kit；没有远程弹道模型的都算近战
static func kit_from_def(def: Dictionary) -> Dictionary:
	var pj: Dictionary = def.get("projectile", {})
	var mdl: String = String(pj.get("model", ""))
	if pj.is_empty() or mdl == "" or not ResourceLoader.exists(mdl):
		return default_kit()
	return {"style": 2 if bool(pj.get("lob", false)) else 1, "range": float(pj.get("range", 7.0)), "speed": float(pj.get("speed", 13.0)),
		"dmg": float(pj.get("dmg", 26.0)), "blast": float(pj.get("blast", 1.8)), "flight": float(pj.get("flight", 0.8)), "apex": float(pj.get("apex", 3.6)),
		"size": float(pj.get("size_m", 0.6)), "model": mdl}


# 服务器用：手机报上来的数字卡在合理范围里（防改包把射程、伤害改大）
static func clamp_kit(k: Dictionary) -> Dictionary:
	var st: int = int(k.get("style", 0))
	if st != 1 and st != 2:
		return default_kit()
	return {"style": st, "range": clampf(float(k.get("range", 7.0)), 3.0, 9.0), "speed": clampf(float(k.get("speed", 13.0)), 8.0, 22.0),
		"dmg": clampf(float(k.get("dmg", 26.0)), 5.0, KIT_DMG_MAX), "blast": clampf(float(k.get("blast", 1.8)), 0.8, 2.4),
		"flight": clampf(float(k.get("flight", 0.8)), 0.5, 1.0), "apex": clampf(float(k.get("apex", 3.6)), 1.5, 5.0),
		"size": clampf(float(k.get("size", 0.6)), 0.2, 1.2), "model": String(k.get("model", "")).left(120)}


# 补位人机的英雄（幽灵补位：和玩家能选的一样）。kit 照 assets/zt/heroes/<id>/hero.json 的 projectile（服务器读不到资源，抄在这里；改了 hero.json 要同步）
const AI_HEROES: Array = [
	{"hero": "", "kit": {"style": 0}},
	{"hero": "wine_cannon", "kit": {"style": 2, "range": 7.0, "speed": 13.0, "dmg": 26.0, "blast": 1.9, "flight": 0.8, "apex": 3.6, "size": 0.9,
		"model": "res://assets/zt/heroes/wine_cannon/bottle.glb"}},
]


static func put_kit(b: StreamPeerBuffer, k: Dictionary) -> void:
	b.put_u8(int(k.get("style", 0)))
	b.put_u8(clampi(roundi(float(k.get("range", 7.0)) * 10.0), 0, 255))
	b.put_u8(clampi(roundi(float(k.get("speed", 13.0))), 0, 255))
	b.put_u8(clampi(roundi(float(k.get("dmg", 26.0))), 0, 255))
	b.put_u8(clampi(roundi(float(k.get("blast", 1.8)) * 10.0), 0, 255))
	b.put_u8(clampi(roundi(float(k.get("flight", 0.8)) * 100.0), 0, 255))
	b.put_u8(clampi(roundi(float(k.get("apex", 3.6)) * 10.0), 0, 255))
	b.put_u8(clampi(roundi(float(k.get("size", 0.6)) * 100.0), 0, 255))
	put_str(b, String(k.get("model", "")))


static func get_kit(b: StreamPeerBuffer) -> Dictionary:
	var st: int = b.get_u8()
	var k: Dictionary = {"style": st, "range": float(b.get_u8()) / 10.0, "speed": float(b.get_u8()), "dmg": float(b.get_u8()),
		"blast": float(b.get_u8()) / 10.0, "flight": float(b.get_u8()) / 100.0, "apex": float(b.get_u8()) / 10.0, "size": float(b.get_u8()) / 100.0}
	k["model"] = get_str(b)
	return k if st == 1 or st == 2 else default_kit()


# ext = 双方都是版本 5 起：每条操作末尾多 1 字节 aimk（投掷时摇杆推多远：0 = 点一下自动瞄，1~100 = 0.01~1.0）
static func put_input(b: StreamPeerBuffer, inp: Dictionary, ext: bool = false) -> void:
	b.put_u32(int(inp["seq"]))
	b.put_8(roundi(float(inp["mx"]) * 100.0))
	b.put_8(roundi(float(inp["mz"]) * 100.0))
	b.put_u16(posmod(roundi(float(inp["aim"]) / TAU * 4096.0), 4096))
	b.put_u8((1 if bool(inp.get("atk", false)) else 0) | (2 if bool(inp.get("ult", false)) else 0) | (4 if bool(inp.get("build", false)) else 0)
		| (8 if bool(inp.get("build_h", false)) else 0) | (16 if bool(inp.get("upg", false)) else 0) | (32 if bool(inp.get("build_m", false)) else 0)
		| (64 if bool(inp.get("tap", false)) else 0))
	b.put_float(float(inp["view"]))
	if ext:
		var ak: float = float(inp.get("aimk", -1.0))
		b.put_u8(clampi(roundi(ak * 100.0), 1, 100) if ak > 0.0 else 0)


static func get_input(b: StreamPeerBuffer, ext: bool = false) -> Dictionary:
	var seq: int = b.get_u32()
	var mx: float = float(b.get_8()) / 100.0
	var mz: float = float(b.get_8()) / 100.0
	var aim: float = float(b.get_u16()) / 4096.0 * TAU
	var fl: int = b.get_u8()
	var view: float = b.get_float()
	var aimk: float = -1.0
	if ext:
		var ab: int = b.get_u8()
		aimk = float(ab) / 100.0 if ab > 0 else -1.0
	return {"seq": seq, "mx": mx, "mz": mz, "aim": aim, "atk": (fl & 1) != 0, "ult": (fl & 2) != 0, "build": (fl & 4) != 0, "build_h": (fl & 8) != 0, "upg": (fl & 16) != 0, "build_m": (fl & 32) != 0, "tap": (fl & 64) != 0, "view": view, "aimk": aimk}


static func put_pos(b: StreamPeerBuffer, p: Vector3) -> void:
	b.put_16(clampi(roundi(p.x * 100.0), -32767, 32767))
	b.put_16(clampi(roundi(p.z * 100.0), -32767, 32767))


static func get_pos(b: StreamPeerBuffer) -> Vector3:
	var x: float = float(b.get_16()) / 100.0
	var z: float = float(b.get_16()) / 100.0
	return Vector3(x, 0, z)


# 长文本（最多 2000 字节，2 字节长度）：捏角色零件 JSON 用
static func put_lstr(b: StreamPeerBuffer, s: String) -> void:
	var u: PackedByteArray = s.to_utf8_buffer()
	var n: int = mini(2000, u.size())
	b.put_u16(n)
	b.put_data(u.slice(0, n))


static func get_lstr(b: StreamPeerBuffer) -> String:
	var n: int = b.get_u16()
	var r: Array = b.get_data(n)
	return (r[1] as PackedByteArray).get_string_from_utf8() if int(r[0]) == OK else ""


static func put_str(b: StreamPeerBuffer, s: String) -> void:
	var u: PackedByteArray = s.to_utf8_buffer()
	b.put_u8(mini(255, u.size()))
	b.put_data(u.slice(0, mini(255, u.size())))


static func get_str(b: StreamPeerBuffer) -> String:
	var n: int = b.get_u8()
	var r: Array = b.get_data(n)
	return (r[1] as PackedByteArray).get_string_from_utf8()


static func put_player(b: StreamPeerBuffer, p: Dictionary) -> void:
	b.put_u8(int(p["slot"]))
	b.put_u8(int(p["team"]))
	var pos: Vector3 = p["pos"]
	var kv: Vector3 = p["kv"]
	var home: Vector3 = p["home"]
	b.put_float(pos.x)
	b.put_float(pos.z)
	b.put_float(home.x)
	b.put_float(home.z)
	b.put_float(kv.x)
	b.put_float(kv.z)
	b.put_u16(posmod(roundi(float(p["yaw"]) / TAU * 4096.0), 4096))
	b.put_float(float(p["hp"]))
	b.put_float(float(p["ammo"]))
	b.put_float(float(p["cd"]))
	b.put_float(float(p["down"]))
	b.put_u16(int(p["atk_n"]) & 0xffff)
	b.put_u8(int(p["kos"]))
	b.put_u8(int(p["deaths"]))
	# 第 0 位 = 在走动；第 1 位 = 在草丛里隐身（58b655f 起；旧手机只看是不是 1，隐身时会当成没在走，不影响别的）
	# 第 2/3/4 位：把对手下锅模式的汤圆 / 被扛着 / 正扛着人（其他模式都是 0）
	b.put_u8((1 if bool(p["moving"]) else 0) | (2 if bool(p.get("hid", false)) else 0)
		| (4 if float(p.get("dump", 0.0)) > 0.0 else 0) | (8 if int(p.get("cb", -1)) >= 0 else 0) | (16 if bool(p.get("carrying", false)) else 0))
	b.put_float(float(p["ult"]))
	b.put_u16(int(p["ult_n"]) & 0xffff)
	# 奶酪数；把对手下锅模式没有奶酪，被扛着的人这一格改放挣扎次数（第五人格式挣扎条，别人也看得到）
	b.put_u8(mini(255, int(p["carry"])) if int(p.get("cb", -1)) < 0 else mini(255, int(float(p.get("esc", 0.0)))))
	var vel: Vector3 = p.get("vel", Vector3.ZERO)
	b.put_float(vel.x)
	b.put_float(vel.z)
	b.put_u8(int(p.get("lv", 1)))
	b.put_u8(clampi(roundi(float(p.get("xp", 0.0))), 0, 255))


static func get_player(b: StreamPeerBuffer) -> Dictionary:
	var slot: int = b.get_u8()
	var team: int = b.get_u8()
	var x: float = b.get_float()
	var z: float = b.get_float()
	var hx: float = b.get_float()
	var hz: float = b.get_float()
	var kx: float = b.get_float()
	var kz: float = b.get_float()
	var yaw: float = float(b.get_u16()) / 4096.0 * TAU
	var hp: float = b.get_float()
	var ammo: float = b.get_float()
	var cd: float = b.get_float()
	var down: float = b.get_float()
	var atk_n: int = b.get_u16()
	var kos: int = b.get_u8()
	var deaths: int = b.get_u8()
	var mv: int = b.get_u8()
	var moving: bool = (mv & 1) == 1
	var hid: bool = (mv & 2) == 2
	var dump: bool = (mv & 4) == 4
	var carried: bool = (mv & 8) == 8
	var carrying: bool = (mv & 16) == 16
	var ult: float = b.get_float()
	var ult_n: int = b.get_u16()
	var carry: int = b.get_u8()
	var vx: float = b.get_float()
	var vz: float = b.get_float()
	var lv: int = b.get_u8()
	var xp: float = float(b.get_u8())
	return {"slot": slot, "team": team, "pos": Vector3(x, 0, z), "home": Vector3(hx, 0, hz), "kv": Vector3(kx, 0, kz), "yaw": yaw,
		"hp": hp, "ammo": ammo, "cd": cd, "down": down, "atk_n": atk_n, "kos": kos, "deaths": deaths, "moving": moving,
		"ult": ult, "ult_n": ult_n, "carry": carry, "vel": Vector3(vx, 0, vz), "lv": lv, "xp": xp, "hid": hid,
		"dump_on": dump, "carried": carried, "carrying": carrying, "esc": carry if carried else 0}
