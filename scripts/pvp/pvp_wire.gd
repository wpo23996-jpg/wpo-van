extends RefCounted
# 3v3 联机：网络收发 + 弱网模拟器。
# 真实网络用 Godot 自带的 ENet（UDP）。弱网模拟器只在测试时打开：把发出和收到的包都按设定的延迟、抖动、丢包压一遍，
# “必达”的包只加延迟不丢、保持顺序；“快速”的包会被延迟、乱序、丢掉，和真实手机网络一样。

const T_INPUT: int = 1
const T_HELLO: int = 2
const T_WELCOME: int = 3
const T_SNAP: int = 4
const T_EVENT: int = 5
const T_PING: int = 6
const T_PONG: int = 7

const EV_HIT: int = 1
const EV_KO: int = 2
const EV_ATK: int = 3
const EV_END: int = 4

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
	var reliable: bool = bytes.size() > 0 and (bytes[0] == T_HELLO or bytes[0] == T_WELCOME or bytes[0] == T_EVENT)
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


static func put_input(b: StreamPeerBuffer, inp: Dictionary) -> void:
	b.put_u32(int(inp["seq"]))
	b.put_8(roundi(float(inp["mx"]) * 100.0))
	b.put_8(roundi(float(inp["mz"]) * 100.0))
	b.put_u16(posmod(roundi(float(inp["aim"]) / TAU * 4096.0), 4096))
	b.put_u8(1 if bool(inp["atk"]) else 0)
	b.put_float(float(inp["view"]))


static func get_input(b: StreamPeerBuffer) -> Dictionary:
	var seq: int = b.get_u32()
	var mx: float = float(b.get_8()) / 100.0
	var mz: float = float(b.get_8()) / 100.0
	var aim: float = float(b.get_u16()) / 4096.0 * TAU
	var atk: bool = b.get_u8() == 1
	var view: float = b.get_float()
	return {"seq": seq, "mx": mx, "mz": mz, "aim": aim, "atk": atk, "view": view}


static func put_player(b: StreamPeerBuffer, p: Dictionary) -> void:
	b.put_u8(int(p["slot"]))
	var pos: Vector3 = p["pos"]
	var kv: Vector3 = p["kv"]
	b.put_float(pos.x)
	b.put_float(pos.z)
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
	b.put_u8(1 if bool(p["moving"]) else 0)


static func get_player(b: StreamPeerBuffer) -> Dictionary:
	var slot: int = b.get_u8()
	var x: float = b.get_float()
	var z: float = b.get_float()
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
	var moving: bool = b.get_u8() == 1
	return {"slot": slot, "team": 0 if slot < 3 else 1, "pos": Vector3(x, 0, z), "kv": Vector3(kx, 0, kz), "yaw": yaw,
		"hp": hp, "ammo": ammo, "cd": cd, "down": down, "atk_n": atk_n, "kos": kos, "deaths": deaths, "moving": moving}
