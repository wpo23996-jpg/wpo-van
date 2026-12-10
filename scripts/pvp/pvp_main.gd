extends Node3D
# 3v3 联机入口场景 zt_pvp.tscn。命令行：
#   服务器（云端，无界面）：godot --headless --path . res://zt_pvp.tscn -- --pvp=server [--port=24680] [--time=150]
#   手机/电脑客户端：      godot --path . res://zt_pvp.tscn -- --pvp=client --host=服务器地址 [--port=24680]
#   测试参数：--bot 机器人代打；--lag=150 --jitter=30 --loss=3 弱网模拟（往返毫秒、单向±毫秒、丢包百分比）；--log=文件 写实测数据

func _ready() -> void:
	var role: String = "client"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--pvp="):
			role = a.substr(6)
	if role == "bake":
		var cnt: int = await preload("res://scripts/pvp/pvp_layout.gd").bake(get_tree())
		print("PVP_BAKE %d layouts -> res://scripts/pvp/pvp_layouts.txt" % cnt)
		get_tree().quit()
		return
	var n: Node
	if role == "server":
		n = preload("res://scripts/pvp/pvp_server.gd").new()
	else:
		n = preload("res://scripts/pvp/pvp_client.gd").new()
	if role == "server":
		n.name = "Net"
		add_child(n)
	else:
		# 手机端挂在根节点上（/root/ZtNet），切到战斗场景也不断线
		n.name = "ZtNet"
		get_tree().root.add_child.call_deferred(n)
