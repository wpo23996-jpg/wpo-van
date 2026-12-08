extends RefCounted
# what the player keeps between sessions: unlocked levels, stars, best runs, whether the tutorial was done
const PATH: String = "user://kitchen_save.cfg"
static var d: Dictionary = {}
static var loaded: bool = false


static func ensure() -> void:
	if loaded:
		return
	loaded = true
	d = {"unlocked": 1, "stars": [0, 0, 0, 0, 0], "endless": 0, "challenge": 0, "tutorial": false}
	var cf := ConfigFile.new()
	if cf.load(PATH) == OK:
		for k in d.keys():
			d[k] = cf.get_value("save", k, d[k])


static func take(k: String) -> Variant:
	ensure()
	return d[k]


static func put(k: String, v: Variant) -> void:
	ensure()
	d[k] = v
	var cf := ConfigFile.new()
	for kk in d.keys():
		cf.set_value("save", kk, d[kk])
	cf.save(PATH)
