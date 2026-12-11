extends RefCounted
# 新玩法 ⑤「收买鼠王」（2026-12-11 用户选定，规则以图解页 https://claude.ai/artifact/9vB1Bh3pX9RoWvfLert23U 为准）：
#   3v3 奶酪争霸（照常抢奶酪、攒 10 块守住就赢），地图中间多住着一只大鼠王。
#   走到鼠王旁边点「喂鼠王」把身上的奶酪喂给它；累计喂得多的一队雇到它，它去咬另一队；
#   对面在半路加价、累计喂得更多，它当场倒戈掉头咬回来。喂掉的奶酪就不算分了，所以要算账。
# 战斗场景 zt_arena 里 mode 仍是 "cheese"，rule == "ratking" 时由这里加上鼠王。
# 数字在 scripts/pvp/zt_king_k.gd（和联机服务器 pvp_king.gd 共用）。
# 画面部分（view_*）联机时也由 pvp_arena_link 按服务器快照调用。

const K = preload("res://scripts/pvp/zt_king_k.gd")

var a: Node = null
var pos: Vector3 = Vector3.ZERO
var yaw: float = 0.0
var fed: Array = [0, 0]        # 两队累计喂了几块（单机：0 = 蓝队/我方）
var owner: int = -1            # 谁雇着它：-1 没人，0 蓝队，1 红队
var bite_t: float = 0.0
var flip_at: Array = [-99.0, -99.0]   # 人机：每队上次把鼠王抢到手的时间（抢到后 15 秒内不再加价，免得两边一块一块无限拉锯把奶酪喂光）
var taps: int = 0              # 联机：点「喂鼠王」次数，pvp_arena_link 读走发给服务器
var stat: Dictionary = {"feed0": 0, "feed1": 0, "flip": 0, "bite0": 0, "bite1": 0}

var node: Node3D = null
var turn: Node3D = null
var anim: AnimationPlayer = null
var ring: MeshInstance3D = null
var tag: Label3D = null
var btn: Button = null
var moving: float = 0.0


func _init(arena: Node) -> void:
	a = arena


func setup() -> void:
	pos = a._cell_pos(K.NEST)
	var rd: Dictionary = a._spawn_rat(pos, 9999.0, 0.0)
	a.rats.erase(rd)   # 不走小老鼠的逻辑（不偷奶酪、打不死）
	node = rd["node"]
	turn = rd["turn"]
	anim = rd["anim"]
	node.scale = Vector3.ONE * K.SIZE
	# 小老鼠脚下的红色圈换成队伍色圈（没人雇 = 白色）
	var kids: Array = node.get_children()
	for i in range(maxi(0, kids.size() - 2), kids.size()):
		(kids[i] as Node3D).visible = false
	ring = a._ring(Color(1, 1, 1, 0.9), 0.78, 0.1)
	node.add_child(ring)
	tag = Label3D.new()
	tag.font = a.font
	tag.font_size = 54
	tag.pixel_size = 0.0085
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.no_depth_test = true
	tag.outline_size = 12
	tag.outline_modulate = Color(0.06, 0.05, 0.14)
	tag.render_priority = 3
	a.add_child(tag)
	_build_button()
	view_tag(0, 0, -1)


func _build_button() -> void:
	# 站到鼠王旁边、身上有奶酪时出现（和守卫战造炮塔按钮同一个样式），点一下喂 1 块
	btn = Button.new()
	btn.text = "喂鼠王"
	btn.set_meta("zl_maxw", 146.0)   # 外语按钮字在奶酪图标右边缩字
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_override("font", a.font)
	btn.add_theme_font_size_override("font_size", 26)
	btn.add_theme_color_override("font_color", Color(1, 1, 1))
	btn.add_theme_color_override("font_outline_color", Color(0.1, 0.08, 0.2))
	btn.add_theme_constant_override("outline_size", 8)
	for st in ["normal", "hover", "pressed"]:
		var sb: StyleBoxFlat = a._flat(Color(0.98, 0.72, 0.15), 18, Color(0.08, 0.08, 0.16), 4)
		sb.border_width_bottom = 9
		sb.content_margin_left = 64.0   # 左边放奶酪图标
		btn.add_theme_stylebox_override(st, sb)
	btn.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	btn.position = Vector2(-110, -118)
	btn.size = Vector2(220, 72)
	btn.pivot_offset = Vector2(110, 36)
	var pic := TextureRect.new()
	pic.texture = a.cheese_icon
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.position = Vector2(10, 8)
	pic.size = Vector2(52, 52)
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(pic)
	btn.button_down.connect(a._squash.bind(btn, true))
	btn.button_up.connect(a._squash.bind(btn, false))
	btn.pressed.connect(_on_btn)
	btn.visible = false
	a.ui.add_child(btn)


func _on_btn() -> void:
	taps += 1
	if a.net == null:
		feed(a.chef)


func units() -> Array:
	var out: Array = [a.chef]
	out.append_array(a.bots)
	return out


func team_of(u: Dictionary) -> int:
	return a._fat_team(u)


func in_range(u: Dictionary) -> bool:
	return (u["pos"] as Vector3).distance_to(pos) < K.FEED_R


# 喂 1 块：返回是否喂成
func feed(u: Dictionary) -> bool:
	if float(u.get("down", 0.0)) > 0.0 or int(u.get("carry", 0)) <= 0 or not in_range(u):
		return false
	if float(u.get("feed_t", -9.0)) > a.clock - K.FEED_CD:
		return false
	u["feed_t"] = a.clock
	var t: int = team_of(u)
	u["carry"] = int(u["carry"]) - 1
	if t == 0:
		a.held = maxi(0, a.held - 1)
	else:
		a.held_e = maxi(0, a.held_e - 1)
	fed[t] += 1
	stat["feed%d" % t] += 1
	view_feed(u["pos"], t)
	var was: int = owner
	if fed[t] > fed[1 - t]:
		owner = t
	if owner != was:
		stat["flip"] += 1
		flip_at[t] = a.clock
		view_flip(owner, was, true)
	return true


# 每帧（单机）：鼠王追人咬人、按钮显示、头顶出价牌
func frame(dt: float) -> void:
	bite_t = maxf(0.0, bite_t - dt)
	var target: Vector3 = a._cell_pos(K.NEST)
	var prey: Dictionary = {}
	if owner >= 0:
		var bd: float = K.CHASE_R
		for u in units():
			if team_of(u) == owner or float(u.get("down", 0.0)) > 0.0 or a._hid(u):
				continue
			var d: float = (u["pos"] as Vector3).distance_to(pos)
			if d < bd:
				bd = d
				prey = u
		if not prey.is_empty():
			target = prey["pos"]
	var to: Vector3 = target - pos
	to.y = 0.0
	var stop: float = K.BITE_R - 0.4 if not prey.is_empty() else 0.3
	var mv: float = 0.0
	if to.length() > stop:
		var step: float = minf(K.SPEED * dt, to.length() - stop)
		pos = a._push_out(pos + to.normalized() * step, 0.9)
		mv = K.SPEED
	if to.length() > 0.1:
		yaw = lerp_angle(yaw, atan2(to.x, to.z), 1.0 - exp(-dt * 8.0))
	if not prey.is_empty() and (prey["pos"] as Vector3).distance_to(pos) < K.BITE_R and bite_t <= 0.0:
		bite_t = K.BITE_CD
		_bite(prey)
	view_body(pos, yaw, mv, dt)
	view_tag(fed[0], fed[1], owner)
	view_button(a.chef)
	# 人机喂鼠王（bot_plan 里决定要喂的人，走到跟前自己喂）
	for b in a.bots:
		if bool(b.get("king_feed", false)) and in_range(b):
			feed(b)


func _bite(u: Dictionary) -> void:
	var dir: Vector3 = (u["pos"] as Vector3) - pos
	dir.y = 0.0
	dir = dir.normalized() if dir.length() > 0.01 else Vector3(1, 0, 0)
	stat["bite%d" % team_of(u)] += 1
	view_bite(u["pos"])
	if is_same(u, a.chef):
		a.chef["push"] = dir * K.BITE_KNOCK
		a._chef_hurt(K.BITE_DMG)
	else:
		a._bot_hurt(u, K.BITE_DMG * a.BOT_HP / 100.0, dir * K.BITE_KNOCK, false)


# 人机：要不要去喂（返回空 = 不管鼠王，按奶酪争霸原来的打法）
func bot_plan(b: Dictionary) -> Dictionary:
	b["king_feed"] = false
	var t: int = team_of(b)
	if int(b.get("carry", 0)) <= 0 or float(b.get("down", 0.0)) > 0.0 or owner == t:
		return {}
	var team_carry: int = 0
	var threat: bool = false
	for u in units():
		if team_of(u) != t:
			continue
		team_carry += int(u.get("carry", 0))
		if owner == 1 - t and float(u.get("down", 0.0)) <= 0.0 and (u["pos"] as Vector3).distance_to(pos) < 10.0:
			threat = true
	var need: int = fed[1 - t] - fed[t] + 1
	var want: bool = false
	var richest: bool = true   # 队里（人机里）身上奶酪最多的那个
	for o in a.bots:
		if not is_same(o, b) and int(o["team"]) == int(b["team"]) and int(o.get("carry", 0)) > int(b.get("carry", 0)):
			richest = false
	if a.clock - float(flip_at[t]) < 15.0:
		return {}
	if owner == 1 - t:
		# 鼠王在帮对面、正冲着我们来：差价不大、队里奶酪够，就派离鼠王最近的人去加价
		# （实测：要求“队里奶酪 ≥ 差价+2”时被咬的一队奶酪老掉光，整局抢不回来，所以够差价就去）
		want = (threat or team_carry >= need + 2) and need <= 4 and team_carry >= need
	elif owner < 0:
		# 没人雇：本队奶酪多（≥5）的时候，身上最多的人机花 1 块雇它去咬对面
		want = richest and team_carry >= 3 and int(b.get("carry", 0)) >= 1
		if a.fat_show >= 0.0 and t == 1:
			want = int(b.get("carry", 0)) >= 1   # 录屏演示（--show=king）：对面先去雇鼠王，拍它冲过来、我们加价让它倒戈
	if not want:
		return {}
	for o in (a.bots if owner == 1 - t else []):
		if not is_same(o, b) and int(o["team"]) == int(b["team"]) and int(o.get("carry", 0)) > 0 and float(o.get("down", 0.0)) <= 0.0 \
				and (o["pos"] as Vector3).distance_to(pos) < (b["pos"] as Vector3).distance_to(pos) - 0.5:
			return {}   # 让离得更近的队友去
	b["king_feed"] = true
	return {"goal": pos, "stop": 1.2, "engage": 1.5, "chase": false}


# 演示（--demo）：鼠王被对面雇着、我身上奶酪够加价时，走过去点「喂鼠王」；返回 true 表示这一帧接管了主厨
func demo(_dt: float) -> bool:
	var c: Dictionary = a.chef
	if owner != 1 or float(c.get("down", 0.0)) > 0.0:
		return false
	var need: int = fed[1] - fed[0] + 1
	if int(c.get("carry", 0)) < need or a.clock - float(flip_at[0]) < 15.0:
		return false
	var to: Vector3 = pos - (c["pos"] as Vector3)
	to.y = 0.0
	if to.length() < K.FEED_R - 0.6:
		a.joy = Vector2.ZERO
		if btn != null and btn.visible:
			btn.emit_signal("button_down")
			btn.emit_signal("pressed")
			btn.emit_signal("button_up")
		return true
	a.joy = Vector2(to.x, to.z).normalized()
	return true


# ---------------- 画面（单机和联机共用） ----------------

func view_body(at: Vector3, y: float, speed: float, dt: float) -> void:
	if node == null:
		return
	node.position = at
	if turn != null:
		turn.rotation = Vector3(0.0, y, 0.0)
	moving = lerpf(moving, speed, 1.0 - exp(-dt * 8.0))
	if anim != null:
		var want: String = "walk" if moving > 0.8 else ("idle" if anim.has_animation("idle") else "walk")
		if anim.current_animation != "attack" and anim.current_animation != want:
			anim.play(want, 0.15)
	if tag != null:
		tag.position = at + Vector3(0, 4.6, 0)   # 抬到大家头顶血条上面，不被挡


func view_tag(mine: int, enemy: int, own_local: int) -> void:
	if tag == null:
		return
	tag.text = "鼠王  %d : %d" % [mine, enemy]
	var col: Color = Color(1, 1, 1) if own_local < 0 else (Color(0.45, 0.75, 1.0) if own_local == 0 else Color(1.0, 0.45, 0.4))
	tag.modulate = col
	if ring != null:
		ring.material_override = a._fx_mat(Color(col.r, col.g, col.b, 0.9), false)


func view_button(me: Dictionary) -> void:
	if btn == null:
		return
	var show: bool = float(me.get("down", 0.0)) <= 0.0 and int(me.get("carry", 0)) > 0 and (me["pos"] as Vector3).distance_to(pos) < K.FEED_R
	btn.visible = show


func view_feed(from: Vector3, team_local: int) -> void:
	a._burst(pos + Vector3(0, 1.4, 0), Color(1.0, 0.85, 0.3), 10, 4.0)
	a._pop(from + Vector3(0, 2.0, 0), "喂鼠王 +1", Color(1.0, 0.86, 0.3) if team_local == 0 else Color(1.0, 0.55, 0.45), false)
	a._sfx("coin")


func view_flip(own_local: int, was_local: int, say: bool) -> void:
	if own_local < 0:
		return
	a._wave_ring(pos, Color(0.45, 0.75, 1.0) if own_local == 0 else Color(1.0, 0.45, 0.4), 3.0)
	a._pop(pos + Vector3(0, 3.6, 0), "倒戈！" if was_local >= 0 else "收买成功！", Color(1.0, 0.9, 0.4), true)
	a._sfx("boom")
	if say:
		if own_local == 0:
			a._say("鼠王倒戈了！现在帮我们咬对面" if was_local >= 0 else "鼠王被我们收买了！它去咬对面")
		else:
			a._say("鼠王倒戈了！它冲我们来了，快喂奶酪抢回来" if was_local >= 0 else "鼠王被对面收买了！快喂奶酪抢回来")


func view_bite(at: Vector3) -> void:
	if anim != null and anim.has_animation("attack"):
		anim.play("attack", 0.05)
		anim.queue("idle" if anim.has_animation("idle") else "walk")
	a._burst(at + Vector3(0, 1.0, 0), Color(1.0, 0.4, 0.35), 10, 5.0)
	a.shake = maxf(float(a.shake), 0.12)
