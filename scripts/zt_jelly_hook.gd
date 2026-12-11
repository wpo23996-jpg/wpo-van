extends Node
# 界面果冻化（2026-12-12，用户要求“各个按键都要像果冻一样 Q 弹”）：自动加载。
# 任何页面里出现的按钮（菜单、弹窗、排位、回放、捏角色、联机、战斗内）只要自己没接按压动效，就自动接上
# zt_jelly_press.gd 的果冻压扁回弹。已经自己接了的（button_down 上有连接）不重复接。
# 不想要的按钮设 meta "jp_skip" 即可。
const JellyPress = preload("res://scripts/zt_jelly_press.gd")


func _ready() -> void:
	get_tree().node_added.connect(_on_added)


func _on_added(n: Node) -> void:
	if n is BaseButton:
		# 等这一帧把信号都接完再看（很多按钮是先 add_child 再 connect）
		_check.call_deferred(n)


func _check(b: BaseButton) -> void:
	if not is_instance_valid(b) or b.has_meta("jp_skip") or b.has_meta("jp_hooked"):
		return
	b.set_meta("jp_hooked", true)
	if not b.button_down.get_connections().is_empty():
		return   # 自己有按压动效（大厅 _btn/_vtap、战斗 _squash 等），已经走 JellyPress
	if b.size.x > 700.0 or b.size.y > 420.0:
		return   # 整屏/大片的透明点击层（点空白关弹窗、点屏幕挣扎）不压扁
	var target: Control = b
	# 透明按钮盖在一块图上（自己看不见）：压扁它下面那块图
	var p := b.get_parent()
	if b is Button and (b as Button).flat and p is Control and not (p is Container) and (p as Control).size.distance_to(b.size) < 6.0 and (p as Control).size.x <= 700.0:
		target = p
	b.button_down.connect(func() -> void: JellyPress.press(target))
	b.button_up.connect(func() -> void: JellyPress.release(target))
