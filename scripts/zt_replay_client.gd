extends Node
# 回放的“假联机客户端”：长得和 /root/ZtNet（scripts/pvp/pvp_client.gd）一样——world / render / rats_r / cheeses_r /
# ball_r / turrets_r 几张表和 net_event 信号——只是数据不是从服务器来，而是从录下的回放文件里按时间读出来。
# 联机画面层 pvp_arena_link.gd 在回放模式下拿它当客户端，用和联机对局完全一样的代码把人物、老鼠、奶酪、球、炮塔、
# 命中数字、击倒、进球演出摆出来。录像格式见 scripts/zt_replay.gd。

signal net_event(kind: int, data: Dictionary)
signal gone()

const RP = preload("res://scripts/zt_replay.gd")
const W = preload("res://scripts/pvp/pvp_wire.gd")

var id: String = ""
var info: Dictionary = {}
var lay: Dictionary = {}
var world: Dictionary = {}
var render: Dictionary = {}
var rats_r: Dictionary = {}
var cheeses_r: Array = []
var ball_r: Vector3 = Vector3.ZERO
var turrets_r: Array = []
var me: Dictionary = {}
var state: String = "playing"
var last_snap_tick: int = 0
var input_source: Callable
var hero_model: String = ""

var data: Dictionary = {}
var frames: Array = []
var events: Array = []
var entry: Dictionary = {}
var meta: Dictionary = {}
var t: float = 0.0
var t_end: float = 0.0
var fi: int = 0
var ev_i: int = 0
var dec_i: int = -1
var dec_a: Array = []
var dec_b: Array = []
var ended: bool = false
var link: Node = null
var fl_keys: Array = []
var swap_mate: int = -1          # 换身汤：我正在开的身体（pvp_client 同名字段）


func open(rid: String) -> bool:
	id = rid
	data = RP.load_replay(rid)
	if data.is_empty():
		return false
	frames = data.get("frames", [])
	events = data.get("events", [])
	meta = data.get("meta", {})
	entry = data.get("entry", {})
	fl_keys = meta.get("fl_keys", [])
	info = (meta.get("info", {}) as Dictionary).duplicate(true)
	lay = meta.get("lay", {})
	if frames.is_empty():
		return false
	t_end = float(frames[frames.size() - 1][0])
	_apply()
	return true


func ping_ms() -> float:
	return 0.0


func set_ready(_layout: Dictionary) -> void:
	pass


func evo_name(k: int) -> String:
	var ev: Array = meta.get("evo", [])
	return String(ev[k]) if k >= 0 and k < ev.size() else ""


# 往前走 dt 秒：更新几张表，把这段时间里的事件按顺序发出去
func step(dt: float) -> void:
	if ended:
		return
	t = minf(t + dt, t_end)
	_apply()
	while ev_i < events.size() and float(events[ev_i][0]) <= t:
		var e: Array = events[ev_i]
		ev_i += 1
		net_event.emit(int(e[1]), e[2])
	if t >= t_end:
		ended = true


# 跳到某个时间（只往前跳；往回跳由回放界面重新载入场景再跳）。中间的事件不播特效，只补上会改变场景的（打碎的木箱）
func jump(to: float) -> void:
	t = clampf(to, 0.0, t_end)
	while ev_i < events.size() and float(events[ev_i][0]) <= t:
		var e: Array = events[ev_i]
		ev_i += 1
		if int(e[1]) == W.EV_CRATE and link != null:
			link.call("_break_crate", (e[2] as Dictionary)["cell"], false)
		elif _is_state_ev(e):
			last_state = e
	ended = t >= t_end
	_apply()
	# 跳过去的这段里最后一条“整体状态”事件（大锅换规则每秒一条的锅和规则状态）补发一次，画面才对得上
	if not last_state.is_empty():
		net_event.emit(int(last_state[1]), last_state[2])
		last_state = []


var last_state: Array = []


func _is_state_ev(e: Array) -> bool:
	return int(e[1]) == 28 and e[2] is Dictionary and int((e[2] as Dictionary).get("k", -1)) == 0


func _decode(i: int) -> Array:
	var f: Array = frames[i]
	var w: Dictionary = RP.unpack_world(f[1])
	var slots: Array = RP.unpack16(f[2], RP.slot_k(int(data.get("v", RP.VERSION))))
	var rats: Dictionary = {}
	for r in RP.unpack16(f[3], RP.RAT_K):
		rats[int(r[0])] = r
	var chs: Array = RP.unpack16(f[4], RP.CH_K)
	var tus: Array = []
	var tb: PackedByteArray = f[6]
	for k in tb.size() / 3:
		tus.append({"pad": tb[k * 3], "kind": tb[k * 3 + 1], "lv": tb[k * 3 + 2]})
	return [float(f[0]), w, slots, rats, chs, f[5], tus, f[7] if f.size() > 7 else {}]


func _apply() -> void:
	while fi + 1 < frames.size() and float(frames[fi + 1][0]) <= t:
		fi += 1
	while fi > 0 and float(frames[fi][0]) > t:
		fi -= 1
	if dec_i != fi:
		dec_i = fi
		dec_a = _decode(fi)
		dec_b = _decode(fi + 1) if fi + 1 < frames.size() else dec_a
	var a: Array = dec_a
	var b: Array = dec_b
	var span: float = maxf(0.0001, float(b[0]) - float(a[0]))
	var f: float = clampf((t - float(a[0])) / span, 0.0, 1.0)
	# 局面
	var wa: Dictionary = a[1]
	var wb: Dictionary = b[1]
	var w: Dictionary = {}
	w["score"] = [int(wa.get("score0", 0)), int(wa.get("score1", 0))]
	for k in ["hold_team", "wave", "waves_n", "lives", "lives_max", "gold", "phase", "ball_holder"]:
		w[k] = int(wa.get(k, 0))
	for k2 in ["hold_left", "time", "safe_r"]:
		w[k2] = lerpf(float(wa.get(k2, 0.0)), float(wb.get(k2, 0.0)), f)
	w["phase"] = maxi(2, int(w["phase"]))
	# 新玩法的局面（鼠王 king、换身汤 swap……）：按录制时的样子原样放回
	var ex: Dictionary = a[7] if a.size() > 7 else {}
	for k3 in ex:
		w[k3] = ex[k3]
	# 换身汤：我正在开哪个身体（和 pvp_client 收快照时一样算）
	swap_mate = -1
	if ex.has("swap"):
		var my: int = int(info.get("slot", 0))
		for pr in (ex["swap"] as Dictionary).get("pairs", []):
			if int(pr["a"]) == my:
				swap_mate = int(pr["b"])
			elif int(pr["b"]) == my:
				swap_mate = int(pr["a"])
	world = w
	# 人
	var sa: Array = a[2]
	var sb: Array = b[2]
	var nr: Dictionary = {}
	for s in sa.size():
		var ra: Array = sa[s]
		if int(ra[4]) < 0:
			continue
		var rb: Array = sb[s] if s < sb.size() and int(sb[s][4]) >= 0 else ra
		var pa := Vector3(ra[0], 0.0, ra[1])
		var pb := Vector3(rb[0], 0.0, rb[1])
		var pos: Vector3 = pb if pa.distance_to(pb) > 3.0 else pa.lerp(pb, f)
		nr[s] = {"slot": s, "pos": pos, "yaw": lerp_angle(float(ra[2]), float(rb[2]), f), "hp": float(ra[3]), "down": int(ra[4]) == 1,
			"atk_n": int(ra[5]), "ult_n": int(ra[6]), "lv": int(ra[7]), "carry": int(ra[8]), "kos": int(ra[9]), "deaths": int(ra[10]),
			"ammo": float(ra[11]), "ult": float(ra[12]), "xp": float(ra[13]), "hid": ra.size() > 14 and int(ra[14]) == 1, "moving": pa.distance_to(pb) > 0.01}
		# 新玩法状态位（下锅模式的 dump_on/carried/carrying……）按录制时的名字放回快照
		(nr[s] as Dictionary)["team"] = int(ra[16]) if ra.size() > 16 else (0 if (s < 3 or String(info.get("mode", "")) == "guard") else 1)
		var fl: int = int(ra[15]) if ra.size() > 15 else 0
		for bi in fl_keys.size():
			(nr[s] as Dictionary)[String(fl_keys[bi])] = (fl & (1 << bi)) != 0
	render = nr
	me = render.get(int(info.get("slot", 0)), {})
	# 老鼠
	var ra2: Dictionary = a[3]
	var rb2: Dictionary = b[3]
	var rr: Dictionary = {}
	for rid in ra2:
		var x: Array = ra2[rid]
		var y: Array = rb2.get(rid, x)
		rr[rid] = {"id": rid, "pos": Vector3(x[1], 0.0, x[2]).lerp(Vector3(y[1], 0.0, y[2]), f), "yaw": lerp_angle(float(x[3]), float(y[3]), f),
			"hp": float(x[4]), "carry": int(x[5]), "evo": int(x[6]), "vis": int(x[7]) == 1}
	rats_r = rr
	var cs: Array = []
	for c in a[4]:
		cs.append({"id": int(c[0]), "pos": Vector3(c[1], 0.0, c[2]), "from": Vector3(c[3], 0.0, c[4]), "fly": float(c[5])})
	cheeses_r = cs
	var ba: Vector2 = a[5]
	var bb: Vector2 = b[5]
	var bp: Vector2 = ba.lerp(bb, f) if ba.distance_to(bb) < 6.0 else bb
	ball_r = Vector3(bp.x, 0.0, bp.y)
	turrets_r = a[6]
	last_snap_tick = fi
