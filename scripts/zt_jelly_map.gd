extends RefCounted
# 战斗地图果冻主题（2026-12-12 用户：地图美术要重新设计、符合果冻主题）
# 只换"长什么样"：地砖/墙/柜子配色、障碍物模型、台面摆设。地图尺寸、格子布局、碰撞、镜头、灯光都不动。
# 关掉：--nojellymap（回到原来的厨房配色和模型）。2D 回退（--map=2d / --art=legacy）不受影响。
#
# 模型的优先顺序（每一样都一样）：
#   1. assets/zt/jelly_map/<槽位>.glb —— 用户按出图清单用 TRELLIS.2 做的正式模型，放进去就自动换上
#   2. 临时顶替：Kenney Food Kit（CC0）里形状相近的甜品
#   3. 原来的厨房模型
# 配色取自界面画风规范（zt_jelly_ui/画风规范.md）的果冻色。

const A: String = "res://assets/zt/"
const DIR: String = "jelly_map/"   # 相对 A

# 槽位 -> 临时顶替的现成模型（相对 assets/zt/，空 = 没有合适的，继续用原模型并调色）
const INTERIM: Dictionary = {
	"jelly_cube": "tt/cake_strawberry.glb",          # 木箱 → 果冻方块（临时：Tiny Treats 蛋糕，按图换口味，见 CAKE）
	"jelly_cube_small": "tt/cupcake.glb",             # 叠箱上面那只小箱 → 小软糖（临时：纸杯蛋糕）
	"pudding_bar": "",                                 # 长条岛台 → 布丁长条（临时：原岛台调成果冻上层 + 奶油底）
	"jelly_bush": "",                                  # 草丛 → 果冻生菜丛（临时：原草丛调色）
	"candy_pickup": "tt/macaron_yellow.gltf",         # 糖果争霸拾取物 → 糖果（临时：黄色马卡龙，保持和原来奶酪一样的黄色好认）
	"pudding_pot": "kenney/pudding.glb",              # 场中金锅 → 金色布丁（临时：Kenney 布丁，代码照旧上金色）
	"jelly_altar": "tt/pastry_stand_B_decorated.gltf", # 守卫战奶酪台 → 布丁台（临时：甜品展示架）
	"jelly_ball": "",                                  # 足球 → 果冻球（没有合适的圆球甜品，先不换）
}
# 木箱位置的蛋糕口味（临时素材时按图换，和地砖色拉开）
# 木箱位置的蛋糕口味（临时素材时按图换，和地面色拉开：棕色地面不用巧克力蛋糕）
const CAKE: Dictionary = {"焦糖后巷": "tt/cake_birthday.glb", "金汤大厅": "tt/cake_birthday.glb", "深夜总厨房": "tt/cake_birthday.glb",
	"鼠王巢穴": "tt/cake_birthday.glb", "冷库通道": "tt/cake_chocolate.glb", "奶酪地窖": "tt/cake_chocolate.glb", "海鲜档口": "tt/cake_chocolate.glb"}
# 地面色（2026-12-12 对照同类商业手游实机：荒野乱斗糖果乐园、CookieRun: OvenSmash）：
# 地面用压暗、低饱和、和主色互补的一种颜色，砖之间只差一点点；障碍物、草丛比地面亮、比地面艳，一眼跳出来。
# 之前是奶油 + 果冻色的高对比棋盘，比障碍物还抢眼，障碍物（粉）又和地砖（粉）混在一起。
const GROUND: Dictionary = {
	"前厅备餐台": Color(0.40, 0.64, 0.64), "烧烤后巷": Color(0.52, 0.36, 0.28), "冷库通道": Color(0.56, 0.52, 0.74),
	"面点工坊": Color(0.54, 0.38, 0.30), "海鲜档口": Color(0.74, 0.60, 0.44), "深夜总厨房": Color(0.30, 0.28, 0.50),
	"金汤大厅": Color(0.48, 0.33, 0.26), "香料市集": Color(0.263, 0.549, 0.543), "奶酪地窖": Color(0.34, 0.44, 0.60),
	"绿茵厨房": Color(0.48, 0.66, 0.42), "炙热烤箱场": Color(0.40, 0.26, 0.22), "鼠王巢穴": Color(0.42, 0.30, 0.42),
}


# 每张地图一个主题，键是 zt_arena.gd STAGE_NAMES 里的原名（显示名已由界面线程改成果冻名，见注释）。
# [果冻名, 地砖果冻色, 柜身, 柜门, 顶线, 岛台顶层果冻色]；岛台顶层要和地砖色拉开（暖色图用巧克力/草莓色），不然岛台融进地里；墙、墙砖、矮墙底边由地砖色推出来
const MAPS: Dictionary = {
	# 布丁保卫战（守卫战）6 张
	"前厅备餐台": ["果冻甜品台", Color(1.00, 0.78, 0.87), Color(0.86, 0.38, 0.55), Color(1.00, 0.58, 0.72), Color(0.91, 0.21, 0.31), Color(1.00, 0.60, 0.74)],
	"烧烤后巷": ["焦糖后巷", Color(0.95, 0.66, 0.36), Color(0.80, 0.48, 0.22), Color(0.96, 0.68, 0.38), Color(0.50, 0.28, 0.16), Color(0.52, 0.30, 0.18)],
	"冷库通道": ["冰淇淋冷库", Color(0.76, 0.90, 1.00), Color(0.36, 0.62, 0.90), Color(0.66, 0.84, 1.00), Color(1.00, 0.49, 0.69), Color(0.62, 0.90, 0.86)],
	"面点工坊": ["蛋糕烘焙坊", Color(1.00, 0.84, 0.34), Color(0.96, 0.64, 0.24), Color(1.00, 0.82, 0.45), Color(0.91, 0.21, 0.31), Color(1.00, 0.55, 0.70)],
	"海鲜档口": ["汽水码头", Color(0.66, 0.84, 0.98), Color(0.20, 0.52, 0.86), Color(0.45, 0.72, 0.98), Color(1.00, 0.79, 0.24), Color(0.40, 0.72, 0.98)],
	"深夜总厨房": ["午夜糖果厂", Color(0.78, 0.70, 0.96), Color(0.42, 0.30, 0.72), Color(0.62, 0.50, 0.92), Color(1.00, 0.49, 0.69), Color(0.70, 0.56, 0.98)],
	# 糖果争霸（奶酪争霸；果冻大乱炖、百变果冻锅也用这几张）3 张
	"金汤大厅": ["金色布丁厅", Color(1.00, 0.76, 0.30), Color(0.88, 0.58, 0.20), Color(1.00, 0.78, 0.40), Color(0.50, 0.28, 0.16), Color(0.62, 0.34, 0.16)],
	# 样板图（2026-12-12 用户嫌“格格不入”）：一个主色（青地面）+ 三个点缀色（草莓粉、奶油、柠檬黄），边墙柜子压成同色系深青，不再一圈粉紫
	"香料市集": ["糖果市集", Color(1.00, 0.78, 0.87), Color(0.15, 0.34, 0.36), Color(0.21, 0.44, 0.45), Color(1.00, 0.79, 0.24), Color(1.00, 0.60, 0.74)],
	"奶酪地窖": ["软糖地窖", Color(0.84, 0.78, 0.98), Color(0.52, 0.38, 0.82), Color(0.72, 0.60, 0.96), Color(1.00, 0.79, 0.24), Color(0.70, 0.56, 0.98)],
	# 果冻足球（奶酪足球；换身果冻也用）2 张
	"绿茵厨房": ["抹茶球场", Color(0.82, 0.91, 0.64), Color(0.42, 0.60, 0.30), Color(0.68, 0.82, 0.50), Color(0.23, 0.65, 0.94), Color(0.66, 0.84, 0.42)],
	"炙热烤箱场": ["熔岩蛋糕场", Color(0.94, 0.70, 0.60), Color(0.48, 0.27, 0.20), Color(0.72, 0.44, 0.32), Color(0.91, 0.21, 0.31), Color(0.62, 0.36, 0.24)],
	# 收买鼠王（规则 ratking，底图是糖果争霸）
	"鼠王巢穴": ["鼠王巢穴", Color(0.96, 0.78, 0.58), Color(0.42, 0.26, 0.20), Color(0.66, 0.44, 0.30), Color(1.00, 0.79, 0.24), Color(0.98, 0.60, 0.30)],
}
# 岛台顶层：默认用亮的主色；主色和地面同色系的图单独给（抹茶球场绿地配草莓粉）
const ISLAND_TOP: Dictionary = {"绿茵厨房": Color(1.00, 0.62, 0.76), "冷库通道": Color(0.62, 0.92, 0.86), "奶酪地窖": Color(1.00, 0.80, 0.36),
	"香料市集": Color(1.00, 0.66, 0.80), "前厅备餐台": Color(1.00, 0.66, 0.80)}
# 果冻件按图换色（键是 zt_arena 里 jtheme 的 "jelly_<模型名>"）：参考荒野乱斗糖果乐园，一张图里障碍物用 3 种互相跳开的颜色
# （草丛粉、方块一种、长条一种），不要全图一个粉。没写的图保持模型原色（粉方块、粉长条）
const JELLY_COLORS: Dictionary = {
	"香料市集": {"jelly_jelly_cube": Color(1.00, 0.79, 0.24), "jelly_pudding_bar": Color(1.00, 0.49, 0.69),
		"bush_hi": Color(1.00, 0.88, 0.94), "bush_lo": Color(1.00, 0.66, 0.80)},   # 草丛暗端别发紫（原来后排一溜紫色像脏了）   # 方块柠檬黄、长条草莓粉（不再用蓝和橙：一张图颜色太多）
}
# 用户出的地面贴图（floor_candy.jpg）的平均色（sRGB），用来把贴图调成每张图自己的地面色
const FLOOR_TEX_MEAN: Color = Color(0.263, 0.549, 0.543)
const CREAM: Color = Color(1.00, 0.97, 0.91)
const CREAM2: Color = Color(0.99, 0.95, 0.88)


# 三面台面上的摆设（换掉锅、刀、砧板）：Tiny Treats 甜品（CC0），[文件, 高度]；位置沿用原来的摆设点，都在可走范围之外
const DRESS: Array = [
	["tt/cake_birthday.glb", 0.50], ["tt/pastry_stand_A_decorated.gltf", 0.40], ["tt/donut_pink.glb", 0.22],
	["tt/cupcake.glb", 0.42], ["tt/cookie_jar.gltf", 0.55], ["tt/macaron_pink.gltf", 0.22],
	["tt/cinnamon_roll.glb", 0.30], ["tt/cake_strawberry_slic.glb", 0.34], ["tt/waffle_stacked.glb", 0.24],
	["tt/cream_puff.gltf", 0.30], ["tt/donut_chocolate.glb", 0.22], ["tt/macaron_blue.gltf", 0.22],
]


static func theme(map_key: String) -> Dictionary:
	var m: Array = MAPS.get(map_key, MAPS["前厅备餐台"])
	var acc: Color = m[1]
	var gr: Color = GROUND.get(map_key, Color(0.40, 0.64, 0.64))
	var white := Color(1, 1, 1)
	var t: Dictionary = {
		"name": m[0],
		# 地砖：[砖, 隔一块的砖, 条带砖, 砖缝]，都从地面色推出来，差别很小
		"floor": [gr, gr.lightened(0.05), gr.lerp(acc, 0.22).darkened(0.04), gr.darkened(0.09)],
		"kcol": {"wall": white.lerp(acc, 0.28), "tile": white.lerp(acc, 0.55), "trim": m[4],
			"c3cab": m[2], "c3door": m[3], "c3top": CREAM, "c3handle": Color(1.00, 0.79, 0.24),
			"c3brick": CREAM, "c3brick_d": acc.darkened(0.12)},
		"island_top": ISLAND_TOP.get(map_key, acc.lightened(0.08)),   # 岛台顶层：亮的主色（地面变暗后，主色本身就和地面拉得开）
		"island_side": Color(1.00, 0.96, 0.86),
		"bush": Color(0.80, 1.40, 1.15),   # 草丛调成薄荷糖绿（正式果冻生菜丛到了就不走这里）
		# 草丛重新上色成棉花糖色（亮/暗两端）：青绿色地面配粉，棕/紫地面配薄荷，和地面拉开
		"bush_hi": Color(1.00, 0.84, 0.93) if gr.g > gr.r else Color(0.80, 1.00, 0.91),
		"bush_lo": Color(0.92, 0.46, 0.68) if gr.g > gr.r else Color(0.32, 0.74, 0.64),
		"key": map_key,
	}
	t.merge(JELLY_COLORS.get(map_key, {}))
	return t


# 槽位的模型：正式模型 > 临时顶替 > fallback（都是相对 assets/zt/ 的路径，和 zt_arena 的 _scene 一样）
static func file(slot: String, fallback: String) -> String:
	var own: String = DIR + slot + ".glb"
	if ResourceLoader.exists(A + own):
		return own
	var tmp: String = String(INTERIM.get(slot, ""))
	if tmp != "" and ResourceLoader.exists(A + tmp):
		return tmp
	return fallback


# 木箱：正式果冻方块 > 这张图的蛋糕口味 > 通用临时蛋糕
static func cube(t: Dictionary, fallback: String) -> String:
	if has_own("jelly_cube"):
		return DIR + "jelly_cube.glb"
	var c: String = String(CAKE.get(String(t.get("key", "")), ""))
	if c != "" and ResourceLoader.exists(A + c):
		return c
	return file("jelly_cube", fallback)


static func has_own(slot: String) -> bool:
	return ResourceLoader.exists(A + DIR + slot + ".glb")
