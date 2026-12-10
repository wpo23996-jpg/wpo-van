extends SceneTree
# 高光时刻自测：把本机所有战绩的高光重新算一遍打印出来（--dbg 另外打印每类事件数，--write 写回战绩列表）
const RP = preload("res://scripts/zt_replay.gd")
func _init() -> void:
	var t0 := Time.get_ticks_msec()
	for e in RP.load_log():
		var rp: Dictionary = RP.load_replay(String(e["id"]))
		if rp.is_empty():
			print("HL ", e["id"], " 读不出回放")
			continue
		if "--dbg" in OS.get_cmdline_user_args():
			var cnt: Dictionary = {}
			var me: int = int(rp["meta"]["info"].get("slot", 0))
			for ev in rp["events"]:
				var d: Dictionary = ev[2] if ev[2] is Dictionary else {}
				var key: String = str(ev[1]) + ("_me" if int(d.get("by", d.get("slot", -9))) == me else "")
				cnt[key] = int(cnt.get(key, 0)) + 1
			print("CNT ", e["id"], " ", cnt)
		print("HL ", e["id"], " ", e["mode"], " online=", e["online"], " win=", e["win"], " dur=", e["dur"], " -> ", RP.highlights(rp))
	print("ms ", Time.get_ticks_msec() - t0)
	if "--write" in OS.get_cmdline_user_args():   # 把重算的结果写回战绩列表（改了挑法后测试用）
		var list: Array = RP.load_log()
		for e in list:
			e["hl"] = RP.highlights(RP.load_replay(String(e["id"])))
		RP._save_log(list)
		print("written")
	quit()
