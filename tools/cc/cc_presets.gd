extends SceneTree
# 把 ZtCC.PRESETS 写成 hero.json 文件（测试用）：--dir=输出目录
func _initialize() -> void:
	var dir: String = "/tmp/cc/presets"
	for s in OS.get_cmdline_user_args():
		if s.begins_with("--dir="): dir = s.substr(6)
	DirAccess.make_dir_recursive_absolute(dir)
	var i := 0
	for p in ZtCC.PRESETS:
		var f := FileAccess.open("%s/p%d.json" % [dir, i], FileAccess.WRITE)
		f.store_string(JSON.stringify(ZtCC.make_def(p[1], String(p[0])), "  "))
		f.close()
		i += 1
	print("PRESETS ", i)
	quit()
