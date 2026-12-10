extends RefCounted
# 守卫战「全服鼠群进化」第 1、2 步（2026-12-10，设计稿 https://claude.ai/artifact/RMu9Vko8ELuwKELQCfbYtY）
# - 8 种进化鼠：都用游戏里现有绑好骨的老鼠（c3_rat_v2.glb），挂用户出的配件（assets/zt/evo/）或换色，不做新模型
# - 局内变异鼠：每波一只裹在发光茧里，8 秒内打掉就掉进化样本、下一波少一只这种进化鼠；没打掉就孵出来，下一波这种翻倍
# - 第一次遇到某种进化鼠：画面停半秒、镜头推过去、弹「新物种」卡
# 本周开哪几种：--evo=wet,lid（all=全开，off=关）> Engine meta zt_evo > res://data/rat_evo.json。服务器统计（第 3 步）还没做
# zt_arena.gd 里只有几处挂钩：_spawn_rat 之后 assign、_hurt 开头 dmg_in / 打到 0 血时 on_zero / 死后 on_killed、_rats 里 tick / goal / speed_k / no_foe / chew / act

const EVO_DIR: String = "res://assets/zt/evo/"
const SHARE: float = 0.30          # 每波大约三成是进化鼠（设计稿：不是全部老鼠都换）
const COCOON_T: float = 8.0
const COCOON_H: float = 2.4         # 茧比老鼠大一圈，远处也看得见（1.6 时录像里和普通老鼠差不多大）
const COCOON_GUARD_R: float = 9.0   # 茧周围这个距离内的老鼠会跑去护着它
const STEAL: int = 3                # 外卖鼠一次偷走的奶酪台血量
const FAKE_T: float = 2.0
const FAKE_BONUS: int = 15
const SAMPLE_GOLD: int = 15         # 每个进化样本结算时多给的奶酪币

# skill / weak 是给玩家看的一句话（新物种卡、以后的小报和图鉴都用这一份）
const KINDS: Dictionary = {
	"wet": {"name": "湿毛鼠", "skill": "浑身湿透，火烧只吃三成伤害", "weak": "怕拍打：锅拍和肉丸砸中伤害翻倍", "acc": ""},
	"lid": {"name": "锅盖鼠", "skill": "举着锅盖，正面挡住远程弹道", "weak": "绕到侧后打，近身一拍就拍飞锅盖", "acc": "evo_lid"},
	"dig": {"name": "打洞鼠", "skill": "钻进地下绕开炮塔，从侧面冒出来", "weak": "冒头前地上鼓土包，出洞会晕 1 秒", "acc": "evo_helmet_miner"},
	"stack": {"name": "叠罗汉鼠", "skill": "四只叠成一摞，被范围攻击打中就散开", "weak": "叠着走得慢，单体攻击伤害多 50%", "acc": ""},
	"deliv": {"name": "外卖鼠", "skill": "不理人，直冲奶酪台偷走 3 块就跑", "weak": "血少，被蜂蜜粘住就跑不动", "acc": "evo_helmet_deliv"},
	"cap": {"name": "瓶盖铁甲鼠", "skill": "瓶盖头盔：前三下英雄攻击伤害减半", "weak": "怕炮塔和范围攻击，多吃 50% 伤害", "acc": "evo_bottlecap"},
	"fake": {"name": "装死鼠", "skill": "被打倒后 2 秒原地爬起来一次", "weak": "装死时补一下就真死，多给 15 币", "acc": "evo_bandage"},
	"pliers": {"name": "钳子鼠", "skill": "专咬炮塔，被咬的炮塔停 3 秒", "weak": "不打人；被英雄打伤害多 50%", "acc": "evo_pliers"},
}
const ORDER: Array = ["wet", "lid", "dig", "stack", "deliv", "cap", "fake", "pliers"]

# 配件挂在老鼠骨架的 head 骨上。数值是骨架空间（老鼠模型原始单位，鼻子朝 +Z，身高约 0.41）里的中心、宽度、朝向（度）
# 用 tools/zt_evo_show.gd 渲染核对过
const ACC_FIT: Dictionary = {
	"evo_lid": {"at": Vector3(0.0, 0.27, 0.52), "w": 0.30, "rot": Vector3(90.0, 0.0, 0.0)},
	"evo_helmet_miner": {"at": Vector3(0.0, 0.40, 0.32), "w": 0.26, "rot": Vector3(-8.0, -90.0, 0.0)},
	"evo_helmet_deliv": {"at": Vector3(0.0, 0.41, 0.32), "w": 0.25, "rot": Vector3(-8.0, 0.0, 0.0)},
	"evo_bottlecap": {"at": Vector3(0.0, 0.385, 0.32), "w": 0.22, "rot": Vector3(-8.0, 0.0, 0.0)},
	"evo_bandage": {"at": Vector3(0.0, 0.335, 0.33), "w": 0.25, "rot": Vector3(-22.0, 0.0, 0.0)},
	"evo_pliers": {"at": Vector3(0.0, 0.21, 0.52), "w": 0.36, "rot": Vector3(0.0, 180.0, 0.0)},
}

var a: Node = null                 # zt_arena
var on: bool = false
var active: Array = []
var plan: Dictionary = {}          # 这一波还要出几只：kind -> 数量
var plan_left: int = 0
var minus: Dictionary = {}         # 上一波茧被打掉的种类：这一波少一只
var double: Dictionary = {}        # 上一波茧孵出来的种类：这一波翻倍
var seen: Dictionary = {}          # 存档里见过的种类（新物种卡只弹一次）
var seen_now: Dictionary = {}
var samples: int = 0
var cocoon: Dictionary = {}
var cocoon_wait: float = -1.0
var pending: Array = []            # 叠罗汉散开要新生成的老鼠（不能在遍历 rats 的时候往里加）
var layer: CanvasLayer = null
var samp_box: Control = null
var samp_lab: Label = null
var tint_mats: Dictionary = {}
var card_busy: float = 0.0
var card_queue: Array = []
var stat: Dictionary = {}          # 演示统计：每种出了几只、被打死几只
var evocam: bool = false           # 测试用 --evocam：每次进化鼠有动作，镜头都过去拍 2 秒


func setup(arena: Node) -> void:
	a = arena
	if String(a.mode) != "guard" or not bool(a.big_map):
		return
	var want: String = ""
	for s in OS.get_cmdline_user_args():
		if s.begins_with("--evo="):
			want = s.substr(6)
	if want == "" and Engine.has_meta("zt_evo"):
		want = String(Engine.get_meta("zt_evo"))
	if want == "":
		var f := FileAccess.open("res://data/rat_evo.json", FileAccess.READ)
		if f != null:
			var j: Variant = JSON.parse_string(f.get_as_text())
			if j is Dictionary:
				want = ",".join(PackedStringArray((j as Dictionary).get("active", [])))
	evocam = OS.get_cmdline_user_args().has("--evocam")
	if want == "off" or want == "":
		return
	if want == "all":
		active = ORDER.duplicate()
	else:
		for k in want.split(","):
			if KINDS.has(k.strip_edges()) and not active.has(k.strip_edges()):
				active.append(k.strip_edges())
	on = not active.is_empty()
	if not on:
		return
	var cfg := ConfigFile.new()
	if not bool(a.demo) and cfg.load(a.SAVE) == OK:
		for k in ORDER:
			if bool(cfg.get_value("evo", "seen_" + k, false)):
				seen[k] = true
	layer = CanvasLayer.new()
	layer.layer = 40
	a.add_child(layer)
	_build_sample_hud()
	if bool(a.demo):
		print("ZTEVO active=", active)


# ---------- 每波的配额

func on_wave(wave: int, count: int) -> void:
	if not on:
		return
	plan.clear()
	var per: int = maxi(1, int(round(float(count) * SHARE / float(active.size()))))
	for k in active:
		var n: int = per
		if k == "stack":
			n = maxi(1, int(round(float(per) / 4.0)))   # 一摞 4 只：按老鼠只数算三成
		if double.has(k):
			n *= 2
		n -= int(minus.get(k, 0))
		plan[k] = maxi(0, n)
	minus.clear()
	double.clear()
	plan_left = count
	cocoon_wait = 3.0
	if bool(a.demo):
		print("ZTEVO wave=", wave, " plan=", plan)


func assign(r: Dictionary) -> void:
	# 刚生成的老鼠：按这一波剩下的配额随机抽一种进化（剩下的配额 / 剩下要出的老鼠数 = 这只是进化鼠的概率）
	if not on:
		return
	var left: int = 0
	for k in plan:
		left += int(plan[k])
	var pick: String = ""
	if left > 0 and randf() < float(left) / float(maxi(1, plan_left)):
		var roll: int = randi() % left
		for k in plan:
			roll -= int(plan[k])
			if roll < 0:
				pick = k
				break
	plan_left = maxi(0, plan_left - 1)
	if pick != "":
		plan[pick] = int(plan[pick]) - 1
		apply(r, pick)
		if pick == "stack":
			# 一摞是 4 只老鼠：占掉这一波 4 个名额，不额外多出老鼠（设计稿：进化只改打法，不加量）
			a.to_spawn = maxi(0, int(a.to_spawn) - 3)
			plan_left = maxi(0, plan_left - 3)


func apply(r: Dictionary, kind: String) -> void:
	r["evo"] = kind
	stat[kind] = int(stat.get(kind, 0)) + 1
	var inst: Node3D = r["inst"]
	dress(inst, kind)
	match kind:
		"wet":
			r["drip"] = 0.0
		"lid":
			r["lid"] = true
		"dig":
			r["dig_t"] = 1.2       # 先在洞口走一小段，然后钻下去
		"stack":
			r["stack"] = 4
			r["hp"] = float(r["hp"]) * 4.0
			r["max"] = float(r["max"]) * 4.0
			_stack_build(r)
		"deliv":
			r["hp"] = float(r["hp"]) * 0.5
			r["max"] = float(r["max"]) * 0.5
			r["home"] = r["pos"]
			r["steal"] = 0
		"cap":
			r["armor"] = 3
			var tn: Node3D = r["turn"]
			tn.scale = Vector3.ONE * 1.18
			r["turn_s"] = 1.18
		"fake":
			r["fake_left"] = 1
			r["fake_t"] = 0.0
		"pliers":
			r["bite_tw"] = 0.0
	if not seen.has(kind) and not seen_now.has(kind):
		seen_now[kind] = true
		_new_species(r, kind)


# ---------- 外观

static func dress(inst: Node3D, kind: String) -> void:
	var skel: Skeleton3D = inst.find_child("Skeleton3D", true, false)
	if skel == null:
		var all: Array = inst.find_children("*", "Skeleton3D", true, false)
		if not all.is_empty():
			skel = all[0]
	var acc: String = String(KINDS[kind]["acc"])
	if kind == "wet":
		tint(inst, Color(0.50, 0.62, 0.95), 0.25)
	elif kind == "deliv":
		tint(inst, Color(1.0, 0.92, 0.86), 0.0)
	if acc != "" and skel != null:
		attach(skel, acc)


static func attach(skel: Skeleton3D, acc: String) -> Node3D:
	var path: String = EVO_DIR + acc + ".glb"
	if not ResourceLoader.exists(path) or not ACC_FIT.has(acc):
		return null
	var fit: Dictionary = ACC_FIT[acc]
	var bi: int = skel.find_bone("head")
	if bi < 0:
		return null
	var ba := BoneAttachment3D.new()
	ba.name = "evo_acc"
	ba.bone_name = "head"
	skel.add_child(ba)
	var m: Node3D = load(path).instantiate()
	var holder := Node3D.new()
	holder.name = "acc_" + acc
	ba.add_child(holder)
	holder.add_child(m)
	# 配件的 GLB 都是以原点为中心、最长边约 1 的模型：按宽度缩放，摆到骨架空间里的位置，再换算到 head 骨的坐标系
	var want := Transform3D(Basis.from_euler(Vector3(deg_to_rad(fit["rot"].x), deg_to_rad(fit["rot"].y), deg_to_rad(fit["rot"].z))).scaled(Vector3.ONE * float(fit["w"])), fit["at"])
	holder.transform = skel.get_bone_global_rest(bi).affine_inverse() * want
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return holder


static func tint(inst: Node3D, col: Color, rough_add: float) -> void:
	for n in inst.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n
		if mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var src: Material = mi.get_surface_override_material(s)
			if src == null:
				src = mi.mesh.surface_get_material(s)
			if src is StandardMaterial3D:
				var mm: StandardMaterial3D = (src as StandardMaterial3D).duplicate()
				mm.albedo_color = mm.albedo_color * col
				mm.roughness = clampf(mm.roughness - rough_add, 0.05, 1.0)
				if rough_add > 0.0:
					mm.metallic_specular = 0.9
				mi.set_surface_override_material(s, mm)


func _stack_build(r: Dictionary) -> void:
	# 叠罗汉：在这只老鼠背上再叠三只同样的老鼠（同一个模型、各自的动画）
	var inst: Node3D = r["inst"]
	var tn: Node3D = r["turn"]
	var extra: Array = []
	var h: float = float(a.RAT_V2_H)
	for i in 3:
		var e: Node3D = load(a.A + a.RAT_V2).instantiate()
		tn.add_child(e)
		e.scale = inst.scale * (0.92 - 0.06 * float(i))
		e.position = Vector3(0.0, h * (0.62 + 0.58 * float(i)), -0.08 * float(i % 2))
		e.rotation_degrees.y = [12.0, -16.0, 6.0][i]
		a._polish_pbr(e, 1.22, 0.0, 0.70)
		var an: AnimationPlayer = e.find_child("AnimationPlayer", true, false)
		if an != null and an.has_animation("idle"):
			an.get_animation("idle").loop_mode = Animation.LOOP_LINEAR
			an.play("idle")
			an.seek(randf() * an.get_animation("idle").length, true)
		extra.append(e)
	r["stack_nodes"] = extra


# ---------- 移动（_rats 里调用）

func tick(r: Dictionary, dt: float) -> bool:
	# 返回 true = 这一帧由这里全权处理（不走普通寻路）：茧、装死、地下、晕
	if not r.has("evo"):
		return false
	var kind: String = String(r["evo"])
	if kind == "cocoon":
		_cocoon_tick(r, dt)
		return true
	if kind == "wet":
		r["drip"] = float(r["drip"]) - dt
		if float(r["drip"]) <= 0.0:
			r["drip"] = 0.35
			a._fx_parts("spark", (r["pos"] as Vector3) + Vector3(0, 0.75, 0), 2, 1.2, 0.22, 0.45, -9.0, 25.0, 0.25)
			_drip(r)
	if float(r.get("fake_t", 0.0)) > 0.0:
		r["fake_t"] = float(r["fake_t"]) - dt
		if float(r["fake_t"]) <= 0.0:
			_fake_wake(r)
		return true
	if float(r.get("stun", 0.0)) > 0.0:
		r["stun"] = float(r["stun"]) - dt
		var spin: Node3D = r.get("stun_fx", null)
		if spin != null and is_instance_valid(spin):
			spin.rotation.y += dt * 6.0
			if float(r["stun"]) <= 0.0:
				spin.queue_free()
		return true
	if kind == "dig":
		return _dig_tick(r, dt)
	return false


func no_foe(r: Dictionary) -> bool:
	var kind: String = String(r.get("evo", ""))
	return kind == "deliv" or kind == "pliers" or kind == "cocoon"


func speed_k(r: Dictionary) -> float:
	var kind: String = String(r.get("evo", ""))
	if kind == "stack" and int(r.get("stack", 0)) > 1:
		return 0.62
	if kind == "deliv":
		# 弱点：一被减速就完全停下
		return 0.0 if float(r["slow"]) > 0.0 else 1.45
	return 1.0


func goal(r: Dictionary, pos: Vector3) -> Variant:
	var kind: String = String(r.get("evo", ""))
	r["guard_c"] = false
	if kind == "deliv" and int(r.get("steal", 0)) > 0:
		return r["home"]
	if kind == "pliers":
		var best: Variant = null
		var bd: float = 999.0
		for p in a.pads:
			if p["tower"] != null:
				var d: float = pos.distance_to(p["pos"])
				if d < bd:
					bd = d
					best = p["pos"]
		if best != null:
			var to: Vector3 = (best as Vector3) - pos
			to.y = 0.0
			if to.length() < 1.45:
				return pos
			return best
		return null
	if not cocoon.is_empty() and not bool(cocoon["dead"]) and kind == "" and not bool(r.get("aggro", false)):
		# 护茧：茧周围的普通老鼠跑过去围成一圈
		var cp: Vector3 = cocoon["pos"]
		if pos.distance_to(cp) < COCOON_GUARD_R:
			r["guard_c"] = true
			var ang: float = float(r.get("phase", 0.0)) * 3.7
			var ring: Vector3 = cp + Vector3(cos(ang), 0.0, sin(ang)) * 1.7
			return ring if pos.distance_to(ring) > 0.4 else pos
	return null


func chew(r: Dictionary, pos: Vector3) -> bool:
	# 到了奶酪台：外卖鼠一口偷 3 块然后往回跑（其他进化鼠照普通老鼠持续啃）
	if String(r.get("evo", "")) != "deliv":
		return false
	if int(r.get("steal", 0)) > 0:
		return true
	r["steal"] = STEAL
	a.lives -= STEAL
	a.shake = maxf(float(a.shake), 0.12)
	a._pop(pos + Vector3(0, 1.0, 0), "-%d 被偷了！" % STEAL, Color(1.0, 0.45, 0.2), true)
	var badge := Node3D.new()
	badge.name = "loot"
	badge.position = Vector3(0.0, float(a.RAT_V2_H) + 0.25, -0.15)
	(r["turn"] as Node3D).add_child(badge)
	a._cheese_mesh(badge, 0.55)
	r["loot"] = badge
	a._sfx("pick")
	look(pos)
	if bool(a.demo):
		print("ZTEVO steal t=", snappedf(float(a.clock), 0.1))
	return true


func act(r: Dictionary, pos: Vector3, dt: float) -> void:
	var kind: String = String(r.get("evo", ""))
	if kind == "deliv" and int(r.get("steal", 0)) > 0 and pos.distance_to(r["home"]) < 1.0:
		# 带着奶酪跑回鼠洞：奶酪就真的丢了
		a._pop(pos + Vector3(0, 1.0, 0), "外卖鼠跑掉了", Color(1.0, 0.6, 0.3), false)
		r["dead"] = true
		r["steal"] = 0
		var nd: Node3D = r["node"]
		var tw := nd.create_tween()
		tw.tween_property(nd, "scale", Vector3.ONE * 0.05, 0.25)
		tw.tween_callback(nd.queue_free)
		look(r["pos"])
		if bool(a.demo):
			print("ZTEVO escaped t=", snappedf(float(a.clock), 0.1))
		return
	if kind == "pliers":
		r["bite_tw"] = maxf(0.0, float(r.get("bite_tw", 0.0)) - dt)
		if float(r["bite_tw"]) > 0.0:
			return
		for p in a.pads:
			if p["tower"] == null:
				continue
			var v: Vector3 = (p["pos"] as Vector3) - pos
			v.y = 0.0
			if v.length() < 1.6:
				r["bite_tw"] = 1.2
				var t: Dictionary = p["tower"]
				t["stun"] = 3.0
				a._rat_bite_anim(r)
				a._fx_parts("spark", (p["pos"] as Vector3) + Vector3(0, 1.0, 0), 8, 6.0, 0.45, 0.3, -6.0, 120.0, 0.2)
				a._pop((p["pos"] as Vector3) + Vector3(0, 2.0, 0), "炮塔被咬坏 3 秒", Color(1.0, 0.5, 0.3), false)
				a._sfx_k("impactMetal_light", -6.0)
				_tower_stun_fx(t)
				look(p["pos"])
				stat["tower_bites"] = int(stat.get("tower_bites", 0)) + 1
				break


func _tower_stun_fx(t: Dictionary) -> void:
	var inst: Node3D = t["inst"]
	if inst.get_node_or_null("evo_stun") != null:
		return
	var l := Label3D.new()
	l.name = "evo_stun"
	l.text = "⚡"
	l.font = a.font
	l.font_size = 96
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.modulate = Color(1.0, 0.85, 0.2)
	l.outline_size = 16
	l.outline_modulate = Color(0.1, 0.05, 0.0)
	l.text = "停 3 秒"
	l.font_size = 64
	inst.add_child(l)
	l.global_position = inst.global_position + Vector3(0, 2.4, 0)
	var tw := l.create_tween()
	tw.tween_interval(3.0)
	tw.tween_callback(l.queue_free)


# ---------- 受伤（_hurt 里调用）

func dmg_in(r: Dictionary, dmg: float, push: Vector3, by_chef: bool) -> float:
	# 返回 -1 = 这一下不算（钻在地下、被锅盖挡住、叠罗汉被打散）
	if not r.has("evo"):
		return dmg
	var kind: String = String(r["evo"])
	var tag: String = String(a.hit_tag)
	var tower: bool = tag.contains("tower")
	var aoe: bool = tag.contains("aoe")
	if bool(r.get("under", false)):
		return -1.0
	if float(r.get("fake_t", 0.0)) > 0.0:
		# 装死时再碰一下就真死
		r["fake_left"] = 0
		r["fake_t"] = 0.0
		r["fake_kill"] = true
		return float(r["hp"]) + 1.0
	match kind:
		"cocoon":
			return dmg * 2.0
		"wet":
			if tag.contains("fire"):
				stat["wet_fire"] = int(stat.get("wet_fire", 0)) + 1
				if randf() < 0.3:
					a._pop((r["pos"] as Vector3) + Vector3(0, 1.4, 0), "湿的，烧不着", Color(0.55, 0.8, 1.0), false)
				return dmg * 0.3
			if tag.contains("melee") or tag.contains("blunt"):
				return dmg * 2.0
		"lid":
			if bool(r.get("lid", false)):
				var from: Vector3 = a.hit_from
				if from == Vector3.INF:
					from = (r["pos"] as Vector3) - (push.normalized() if push.length() > 0.01 else Vector3.ZERO)
				var to: Vector3 = from - (r["pos"] as Vector3)
				to.y = 0.0
				var fw := Vector3(sin(float(r["yaw"])), 0.0, cos(float(r["yaw"])))
				var front: bool = to.length() > 0.01 and fw.dot(to.normalized()) > 0.3
				if tag.contains("melee") and to.length() < 3.2:
					_lid_off(r)
				elif tag.contains("proj") and front:
					a._fx_parts("spark", (r["pos"] as Vector3) + fw * 0.6 + Vector3(0, 0.6, 0), 6, 6.5, 0.4, 0.22, -5.0, 70.0, 0.0)
					a._pop((r["pos"] as Vector3) + Vector3(0, 1.4, 0), "挡！", Color(0.85, 0.92, 1.0), false)
					a._sfx_k("impactMetal_light", -8.0)
					stat["lid_blocks"] = int(stat.get("lid_blocks", 0)) + 1
					return -1.0
		"stack":
			if int(r.get("stack", 0)) > 1:
				if aoe:
					_stack_split(r)
					return -1.0
				return dmg * 1.5
		"cap":
			if tower or aoe:
				return dmg * 1.5
			if int(r.get("armor", 0)) > 0:
				r["armor"] = int(r["armor"]) - 1
				a._fx_parts("spark", (r["pos"] as Vector3) + Vector3(0, 1.0, 0), 5, 6.0, 0.4, 0.2, -5.0, 90.0, 0.0)
				a._sfx_k("impactMetal_light", -8.0)
				stat["cap_halved"] = int(stat.get("cap_halved", 0)) + 1
				if int(r["armor"]) == 0:
					_cap_off(r)
				return dmg * 0.5
		"pliers":
			if not tower:
				return dmg * 1.5
	return dmg


func on_zero(r: Dictionary) -> bool:
	# 血打到 0 时：装死鼠第一次只是倒地装死（返回 true = 先别算死）
	if String(r.get("evo", "")) == "fake" and int(r.get("fake_left", 0)) > 0 and not bool(r.get("fake_kill", false)):
		r["fake_left"] = 0
		r["fake_t"] = FAKE_T
		r["hp"] = 0.01
		var an: AnimationPlayer = r["anim"]
		if an != null and an.has_animation("die"):
			an.play("die", 0.05)
		var l := Label3D.new()
		l.name = "fake_lab"
		l.text = "装死中…"
		l.font = a.font
		l.font_size = 54
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.no_depth_test = true
		l.modulate = Color(1.0, 0.95, 0.75)
		l.outline_size = 14
		l.outline_modulate = Color(0.08, 0.06, 0.12)
		l.position = Vector3(0, 1.5, 0)
		(r["node"] as Node3D).add_child(l)
		look(r["pos"])
		if bool(a.demo):
			print("ZTEVO fake_down t=", snappedf(float(a.clock), 0.1))
		return true
	return false


func on_killed(r: Dictionary, by_chef: bool) -> void:
	var kind: String = String(r.get("evo", ""))
	if kind == "":
		return
	stat[kind + "_kill"] = int(stat.get(kind + "_kill", 0)) + 1
	match kind:
		"deliv":
			if int(r.get("steal", 0)) > 0:
				a.lives = mini(int(a.lives) + int(r["steal"]), int(a.lives_max))
				a._pop((r["pos"] as Vector3) + Vector3(0, 1.4, 0), "+%d 抢回来了" % int(r["steal"]), Color(0.5, 1.0, 0.5), true)
				r["steal"] = 0
				var lt: Node3D = r.get("loot", null)
				if lt != null and is_instance_valid(lt):
					lt.queue_free()
		"fake":
			if bool(r.get("fake_kill", false)):
				a.gold += FAKE_BONUS
				a._pop((r["pos"] as Vector3) + Vector3(0, 1.8, 0), "补刀 +%d" % FAKE_BONUS, Color(1.0, 0.85, 0.3), true)
				if bool(a.demo):
					print("ZTEVO fake_finished t=", snappedf(float(a.clock), 0.1))
		"stack":
			if int(r.get("stack", 0)) > 1:
				a.gold += 10 * (int(r["stack"]) - 1)
				a.kills += int(r["stack"]) - 1
		"cocoon":
			_cocoon_killed(r)


# ---------- 各种本事的细节

func _drip(r: Dictionary) -> void:
	# 湿毛：身上往下滴水（Kenney 粒子包的小圆点，染浅蓝）
	var p: Vector3 = (r["pos"] as Vector3) + Vector3(randf_range(-0.3, 0.3), 0.7, randf_range(-0.3, 0.3))
	var mi: MeshInstance3D = a._kglow("circle_02", p, 0.16, Color(0.55, 0.80, 1.0, 0.95), 0.0, false, 1.0)
	if mi == null:
		return
	var tw := mi.create_tween()
	tw.tween_property(mi, "position:y", 0.08, 0.38).set_ease(Tween.EASE_IN)
	tw.tween_callback(mi.queue_free)


func _lid_off(r: Dictionary) -> void:
	r["lid"] = false
	stat["lid_off"] = int(stat.get("lid_off", 0)) + 1
	var holder: Node3D = (r["inst"] as Node3D).find_child("acc_evo_lid", true, false)
	a._pop((r["pos"] as Vector3) + Vector3(0, 1.5, 0), "锅盖拍飞了！", Color(1.0, 0.9, 0.4), true)
	a._sfx_k("impactMetal_heavy", -6.0)
	if holder != null:
		_fling(holder)


func _cap_off(r: Dictionary) -> void:
	var holder: Node3D = (r["inst"] as Node3D).find_child("acc_evo_bottlecap", true, false)
	a._pop((r["pos"] as Vector3) + Vector3(0, 1.5, 0), "瓶盖打掉了！", Color(1.0, 0.9, 0.4), true)
	if holder != null:
		_fling(holder)


func _fling(holder: Node3D) -> void:
	# 配件从骨头上拿下来，往外一弹一转，落地后缩小消失
	var gx: Transform3D = holder.global_transform
	holder.get_parent().remove_child(holder)
	a.add_child(holder)
	holder.global_transform = gx
	var p0: Vector3 = gx.origin
	var dir := Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0)).normalized()
	var tw := holder.create_tween().set_parallel(true)
	tw.tween_property(holder, "global_position", p0 + dir * 1.6 + Vector3(0, 1.0, 0), 0.22).set_ease(Tween.EASE_OUT)
	tw.tween_property(holder, "rotation", holder.rotation + Vector3(4.0, 3.0, 0.0), 0.6)
	tw.chain().tween_property(holder, "global_position", Vector3(p0.x, 0.1, p0.z) + dir * 2.4, 0.3).set_ease(Tween.EASE_IN)
	tw.chain().tween_interval(0.5)
	tw.chain().tween_property(holder, "scale", Vector3.ONE * 0.01, 0.25)
	tw.chain().tween_callback(holder.queue_free)


func _stack_split(r: Dictionary) -> void:
	var n: int = int(r["stack"])
	var each: float = float(r["hp"]) / float(n)
	r["stack"] = 1
	r["hp"] = each
	r["max"] = float(r["max"]) / float(n)
	r["stun"] = 0.5
	var pos: Vector3 = r["pos"]
	for e in r.get("stack_nodes", []):
		var en: Node3D = e
		if is_instance_valid(en):
			var gp: Vector3 = en.global_position
			en.queue_free()
			pending.append({"pos": gp, "hp": each, "speed": float(r["speed"])})
	r["stack_nodes"] = []
	a._pop(pos + Vector3(0, 2.4, 0), "散了！", Color(1.0, 0.85, 0.3), true)
	a._fx_parts("smoke", pos + Vector3(0, 0.6, 0), 8, 3.0, 1.0, 0.5, 1.0, 180.0, 0.3)
	look(pos)
	if bool(a.demo):
		print("ZTEVO stack_split t=", snappedf(float(a.clock), 0.1))


func frame(_dt: float) -> void:
	# 每帧在 _rats 之前：把叠罗汉散开的老鼠真正生成出来；变异茧按时出场；新物种卡排队
	if not on:
		return
	card_busy = maxf(0.0, card_busy - _dt / maxf(Engine.time_scale, 0.01))
	for p in pending:
		var off := Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0)).normalized() * 1.1
		var nr: Dictionary = a._spawn_rat(Vector3((p["pos"] as Vector3).x, 0.0, (p["pos"] as Vector3).z) + off, float(p["hp"]), float(p["speed"]))
		nr["max"] = float(p["hp"])
		nr["stun"] = 0.5
		nr["evo"] = "stack_bit"
		nr["push"] = off * 4.0
	pending.clear()
	if cocoon_wait > 0.0:
		cocoon_wait -= _dt
		if cocoon_wait <= 0.0:
			_cocoon_spawn()
	if card_busy <= 0.0 and not card_queue.is_empty():
		var c: Array = card_queue.pop_front()
		_show_card(c[0], c[1])


func _dig_tick(r: Dictionary, dt: float) -> bool:
	var pos: Vector3 = r["pos"]
	if not r.has("dig_to") and float(r["dig_t"]) > 0.0:
		r["dig_t"] = float(r["dig_t"]) - dt
		if float(r["dig_t"]) <= 0.0:
			_dig_down(r)
		return false
	if not bool(r.get("under", false)):
		return false
	var to: Vector3 = (r["dig_to"] as Vector3) - pos
	to.y = 0.0
	var mound: Node3D = r["mound"]
	if to.length() > 0.2:
		pos += to.normalized() * minf(float(r["speed"]) * 1.25 * dt, to.length())
		r["pos"] = pos
		(r["node"] as Node3D).position = pos
		r["crumb_t"] = float(r.get("crumb_t", 0.0)) - dt
		if float(r["crumb_t"]) <= 0.0:
			r["crumb_t"] = 0.22
			a._fx_parts("crumb", pos + Vector3(0, 0.2, 0), 2, 2.0, 0.3, 0.4, -10.0, 60.0, 0.15)
		return true
	# 到了冒头点：土包鼓 1 秒（玩家的提示），然后钻出来晕 1 秒
	r["rise"] = float(r.get("rise", 1.0)) - dt
	mound.scale = Vector3.ONE * (1.0 + (1.0 - float(r["rise"])) * 0.6)
	if int(float(r["rise"]) * 10.0) % 2 == 0:
		a._fx_parts("crumb", pos + Vector3(0, 0.3, 0), 1, 2.5, 0.3, 0.4, -10.0, 60.0, 0.2)
	if float(r["rise"]) <= 0.0:
		_dig_up(r)
	return true


func _dig_down(r: Dictionary) -> void:
	# 钻地：往奶酪台方向走，但从侧面绕：冒头点在奶酪台侧边 4.5 米处（离炮塔最少的一侧）
	var pos: Vector3 = r["pos"]
	var cc: Vector3 = a._cheese_center()
	var dir: Vector3 = cc - pos
	dir.y = 0.0
	var side := Vector3(-dir.z, 0.0, dir.x).normalized()
	var best: Vector3 = cc + side * 4.5
	var best_n: int = 999
	for sgn in [-1.0, 1.0]:
		var cand: Vector3 = cc + side * 4.5 * float(sgn) - dir.normalized() * 1.5
		cand = a._push_out(cand, 0.5)
		var n: int = 0
		for p in a.pads:
			if p["tower"] != null and (p["pos"] as Vector3).distance_to(cand) < 6.0:
				n += 1
		if n < best_n:
			best_n = n
			best = cand
	r["dig_to"] = best
	r["under"] = true
	r["rise"] = 1.0
	var inst: Node3D = r["inst"]
	var tw := inst.create_tween()
	tw.tween_property(inst, "position:y", -1.2, 0.3)
	a._fx_parts("crumb", pos + Vector3(0, 0.3, 0), 10, 4.0, 0.4, 0.6, -12.0, 70.0, 0.2)
	a._fx_parts("smoke", pos + Vector3(0, 0.3, 0), 5, 2.0, 0.9, 0.5, 1.0, 120.0, 0.3)
	# 地上跟着走的小土包（棕色半球）
	var mound := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.42
	sm.height = 0.42
	sm.is_hemisphere = true
	mound.mesh = sm
	var mm := StandardMaterial3D.new()
	mm.albedo_color = Color(0.48, 0.32, 0.18)
	mm.roughness = 0.95
	mound.material_override = mm
	(r["node"] as Node3D).add_child(mound)
	r["mound"] = mound
	for c in (r["node"] as Node3D).get_children():
		if c is MeshInstance3D and c != mound:
			(c as Node3D).scale = Vector3.ONE * 0.001    # 脚下的红圈和影子也藏起来
	if bool(a.demo):
		print("ZTEVO dig_down t=", snappedf(float(a.clock), 0.1), " to=", best)


func _dig_up(r: Dictionary) -> void:
	r["under"] = false
	r["dig_t"] = 0.0
	r["stun"] = 1.0
	var pos: Vector3 = r["pos"]
	var mound: Node3D = r["mound"]
	mound.queue_free()
	var inst: Node3D = r["inst"]
	var tw := inst.create_tween()
	tw.tween_property(inst, "position:y", 0.0, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for c in (r["node"] as Node3D).get_children():
		if c is MeshInstance3D:
			(c as Node3D).scale = Vector3.ONE
	a._fx_parts("crumb", pos + Vector3(0, 0.4, 0), 14, 6.0, 0.45, 0.6, -14.0, 70.0, 0.3)
	a._fx_parts("smoke", pos + Vector3(0, 0.4, 0), 8, 3.0, 1.1, 0.6, 1.0, 120.0, 0.4)
	_stun_fx(r)
	a._pop(pos + Vector3(0, 1.6, 0), "晕", Color(1.0, 0.95, 0.5), false)
	look(pos)
	if bool(a.demo):
		print("ZTEVO dig_up t=", snappedf(float(a.clock), 0.1), " at=", pos)


func _stun_fx(r: Dictionary) -> void:
	var spin := Node3D.new()
	spin.position = Vector3(0, float(a.RAT_V2_H) + 0.45, 0)
	(r["node"] as Node3D).add_child(spin)
	for i in 3:
		var q: MeshInstance3D = a._kglow("star_07", Vector3.ZERO, 0.42, Color(1.0, 0.9, 0.35, 1.0), 0.0, false, 1.0)
		if q == null:
			continue
		q.get_parent().remove_child(q)
		spin.add_child(q)
		var ang: float = TAU * float(i) / 3.0
		q.position = Vector3(cos(ang), 0.0, sin(ang)) * 0.38
	r["stun_fx"] = spin


func _fake_wake(r: Dictionary) -> void:
	r["hp"] = float(r["max"]) * 0.4
	var an: AnimationPlayer = r["anim"]
	if an != null and an.has_animation("walk"):
		an.play("walk", 0.15)
	var l: Node = (r["node"] as Node3D).get_node_or_null("fake_lab")
	if l != null:
		l.queue_free()
	a._pop((r["pos"] as Vector3) + Vector3(0, 1.6, 0), "又爬起来了！", Color(1.0, 0.6, 0.6), true)
	a._fx_parts("star", (r["pos"] as Vector3) + Vector3(0, 0.8, 0), 6, 4.0, 0.4, 0.4, -6.0, 90.0, 0.2)
	look(r["pos"])
	if bool(a.demo):
		print("ZTEVO fake_wake t=", snappedf(float(a.clock), 0.1))


# ---------- 局内变异鼠（茧）

func _cocoon_spawn() -> void:
	if a.spawns.is_empty() or a.goals.is_empty():
		return
	# 位置：从某个鼠洞沿老鼠的路往奶酪台走 5 格
	var c: Vector2i = a.spawns[randi() % a.spawns.size()]
	for i in 5:
		c = a._next_step(c)
	var pos: Vector3 = a._cell_pos(c)
	var gd: Dictionary = a._gd(a.diff)
	var hp: float = (52.0 + 16.0 * float(a.wave) + 10.0 * float(a.stage)) * float(gd["hp"]) * 3.0
	var r: Dictionary = a._spawn_rat(pos, hp, 0.0)
	r["evo"] = "cocoon"
	r["hatch"] = active[randi() % active.size()]
	r["ct"] = COCOON_T
	r["base_speed"] = (2.3 + 0.12 * float(a.wave)) * float(gd["spd"])
	var inst: Node3D = r["inst"]
	inst.scale = inst.scale * 0.001
	var cm: Node3D = load(EVO_DIR + "evo_cocoon.glb").instantiate()
	cm.name = "cocoon"
	var h: float = COCOON_H
	cm.scale = Vector3.ONE * h
	cm.position.y = h * 0.49
	(r["node"] as Node3D).add_child(cm)
	r["cocoon_m"] = cm
	var glow: MeshInstance3D = a._kglow("light_03", Vector3(0, 0.08, 0), 3.4, Color(0.7, 1.0, 0.3, 0.75), 0.0, true, 1.0)
	if glow != null:
		glow.get_parent().remove_child(glow)
		(r["node"] as Node3D).add_child(glow)
		glow.position = Vector3(0, 0.08, 0)
	var lab := Label3D.new()
	lab.font = a.font
	lab.font_size = 110
	lab.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lab.no_depth_test = true
	lab.render_priority = 4
	lab.modulate = Color(0.85, 1.0, 0.35)
	lab.outline_size = 22
	lab.outline_modulate = Color(0.05, 0.12, 0.02)
	lab.position = Vector3(0, h + 1.5, 0)
	(r["node"] as Node3D).add_child(lab)
	r["clab"] = lab
	var name_l := Label3D.new()
	name_l.font = a.font
	name_l.font_size = 46
	name_l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	name_l.no_depth_test = true
	name_l.render_priority = 4
	name_l.modulate = Color(1, 1, 1)
	name_l.outline_size = 12
	name_l.outline_modulate = Color(0.05, 0.08, 0.15)
	name_l.text = "变异中：" + String(KINDS[r["hatch"]]["name"])
	name_l.position = Vector3(0, h + 0.85, 0)
	(r["node"] as Node3D).add_child(name_l)
	r["nlab"] = name_l
	cocoon = r
	a.cam_focus_p = pos     # 镜头先过去让玩家看到茧在哪
	a.cam_focus_t = 1.2
	a._say("变异鼠出现！8 秒内打掉它")
	a._sfx_k("impactSoft_heavy", -4.0)
	if bool(a.demo):
		print("ZTEVO cocoon kind=", r["hatch"], " at=", pos, " t=", snappedf(float(a.clock), 0.1))


func _cocoon_tick(r: Dictionary, dt: float) -> void:
	r["ct"] = float(r["ct"]) - dt
	var lab: Label3D = r["clab"]
	lab.text = str(int(ceil(maxf(0.0, float(r["ct"])))))
	var cm: Node3D = r["cocoon_m"]
	var beat: float = 1.0 + 0.05 * sin(float(a.clock) * (6.0 + (COCOON_T - float(r["ct"])) * 1.5))
	cm.scale = Vector3(COCOON_H * beat, COCOON_H / beat, COCOON_H * beat)
	(r["node"] as Node3D).position = r["pos"]
	if float(r["ct"]) <= 0.0:
		_cocoon_hatch(r)


func _cocoon_hatch(r: Dictionary) -> void:
	var kind: String = String(r["hatch"])
	double[kind] = true
	for k in ["cocoon_m", "clab", "nlab"]:
		var n: Node = r.get(k, null)
		if n != null and is_instance_valid(n):
			n.queue_free()
	r.erase("evo")
	r["speed"] = float(r["base_speed"])
	r["hp"] = float(r["max"]) / 3.0
	r["max"] = float(r["hp"])
	var inst: Node3D = r["inst"]
	var full: Vector3 = r["full"]
	var tw := inst.create_tween()
	tw.tween_property(inst, "scale", full, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	cocoon = {}
	a._fx_parts("smoke", (r["pos"] as Vector3) + Vector3(0, 0.8, 0), 10, 4.0, 1.2, 0.6, 1.0, 180.0, 0.4)
	a._fx_parts("spark", (r["pos"] as Vector3) + Vector3(0, 0.8, 0), 14, 8.0, 0.5, 0.4, -4.0, 180.0, 0.3)
	a._say("变异完成：%s！下一波它会翻倍" % String(KINDS[kind]["name"]))
	apply(r, kind)
	look(r["pos"])
	if bool(a.demo):
		print("ZTEVO hatched kind=", kind, " t=", snappedf(float(a.clock), 0.1))


func _cocoon_killed(r: Dictionary) -> void:
	var kind: String = String(r["hatch"])
	minus[kind] = int(minus.get(kind, 0)) + 1
	samples += 1
	cocoon = {}
	for k in ["cocoon_m", "clab", "nlab"]:
		var n: Node = r.get(k, null)
		if n != null and is_instance_valid(n):
			n.queue_free()
	var p: Vector3 = r["pos"]
	a._fx_parts("smoke", p + Vector3(0, 0.8, 0), 10, 4.0, 1.2, 0.6, 1.0, 180.0, 0.4)
	a._kglow("light_03", p + Vector3(0, 0.1, 0), 4.0, Color(0.7, 1.0, 0.3, 0.9), 0.5, true, 1.8)
	a._say("打掉变异鼠！得到进化样本，下一波少一只%s" % String(KINDS[kind]["name"]))
	_sample_fly(p)
	look(p)
	if bool(a.demo):
		print("ZTEVO cocoon_killed kind=", kind, " t=", snappedf(float(a.clock), 0.1), " samples=", samples)


# ---------- 界面：进化样本计数、新物种卡

func _build_sample_hud() -> void:
	samp_box = Control.new()
	samp_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	samp_box.position = Vector2(14, 100)   # 奶酪台血条和奶酪币下面
	samp_box.modulate.a = 0.0
	layer.add_child(samp_box)
	var ic := TextureRect.new()
	ic.texture = load(EVO_DIR + "evo_sample.png")
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.size = Vector2(40, 40)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	samp_box.add_child(ic)
	samp_lab = a._text(24, Color(0.85, 1.0, 0.45), 8)
	samp_lab.position = Vector2(42, 4)
	samp_lab.text = "x0"
	samp_box.add_child(samp_lab)


func _sample_fly(at: Vector3) -> void:
	var cam: Camera3D = a.cam
	var sp: Vector2 = cam.unproject_position(at + Vector3(0, 1.0, 0))
	var ic := TextureRect.new()
	ic.texture = load(EVO_DIR + "evo_sample.png")
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.size = Vector2(96, 96)
	ic.pivot_offset = Vector2(48, 48)
	ic.position = sp - Vector2(48, 48)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ic.scale = Vector2.ONE * 0.3
	layer.add_child(ic)
	var tw := ic.create_tween()
	tw.tween_property(ic, "scale", Vector2.ONE * 1.25, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.35)
	tw.tween_property(ic, "position", samp_box.position - Vector2(28, 28), 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(ic, "scale", Vector2.ONE * 0.42, 0.45)
	tw.tween_callback(ic.queue_free)
	tw.tween_callback(_sample_count)


func _sample_count() -> void:
	samp_lab.text = "x%d" % samples
	samp_box.modulate.a = 1.0
	samp_box.pivot_offset = Vector2(20, 20)
	var tw := samp_box.create_tween()
	tw.tween_property(samp_box, "scale", Vector2.ONE * 1.3, 0.06)
	tw.tween_property(samp_box, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _new_species(r: Dictionary, kind: String) -> void:
	card_queue.append([r, kind])


func _show_card(r: Dictionary, kind: String) -> void:
	# 照设计稿：画面停半秒、镜头推过去，弹一张「新物种」卡（底图是用户出的 新物种弹卡.png，左边圆框里放这只老鼠的 3D 模型）
	card_busy = 3.4
	a.hitstop = maxf(float(a.hitstop), 0.5)
	if r.has("node") and is_instance_valid(r["node"]):
		a.cam_focus_p = r["pos"]
		a.cam_focus_t = 1.6
	var vs: Vector2 = a.get_viewport().get_visible_rect().size
	var w: float = minf(760.0, vs.x * 0.60)   # 卡比原来大一圈，圆框里的老鼠才看得清
	var h: float = w * 765.0 / 1360.0
	var card := Control.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.size = Vector2(w, h)
	card.position = Vector2((vs.x - w) * 0.5, vs.y * 0.13)
	card.pivot_offset = Vector2(w * 0.5, h * 0.5)
	layer.add_child(card)
	# 圆框里的 3D 老鼠：独立小世界的 SubViewport，放在底图后面（底图圆框中间是透明的）
	# 2026-12-11 用户嫌看不清长相：改成脸部大特写（斜前方、补正面光、浅蓝底），不再整只缩在框里转圈
	var port := SubViewport.new()
	port.size = Vector2i(384, 384)
	port.transparent_bg = false
	port.own_world_3d = true
	port.msaa_3d = Viewport.MSAA_4X
	port.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	card.add_child(port)
	_portrait(port, kind)
	var circ := TextureRect.new()
	circ.texture = port.get_texture()
	circ.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	circ.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# 底图圆框的透明洞：中心 (0.251 宽, 0.50 高)，直径约 0.163 宽（用 alpha 量过），画面比洞略大，边缘压在金框下面
	var cd: float = w * 0.185
	circ.size = Vector2(cd, cd)
	circ.position = Vector2(w * 0.251 - cd * 0.5, h * 0.50 - cd * 0.5)
	card.add_child(circ)
	var back := TextureRect.new()
	back.texture = load(EVO_DIR + "new_species_card.png")
	back.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	back.size = Vector2(w, h)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(back)
	var t1: Label = a._text(int(w * 0.060), Color(1.0, 0.92, 0.35), 10)
	t1.text = "新物种！" + String(KINDS[kind]["name"])
	t1.position = Vector2(w * 0.42, h * 0.335)
	card.add_child(t1)
	var t2: Label = a._text(int(w * 0.030), Color(1, 1, 1), 7)
	t2.text = String(KINDS[kind]["skill"])
	t2.position = Vector2(w * 0.42, h * 0.475)
	card.add_child(t2)
	var t3: Label = a._text(int(w * 0.030), Color(0.75, 1.0, 0.55), 7)
	t3.text = "弱点：" + String(KINDS[kind]["weak"])
	t3.position = Vector2(w * 0.42, h * 0.565)
	t3.autowrap_mode = TextServer.AUTOWRAP_OFF
	card.add_child(t3)
	for lb in [t2, t3]:
		(lb as Label).add_theme_constant_override("outline_size", 7)
	card.scale = Vector2.ONE * 0.5
	card.modulate.a = 0.0
	var tw := card.create_tween()
	tw.tween_property(card, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(card, "modulate:a", 1.0, 0.12)
	tw.tween_interval(2.8)
	tw.tween_property(card, "position:y", card.position.y - 60.0, 0.22).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(card, "modulate:a", 0.0, 0.22)
	tw.tween_callback(card.queue_free)
	a._sfx_k("impactSoft_heavy", -2.0)
	if bool(a.demo):
		print("ZTEVO new_species ", kind, " t=", snappedf(float(a.clock), 0.1))


static func _portrait(port: SubViewport, kind: String) -> Node3D:
	# 新物种卡（以后小报、图鉴也用）的老鼠头像：同一只游戏里的 3D 老鼠，挂上这种进化的配件，脸朝镜头的半身特写
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.56, 0.80, 1.0)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.58, 0.66, 0.94)
	e.ambient_light_energy = 1.1
	e.tonemap_exposure = 0.94
	e.glow_enabled = false
	env.environment = e
	port.add_child(env)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-35, 25, 0)
	key.light_energy = 1.25
	port.add_child(key)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-10, 200, 0)   # 从镜头这边打过去的补光，脸不发黑
	fill.light_energy = 0.75
	port.add_child(fill)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-20, -150, 0)
	rim.light_energy = 0.6
	port.add_child(rim)
	var holder := Node3D.new()
	port.add_child(holder)
	var m: Node3D = load("res://assets/zt/c3_rat_v2.glb").instantiate()
	holder.add_child(m)
	var top: float = 0.0
	for n in m.find_children("*", "MeshInstance3D", true, false):
		var bx: AABB = (n as MeshInstance3D).get_aabb()
		top = maxf(top, bx.position.y + bx.size.y)
	m.scale = Vector3.ONE / maxf(top, 0.01)
	for n in m.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n
		for si in mi.mesh.get_surface_count():
			var sm: Material = mi.mesh.surface_get_material(si)
			if sm is StandardMaterial3D:
				var mm: StandardMaterial3D = (sm as StandardMaterial3D).duplicate()
				mm.albedo_color = mm.albedo_color * Color(1.25, 1.25, 1.3)   # 灰毛在小头像里偏黑，提亮一点
				mm.roughness = maxf(mm.roughness, 0.6)
				mi.set_surface_override_material(si, mm)
	dress(m, kind)
	var an: AnimationPlayer = m.find_child("AnimationPlayer", true, false)
	if an != null and an.has_animation("idle"):
		an.get_animation("idle").loop_mode = Animation.LOOP_LINEAR
		an.play("idle")
	var cam := Camera3D.new()
	cam.fov = 27.0 if kind != "stack" else 26.0   # 圆框在卡上只有约 100 像素：脸要占满圆框才看得清
	port.add_child(cam)
	if kind == "stack":
		for i in 3:
			var e2: Node3D = load("res://assets/zt/c3_rat_v2.glb").instantiate()
			holder.add_child(e2)
			e2.scale = m.scale * (0.92 - 0.06 * float(i))
			e2.position = Vector3(0, 0.62 + 0.58 * float(i), -0.08 * float(i % 2))
			e2.rotation_degrees.y = [12.0, -16.0, 6.0][i]
		cam.look_at_from_position(Vector3(2.0, 2.1, 5.4), Vector3(0, 1.3, 0.3))
	# 锅盖鼠正面会被锅盖整个挡住：转成侧身，露出脸和举着的锅盖
	var yaw0: float = -62.0 if kind == "lid" else (24.0 if kind == "deliv" else 8.0)
	if kind != "stack":
		# 鼠头在模型里约 (0, 0.8, 0.7)，跟着身体转角算出头的位置，镜头在它斜前方稍高处，框住头、耳朵和头上的配件
		var head: Vector3 = Vector3(0.0, 0.70, 0.74).rotated(Vector3.UP, deg_to_rad(yaw0 + 7.0))
		cam.look_at_from_position(head + Vector3(0.95, 0.38, 2.2), head)
	holder.rotation_degrees.y = yaw0
	var tw := holder.create_tween().set_loops()
	tw.tween_property(holder, "rotation_degrees:y", yaw0 + 14.0, 1.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(holder, "rotation_degrees:y", yaw0, 1.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	return holder


# ---------- 结算

func bonus() -> int:
	return samples * SAMPLE_GOLD if on else 0


func save(cfg: ConfigFile) -> void:
	if not on:
		return
	for k in seen_now:
		cfg.set_value("evo", "seen_" + k, true)
	for k in ORDER:
		var n: int = int(stat.get(k + "_kill", 0))
		if n > 0:
			cfg.set_value("evo", "kills_" + k, int(cfg.get_value("evo", "kills_" + k, 0)) + n)
	cfg.set_value("evo", "samples", int(cfg.get_value("evo", "samples", 0)) + samples)


func look(p: Vector3) -> void:
	if evocam and float(a.cam_focus_t) <= 0.2:
		a.cam_focus_p = p
		a.cam_focus_t = 2.2


func report() -> String:
	return "ZTEVO stat=" + JSON.stringify(stat) + " samples=" + str(samples)
