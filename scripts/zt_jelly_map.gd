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
	"jelly_cube": "kenney/cake.glb",          # 木箱 → 果冻方块（临时：草莓奶油蛋糕）
	"jelly_cube_small": "kenney/cupcake.glb", # 叠箱上面那只小箱 → 小果冻（临时：纸杯蛋糕）
	"pudding_bar": "",                                         # 长条岛台 → 布丁长条（临时：原岛台调成草莓奶油色）
	"jelly_bush": "",                                          # 草丛 → 果冻生菜丛（临时：原草丛调成青柠果冻绿）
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
	"香料市集": ["糖果市集", Color(1.00, 0.78, 0.87), Color(0.86, 0.38, 0.55), Color(1.00, 0.58, 0.72), Color(1.00, 0.79, 0.24), Color(1.00, 0.60, 0.74)],
	"奶酪地窖": ["软糖地窖", Color(0.84, 0.78, 0.98), Color(0.52, 0.38, 0.82), Color(0.72, 0.60, 0.96), Color(1.00, 0.79, 0.24), Color(0.70, 0.56, 0.98)],
	# 果冻足球（奶酪足球；换身果冻也用）2 张
	"绿茵厨房": ["抹茶球场", Color(0.82, 0.91, 0.64), Color(0.42, 0.60, 0.30), Color(0.68, 0.82, 0.50), Color(0.23, 0.65, 0.94), Color(0.66, 0.84, 0.42)],
	"炙热烤箱场": ["熔岩蛋糕场", Color(0.94, 0.70, 0.60), Color(0.48, 0.27, 0.20), Color(0.72, 0.44, 0.32), Color(0.91, 0.21, 0.31), Color(0.62, 0.36, 0.24)],
	# 收买鼠王（规则 ratking，底图是糖果争霸）
	"鼠王巢穴": ["鼠王巢穴", Color(0.96, 0.78, 0.58), Color(0.42, 0.26, 0.20), Color(0.66, 0.44, 0.30), Color(1.00, 0.79, 0.24), Color(0.98, 0.60, 0.30)],
}
const CREAM: Color = Color(1.00, 0.97, 0.91)
const CREAM2: Color = Color(0.99, 0.95, 0.88)


# 三面台面上的摆设（换掉锅、刀、砧板）：Kenney Food Kit 甜品，[文件, x 或 "L"/"R"+z, 高度, 转角]
# 位置沿用原来的摆设点，都在可走范围之外，不参与碰撞
const DRESS: Array = [
	["kenney/cake-birthday.glb", 0.62], ["kenney/sundae.glb", 0.70],
	["kenney/donut-sprinkles.glb", 0.22], ["kenney/cupcake.glb", 0.42],
	["kenney/cake.glb", 0.50], ["kenney/ice-cream-cup.glb", 0.40],
	["kenney/pudding.glb", 0.40], ["kenney/strawberry.glb", 0.34],
	["kenney/donut.glb", 0.22], ["kenney/cupcake.glb", 0.42],
	["kenney/waffle.glb", 0.12], ["kenney/cookie-chocolate.glb", 0.10],
]


static func theme(map_key: String) -> Dictionary:
	var m: Array = MAPS.get(map_key, MAPS["前厅备餐台"])
	var acc: Color = m[1]
	var white := Color(1, 1, 1)
	return {
		"name": m[0],
		"floor": [CREAM, CREAM2, acc, CREAM.lerp(acc, 0.55)],
		"kcol": {"wall": white.lerp(acc, 0.28), "tile": white.lerp(acc, 0.55), "trim": m[4],
			"c3cab": m[2], "c3door": m[3], "c3top": CREAM, "c3handle": Color(1.00, 0.79, 0.24),
			"c3brick": CREAM, "c3brick_d": acc.darkened(0.12)},
		"island_top": m[5], "island_side": Color(1.00, 0.96, 0.86),
		"bush": Color(0.95, 1.45, 0.85),
	}


# 槽位的模型：正式模型 > 临时顶替 > fallback（都是相对 assets/zt/ 的路径，和 zt_arena 的 _scene 一样）
static func file(slot: String, fallback: String) -> String:
	var own: String = DIR + slot + ".glb"
	if ResourceLoader.exists(A + own):
		return own
	var tmp: String = String(INTERIM.get(slot, ""))
	if tmp != "" and ResourceLoader.exists(A + tmp):
		return tmp
	return fallback


static func has_own(slot: String) -> bool:
	return ResourceLoader.exists(A + DIR + slot + ".glb")
