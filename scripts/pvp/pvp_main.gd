extends Node3D
# 3v3 联机入口场景 zt_pvp.tscn。命令行：
#   排位中心（只在悉尼一台）：godot --headless --path . res://zt_pvp.tscn -- --pvp=rank --rank-dir=/var/lib/ztrank --geo=国家IP表.csv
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
	if role == "rank":
		var rk: Node = load("res://scripts/pvp/pvp_rank_server.gd").new()
		rk.name = "Rank"
		add_child(rk)
		return
	# 测试：机器人手机端也登录排位中心，拿到入场券再去排队
	for a2 in OS.get_cmdline_user_args():
		if a2.begins_with("--rank-server=") and role == "client":
			var rk: Node = load("res://scripts/pvp/pvp_rank_client.gd").find(get_tree())
			var fresh: Array = [false]   # 等排位中心回话（存档里可能有上一轮的旧券）
			rk.connect("me_changed", func() -> void: fresh[0] = true)
			for k in 100:
				await get_tree().create_timer(0.1).timeout
				if fresh[0] and String(rk.call("ticket_now")) != "":
					break
			print("PVP_CLIENT rank ticket=", String(rk.call("ticket_now")) != "", " me=", JSON.stringify(rk.get("me")))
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
