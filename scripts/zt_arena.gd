extends Node3D
const JellyPress = preload("res://scripts/zt_jelly_press.gd")
const JellySkin = preload("res://scripts/zt_jelly_skin.gd")
# The bright block-built battlefield. One scene, two ways to play:
#   guard  - rats run from their holes to the cheese store; build turrets on the marked pads and fight beside them
#   cheese - a golden pot in the middle throws out cheese; hold ten pieces through a countdown while poison fog closes in
# Every map is a grid of text. Each letter becomes a block, loaded from assets/zt/<name>.glb when that file
# exists and built from simple rounded shapes in the same colours when it does not.

const SAD_POSE = preload("res://scripts/zt_sad_pose.gd")
const Outfit = preload("res://scripts/zt_skin.gd")
const STEW = preload("res://scripts/zt_stew.gd")   # 新玩法「把对手下锅」（rule == "stew"）
const JellyMap = preload("res://scripts/zt_jelly_map.gd")
var jtheme: Dictionary = {}   # 地图果冻主题（zt_jelly_map.gd）；空 = 原厨房配色（--nojellymap、2D 回退）
var kcol: Dictionary = {}     # KCOL 的副本，果冻主题按图覆盖颜色
var rule: String = ""   # 3v3 规则变体：""=原玩法，"stew"=把对手下锅（mode 仍是 cheese）
var stew = null
const BREW = preload("res://scripts/zt_brew.gd")   # 新玩法「大锅换规则」（rule == "brew"）
var brew = null
const KING = preload("res://scripts/zt_ratking.gd")   # 新玩法「收买鼠王」（rule == "ratking"）
var king = null
const SWAP = preload("res://scripts/zt_swap.gd")   # 新玩法「换身汤」（rule == "swap"，mode 仍是 soccer）
var swap = null
var jelly = null   # 果冻身体（试做，scripts/zt_jelly.gd）：只在单机人机局开；--nojelly 关掉对比
const FAT = preload("res://scripts/pvp/zt_fat.gd")   # 新玩法「越吃越胖」的数字（单机、服务器、手机预测共用）
var fat_doors: Dictionary = {}   # 越吃越胖：窄门格（胖子会卡住）
var fat_show: float = -1.0   # 测试录屏用（--show=fat）：主厨直接带 8 块奶酪，走去挤窄门、再去撞人
var fat_stat: Dictionary = {"bump": 0, "spit": 0, "door": 0, "max": 0}   # 测试日志用
const A: String = "res://assets/zt/"
const SAVE: String = "user://zt_save.cfg"
var COLS: int = 12             # 奶酪争霸 3v3 大地图时在 _ready 里改成 20 × 11，其余模式不变
var ROWS: int = 7
const CELL: float = 2.0
const CHEF_SCALE: float = 1.28
const RAT_SCALE: float = 1.08
const REACH: float = 3.0

# . floor  I island  C crate  B bush  P turret pad  S rat hole  G cheese store  H chef  O pot
const GUARD_MAPS: Array = [
	["...B.I.I.B..", ".......P....", "S..C....P..G", ".....H......", "S..C.......G", "............", "...B.I.I.B.."],
	["S...I...P..B", "............", "...P..C..I.G", "......H.....", "...P..C..I.G", "............", "S...I...P..B"],
	[".B..I..P..B.", "............", "S...C....P.G", "...P..H.....", "S...C....P.G", "............", ".B..I..P..B."],
	["S..I...P...B", "............", "..P..B..C..G", ".....H......", "..P..B..C..G", "............", "S..I...P...B"],
	[".B..I..I..B.", "S..P....P...", ".....C.....G", ".....H......", ".....C.....G", "S..P....P...", ".B..I..I..B."],
	["S...I..P...B", "..P.........", "....C..C...G", ".....H......", "....C..C...G", "..P.........", "S...I..P...B"]]
const CHEESE_MAPS: Array = [
	["..I..C...I..", "............", ".C........C.", "....H.O.....", ".C........C.", "............", "..I..C...I.."],
	[".B..I..I..B.", "............", ".C........C.", "....H.O.....", ".C........C.", "............", ".B..I..I..B."],
	["..C..I...C..", "............", ".I........I.", "....H.O.....", ".I........I.", "............", "..C..I...C.."]]
# 奶酪争霸 3D 场景的障碍物布局（第四轮，按目标图的紧凑战斗区）。主角出生格 (4,3)、汤锅 (6,3)、地图边界与原来相同。
# 四张岛台（I，横向两格连成一张）对称围住金锅；木箱（C 成对木箱、T 双层叠箱，可打碎）贴着岛台或通道边；
# 出生点和金锅周围一格留空。不再使用花坛、矮墙、蜂蜜罐（J/L/B 的搭建代码保留，地图里不出现）。
# 2D 回退（--map=2d）的底图上画的是原来的障碍物，所以 2D 仍用上面的 CHEESE_MAPS。
# 2026-12-09 照参考影片：3v3 的地图比一屏大，镜头跟着主角走。20 × 11 格，金锅在正中（第 10 列第 5 行），两队出生点左右对称
# 2026-12-10 用户要求 3v3 地图再变大：奶酪争霸 20 × 11 → 24 × 13（金锅仍在 x = 1 米，两队关于金锅对称）
# 2026-12-11 新玩法「越吃越胖」：去掉两张岛台缝正上方 / 正下方的木箱（第 3、11 行第 13 列），岛台中间的一格缝才是能穿过去的窄门（胖子会卡住）
const CHEESE_MAP_BIG: Array = [
	"..ggg...................",
	"..gg..BB.gg.T....BB.....",
	"......B...........B.....",
	".C....gg..II.II........C",
	"....CC.g...........CC...",
	"..B...................B.",
	".......H....O...........",
	"..B...................B.",
	"....CC..........g..CC...",
	".C........II.II.gg.....C",
	"......B...........B.....",
	"......BB....Tgg..BB.gg..",
	"...................ggg.."]
# 糖果市集（糖果争霸第 2 张）果冻样板布局（2026-12-12 用户在卡片上同意）：照荒野乱斗 / OvenSmash，障碍物连成 3–4 格的墙和成排草丛，
# 不再一格一格散着摆；方块 12、叠块 2、岛台 8 格和原图一样，关于中心点对称（两队公平），出生点和金锅位置不变。只在单机、原玩法用
const CHEESE_MAP_JELLY_B: Array = [
	"gggg....................",
	".............ggg........",
	".............MMMQ.......",
	"...CCCK...IIII..........",
	"...ggg.........gg.......",
	".g.......K.........Q..g.",
	".g.....H....O.........g.",
	".g..Q.........K.......g.",
	".......gg.........ggg...",
	"..........IIII...KCCC...",
	".......QMMM.............",
	"........ggg.............",
	"....................gggg"]
# 奶酪足球 3v3 大地图 24 × 13：两边球门在左右墙正中，障碍物关于场地中心点对称（两队公平）
const SOCCER_MAP_BIG: Array = [
	"......ggg...............",
	"...BL.gg.T....T....BL...",
	"...BL.....gg.......BL...",
	"...g.....II..II.........",
	"..gg..C..........C......",
	"........................",
	"........H...............",
	"........................",
	"......C..........C..gg..",
	".........II..II.....g...",
	"...LB.......gg.....LB...",
	"...LB....T....T.gg.LB...",
	"...............ggg......"]
# 守卫战大地图 26 × 15：数字是鼠洞，难度 ≥ 这个数字时才开（1 左中、2 左上、3 左下、4 后墙）；G 奶酪台；P 炮塔位
const GUARD_MAP_BIG: Array = [
	"........4.................",
	"...BL.ggg...T.......LB....",
	"2....gg.P.........P.......",
	"....C.....II.....C...gg...",
	"...............II....P....",
	"......P..C..gg..........B.",
	"............g.............",
	"1.......H..........P.....G",
	"............g.............",
	"......P..C..gg..........B.",
	"...............II....P....",
	"....C.....II.....C...gg...",
	"3....gg.P.........P.......",
	"...BL.ggg...T.......LB....",
	".........................."]
# 守卫战难度（2026-12-10 照荒野乱斗打机器人/打首领那类模式的难度阶梯）：普通 → 困难 → 专家 → 大师 → 疯狂 I … 疯狂 X，
# 赢下当前最高一档才开下一档。前四档鼠洞 1、2、3、4 个；疯狂每升一级老鼠血量 +12%、速度 +1%（鼠洞保持 4 个）
const GUARD_DIFFS: Array = [
	{"name": "普通", "holes": 1, "hp": 0.80, "spd": 0.95, "waves": 5, "cheese": 60, "gold": 200},
	{"name": "困难", "holes": 2, "hp": 1.00, "spd": 1.00, "waves": 6, "cheese": 80, "gold": 240},
	{"name": "专家", "holes": 3, "hp": 1.25, "spd": 1.06, "waves": 7, "cheese": 100, "gold": 280},
	{"name": "大师", "holes": 4, "hp": 1.55, "spd": 1.12, "waves": 8, "cheese": 120, "gold": 320}]
const GUARD_INSANE_N: int = 10
const ROMAN: Array = ["I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X"]


func _gd(d: int) -> Dictionary:
	if d <= GUARD_DIFFS.size():
		return GUARD_DIFFS[d - 1]
	var k: int = d - GUARD_DIFFS.size()   # 疯狂 k
	var g: Dictionary = (GUARD_DIFFS[GUARD_DIFFS.size() - 1] as Dictionary).duplicate()
	g["name"] = "疯狂 " + String(ROMAN[k - 1])
	g["hp"] = float(g["hp"]) * (1.0 + 0.12 * float(k))
	g["spd"] = minf(1.30, float(g["spd"]) + 0.01 * float(k))
	return g


func _diff_max() -> int:
	return GUARD_DIFFS.size() + GUARD_INSANE_N


var diff: int = 1             # 守卫战难度 1..4（菜单存档 arena/guard_diff，或 Engine meta zt_guard_diff，或 --diff=）
var lives_max: int = 20
# 局内英雄等级（2026-12-10 用户选了"局内升级"）：每局从 1 级开始，打老鼠、打对手、抢奶酪、进球攒经验，最高 10 级。
# 攻击伤害按等级乘倍数：1 级约六成，10 级略高于原来的满额。队友和对手人机同样按等级算，保持公平
const LV_MAX: int = 10
const LV_NEED: Array = [0, 60, 90, 120, 150, 180, 210, 240, 270, 300]   # 从 n 级升到 n+1 级要的经验
const LV_DMG: Array = [0.0, 0.58, 0.64, 0.70, 0.76, 0.82, 0.88, 0.94, 1.00, 1.06, 1.12]
# 奶酪争霸 3v3（用户 2026-12-11）：身上奶酪越多越强，像荒野乱斗的能量方块。每块攻击 +6%、血量 +6%（按受伤除以同一倍数算），最多算 10 块
const BALL_DRAG: float = 0.8        # 足球：比例阻力（每秒）
const BALL_FRICTION: float = 3.0    # 足球：恒定摩擦（米/秒²）
const BALL_BOUNCE: float = 0.45     # 足球撞墙反弹保留的速度（原来 0.82，弹回来太远，像被推回场中）
# 局外英雄等级（像荒野乱斗的英雄等级，存档 [power] <hero_id> = 1..11）：每升一级攻击、血量各 +8%（血量按受伤除以倍数算）
const POWER_MAX: int = 11
const POWER_STEP: float = 0.08
const CHEESE_BUFF: float = 0.06
const CHEESE_BUFF_MAX: int = 10
var lv: int = 1
var xp: float = 0.0
var big_map: bool = false
const CHEESE_MAPS_3D: Array = [
	[".....CT.....", "...II...II..", "..C.......C.", "....H.O.....", "............", "...II...IIC.", ".....CC....."],
	["............", "..CII...II..", "............", "....H.O.....", "..........C.", "...II...IIC.", "....CC......"],
	["....C.......", "...II...IIC.", "............", "....H.O.....", "............", ".CCII...II..", ".........C.."]]
const HERO_V2: String = "hero_chef_v2.glb"
const RAT_V2: String = "c3_rat_v2.glb"
const RAT_V2_H: float = 0.80      # 新老鼠是四脚趴姿，按身高 0.9 米缩放（身长约 1.9 米，影片里老鼠身长约为主厨身高的 0.6）
const HERO_V5: String = "hero_chef_v5.glb"   # 同 v4，run 动作的腿部摆幅放大 1.55 倍（一步迈得更远，跑动时脚不打滑）
const HERO_V4: String = "hero_chef_v4.glb"   # 同 v3，走/跑/待机时手臂收回身侧（用户反馈"两只手张着"），待机时右手把锅端在身前
const HERO_V3: String = "hero_chef_v3.glb"   # 同一个机甲主厨模型和骨骼，动作换成 KayKit（CC0）动作重定向的版本   # 正式主厨（带骨骼和六段动画），目前只在奶酪争霸 3D 启用
const C3_HERO_H: float = 2.3      # 奶酪争霸 3D：主角的画面高度（碰撞、攻击范围、速度都不变）
const C3_RAT_YAW: float = 0.0     # 新老鼠模型的朝向修正（度）
const C3_RAT_NEW_H: float = 1.15  # 新老鼠模型的身高（米）：趴姿，比旧模型矮但更长
const C3_NEW_RAT: bool = false    # 新老鼠是无骨骼模型，只能做形变动作（用户否决）；绑好骨骼前用回有骨骼动画的老鼠
const C3_RAT_H: float = 1.40      # 奶酪争霸 3D：老鼠的画面高度（约主角的 0.6，和目标图一致）
const C3_CAM_DIST: float = 1.03   # 奶酪争霸 3D：镜头沿视线的距离倍数（俯角、fov 不变）。1.26 时整张图 12 格宽刚好入画，两侧地柜各露半个，和目标图一致
const C3_CAM_BIG: float = 1.55   # 大地图的镜头距离倍数
const C3_CAM_CX: float = 1.0      # 奶酪争霸 3D：镜头以金锅所在的列为中心（金锅在第 6 列，比地图正中偏右 1 米），四张岛台左右对称
const C3_CAM_X: float = 2.6       # 奶酪争霸 3D：镜头跟着主角轻微平移的范围（米），不露出墙外
const C3_CAM_Z0: float = -2.1
const C3_CAM_Z1: float = 2.4
const C3_TOP: float = 1.30        # 奶酪争霸 3D：厨房台面高度
const PROP_DIR: String = "props/" # 台面道具的正式模型放在 assets/zt/props/<名字>.glb，有文件就自动摆上
const SOCCER_MAPS: Array = [
	["...BI...IB..", "............", "............", "....H.......", "............", "............", "..B.I..BI..."],
	["..I..B...I..", "............", "..C......C..", "....H.......", "..C......C..", "............", "..I..B...I.."]]
# 守卫战 3D：照目标影片 B 摆的障碍物（中路留空给老鼠和炮塔）；6 关共用
const GUARD_MAPS_3D: Array = [
	["..BL.T......", "..BL...II...", ".C.......C..", "....H.......", "............", "..LB....LB..", "..LB....LB.."]]
# 奶酪足球 3D：第 1 关照目标影片 A 摆（左上花坛+矮墙、后排木箱、右上岛台、球门前木箱、前排两组矮墙+花坛）；第 2 关沿用原布局
const SOCCER_MAPS_3D: Array = [
	["..BL.T......", "..BL...II...", ".........C..", "....H.......", "............", "..LB....LB..", "..LB....LB.."],
	["..I..B...I..", "............", "..C......C..", "....H.......", "..C......C..", "............", "..I..B...I.."]]
const STAGE_NAMES: Dictionary = {
	"guard": ["前厅备餐台", "烧烤后巷", "冷库通道", "面点工坊", "海鲜档口", "深夜总厨房"],
	"cheese": ["金汤大厅", "香料市集", "奶酪地窖"],
	"soccer": ["绿茵厨房", "炙热烤箱场"]}
const SLASH_CODE: String = """
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never;
uniform vec4 tint : source_color = vec4(1.0);
uniform float fade = 1.0;
void fragment() {
	ALBEDO = mix(tint.rgb, vec3(1.0, 0.96, 0.82), COLOR.r * COLOR.r * 0.6);
	ALPHA = COLOR.a * COLOR.r * fade;
}
"""
const FOG_CODE: String = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform float safe = 18.0;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float d = length(wp.xz);
	float wob = sin(atan(wp.z, wp.x) * 9.0 + TIME * 1.3) * 0.35 + sin(atan(wp.z, wp.x) * 17.0 - TIME * 0.9) * 0.2;
	float inside = smoothstep(safe + wob, safe + wob + 1.6, d);
	// slow bubbles
	vec2 q = wp.xz * 0.55 + vec2(TIME * 0.12, -TIME * 0.09);
	vec2 cell = fract(q) - 0.5;
	float bub = smoothstep(0.24, 0.16, length(cell)) * 0.35;
	vec3 col = mix(vec3(0.56, 0.2, 0.82), vec3(0.86, 0.55, 1.0), bub + 0.15 * sin(d * 1.3 - TIME));
	ALBEDO = col;
	ALPHA = inside * 0.86;
}
"""

var mode: String = "guard"
var stage: int = 1
var demo: bool = false
var fast: float = 1.0
# ---- 视觉升级阶段 A 的开关。命令行：--art=legacy 回到旧模型与旧镜头换算；--turrets=clean|steam|toy；--rats=static；--camtest=zoom
var art_legacy: bool = false
var sfx_k: Dictionary = {}
var step_t: float = 0.0
var ball_fx_t: float = 0.0
var turret_set: String = "clean"
var rat_static: bool = false
var cam_test: String = ""
var stage_bg_rect: TextureRect = null
var cam_zoom_uv: Vector2 = Vector2(0.5, 0.5)
const HERO_H: float = 1.40
const RAT_H: float = 1.05
const TURRET_H: float = 1.55
const REF_ASPECT: float = 16.0 / 9.0
const REF_FOV: float = 34.0
const CAM_EYE: Vector3 = Vector3(0.0, 16.2, 11.4)
const CAM_LOOK: Vector3 = Vector3(0.0, 0.2, 0.4)
const CAM_TEST_ZOOM: float = 1.6
# ---- 阶段 B：守卫战第 1 关的 3D 厨房。--map=2d 切回 2D 背景图；--cam=full|follow|follow_low 切换镜头（默认 full，其余为测试）
var map3d: bool = true
var cam_mode: String = "full"
var shadow_mat: StandardMaterial3D = null
var prop_cast: bool = true
var floor_mat3d: ShaderMaterial = null
var floor_dim: float = 0.78   # 地面亮度倍数。2026-12-10 用户在对比图里选了压暗版（参考影片地面比人物暗，人物更突出）；--floor=1.0 可看原来的亮度
var kit: Dictionary = {}
var rbox_cache: Dictionary = {}
var cam_dist: float = 1.3      # --camdist=：3D 关卡里固定镜头沿视线后退的倍数，俯角不变
var cam_dist_set: bool = false
var c3_rows: Array = []        # 奶酪争霸 3D 当前关卡的地图行（岛台按横向两格配对时要看邻格）
var c3_missing: Dictionary = {} # 奶酪争霸 3D：还没有正式模型的台面道具（名字 -> 个数），启动时打印出来
const CHEF_STRIDE: float = 0.5
const RAT_STRIDE: float = 1.021
const ATTACK_TIME: float = 0.42
const TURRET_YAW: Dictionary = {"turret_chili.glb": 0.0, "turret_honey.glb": 0.0, "chili_a.glb": 0.0, "honey_a.glb": 0.0, "meat_a.glb": 0.0}
# 守卫战三种炮塔各有专属攻击方式（用户 2026-12-10：攻击太单一，要按物品类型设计）：
#   辣椒塔 = 近距离扇形喷火，扇形里的老鼠全被烧，并且着火持续掉血
#   蜂蜜罐 = 抛出一团蜂蜜，落地砸一下，地上留一滩蜂蜜几秒，踩进去的老鼠都变慢、慢慢掉血
#   肉丸投石机 = 远距离高抛大肉丸，落地范围爆炸，伤害高、把老鼠震退，但出手慢
# cost 造价；reach 射程（米）；cd 出手间隔（秒）；其余是各自的参数。等级加成：伤害 ×(1+0.6×(级-1))，间隔 ×0.85^(级-1)，射程 +0.6/级
const TOWER_KINDS: Dictionary = {
	"chili": {"cost": 60, "reach": 4.8, "cd": 0.5, "vis": 1.25, "dmg": 7.0, "cone": 0.55, "burn": 2.0, "burn_dps": 5.0},
	"honey": {"cost": 50, "reach": 5.8, "cd": 1.7, "vis": 1.40, "dmg": 6.0, "pool_r": 1.7, "pool_t": 3.5, "pool_dps": 2.5},
	"meat": {"cost": 70, "reach": 7.4, "cd": 2.3, "vis": 1.30, "dmg": 34.0, "blast_r": 2.0, "push": 6.0}}
var limit: float = 0.0
var skin: String = "classic"
var hero_id: String = "hero_mech_chef"
var power_lv: int = 1
var wk_lv: Dictionary = {"chili": 1, "honey": 1, "meat": 1}
var allies: Array = []
var bots: Array = []          # 3v3 人机（队友 team 0、对手 team 1），见 _spawn_bots
var bot_k: Array = [1.0, 1.0]  # 人机强度倍数 [队友, 对手]：按玩家最近战绩（scripts/pvp/zt_skill.gd），连胜对手变强、连败变弱
var held_e: int = 0           # 奶酪争霸：对手队伍手里的奶酪
var count_e: float = -1.0
const HP_SHOW: float = 32.0   # 头顶血量和伤害数字的显示倍数（100 血显示成 3200，照新影片的数字量级；实际数值不变）
var me_k: int = 0
var me_d: int = 0
var me_dmg: float = 0.0
var evo = null                 # 守卫战进化鼠（scripts/zt_rat_evo.gd）
var hit_tag: String = ""       # 这一下是什么伤害：melee / proj / aoe / fire / blunt / tower 组合，进化鼠按它算克制
var hit_from: Vector3 = Vector3.INF
var cam_focus_p: Vector3 = Vector3.ZERO   # 新物种出场时镜头推过去看它
var cam_focus_t: float = 0.0
var atk_src: Dictionary = {}   # 正在出手的人机，用来记伤害和击倒
var win_cam: bool = false
var bolts: Array = []
var net: Node = null           # 联机对局：scripts/pvp/pvp_arena_link.gd（规则听服务器的，这里只负责画）
var rec: Node = null           # 战绩回放录像器：scripts/zt_replay_rec.gd（打完一局存进战绩，见 scripts/zt_replay.gd）
var replay_mode: bool = false  # 正在看战绩里的回放（Engine meta zt_replay）：不开打，画面由 pvp_arena_link + zt_replay_client 按录像摆
var start_t: float = 0.0
var end_at: float = 0.0        # --endat=秒：测试用，到点直接判胜，用来检查结算画面
var chef_stride: Dictionary = {}   # 主角模型一个走/跑循环迈出的距离（模型单位），用来让步频跟随移动速度
var team_ai_count: int = 1
var soccer_ball: Node3D = null
var ball_pos: Vector3 = Vector3.ZERO
var ball_vel: Vector3 = Vector3.ZERO
# 照荒野乱斗足球：碰到球就把球拿在身前带着跑，普攻变成踢球（大招=大力射门），被击倒时球掉在原地
var ball_holder: Dictionary = {}    # 带球的人：主厨 chef 或某个人机字典；空=球在地上
var ball_lock: float = 0.0          # 刚踢出的这段时间里，踢球的人自己捡不回来
var ball_kicker: Dictionary = {}
var ball_spin: Node3D = null        # 球体本身（球心在它的原点），滚动转在它上面，外层 soccer_ball 只管位置
var ball_ring: MeshInstance3D = null   # 地上无人持球时，球周围的白色缺口圆环
var ball_view_last: Vector3 = Vector3.ZERO
var kick_line: MeshInstance3D = null    # 自己带球时地上那条长长的踢球路线（照荒野乱斗瞄准踢球时的地面长条）
var carry_ring: MeshInstance3D = null   # 持球人脚下的一圈，所有人都看得到球在谁手上（我方蓝、对方红）
const BALL_D := 1.2                 # 球直径（主角 2.3 米高，荒野乱斗里球约为人物高度的一半）
const BALL_HOLD_FWD := 1.0          # 持球时球心离人物中心的距离
const BALL_GRAB_R := 1.15
var score_p: int = 0
var score_e: int = 0
var soccer_t: float = 105.0
var goal_show_t: float = 0.0          # 进球后的庆祝停顿：进球方欢呼、丢球方垂头，结束后双方回开球位
var goal_show_team: int = 0
var demo_idle := false                # 测试用 --chef=idle：主厨站着不动，只看人机之间对打
var bot_atk_n := [0, 0]               # 测试统计：两队人机出手次数、被打倒次数
var bot_ko_n := [0, 0]
var bot_miss_n: int = 0          # 人机挥空次数（演员层，测试打印用）
var bot_flee_n: int = 0          # 人机残血撤退次数
var bot_juke_n: int = 0          # 人机打架横移换向次数
var font: Font
var cam: Camera3D
var cam_at: Vector3 = Vector3.ZERO
var intro_on: bool = false   # 开场镜头巡游中（照参考影片：亮规则和倒数时镜头从对面沿地图飞回主角）
var intro_pts: Array = []
var solid: Dictionary = {}
var blocks: Dictionary = {}
var crate_hp: Dictionary = {}
var bushes: Array = []
var grass: Dictionary = {}            # 草丛格 -> 节点（能藏人）
const GRASS_SEE_R: float = 3.2        # 敌人走到这么近就能看见草里的人（照荒野乱斗：贴近草丛会看到）
const GRASS_SHOW_T: float = 1.0       # 出手或挨打后这段时间里会暴露
var pads: Array = []
var td_path: Array = []
var td_anim_t: float = 0.0
var spawns: Array = []
var goals: Array = []
var pot_cell: Vector2i = Vector2i(6, 3)
var start_cell: Vector2i = Vector2i(4, 3)
var dist: Dictionary = {}
var flow_t: float = 0.0
var chef: Dictionary = {}
var rats: Array = []
var shots: Array = []
var pools: Array = []   # 蜂蜜罐落地留下的蜂蜜滩
var cheeses: Array = []
var clock: float = 0.0
var over: bool = false
var won: bool = false
var paused: bool = false
var hitstop: float = 0.0
var fx_tex: Dictionary = {}
var c3_msaa_prev: int = -1
var c3_island_shader: Shader
var dust_t: float = 0.0
var shake: float = 0.0
var shake_dir: Vector3 = Vector3.ZERO
# guard
var wave: int = 0
var waves_n: int = 5
var to_spawn: int = 0
var spawn_t: float = 0.0
var gap_t: float = 3.0
var lives: int = 20
var gold: int = 130
var kills: int = 0
# cheese
var held: int = 0
var count_t: float = -1.0
var match_t: float = 150.0
var pot_t: float = 2.0
var rat_t: float = 4.0
const CHEESE_RATS := false   # 奶酪争霸场边小怪老鼠（服务器 pvp_match.gd 同名常量要一起改）
var safe_r: float = 13.8
var fog: MeshInstance3D
var fog_mat: ShaderMaterial
# input
var move_id: int = -1
var move_from: Vector2 = Vector2.ZERO
var joy: Vector2 = Vector2.ZERO
var aim_id: int = -1
var ult_id: int = -1                  # 按住大招键的那根手指（松手才放大招，按住时地上显示范围圈）
var ult_prev: MeshInstance3D = null
const AIM_PULL := 70.0                # 攻击摇杆：手指拖多远算推满（像素，设计分辨率）
const AIM_KNOB := 62.0                # 摇杆头最多离开底座中心多远（跟着手指走，不超出外圈）
var aim_from: Vector2 = Vector2.ZERO
var aim: Vector2 = Vector2.ZERO
var atk_buf: float = 0.0
var atk_dir: Vector3 = Vector3.ZERO
var want_ult: bool = false
# hud
var ui: CanvasLayer
var hud: Control
var top_lab: Label
var sub_lab: Label
var life_fill: Panel
var life_lab: Label
var clock_pill: Panel   # 守卫战顶部正中深色计时胶囊（荒野乱斗打机器人模式顶上是「1:20」胶囊，下面「Wave 4」）
var clock_lab: Label
var next_lab: Label     # 右上第二行「下一波：0:04」（它是「Boss gets ANGRY in: 1:30」）
var trophy_delta: int = 0
var diff_lab: Label   # 右上角常驻「难度：疯狂 I」（荒野乱斗打机器人模式右上角写 Challenge: Insane XVI）
var gold_lab: Label
var tip_lab: Label
var tip_t: float = 0.0
var build_row: Control
var build_pad: int = -1
var up_pad: int = -1           # 守卫战：身边可以升级的炮塔
var up_btn: TextureButton = null
var up_lab: Label = null
var lv_tex: Texture2D = null
const TOWER_LV_MAX: int = 3
var cheese_icon: Texture2D
var ball_icon: Texture2D   # 足球带球时攻击键上的球图标
var fog_overlay_tex: Texture2D
# 2026-12-12 奶酪争霸四角紫色毒雾框关掉：没有毒圈玩法，只是装饰，画面显得杂（要加回改 true）
const FOG_FRAME: bool = false
var toy_shader: Shader
var tex_joy_bg: Texture2D
var tex_joy_knob: Texture2D
var tex_atk_bg: Texture2D
var tex_atk_knob: Texture2D
var tex_ult_bg: Texture2D
var tex_ult_knob: Texture2D
var fan: MeshInstance3D
var aim_ray: MeshInstance3D    # 远程英雄拖动瞄准时地上的弹道条
var aim_spot: MeshInstance3D   # 投掷英雄拖动瞄准时的落点圈
var aim_arc: MeshInstance3D    # 投掷英雄拖动瞄准时的抛物线
const AIM_SPOT_SHADER := """shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
void fragment() {
	float r = length(UV - vec2(0.5)) * 2.0;
	if (r > 1.0) { discard; }
	float fill = mix(0.06, 0.30, smoothstep(0.15, 0.97, r));
	float rim = smoothstep(0.86, 0.94, r) * (1.0 - smoothstep(0.97, 1.0, r));
	ALBEDO = vec3(1.0);
	ALPHA = max(fill, rim * 0.85);
}
"""
var aim_k: float = -1.0        # 松手时摇杆推了多远（0..1，投掷落点距离用）；-1 = 点一下自动瞄准
var slash_mesh: ArrayMesh
var slash_shader: Shader
var flash_mat: StandardMaterial3D
var glow_tex: GradientTexture2D
var dust: CPUParticles3D
var scenes: Dictionary = {}
var sfx_streams: Dictionary = {}
var sfx_players: Array = []
var sfx_last: Dictionary = {}
var muted: bool = false
var report_t: float = 0.0
var veil: ColorRect


# ---------- small helpers

func _cell_pos(c: Vector2i) -> Vector3:
	return Vector3((float(c.x) - float(COLS) * 0.5 + 0.5) * CELL, 0.0, (float(c.y) - float(ROWS) * 0.5 + 0.5) * CELL)


func _pos_cell(p: Vector3) -> Vector2i:
	return Vector2i(clampi(int(floor(p.x / CELL + float(COLS) * 0.5)), 0, COLS - 1), clampi(int(floor(p.z / CELL + float(ROWS) * 0.5)), 0, ROWS - 1))


func _inside(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < COLS and c.y < ROWS


func _polish_pbr(root: Node, bright: float = 1.0, max_metal: float = 0.10, min_rough: float = 0.44) -> void:
	for mn in root.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = mn
		if mi.mesh == null:
			continue
		for si in mi.mesh.get_surface_count():
			var m0: Material = mi.get_active_material(si)
			if m0 is StandardMaterial3D:
				var m: StandardMaterial3D = m0.duplicate()
				m.metallic = minf(m.metallic, max_metal)
				m.roughness = maxf(m.roughness, min_rough)
				m.albedo_color = Color(m.albedo_color.r * bright, m.albedo_color.g * bright, m.albedo_color.b * bright, m.albedo_color.a)
				mi.set_surface_override_material(si, m)

func _stylize(root: Node, tint: Color = Color.WHITE, bounce: float = 0.16, rough: float = 0.48) -> void:
	if toy_shader == null:
		return
	for mn in root.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = mn
		if mi.mesh == null:
			continue
		for si in mi.mesh.get_surface_count():
			var m0: Material = mi.get_active_material(si)
			var sm := ShaderMaterial.new()
			sm.shader = toy_shader
			if m0 is BaseMaterial3D:
				var bm: BaseMaterial3D = m0
				if bm.albedo_texture != null:
					sm.set_shader_parameter("has_tex", true)
					sm.set_shader_parameter("albedo_tex", bm.albedo_texture)
					sm.set_shader_parameter("tint_color", tint)
				else:
					sm.set_shader_parameter("has_tex", false)
					sm.set_shader_parameter("tint_color", bm.albedo_color * tint)
			else:
				sm.set_shader_parameter("has_tex", false)
				sm.set_shader_parameter("tint_color", tint)
			sm.set_shader_parameter("bounce_lift", bounce)
			sm.set_shader_parameter("rough_val", rough)
			mi.set_surface_override_material(si, sm)


func _mat(col: Color, rough: float = 0.46) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	return m


func _fx_mat(col: Color, add: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = col
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if add:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	return m


func _scene(file: String) -> PackedScene:
	if not scenes.has(file):
		scenes[file] = load(A + file) if ResourceLoader.exists(A + file) else null
	return scenes[file]


func _rounded(w: float, h: float, d: float, r: float, top: Color, side: Color, band: float = 0.34) -> ArrayMesh:
	# A box with rounded upright corners and a soft top edge: the side colour below, the top colour as a thick cap.
	var ring: Array = []
	var corners: Array = [Vector2(w * 0.5 - r, d * 0.5 - r), Vector2(-w * 0.5 + r, d * 0.5 - r), Vector2(-w * 0.5 + r, -d * 0.5 + r), Vector2(w * 0.5 - r, -d * 0.5 + r)]
	for k in 4:
		for s in 6:
			var ang: float = PI * 0.5 * (float(k) + float(s) / 5.0)
			ring.append(corners[k] + Vector2(cos(ang), sin(ang)) * r)
	var bev: float = minf(r * 0.6, h * 0.2)
	var cut: float = h * (1.0 - band)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n: int = ring.size()
	# levels: [height, inset, colour]
	var levels: Array = [[0.0, 0.0, side], [cut, 0.0, side], [cut, -0.05, top], [h - bev, -0.05, top], [h, bev * 0.8, top]]
	for li in levels.size() - 1:
		var lo: Array = levels[li]
		var hi: Array = levels[li + 1]
		for i in n:
			var a: Vector2 = ring[i]
			var b: Vector2 = ring[(i + 1) % n]
			var a0: Vector2 = a - a.normalized() * float(lo[1])
			var b0: Vector2 = b - b.normalized() * float(lo[1])
			var a1: Vector2 = a - a.normalized() * float(hi[1])
			var b1: Vector2 = b - b.normalized() * float(hi[1])
			var quad: Array = [Vector3(a0.x, float(lo[0]), a0.y), Vector3(b0.x, float(lo[0]), b0.y), Vector3(b1.x, float(hi[0]), b1.y), Vector3(a1.x, float(hi[0]), a1.y)]
			st.set_color(hi[2])
			for idx in [0, 1, 2, 0, 2, 3]:
				st.add_vertex(quad[idx])
	var last: Array = levels[levels.size() - 1]
	st.set_color(top)
	for i in n:
		var a: Vector2 = ring[i]
		var b: Vector2 = ring[(i + 1) % n]
		a -= a.normalized() * float(last[1])
		b -= b.normalized() * float(last[1])
		st.add_vertex(Vector3(0.0, h, 0.0))
		st.add_vertex(Vector3(a.x, h, a.y))
		st.add_vertex(Vector3(b.x, h, b.y))
	st.generate_normals()
	var mesh: ArrayMesh = st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.8
	mesh.surface_set_material(0, m)
	return mesh


func _fit(inst: Node3D, want_h: float) -> void:
	# scale a loaded model so it stands want_h tall
	var top: float = 0.0
	for n in inst.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n
		var box: AABB = mi.get_aabb()
		top = maxf(top, box.position.y + box.size.y)
	if top > 0.01:
		inst.scale = Vector3.ONE * (want_h / top)


func _glow() -> GradientTexture2D:
	if glow_tex == null:
		var gr := Gradient.new()
		gr.set_color(0, Color(1, 1, 1, 1))
		gr.set_color(1, Color(1, 1, 1, 0))
		glow_tex = GradientTexture2D.new()
		glow_tex.gradient = gr
		glow_tex.fill = GradientTexture2D.FILL_RADIAL
		glow_tex.fill_from = Vector2(0.5, 0.5)
		glow_tex.fill_to = Vector2(1.0, 0.5)
		glow_tex.width = 64
		glow_tex.height = 64
	return glow_tex


func _ring(col: Color, radius: float, thick: float = 0.09) -> MeshInstance3D:
	var r := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.outer_radius = radius
	tm.inner_radius = radius - thick
	tm.rings = 40
	tm.ring_segments = 6
	r.mesh = tm
	r.material_override = _fx_mat(col, false)
	r.scale.y = 0.2
	r.position.y = 0.05
	r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return r


func _disc(col: Color, radius: float) -> MeshInstance3D:
	var d := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = 0.01
	cm.radial_segments = 40
	d.mesh = cm
	d.material_override = _fx_mat(col, false)
	d.position.y = 0.04
	d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return d


func _text(size: int, col: Color, outline: int = 8) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.06, 0.08, 0.16))
	l.add_theme_constant_override("outline_size", outline)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _flat(col: Color, radius: int, border: Color, bw: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(radius)
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.anti_aliasing = true
	return sb


func _say(msg: String) -> void:
	tip_lab.text = msg
	tip_lab.modulate.a = 1.0
	tip_t = 2.6


func _sfx(n: String) -> void:
	if muted or not sfx_streams.has(n):
		return
	var now: int = Time.get_ticks_msec()
	if now - int(sfx_last.get(n, -1000)) < 60:
		return
	sfx_last[n] = now
	for pl in sfx_players:
		if not pl.playing:
			pl.stream = sfx_streams[n]
			pl.volume_db = -7.0 if _c3() else 0.0
			pl.pitch_scale = randf_range(0.9, 1.1) if (n == "swing" or n == "hit" or n == "click") else 1.0
			pl.play()
			break
	# 3D 场景：在原有音效上叠一层更脆更实的打击声（Kenney CC0 音效包），击中=平底锅金属声，大招=重拳，拾取=拨弦
	if _c3() and SFX_LAYER.has(n):
		_sfx_k(String(SFX_LAYER[n][0]), float(SFX_LAYER[n][1]))


# 用户反馈"太吵"：整体压低，叠加层只做点缀
# 这类卡通对战手游的打击声是短、圆、闷的"噗/啪"，不是金属碰撞声：击中用软拳声，大招用重拳声
const SFX_LAYER: Dictionary = {"hit": ["impactPunch_medium", -10.0], "boom": ["impactPunch_heavy", -7.0], "coin": ["pluck", -12.0]}


func _sfx_k(group: String, db: float = 0.0) -> void:
	# 播放 assets/zt/sfx/k/ 里某一组音效中的随机一条（同一组有几条变化，连打不会听着像复读）
	if muted:
		return
	if not sfx_k.has(group):
		var arr: Array = []
		for suf in ["_000", "_001", "_002", "_003", "_004", "2", "7"]:
			var kp: String = A + "sfx/k/" + group + suf + ".ogg"
			if ResourceLoader.exists(kp):
				arr.append(load(kp))
		sfx_k[group] = arr
	var list: Array = sfx_k[group]
	if list.is_empty():
		return
	var now: int = Time.get_ticks_msec()
	if now - int(sfx_last.get("k_" + group, -1000)) < 140:
		return
	sfx_last["k_" + group] = now
	for pl in sfx_players:
		if not pl.playing:
			pl.stream = list[randi() % list.size()]
			pl.volume_db = db
			pl.pitch_scale = randf_range(0.94, 1.08)
			pl.play()
			return


# ---------- start-up

func _ready() -> void:
	Engine.time_scale = 1.0
	mode = String(Engine.get_meta("zt_arena_mode", "guard"))
	stage = int(Engine.get_meta("zt_arena_stage", 1))
	if Engine.has_meta("zt_auto_demo") and bool(Engine.get_meta("zt_auto_demo")):
		demo = true
	rule = String(Engine.get_meta("zt_arena_rule", ""))
	for a in OS.get_cmdline_user_args():
		if a == "--demo":
			demo = true
		elif a.begins_with("--mode="):
			mode = a.substr(7)
		elif a.begins_with("--stage="):
			stage = int(a.substr(8))
		elif a.begins_with("--fast="):
			fast = clampf(float(a.substr(7)), 1.0, 8.0)
		elif a.begins_with("--limit="):
			limit = float(a.substr(8))
		elif a.begins_with("--skin="):
			skin = a.substr(7)
		elif a == "--art=legacy":
			art_legacy = true
		elif a.begins_with("--turrets="):
			turret_set = a.substr(10)
		elif a == "--rats=static":
			rat_static = true
		elif a.begins_with("--camtest="):
			cam_test = a.substr(10)
		elif a == "--map=2d":
			map3d = false
		elif a.begins_with("--camdist="):
			cam_dist = clampf(float(a.substr(10)), 1.0, 1.6)
			cam_dist_set = true
		elif a.begins_with("--hero="):
			hero_arg = a.substr(7)
		elif a.begins_with("--floor="):
			floor_dim = float(a.substr(8))
		elif a.begins_with("--power="):
			power_lv = clampi(int(a.substr(8)), 1, POWER_MAX)
		elif a == "--chef=idle":
			demo_idle = true
		elif a.begins_with("--rule="):
			rule = a.substr(7)
		elif a == "--show=fat" or a == "--show=stew" or a == "--show=king" or a == "--show=brew" or a == "--show=swap":
			fat_show = 0.0   # 录屏演示（越吃越胖 / 下锅共用这个开关）
		elif a.begins_with("--endat="):
			end_at = float(a.substr(8))
		elif a.begins_with("--diff="):
			diff = int(a.substr(7))
		elif a.begins_with("--cam="):
			cam_mode = a.substr(6)
	replay_mode = Engine.has_meta("zt_replay")
	if replay_mode:
		demo = false
	if mode != "cheese" and mode != "soccer":
		mode = "guard"
	if _c3() and not cam_dist_set:
		cam_dist = C3_CAM_DIST
	stage = clampi(stage, 1, STAGE_NAMES[mode].size())
	var cfg := ConfigFile.new()
	var diff_cmd: bool = diff != 1
	if not diff_cmd:
		if Engine.has_meta("zt_guard_diff"):
			diff = int(Engine.get_meta("zt_guard_diff"))
		elif not demo and cfg.load(SAVE) == OK:
			diff = int(cfg.get_value("arena", "guard_diff", 1))
	diff = clampi(diff, 1, _diff_max())
	if not demo and cfg.load(SAVE) == OK:
		skin = String(cfg.get_value("chef", "skin", "classic"))
		hero_id = String(cfg.get_value("chef", "hero_id", "hero_mech_chef"))
		power_lv = clampi(int(cfg.get_value("power", hero_id, 1)), 1, POWER_MAX)
		muted = bool(cfg.get_value("settings", "mute", false))
		for k in wk_lv.keys():
			wk_lv[k] = clampi(int(cfg.get_value("workshop", k, 1)), 1, 5)
		team_ai_count = clampi(int(cfg.get_value("team", "ai", 1)), 0, 3)
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray(["PingFang SC", "Noto Sans CJK SC", "Microsoft YaHei", "sans-serif"])
	sf.font_weight = 900
	font = sf
	# 战斗里的字和菜单统一用同一套美术字（数字英文 Lilita One，中文站酷快乐体，SIL OFL），字库没有的字退回系统字体
	var f_en: String = "res://assets/fonts/LilitaOne-Regular.ttf"
	var f_cn: String = "res://assets/fonts/ZCOOLKuaiLe-Regular.ttf"
	if ResourceLoader.exists(f_en) and ResourceLoader.exists(f_cn):
		var mix := FontVariation.new()
		mix.base_font = load(f_en)
		mix.fallbacks = [load(f_cn), sf]
		font = mix
	font = ZtLang.font()   # 按当前语言换字体链（scripts/zt_lang.gd）
	get_viewport().msaa_3d = Viewport.MSAA_2X   # 4X 在本机软件渲染器 + 远镜头下会崩溃（实测），2X 稳定，手机上也更省
	for n in ["click", "upgrade", "swing", "hit", "coin", "boom", "win"]:
		var path: String = A + "sfx/sfx_%s.wav" % n
		if ResourceLoader.exists(path):
			sfx_streams[n] = load(path)
	for i in 12:
		var pl := AudioStreamPlayer.new()
		add_child(pl)
		sfx_players.append(pl)
	# 局内“糖果”图标：正式图 ui/art/icon_candy.png（⑮）到了自动用；没到先借选模式页的果冻糖果徽章，不再显示奶酪
	if ResourceLoader.exists(A + "ui/art/icon_candy.png"):
		cheese_icon = load(A + "ui/art/icon_candy.png")
	elif ResourceLoader.exists(A + "ui/hex_cheese@2x.png"):
		cheese_icon = load(A + "ui/hex_cheese@2x.png")
	else:
		cheese_icon = load(A + "ui/art/icon_cheese.png")
	if ResourceLoader.exists(A + "ui/hex_soccer@2x.png"):
		ball_icon = load(A + "ui/hex_soccer@2x.png")
	if ResourceLoader.exists("res://shaders/toy_stylized.gdshader"):
		toy_shader = load("res://shaders/toy_stylized.gdshader")
	tex_joy_bg = load(A + "ui/btn_joy_bg.png")
	tex_joy_knob = load(A + "ui/btn_joy_knob.png")
	tex_atk_bg = load(A + "ui/btn_atk_bg.png")
	tex_atk_knob = load(A + "ui/btn_atk_knob.png")
	tex_ult_bg = load(A + "ui/btn_ult_bg.png")
	tex_ult_knob = load(A + "ui/btn_ult_knob.png")
	if ResourceLoader.exists(A + "ui/fx_poison_fog.png"):
		fog_overlay_tex = load(A + "ui/fx_poison_fog.png")
	_build_world()
	_build_map()
	_make_chef()
	_spawn_allies()
	_spawn_bots()
	if mode == "cheese" and not bots.is_empty():
		fat_doors = FAT.doors(solid, COLS, ROWS)
	if not bots.is_empty():
		# 照新影片：开场弹出「开始！」；一局时长比荒野乱斗对应模式（2:30）多 1 分钟
		# 开场倒计时 3、2、1，再弹「开始！」，倒计时期间双方都不能动
		# 从大厅匹配进来时，菜单那边已经在最上层播规则横幅和 3、2、1（期间整棵树暂停），这里就不再重复
		# 判断方法：过场层 ZtFade 正忙，并且它身上挂着从菜单搬过来的 VS 面板（除了它自带的 rect 和 hat 以外的子节点）
		var menu_intro: bool = get_tree().paused or replay_mode   # 回放不再倒数（录像里从开打那一刻起）
		var zf: Node = get_node_or_null("/root/ZtFade")
		if zf != null and bool(zf.get("busy")):
			for zc in zf.get_children():
				if zc is Control and zc != zf.get("rect") and zc != zf.get("hat"):
					menu_intro = true
		start_t = 0.0 if menu_intro else 1.5
		for si in (0 if menu_intro else 3):
			var st_tw := create_tween()
			st_tw.tween_interval(0.5 * float(si) + 0.01)
			st_tw.tween_callback(_count_num.bind(str(3 - si)))
		if not menu_intro:
			var go_tw := create_tween()
			go_tw.tween_interval(1.5)
			go_tw.tween_callback(_big_banner.bind("开始！", Color(1.0, 0.86, 0.22), 250.0, 120))
		match_t = 210.0
		if mode == "soccer":
			soccer_t = 210.0
	if mode == "soccer":
		_setup_soccer()
	if rule == "swap" and mode == "soccer" and not bots.is_empty():
		swap = SWAP.new(self)
		swap.setup()
	if rule == "stew" and mode == "cheese" and not bots.is_empty():
		stew = STEW.new(self)
		stew.setup()
		fog_mat.set_shader_parameter("safe", 999.0)   # 下锅模式没有毒雾（地图外角也不画紫雾）
		safe_r = 999.0
	if rule == "brew" and mode == "cheese" and not bots.is_empty():
		brew = BREW.new(self)
		brew.net_mode = Engine.has_meta("zt_net_match") or replay_mode   # 联机/回放：规则听服务器（录像），这里只画
		brew.setup()
		fog_mat.set_shader_parameter("safe", 999.0)   # 大锅模式没有毒雾
		safe_r = 999.0
	_build_hud()
	if rule == "ratking" and mode == "cheese" and not bots.is_empty():
		king = KING.new(self)
		king.setup()
	_flow()
	if mode == "guard":
		waves_n = 5
		gold = 180
		if big_map:
			var gd: Dictionary = _gd(diff)
			waves_n = int(gd["waves"])
			lives_max = int(gd["cheese"])
			lives = lives_max
			gold = int(gd["gold"]) + 110   # 下面先送的两座炮塔花掉 110
		if stage == 1 and pads.size() >= 2 or big_map:
			# 先送两座炮塔：放在离主厨出生点最近的两个炮塔位
			var order: Array = range(pads.size())
			var sp0: Vector3 = _cell_pos(start_cell)
			order.sort_custom(func(a, b): return (pads[a]["pos"] as Vector3).distance_to(sp0) < (pads[b]["pos"] as Vector3).distance_to(sp0))
			build_pad = int(order[0]) if big_map else 0
			_build("chili")
			build_pad = int(order[1]) if big_map else 1
			_build("honey")
			build_pad = -1
			if not big_map:
				gold = 130
		if big_map:
			_say("难度：%s · %d 个鼠洞 · %d 波" % [String(_gd(diff)["name"]), spawns.size(), waves_n])
			if diff_lab != null:
				diff_lab.text = "难度：" + String(_gd(diff)["name"])
		evo = load("res://scripts/zt_rat_evo.gd").new()
		evo.setup(self)
	elif mode == "soccer":
		pass
	else:
		var pot_p: Vector3 = _cell_pos(pot_cell)
		var n0: int = 0 if stew != null or brew != null else (6 if bots.is_empty() else 2)   # 3v3：开场只有左右各一块，两队离金锅一样远，公平开抢；下锅模式没有奶酪
		for ci in n0:
			var ang: float = TAU * float(ci) / float(n0)
			_drop_cheese(pot_p, pot_p + Vector3(cos(ang) * 2.1, 0.0, sin(ang) * 1.9))
		pass
	cam_at = chef["pos"]
	_intro_start()
	_camera(10.0)
	Engine.time_scale = fast
	# the picture arrives out of the menu's blue rather than cutting in
	veil = ColorRect.new()
	veil.color = Color(0.1, 0.32, 0.86)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(veil)
	var tw := veil.create_tween()
	tw.tween_property(veil, "modulate:a", 0.0, 0.45 * fast).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	print("ZTARENA start mode=", mode, " stage=", stage, " pads=", pads.size(), " spawns=", spawns.size(), " reach=", _reachable())
	if Engine.has_meta("zt_net_match") or replay_mode:
		net = load("res://scripts/pvp/pvp_arena_link.gd").new()
		add_child(net)
		net.attach(self)
	if net == null and not replay_mode and _c3() and swap == null and not OS.get_cmdline_user_args().has("--nojelly"):   # 下锅也开：主推"果冻大乱炖"（用户 2026-12-12 选）
		jelly = load("res://scripts/zt_jelly.gd").new(self)
		if stew != null:
			stew.jel_setup()   # 果冻大乱炖：锅换成布丁盘（stew.setup 跑的时候果冻还没开）
	if replay_mode:
		var rui: Node = load("res://scripts/zt_replay_ui.gd").new()
		add_child(rui)
		rui.call("attach", self)
	elif not demo or OS.get_cmdline_user_args().has("--rec"):
		rec = load("res://scripts/zt_replay_rec.gd").new()
		add_child(rec)
		rec.call("start", self)


func _build_world() -> void:
	kcol = KCOL.duplicate()
	jtheme = {}
	if _c3() and not OS.get_cmdline_user_args().has("--nojellymap"):
		var names: Array = STAGE_NAMES.get(mode, [""])
		jtheme = JellyMap.theme("鼠王巢穴" if rule == "ratking" else String(names[clampi(stage, 1, names.size()) - 1]))
		for k in (jtheme["kcol"] as Dictionary).keys():
			kcol[k] = jtheme["kcol"][k]
	# Light, exposure, camera lens, floor and the wall of counters are the values from scenes/zt_arena.tscn of
	# commit ac11872: sky background, pale blue-violet ambient at 0.78, filmic tone mapping at 0.94 exposure,
	# a warm sun at 1.05 with soft 0.42 shadows, a 34-degree lens.
	# 底层 2.5D 预渲染商业级厨房场景（layer = -1，通过 BG_CANVAS 与上层真 3D 角色/炮塔/阴影无缝融合）
	var bg_layer := CanvasLayer.new()
	bg_layer.layer = -1
	add_child(bg_layer)
	var stage_bg := TextureRect.new()
	var map_file: String = "map_td_lane.jpg" if mode == "guard" else ("map_cheese_grab.jpg" if mode == "cheese" else "map_cheese_soccer.jpg")
	stage_bg.texture = load(A + "25d/" + map_file)
	stage_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stage_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg_layer.add_child(stage_bg)
	stage_bg_rect = stage_bg
	bg_layer.visible = not _use_3d()

	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_CANVAS
	e.background_canvas_max_layer = -1
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.50, 0.58, 0.88)
	e.ambient_light_energy = 0.62
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_exposure = 0.90
	e.tonemap_white = 4.5
	e.glow_enabled = false
	if _use_3d():
		e.background_mode = Environment.BG_COLOR
		e.background_color = Color(0.93, 0.86, 0.74)
	if _c3():
		# 奶酪争霸 3D（第二轮）：环境光回到宪章里的浅蓝紫 (0.58, 0.66, 0.94)、曝光 0.94，但压低环境光强度，
		# 让暖色主光说了算，画面不再整体偏蓝；阴影里仍留有环境光，不会死黑
		e.ambient_light_color = Color(0.58, 0.66, 0.94)
		# 第三轮：环境光颜色仍是宪章的浅蓝紫，强度再降一点，暖色主光说了算，阴影面不再整体发蓝
		e.ambient_light_energy = 0.40
		if _c3():
			# 对齐目标影片：阴影面更通透（环境光颜色和曝光仍是宪章锁定值，只提强度）
			e.ambient_light_energy = 0.40
			# 配色对齐原图：Filmic 会把亮部压灰压暗，这里改用线性色调映射（曝光仍是宪章的 0.94，辉光仍关），颜色按材质原样出
			# GL Compatibility 下线性映射会整体过曝发白（实测），那边保留 Filmic；Mobile / Forward+ 用线性
			if RenderingServer.get_rendering_device() != null:
				e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
			else:
				# GL Compatibility 同样的灯光会亮出一大截（实测发白），环境光压低，主光在下面一起压
				e.ambient_light_energy = 0.24
		e.tonemap_exposure = 0.94
		e.background_color = Color(0.98, 0.90, 0.78)
		# 第三轮：目标图的颜色更饱和、对比更强；在不改曝光（宪章锁定 0.94）的前提下，用环境的色彩调整提一点饱和度和对比度
		e.adjustment_enabled = true
		e.adjustment_saturation = 1.22
		e.adjustment_contrast = 1.06
	we.environment = e
	add_child(we)
	if _c3():
		# 边缘抗锯齿：物体轮廓不再是锯齿和糊边。只在奶酪争霸 3D 里开，离开场景时还原
		c3_msaa_prev = get_viewport().msaa_3d
		get_viewport().msaa_3d = Viewport.MSAA_2X   # 4X 在本机软件渲染器 + 远镜头下会崩溃（实测），2X 稳定，手机上也更省
	var sun := DirectionalLight3D.new()
	sun.transform = Transform3D(Basis(Vector3(0.866025, 0.0, -0.5), Vector3(-0.383022, 0.642788, -0.663414), Vector3(0.321394, 0.766044, 0.55667)), Vector3(0, 16, 8))
	sun.light_color = Color(1.0, 0.97, 0.91)
	sun.light_energy = 0.78
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.64
	sun.shadow_blur = 1.8
	sun.directional_shadow_max_distance = 60.0
	if _use_3d():
		# 主光从左前上方照下来：角色朝镜头的一面是亮的，影子统一落向右后方
		sun.transform = Transform3D(Basis.looking_at(Vector3(0.52, -0.80, -0.24).normalized(), Vector3.UP), Vector3.ZERO)
		sun.light_energy = 0.86
		if _c3():
			# 暖一点、亮一点的主光；影子半透明（0.58）并收窄柔化范围，贴着物体落地；
			# 镜头固定、场地不大：阴影最远 48 米、分两段就够，比默认四段少画一部分投影面数（实测见提交说明）
			sun.light_color = Color(1.0, 0.93, 0.82)
			sun.light_energy = 1.02
			sun.shadow_opacity = 0.58
			sun.shadow_blur = 1.2
			sun.shadow_bias = 0.03
			sun.shadow_normal_bias = 1.2
			sun.directional_shadow_max_distance = 48.0
			sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
			if _c3():
				# 对齐目标影片：影子更淡、更柔
				# 空间感：原图里物体的落地阴影清楚、暗面明显；影子加深但保持柔边
				sun.shadow_opacity = 0.62
				sun.shadow_blur = 2.4
				if RenderingServer.get_rendering_device() == null:
					sun.light_energy = 0.66
				if not jtheme.is_empty():
					# 果冻主题（对照荒野乱斗糖果乐园、OvenSmash）：落地影子清楚、边缘不糊，物件压得住地面
					sun.shadow_opacity = 0.78
					sun.shadow_blur = 1.1
					# 果冻件着色器用包裹光照，背光面也吃阴影，默认偏移下顶面会出斜条纹（阴影粉刺）：偏移加大
					sun.shadow_bias = 0.06
					sun.shadow_normal_bias = 2.6
	add_child(sun)
	cam = Camera3D.new()
	cam.fov = 34.0
	cam.far = 120.0
	add_child(cam)
	cam.current = true
	cam.look_at_from_position(Vector3(0.0, 16.2, 11.4), Vector3(0.0, 0.2, 0.4), Vector3.UP)
	if _c3():
		# 三个模式的 3D 都用大地图，镜头跟着主角走：奶酪争霸、足球 24 × 13，守卫战 26 × 15
		big_map = true
		COLS = 26 if mode == "guard" else 24
		ROWS = 15 if mode == "guard" else 13
		if not cam_dist_set:
			cam_dist = C3_CAM_BIG   # 2026-12-10 用户：地图变大了视野也要变大，镜头从 1.22 拉远到这里（俯角、fov 不变）   # 大地图：镜头略拉远（俯角和 fov 不变），人物约占屏高一成，接近参考影片
	var arena_w: float = float(COLS) * CELL
	var arena_d: float = float(ROWS) * CELL
	# 透明接影地板：受光处 100% 透出 2.5D 商业底图，被 3D 角色/老鼠/炮塔遮挡处投射柔和浅蓝紫真实 3D 阴影
	var floor_mesh := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(arena_w + 6.0, arena_d + 6.0)
	floor_mesh.mesh = pm
	var fm := ShaderMaterial.new()
	fm.shader = load("res://shaders/shadow_catcher.gdshader")
	if _use_3d():
		# 真实的地砖地面：能接收方向光阴影
		pm.size = Vector2(arena_w + 12.0, arena_d + 10.0)
		if mode == "guard" and not _c3():
			fm.shader = load("res://shaders/kitchen_floor3d.gdshader")
			floor_mat3d = fm
		else:
			# 奶酪争霸、奶酪足球：沿用项目原有的棋盘地砖着色器（图案 1 / 2）
			fm.shader = load("res://shaders/kitchen_floor.gdshader")
			fm.set_shader_parameter("pattern_mode", 1 if mode == "cheese" else 2)
			fm.set_shader_parameter("color_cream", Color(0.97, 0.84, 0.58))
			fm.set_shader_parameter("color_sky", Color(0.34, 0.64, 0.93))
			fm.set_shader_parameter("color_grout", Color(0.30, 0.44, 0.66))
			if _c3():
				# 奶酪争霸 3D（第二轮）：独立的地砖着色器，一砖对一格；砖缝、倒角、每块砖的深浅、细小斑点、墙脚和柜脚的接触暗角都在这里
				# 上面给旧着色器设的同名颜色参数会留在材质上，这里清掉，用新着色器自己的默认值
				fm.shader = load("res://shaders/cheese_floor3d.gdshader")
				for pn in ["color_cream", "color_sky", "color_grout", "pattern_mode"]:
					fm.set_shader_parameter(pn, null)
				fm.set_shader_parameter("pot_cell", Vector2(pot_cell))
				fm.set_shader_parameter("color_cream", Color(0.98, 0.86, 0.62))
				fm.set_shader_parameter("color_cream2", Color(0.96, 0.82, 0.57))
				fm.set_shader_parameter("color_sky", Color(0.36, 0.64, 0.93))
				# 第四轮：一砖对一格（2 米），整张图横向 12 块砖，和目标图的砖数一致；蓝砖两三块一组散布
				# 对齐原图：砖更小更密（1 米一块，一格 2×2 块），蓝砖图案仍按 2 米的玩法格分布
				fm.set_shader_parameter("tile_size", 2.0)   # 核对影片：影片里是大块地砖（约一格一块），之前改小是错的
				fm.set_shader_parameter("pattern_size", 2.0)
				fm.set_shader_parameter("c3_pattern", true)
				fm.set_shader_parameter("color_cream", Color(0.97, 0.93, 0.83))   # 影片 B 取色：奶油砖更浅、不发橙
				fm.set_shader_parameter("color_cream2", Color(0.96, 0.90, 0.79))
				fm.set_shader_parameter("color_sky", Color(0.62, 0.84, 0.94))
				fm.set_shader_parameter("color_grout", Color(0.97, 0.85, 0.71))
				if floor_dim < 0.999:
					fm.set_shader_parameter("color_cream", Color(0.97, 0.93, 0.83) * Color(floor_dim, floor_dim * 0.97, floor_dim * 0.92))
					fm.set_shader_parameter("color_cream2", Color(0.96, 0.90, 0.79) * Color(floor_dim, floor_dim * 0.97, floor_dim * 0.92))
					fm.set_shader_parameter("color_sky", Color(0.62, 0.84, 0.94) * Color(floor_dim * 0.82, floor_dim * 0.90, floor_dim))
					fm.set_shader_parameter("color_grout", Color(0.97, 0.85, 0.71) * Color(floor_dim, floor_dim, floor_dim))
				if not jtheme.is_empty():
					# 果冻主题：奶油地砖 + 每张图自己的果冻色砖（砖的图案、大小不变；floor_dim 照样压暗）
					var fc: Array = jtheme["floor"]
					var fd: float = minf(floor_dim, 1.0)
					fm.set_shader_parameter("color_cream", (fc[0] as Color) * Color(fd, fd * 0.97, fd * 0.92))
					fm.set_shader_parameter("color_cream2", (fc[1] as Color) * Color(fd, fd * 0.97, fd * 0.92))
					fm.set_shader_parameter("color_sky", (fc[2] as Color) * Color(fd, fd, fd))
					fm.set_shader_parameter("color_grout", (fc[3] as Color) * Color(fd, fd, fd))
					var ftex: String = JellyMap.A + JellyMap.DIR + "floor_candy.jpg"
					if ResourceLoader.exists(ftex):
						# 用户出的手绘果冻地砖贴图：按这张图的地面色调色（贴图本身是糖果市集的薄荷青）
						fm.set_shader_parameter("use_tex", true)
						fm.set_shader_parameter("floor_tex", load(ftex))
						var gcol: Color = fc[0]
						fm.set_shader_parameter("tex_tint", Color(gcol.r / JellyMap.FLOOR_TEX_MEAN.r, gcol.g / JellyMap.FLOOR_TEX_MEAN.g, gcol.b / JellyMap.FLOOR_TEX_MEAN.b) * Color(fd, fd * 0.98, fd * 0.96))
						jfloor_mat = fm
				fm.set_shader_parameter("grout_width", 0.016)
				fm.set_shader_parameter("counter_front", -arena_d * 0.5 - 0.05)
				fm.set_shader_parameter("side_counter_x", arena_w * 0.5 + 0.05)
				fm.set_shader_parameter("side_counter_z", Vector2(-arena_d * 0.5 - 2.0, arena_d * 0.5 + 1.0))
				# 地图放大后：可走范围、墙脚暗角、蓝砖条带都跟着地图尺寸走（之前固定在 12 × 7，大地图外圈成了另一种颜色）
				fm.set_shader_parameter("arena_half", Vector2(arena_w * 0.5, arena_d * 0.5))
				fm.set_shader_parameter("wall_x", arena_w * 0.5 + 1.38)
				fm.set_shader_parameter("pattern_offset", Vector2(float(COLS - 12) * 0.5, float(ROWS - 7) * 0.5).floor())
				floor_mat3d = fm
	floor_mesh.material_override = fm
	floor_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(floor_mesh)
	if _use_3d():
		if mode == "guard" and not _c3():
			_kitchen_3d(arena_w, arena_d)
		else:
			_arena_ring_3d(arena_w, arena_d)


func _use_3d() -> bool:
	# 三个模式都用 3D 场景（守卫战 6 关共用同一条路线）；--map=2d 或 --art=legacy 回到原来的 2D 背景图
	return map3d and not art_legacy


func _c3() -> bool:
	# 奶酪争霸 3D 场景（第三轮的改动都只在这里为真时生效；守卫战、足球和 2D 回退不受影响）
	# 2026-12-09：奶酪足球也照目标影片 A 用同一套厨房（地砖、柜子、灯光、主厨、特效、血条），所以这里对足球也为真
	# 守卫战：用户在卡片上选了"照影片改成开放场地"（影片 B），也用这套厨房；波次、炮塔、6 关、存档逻辑不变
	return map3d and not art_legacy


func _hero_h() -> float:
	return C3_HERO_H if _c3() else HERO_H


func _contact_shadow(parent: Node3D, width: float) -> void:
	# 脚下的软阴影贴片，让角色和道具贴在地面上（写法取自 main 分支的早期 3D 版本）
	if art_legacy:
		return
	if shadow_mat == null:
		var gr := Gradient.new()
		gr.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
		gr.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.8), Color(1, 1, 1, 0)])
		var tex := GradientTexture2D.new()
		tex.gradient = gr
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(1.0, 0.5)
		tex.width = 64
		tex.height = 64
		shadow_mat = _fx_mat(Color(0.06, 0.09, 0.28, 0.46), false)
		if _c3():
			# 奶酪争霸 3D：脚下软影改成偏暖的中性深色、淡一些，不再发蓝发黑
			shadow_mat.albedo_color = Color(0.22, 0.15, 0.10, 0.36)
			if not jtheme.is_empty():
				# 果冻主题：地面变暗后暖色软影看不出来，改成冷一点、实一点，物件才像压在地上
				shadow_mat.albedo_color = Color(0.03, 0.06, 0.14, 0.58)
		shadow_mat.albedo_texture = tex
		shadow_mat.render_priority = -1
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(width, width)
	mi.mesh = qm
	mi.material_override = shadow_mat
	mi.rotation_degrees.x = -90
	mi.position.y = 0.03
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


func _box3(parent: Node3D, size: Vector3, pos: Vector3, col: Color, rough: float = 0.6) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.material_override = _mat(col, rough)
	parent.add_child(mi)
	return mi


func _prop3(file: String, pos: Vector3, want_h: float, yaw: float = 0.0, shadow: float = 0.0) -> Node3D:
	# 放一个现有的正式模型：按整棵节点树定高、贴地、降金属度
	var ps: PackedScene = _scene(file)
	if ps == null:
		return null
	var holder := Node3D.new()
	holder.position = pos
	add_child(holder)
	var m: Node3D = ps.instantiate()
	holder.add_child(m)
	var acc: Array = [AABB(), false]
	_tree_box(m, Transform3D.IDENTITY, acc)
	var box: AABB = acc[0]
	if bool(acc[1]) and box.size.y > 0.001:
		var k: float = want_h / box.size.y
		var c: Vector3 = box.get_center()
		m.scale = Vector3.ONE * k
		m.position = Vector3(-c.x * k, -box.position.y * k, -c.z * k)
	holder.rotation_degrees.y = yaw
	_polish_pbr(m, 1.05, 0.08, 0.50)
	if not prop_cast:
		_no_shadow(m)
	if shadow > 0.0:
		_contact_shadow(holder, shadow)
	return holder


func _prop_fit(parent: Node3D, file: String, want_h: float) -> void:
	var ps: PackedScene = _scene(file)
	if ps == null:
		return
	var m: Node3D = ps.instantiate()
	parent.add_child(m)
	var acc: Array = [AABB(), false]
	_tree_box(m, Transform3D.IDENTITY, acc)
	var box: AABB = acc[0]
	if bool(acc[1]) and box.size.y > 0.001:
		var k: float = minf(want_h / box.size.y, (CELL - 0.06) / maxf(box.size.x, box.size.z))
		var c: Vector3 = box.get_center()
		m.scale = Vector3.ONE * k
		m.position = Vector3(-c.x * k, -box.position.y * k, -c.z * k)
	_polish_pbr(m, 1.08, 0.08, 0.50)


func _arena_ring_3d(arena_w: float, arena_d: float) -> void:
	# 奶酪争霸 / 奶酪足球的立体外圈。墙体和两侧橱柜由代码生成；后排料理台、冰箱和前景木箱、油桶用现有 GLB 模型。
	# 全部在可走范围之外，不改变碰撞、出生点和玩法
	if _c3():
		# 奶酪争霸走自己的外圈（第二轮：共享网格 + MultiMesh、墙面墙脚细化），足球仍走下面原来的写法
		_cheese_room_3d(arena_w, arena_d)
		return
	var hw: float = arena_w * 0.5
	var hd: float = arena_d * 0.5
	_kb("wall", arena_w + 3.4, 5.0, 0.4, 0.0, 0.0, -hd - 1.7, Transform3D.IDENTITY, 0.05)
	_kb("tile", arena_w + 3.0, 0.95, 0.08, 0.0, 1.60, -hd - 1.47, Transform3D.IDENTITY, 0.02)
	_kb("trim", arena_w + 3.0, 0.12, 0.12, 0.0, 2.50, -hd - 1.46, Transform3D.IDENTITY, 0.03)
	for sx in [-1.0, 1.0]:
		_kb("wall", 0.4, 5.0, arena_d + 4.0, sx * (hw + 1.6), 0.0, 0.3, Transform3D.IDENTITY, 0.05)
		_kb("tile", 0.08, 0.95, arena_d + 3.6, sx * (hw + 1.37), 1.60, 0.3, Transform3D.IDENTITY, 0.02)
		_kb("trim", 0.12, 0.12, arena_d + 3.6, sx * (hw + 1.36), 2.50, 0.3, Transform3D.IDENTITY, 0.03)
	prop_cast = false
	var row: Array = ["counter_sink.glb", "counter_stove.glb", "counter_fridge.glb", "counter_sink.glb", "counter_stove.glb", "counter_sink.glb", "counter_fridge.glb", "counter_stove.glb"]
	for i in (0 if mode == "cheese" else row.size()):
		var fx: float = -hw + 1.4 + float(i) * ((arena_w - 2.8) / float(row.size() - 1))
		_prop3(String(row[i]), Vector3(fx, 0.0, -hd - 0.80), 3.0 if String(row[i]) == "counter_fridge.glb" else 1.75, 0.0, 0.0)
	var gap: float = 3.4 if mode == "soccer" else 0.0
	var spans: Array = [[-hd, -gap], [gap, hd]] if gap > 0.0 else [[-hd, hd]]
	for sp in spans:
		var z0: float = float(sp[0])
		var z1: float = float(sp[1])
		var kinds: Array = []
		for i in maxi(1, int(round((z1 - z0) / 1.55))):
			kinds.append("drawer" if i % 3 == 1 else "door2")
		_cab_run(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-hw - 0.65, 0.0, z1)), z1 - z0, kinds)
		_cab_run(Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(hw + 0.65, 0.0, z0)), z1 - z0, kinds)
	for sx in [-1.0, 1.0]:
		_prop3("block_crate.glb", Vector3(sx * 8.6, 0.0, hd + 1.2), 1.3, 14.0 * sx, 2.4)
		_prop3("barrel.glb", Vector3(sx * 6.9, 0.0, hd + 1.3), 1.4, 0.0, 2.0)
		_bush(sx * 10.9, hd + 1.2, 1.0)
	prop_cast = true
	_kit_commit()


func _cheese_room_3d(arena_w: float, arena_d: float) -> void:
	# 奶酪争霸 3D 外圈（第四轮）：只留一圈背景地柜。全部在可走范围（x ±12、z ±7）之外，不参与碰撞。
	# 后墙一整排地柜，左右两侧地柜从后墙一直连到镜头前。柜体、台面是结构件，用代码搭；水槽、灶台用现有正式模型。
	# 同一种模型只取一份网格和材质，用 MultiMesh 一次画完（_deco），代码搭的结构件按颜色合并成一次绘制（_kb）。
	var hw: float = arena_w * 0.5
	var hd: float = arena_d * 0.5
	var back_front: float = -hd - 0.05          # 后排柜台正面
	var side_front: float = hw + 0.05           # 两侧柜台正面（|x|）
	var wall_in: float = hw + 1.40              # 侧墙内表面
	var back_wall: float = -hd - 1.45           # 后墙内表面
	var dep: float = wall_in - side_front       # 侧边柜深
	# ---- 墙体：后墙、左右墙、墙砖背板、顶线、包角
	_kb("wall", arena_w + 3.4, 5.6, 0.4, 0.0, 0.0, back_wall - 0.2, Transform3D.IDENTITY, 0.05)
	_kb("tile", arena_w + 2.8, 1.05, 0.06, 0.0, C3_TOP + 0.02, back_wall + 0.03, Transform3D.IDENTITY, 0.02)
	_kb("trim", arena_w + 3.4, 0.16, 0.20, 0.0, 5.40, back_wall + 0.05, Transform3D.IDENTITY, 0.03)
	for sx in [-1.0, 1.0]:
		var wx: float = sx * (wall_in + 0.2)
		_kb("wall", 0.4, 5.6, arena_d + 6.0, wx, 0.0, 0.6, Transform3D.IDENTITY, 0.05)
		_kb("tile", 0.06, 1.05, arena_d + 3.0, sx * (wall_in - 0.03), C3_TOP + 0.02, 0.0, Transform3D.IDENTITY, 0.02)
		_kb("trim", 0.20, 0.16, arena_d + 6.0, sx * (wall_in - 0.05), 5.40, 0.6, Transform3D.IDENTITY, 0.03)
		_kb("trim", 0.22, 5.5, 0.22, sx * (wall_in - 0.1), 0.0, back_wall + 0.1, Transform3D.IDENTITY, 0.05)
	# ---- 后排：一整排背景地柜，水槽和灶台嵌在台面里。台面以上不放东西，不抢战斗区的视线（第四轮：去掉烤箱、冰箱、吊柜、搁板和台面道具）
	var x: float = -side_front
	var sink_w: float = _c3_w("counter_sink.glb", 0.0)
	var stove_w: float = _c3_w("counter_stove.glb", 0.0)
	var mid: float = 4.4
	var long_b: float = (2.0 * side_front - 2.0 * sink_w - 2.0 * stove_w - mid - 2.0) * 0.5
	var bx := Transform3D.IDENTITY
	x = _c3_cab_seg(bx, x, back_front, long_b, ["drawer", "door2", "door2"], [])
	x = _c3_glb(bx, x, back_front, "counter_sink.glb", 0.0)
	x = _c3_cab_seg(bx, x, back_front, 1.0, ["drawer"], [])
	x = _c3_glb(bx, x, back_front, "counter_stove.glb", 0.0)
	x = _c3_cab_seg(bx, x, back_front, mid, ["door2", "drawer", "door2"], [])
	x = _c3_glb(bx, x, back_front, "counter_stove.glb", 0.0)
	x = _c3_cab_seg(bx, x, back_front, 1.0, ["drawer"], [])
	x = _c3_glb(bx, x, back_front, "counter_sink.glb", 0.0)
	_c3_cab_seg(bx, x, back_front, side_front - x, ["door2", "door2", "drawer"], [])
	# ---- 两侧：地柜从后墙一直连到镜头前，各嵌一个水槽和一个灶台
	var run_len: float = (hd + 0.6) - back_wall
	for sx in [-1.0, 1.0]:
		var sb: Transform3D = _c3_side_base(sx)
		var u: float = 0.0
		u = _c3_run(sb, sx, u, "", dep, ["door1"], [])                      # 转角柜（侧面被后排挡住）
		u = _c3_run(sb, sx, u, "", 2.6 if sx < 0.0 else 3.4, ["drawer", "door2"], [])
		u = _c3_run(sb, sx, u, "counter_sink.glb" if sx < 0.0 else "counter_stove.glb", 0.0, [], [])
		u = _c3_run(sb, sx, u, "", 3.4 if sx < 0.0 else 2.8, ["door2", "drawer", "door2"], [])
		u = _c3_run(sb, sx, u, "counter_stove.glb" if sx < 0.0 else "counter_sink.glb", 0.0, [], [])
		u = _c3_run(sb, sx, u, "", run_len - u, ["door2", "door2", "drawer"], [])
	# 照目标影片：右侧一台冰箱，三面台面上摆锅、盘、砧板等（KayKit Restaurant Bits，CC0）。全在可走范围之外，不参与碰撞
	var cz: float = back_front - 0.68
	var cx: float = side_front + 0.68
	var dress: Array = [
		["kk/pot_A_stew.gltf", Vector3(-8.6, C3_TOP, cz), 0.62, 20.0], ["kk/dishrack_plates.gltf", Vector3(-3.4, C3_TOP, cz), 0.55, 0.0],
		["kk/cuttingboard.gltf", Vector3(0.6, C3_TOP, cz), 0.10, 12.0], ["kk/knife.gltf", Vector3(1.3, C3_TOP + 0.02, cz + 0.1), 0.06, 70.0],
		["kk/jar_A_medium.gltf", Vector3(5.2, C3_TOP, cz), 0.55, 0.0], ["kk/pot_B.gltf", Vector3(9.3, C3_TOP, cz), 0.55, -15.0],
		["kk/plate.gltf", Vector3(-cx, C3_TOP, -4.4), 0.10, 0.0], ["kk/bowl.gltf", Vector3(-cx, C3_TOP, 1.4), 0.30, 0.0],
		["kk/pan_A.gltf", Vector3(-cx, C3_TOP, 4.6), 0.22, 110.0], ["kk/pot_A_stew.gltf", Vector3(cx, C3_TOP, 3.9), 0.60, -30.0],
		["kk/plate.gltf", Vector3(cx, C3_TOP, 1.2), 0.10, 0.0], ["kk/cuttingboard.gltf", Vector3(cx, C3_TOP, -0.4), 0.10, 95.0],
		["kk/fridge_A_decorated.gltf", Vector3(cx + 0.05, 0.0, -4.9), 3.3, -90.0]]
	if not jtheme.is_empty():
		# 果冻主题：台面上的锅、刀、砧板换成甜品（Kenney Food Kit，CC0），位置不变，再在空着的台面多摆几样
		var spots: Array = [Vector3(-8.6, C3_TOP, cz), Vector3(-3.4, C3_TOP, cz), Vector3(0.6, C3_TOP, cz), Vector3(2.6, C3_TOP, cz),
			Vector3(5.2, C3_TOP, cz), Vector3(9.3, C3_TOP, cz), Vector3(-cx, C3_TOP, -4.4), Vector3(-cx, C3_TOP, 1.4),
			Vector3(-cx, C3_TOP, 4.6), Vector3(cx, C3_TOP, 3.9), Vector3(cx, C3_TOP, 1.2), Vector3(cx, C3_TOP, -0.4)]
		var jd: Array = []
		for i in spots.size():
			var it: Array = JellyMap.DRESS[i % JellyMap.DRESS.size()]
			jd.append([String(it[0]), spots[i], float(it[1]), float(i * 47 % 360)])
		jd.append(dress[dress.size() - 1])   # 冰箱留着（已经调成粉紫色）
		dress = jd
	for d in dress:
		if not ResourceLoader.exists(A + String(d[0])):
			continue
		var dh := Node3D.new()
		add_child(dh)
		dh.position = d[1]
		var dp := _c3_model(dh, String(d[0]), Vector3(0.0, float(d[2]), 0.0), Vector3.ZERO, float(d[3]))
		if dp != null:
			_no_shadow(dp)
	_deco_commit()
	var wall_sh: Shader = load("res://shaders/cheese_wall3d.gdshader")
	var over: Dictionary = {}
	for k in ["wall", "tile"]:
		var wm := ShaderMaterial.new()
		wm.shader = wall_sh
		wm.set_shader_parameter("base_color", kcol[k])
		wm.set_shader_parameter("tiled", k == "tile")
		over[k] = wm
	var before: int = get_child_count()
	_kit_commit(over)
	# 外圈结构件全在场地外，投影只会落在柜脚和墙根，关掉投影少画一遍阴影
	for i in range(before, get_child_count()):
		var gi := get_child(i) as GeometryInstance3D
		if gi != null:
			gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not c3_missing.is_empty():
		print("ZTPROPS missing (assets/zt/props/<name>.glb): ", c3_missing)


# ---- 奶酪争霸 3D（第三轮）厨房的小工具
# 柜台模型的缩放：水槽按台面高度 C3_TOP 定（模型里水槽台面在 0.72 处），灶台按顶面 0.98 处定；烤箱、冰箱按给定高度
const C3_GLB_TOP: Dictionary = {"counter_sink.glb": 0.72, "counter_stove.glb": 0.98}
const C3_SWAP: Dictionary = {"counter_fridge.glb": "props/fridge.glb", "goal_oven.glb": "props/oven.glb"}


func _c3_res(file: String) -> String:
	var swap: String = String(C3_SWAP.get(file, ""))
	return swap if swap != "" and _scene(swap) != null else file


func _c3_k(file0: String, want_h: float) -> float:
	var file: String = _c3_res(file0)
	var ps: PackedScene = _scene(file)
	if ps == null:
		return 1.0
	if not deco_src.has(file):
		_deco(file, Vector3(0, -100, 0), 1.0, 0.0, 0.0)
		(deco_xf[file] as Array).pop_back()
	var box: AABB = deco_src[file]["box"]
	var h: float = want_h if want_h > 0.0 else C3_TOP / float(C3_GLB_TOP.get(file, 1.0)) * box.size.y
	return h / maxf(box.size.y, 0.001)


func _c3_w(file0: String, want_h: float) -> float:
	var file: String = _c3_res(file0)
	var k: float = _c3_k(file, want_h)
	return (deco_src[file]["box"] as AABB).size.x * k if deco_src.has(file) else 1.0


func _c3_d(file0: String, want_h: float) -> float:
	var file: String = _c3_res(file0)
	var k: float = _c3_k(file, want_h)
	return (deco_src[file]["box"] as AABB).size.z * k if deco_src.has(file) else 1.0


func _c3_glb(xf: Transform3D, x: float, front: float, file0: String, want_h: float, tops: Array = []) -> float:
	# 后排：一个柜台模型，正面贴齐 front，左边从 x 开始；后面不够深的部分用柜体补齐到墙。返回右边的 x
	# 冰箱、烤箱有新的正式模型（assets/zt/props/fridge.glb、oven.glb）时自动换上，按同样的高度和位置摆
	var file: String = _c3_res(file0)
	var w: float = _c3_w(file, want_h)
	var d: float = _c3_d(file, want_h)
	var k: float = _c3_k(file, want_h)
	var h: float = (deco_src[file]["box"] as AABB).size.y * k
	var yaw: float = rad_to_deg(atan2(xf.basis.z.x, xf.basis.z.z))
	_deco(file, xf * Vector3(x + w * 0.5, 0.0, front - d * 0.5), h, yaw, 0.0)
	if d < 1.38:
		_kb("c3cab", w, C3_TOP - 0.06, 1.40 - d, x + w * 0.5, 0.0, front - d - (1.40 - d) * 0.5, xf, 0.04)
	for i in tops.size():
		var tx: float = x + w * (float(i) + 0.5) / float(tops.size())
		_top(String(tops[i]), xf * Vector3(tx, _c3_surface(file, want_h), front - d * 0.5), 0.0, 0.0)
	return x + w


func _c3_surface(file: String, want_h: float) -> float:
	# 道具放在模型顶面上：灶台在灶眼上，其余在台面高度
	if file == "counter_stove.glb":
		return C3_TOP + 0.02
	if file == "counter_sink.glb":
		return C3_TOP
	return _c3_k(file, want_h) * (deco_src[file]["box"] as AABB).size.y if deco_src.has(file) else C3_TOP


func _c3_cab_seg(xf: Transform3D, x: float, front: float, length: float, kinds: Array, tops: Array) -> float:
	# 后排的一段代码搭的地柜：踢脚、柜体、门或抽屉、整块台面；台面上按 tops 等距摆道具
	if length < 0.3:
		return x + maxf(length, 0.0)
	var cz: float = front - 0.70
	_kb("kick", length - 0.06, 0.14, 1.20, x + length * 0.5, 0.0, cz - 0.08, xf, 0.03)
	_kb("c3cab", length - 0.02, C3_TOP - 0.20, 1.34, x + length * 0.5, 0.12, cz - 0.02, xf, 0.06)
	_kbf("c3top", length + 0.02, 0.12, 1.44, x + length * 0.5, C3_TOP - 0.12, cz + 0.01, xf, 0.05)
	var mw: float = length / float(kinds.size())
	for i in kinds.size():
		var mx: float = x + (float(i) + 0.5) * mw
		_c3_front(xf, String(kinds[i]), mx, mw, front + 0.0)
	for i in tops.size():
		var tx: float = x + length * (float(i) + 0.5) / float(tops.size())
		_top(String(tops[i]), xf * Vector3(tx, C3_TOP, front - 0.62), 0.0, 0.0)
	return x + length


func _c3_front(xf: Transform3D, kind: String, mx: float, mw: float, fz: float) -> void:
	if kind == "door2":
		for sd in [-1.0, 1.0]:
			_kb("c3door", mw * 0.5 - 0.10, C3_TOP - 0.46, 0.07, mx + sd * mw * 0.25, 0.24, fz - 0.02, xf, 0.04)
			_kb("c3handle", 0.07, 0.26, 0.07, mx + sd * 0.10, C3_TOP - 0.60, fz + 0.03, xf, 0.03)
	elif kind == "door1":
		_kb("c3door", mw - 0.14, C3_TOP - 0.46, 0.07, mx, 0.24, fz - 0.02, xf, 0.04)
		_kb("c3handle", 0.07, 0.26, 0.07, mx + mw * 0.32, C3_TOP - 0.60, fz + 0.03, xf, 0.03)
	elif kind == "drawer":
		for k in 3:
			_kb("c3door", mw - 0.14, 0.24, 0.07, mx, 0.24 + float(k) * 0.29, fz - 0.02, xf, 0.035)
			_kb("c3handle", minf(0.40, mw * 0.4), 0.06, 0.07, mx, 0.33 + float(k) * 0.29, fz + 0.03, xf, 0.03)


func _c3_side_base(sx: float) -> Transform3D:
	# 侧边地柜的局部坐标：局部 +Z 朝场内，局部 Z=0 是柜子正面线。左墙局部 +X 朝 -z，右墙局部 +X 朝 +z
	return Transform3D(Basis(Vector3.UP, PI * 0.5 if sx < 0.0 else -PI * 0.5), Vector3(sx * (COLS * CELL * 0.5 + 0.05), 0.0, 0.0))


func _c3_run(sb: Transform3D, sx: float, u: float, file: String, length: float, kinds: Array, tops: Array) -> float:
	# 侧边从后墙往前第 u 米处放一段：file 为空时是代码搭的地柜（长 length），否则是柜台模型。返回新的 u
	var back_wall: float = -float(ROWS) * CELL * 0.5 - 1.45
	var w: float = length if file == "" else _c3_w(file, 0.0)
	if w < 0.3:
		return u + maxf(w, 0.0)
	var x0: float = -(back_wall + u + w) if sx < 0.0 else (back_wall + u)
	if file == "":
		_c3_cab_seg(sb, x0, 0.0, w, kinds, tops)
	else:
		_c3_glb(sb, x0, 0.0, file, 0.0, tops)
	return u + w


func _c3_upper(xf: Transform3D, length: float, count: int) -> void:
	# 吊柜：局部原点在墙面左端，正面朝局部 +Z
	_kb("c3cab", length, 1.10, 0.70, length * 0.5, 2.45, 0.35, xf, 0.08)
	_kbf("c3top", length + 0.10, 0.10, 0.78, length * 0.5, 3.55, 0.37, xf, 0.04)
	var mw: float = length / float(count)
	for i in count:
		var cx: float = (float(i) + 0.5) * mw
		_kb("c3door", mw - 0.12, 0.92, 0.07, cx, 2.54, 0.71, xf, 0.035)
		_kb("c3handle", 0.07, 0.24, 0.07, cx + mw * 0.30 * (1.0 if i % 2 == 0 else -1.0), 2.60, 0.76, xf, 0.03)


# 台面道具：有正式模型（assets/zt/props/<名字>.glb）就摆上；没有时用项目里已有的同类正式模型；都没有就记下来，不用方块凑数
const C3_PROPS: Dictionary = {
	# 名字: [目标高度（米）, 项目里已有的同类正式模型（没有就空着）]
	"stock_pot": [0.50, "soup_pot.glb"], "frying_pan": [0.22, ""], "honey_jar": [0.55, "turret_honey.glb"],
	"plate_stack": [0.34, ""], "cutting_board": [0.10, ""], "board_knife": [0.16, ""], "knife_block": [0.55, ""],
	"tomato": [0.26, ""], "bowl": [0.24, ""], "spice_jars": [0.36, ""], "jar_set": [0.42, ""], "fruit_bowl": [0.40, ""],
	"bread": [0.24, ""], "cheese_wedge": [0.20, "cheese_gem.glb"]}


func _top(name: String, pos: Vector3, want_h: float, yaw: float) -> void:
	var spec: Array = C3_PROPS.get(name, [0.3, ""])
	var h: float = want_h if want_h > 0.0 else float(spec[0])
	var hsh: int = absi(int(pos.x * 37.0) + int(pos.z * 91.0))
	var turn: float = yaw + float(hsh % 9 - 4) * 9.0
	if _scene(PROP_DIR + name + ".glb") != null:
		c3_small[PROP_DIR + name + ".glb"] = true
		_deco(PROP_DIR + name + ".glb", pos, h, turn, 0.0)
	elif String(spec[1]) != "" and _scene(String(spec[1])) != null:
		c3_small[String(spec[1])] = true
		_deco(String(spec[1]), pos, h, turn, 0.0)
	else:
		c3_missing[name] = int(c3_missing.get(name, 0)) + 1


# 奶酪争霸 3D 的墙外摆设：同一个文件只解析一次，记下它的 Mesh、导入时的节点变换和外框，之后每摆一个只记一个 Transform3D
var deco_src: Dictionary = {}
var deco_xf: Dictionary = {}
var deco_shadow: Array = []
const DECO_LOD_BIAS: float = 0.3      # 墙外摆设离镜头远、不参与玩法：提前换到低面数 LOD
const BLOCK_LOD_BIAS: float = 0.5     # 场内障碍物离镜头近一些，LOD 换得晚一点
const BUSH_LOD_BIAS: float = 0.15     # 灌木叶片细碎，降面后看不出差别
const C3_PROP_LOD_BIAS: float = 0.06   # 第三轮台面道具（见 _deco_commit）
var c3_small: Dictionary = {}           # 第三轮作为台面道具摆放的模型文件
const C3_BLOCK_LOD_BIAS: float = 0.3  # 第三轮场内障碍物数量多了一倍（成对、叠放），LOD 提前一点换，近景截图里看不出差别


func _deco(file: String, pos: Vector3, want_h: float, yaw: float, shadow: float) -> void:
	if not deco_src.has(file):
		var ps: PackedScene = _scene(file)
		if ps == null:
			return
		var m: Node3D = ps.instantiate()
		var mis: Array = m.find_children("*", "MeshInstance3D", true, false)
		var acc: Array = [AABB(), false]
		_tree_box(m, Transform3D.IDENTITY, acc)
		var parts: Array = []
		for mn in mis:
			var mi: MeshInstance3D = mn
			if mi.mesh == null:
				continue
			# 从模型根到这个网格的变换（和 _prop3 的定高、贴地写法一致：根节点自己的变换也算进去）
			var t: Transform3D = mi.transform
			var p: Node = mi.get_parent()
			while p != null and p != m:
				t = (p as Node3D).transform * t
				p = p.get_parent()
			t = m.transform * t
			for si in mi.mesh.get_surface_count():
				var m0: Material = mi.get_active_material(si)
				var mat: Material = m0
				if m0 is StandardMaterial3D:
					# 与 _polish_pbr(…, 1.05, 0.08, 0.50) 同样的调整，但一种模型只复制一次
					var sm: StandardMaterial3D = m0.duplicate()
					sm.metallic = minf(sm.metallic, 0.08)
					sm.roughness = maxf(sm.roughness, 0.50)
					sm.albedo_color = Color(sm.albedo_color.r * 1.05, sm.albedo_color.g * 1.05, sm.albedo_color.b * 1.05, sm.albedo_color.a)
					if _c3():
						_c3_grade(sm, file)
					mat = sm
				parts.append({"mesh": mi.mesh, "surface": si, "xf": t, "mat": mat})
		m.free()
		if not bool(acc[1]) or parts.is_empty():
			return
		deco_src[file] = {"box": acc[0], "parts": parts}
		deco_xf[file] = []
	var src: Dictionary = deco_src[file]
	var box: AABB = src["box"]
	var k: float = want_h / maxf(box.size.y, 0.001)
	var c: Vector3 = box.get_center()
	var fit := Transform3D(Basis.from_scale(Vector3.ONE * k), Vector3(-c.x * k, -box.position.y * k, -c.z * k))
	deco_xf[file].append(Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), pos) * fit)
	if shadow > 0.0:
		deco_shadow.append(Transform3D(Basis.from_scale(Vector3(shadow, 1.0, shadow)), pos + Vector3(0.0, 0.03, 0.0)))


# 奶酪争霸 3D（第三轮）统一材质：所有场景 GLB 金属度 0、粗糙度不低于 0.62（不再反光发灰），再按模型调亮度和色调，
# 让贴图颜色不一的柜台、木箱、锅、蜂蜜罐落在同一套明快的玩具质感里。[亮度, 色调]
const C3_GRADE: Dictionary = {
	"counter_sink.glb": [1.10, Color(0.86, 0.98, 0.98)], "counter_stove.glb": [1.08, Color(0.86, 0.98, 0.98)],
	"counter_fridge.glb": [1.06, Color(1.0, 0.93, 1.06)], "goal_oven.glb": [1.0, Color(1.0, 1.0, 1.0)],
	"block_crate.glb": [1.40, Color(1.06, 1.0, 0.92)], "block_island.glb": [1.40, Color(1.03, 1.0, 0.95)],
	"soup_pot.glb": [1.05, Color(1.0, 1.0, 1.0)], "turret_honey.glb": [1.30, Color(1.03, 1.0, 0.95)],
	"block_bush.glb": [1.05, Color(1.15, 1.38, 0.98)],
	"c3_island.glb": [1.05, Color(1.50, 1.66, 1.38)], "c3_crate.glb": [1.62, Color(1.04, 1.0, 0.92)],
	"fridge_A_decorated.gltf": [1.05, Color(1.35, 0.95, 1.55)]}


func _c3_grade(sm: StandardMaterial3D, file: String) -> void:
	var g: Array = C3_GRADE.get(file.get_file(), [1.0, Color(1, 1, 1)])
	var tint: Color = g[1]
	if not jtheme.is_empty() and file.get_file() == "block_bush.glb":
		tint = jtheme["bush"]   # 果冻主题：草丛调成青柠果冻绿（正式的果冻生菜丛模型到了就不走这里）
	var b: float = float(g[0]) / 1.05
	sm.metallic = 0.0
	sm.metallic_specular = 0.35
	sm.roughness = maxf(sm.roughness, 0.62)
	sm.albedo_color = Color(sm.albedo_color.r * b * tint.r, sm.albedo_color.g * b * tint.g, sm.albedo_color.b * b * tint.b, sm.albedo_color.a)


func _c3_polish(root: Node, file: String) -> void:
	# 场内障碍物、汤锅等独立节点树用的同一套材质处理（与 _deco 里一致）
	for mn in root.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = mn
		if mi.mesh == null:
			continue
		for si in mi.mesh.get_surface_count():
			var m0: Material = mi.get_active_material(si)
			if m0 is StandardMaterial3D and not jtheme.is_empty() and file.get_file() in ["block_bush.glb", "jelly_bush.glb"] and (m0 as StandardMaterial3D).albedo_texture != null:
				mi.set_surface_override_material(si, _candy_bush_mat((m0 as StandardMaterial3D).albedo_texture))
			elif m0 is StandardMaterial3D:
				var m: StandardMaterial3D = m0.duplicate()
				m.albedo_color = Color(m.albedo_color.r * 1.05, m.albedo_color.g * 1.05, m.albedo_color.b * 1.05, m.albedo_color.a)
				_c3_grade(m, file)
				if file.begins_with(JellyMap.DIR) and m.albedo_texture != null and not file.ends_with("jelly_bush.glb"):
					mi.set_surface_override_material(si, _jelly_prop_mat(m.albedo_texture, file))
					continue
				if file.begins_with(JellyMap.DIR):
					# 用户用 TRELLIS 做的果冻件：贴图本身是亮的糖果色，但这套战斗灯光会把模型压暗成暗红/土黄。
					# 用贴图自发一点光把暗面托起来（像糖果透光），再加一圈边缘光，颜色接近参考图
					m.roughness = 0.55
					m.emission_enabled = true
					m.emission = Color(1, 1, 1)
					m.emission_texture = m.albedo_texture
					m.emission_energy_multiplier = 0.26
					m.rim_enabled = true
					m.rim = 0.35
					m.rim_tint = 0.7
				mi.set_surface_override_material(si, m)


func _jelly_decals(rows: Array) -> void:
	# 果冻主题：地上随手撒的奶油印、糖针、果酱印、糖豆（用户出的贴花图 jelly_map/decal_*.png），
	# 平贴地面、按格子位置固定（每局一样），大约每 6 格一个；只是画面，不影响走路和碰撞
	if jtheme.is_empty() or not _c3():
		return
	var names: Array = ["decal_cream", "decal_sprinkles", "decal_jam", "decal_dots"]
	var mats: Array = []
	for n in names:
		var f: String = JellyMap.A + JellyMap.DIR + n + ".png"
		if not ResourceLoader.exists(f):
			return
		var m := StandardMaterial3D.new()
		m.albedo_texture = load(f)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.5
		m.roughness = 0.8
		mats.append(m)
	for r in rows.size():
		var row: String = rows[r]
		for c in row.length():
			if row.substr(c, 1) != ".":
				continue
			var hv: int = absi(hash(Vector2i(c * 7 + 3, r * 13 + 5)))
			if hv % 6 != 0:
				continue
			var k: int = (hv / 6) % names.size()
			var mi := MeshInstance3D.new()
			var qm := QuadMesh.new()
			var sz: float = 0.9 + float((hv / 24) % 5) * 0.14
			qm.size = Vector2(sz, sz)
			mi.mesh = qm
			mi.material_override = mats[k]
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var p: Vector3 = _cell_pos(Vector2i(c, r))
			mi.position = p + Vector3(float((hv / 120) % 7 - 3) * 0.15, 0.025, float((hv / 840) % 7 - 3) * 0.15)
			mi.rotation_degrees = Vector3(-90.0, float(hv % 360), 0.0)
			add_child(mi)


var jfloor_mat: ShaderMaterial = null
func _jelly_floor_patches(rows: Array) -> void:
	# 地面分两种：障碍物周围（一格内）铺手绘方砖，其余是一整片连续地面（照参考游戏，不再满地棋盘格）
	var plain_f: String = JellyMap.A + JellyMap.DIR + "floor_plain.jpg"
	if jfloor_mat == null or not ResourceLoader.exists(plain_f):
		return   # 还没有连续地面贴图（C3）：先满地铺砖。试过拿砖面放大当连续地面，和砖太像，看着像缺了砖
	var w: int = COLS
	var h: int = rows.size()
	var img := Image.create(w, h, false, Image.FORMAT_RG8)   # R = 这一格铺砖，G = 这一格是实心障碍物（脚下压暗用）
	for r in h:
		var row: String = rows[r]
		for c in mini(w, row.length()):
			var on := false
			for dr in [-1, 0, 1]:
				for dc in [-1, 0, 1]:
					var rr: int = r + dr
					var cc: int = c + dc
					if rr < 0 or rr >= h or cc < 0 or cc >= row.length():
						continue
					var ch: String = String(rows[rr]).substr(cc, 1)
					if not (ch in [".", "H", "O", "g", "G"]):
						on = true
			var solid: bool = not (row.substr(c, 1) in [".", "H", "O", "g", "G", "B"])
			img.set_pixel(c, r, Color(1.0 if on else 0.0, 1.0 if solid else 0.0, 0.0))
	jfloor_mat.set_shader_parameter("use_patch", true)
	jfloor_mat.set_shader_parameter("plain_tex", load(plain_f))
	jfloor_mat.set_shader_parameter("patch_mask", ImageTexture.create_from_image(img))
	jfloor_mat.set_shader_parameter("grid_size", Vector2(w, h))


var _jprop_mats: Dictionary = {}
func _jelly_prop_mat(tex: Texture2D, file: String) -> ShaderMaterial:
	# 用户做的果冻件换成果冻材质（assets/shaders/zt_jelly_prop.gdshader）；方块和长条按这张图的果冻色重上色
	var key: String = file + str(tex.get_instance_id())
	if _jprop_mats.has(key):
		return _jprop_mats[key]
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/shaders/zt_jelly_prop.gdshader")
	mat.set_shader_parameter("tex", tex)
	var col: Color = jtheme.get("jelly_" + file.get_file().get_basename(), Color(0, 0, 0, 0))
	mat.set_shader_parameter("recolor", 0.0 if col.a == 0.0 else 1.0)
	if file.get_file() == "jelly_cube.glb":
		mat.set_shader_parameter("cut_below", 0.01)
	if file.get_file() == "caramel_block.glb":
		# 焦糖块贴图上的白高光和下面一道弧线，进游戏后看着像一张咧嘴笑的脸（版权红线：不要带脸的东西）：把贴图里的白高光涂成巧克力色，高光交给着色器
		mat.set_shader_parameter("kill_white", 1.0)
		mat.set_shader_parameter("kill_white_to", Color(0.36, 0.19, 0.12))
	if file.get_file() == "marsh_wall.glb" or file.get_file() == "lolli_post.glb":
		# 奶油色棉花糖本身就很亮，果冻透光那套会把它冲成一块白，粉色夹心也看不见：透光、边缘光调低
		mat.set_shader_parameter("inner_glow", 0.06)
		mat.set_shader_parameter("edge_light", 0.18)
	if col.a > 0.0:
		mat.set_shader_parameter("jelly_color", col)
	_jprop_mats[key] = mat
	return mat


var _cbush_mats: Dictionary = {}
func _candy_bush_mat(tex: Texture2D) -> ShaderMaterial:
	# 果冻主题：叶子草丛按贴图明暗重新上色成棉花糖色（只换颜色，形状、碰撞、隐身不变）
	if _cbush_mats.has(tex):
		return _cbush_mats[tex]
	var sh := Shader.new()
	sh.code = """shader_type spatial;
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform vec4 c_hi : source_color;
uniform vec4 c_lo : source_color;
void fragment() {
	vec4 t = texture(tex, UV);
	float l = smoothstep(0.04, 0.50, dot(t.rgb, vec3(0.30, 0.59, 0.11)));
	ALBEDO = mix(c_lo.rgb, c_hi.rgb, l);
	ROUGHNESS = 0.48;
	SPECULAR = 0.45;
	RIM = 0.35;
	RIM_TINT = 0.6;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("tex", tex)
	mat.set_shader_parameter("c_hi", jtheme["bush_hi"])
	mat.set_shader_parameter("c_lo", jtheme["bush_lo"])
	_cbush_mats[tex] = mat
	return mat


func _deco_commit() -> void:
	for file in deco_xf.keys():
		var list: Array = deco_xf[file]
		if list.is_empty():
			continue
		for part in deco_src[file]["parts"]:
			var mesh: Mesh = part["mesh"]
			if mesh.get_surface_count() > 1:
				# 多个材质槽的模型：把这一槽单独拿出来，各自一个 MultiMesh
				var one := ArrayMesh.new()
				one.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, mesh.surface_get_arrays(int(part["surface"])))
				mesh = one
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = mesh
			mm.instance_count = list.size()
			for i in list.size():
				mm.set_instance_transform(i, (list[i] as Transform3D) * (part["xf"] as Transform3D))
			var mmi := MultiMeshInstance3D.new()
			mmi.name = "Deco_" + String(file).get_basename()
			mmi.multimesh = mm
			mmi.material_override = part["mat"]
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mmi.lod_bias = DECO_LOD_BIAS
			if _c3() and c3_small.has(file):
				# 第三轮的台面道具只有几十厘米高：一个 MultiMesh 的外框横跨整个厨房，按外框选 LOD 会一直用最高精度，这里压低
				mmi.lod_bias = C3_PROP_LOD_BIAS
			add_child(mmi)
	if not deco_shadow.is_empty():
		# 墙外摆设脚下的软影也合成一次绘制
		_contact_shadow(self, 1.0)
		var probe: MeshInstance3D = get_child(get_child_count() - 1)
		var qm: Mesh = probe.mesh
		var smat: Material = probe.material_override
		probe.free()
		var flat := Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3.ZERO)
		var mm2 := MultiMesh.new()
		mm2.transform_format = MultiMesh.TRANSFORM_3D
		mm2.mesh = qm
		mm2.instance_count = deco_shadow.size()
		for i in deco_shadow.size():
			mm2.set_instance_transform(i, (deco_shadow[i] as Transform3D) * flat)
		var smi := MultiMeshInstance3D.new()
		smi.name = "Deco_shadows"
		smi.multimesh = mm2
		smi.material_override = smat
		smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(smi)
	deco_xf.clear()
	deco_shadow.clear()


func _soccer_goals_3d() -> void:
	# 足球模式的两个球门：现有的烤箱球门模型，加一副标出球门宽度（±2.8）的门框
	var hw: float = float(COLS) * CELL * 0.5
	if _c3():
		# 照目标影片 A：红色门框 + 白色球网，立在场地边线里面（不再用烤箱球门）。只是画面，进球判定仍是原来的 ±2.8
		var net := StandardMaterial3D.new()
		net.albedo_texture = _fx_tex("net")
		net.albedo_color = Color(1.0, 0.98, 0.94)
		net.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		net.alpha_scissor_threshold = 0.4
		net.cull_mode = BaseMaterial3D.CULL_DISABLED
		net.texture_repeat = true
		net.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		net.uv1_scale = Vector3(1, 1, 1)
		for sx in [-1.0, 1.0]:
			var gx0: float = sx * (hw - 1.25)
			var gx1: float = sx * (hw + 0.25)
			var gh: float = 3.4    # 影片里球门约为主厨身高的 1.3 倍
			var gz: float = 2.4
			for sz in [-1.0, 1.0]:
				_kb("red", 0.30, gh, 0.30, gx0, 0.0, sz * gz, Transform3D.IDENTITY, 0.13)
				_kb("red", 0.26, 1.0, 0.26, gx1, 0.0, sz * gz, Transform3D.IDENTITY, 0.11)
				# 侧边斜杆：从前柱顶到后柱顶
				var a0 := Vector3(gx0, gh - 0.12, sz * gz)
				var a1 := Vector3(gx1, 0.95, sz * gz)
				var dv: Vector3 = a1 - a0
				var bs := Basis(Vector3(0, 0, 1), atan2(-dv.x, dv.y))
				_kb("red", 0.24, dv.length(), 0.24, a0.x, a0.y, a0.z, Transform3D.IDENTITY, 0.10, bs)
			_kb("red", 0.30, 0.30, gz * 2.0 + 0.30, gx0, gh - 0.28, 0.0, Transform3D.IDENTITY, 0.13)
			_kb("red", 0.26, 0.26, gz * 2.0 + 0.26, gx1, 0.80, 0.0, Transform3D.IDENTITY, 0.11)
			_kb("red", 0.22, 0.22, gz * 2.0, gx1, 0.0, 0.0, Transform3D.IDENTITY, 0.09)
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			var quads: Array = [
				[Vector3(gx0, gh - 0.15, -gz), Vector3(gx0, gh - 0.15, gz), Vector3(gx1, 0.9, gz), Vector3(gx1, 0.9, -gz)],
				[Vector3(gx1, 0.9, -gz), Vector3(gx1, 0.9, gz), Vector3(gx1, 0.0, gz), Vector3(gx1, 0.0, -gz)],
				[Vector3(gx0, gh - 0.15, -gz), Vector3(gx1, 0.9, -gz), Vector3(gx1, 0.0, -gz), Vector3(gx0, 0.0, -gz)],
				[Vector3(gx0, gh - 0.15, gz), Vector3(gx1, 0.9, gz), Vector3(gx1, 0.0, gz), Vector3(gx0, 0.0, gz)]]
			for q in quads:
				var uu: float = (q[1] as Vector3).distance_to(q[0]) / 0.55
				var vv: float = (q[2] as Vector3).distance_to(q[1]) / 0.55
				var uvs: Array = [Vector2(0, 0), Vector2(uu, 0), Vector2(uu, vv), Vector2(0, vv)]
				for k in [0, 1, 2, 0, 2, 3]:
					st.set_uv(uvs[k])
					st.add_vertex(q[k])
			var nm := MeshInstance3D.new()
			nm.mesh = st.commit()
			nm.material_override = net
			nm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(nm)
		_kit_commit()
		return
	for sx in [-1.0, 1.0]:
		_prop3("goal_oven.glb", Vector3(sx * (hw + 0.85), 0.0, 0.0), 3.0, -90.0 * sx, 3.6)
		var col: String = "red" if sx > 0.0 else "cab"
		for sz in [-1.0, 1.0]:
			_kb(col, 0.34, 2.7, 0.34, sx * (hw + 0.05), 0.0, sz * 2.95, Transform3D.IDENTITY, 0.14)
		_kb(col, 0.34, 0.34, 6.24, sx * (hw + 0.05), 2.7, 0.0, Transform3D.IDENTITY, 0.14)
	_kit_commit()


func _no_shadow(n: Node) -> void:
	if n is GeometryInstance3D:
		(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in n.get_children():
		_no_shadow(c)


const KCOL: Dictionary = {
	"wall": Color(0.99, 0.93, 0.80), "tile": Color(0.82, 0.92, 0.98), "trim": Color(0.96, 0.58, 0.28),
	"cab": Color(0.36, 0.63, 0.92), "door": Color(0.60, 0.81, 0.98), "top": Color(0.99, 0.66, 0.32), "kick": Color(0.20, 0.32, 0.58),
	"handle": Color(1.0, 0.84, 0.28), "steel": Color(0.84, 0.89, 0.95), "iron": Color(0.25, 0.27, 0.36), "glass": Color(0.72, 0.91, 1.0),
	"wood": Color(0.84, 0.58, 0.32), "wood_d": Color(0.64, 0.41, 0.22), "leaf": Color(0.33, 0.72, 0.32), "leaf_l": Color(0.52, 0.85, 0.38),
	"red": Color(0.93, 0.30, 0.25), "white": Color(0.98, 0.98, 0.96), "flame": Color(1.0, 0.60, 0.14), "stone": Color(0.88, 0.76, 0.58),
	"hole": Color(0.10, 0.07, 0.10), "fridge": Color(0.74, 0.91, 0.97),
	# 奶酪争霸 3D（第三轮）的地柜配色：取自 counter_sink / counter_stove 贴图的浅蓝柜身和桃色台面，代码搭的柜子和模型连在一起不跳色
	"c3cab": Color(0.30, 0.45, 0.53), "c3door": Color(0.40, 0.57, 0.65), "c3top": Color(0.93, 0.72, 0.54), "c3handle": Color(0.95, 0.74, 0.54),   # 取自影片 B 的灰青柜身、桃色台面和拉手
	"c3brick": Color(0.99, 0.83, 0.61), "c3brick_d": Color(0.90, 0.66, 0.46), "soil": Color(0.42, 0.28, 0.18)}


func _rbox(w: float, h: float, d: float, r: float, flat_top: bool = false) -> ArrayMesh:
	# 圆角方块：四个竖边倒圆，顶边收一圈斜角；原点在底面中心
	# flat_top：顶面单独算法线（不和斜角一起平滑），顶面是平的；只有奶酪争霸 3D 的砖块用，默认 false 时与原来完全一样
	var key: String = "%.3f_%.3f_%.3f_%.3f%s" % [w, h, d, r, "_f" if flat_top else ""]
	if rbox_cache.has(key):
		return rbox_cache[key]
	r = clampf(r, 0.005, minf(w, d) * 0.48)
	var bev: float = minf(r * 0.7, h * 0.3)
	var rings: Array = []
	for lv in [[0.0, 0.0], [h - bev, 0.0], [h, bev]]:
		var ins: float = float(lv[1])
		var rr: float = maxf(r - ins, 0.004)
		var ring := PackedVector3Array()
		for k in 4:
			var cx: float = (w * 0.5 - ins - rr) * (1.0 if (k == 0 or k == 3) else -1.0)
			var cz: float = (d * 0.5 - ins - rr) * (1.0 if k < 2 else -1.0)
			for sgm in 4:
				var ang: float = PI * 0.5 * (float(k) + float(sgm) / 3.0)
				ring.append(Vector3(cx + cos(ang) * rr, float(lv[0]), cz + sin(ang) * rr))
		rings.append(ring)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n: int = 16
	for l in 2:
		var lo: PackedVector3Array = rings[l]
		var hi: PackedVector3Array = rings[l + 1]
		for i in n:
			var j: int = (i + 1) % n
			for v in [lo[i], hi[j], lo[j], lo[i], hi[i], hi[j]]:
				st.add_vertex(v)
	var top: PackedVector3Array = rings[2]
	if flat_top:
		st.set_smooth_group(0xFFFFFFFF)
	for i in n:
		for v in [Vector3(0.0, h, 0.0), top[(i + 1) % n], top[i]]:
			st.add_vertex(v)
	st.generate_normals()
	var mesh: ArrayMesh = st.commit()
	rbox_cache[key] = mesh
	return mesh


func _kst(key: String) -> SurfaceTool:
	if not kit.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		kit[key] = st
	return kit[key]


func _kb(col: String, w: float, h: float, d: float, x: float, y: float, z: float, xf: Transform3D = Transform3D.IDENTITY, r: float = 0.07, rot: Basis = Basis.IDENTITY) -> void:
	# 往厨房合并网格里加一个圆角方块（同一种颜色的所有零件最后合成一次绘制）
	_kst("r_" + col).append_from(_rbox(w, h, d, r), 0, xf * Transform3D(rot, Vector3(x, y, z)))


func _kbf(col: String, w: float, h: float, d: float, x: float, y: float, z: float, xf: Transform3D = Transform3D.IDENTITY, r: float = 0.07) -> void:
	# 同 _kb，但顶面是平的（奶酪争霸 3D 的台面、砖块用：长台面上不再有一道斜的明暗折痕）
	_kst("r_" + col).append_from(_rbox(w, h, d, r, true), 0, xf * Transform3D(Basis.IDENTITY, Vector3(x, y, z)))


func _kp(col: String, mesh: Mesh, x: float, y: float, z: float, xf: Transform3D = Transform3D.IDENTITY, rot: Basis = Basis.IDENTITY) -> void:
	_kst("p_" + col).append_from(mesh, 0, xf * Transform3D(rot, Vector3(x, y, z)))


func _k_cyl(rad: float, h: float, seg: int = 16, top_rad: float = -1.0) -> CylinderMesh:
	var cm := CylinderMesh.new()
	cm.bottom_radius = rad
	cm.top_radius = rad if top_rad < 0.0 else top_rad
	cm.height = h
	cm.radial_segments = seg
	cm.rings = 1
	return cm


func _k_ball(rad: float, seg: int = 12) -> SphereMesh:
	var sm := SphereMesh.new()
	sm.radius = rad
	sm.height = rad * 2.0
	sm.radial_segments = seg
	sm.rings = maxi(4, seg / 2)
	return sm


func _k_ring(inner: float, outer: float) -> TorusMesh:
	var tm := TorusMesh.new()
	tm.inner_radius = inner
	tm.outer_radius = outer
	tm.rings = 20
	tm.ring_segments = 8
	return tm


func _kit_commit(over: Dictionary = {}) -> void:
	# over：按颜色名换成别的材质（目前只有奶酪争霸 3D 的墙面和釉面砖用），不传时与原来完全一样
	for key in kit.keys():
		var st: SurfaceTool = kit[key]
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		var cname: String = String(key).substr(2)
		var m: StandardMaterial3D = _mat(kcol[cname], 0.35 if (cname == "steel" or cname == "glass" or cname == "fridge") else 0.62)
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		if cname == "glass" or cname == "flame":
			m.emission_enabled = true
			m.emission = kcol[cname]
			m.emission_energy_multiplier = 0.55 if cname == "glass" else 0.9
		mi.material_override = m
		if over.has(cname):
			mi.material_override = over[cname]
		if cname == "wall" or cname == "tile" or cname == "trim" or cname == "glass":
			# 墙体不投影，免得整面墙的影子盖住后排料理台
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	kit.clear()


func _cab_run(xf: Transform3D, length: float, kinds: Array) -> void:
	# 一段连续的地柜：局部 X 是走向，正面朝局部 +Z。柜体、踢脚、台面都是整条，柜门和抽屉按模块排
	var dep: float = 1.3
	_kb("kick", length - 0.12, 0.16, dep - 0.30, length * 0.5, 0.0, -0.06, xf, 0.04)
	_kb("cab", length, 1.30, dep - 0.10, length * 0.5, 0.15, 0.0, xf, 0.09)
	_kb("top", length + 0.16, 0.20, dep + 0.14, length * 0.5, 1.45, 0.03, xf, 0.10)
	var fz: float = dep * 0.5 - 0.05
	var mw: float = length / float(kinds.size())
	for i in kinds.size():
		var cx: float = (float(i) + 0.5) * mw
		var kind: String = String(kinds[i])
		if kind == "door2":
			for sd in [-1.0, 1.0]:
				_kb("door", mw * 0.5 - 0.10, 1.04, 0.08, cx + sd * mw * 0.25, 0.26, fz + 0.02, xf, 0.035)
				_kb("handle", 0.08, 0.30, 0.08, cx + sd * 0.11, 0.84, fz + 0.08, xf, 0.03)
		elif kind == "drawer":
			for k in 3:
				_kb("door", mw - 0.16, 0.30, 0.08, cx, 0.26 + float(k) * 0.37, fz + 0.02, xf, 0.035)
				_kb("handle", 0.40, 0.07, 0.08, cx, 0.38 + float(k) * 0.37, fz + 0.08, xf, 0.03)
		elif kind == "oven":
			_kb("iron", mw - 0.16, 0.84, 0.08, cx, 0.26, fz + 0.02, xf, 0.035)
			_kb("glass", mw - 0.50, 0.46, 0.05, cx, 0.36, fz + 0.07, xf, 0.03)
			_kb("steel", mw - 0.40, 0.07, 0.09, cx, 0.96, fz + 0.09, xf, 0.03)
			for k in 3:
				_kp("red", _k_cyl(0.075, 0.08, 10), cx + (float(k) - 1.0) * 0.30, 1.28, fz + 0.06, xf, Basis(Vector3.RIGHT, PI * 0.5))
		elif kind == "door1":
			_kb("door", mw - 0.16, 1.04, 0.08, cx, 0.26, fz + 0.02, xf, 0.035)
			_kb("handle", 0.08, 0.30, 0.08, cx + mw * 0.30, 0.84, fz + 0.08, xf, 0.03)


func _upper(xf: Transform3D, length: float, count: int) -> void:
	# 吊柜：局部原点在墙面，正面朝局部 +Z
	_kb("cab", length, 1.15, 0.70, length * 0.5, 2.70, 0.35, xf, 0.08)
	_kb("top", length + 0.10, 0.10, 0.78, length * 0.5, 3.85, 0.37, xf, 0.04)
	var mw: float = length / float(count)
	for i in count:
		var cx: float = (float(i) + 0.5) * mw
		_kb("door", mw - 0.12, 0.95, 0.07, cx, 2.80, 0.71, xf, 0.035)
		_kb("handle", 0.07, 0.24, 0.07, cx + mw * 0.30 * (1.0 if i % 2 == 0 else -1.0), 2.88, 0.76, xf, 0.03)


func _potted(x: float, y: float, z: float, k: float = 1.0) -> void:
	_kp("white", _k_cyl(0.30 * k, 0.36 * k, 12, 0.36 * k), x, y + 0.18 * k, z)
	_kp("leaf", _k_ball(0.36 * k), x, y + 0.62 * k, z)
	_kp("leaf_l", _k_ball(0.26 * k), x + 0.20 * k, y + 0.84 * k, z + 0.08 * k)
	_kp("leaf_l", _k_ball(0.22 * k), x - 0.22 * k, y + 0.78 * k, z - 0.06 * k)


func _crate(x: float, z: float, sz: float, yaw: float) -> void:
	var xf := Transform3D(Basis(Vector3.UP, yaw), Vector3(x, 0.0, z))
	_kb("wood", sz, sz, sz, 0.0, 0.0, 0.0, xf, 0.07)
	for sd in [-1.0, 1.0]:
		_kb("wood_d", sz + 0.06, 0.14, sz + 0.06, 0.0, 0.06 if sd < 0.0 else sz - 0.20, 0.0, xf, 0.05)
		_kb("wood_d", 0.14, sz - 0.1, sz + 0.06, sd * (sz * 0.5 - 0.10), 0.05, 0.0, xf, 0.04)


func _bush(x: float, z: float, k: float) -> void:
	_kp("leaf", _k_ball(0.85 * k), x, 0.62 * k, z)
	_kp("leaf_l", _k_ball(0.62 * k), x + 0.62 * k, 0.50 * k, z + 0.30 * k)
	_kp("leaf", _k_ball(0.58 * k), x - 0.60 * k, 0.46 * k, z + 0.22 * k)
	_kp("leaf_l", _k_ball(0.46 * k), x + 0.10 * k, 1.20 * k, z - 0.10 * k)


func _kitchen_3d(arena_w: float, arena_d: float) -> void:
	# 守卫战第 1 关的 3D 厨房，按锁定的布局示意图搭建。所有东西都在主角可走范围（x ±11.4、z ±6.4）之外，不改变玩法和碰撞。
	# 整个厨房按颜色合并成十几次绘制
	var hw: float = arena_w * 0.5
	var hd: float = arena_d * 0.5
	var bx: float = -hw - 1.3            # 后排地柜起点（左墙角）
	var bz: float = -hd - 0.65           # 后排地柜中线
	# ---- 墙体：后墙、左右墙，台面上方一圈瓷砖背板和腰线
	_kb("wall", arena_w + 3.4, 5.0, 0.4, 0.0, 0.0, -hd - 1.7, Transform3D.IDENTITY, 0.05)
	_kb("tile", arena_w + 3.0, 0.95, 0.08, 0.0, 1.60, -hd - 1.47, Transform3D.IDENTITY, 0.02)
	_kb("trim", arena_w + 3.0, 0.12, 0.12, 0.0, 2.50, -hd - 1.46, Transform3D.IDENTITY, 0.03)
	for sx in [-1.0, 1.0]:
		_kb("wall", 0.4, 5.0, arena_d + 4.0, sx * (hw + 1.6), 0.0, 0.3, Transform3D.IDENTITY, 0.05)
		_kb("tile", 0.08, 0.95, arena_d + 3.6, sx * (hw + 1.37), 1.60, 0.3, Transform3D.IDENTITY, 0.02)
		_kb("trim", 0.12, 0.12, arena_d + 3.6, sx * (hw + 1.36), 2.50, 0.3, Transform3D.IDENTITY, 0.03)
	# ---- 后排：一整条连续料理台（水槽 → 砧板小物 → 灶台 → 料理台），右端冰箱和高柜
	var back := Transform3D(Basis.IDENTITY, Vector3(bx, 0.0, bz))
	var back_len: float = 21.7
	_cab_run(back, back_len, ["door1", "door2", "door2", "drawer", "door2", "door2", "drawer", "door2", "oven", "oven", "door2", "drawer", "door2"])
	var mw: float = back_len / 13.0
	# 水槽
	var sink_x: float = mw * 2.0
	_kb("steel", 2.5, 0.05, 1.0, sink_x, 1.65, 0.02, back, 0.10)
	for sd in [-1.0, 1.0]:
		_kb("iron", 0.98, 0.03, 0.66, sink_x + sd * 0.58, 1.69, 0.06, back, 0.12)
	_kp("steel", _k_cyl(0.07, 0.62, 10), sink_x, 1.98, -0.36, back)
	_kp("steel", _k_cyl(0.055, 0.46, 10), sink_x, 2.27, -0.15, back, Basis(Vector3.RIGHT, PI * 0.5))
	_kp("steel", _k_ball(0.08, 8), sink_x, 2.27, -0.36, back)
	# 砧板和小物
	var bd_x: float = mw * 5.5
	_kb("wood", 1.25, 0.08, 0.78, bd_x, 1.65, 0.08, back, 0.08, Basis(Vector3.UP, 0.12))
	_kp("red", _k_ball(0.17, 10), bd_x - 0.25, 1.89, 0.10, back)
	_kp("red", _k_ball(0.15, 10), bd_x + 0.10, 1.87, 0.24, back)
	_kp("leaf_l", _k_ball(0.16, 10), bd_x + 0.34, 1.88, -0.04, back)
	for k in 3:
		var jx: float = bd_x - 2.0 + float(k) * 0.42
		_kp("white" if k != 1 else "handle", _k_cyl(0.15, 0.40 + 0.08 * float(k % 2), 12), jx, 1.86 + 0.04 * float(k % 2), -0.28, back)
		_kp("red" if k != 1 else "wood_d", _k_cyl(0.17, 0.08, 12), jx, 2.10 + 0.08 * float(k % 2), -0.28, back)
	_potted(bx + bd_x + 1.6, 1.65, bz - 0.22, 0.7)
	# 灶台：台面铁板、四个灶眼、一口汤锅和一只平底锅
	var stove_x: float = mw * 9.0
	_kb("iron", mw * 2.0 - 0.14, 0.06, 1.06, stove_x, 1.65, 0.02, back, 0.08)
	for ix in [-1.0, 1.0]:
		for iz in [-1.0, 1.0]:
			_kp("steel", _k_ring(0.15, 0.25), stove_x + ix * 0.80, 1.74, 0.02 + iz * 0.27, back)
			_kp("flame", _k_cyl(0.12, 0.03, 12), stove_x + ix * 0.80, 1.73, 0.02 + iz * 0.27, back)
	_kp("red", _k_cyl(0.36, 0.42, 16), stove_x - 0.80, 1.96, -0.25, back)
	_kp("steel", _k_cyl(0.38, 0.06, 16), stove_x - 0.80, 2.20, -0.25, back)
	_kp("handle", _k_ball(0.08, 8), stove_x - 0.80, 2.28, -0.25, back)
	_kp("iron", _k_cyl(0.34, 0.10, 16), stove_x + 0.80, 1.81, 0.29, back)
	_kb("wood_d", 0.50, 0.07, 0.09, stove_x + 1.34, 1.79, 0.29, back, 0.03)
	# 冰箱和高柜
	var fr_x: float = bx + back_len + 1.35
	_kb("fridge", 2.4, 3.9, 1.5, fr_x, 0.0, bz + 0.05, Transform3D.IDENTITY, 0.20)
	_kb("kick", 2.2, 0.05, 0.06, fr_x, 2.45, bz + 0.80, Transform3D.IDENTITY, 0.02)
	_kb("steel", 0.10, 0.80, 0.10, fr_x - 0.85, 2.70, bz + 0.84, Transform3D.IDENTITY, 0.04)
	_kb("steel", 0.10, 1.10, 0.10, fr_x - 0.85, 1.10, bz + 0.84, Transform3D.IDENTITY, 0.04)
	_kb("cab", hw + 1.4 - (fr_x + 1.25), 3.9, 1.3, (hw + 1.4 + fr_x + 1.25) * 0.5, 0.0, bz, Transform3D.IDENTITY, 0.09)
	# ---- 后墙：吊柜＋调料架、窗户、抽油烟机、吊柜＋挂锅
	var wallz: float = -hd - 1.5
	var wxf := Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, wallz))
	_upper(Transform3D(Basis.IDENTITY, Vector3(-11.6, 0.0, wallz)), 5.0, 4)
	_kb("wood", 3.0, 0.08, 0.42, -9.2, 2.26, 0.24, wxf, 0.03)
	for k in 5:
		_kp("white" if k % 2 == 0 else "handle", _k_cyl(0.12, 0.30, 10), -10.3 + float(k) * 0.52, 2.49, 0.26, wxf)
		_kp("red" if k % 2 == 0 else "leaf", _k_cyl(0.135, 0.06, 10), -10.3 + float(k) * 0.52, 2.67, 0.26, wxf)
	var win_x: float = -3.9
	_kb("glass", 3.5, 1.7, 0.06, win_x, 2.70, 0.04, wxf, 0.02)
	_kb("white", 3.9, 0.20, 0.30, win_x, 4.40, 0.12, wxf, 0.05)
	_kb("white", 4.2, 0.16, 0.52, win_x, 2.56, 0.20, wxf, 0.05)
	for sd in [-1.0, 0.0, 1.0]:
		_kb("white", 0.20 if sd != 0.0 else 0.12, 1.75, 0.28 if sd != 0.0 else 0.14, win_x + sd * 1.85, 2.68, 0.11, wxf, 0.04)
	_kb("white", 3.6, 0.12, 0.14, win_x, 3.50, 0.10, wxf, 0.03)
	_potted(win_x + 1.3, 2.72, wallz + 0.30, 0.55)
	var hood_x: float = bx + stove_x
	_kb("steel", 3.2, 0.42, 1.20, hood_x, 3.10, 0.62, wxf, 0.12)
	_kb("steel", 2.0, 0.60, 0.90, hood_x, 3.50, 0.47, wxf, 0.16)
	_kb("steel", 0.9, 1.00, 0.60, hood_x, 4.05, 0.32, wxf, 0.10)
	_kb("handle", 2.6, 0.07, 0.06, hood_x, 3.20, 1.23, wxf, 0.02)
	_upper(Transform3D(Basis.IDENTITY, Vector3(4.2, 0.0, wallz)), 4.0, 3)
	_kp("steel", _k_cyl(0.045, 3.4, 8), 6.2, 2.42, 0.30, wxf, Basis(Vector3.FORWARD, PI * 0.5))
	var pan_cols: Array = ["iron", "red", "steel"]
	for k in 3:
		var px: float = 5.1 + float(k) * 1.1
		_kb("wood_d", 0.08, 0.42, 0.06, px, 2.00, 0.30, wxf, 0.025)
		_kp(String(pan_cols[k]), _k_cyl(0.30 + 0.03 * float(k % 2), 0.09, 16), px, 1.78, 0.30, wxf, Basis(Vector3.RIGHT, PI * 0.5))
	# ---- 左侧：两段橱柜，中间是嵌在墙脚里的鼠洞
	var lxf := Basis(Vector3.UP, PI * 0.5)
	_cab_run(Transform3D(lxf, Vector3(-hw - 0.65, 0.0, -2.4)), 4.6, ["door2", "drawer", "door2"])
	_cab_run(Transform3D(lxf, Vector3(-hw - 0.65, 0.0, hd - 0.2)), 4.4, ["door2", "door2", "drawer"])
	var hz: float = td_hole_z
	_kb("wall", 1.5, 2.9, 4.8, -hw - 0.65, 0.0, hz, Transform3D.IDENTITY, 0.12)
	_kb("top", 1.66, 0.18, 4.96, -hw - 0.65, 2.9, hz, Transform3D.IDENTITY, 0.08)
	_kb("hole", 0.14, 1.25, 1.50, -hw + 0.06, 0.0, hz, Transform3D.IDENTITY, 0.02)
	_kp("hole", _k_cyl(0.75, 0.14, 20), -hw + 0.06, 1.25, hz, Transform3D.IDENTITY, Basis(Vector3.FORWARD, PI * 0.5))
	for k in 7:
		var ang: float = PI * float(k) / 6.0
		var stone_xf := Transform3D(Basis(Vector3.RIGHT, PI * 0.5 - ang), Vector3(-hw + 0.14, 1.25 + sin(ang) * 0.80, hz + cos(ang) * 0.80))
		_kb("stone", 0.22, 0.36, 0.44, 0.0, 0.0, 0.0, stone_xf, 0.06)
	for sd in [-1.0, 1.0]:
		for k in 2:
			_kb("stone", 0.22, 0.60, 0.40, -hw + 0.14, float(k) * 0.62, hz + sd * 0.98, Transform3D.IDENTITY, 0.06)
	_potted(-hw - 0.65, 3.08, hz - 1.5, 0.8)
	_kp("red", _k_cyl(0.34, 0.40, 14), -hw - 0.65, 3.28, hz + 1.3)
	_kp("steel", _k_cyl(0.36, 0.06, 14), -hw - 0.65, 3.51, hz + 1.3)
	# ---- 右侧：两段橱柜，中间是奶酪台的木平台
	var rxf := Basis(Vector3.UP, -PI * 0.5)
	_cab_run(Transform3D(rxf, Vector3(hw + 0.65, 0.0, -hd)), 4.6, ["drawer", "door2", "door2"])
	_cab_run(Transform3D(rxf, Vector3(hw + 0.65, 0.0, 2.4)), 4.4, ["door2", "drawer", "door2"])
	_kb("wood", 2.9, 0.22, 4.3, hw - 0.9, 0.0, td_goal_z, Transform3D.IDENTITY, 0.14)
	_kb("wood_d", 3.1, 0.10, 4.5, hw - 0.9, 0.0, td_goal_z, Transform3D.IDENTITY, 0.14)
	_kb("cab", 1.3, 1.0, 4.6, hw + 0.65, 0.0, td_goal_z, Transform3D.IDENTITY, 0.09)
	_kb("top", 1.46, 0.16, 4.76, hw + 0.65, 1.0, td_goal_z, Transform3D.IDENTITY, 0.08)
	_potted(hw + 0.65, 1.16, td_goal_z - 1.6, 0.8)
	_potted(hw + 0.65, 1.16, td_goal_z + 1.6, 0.8)
	# ---- 前景：矮台＋盆栽、木箱、灌木，都压在画面最下沿，不进战斗区域
	_cab_run(Transform3D(Basis(Vector3.UP, PI), Vector3(2.4, 0.0, hd + 1.25)), 4.8, ["door2", "drawer", "door2"])
	_potted(-1.2, 1.65, hd + 1.25, 0.9)
	_potted(1.3, 1.65, hd + 1.2, 0.75)
	for sx in [-1.0, 1.0]:
		_crate(sx * 8.4, hd + 1.15, 1.3, 0.25 * sx)
		_crate(sx * 6.8, hd + 1.35, 1.0, -0.4 * sx)
		_bush(sx * 10.9, hd + 1.2, 1.0)
		_bush(sx * 4.6, hd + 1.4, 0.7)
	_kit_commit()


var td_hole_z: float = 0.04


func _guard_hole(cell: Vector2i) -> void:
	# 守卫战大地图的鼠洞：嵌在墙脚地柜正面的拱形黑洞 + 一圈石块（和原来 2D 守卫战 3D 厨房里的鼠洞同一种搭法）。
	# 左墙的洞朝右开，后墙的洞朝前开；本地坐标 x 指向场内，z 沿着墙
	var hw: float = float(COLS) * CELL * 0.5
	var hd: float = float(ROWS) * CELL * 0.5
	var p: Vector3 = _cell_pos(cell)
	var xf: Transform3D
	if cell.y == 0 and cell.x > 0:
		xf = Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(p.x, 0.0, -hd))
	else:
		xf = Transform3D(Basis.IDENTITY, Vector3(-hw, 0.0, p.z))
	_kb("hole", 0.14, 1.25, 1.50, 0.02, 0.0, 0.0, xf, 0.02)
	_kp("hole", _k_cyl(0.75, 0.14, 20), 0.02, 1.25, 0.0, xf, Basis(Vector3.FORWARD, PI * 0.5))
	for k in 7:
		var ang: float = PI * float(k) / 6.0
		var stone_xf := Transform3D(Basis(Vector3.RIGHT, PI * 0.5 - ang), Vector3(0.10, 1.25 + sin(ang) * 0.80, cos(ang) * 0.80))
		_kb("stone", 0.22, 0.36, 0.44, 0.0, 0.0, 0.0, xf * stone_xf, 0.06)
	for sd in [-1.0, 1.0]:
		for k in 2:
			_kb("stone", 0.22, 0.60, 0.40, 0.10, float(k) * 0.62, sd * 0.98, xf, 0.06)
var td_goal_z: float = 0.34


func _path_3d() -> void:
	# 路线画进地面着色器（与地砖齐平）；这里把现有路线点原样传进去，只在两端各补一个纯显示用的点，把路接到鼠洞口和奶酪台
	if td_path.size() < 2 or floor_mat3d == null:
		return
	var hw: float = float(COLS) * CELL * 0.5
	var pts := PackedVector2Array()
	pts.append(Vector2(-hw + 0.1, td_path[0].z))
	for p in td_path:
		pts.append(Vector2(p.x, p.z))
	var last: Vector3 = td_path[td_path.size() - 1]
	pts.append(Vector2(hw - 2.2, last.z))
	var n: int = pts.size()
	while pts.size() < 24:
		pts.append(pts[n - 1])
	if not _c3():
		floor_mat3d.set_shader_parameter("pts", pts)
		floor_mat3d.set_shader_parameter("pt_n", n)
	# 炮台位：嵌在地面里的灶眼（铸铁盘、灶圈、火圈、四根锅架），坐标就是原来的炮台坐标
	for p in pads:
		var at: Vector3 = p["pos"]
		var xf := Transform3D(Basis.IDENTITY, at)
		if _c3():
			# 照影片 B：炮塔脚下是一个红色小圆台，没有铁灶圈
			_kp("red", _k_cyl(0.82, 0.16, 28), 0.0, 0.08, 0.0, xf)
			continue
		_kp("iron", _k_cyl(1.22, 0.05, 28), 0.0, 0.025, 0.0, xf)
		_kp("steel", _k_ring(1.12, 1.26), 0.0, 0.05, 0.0, xf)
		_kp("flame", _k_ring(0.56, 0.66), 0.0, 0.055, 0.0, xf)
		for k in 4:
			_kb("iron", 0.50, 0.09, 0.14, 0.86, 0.02, 0.0, xf * Transform3D(Basis(Vector3.UP, PI * 0.5 * float(k) + PI * 0.25), Vector3.ZERO), 0.04)
	_kit_commit()
	# 奶酪台：现有模型，放在木平台上
	_prop3(_altar_file(), Vector3(hw - 0.9, 0.22, last.z), 1.8, -90.0, 0.0)


func _counter_strip(pos: Vector3, size: Vector3) -> void:
	var c := Node3D.new()
	var ps: PackedScene = _scene("block_counter.glb")
	if ps != null:
		c.position = pos
		add_child(c)
		var inst: Node3D = ps.instantiate()
		c.add_child(inst)
		_fit(inst, size.y)
		return
	c.position = pos
	add_child(c)
	var base := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(size.x, size.y * 0.78, size.z)
	base.mesh = bm
	base.position.y = size.y * 0.39
	base.material_override = _mat(Color(0.38, 0.70, 0.94), 0.46)
	c.add_child(base)
	var top := MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(size.x + 0.08, size.y * 0.24, size.z + 0.08)
	top.mesh = tm
	top.position.y = size.y * 0.88
	top.material_override = _mat(Color(1.0, 0.70, 0.44), 0.44)
	c.add_child(top)
	# Cabinet doors & handles along the wall
	var horizontal: bool = size.x > size.z
	var span: float = size.x if horizontal else size.z
	var n_doors: int = maxi(2, int(span / 2.2))
	var door_mat: StandardMaterial3D = _mat(Color(0.28, 0.56, 0.86), 0.48)
	var sink_mat: StandardMaterial3D = _mat(Color(0.68, 0.78, 0.92), 0.28)
	for di in n_doors:
		var t_off: float = -span * 0.5 + (float(di) + 0.5) * (span / float(n_doors))
		var door := MeshInstance3D.new()
		var dm := BoxMesh.new()
		dm.size = Vector3(1.6, size.y * 0.58, size.z + 0.08) if horizontal else Vector3(size.x + 0.08, size.y * 0.58, 1.6)
		door.mesh = dm
		door.material_override = door_mat
		door.position = Vector3(t_off, size.y * 0.40, 0.0) if horizontal else Vector3(0.0, size.y * 0.40, t_off)
		c.add_child(door)
		if di % 4 == 1:
			var sink := MeshInstance3D.new()
			var sm := BoxMesh.new()
			sm.size = Vector3(1.3, 0.08, 0.9) if horizontal else Vector3(0.9, 0.08, 1.3)
			sink.mesh = sm
			sink.material_override = sink_mat
			sink.position = Vector3(t_off, size.y * 1.02, 0.0) if horizontal else Vector3(0.0, size.y * 1.02, t_off)
			c.add_child(sink)
	# Continuous real 3D kitchen furniture along top, left, and right walls (matching Target #1/#2/#3!)
	var fr_ps: PackedScene = _scene("counter_fridge.glb")
	var st_ps: PackedScene = _scene("counter_stove.glb")
	var sk_ps: PackedScene = _scene("counter_sink.glb")
	if horizontal and pos.z < 0.0:
		# Top wall: alternating sink & stove cabinets all across!
		var n_top: int = 8
		for ti in n_top:
			var psc: PackedScene = sk_ps if (ti % 2 == 0) else st_ps
			if psc != null:
				var inst: Node3D = psc.instantiate()
				c.add_child(inst)
				_fit(inst, 2.15)
				inst.position = Vector3(-span * 0.44 + float(ti) * (span * 0.88 / float(n_top - 1)), 0.0, 0.0)
				inst.rotation_degrees.y = 0.0
	elif not horizontal and pos.x < 0.0:
		# Left wall: continuous sink & stove cabinets facing right (+X)
		for li in 5:
			var psc: PackedScene = sk_ps if (li % 2 == 0) else st_ps
			if psc != null:
				var inst: Node3D = psc.instantiate()
				c.add_child(inst)
				_fit(inst, 2.15)
				inst.position = Vector3(0.0, 0.0, -span * 0.40 + float(li) * (span * 0.80 / 4.0))
				inst.rotation_degrees.y = 90.0
	elif not horizontal and pos.x > 0.0 and mode != "soccer":
		# Right wall: blue fridge + stove + sink cabinets facing left (-X)
		for ri in 5:
			var psc: PackedScene = fr_ps if (ri == 1) else (st_ps if (ri % 2 == 0) else sk_ps)
			if psc != null:
				var inst: Node3D = psc.instantiate()
				c.add_child(inst)
				_fit(inst, 3.2 if ri == 1 else 2.15)
				inst.position = Vector3(0.0, 0.0, -span * 0.40 + float(ri) * (span * 0.80 / 4.0))
				inst.rotation_degrees.y = -90.0


func _make_toy_mat(col: Color, rough: float = 0.42, emit: float = 0.14) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = 0.02
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = emit
	return m


func _make_toy_bush() -> Node3D:
	# 贴合原图尖叶草丛造型的可互动 3D 叶片簇（多片倾斜尖叶，告别气球感，主角穿过实时摇曳）
	var root := Node3D.new()
	var c_dark := _make_toy_mat(Color(0.20, 0.64, 0.14), 0.56, 0.06)
	var c_mid := _make_toy_mat(Color(0.34, 0.80, 0.18), 0.50, 0.08)
	var c_top := _make_toy_mat(Color(0.52, 0.92, 0.24), 0.46, 0.10)
	for li in 11:
		var ang: float = float(li) * TAU / 11.0 + (0.25 if li % 2 == 0 else 0.0)
		var rad: float = 0.24 if li < 7 else 0.10
		var mi := MeshInstance3D.new()
		var pm := PrismMesh.new()
		pm.size = Vector3(0.26, 0.58 if li < 7 else 0.66, 0.12)
		mi.mesh = pm
		mi.position = Vector3(cos(ang) * rad, 0.24 if li < 7 else 0.30, sin(ang) * rad)
		mi.rotation = Vector3(sin(ang) * 0.42, -ang, -cos(ang) * 0.42)
		mi.material_override = c_top if li >= 7 else (c_mid if li % 2 == 0 else c_dark)
		root.add_child(mi)
	return root


func _make_toy_chili() -> Node3D:
	# 1:1 复刻原图辣椒炮塔：红白圆润底座 + 高光大红弯曲辣椒 + 翠绿蒂梗（彻底消除 AI 贴图黑斑）
	var root := Node3D.new()
	var m_base := _make_toy_mat(Color(0.86, 0.20, 0.18), 0.36, 0.14)
	var m_neck := _make_toy_mat(Color(0.24, 0.68, 0.26), 0.42, 0.12)
	var m_chili := _make_toy_mat(Color(0.98, 0.16, 0.12), 0.24, 0.18)
	var m_stem := _make_toy_mat(Color(0.26, 0.80, 0.22), 0.38, 0.16)
	# Red pedestal base
	var base := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.46; bm.bottom_radius = 0.56; bm.height = 0.30
	base.mesh = bm; base.position.y = 0.15; base.material_override = m_base
	root.add_child(base)
	# Small green collar
	var col := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.24; cm.bottom_radius = 0.30; cm.height = 0.26
	col.mesh = cm; col.position.y = 0.38; col.material_override = m_neck
	root.add_child(col)
	# Plump curved chili body (3 overlapping smooth capsules/spheres pointing forward +Z)
	var body := Node3D.new()
	body.position = Vector3(0.0, 0.72, 0.0)
	root.add_child(body)
	var segs: Array = [
		[Vector3(0.0, 0.04, -0.28), Vector3(0.30, 0.30, 0.34)],
		[Vector3(0.0, -0.02, 0.04), Vector3(0.28, 0.28, 0.38)],
		[Vector3(0.0, 0.02, 0.36), Vector3(0.20, 0.20, 0.30)],
		[Vector3(0.0, 0.08, 0.58), Vector3(0.12, 0.12, 0.20)],
	]
	for sg in segs:
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 1.0; sm.height = 2.0
		mi.mesh = sm; mi.position = sg[0]; mi.scale = sg[1]; mi.material_override = m_chili
		body.add_child(mi)
	# Green cap + curved stem at back (-Z)
	var cap := MeshInstance3D.new()
	var capm := SphereMesh.new()
	capm.radius = 0.24; capm.height = 0.30
	cap.mesh = capm; cap.position = Vector3(0.0, 0.10, -0.46); cap.material_override = m_stem
	body.add_child(cap)
	var stem := MeshInstance3D.new()
	var stm := CylinderMesh.new()
	stm.top_radius = 0.05; stm.bottom_radius = 0.08; stm.height = 0.32
	stem.mesh = stm; stem.position = Vector3(0.0, 0.22, -0.58); stem.rotation_degrees.x = -38.0; stem.material_override = m_stem
	body.add_child(stem)
	return root


func _make_toy_honey() -> Node3D:
	# 1:1 复刻原图蜂蜜罐炮塔：暖金圆润罐身 + 溢流亮黄蜂蜜 + 侧面喷口 + 奶油金底座
	var root := Node3D.new()
	var m_base := _make_toy_mat(Color(0.92, 0.72, 0.24), 0.36, 0.14)
	var m_jar := _make_toy_mat(Color(0.96, 0.62, 0.12), 0.30, 0.18)
	var m_honey := _make_toy_mat(Color(1.0, 0.84, 0.18), 0.18, 0.26)
	var m_lip := _make_toy_mat(Color(0.84, 0.44, 0.08), 0.36, 0.12)
	# Pedestal
	var base := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.48; bm.bottom_radius = 0.56; bm.height = 0.22
	base.mesh = bm; base.position.y = 0.11; base.material_override = m_base
	root.add_child(base)
	# Plump honey pot belly
	var pot := MeshInstance3D.new()
	var pm := SphereMesh.new()
	pm.radius = 0.56; pm.height = 1.04
	pot.mesh = pm; pot.position.y = 0.56; pot.material_override = m_jar
	root.add_child(pot)
	# Top rim + bright golden honey pool (NO black hole!)
	var rim := MeshInstance3D.new()
	var rm := TorusMesh.new()
	rm.inner_radius = 0.26; rm.outer_radius = 0.42
	rim.mesh = rm; rim.position.y = 0.94; rim.material_override = m_honey
	root.add_child(rim)
	var pool := MeshInstance3D.new()
	var plm := CylinderMesh.new()
	plm.top_radius = 0.32; plm.bottom_radius = 0.32; plm.height = 0.08
	pool.mesh = plm; pool.position.y = 0.96; pool.material_override = m_honey
	root.add_child(pool)
	# Cute dripping honey drops around rim
	for di in 5:
		var ang: float = float(di) * TAU / 5.0
		var drop := MeshInstance3D.new()
		var dm := SphereMesh.new()
		dm.radius = 0.11; dm.height = 0.32
		drop.mesh = dm
		drop.position = Vector3(cos(ang) * 0.46, 0.78 - (di % 2) * 0.08, sin(ang) * 0.46)
		drop.material_override = m_honey
		root.add_child(drop)
	# Side honey nozzle (+Z)
	var noz := MeshInstance3D.new()
	var nm := CylinderMesh.new()
	nm.top_radius = 0.16; nm.bottom_radius = 0.20; nm.height = 0.24
	noz.mesh = nm; noz.position = Vector3(0.0, 0.58, 0.50); noz.rotation_degrees.x = 90.0; noz.material_override = m_lip
	root.add_child(noz)
	return root

func _block(kind: String, c: Vector2i) -> Node3D:
	var holder := Node3D.new()
	holder.position = _cell_pos(c)
	add_child(holder)
	# 静态岛台与木箱由 2.5D 商业底图呈现（保留碰撞体积，不挂多余阴影盘）
	if _c3() and (kind == "stack" or kind == "honey" or kind == "lowwall"):
		_cheese_block(holder, kind, c)
		return holder
	if kind == "island" or kind == "crate" or kind == "marsh" or kind == "caramel" or kind == "lolli":
		if _use_3d():
			# 3D 场景里障碍物用现有的正式模型，按一格（2×2）的碰撞体积放置
			if _c3():
				_cheese_block(holder, kind, c)
				return holder
			_prop_fit(holder, "block_island.glb" if kind == "island" else "block_crate.glb", 1.15 if kind == "island" else 1.6)
			_contact_shadow(holder, 2.6)
		return holder
	if kind == "bush":
		var b_inst: Node3D = null
		if _c3() and _scene("block_bush.glb") != null:
			# 照目标影片：整格的方形绿篱直接立在地上（没有砖砌花坛），底下一圈深绿；占整格（_build_map 里记为不可通行）
			_kb("leaf_l", 1.84, 0.95, 1.84, holder.position.x, 0.0, holder.position.z, Transform3D.IDENTITY, 0.16)
			b_inst = Node3D.new()
			var bush_f: String = "block_bush.glb" if jtheme.is_empty() else JellyMap.file("jelly_bush", "block_bush.glb")
			for hq in 4:
				var one := Node3D.new()
				_prop_fit(one, bush_f, 1.18)
				one.position = Vector3(-0.44 + 0.88 * float(hq % 2), 0.10, -0.44 + 0.88 * float(hq / 2))
				one.rotation.y = float(hq) * 1.3
				for ch in one.get_children():
					_c3_polish(ch, bush_f)
				b_inst.add_child(one)
			_lod_bias(b_inst, BUSH_LOD_BIAS)
			_no_shadow(b_inst)
			_contact_shadow(holder, 2.6)
		elif _use_3d() and mode == "cheese" and _scene("block_bush.glb") != null:
			# 奶酪争霸 3D 场景：灌木用现有的 block_bush.glb，不再用代码生成的灌木
			b_inst = Node3D.new()
			_prop_fit(b_inst, "block_bush.glb", 1.5)
			# 一丛灌木 7.6 万面：用导入时生成的低面数 LOD，不投实时阴影（投影要把整丛再画一遍），改用脚下软影贴地
			_lod_bias(b_inst, BUSH_LOD_BIAS)
			_no_shadow(b_inst)
			_contact_shadow(holder, 2.2)
		else:
			b_inst = _make_toy_bush()
		holder.add_child(b_inst)
		holder.set_meta("sway_node", b_inst)
		return holder
	# 果冻主题：场中金锅换成金色布丁（assets/zt/jelly_map/pudding_pot.glb，没有就还是金锅；只换外观）
	var own_pud: bool = not jtheme.is_empty() and JellyMap.has_own("pudding_pot")   # 正式模型：不再上金色
	var pud_f: String = "" if jtheme.is_empty() else JellyMap.file("pudding_pot", "")   # 临时布丁也走金色上色
	var ps: PackedScene = _scene(pud_f if pud_f != "" else (_c3_file("c3_pot.glb", "soup_pot.glb") if _c3() else "soup_pot.glb"))
	if ps != null:
		var inst: Node3D = ps.instantiate()
		holder.add_child(inst)
		# 3D 奶酪争霸里把汤锅放大到和木箱、岛台相称（它本来就占一整格碰撞）
		_fit(inst, 0.80 if (_use_3d() and mode == "cheese") else 0.58)
		_polish_pbr(inst, 1.02, 0.22, 0.38)
		if _c3():
			# 第三轮：金锅放大到 1.4 倍，坐在发光的金色圆台上，圆台一圈摆奶酪块（有正式模型时）
			# 对齐目标影片：金锅约占一格多一点，不再比主厨还大
			_fit(inst, 0.62)
			inst.position.y = 0.26
			# 金锅的金属质感：提亮成暖金色，中等金属度加清晰高光，再带一点自发光，在没有环境反射的 Mobile 渲染器里也不会发乌
			for gm in ([] if own_pud else inst.find_children("*", "MeshInstance3D", true, false)):
				var gmi: MeshInstance3D = gm
				for gs in gmi.mesh.get_surface_count():
					var gmat: Material = gmi.get_active_material(gs)
					if gmat is StandardMaterial3D:
						var g2: StandardMaterial3D = gmat
						g2.albedo_color = Color(1.50, 1.42, 0.80)
						g2.metallic = 0.35
						g2.metallic_specular = 0.9
						g2.roughness = 0.30
						g2.emission_enabled = true
						g2.emission = Color(1.0, 0.72, 0.18)
						g2.emission_energy_multiplier = 0.26
			_lod_bias(inst, C3_BLOCK_LOD_BIAS)
			var base := MeshInstance3D.new()
			base.mesh = _k_cyl(0.98, 0.26, 28, 0.92)
			base.position.y = 0.13
			var bm := _mat(Color(0.98, 0.80, 0.40), 0.5)
			bm.emission_enabled = true
			bm.emission = Color(1.0, 0.78, 0.30)
			bm.emission_energy_multiplier = 0.35
			base.material_override = bm
			holder.add_child(base)
			var ring := MeshInstance3D.new()
			ring.mesh = _k_ring(0.92, 1.06)
			ring.position.y = 0.06
			var rm: StandardMaterial3D = _fx_mat(Color(1.0, 0.86, 0.36, 0.85), true)
			ring.material_override = rm
			holder.add_child(ring)
			for i in 6:
				var ang: float = TAU * float(i) / 6.0 + 0.3
				if not jtheme.is_empty():
					# 果冻主题：一圈换成糖果（用户 12-12：地图上奶酪相关全部换掉）；单独实例化（合批的 _deco 对这个 gltf 显示不对）
					_c3_model(holder, JellyMap.file("candy_pickup", "tt/macaron_yellow.gltf"), Vector3(0.0, 0.22, 0.0), Vector3(cos(ang) * 1.15, 0.0, sin(ang) * 1.0), rad_to_deg(-ang))
				else:
					_top("cheese_wedge", holder.position + Vector3(cos(ang) * 1.15, 0.0, sin(ang) * 1.0), 0.0, rad_to_deg(-ang))
		return holder
	return holder



func _cheese_block(holder: Node3D, kind: String, c: Vector2i) -> void:
	# 奶酪争霸 3D（第三轮）场内障碍物。碰撞仍是整格（solid），画面都落在本格（岛台是相邻两格）以内。
	# 大小按主角身高（C3_HERO_H = 2.2 米）定：岛台 0.95 米到腰，大木箱 1.2 米到胸口，小木箱 0.8 米，叠箱约与主角同高。
	# 被打中时的弹跳动画改的是 holder 的 scale，模型的定位和缩放放在里层节点上，互不干扰
	var hsh: int = absi(c.x * 73 + c.y * 151 + kind.length() * 29)
	var jit: float = float(hsh % 7 - 3)
	if kind == "island":
		var row: String = String(c3_rows[c.y]) if c.y < c3_rows.size() else ""
		var run: int = 0
		var k: int = c.x - 1
		while k >= 0 and row.substr(k, 1) == "I":
			run += 1
			k -= 1
		if run % 2 == 1:
			return   # 两格岛台的右半格：画面由左半格一起画
		var pair: bool = c.x + 1 < COLS and row.substr(c.x + 1, 1) == "I"
		var len_x: float = (CELL * 2.0 - 0.30) if pair else (CELL - 0.22)
		var isl_f: String = _c3_file("c3_island.glb", "block_island.glb")
		if not jtheme.is_empty():
			isl_f = JellyMap.file("pudding_bar", isl_f)
		var piv := _c3_model(holder, isl_f, Vector3(len_x, 1.45 if isl_f.begins_with(JellyMap.DIR) else 1.75, 1.70), Vector3(CELL * 0.5 if pair else 0.0, 0.0, 0.0), 0.0)
		if piv != null:
			_lod_bias(piv, C3_BLOCK_LOD_BIAS)
			if jtheme.is_empty() or not JellyMap.has_own("pudding_bar"):
				_c3_island_tone(piv)
		_c3_shadow(holder, Vector3(CELL * 0.5 if pair else 0.0, 0.0, 0.0), Vector2(len_x + 0.5, 2.0))
	elif kind == "lolli":
		# 棒棒糖柱：2.9 米高（俯视下看着和方块差不多大），糖盘约 1.8 米宽；碰撞仍是一格
		var lp: Node3D = _c3_model(holder, JellyMap.DIR + "lolli_post.glb", Vector3(0.0, 2.9, 0.0), Vector3.ZERO, 0.0)
		if lp != null:
			# 俯视镜头下竖直的糖盘只看得到一条扁边，像蘑菇：整根往后仰一点，糖盘正对镜头
			lp.rotation_degrees.x = -24.0
			_lod_bias(lp, C3_BLOCK_LOD_BIAS)
		_contact_shadow(holder, 1.7)
	elif kind == "marsh" or kind == "caramel":
		# 棉花糖枕头墙 / 焦糖块：一格宽、和果冻方块差不多高，摆正（连成墙）
		var mw: Node3D = _c3_model(holder, JellyMap.DIR + ("marsh_wall.glb" if kind == "marsh" else "caramel_block.glb"), Vector3(1.96, 1.40 if kind == "marsh" else 1.36, 1.96), Vector3.ZERO, 0.0)
		if mw != null:
			_lod_bias(mw, C3_BLOCK_LOD_BIAS)
		_contact_shadow(holder, 2.3)
	elif kind == "crate":
		# 成对的大小木箱：大箱靠左后，小箱靠右前，转角各差几度
		var cr_f: String = _c3_file("c3_crate.glb", "block_crate.glb")
		var a: Node3D = null
		if not jtheme.is_empty() and JellyMap.file("jelly_cube", "") != "":
			# 果冻主题：木箱换成果冻方块（没有正式模型时临时用蛋糕；蛋糕是圆的，按一格宽、到胸口高放）
			a = _c3_model(holder, JellyMap.cube(jtheme, cr_f), Vector3(1.96 / JCUBE_BODY_W, 1.40 / (1.0 - JCUBE_PLATE), 1.96 / JCUBE_BODY_W) if JellyMap.has_own("jelly_cube") else Vector3(1.72, 1.40, 1.72), Vector3(0.0, -1.40 / (1.0 - JCUBE_PLATE) * JCUBE_PLATE, 0.0) if JellyMap.has_own("jelly_cube") else Vector3.ZERO, 0.0 if JellyMap.has_own("jelly_cube") else float(hsh % 60))   # 正式果冻方块是方的，摆正（用户要整齐）
		else:
			a = _c3_model(holder, cr_f, Vector3(1.72, 1.72, 1.72), Vector3(0.0, 0.0, 0.0), 0.0)
		# 核对影片：影片里是一格一只大木箱，没有旁边的小木箱
		var b: Node3D = null
		for n in [a, b]:
			if n != null:
				_lod_bias(n, C3_BLOCK_LOD_BIAS)
		if b != null:
			_no_shadow(b)   # 小木箱贴着大木箱，不单独投实时阴影（脚下有软影），少画一遍阴影面
		_contact_shadow(holder, 2.3)
	elif kind == "stack":
		# 双层叠箱：只放后排，大箱上压一只转了角的小箱，总高约与主角相同
		var st_f: String = _c3_file("c3_crate.glb", "block_crate.glb")
		var a2: Node3D = null
		var b2: Node3D = null
		if not jtheme.is_empty():
			# 果冻主题：大果冻方块上叠一只小果冻（临时：蛋糕上放纸杯蛋糕）
			a2 = _c3_model(holder, JellyMap.cube(jtheme, st_f), Vector3(1.4 / JCUBE_BODY_W, 1.1 / (1.0 - JCUBE_PLATE), 1.4 / JCUBE_BODY_W) if JellyMap.has_own("jelly_cube") else Vector3(1.4, 1.1, 1.4), Vector3(0.0, -1.1 / (1.0 - JCUBE_PLATE) * JCUBE_PLATE, 0.0) if JellyMap.has_own("jelly_cube") else Vector3.ZERO, 0.0 if JellyMap.has_own("jelly_cube") else float(hsh % 60))
			b2 = _c3_model(holder, JellyMap.file("jelly_cube_small", st_f), Vector3(0.0, 0.9, 0.0), Vector3(0.0, 1.1, 0.0), 20.0)
		else:
			a2 = _c3_model(holder, st_f, Vector3(1.3, 1.3, 1.3), Vector3(0.0, 0.0, 0.0), 0.0)
			b2 = _c3_model(holder, st_f, Vector3(0.9, 0.9, 0.9), Vector3(0.0, 1.3, 0.0), 0.0)
		for n in [a2, b2]:
			if n != null:
				_lod_bias(n, C3_BLOCK_LOD_BIAS)
		_contact_shadow(holder, 2.2)
	elif kind == "honey":
		# 蜂蜜罐：守卫战的蜂蜜炮塔模型当静态摆设（守卫战本身不变）
		var hp := _c3_model(holder, "turret_honey.glb", Vector3(0.0, 1.35, 0.0), Vector3.ZERO, 25.0 + jit * 4.0)
		if hp != null:
			_lod_bias(hp, C3_BLOCK_LOD_BIAS)
		_contact_shadow(holder, 2.0)
	elif kind == "lowwall":
		# 前景 L 形矮墙：和目标图一样是一排单块的奶油色圆角砖（约 0.95 米见方、0.7 米高），砖沿着矮墙的走向 1 米一块：
		# 每格中心一块，和右边、下边相连的矮墙格之间再补一块，拐角自然连上。碰撞仍是整格，砖两侧留出的空隙约等于角色半个身位
		var row_s: String = String(c3_rows[c.y]) if c.y < c3_rows.size() else ""
		var next_row: String = String(c3_rows[c.y + 1]) if c.y + 1 < c3_rows.size() else ""
		var spots: Array = [Vector3.ZERO]
		# 照目标影片：矮墙块贴着旁边的绿篱排成一竖列
		var hedge_dx: float = 0.0
		if c.x + 1 < COLS and row_s.substr(c.x + 1, 1) == "B":
			hedge_dx = 0.50
		elif c.x > 0 and row_s.substr(c.x - 1, 1) == "B":
			hedge_dx = -0.50
		if hedge_dx != 0.0:
			spots = [Vector3(hedge_dx, 0.0, -0.5), Vector3(hedge_dx, 0.0, 0.5)]
		elif c.x + 1 < COLS and row_s.substr(c.x + 1, 1) == "L":
			spots.append(Vector3(CELL * 0.5, 0.0, 0.0))
		if hedge_dx == 0.0 and next_row.substr(c.x, 1) == "L":
			spots.append(Vector3(0.0, 0.0, CELL * 0.5))
		for i in spots.size():
			var sp: Vector3 = holder.position + (spots[i] as Vector3)
			var hh: float = 0.70 + 0.04 * float((hsh + i * 5) % 3)
			_kb("c3brick_d", 0.92, 0.20, 0.92, sp.x, 0.0, sp.z, Transform3D.IDENTITY, 0.12)
			_kst("r_c3brick").append_from(_rbox(0.95, hh - 0.16, 0.95, 0.10, true), 0, Transform3D(Basis(), Vector3(sp.x, 0.16, sp.z)))
		_c3_shadow(holder, Vector3.ZERO, Vector2(1.6, 1.6))


const C3_ISLAND_CODE: String = """
shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform vec3 top_tint = vec3(3.0, 3.35, 2.35);
uniform vec3 side_tint = vec3(0.50, 0.90, 1.10);
uniform float jelly = 0.0;
uniform vec4 jelly_top : source_color = vec4(1.0, 0.56, 0.71, 1.0);
uniform vec4 jelly_side : source_color = vec4(1.0, 0.94, 0.82, 1.0);
varying float up;
varying float wy;
uniform float jelly_top_from = 1.15;
uniform float jelly_gain = 1.7;   // 这套灯光下模型会被压暗（原来的台面也乘了 3 倍），提亮到和地砖一样鲜
void vertex() { up = (MODEL_MATRIX * vec4(NORMAL, 0.0)).y; wy = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y; }
void fragment() {
	vec3 c = texture(tex, UV).rgb;
	// 蓝色的柜身压成影片里的深青蓝，桃色台面保持明亮：按贴图颜色区分（蓝 > 红 的是柜身）
	float body = smoothstep(0.0, 0.12, c.b - c.r) * (1.0 - smoothstep(0.55, 0.85, up));
	// 柜身按影片取灰青色：用贴图亮度乘目标色，不再是鲜艳的蓝
	ALBEDO = mix(c * top_tint, vec3(dot(c, vec3(0.333))) * side_tint, body);
	ROUGHNESS = 0.8;
	if (jelly > 0.5) {
		// 果冻主题：顶面是这张图的果冻色，侧面奶油色，保留贴图的明暗（亮度归一后乘上去）
		float lum = clamp(dot(c, vec3(0.333)) / 0.62, 0.9, 1.12);
		// 按离地高度分层：上半是果冻（这张图的果冻色），下面一圈奶油底座，像布丁/果冻冻在奶油底上
		ALBEDO = mix(jelly_side.rgb, jelly_top.rgb, smoothstep(jelly_top_from - 0.06, jelly_top_from + 0.06, wy)) * lum * jelly_gain;
		ROUGHNESS = 0.55;
	}
}
"""


func _c3_island_tone(root: Node) -> void:
	if c3_island_shader == null:
		c3_island_shader = Shader.new()
		c3_island_shader.code = C3_ISLAND_CODE
	for mn in root.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = mn
		for si in mi.mesh.get_surface_count():
			var m0: Material = mi.get_active_material(si)
			if m0 is StandardMaterial3D and (m0 as StandardMaterial3D).albedo_texture != null:
				var sm := ShaderMaterial.new()
				sm.shader = c3_island_shader
				sm.set_shader_parameter("tex", (m0 as StandardMaterial3D).albedo_texture)
				if RenderingServer.get_rendering_device() == null:
					# GL Compatibility 下同样的倍数会过曝发白（实测），单独压低
					sm.set_shader_parameter("top_tint", Vector3(1.75, 1.90, 1.45))
					sm.set_shader_parameter("side_tint", Vector3(0.44, 0.76, 0.92))
				if not jtheme.is_empty():
					# 果冻主题：岛台台面调成这张图的果冻色、柜身调成奶油色（正式的布丁长条模型到了就不走这里）
					sm.set_shader_parameter("jelly", 1.0)
					sm.set_shader_parameter("jelly_top", jtheme["island_top"])
					sm.set_shader_parameter("jelly_side", jtheme["island_side"])
				mi.set_surface_override_material(si, sm)


func _altar_file() -> String:
	# 守卫战奶酪台：果冻主题下有 jelly_map/jelly_altar.glb 就用（布丁台）
	return "altar.glb" if jtheme.is_empty() else JellyMap.file("jelly_altar", "altar.glb")


func _c3_file(new_file: String, old_file: String) -> String:
	# 用户按目标图用 TRELLIS.2 生成的新模型存在时优先用；旧的正式模型不删不改，新文件缺失时自动回退
	return new_file if ResourceLoader.exists(A + new_file) else old_file


# 用户的果冻方块（A1）自带一块奶油色底盘（模型底部 8% 高、比方块宽一圈），放在地图上像摆在托盘上、和地面接不上。
# 把模型往地下沉一个底盘高，着色器把地面以下的部分丢掉（cut_below），方块直接从地里“长”出来
const JCUBE_PLATE := 0.08     # 底盘占模型高度
const JCUBE_BODY_W := 0.88    # 方块本体宽 / 底盘宽
func _c3_model(holder: Node3D, file: String, size: Vector3, offset: Vector3, yaw: float) -> Node3D:
	# 把一个正式模型放进 holder：size 的 x / y / z 为 0 时按 y 等比缩放；底部贴地，水平居中在 offset
	var ps: PackedScene = _scene(file)
	if ps == null:
		return null
	var piv := Node3D.new()
	piv.position = offset
	piv.rotation_degrees.y = yaw
	holder.add_child(piv)
	var m: Node3D = ps.instantiate()
	piv.add_child(m)
	var acc: Array = [AABB(), false]
	_tree_box(m, Transform3D.IDENTITY, acc)
	var box: AABB = acc[0]
	if not bool(acc[1]):
		return piv
	var ky: float = size.y / maxf(box.size.y, 0.001)
	var sc := Vector3(size.x / maxf(box.size.x, 0.001) if size.x > 0.0 else ky, ky, size.z / maxf(box.size.z, 0.001) if size.z > 0.0 else ky)
	var cc: Vector3 = box.get_center()
	m.scale = sc
	m.position = Vector3(-cc.x * sc.x, -box.position.y * sc.y, -cc.z * sc.z)
	_c3_polish(m, file)
	return piv


func _c3_shadow(holder: Node3D, offset: Vector3, size: Vector2) -> void:
	# 长条障碍物脚下的软影（按外形拉长）
	_contact_shadow(holder, 1.0)
	var mi: MeshInstance3D = holder.get_child(holder.get_child_count() - 1)
	mi.scale = Vector3(size.x, size.y, 1.0)
	mi.position = Vector3(offset.x, 0.03, offset.z)


func _lod_bias(root: Node, bias: float) -> void:
	for mn in root.find_children("*", "MeshInstance3D", true, false):
		(mn as MeshInstance3D).lod_bias = bias


func _ref_cam() -> Transform3D:
	return Transform3D(Basis(), CAM_EYE).looking_at(CAM_LOOK, Vector3.UP)


func _world_to_uv(p: Vector3) -> Vector2:
	# 地面坐标在 16:9 参考画面里的位置（0..1）
	var l: Vector3 = _ref_cam().affine_inverse() * p
	var ty: float = tan(deg_to_rad(REF_FOV * 0.5))
	var d: float = maxf(0.001, -l.z)
	return Vector2((l.x / d / (ty * REF_ASPECT) + 1.0) * 0.5, (1.0 - l.y / d / ty) * 0.5)


func _uv_to_world(u: float, v: float) -> Vector3:
	if not art_legacy:
		# 按固定的 16:9 参考镜头换算，结果与实际窗口比例无关。旧写法用实际视口投射，窗口不是 1280×720 时路线和炮台位会偏
		var xf: Transform3D = _ref_cam()
		var ty: float = tan(deg_to_rad(REF_FOV * 0.5))
		var dir: Vector3 = (xf.basis * Vector3((2.0 * u - 1.0) * ty * REF_ASPECT, (1.0 - 2.0 * v) * ty, -1.0)).normalized()
		if absf(dir.y) < 0.0001:
			return Vector3.ZERO
		var k: float = -CAM_EYE.y / dir.y
		return Vector3(CAM_EYE.x + dir.x * k, 0.0, CAM_EYE.z + dir.z * k)
	var vs := Vector2(1280.0, 720.0)
	var ro: Vector3 = cam.project_ray_origin(Vector2(u * vs.x, v * vs.y))
	var rd: Vector3 = cam.project_ray_normal(Vector2(u * vs.x, v * vs.y))
	if absf(rd.y) < 0.0001:
		return Vector3.ZERO
	var t: float = -ro.y / rd.y
	return Vector3(ro.x + rd.x * t, 0.0, ro.z + rd.z * t)

func _build_map() -> void:
	if mode == "guard" and not big_map:
		# 像素级精准对齐全新 S 型厨房塔防地图（左鼠洞 -> 双 S 石板路 -> 右金奶酪库 + 4 个金色圆形炮塔位）
		var path_uvs: Array = [
			Vector2(0.055, 0.485), Vector2(0.165, 0.485), Vector2(0.205, 0.310), Vector2(0.295, 0.255),
			Vector2(0.380, 0.340), Vector2(0.340, 0.500), Vector2(0.265, 0.665), Vector2(0.355, 0.815),
			Vector2(0.465, 0.770), Vector2(0.485, 0.535), Vector2(0.495, 0.315), Vector2(0.585, 0.255),
			Vector2(0.670, 0.355), Vector2(0.635, 0.525), Vector2(0.595, 0.680), Vector2(0.685, 0.815),
			Vector2(0.790, 0.745), Vector2(0.805, 0.545), Vector2(0.890, 0.505)
		]
		td_path = []
		for uv in path_uvs:
			td_path.append(_uv_to_world(uv.x, uv.y))
		if _c3():
			# 照目标影片 B：开放厨房场地，没有 S 形石板路。老鼠从左边进来，沿中路冲向右侧奶酪台；
			# 两个炮塔位在主厨右手边（影片里辣椒和蜂蜜罐的位置），另外两个在左侧上下
			td_path = [Vector3(-11.4, 0, 0.0), Vector3(-6.0, 0, 0.0), Vector3(0.0, 0, 0.4), Vector3(1.6, 0, 2.0), Vector3(7.0, 0, 2.0), Vector3(9.0, 0, 0.0), Vector3(10.4, 0, 0.0)]
		var pad_uvs: Array = [
			Vector2(0.282, 0.392), Vector2(0.382, 0.665),
			Vector2(0.588, 0.392), Vector2(0.706, 0.665)
		]
		var pad_c3: Array = [Vector3(2.6, 0, 0.2), Vector3(4.9, 0, 0.2), Vector3(-5.0, 0, -2.6), Vector3(-5.0, 0, 2.6)]
		for pi in pad_uvs.size():
			var puv: Vector2 = pad_uvs[pi]
			var wp: Vector3 = _uv_to_world(puv.x, puv.y)
			if _c3():
				wp = pad_c3[pi]
			var cell: Vector2i = _pos_cell(wp)
			var pad := Node3D.new()
			pad.position = wp
			add_child(pad)
			pad.add_child(_ring(Color(1.0, 0.94, 0.62, 0.75), 0.78, 0.08))
			pads.append({"cell": cell, "pos": wp, "node": pad, "tower": null})
		spawns.append(_pos_cell(td_path[0]))
		goals.append(_pos_cell(td_path[td_path.size() - 1]))
		start_cell = _pos_cell(_uv_to_world(0.47, 0.52))
		if _use_3d():
			_path_3d()
		if not _c3():
			return
	var maps: Array = (GUARD_MAPS_3D if _c3() else GUARD_MAPS) if mode == "guard" else ((SOCCER_MAPS_3D if _c3() else SOCCER_MAPS) if mode == "soccer" else (CHEESE_MAPS_3D if _use_3d() else CHEESE_MAPS))
	var rows: Array = maps[(stage - 1) % maps.size()]
	if big_map:
		rows = GUARD_MAP_BIG if mode == "guard" else (SOCCER_MAP_BIG if mode == "soccer" else CHEESE_MAP_BIG)
		if mode == "cheese" and stage == 2 and rule == "" and net == null and not jtheme.is_empty():
			rows = CHEESE_MAP_JELLY_B
	c3_rows = rows
	_jelly_decals(rows)
	_jelly_floor_patches(rows)
	for r in ROWS:
		var line: String = rows[r]
		for c in COLS:
			var ch: String = line.substr(c, 1)
			var cell := Vector2i(c, r)
			if ch == "I":
				blocks[cell] = _block("island", cell)
				solid[cell] = "island"
			elif ch == "C" or ((ch == "M" or ch == "K" or ch == "Q") and _c3()):
				# M = 棉花糖枕头墙（用户 A11，2026-12-12）：玩法和木箱完全一样（挡路、能打碎），只是换个样子，让一张图的障碍物有几种
				# K = 焦糖块（用户 A12），同样按木箱算
				var bk: String = "crate"
				if ch == "M" and JellyMap.has_own("marsh_wall"):
					bk = "marsh"
				elif ch == "K" and JellyMap.has_own("caramel_block"):
					bk = "caramel"
				elif ch == "Q" and JellyMap.has_own("lolli_post"):
					bk = "lolli"   # Q = 棒棒糖柱（用户 A13），放在墙头当收尾
				blocks[cell] = _block(bk, cell)
				solid[cell] = "crate"
				crate_hp[cell] = 3
			elif ch == "T" and _c3():
				blocks[cell] = _block("stack", cell)
				solid[cell] = "crate"
				crate_hp[cell] = 3
			elif (ch == "J" or ch == "L") and _c3():
				blocks[cell] = _block("honey" if ch == "J" else "lowwall", cell)
				solid[cell] = "island"
			elif (ch == "g" or ch == "B") and _c3():
				# 草丛（用户 2026-12-11，照荒野乱斗）：能走进去，站在里面敌人看不见；不挡路、不挡球。
				# 原来的 B 花坛和草丛长得一模一样却挡路，分不清，3D 下一律改成能藏人的草丛
				var gh: Node3D = _block("bush", cell)
				_bush_tint(gh)
				grass[cell] = gh
			elif ch == "B" and _c3():
				# 第三轮：花坛占格挡路（画面上是实心砖砌花坛）
				var bh: Node3D = _block("bush", cell)
				bushes.append(bh)
				blocks[cell] = bh
				solid[cell] = "island"
			elif ch == "B":
				bushes.append(_block("bush", cell))
			elif ch == "P" and mode == "guard":
				var pad := Node3D.new()
				pad.position = _cell_pos(cell)
				add_child(pad)
				if _c3():
					# 和原来守卫战 3D 的炮塔位同一个样子：淡金色圈 + 红色小圆台
					pad.add_child(_ring(Color(1.0, 0.94, 0.62, 0.75), 0.78, 0.08))
					_kp("red", _k_cyl(0.82, 0.16, 28), pad.position.x, 0.08, pad.position.z)
				else:
					pad.add_child(_disc(Color(1, 1, 1, 0.22), 0.85))
					pad.add_child(_ring(Color(1, 1, 1, 0.9), 0.9, 0.1))
				pads.append({"cell": cell, "pos": pad.position, "node": pad, "tower": null})
				solid[cell] = "pad"
			elif ch == "S":
				spawns.append(cell)
			elif mode == "guard" and "1234".contains(ch):
				# 鼠洞按难度开：难度 2 开两个洞，难度 4 四个洞全开
				if int(ch) <= int(_gd(diff)["holes"]):
					spawns.append(cell)
					_guard_hole(cell)
			elif ch == "G":
				goals.append(cell)
			elif ch == "H":
				start_cell = cell
			elif ch == "O":
				pot_cell = cell
				if rule != "stew" and rule != "brew":   # 把对手下锅 / 大锅换规则：中间的金锅换成别的锅；把对手下锅：中间没有金锅，两队各有一口锅（zt_stew.gd 摆）
					blocks[cell] = _block("pot", cell)
					solid[cell] = "pot"
	if mode == "guard" and big_map:
		for g in goals:
			# 奶酪台：现有模型（altar.glb），靠右墙放
			_prop3(_altar_file(), _cell_pos(g) + Vector3(0.1, 0.0, 0.0), 1.8, -90.0, 2.6)
	if _c3():
		# 矮墙、花坛砖等代码搭的结构件合成一次绘制；锅边的奶酪块等台面道具用 MultiMesh
		_kit_commit()
		_deco_commit()
		if not c3_missing.is_empty():
			print("ZTPROPS missing after map: ", c3_missing)
	if mode == "guard":
		pass
	else:
		var halo := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(6, 6)
		halo.mesh = qm
		var hm: StandardMaterial3D = _fx_mat(Color(1.0, 0.85, 0.3, 0.55), true)
		hm.albedo_texture = _glow()
		halo.material_override = hm
		halo.rotation_degrees.x = -90
		halo.position = _cell_pos(pot_cell) + Vector3(0, 0.06, 0)
		if mode == "soccer" and _c3():
			halo.scale = Vector3.ZERO   # 影片 A 的足球场地中间没有金色光晕
		add_child(halo)
		fog = MeshInstance3D.new()
		var fp := PlaneMesh.new()
		fp.size = Vector2(110, 90)
		fog.mesh = fp
		fog_mat = ShaderMaterial.new()
		var fsh := Shader.new()
		fsh.code = FOG_CODE
		fog_mat.shader = fsh
		fog.material_override = fog_mat
		fog.position.y = 1.7
		fog.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(fog)
		if mode == "soccer":
			# 足球没有缩圈：毒雾只在场外，地图放大后不能盖进球场
			fog_mat.set_shader_parameter("safe", Vector2(float(COLS), float(ROWS)).length() * CELL * 0.5 + 2.0)
		elif big_map:
			fog_mat.set_shader_parameter("safe", 30.0)


func _cheese_mesh(parent: Node3D, size: float) -> Node3D:
	# 果冻主题：糖果争霸、收买鼠王里的拾取物换成糖果（assets/zt/jelly_map/candy_pickup.glb，没有就还是奶酪块）
	var own_candy: bool = not jtheme.is_empty() and mode == "cheese" and JellyMap.file("candy_pickup", "") != ""
	var ps: PackedScene = _scene(JellyMap.file("candy_pickup", "cheese_gem.glb") if own_candy else "cheese_gem.glb")
	if ps != null:
		var inst: Node3D = ps.instantiate()
		parent.add_child(inst)
		# 楔形奶酪是扁的（宽约为高的两倍），按高度缩放时取 0.55 倍，宽度才和原来的奶酪块相当
		_fit(inst, size * (0.75 if own_candy else 0.55))
		return inst
	var mi := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = Vector3(size, size * 0.7, size * 0.6)
	pm.left_to_right = 0.0
	mi.mesh = pm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.82, 0.18)
	m.roughness = 0.5
	m.emission_enabled = true
	m.emission = Color(1.0, 0.7, 0.1)
	m.emission_energy_multiplier = 0.3
	mi.material_override = m
	mi.position.y = size * 0.35
	parent.add_child(mi)
	return mi


func _make_chef() -> void:
	var holder := Node3D.new()
	add_child(holder)
	var turn := Node3D.new()
	holder.add_child(turn)
	var want_f: String = hero_id + ".glb"
	var file: String = want_f if ResourceLoader.exists(A + want_f) else ("hero_mech_chef.glb" if ResourceLoader.exists(A + "hero_mech_chef.glb") else "chef.glb")
	if not art_legacy and ResourceLoader.exists(A + "chef.glb"):
		# 阶段 A：经典厨师，自带骨骼和 idle / walk / attack / die 动画；机甲厨师文件保留，--art=legacy 可切回
		file = "chef.glb"
	if _c3() and ResourceLoader.exists(A + HERO_V2):
		# 奶酪争霸 3D：正式主厨（机甲主厨减面 + 骨骼 + idle / walk / run / attack / hit / die，平底锅挂在右手骨骼上）。守卫战和足球不变
		file = HERO_V5 if ResourceLoader.exists(A + HERO_V5) else HERO_V4 if ResourceLoader.exists(A + HERO_V4) else (HERO_V3 if ResourceLoader.exists(A + HERO_V3) else HERO_V2)
	# 玩家在大厅选了新英雄：用它的 hero.json 上场（英雄着色、动作、弹道都按配置来）
	var hj: String = hero_arg if hero_arg != "" else String(Engine.get_meta("zt_hero_json", "") if Engine.has_meta("zt_hero_json") else "")
	var inst: Node3D = null
	chef_hero = {}
	if _c3() and hj != "":
		chef_hero = ZtHero.load_def(hj)
		inst = ZtHero.spawn(chef_hero) if not chef_hero.is_empty() else null
		ZtHero.battle_head(inst, chef_hero)
		if inst == null:
			chef_hero = {}
		else:
			file = "<hero>"
	if inst == null:
		inst = load(A + file).instantiate()
	turn.add_child(inst)
	chef_model = String(chef_hero.get("model", "")) if file == "<hero>" else A + file
	# 新英雄可在 hero.json 里写 fit_k 缩小（捏角色是大头身，同样高度看起来比机甲主厨大很多）
	_fit(inst, 0.98 if art_legacy else _hero_h() * (float(chef_hero.get("fit_k", 1.0)) if file == "<hero>" else 1.0))
	if file == "hero_mech_chef.glb":
		inst.rotation_degrees.y = -90.0
		_polish_pbr(inst, 0.96, 0.08, 0.52)
		var pan_ps: PackedScene = _scene("pan.glb")
		if pan_ps != null:
			var pan_i: Node3D = pan_ps.instantiate()
			turn.add_child(pan_i)
			pan_i.scale = Vector3.ONE * 0.36
			pan_i.position = Vector3(0.68, 0.85, 0.55)
			pan_i.rotation_degrees = Vector3(18, 0, -22)
	var anim: AnimationPlayer = inst.find_child("AnimationPlayer", true, false)
	if anim != null:
		for an in anim.get_animation_list():
			anim.get_animation(an).loop_mode = Animation.LOOP_LINEAR if (an == "walk" or an == "idle" or an == "run") else Animation.LOOP_NONE
	if file == "<hero>":
		var hs_m: Dictionary = _measure_stride(inst, anim)
		chef_stride = {}
		for hk in hs_m:
			chef_stride[hk] = float(hs_m[hk]) / maxf(0.001, inst.scale.x)
		if anim != null and anim.has_animation("idle"):
			anim.play("idle")
		if demo:
			print("ZTCHEF hero=", String(chef_hero.get("id", "")), " stride=", chef_stride)
	if file == HERO_V2 or file == HERO_V3 or file == HERO_V4 or file == HERO_V5:
		# 机甲保持原贴图的蓝色：不做金属反光（金属度 0、粗糙度 0.7、高光压低），白色高光就不会把蓝甲洗白；贴图颜色不改
		_polish_pbr(inst, 0.94, 0.0, 0.70)
		for hm in inst.find_children("*", "MeshInstance3D", true, false):
			var hmi: MeshInstance3D = hm
			for hs in hmi.mesh.get_surface_count():
				var hmat: Material = hmi.get_active_material(hs)
				if hmat is StandardMaterial3D:
					(hmat as StandardMaterial3D).metallic_specular = 0.18
		chef_stride = {"walk": 0.49, "run": 0.75}
		if file == HERO_V3 or file == HERO_V4 or file == HERO_V5:
			# 重定向后的动作实测步幅（模型单位，一个循环两步）
			chef_stride = {"walk": 0.505, "run": 0.673}
		if file == HERO_V5:
			# 步幅直接从动作里量（世界单位换回模型单位）
			var ms: Dictionary = _measure_stride(inst, anim)
			for mk in ms:
				chef_stride[mk] = float(ms[mk]) / maxf(0.001, inst.scale.x)
			if anim != null and anim.has_animation("idle"):
				anim.play("idle")
			if demo:
				print("ZTCHEF stride=", chef_stride)
	if file == "chef.glb":
		Outfit.apply(inst, skin)
		Outfit.aura(inst, skin)
	_contact_shadow(holder, (2.0 if _c3() else 1.45) if _use_3d() else 1.9)
	holder.add_child(_disc(Color(0.2, 0.9, 1.0, 0.22), 0.8))
	holder.add_child(_ring(Color(0.25, 0.95, 1.0, 0.95), 0.86, 0.1))
	dust = CPUParticles3D.new()
	var puff := SphereMesh.new()
	puff.radius = 0.11
	puff.height = 0.22
	puff.radial_segments = 6
	puff.rings = 3
	var pm: StandardMaterial3D = _fx_mat(Color(1, 1, 1), false)
	pm.vertex_color_use_as_albedo = true
	puff.material = pm
	dust.mesh = puff
	dust.amount = 14
	dust.lifetime = 0.45
	dust.local_coords = false
	dust.direction = Vector3(0, 1, 0)
	dust.spread = 50.0
	dust.gravity = Vector3(0, 0.6, 0)
	dust.initial_velocity_min = 0.3
	dust.initial_velocity_max = 0.8
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0.75))
	ramp.set_color(1, Color(1, 1, 1, 0.0))
	dust.color_ramp = ramp
	dust.position.y = 0.1
	dust.emitting = false
	holder.add_child(dust)
	chef = {"node": holder, "turn": turn, "inst": inst, "anim": anim, "pos": _cell_pos(start_cell), "vel": Vector3.ZERO, "yaw": PI * 0.5,
		"hp": 100.0, "ammo": 3.0, "energy": 0.0, "state": "idle", "t": 0.0, "hit": false, "down": 0.0, "safe": 0.0}
	holder.position = chef["pos"]
	# the aiming fan on the floor
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half: float = 0.87
	var reach: float = REACH
	var segs: int = 14
	for i in segs:
		var a0: float = lerpf(-half, half, float(i) / float(segs))
		var a1: float = lerpf(-half, half, float(i + 1) / float(segs))
		var p0 := Vector3(sin(a0), 0, cos(a0))
		var p1 := Vector3(sin(a1), 0, cos(a1))
		st.set_color(Color(1, 1, 1, 0.3))
		st.add_vertex(Vector3.ZERO)
		st.add_vertex(p1 * reach * 0.94)
		st.add_vertex(p0 * reach * 0.94)
		st.set_color(Color(1, 1, 1, 0.95))
		for v in [p0 * reach * 0.94, p1 * reach * 0.94, p1 * reach, p0 * reach * 0.94, p1 * reach, p0 * reach]:
			st.add_vertex(v)
	for side in [-half, half]:
		var dir := Vector3(sin(side), 0, cos(side))
		var nrm := Vector3(cos(side), 0, -sin(side)) * 0.05
		st.set_color(Color(1, 1, 1, 0.95))
		for v in [nrm, dir * reach + nrm, dir * reach - nrm, nrm, dir * reach - nrm, -nrm]:
			st.add_vertex(v)
	fan = MeshInstance3D.new()
	fan.mesh = st.commit()
	var fmat: StandardMaterial3D = _fx_mat(Color(1, 1, 1, 1), false)
	fmat.vertex_color_use_as_albedo = true
	fan.material_override = fmat
	fan.position.y = 0.07
	fan.visible = false
	fan.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(fan)
	# 远程 / 投掷英雄的瞄准提示（照荒野乱斗：拖动时地上一条半透明弹道条，投掷类多一个落点圈）
	aim_ray = MeshInstance3D.new()
	var rbm := BoxMesh.new()
	rbm.size = Vector3(0.5, 0.02, 1.0)
	aim_ray.mesh = rbm
	aim_ray.material_override = _fx_mat(Color(1, 1, 1, 0.38), false)
	aim_ray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	aim_ray.visible = false
	holder.add_child(aim_ray)
	# 投掷落点（照荒野乱斗投掷类：中间几乎透明、越往外越亮、一圈白边，像个扣在地上的玻璃泡；不是一块白底圆盘）
	aim_spot = MeshInstance3D.new()
	var spm := PlaneMesh.new()
	spm.size = Vector2(2.0, 2.0)
	aim_spot.mesh = spm
	var ssh := Shader.new()
	ssh.code = AIM_SPOT_SHADER
	var smat := ShaderMaterial.new()
	smat.shader = ssh
	smat.render_priority = 2
	aim_spot.material_override = smat
	aim_spot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	aim_spot.visible = false
	holder.add_child(aim_spot)
	# 投掷弹道：从手上高高抛到落点的一条半透明白色弧线（照荒野乱斗），每帧按落点重画
	aim_arc = MeshInstance3D.new()
	aim_arc.mesh = ImmediateMesh.new()
	var amat := StandardMaterial3D.new()
	amat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	amat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	amat.vertex_color_use_as_albedo = true
	amat.cull_mode = BaseMaterial3D.CULL_DISABLED
	amat.no_depth_test = true
	amat.render_priority = 3
	aim_arc.material_override = amat
	aim_arc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	aim_arc.visible = false
	holder.add_child(aim_arc)


# ---------- finding the way

func _flow() -> void:
	# distance, in steps, from every open cell to where the rats want to be
	dist = {}
	var todo: Array = []
	if mode == "guard":
		for g in goals:
			dist[g] = 0
			todo.append(g)
	else:
		var cc: Vector2i = _pos_cell(chef["pos"])
		dist[cc] = 0
		todo.append(cc)
	var head: int = 0
	while head < todo.size():
		var c: Vector2i = todo[head]
		head += 1
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if _inside(n) and not solid.has(n) and not dist.has(n):
				dist[n] = int(dist[c]) + 1
				todo.append(n)


func _reachable() -> bool:
	for s in spawns:
		if not dist.has(s):
			return false
	return true


func _next_step(from: Vector2i) -> Vector2i:
	var best: Vector2i = from
	var best_d: int = int(dist.get(from, 9999))
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]:
		var n: Vector2i = from + d
		if not dist.has(n):
			continue
		if d.x != 0 and d.y != 0 and (solid.has(from + Vector2i(d.x, 0)) or solid.has(from + Vector2i(0, d.y))):
			continue
		if int(dist[n]) < best_d:
			best_d = int(dist[n])
			best = n
	return best


func _push_out(p: Vector3, radius: float) -> Vector3:
	# keep a round body out of every solid cell and inside the room
	var c: Vector2i = _pos_cell(p)
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			var n := Vector2i(c.x + dx, c.y + dz)
			if not solid.has(n):
				continue
			var mid: Vector3 = _cell_pos(n)
			var half: float = CELL * 0.5 - 0.06
			var near := Vector3(clampf(p.x, mid.x - half, mid.x + half), 0.0, clampf(p.z, mid.z - half, mid.z + half))
			var off: Vector3 = p - near
			off.y = 0.0
			var gap_len: float = off.length()
			if gap_len < radius:
				if gap_len < 0.001:
					off = (p - mid)
					off.y = 0.0
					if off.length() < 0.001:
						off = Vector3(1, 0, 0)
					p = mid + off.normalized() * (half + radius)
				else:
					p = near + off / gap_len * radius
	p.x = clampf(p.x, -float(COLS) * 0.5 * CELL + radius, float(COLS) * 0.5 * CELL - radius)
	p.z = clampf(p.z, -float(ROWS) * 0.5 * CELL + radius, float(ROWS) * 0.5 * CELL - radius)
	return p


# ---------- the frame

func _process(dt: float) -> void:
	var real: float = dt / maxf(Engine.time_scale, 0.01)
	jw_clock += real   # 摇杆果冻晃动用的时钟（顿帧、慢放时也照常晃）
	if tip_t > 0.0:
		tip_t -= real
		if tip_t <= 0.6:
			tip_lab.modulate.a = maxf(0.0, tip_t / 0.6)
	hud.queue_redraw()
	if over and win_cam:
		_camera(real)
	if over or paused:
		return
	if net != null:
		net.frame(dt, real)
		_aim_view()   # 联机也要画瞄准扇形 / 射程条 / 落点圈（_chef 联机时不跑）
		if mode == "soccer":
			_ball_view(dt)
		return
	if start_t > 0.0:
		start_t -= real
		_camera(real)
		_hud_text()
		return
	if end_at > 0.0 and clock >= end_at:
		_finish(true)
		return
	if hitstop > 0.0:
		hitstop -= real
		return
	clock += dt
	if _c3():
		# 局内等级：每秒都有一点经验（谁都能慢慢升），打怪、打人、抢奶酪、进球升得更快
		_xp_add(true, dt * 0.6)
		for b in bots:
			_bot_xp(b, dt * (0.6 if mode != "soccer" else 1.0))
	if goal_show_t > 0.0:
		goal_show_t -= dt
		if goal_show_t <= 0.0:
			_goal_show_end()
		_camera(real)
		_hud_text()
		return
	if demo:
		_demo(dt)
	_keys()
	if swap != null:
		swap.pre_chef(dt)   # 换身汤：主厨的身体被对面开着时，临时换成对面的输入
	_chef(dt)
	if swap != null:
		swap.post_chef(dt)
	_allies(dt)
	_bots(dt)
	if swap != null:
		swap.frame(dt)
	_grass_tick()
	_bolts(dt)
	hit_tag = ""
	hit_from = Vector3.INF
	if evo != null:
		evo.frame(dt)
	_rats(dt)
	_shots(dt)
	_towers(dt)
	if mode == "guard":
		_waves(dt)
	elif mode == "soccer":
		_soccer_rules(dt)
	else:
		_cheese_rules(dt)
	_sway_bushes(dt)
	_camera(real)
	_hud_text()
	report_t -= dt
	if demo and report_t <= 0.0:
		report_t = 5.0
		print("ZTARENA t=", int(clock), " mode=", mode, " wave=", wave, " rats=", rats.size(), " lives=", lives, " gold=", gold, " kills=", kills, " held=", held, " held_e=", held_e, " bots=", bots.size(), " batk=", bot_atk_n, " bko=", bot_ko_n, " act=", [bot_miss_n, bot_flee_n, bot_juke_n], " cnt=", snappedf(count_t, 0.1), "/", snappedf(count_e, 0.1), " ratfoe=", rats.map(func(rr): return int(rr.get("foe_team", -9))), " hp=", int(chef["hp"]), " safe=", snappedf(safe_r, 0.1), " fat=", fat_stat, (" stew=" + str(stew.stat)) if stew != null else "", (" king=" + str(king.stat) + " fed=" + str(king.fed) + " own=" + str(king.owner)) if king != null else "", (" swap=" + str(swap.stat)) if swap != null else "", (" brew=" + str(brew.stat) + " held=" + str(held) + "/" + str(held_e) + " eff=" + String(brew.eff) + " dishes=" + str(brew.dish_log)) if brew != null else "")
	if limit > 0.0 and clock >= limit:
		print("ZTARENA limit reached")
		get_tree().quit()


func _camera(real: float) -> void:
	var want: Vector3 = Vector3.ZERO
	var follow: bool = _use_3d() and cam_mode != "full" and cam_test == "" and chef.has("pos")
	if follow:
		# 测试镜头：斜俯视并跟随主角，目标点限制在场内，避免看到墙外
		want = Vector3(clampf(chef["pos"].x, -7.2, 7.2), 0.0, clampf(chef["pos"].z, -3.2, 3.6))
	# 奶酪争霸 3D：近距离平滑阻尼跟随主角（俯角、fov 与其它玩法相同，只是离得近），焦点到地图边缘就停住
	var c3_follow: bool = _c3() and not follow and cam_test == "" and not cam_dist_set and chef.has("pos")
	if win_cam and c3_follow:
		# 胜利特写：同一俯角和 fov，只是推近并对准主厨
		want = chef["pos"] + Vector3(0.0, 0.0, -1.5)
	elif c3_follow and intro_on:
		want = cam_at
	elif c3_follow and cam_focus_t > 0.0:
		# 新物种：镜头推过去看那只老鼠一会儿（俯角和 fov 不变，只是对准点和距离）
		cam_focus_t -= real
		want = _cam_clamp(cam_focus_p)
	elif c3_follow:
		want = _cam_clamp(swap.cam_pos() if swap != null else chef["pos"])   # 换身汤：镜头跟玩家正在开的身体
	cam_at = cam_at.lerp(want, minf(1.0, real * (3.2 if follow else (4.0 if c3_follow else 6.5))))
	var off := Vector3.ZERO
	if shake > 0.005:
		off = shake_dir * sin(clock * 65.0) * shake
		shake = maxf(0.0, shake - real * 2.2)
	# 正前方高角度 3D 俯视（非斜 45°），俯角约 56°，完整呈现厨房边墙、岛台与战局比例
	var eye: Vector3 = cam_at + Vector3(0.0, 16.2, 11.4) + off
	if follow:
		eye = cam_at + (Vector3(0.0, 7.4, 8.8) if cam_mode == "follow_low" else Vector3(0.0, 9.6, 8.6)) + off
		cam.look_at_from_position(eye, cam_at + Vector3(0.0, 0.7, 0.0), Vector3.UP)
	else:
		var look: Vector3 = cam_at + Vector3(0.0, 0.2, 0.4)
		if _use_3d() and cam_test == "":
			eye = look + (eye - look) * cam_dist
		cam.look_at_from_position(eye, look, Vector3.UP)
	if art_legacy:
		return
	var vs: Vector2 = get_viewport().get_visible_rect().size
	if cam_test == "zoom":
		# 镜头测试（仅命令行 --camtest=zoom 开启）：在同一透视下放大 CAM_TEST_ZOOM 倍并跟随主角，背景图同步缩放。只保证 16:9 下对位
		var z: float = CAM_TEST_ZOOM
		var want_uv: Vector2 = _world_to_uv(chef["pos"]) if chef.has("pos") else Vector2(0.5, 0.5)
		var lim: float = 0.5 / z
		want_uv = Vector2(clampf(want_uv.x, lim, 1.0 - lim), clampf(want_uv.y, lim, 1.0 - lim))
		cam_zoom_uv = cam_zoom_uv.lerp(want_uv, minf(1.0, real * 5.0))
		var hh: float = cam.near * tan(deg_to_rad(REF_FOV * 0.5))
		var hw: float = hh * REF_ASPECT
		cam.keep_aspect = Camera3D.KEEP_HEIGHT
		cam.set_frustum(2.0 * hh / z, Vector2((2.0 * cam_zoom_uv.x - 1.0) * hw, (1.0 - 2.0 * cam_zoom_uv.y) * hh), cam.near, cam.far)
		if stage_bg_rect != null:
			stage_bg_rect.pivot_offset = (vs * 0.5 - cam_zoom_uv * vs * z) / (1.0 - z)
			stage_bg_rect.scale = Vector2(z, z)
		return
	# 背景图按“铺满”缩放：比 16:9 宽时按宽度放大并裁上下，窄时按高度放大并裁左右。镜头用同一规则，3D 与背景才能重合
	if vs.x / maxf(vs.y, 1.0) > REF_ASPECT + 0.001:
		cam.keep_aspect = Camera3D.KEEP_WIDTH
		cam.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(REF_FOV * 0.5)) * REF_ASPECT))
	else:
		cam.keep_aspect = Camera3D.KEEP_HEIGHT
		cam.fov = REF_FOV


func _keys() -> void:
	if move_id == -1 and not demo:
		var k := Vector2(Input.get_axis("ui_left", "ui_right"), Input.get_axis("ui_up", "ui_down"))
		if Input.is_key_pressed(KEY_A):
			k.x -= 1.0
		if Input.is_key_pressed(KEY_D):
			k.x += 1.0
		if Input.is_key_pressed(KEY_W):
			k.y -= 1.0
		if Input.is_key_pressed(KEY_S):
			k.y += 1.0
		joy = k.limit_length(1.0)


func _nearest_rat(from: Vector3, reach: float) -> Dictionary:
	var best: Dictionary = {}
	var best_d: float = reach
	for r in rats:
		if r["dead"] or bool(r.get("under", false)):
			continue
		var d: float = r["pos"].distance_to(from)
		if d < best_d:
			best_d = d
			best = r
	return best


func _chef(dt: float) -> void:
	var holder: Node3D = chef["node"]
	var anim: AnimationPlayer = chef["anim"]
	if jelly != null:
		jelly.tick(dt)   # 冷热道具、黏地、弹床（每帧一次）
	var j_flop: bool = jelly != null and jelly.frame(chef, dt)
	if chef["down"] > 0.0:
		chef["down"] -= dt
		if chef["down"] < 1.9:
			holder.visible = false
		if chef["down"] <= 0.0:
			if jelly != null:
				jelly.reset(chef)
			chef["hp"] = 100.0
			chef["pos"] = _cell_pos(start_cell)
			chef["safe"] = 2.0
			holder.visible = true
			if anim != null and anim.has_animation("idle"):
				anim.speed_scale = 1.0
				anim.play("idle")
		return
	if j_flop:
		dust.emitting = false
		return   # 果冻：被打瘫了，躺着不能动（狂点攻击键早点起来，在 zt_jelly.gd 里处理）
	if stew != null and stew.chef_frame(dt):
		return
	chef["safe"] = maxf(0.0, float(chef["safe"]) - dt)
	_regen(chef, 100.0, dt)
	chef["ammo"] = minf(3.0, float(chef["ammo"]) + dt / 1.1)
	var mv := Vector3(joy.x, 0.0, joy.y)
	var desired: Vector3 = mv * 6.2 * _fat_mv(chef) * (stew.mv(chef) if stew != null else 1.0) * (brew.spd(chef) if brew != null else 1.0) * ((jelly.spd_k(chef) * jelly.hop_spd(chef)) if jelly != null else 1.0)
	chef["vel"] = chef["vel"].lerp(desired, 1.0 - exp(-dt * (11.0 if mv.length() > 0.05 else 14.0) * (brew.acc() if brew != null else 1.0)))
	var c_push: Vector3 = chef.get("push", Vector3.ZERO)
	chef["push"] = c_push.lerp(Vector3.ZERO, 1.0 - exp(-dt * 9.0))
	if jelly != null and jelly.hop_high(chef):
		chef["pos"] = jelly.room_clamp(chef["pos"] + (chef["vel"] + c_push) * dt, 0.6)   # 果冻弹床：弹在空中能越过岛台
	else:
		chef["pos"] = _push_out(chef["pos"] + (chef["vel"] + c_push) * dt, 0.6)
	_fat_door_fx(chef)
	if chef["state"] != "attack" and mv.length() > 0.1:
		chef["yaw"] = lerp_angle(chef["yaw"], atan2(mv.x, mv.z), 1.0 - exp(-dt * 16.0))
	dust.emitting = chef["vel"].length() > 2.2
	# a press is remembered for 0.12 s, so one made just before a swing ends still comes out
	if chef["state"] == "attack":
		chef["t"] += dt
		var ult_now: bool = bool(chef.get("ult", false))
		if chef["t"] >= (0.34 if ult_now else 0.1) and not chef["hit"]:
			chef["hit"] = true
			chef["ult"] = false
			_swing_lands(ult_now)
		if chef["t"] >= (0.60 if ult_now or bool(chef.get("ult_end", false)) else 0.36):
			chef["state"] = "idle"
			chef["ult_end"] = false
	if want_ult:
		want_ult = false
		if float(chef["energy"]) >= 100.0 and chef["state"] != "attack":
			chef["energy"] = 0.0
			chef["calm"] = 0.0
			chef["state"] = "attack"
			chef["t"] = 0.0
			chef["hit"] = true
			if anim != null and anim.has_animation("attack"):
				anim.play("attack", 0.03)
			if _c3():
				# 照影片 B：先跳起、脚下亮出金色法阵，0.34 秒后落地砸下才结算伤害
				chef["hit"] = false
				chef["ult"] = true
				chef["ult_end"] = true
				_ult_windup(chef["pos"])
			else:
				_swing_lands(true)
	var carrying: bool = mode == "soccer" and is_same(ball_holder, chef)
	if stew != null and stew.chef_lift(dt, atk_buf > 0.0 or aim_id != -1):
		atk_buf = 0.0   # 把对手下锅：旁边有敌方汤圆时按住攻击键是“扛”，扛着人不能出手
	if swap != null and atk_buf > 0.0 and chef["state"] != "attack" and swap.chef_throw():
		atk_buf = 0.0   # 换身汤：拿着汤（没持球）时按攻击 = 泼汤
	if atk_buf > 0.0 and chef["state"] != "attack" and (float(chef["ammo"]) >= 1.0 or carrying):
		atk_buf = 0.0
		if not carrying:
			chef["ammo"] = float(chef["ammo"]) - 1.0   # 持球时普攻是踢球，照荒野乱斗不耗弹药
		chef["state"] = "attack"
		chef["t"] = 0.0
		chef["hit"] = false
		chef["calm"] = 0.0
		var dir: Vector3 = atk_dir
		if dir.length() < 0.1 and carrying:
			# 持球点一下攻击：自动朝对方球门中间踢
			dir = Vector3(float(COLS) * CELL * 0.5, 0.0, 0.0) - chef["pos"]
		if dir.length() < 0.1:
			# 点一下 = 自动瞄准最近的敌人；远程 / 投掷英雄按自己武器的射程找
			var auto_r: float = 4.5
			if mode != "soccer" and chef_hero.has("projectile"):
				auto_r = maxf(4.5, float((chef_hero["projectile"] as Dictionary).get("range", 7.0)))
			var near: Dictionary = _nearest_rat(chef["pos"], auto_r)
			var near_d: float = 9.0 if near.is_empty() else chef["pos"].distance_to(near["pos"])
			for ob in bots:
				# 自动瞄准也认对手厨师（远程够得着的 8.5 米内）
				if int(ob["team"]) == 1 and float(ob["down"]) <= 0.0 and not _hid(ob) and chef["pos"].distance_to(ob["pos"]) < minf(near_d, maxf(8.5, auto_r)):
					near_d = chef["pos"].distance_to(ob["pos"])
					near = {"pos": ob["pos"]}
			if not near.is_empty():
				dir = near["pos"] - chef["pos"]
			else:
				dir = Vector3(sin(chef["yaw"]), 0, cos(chef["yaw"]))
		dir.y = 0.0
		chef["yaw"] = atan2(dir.x, dir.z)
		if anim != null and anim.has_animation("attack"):
			anim.play("attack", 0.03)
		_sfx("swing")
		var hero_rng: bool = mode != "soccer" and chef_hero.has("projectile") and ResourceLoader.exists(String((chef_hero["projectile"] as Dictionary).get("model", "")))
		if hero_rng:
			# 远程英雄：不挥砍，按 hero.json 的发射时刻从炮口打出自己的弹道
			chef["hit"] = true
			chef["hero"] = chef_hero
			chef["team"] = 0
			var fk: float = (ATTACK_TIME / anim.get_animation("attack").length) if anim != null and anim.has_animation("attack") else 1.0
			var ftw := create_tween()
			ftw.tween_interval(maxf(0.02, float(chef_hero.get("attack_fire_s", 0.12)) * fk))
			ftw.tween_callback(_hero_shot.bind(chef, true))
		elif not carrying:
			_slash(chef["pos"], chef["yaw"], Color(1.0, 0.8, 0.25), REACH)
		if _c3() and not hero_rng and not carrying:
			# 普通攻击的范围提示：出手瞬间在地上亮一下扇形（和实际判定一致：半径 REACH，左右各 60°）
			if mode != "soccer":   # 影片 A（足球）里出手时地上没有扇形，只有方向箭头
				_ground_fx(chef["pos"], chef["yaw"], REACH + 1.0, 0.70, Color(1.0, 0.84, 0.30, 0.72), 0.55)
				_ground_fx(chef["pos"] + Vector3(0.0, 0.01, 0.0), chef["yaw"], REACH + 1.15, 0.74, Color(1.0, 0.97, 0.80, 0.35), 0.55)
			_fx_crescent(chef["pos"], chef["yaw"], 2.7, 0.95, 0.26)
			if not bots.is_empty() and mode != "soccer":
				_bolt(chef["pos"], float(chef["yaw"]), 0, 26.0, {}, true)
		if demo:
			print("ZTEVENT swing frame=", Engine.get_process_frames())
	atk_buf = maxf(0.0, atk_buf - dt)
	var skel: bool = not art_legacy and anim != null and anim.has_animation("walk")
	if chef["state"] != "attack" and anim != null:
		var want_anim: String = "walk" if chef["vel"].length() > (0.9 if skel else 1.2) else "idle"
		var run_v: float = 3.4
		if _c3() and chef_stride.has("run"):
			run_v = _run_at(chef_stride, anim, (chef["inst"] as Node3D).scale.x) * (0.85 if String(anim.current_animation) == "run" else 1.1)
		if want_anim == "walk" and anim.has_animation("run") and chef["vel"].length() > run_v:
			want_anim = "run"
		# 受击动作（有 hit 动画的角色）：播完之前不被走跑动作打断
		if float(chef.get("hit_t", 0.0)) > 0.0:
			chef["hit_t"] = float(chef["hit_t"]) - dt
			want_anim = "hit"
		if anim.has_animation(want_anim) and anim.current_animation != want_anim:
			anim.play(want_anim, 0.2 if skel else 0.12)
	td_anim_t += dt
	var spd: float = chef["vel"].length()
	# 脚步声已去掉（用户反馈太吵，一直响）
	if _c3() and spd > 3.4 and float(chef.get("down", 0.0)) <= 0.0:
		dust_t -= dt
		if dust_t <= 0.0:
			dust_t = 0.13
			_fx_parts("smoke", chef["pos"] - chef["vel"].normalized() * 0.5 + Vector3(0.0, 0.25, 0.0), 2, 0.9, 0.75, 0.42, 1.2, 60.0, 0.0)
	var turn_n: Node3D = chef["turn"]
	if skel:
		# 骨骼动画的角色：不再叠加给静态模型用的弹跳、摇摆和转身，只做平滑转向，并让步频跟随移动速度
		var cur: String = String(anim.current_animation)
		if (cur == "walk" or cur == "run") and chef_stride.has(cur):
			# 步频跟着实际移动速度走：一个循环迈出的距离 = 模型里的步幅 × 模型缩放，脚就不会在地上滑
			var cyc: float = float(chef_stride[cur]) * (chef["inst"] as Node3D).scale.x / anim.get_animation(cur).length
			anim.speed_scale = clampf(spd / maxf(0.01, cyc), 0.55, 2.0 if cur == "run" else 2.4)
		elif cur == "walk":
			var cycle_v: float = CHEF_STRIDE * (chef["inst"] as Node3D).scale.x / anim.get_animation("walk").length
			anim.speed_scale = clampf(spd / maxf(0.01, cycle_v), 0.45, 3.2)
		elif cur == "attack":
			anim.speed_scale = anim.get_animation("attack").length / ATTACK_TIME
		else:
			anim.speed_scale = 1.0
		chef["yaw_show"] = lerp_angle(float(chef.get("yaw_show", chef["yaw"])), float(chef["yaw"]), 1.0 - exp(-dt * 13.0))
		holder.position = chef["pos"] + Vector3(0.0, jelly.hop_y(chef) if jelly != null else 0.0, 0.0)
		if _c3():
			_lively(chef, turn_n, dt, spd, float(chef["yaw_show"]), (float(chef["t"]) / 0.36) if chef["state"] == "attack" and not bool(chef.get("ult_end", false)) else -1.0)
		else:
			turn_n.rotation = Vector3(0.0, float(chef["yaw_show"]), 0.0)
			turn_n.scale = Vector3.ONE
	elif chef["state"] == "attack":
		# 爆发式 180° 挥锅转身 + 前倾冲刺动作
		var prog: float = clampf(float(chef["t"]) / 0.36, 0.0, 1.0)
		var swing_arc: float = sin(prog * PI) * 1.45 - 0.55 * (1.0 - prog)
		holder.position = chef["pos"] + Vector3(0.0, sin(prog * PI) * 0.24, 0.0)
		turn_n.rotation = Vector3(0.18 * sin(prog * PI), chef["yaw"] + swing_arc, -0.22 * sin(prog * PI))
		turn_n.scale = Vector3(1.0 + 0.14 * sin(prog * PI), 1.0 - 0.10 * sin(prog * PI), 1.0 + 0.14 * sin(prog * PI))
	elif spd > 0.6:
		# 荒野乱斗风弹跳两步跑动循环（上下弹跳 + 左右摇摆 + 微微前倾）
		var ph: float = td_anim_t * 14.5
		var hop: float = absf(sin(ph))
		holder.position = chef["pos"] + Vector3(0.0, hop * 0.16, 0.0)
		turn_n.rotation = Vector3(0.14, chef["yaw"], sin(ph) * 0.15)
		turn_n.scale = Vector3(1.0 - hop * 0.06, 1.0 + hop * 0.09, 1.0 - hop * 0.06)
	else:
		# 灵动待机呼吸起伏
		var br: float = sin(td_anim_t * 4.2)
		holder.position = chef["pos"]
		turn_n.rotation = Vector3(0.0, chef["yaw"], br * 0.03)
		turn_n.scale = Vector3(1.0 - br * 0.025, 1.0 + br * 0.04, 1.0 - br * 0.025)
	_aim_view()
	# crates and cheese
	if mode == "cheese":
		for ch in cheeses.duplicate():
			if not ch["fly"] and ch["pos"].distance_to(chef["pos"]) < 1.5:
				ch["node"].queue_free()
				cheeses.erase(ch)
				held += 1
				chef["carry"] = int(chef.get("carry", 0)) + 1
				_xp_add(true, 4.0)
				_sfx("coin")
				_pop(chef["pos"], "+1", Color(1.0, 0.9, 0.3), false)
				if _c3():
					_fx_parts("crumb", chef["pos"] + Vector3(0.0, 1.0, 0.0), 5, 4.5, 0.4, 0.5, -12.0, 50.0, 0.0)
					_wave_ring(chef["pos"], Color(1.0, 0.9, 0.35), 1.4)
	else:
		_pad_check()


func _swing_lands(ult: bool) -> void:
	if mode == "soccer" and soccer_ball != null and is_same(ball_holder, chef):
		# 照荒野乱斗：持球时普攻=踢球、大招=大力射门，不再挥锅打人
		var fwd := Vector3(sin(float(chef["yaw"])), 0.0, cos(float(chef["yaw"])))
		_ball_kick(chef, fwd, 24.0 if ult else 16.5)
		_xp_add(true, 4.0)   # 足球里打怪少：踢球也给经验
		_sfx("hit")
		if not ult:
			return
	var fw := Vector3(sin(chef["yaw"]), 0.0, cos(chef["yaw"]))
	var reach: float = 5.6 if ult else REACH
	var hit_any: bool = false
	var kills0: int = kills
	if ult:
		if not _c3():
			_slash(chef["pos"], chef["yaw"], Color(1.0, 0.4, 0.1), 5.6)
			_slash(chef["pos"], chef["yaw"] + PI, Color(1.0, 0.4, 0.1), 5.6)
		_wave_ring(chef["pos"], Color(1.0, 0.55, 0.15), 5.6)
		if _c3():
			_ult_fx(chef["pos"], 5.6)
		elif not art_legacy:
			_flame_ring(chef["pos"], 5.6)
		_pop(chef["pos"] + Vector3(0, 1.2, 0), "烈焰大颠勺", Color(1.0, 0.75, 0.2), true)
		_sfx("boom")
		if demo:
			print("ZTEVENT ult frame=", Engine.get_process_frames())
	for r in rats:
		if r["dead"]:
			continue
		var to: Vector3 = r["pos"] - chef["pos"]
		to.y = 0.0
		var d: float = to.length()
		if d > reach + 0.4:
			continue
		if not ult and d > 0.6 and fw.dot(to / d) < 0.5:
			continue
		hit_any = true
		var push: Vector3 = (to / d if d > 0.05 else fw)
		hit_tag = "aoe fire" if ult else "melee"
		hit_from = chef["pos"]
		_hurt(r, 90.0 if ult else 34.0, push * (9.0 if ult else 6.5), true)
		hit_tag = ""
		hit_from = Vector3.INF
	for b in bots:
		# 对手厨师（人机）也吃同样的判定
		if int(b["team"]) != 1 or float(b["down"]) > 0.0 or float(b["safe"]) > 0.0:
			continue
		var tb: Vector3 = b["pos"] - chef["pos"]
		tb.y = 0.0
		var db: float = tb.length()
		if db > reach + 0.4:
			continue
		if not ult and db > 0.6 and fw.dot(tb / db) < 0.5:
			continue
		hit_any = true
		_bot_hurt(b, 90.0 if ult else 34.0, (tb / db if db > 0.05 else fw) * (9.0 if ult else 6.5), true)
	for c in crate_hp.keys():
		var to2: Vector3 = _cell_pos(c) - chef["pos"]
		var d2: float = to2.length()
		if d2 < reach and (ult or fw.dot(to2 / maxf(d2, 0.01)) > 0.35):
			hit_any = true
			crate_hp[c] = int(crate_hp[c]) - (3 if ult else 1)
			var node: Node3D = blocks[c]
			var tw := node.create_tween()
			tw.tween_property(node, "scale", Vector3(1.15, 0.8, 1.15), 0.05)
			tw.tween_property(node, "scale", Vector3.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			if int(crate_hp[c]) <= 0:
				_burst(_cell_pos(c) + Vector3(0, 0.7, 0), Color(0.85, 0.58, 0.3), 16, 5.0)
				if _c3():
					_sfx_k("impactWood_heavy", -10.0)
				node.queue_free()
				blocks.erase(c)
				crate_hp.erase(c)
				solid.erase(c)
				_flow()
				if mode == "guard":
					gold += 20
					_pop(_cell_pos(c), "+20", Color(1.0, 0.9, 0.3), false)
	if ult and _c3() and kills > kills0:
		_ko_banner()
	if hit_any:
		hitstop = 0.07 if ult else 0.035
		shake = 0.5 if ult else 0.22
		shake_dir = fw
		_sfx("hit")
		if not ult:
			chef["energy"] = minf(100.0, float(chef["energy"]) + 14.0)
		if demo:
			print("ZTEVENT hit frame=", Engine.get_process_frames())


func _hurt(r: Dictionary, dmg: float, push: Vector3, by_chef: bool, quiet: bool = false) -> void:
	if evo != null and r.has("evo"):
		dmg = evo.dmg_in(r, dmg, push, by_chef)
		if dmg < 0.0:
			return
	dmg *= _atk_k(by_chef)
	_xp_hit(by_chef, dmg)
	r["hp"] -= dmg
	if by_chef:
		me_dmg += dmg
	elif not atk_src.is_empty():
		atk_src["dmg"] = float(atk_src.get("dmg", 0.0)) + dmg
	r["push"] = push
	if jelly != null:
		jelly.hit(r, dmg, push, by_chef, float(r["hp"]) <= 0.0 and not r["dead"])   # 老鼠挨打也果冻弹；打死时弹飞翻肚皮
	if _c3() and by_chef:
		_pop_dmg(r["pos"] + Vector3(0, 1.6, 0), "-" + str(int(dmg * (HP_SHOW if not bots.is_empty() else 1.0))))
		_hit_star(r["pos"] + Vector3(0.0, 0.8, 0.0) - push.normalized() * 0.3, 1.7 if dmg < 60.0 else 2.2)
		_fx_parts("spark", r["pos"] + Vector3(0.0, 0.8, 0.0), 7, 9.0, 0.9, 0.22, 0.0, 180.0, 0.0)
	elif not quiet:   # 着火、踩蜂蜜这类持续掉血不再每跳都冒数字，免得满屏小字
		_pop(r["pos"] + Vector3(0, 1.6, 0), str(int(dmg)), Color(1.0, 0.85, 0.3) if by_chef else Color(1, 1, 1), by_chef)
	if by_chef:
		_burst(r["pos"] + Vector3(0, 0.5, 0), Color(1.0, 0.9, 0.5), 12, 5.0)
		# squash, stretch, settle
		var body: Node3D = r["inst"]
		var full: Vector3 = r["full"]
		if jelly == null:   # 果冻开着时压扁回弹由 zt_jelly.gd 的身体弹簧做，这里不再叠一层
			var sq := body.create_tween()
			sq.tween_property(body, "scale", Vector3(full.x * 1.4, full.y * 0.55, full.z * 1.4), 0.04)
			sq.tween_property(body, "scale", Vector3(full.x * 0.85, full.y * 1.25, full.z * 0.85), 0.07)
			sq.tween_property(body, "scale", full, 0.09).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		if flash_mat == null:
			flash_mat = StandardMaterial3D.new()
			flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			flash_mat.albedo_color = Color(1.0, 0.96, 0.85)
		var lit: Array = body.find_children("*", "MeshInstance3D", true, false)
		for mi in lit:
			mi.material_overlay = flash_mat
		var un := create_tween()
		un.tween_interval(0.08)
		un.tween_callback(_unflash.bind(lit))
	if r["hp"] <= 0.0 and not r["dead"] and evo != null and evo.on_zero(r):
		return
	if r["hp"] <= 0.0 and not r["dead"]:
		r["dead"] = true
		kills += 1
		if evo != null:
			evo.on_killed(r, by_chef)
		_xp_add(by_chef, 8.0)
		if not art_legacy:
			# 击倒表现：只在敌人真正被打到 0 血的这一刻触发
			if _c3():
				_ko_badge(r["pos"])
				_fx_parts("smoke", r["pos"] + Vector3(0.0, 0.5, 0.0), 6, 3.2, 1.3, 0.5, 1.0, 180.0, 0.3)
				_fx_parts("crumb", r["pos"] + Vector3(0.0, 0.8, 0.0), 8, 6.0, 0.5, 0.6, -14.0, 70.0, 0.0)
			else:
				_pop(r["pos"] + Vector3(0.0, 0.5, 0.0), "K.O.!", Color(1.0, 0.72, 0.16), true)
			_wave_ring(r["pos"], Color(1.0, 0.66, 0.20), 1.6)
			_burst(r["pos"] + Vector3(0.0, 0.6, 0.0), Color(1.0, 0.82, 0.30), 10, 4.0)
			_burst(r["pos"] + Vector3(0.0, 0.8, 0.0), Color(1.0, 0.45, 0.12), 16, 6.5)
			_ground_fx(r["pos"], 0.0, 2.0, PI, Color(1.0, 0.55, 0.10, 0.55), 0.40)
		if mode == "guard":
			gold += 10
		elif int(r["carry"]) > 0:
			for i in int(r["carry"]):
				_drop_cheese(r["pos"], r["pos"] + Vector3(randf_range(-1.2, 1.2), 0, randf_range(-1.2, 1.2)))
		var an: AnimationPlayer = r["anim"]
		if jelly == null and an != null and an.has_animation("die"):
			an.play("die", 0.05)
		var node: Node3D = r["node"]
		var tw := node.create_tween()
		tw.tween_interval(0.35 if jelly == null else 1.0)   # 果冻：先弹飞翻肚皮再缩没
		tw.tween_property(node, "scale", Vector3.ONE * 0.05, 0.2)
		tw.tween_callback(node.queue_free)


# ---------- 局内等级（攻击伤害随等级上涨）

func _power_k() -> float:
	return 1.0 + POWER_STEP * float(power_lv - 1)


func _cheese_k(u: Dictionary) -> float:
	# 身上奶酪带来的加成倍数（只在 3v3 奶酪争霸）
	if mode != "cheese" or bots.is_empty() or u.is_empty():
		return 1.0
	return 1.0 + CHEESE_BUFF * float(mini(int(u.get("carry", 0)), CHEESE_BUFF_MAX))


# ---------- 新玩法 ③ 越吃越胖（只在 3v3 奶酪争霸；数字在 scripts/pvp/zt_fat.gd）

func _score_icon() -> Texture2D:
	# 顶部计分胶囊的图标：奶酪争霸是奶酪；下锅模式用 ui/art/icon_stew.png（缺图时不画，不拿奶酪图冒充）
	if brew != null:
		return load(A + "ui/brew/icon_brew.png") if ResourceLoader.exists(A + "ui/brew/icon_brew.png") else null
	if stew == null:
		return cheese_icon
	return load(A + "ui/art/icon_stew.png") if ResourceLoader.exists(A + "ui/art/icon_stew.png") else null


func _goal_n() -> int:
	if brew != null:
		return BREW.K.WIN
	return STEW.WIN if stew != null else 10


func _fat_on() -> bool:
	return mode == "cheese" and not bots.is_empty()


func _fat_n(u: Dictionary) -> int:
	return int(u.get("carry", 0)) if _fat_on() else 0


func _fat_mv(u: Dictionary) -> float:
	# 走速倍数：越胖越慢，胖子挤窄门更慢
	if not _fat_on():
		return 1.0
	return FAT.move_k(_fat_n(u), fat_doors.has(_pos_cell(u["pos"])))


func _fat_size(d: Dictionary, dt: float) -> Vector3:
	# 模型缩放：平滑地胖上去 / 瘦下来（吐奶酪时先“噗”一下缩）；挤在窄门里左右压扁、上下拉长
	if not _fat_on() or not d.has("carry"):
		return Vector3.ONE
	var want: Vector3 = FAT.size(_fat_n(d))
	var cur: Vector3 = d.get("fat_v", Vector3.ONE)
	cur = cur.lerp(want, 1.0 - exp(-dt * 6.0))
	d["fat_v"] = cur
	var out: Vector3 = cur
	if float(d.get("fat_sq", 0.0)) > 0.0:
		var w: float = sin(clock * 22.0) * 0.06
		var door: String = String(fat_doors.get(_pos_cell(d["pos"]), ""))
		out = Vector3(out.x * (0.82 + w), out.y * (1.08 - w), out.z * (0.92 + w)) if door == "lr" else Vector3(out.x * (0.92 + w), out.y * (1.08 - w), out.z * (0.82 + w))
	return out


func _fat_up(u: Dictionary) -> float:
	# 变胖也变高：头顶血条跟着抬高，不压在头上
	if stew != null and jelly != null and stew.carrying(u):
		return 1.3   # 果冻大乱炖：头顶扛着一个人，血条抬到他上面，不挡住被扛的人
	if not _fat_on():
		return 0.0
	return _hero_h() * ((u.get("fat_v", Vector3.ONE) as Vector3).y - 1.0 + ((brew.size_k_peek(u) - 1.0) if brew != null else 0.0))


func _fat_gap(a: Dictionary, b: Dictionary) -> float:
	# 两人中心的最小距离按两人的胖瘦放大
	if not _fat_on():
		return BODY_GAP
	return BODY_GAP * 0.5 * (FAT.body_k(_fat_n(a)) + FAT.body_k(_fat_n(b)))


func _fat_team(u: Dictionary) -> int:
	return 0 if is_same(u, chef) else int(u.get("team", 0))


func _fat_bump(a: Dictionary, b: Dictionary, dir: Vector3) -> void:
	# a 用肚子撞 b（dir 是 a 指向 b）：a 够胖、在走、两人不同队才撞得出去
	if not _fat_on() or _fat_n(a) < FAT.BUMP_N or _fat_team(a) == _fat_team(b):
		return
	if float(a.get("down", 0.0)) > 0.0 or float(b.get("down", 0.0)) > 0.0 or float(a.get("bump_t", -9.0)) > clock - FAT.BUMP_CD:
		return
	var spd: float = (a["vel"] as Vector3).length() if is_same(a, chef) else float(a.get("v", 0.0))
	if spd < FAT.BUMP_MIN_V:
		return
	dir.y = 0.0
	if dir.length() < 0.01:
		return
	dir = dir.normalized()
	a["bump_t"] = clock
	fat_stat["bump"] += 1
	atk_src = {} if is_same(a, chef) else a
	if is_same(b, chef):
		chef["push"] = dir * FAT.BUMP_KNOCK
		_chef_hurt(FAT.BUMP_DMG)
	else:
		_bot_hurt(b, FAT.BUMP_DMG * _cheese_k(a), dir * FAT.BUMP_KNOCK, is_same(a, chef))
	atk_src = {}
	var at: Vector3 = ((a["pos"] as Vector3) + (b["pos"] as Vector3)) * 0.5 + Vector3(0.0, 1.0, 0.0)
	_hit_star(at, 1.6)
	_fx_parts("smoke", at - Vector3(0.0, 0.8, 0.0), 5, 3.0, 1.0, 0.45, 1.0, 180.0, 0.3)
	_pop(at + Vector3(0.0, 0.6, 0.0), "肚子撞！", Color(1.0, 0.86, 0.3), true)
	_sfx("boom")
	shake = maxf(shake, 0.22)


func _fat_spit(u: Dictionary, dir: Vector3) -> void:
	# 被打中吐出 1 块奶酪（每人每 1.2 秒最多 1 块），落在挨打方向的后面，谁都能捡
	if not _fat_on() or int(u.get("carry", 0)) <= 0 or float(u.get("spit_t", -9.0)) > clock - FAT.SPIT_CD:
		return
	u["spit_t"] = clock
	fat_stat["spit"] += 1
	u["carry"] = int(u["carry"]) - 1
	if _fat_team(u) == 0:
		held = maxi(0, held - 1)
	else:
		held_e = maxi(0, held_e - 1)
	dir.y = 0.0
	if dir.length() < 0.01:
		dir = Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0))
	dir = dir.normalized().rotated(Vector3.UP, randf_range(-0.5, 0.5))
	var at: Vector3 = u["pos"]
	_drop_cheese(at, at + dir * FAT.SPIT_DIST)
	_pop(at + Vector3(0.0, 2.2, 0.0), "-1", Color(1.0, 0.85, 0.3), false)


func _fat_show_demo(dt: float) -> void:
	# 录屏演示：开场把 8 块奶酪塞给主厨、6 块给对面一个人机，主厨先走去最近的窄门挤过去，再去找最近的敌人撞
	if fat_show == 0.0:
		chef["carry"] = 8
		held += 8
		for b in bots:
			if int(b["team"]) == 1:
				b["carry"] = 6
				held_e += 6
				break
		var best_d: float = 999.0
		for c in fat_doors:
			var d: float = _cell_pos(c).distance_to(_cell_pos(pot_cell)) + _cell_pos(c).distance_to(chef["pos"]) * 0.1   # 金锅旁边的门（镜头不贴墙，看得清）
			if d < best_d:
				best_d = d
				chef["show_door"] = c
	fat_show += dt
	var here: Vector3 = chef["pos"]
	var dc: Vector2i = chef["show_door"]
	var door: Vector3 = _cell_pos(dc)
	var along: Vector3 = Vector3(0.0, 0.0, 1.0) if String(fat_doors[dc]) == "lr" else Vector3(1.0, 0.0, 0.0)
	var side: float = signf((here - door).dot(along)) if int(chef.get("show_leg", 0)) == 0 else float(chef.get("show_side", 1.0))
	var goal: Vector3 = here
	match int(chef.get("show_leg", 0)):
		0:
			chef["show_side"] = side if side != 0.0 else 1.0
			goal = door + along * float(chef["show_side"]) * 2.4
			if here.distance_to(goal) < 0.8:
				chef["show_leg"] = 1
		1:
			goal = door - along * float(chef["show_side"]) * 2.0
			if here.distance_to(goal) < 0.8:
				chef["show_leg"] = 2
		_:
			var fb: Dictionary = {}
			var fd: float = 99.0
			for b in bots:
				if int(b["team"]) == 1 and float(b["down"]) <= 0.0 and here.distance_to(b["pos"]) < fd:
					fd = here.distance_to(b["pos"])
					fb = b
			if not fb.is_empty():
				goal = fb["pos"]
				if fd < 3.0:
					atk_buf = 0.12
	var to: Vector3 = goal - here
	to.y = 0.0
	joy = Vector2(to.x, to.z).normalized() if to.length() > 0.3 else Vector2.ZERO


func _fat_door_fx(u: Dictionary) -> void:
	# 胖子挤进窄门：头上冒「卡住了！」，身子左右压扁抖动（_fat_size 里做）
	if fat_doors.is_empty():
		return
	var stuck: bool = _fat_n(u) >= FAT.DOOR_N and fat_doors.has(_pos_cell(u["pos"]))
	if stuck and float(u.get("fat_sq", 0.0)) <= 0.0:
		_pop((u["pos"] as Vector3) + Vector3(0.0, 2.4, 0.0), "卡住了！", Color(1.0, 0.55, 0.3), true)
		fat_stat["door"] += 1
	fat_stat["max"] = maxi(int(fat_stat["max"]), _fat_n(u))
	u["fat_sq"] = 1.0 if stuck else 0.0


func _atk_k(by_chef: bool) -> float:
	if not _c3():
		return 1.0
	if by_chef:
		return float(LV_DMG[lv]) * _cheese_k(chef) * _power_k()
	if not atk_src.is_empty():
		return float(LV_DMG[clampi(int(atk_src.get("lv", 1)), 1, LV_MAX)]) * _cheese_k(atk_src)
	return 1.0   # 炮塔不吃英雄等级


func _xp_hit(by_chef: bool, dmg: float) -> void:
	_xp_add(by_chef, dmg * 0.08)


func _xp_add(by_chef: bool, amt: float) -> void:
	if not _c3():
		return
	if by_chef:
		if lv >= LV_MAX:
			return
		xp += amt
		while lv < LV_MAX and xp >= float(LV_NEED[lv]):
			xp -= float(LV_NEED[lv])
			lv += 1
			_level_up()
	elif not atk_src.is_empty():
		_bot_xp(atk_src, amt)


func _bot_xp(b: Dictionary, amt: float) -> void:
	var blv: int = int(b.get("lv", 1))
	if blv >= LV_MAX:
		return
	var bx: float = float(b.get("xp", 0.0)) + amt
	while blv < LV_MAX and bx >= float(LV_NEED[blv]):
		bx -= float(LV_NEED[blv])
		blv += 1
	b["lv"] = blv
	b["xp"] = bx


func _level_up() -> void:
	if chef.is_empty():
		return
	chef["hp"] = minf(100.0, float(chef["hp"]) + 15.0)   # 升级回一点血
	_sfx("upgrade")
	# 照参考影片：头顶左上飘出淡青色的「Lv UP」
	var l := Label3D.new()
	l.text = "Lv UP"
	l.font = font
	l.font_size = 64
	l.pixel_size = 0.0085
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.modulate = Color(0.62, 0.92, 1.0)
	l.outline_size = 14
	l.outline_modulate = Color(0.04, 0.20, 0.46)
	l.render_priority = 3
	add_child(l)
	l.position = chef["pos"] + Vector3(-1.0, _hero_h() + 2.2, 0)
	l.scale = Vector3.ONE * 0.5
	var tw := create_tween()
	tw.tween_property(l, "scale", Vector3.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.55)
	tw.tween_property(l, "position:y", l.position.y + 0.8, 0.4)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.4).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(l, "outline_modulate:a", 0.0, 0.4).set_ease(Tween.EASE_IN)
	tw.tween_callback(l.queue_free)
	_wave_ring(chef["pos"], Color(1.0, 0.86, 0.30), 2.2)
	_fx_parts("spark", chef["pos"] + Vector3(0.0, 1.0, 0.0), 12, 6.0, 0.8, 0.3, 2.0, 180.0, 0.0)
	if demo:
		print("ZTEVENT levelup lv=", lv, " t=", int(clock))


func _unflash(lit: Array) -> void:
	for mi in lit:
		if is_instance_valid(mi):
			mi.material_overlay = mi.get_meta("jskin") if mi.has_meta("jskin") else null   # 果冻皮：闪白完还原


# ---------- rats

func _spawn_rat(at: Vector3, hp: float, speed: float) -> Dictionary:
	var holder := Node3D.new()
	add_child(holder)
	holder.position = at
	var turn := Node3D.new()
	holder.add_child(turn)
	var rat_f: String = "rat_enemy.glb" if ResourceLoader.exists(A + "rat_enemy.glb") else "rat.glb"
	if not art_legacy and not rat_static and ResourceLoader.exists(A + "rat.glb"):
		# 阶段 A：带骨骼的老鼠，有 walk / attack / die 动画（没有 idle）
		rat_f = "rat.glb"
	# 2026-12-09：用户用 TRELLIS.2 出的灰色四脚卡通鼠（sample 44），已绑骨骼并做了 idle/walk/attack/die（tools 见提交说明）；有它就用它
	var rat_v2: bool = _c3() and not rat_static and ResourceLoader.exists(A + RAT_V2)
	if rat_v2:
		rat_f = RAT_V2
	var c3_rat: bool = C3_NEW_RAT and not rat_v2 and _c3() and ResourceLoader.exists(A + "c3_rat.glb")
	var inst: Node3D
	if c3_rat:
		# 用户按目标图用 TRELLIS.2 生成的卡通老鼠（静态模型）：外面包一层节点，走路、扑咬、倒地动作由 _c3_rat_anims 做成动画
		rat_f = "c3_rat.glb"
		inst = Node3D.new()
		var body: Node3D = load(A + rat_f).instantiate()
		body.name = "body"
		var pivot := Node3D.new()
		pivot.name = "body_pivot"
		inst.add_child(pivot)
		pivot.add_child(body)
		turn.add_child(inst)
		# 模型原点在身体中心：按整体高度缩放到 1，再把脚底抬到地面
		var rb: Array = [AABB(), false]
		_tree_box(body, Transform3D.IDENTITY, rb)
		var rbox: AABB = rb[0]
		var rk: float = 1.0 / maxf(rbox.size.y, 0.001)
		body.scale = Vector3.ONE * rk
		body.position.y = -rbox.position.y * rk
		body.rotation_degrees.y = C3_RAT_YAW
		_polish_pbr(body, 0.82, 0.0, 0.70)
		inst.add_child(_c3_rat_anims())
		inst.scale = Vector3.ONE * C3_RAT_NEW_H
	else:
		inst = load(A + rat_f).instantiate()
		turn.add_child(inst)
	if c3_rat:
		pass
	elif rat_f == "rat_enemy.glb":
		_fit(inst, 0.50)
		inst.rotation_degrees.y = 180.0
		_polish_pbr(inst, 1.08, 0.04, 0.52)
	elif art_legacy:
		inst.scale = Vector3.ONE * RAT_SCALE
	elif rat_v2:
		_fit(inst, RAT_V2_H)
		_polish_pbr(inst, 1.22, 0.0, 0.70)
	else:
		_fit(inst, C3_RAT_H if _c3() else RAT_H)
		if _c3():
			_polish_pbr(inst, 1.22, 0.0, 0.62)
	var anim: AnimationPlayer = inst.find_child("AnimationPlayer", true, false)
	if anim != null:
		for an in anim.get_animation_list():
			anim.get_animation(an).loop_mode = Animation.LOOP_LINEAR if an == "walk" else Animation.LOOP_NONE
		if anim.has_animation("walk"):
			anim.play("walk")
	_contact_shadow(holder, 2.0 if _c3() else 1.5)
	if not art_legacy and anim != null:
		_ensure_idle(anim)
	holder.add_child(_disc(Color(1.0, 0.3, 0.25, 0.2), 0.64))
	holder.add_child(_ring(Color(1.0, 0.35, 0.3, 0.95), 0.7, 0.09))
	var rd: Dictionary = {"node": holder, "turn": turn, "inst": inst, "anim": anim, "pos": at, "hp": hp, "max": hp, "speed": speed, "dead": false,
		"push": Vector3.ZERO, "slow": 0.0, "bite": 0.0, "carry": 0, "full": inst.scale, "yaw": 0.0, "phase": randf() * TAU}
	rats.append(rd)
	return rd


func _rats(dt: float) -> void:
	flow_t -= dt
	if mode == "cheese" and flow_t <= 0.0:
		flow_t = 0.4
		_flow()
	if jelly != null:
		jelly.tick_dead(dt)   # 打死的老鼠离开列表后还要把弹飞演完
	for r in rats.duplicate():
		if r["dead"]:
			rats.erase(r)
			continue
		if jelly != null and jelly.frame(r, dt):
			continue   # 果冻：被打瘫了
		r["slow"] = maxf(0.0, float(r["slow"]) - dt)
		r["bite"] = maxf(0.0, float(r["bite"]) - dt)
		if evo != null and evo.tick(r, dt):
			continue
		var pos: Vector3 = r["pos"]
		var target: Vector3 = pos
		# 守卫战（照荒野乱斗的打怪逻辑，用户 2026-12-10 要求）：视野里有人（主厨或队友）就追上去咬人；
		# 看不到人就沿路去奶酪台，到了就停在台边一口一口持续啃，直到被打死，不再"碰到奶酪台扣 1 就消失"
		var foe: Dictionary = _rat_foe(r, pos) if mode == "guard" else (_cheese_rat_foe(r, pos) if mode == "cheese" and _c3() and not bots.is_empty() else {})
		var chew: bool = false
		if not foe.is_empty():
			target = foe["pos"]
			if pos.distance_to(target) < RAT_BITE_R - 0.25:
				target = pos
		elif mode == "guard" and td_path.size() >= 2:
			var wp_i: int = int(r.get("wp", 1))
			if wp_i >= td_path.size():
				chew = true
			else:
				target = td_path[wp_i]
				if pos.distance_to(target) < 0.45:
					r["wp"] = wp_i + 1
		elif mode == "cheese" and _c3() and not bots.is_empty():
			# 附近没有领先队的人：去叼地上的奶酪，没有就往场中间晃
			target = Vector3.ZERO
			var cd_best: float = 12.0
			for ch in cheeses:
				if not ch["fly"] and int(r["carry"]) < 2 and pos.distance_to(ch["pos"]) < cd_best:
					cd_best = pos.distance_to(ch["pos"])
					target = ch["pos"]
			if pos.distance_to(target) < 1.5 and target == Vector3.ZERO:
				target = pos
		else:
			var c: Vector2i = _pos_cell(pos)
			target = _cell_pos(_next_step(c))
			if mode == "cheese" and chef["down"] <= 0.0 and pos.distance_to(chef["pos"]) < 2.8:
				target = chef["pos"]
			if mode == "guard" and _rat_at_cheese(pos):
				chew = true
				target = pos
		if evo != null:
			var eg: Variant = evo.goal(r, pos)
			if eg != null:
				target = eg
				chew = false
		r["chew"] = chew
		var to: Vector3 = target - pos
		to.y = 0.0
		var speed: float = float(r["speed"]) * (0.45 if float(r["slow"]) > 0.0 else 1.0) * (jelly.spd_k(r) if jelly != null else 1.0)
		if evo != null:
			speed *= evo.speed_k(r)
		if to.length() > 0.05:
			pos += to.normalized() * minf(speed * dt, to.length())
			r["yaw"] = lerp_angle(r["yaw"], atan2(to.x, to.z), 1.0 - exp(-dt * 12.0))
		else:
			# 站定咬人或啃奶酪时，脸朝着咬的对象
			var face: Vector3 = (foe["pos"] as Vector3) if not foe.is_empty() else (_cheese_center() if chew else pos)
			var fd: Vector3 = face - pos
			if Vector2(fd.x, fd.z).length() > 0.05:
				r["yaw"] = lerp_angle(r["yaw"], atan2(fd.x, fd.z), 1.0 - exp(-dt * 12.0))
		# thrown back by a hit, the throw dying away quickly
		pos += r["push"] * dt
		r["push"] = r["push"].lerp(Vector3.ZERO, 1.0 - exp(-dt * 9.0))
		for o in rats:
			if not is_same(o, r) and not o["dead"]:
				var gap: Vector3 = pos - o["pos"]
				gap.y = 0.0
				if gap.length() < 1.05 and gap.length() > 0.001:
					pos += gap.normalized() * (1.05 - gap.length()) * 0.65
		# 强制分离老鼠与主角，杜绝模型重叠糊成一团
		var cg: Vector3 = pos - chef["pos"]
		cg.y = 0.0
		if cg.length() < 1.15 and cg.length() > 0.001:
			pos += cg.normalized() * (1.15 - cg.length()) * 0.85
		pos = _push_out(pos, 0.5)
		r["pos"] = pos
		var r_ph: float = td_anim_t * 16.5 + float(r.get("phase", 0.0))
		var r_hop: float = absf(sin(r_ph))
		var r_an: AnimationPlayer = r["anim"]
		if not art_legacy and r_an != null and r_an.has_animation("walk"):
			# 骨骼动画的老鼠：不叠加弹跳摇摆；按这一帧实际走过的距离决定走路还是站立，并让步频跟随速度
			var moved: float = Vector2(pos.x - float(r.get("px", pos.x)), pos.z - float(r.get("pz", pos.z))).length() / maxf(dt, 0.0001)
			r["px"] = pos.x
			r["pz"] = pos.z
			r["v_show"] = lerpf(float(r.get("v_show", moved)), moved, 1.0 - exp(-dt * 10.0))
			var r_cur: String = String(r_an.current_animation)
			if r_cur != "attack" and r_cur != "die":
				var r_want: String = "walk" if float(r["v_show"]) > 0.35 else "idle"
				if r_an.has_animation(r_want) and r_cur != r_want:
					r_an.play(r_want, 0.2)
				if r_want == "walk":
					var r_cycle: float = RAT_STRIDE * (r["inst"] as Node3D).scale.x / r_an.get_animation("walk").length
					r_an.speed_scale = clampf(float(r["v_show"]) / maxf(0.01, r_cycle), 0.4, 3.2)
				else:
					r_an.speed_scale = 1.0
			else:
				r_an.speed_scale = 1.0
			r["node"].position = pos
			r["turn"].rotation = Vector3(0.0, r["yaw"], 0.0)
			r["turn"].scale = jelly.body_scale(r, dt) if jelly != null else Vector3.ONE
		else:
			r["node"].position = pos + Vector3(0.0, r_hop * 0.13, 0.0)
			r["turn"].rotation = Vector3(0.10 + cos(r_ph) * 0.09, r["yaw"], sin(r_ph) * 0.22)
			r["turn"].scale = Vector3(1.0 - r_hop * 0.07, 1.0 + r_hop * 0.11, 1.0 + sin(r_ph) * 0.09)
		if mode == "guard":
			if not foe.is_empty() and float(r["bite"]) <= 0.0 and pos.distance_to(foe["pos"]) < RAT_BITE_R:
				# 咬人：每 0.9 秒一口
				r["bite"] = RAT_BITE_CD
				var push_d: Vector3 = (foe["pos"] as Vector3) - pos
				push_d.y = 0.0
				if String(foe["kind"]) == "chef":
					_chef_hurt(RAT_BITE_DMG)
				else:
					_bot_hurt(foe["ref"], RAT_BITE_DMG * BOT_HP / 100.0, push_d.normalized() * 1.5, false)
				_rat_bite_anim(r)
			elif chew and evo != null and evo.chew(r, pos):
				pass
			elif chew and float(r["bite"]) <= 0.0:
				# 啃奶酪台：每秒一口，每口扣 1，老鼠不消失，一直啃到被打死
				r["bite"] = RAT_CHEW_CD
				lives -= 1
				shake = maxf(shake, 0.06)
				_pop(pos + Vector3(0, 0.6, 0), "-1", Color(1.0, 0.35, 0.3), false)
				if _c3():
					_fx_parts("crumb", _cheese_center().lerp(pos, 0.35) + Vector3(0, 0.6, 0), 3, 3.0, 0.35, 0.4, -12.0, 60.0, 0.1)
				_rat_bite_anim(r)
			if evo != null and r.has("evo"):
				evo.act(r, pos, dt)
		else:
			if not foe.is_empty():
				# 3v3 奶酪争霸：咬领先队的人（主厨或人机），每 0.9 秒一口
				if float(r["bite"]) <= 0.0 and pos.distance_to(foe["pos"]) < RAT_BITE_R:
					r["bite"] = 0.9
					var pd: Vector3 = (foe["pos"] as Vector3) - pos
					pd.y = 0.0
					if String(foe["kind"]) == "chef":
						_chef_hurt(9.0)
					else:
						var src0: Dictionary = atk_src
						atk_src = {"name": "老鼠"}
						_bot_hurt(foe["ref"], 9.0 * BOT_HP / 100.0, pd.normalized() * 1.5, false)
						atk_src = src0
					_rat_bite_anim(r)
			elif bots.is_empty() and chef["down"] <= 0.0 and float(chef["safe"]) <= 0.0 and float(r["bite"]) <= 0.0 and pos.distance_to(chef["pos"]) < 1.7:
				r["bite"] = 0.9
				_chef_hurt(9.0)
				var an: AnimationPlayer = r["anim"]
				if an != null and an.has_animation("attack"):
					an.play("attack", 0.05)
					an.queue("walk")
			for ch in cheeses.duplicate():
				if not ch["fly"] and int(r["carry"]) < 2 and ch["pos"].distance_to(pos) < 0.9:
					ch["node"].queue_free()
					cheeses.erase(ch)
					r["carry"] = int(r["carry"]) + 1
					var badge := Node3D.new()
					badge.position.y = 2.4
					r["node"].add_child(badge)
					_cheese_mesh(badge, 0.5)


const RAT_SIGHT: float = 4.5      # 老鼠看到人的距离（进了这个距离就改去咬人）
const RAT_LEASH: float = 7.0      # 已经在追的人跑出这个距离才放弃，回去啃奶酪
const RAT_BITE_R: float = 1.6
const RAT_BITE_CD: float = 0.9
const RAT_BITE_DMG: float = 7.0   # 咬主厨一口 7（满血 100）；咬队友按血量比例换算
const RAT_CHEW_CD: float = 1.5    # 啃奶酪台每 1.5 秒一口，每口扣 1（1 秒一口时大师档演示必输，比改前难太多）


func _rat_foe(r: Dictionary, pos: Vector3) -> Dictionary:
	# 守卫战老鼠的目标：视野内最近的人（主厨或我方人机）；已经在追的放宽到 RAT_LEASH
	if evo != null and evo.no_foe(r):
		r["aggro"] = false
		return {}
	var reach: float = RAT_LEASH if bool(r.get("aggro", false)) else RAT_SIGHT
	var best: Dictionary = {}
	var best_d: float = reach
	if not chef.is_empty() and float(chef["down"]) <= 0.0 and float(chef.get("safe", 0.0)) <= 0.0 and not _hid(chef):
		var d: float = pos.distance_to(chef["pos"])
		if d < best_d:
			best_d = d
			best = {"kind": "chef", "ref": chef, "pos": chef["pos"]}
	for b in bots:
		if int(b["team"]) == 0 and float(b["down"]) <= 0.0 and float(b.get("safe", 0.0)) <= 0.0 and not _hid(b):
			var d2: float = pos.distance_to(b["pos"])
			if d2 < best_d:
				best_d = d2
				best = {"kind": "bot", "ref": b, "pos": b["pos"]}
	r["aggro"] = not best.is_empty()
	return best


func _cheese_center() -> Vector3:
	if goals.is_empty():
		return Vector3.ZERO
	var c := Vector3.ZERO
	for g in goals:
		c += _cell_pos(g)
	return c / float(goals.size())


func _rat_at_cheese(pos: Vector3) -> bool:
	# 到了奶酪台的格子里，或者已经贴着奶酪台（被别的老鼠挤在外圈也算）
	if goals.has(_pos_cell(pos)):
		return true
	for g in goals:
		if pos.distance_to(_cell_pos(g)) < CELL * 1.05:
			return true
	return false


func _rat_bite_anim(r: Dictionary) -> void:
	var an: AnimationPlayer = r["anim"]
	if an != null and an.has_animation("attack"):
		an.play("attack", 0.05)
		an.queue("idle" if an.has_animation("idle") else "walk")


func _ensure_idle(anim: AnimationPlayer) -> void:
	# 老鼠模型没有 idle。这里用 walk 一个周期内各骨骼姿态的平均值生成站立姿势（左右脚相位相反，平均后接近直立），
	# 做成一个循环动画加进同一个动画库。只生成一次，同一模型的所有实例共用
	if anim.has_animation("idle") or not anim.has_animation("walk"):
		return
	var walk: Animation = anim.get_animation("walk")
	var idle := Animation.new()
	idle.length = 1.2
	idle.loop_mode = Animation.LOOP_LINEAR
	var n: int = 12
	for ti in walk.get_track_count():
		var tt: int = walk.track_get_type(ti)
		if tt != Animation.TYPE_ROTATION_3D and tt != Animation.TYPE_POSITION_3D and tt != Animation.TYPE_SCALE_3D:
			continue
		var ni: int = idle.add_track(tt)
		idle.track_set_path(ni, walk.track_get_path(ti))
		if tt == Animation.TYPE_ROTATION_3D:
			var first: Quaternion = walk.rotation_track_interpolate(ti, 0.0)
			var acc := Vector4.ZERO
			for k in n:
				var q: Quaternion = walk.rotation_track_interpolate(ti, walk.length * float(k) / float(n))
				if q.dot(first) < 0.0:
					q = -q
				acc += Vector4(q.x, q.y, q.z, q.w)
			var mean := Quaternion(acc.x, acc.y, acc.z, acc.w).normalized()
			idle.rotation_track_insert_key(ni, 0.0, mean)
			idle.rotation_track_insert_key(ni, idle.length, mean)
		elif tt == Animation.TYPE_POSITION_3D:
			var sum := Vector3.ZERO
			for k in n:
				sum += walk.position_track_interpolate(ti, walk.length * float(k) / float(n))
			idle.position_track_insert_key(ni, 0.0, sum / float(n))
			idle.position_track_insert_key(ni, idle.length, sum / float(n))
		else:
			var s0: Vector3 = walk.scale_track_interpolate(ti, 0.0)
			idle.scale_track_insert_key(ni, 0.0, s0)
			idle.scale_track_insert_key(ni, idle.length, s0)
	var lib: AnimationLibrary = anim.get_animation_library(anim.get_animation_library_list()[0])
	if lib != null and not lib.has_animation("idle"):
		lib.add_animation("idle", idle)


func _chef_hurt(dmg: float) -> void:
	if stew != null and stew.is_dump(chef):
		return
	if _c3() and not atk_src.is_empty():
		dmg *= float(LV_DMG[clampi(int(atk_src.get("lv", 1)), 1, LV_MAX)]) * _cheese_k(atk_src)
	if brew != null:
		dmg *= brew.hurt_k(0)   # 大锅换规则：当前这道菜的伤害倍数
		if not atk_src.is_empty() and brew.knock() > 1.0:
			var kd: Vector3 = (chef["pos"] as Vector3) - (atk_src["pos"] as Vector3)
			kd.y = 0.0
			if kd.length() > 0.01:
				chef["push"] = (chef.get("push", Vector3.ZERO) as Vector3) + kd.normalized() * 6.0 * (brew.knock() - 1.0)
	dmg /= _cheese_k(chef) * _power_k()   # 奶酪多、英雄等级高，血量也高：同样一下扣得少
	if jelly != null:
		dmg *= jelly.dmg_k(chef)
	chef["hp"] = float(chef["hp"]) - dmg
	chef["calm"] = 0.0
	if jelly != null and dmg >= 1.0:
		var jp: Vector3 = (chef["pos"] as Vector3) - (atk_src["pos"] as Vector3) if not atk_src.is_empty() and atk_src.has("pos") else Vector3.ZERO
		jelly.hit(chef, dmg, jp, false, float(chef["hp"]) <= 0.0)
	var h_an: AnimationPlayer = chef.get("anim")
	if h_an != null and h_an.has_animation("hit") and chef["state"] != "attack" and dmg >= 1.0 and not (jelly != null and jelly.flopping(chef)):
		# 整局实测：受击动作占了主厨四分之一的时间，而且边跑边播受击动作时脚完全不动地滑。
		# 改成：站着挨打才播受击动作（截短到 0.32 秒），跑动中挨打不打断跑步，只保留闪白、数字和震屏
		if not _c3():
			chef["hit_t"] = h_an.get_animation("hit").length
		elif (chef["vel"] as Vector3).length() < 1.5:
			chef["hit_t"] = minf(0.32, h_an.get_animation("hit").length)
	shake = maxf(shake, 0.18)
	_pop(chef["pos"] + Vector3(0, 1.6, 0), "-" + str(int(dmg)), Color(1.0, 0.4, 0.35), false)
	if stew != null:
		stew.hurt(chef, dmg)
		if float(chef["hp"]) <= 0.0:
			stew.zero(chef)
			return
	if float(chef["hp"]) > 0.0 and dmg >= 1.0:
		# 老鼠咬人时 atk_src 只有名字没有位置（{"name": "老鼠"}），以前这里会报错把后面的倒地逻辑跳过
		var sp_dir: Vector3 = (chef["pos"] as Vector3) - (atk_src["pos"] as Vector3) if atk_src.has("pos") else Vector3.ZERO
		_fat_spit(chef, sp_dir)
	if float(chef["hp"]) <= 0.0:
		chef["down"] = 3.0
		me_d += 1
		if brew != null:
			brew.ko(chef)
		if not atk_src.is_empty():
			atk_src["k"] = int(atk_src.get("k", 0)) + 1
			_bot_flair(atk_src)
		var die_an: AnimationPlayer = chef["anim"]
		if jelly != null and jelly.flopping(chef):
			pass   # 果冻：弹飞瘫在地上代替倒地动作
		elif not art_legacy and die_an != null and die_an.has_animation("die"):
			# 倒地动画约 1.9 秒，这里放快到 1.1 秒内播完，之后 _chef() 再把角色隐藏
			die_an.speed_scale = die_an.get_animation("die").length / 1.05
			die_an.play("die", 0.05)
		else:
			chef["node"].visible = false
		_burst(chef["pos"] + Vector3(0, 0.8, 0), Color(1, 1, 1), 20, 6.0)
		if jelly != null and jelly.pud_on():
			jelly.pud_ko(chef)   # 足球：不回出生点，原地变布丁，狂点屏幕复活
		if mode == "cheese":
			# 单人：掉一半；3v3：照荒野乱斗，掉自己身上带的全部（加成也跟着没了）
			var lose: int = int(ceil(float(held) * 0.5)) if bots.is_empty() else mini(held, int(chef.get("carry", 0)))
			chef["carry"] = 0
			held -= lose
			for i in lose:
				_drop_cheese(chef["pos"], chef["pos"] + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2)))
			_say("被放倒了，掉了 %d 块奶酪，3 秒后回场" % lose)


# ---------- guard: waves, pads, turrets

func _waves(dt: float) -> void:
	if to_spawn > 0:
		spawn_t -= dt
		if spawn_t <= 0.0:
			spawn_t = maxf(0.45, 1.1 - 0.08 * float(wave))
			var gd: Dictionary = _gd(diff)
			var hp_k: float = float(gd["hp"]) if big_map else 1.0
			var sp_k: float = float(gd["spd"]) if big_map else 1.0
			# 大地图：每个开着的鼠洞同时各出一只（难度越高洞越多，鼠潮越密）；小地图照旧随机一个洞
			var from: Array = spawns.duplicate() if big_map else [spawns[randi() % spawns.size()]]
			if big_map:
				spawn_t *= 1.25
			for s in from:
				if to_spawn <= 0:
					break
				to_spawn -= 1
				var nr: Dictionary = _spawn_rat(_cell_pos(s) + Vector3(randf_range(-0.3, 0.3), 0, randf_range(-0.3, 0.3)), (52.0 + 16.0 * float(wave) + 10.0 * float(stage)) * hp_k, (2.3 + 0.12 * float(wave)) * sp_k)
				if evo != null:
					evo.assign(nr)
	elif rats.is_empty():
		if wave >= waves_n:
			_finish(true)
			return
		gap_t -= dt
		if gap_t <= 0.0:
			wave += 1
			to_spawn = 5 + wave * 2 + stage
			if big_map:
				# 每个洞每波出的数量和原来一个洞差不多，洞多了总数跟着涨
				to_spawn = (4 + wave * 2 + stage / 2) * spawns.size()
				if wave > 1:
					_say("第 %d 波来了！" % wave)
			spawn_t = 0.3
			gap_t = 4.0
			if evo != null:
				evo.on_wave(wave, to_spawn)
			if wave > 1:
				gold += 30
			pass
	if lives <= 0:
		_finish(false)


func _pad_check() -> void:
	build_pad = -1
	up_pad = -1
	for i in pads.size():
		var p: Dictionary = pads[i]
		if p["tower"] == null and p["pos"].distance_to(chef["pos"]) < 2.3:
			build_pad = i
		elif big_map and p["tower"] != null and int(p["tower"].get("lv", 1)) < TOWER_LV_MAX and p["pos"].distance_to(chef["pos"]) < 2.3:
			up_pad = i
	build_row.visible = build_pad != -1 and not demo
	if up_btn != null:
		up_btn.visible = up_pad != -1 and build_pad == -1 and not demo
		if up_btn.visible:
			var t: Dictionary = pads[up_pad]["tower"]
			up_lab.text = "Lv%d  %d" % [int(t.get("lv", 1)) + 1, _up_cost(t)]
			up_btn.modulate = Color(1, 1, 1) if gold >= _up_cost(t) else Color(0.6, 0.6, 0.65)


func _up_cost(t: Dictionary) -> int:
	return 80 * int(t.get("lv", 1))


func _upgrade_tower() -> void:
	# 炮塔升级（守卫战大地图）：最多 3 级，每级伤害 +60%、出手快 15%、射程 +0.6 米，模型放大一点并亮一圈金光
	if up_pad < 0 or up_pad >= pads.size() or pads[up_pad]["tower"] == null:
		return
	var p: Dictionary = pads[up_pad]
	var t: Dictionary = p["tower"]
	var cost: int = _up_cost(t)
	if gold < cost:
		_say("奶酪币不够，打老鼠能赚")
		return
	gold -= cost
	t["lv"] = int(t.get("lv", 1)) + 1
	t["reach"] = float(t["reach"]) + 0.6
	var inst: Node3D = t["inst"]
	var full: Vector3 = inst.scale * 1.10
	inst.scale = full * 0.8
	var tw := inst.create_tween()
	tw.tween_property(inst, "scale", full, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	(p["node"] as Node3D).add_child(_ring(Color(1.0, 0.85, 0.22, 0.95), 0.95 + 0.12 * float(t["lv"]), 0.10))
	_sfx("upgrade")
	_wave_ring(p["pos"], Color(1.0, 0.86, 0.30), 2.4)
	_pop(p["pos"] + Vector3(0, 2.4, 0), "炮塔 Lv%d" % int(t["lv"]), Color(1.0, 0.86, 0.22), true)
	if demo:
		print("ZTEVENT upgrade ", t["kind"], " lv=", t["lv"], " t=", int(clock))


func _turret_model(kind: String) -> Node3D:
	# 阶段 A：加载正式炮塔模型。文件不存在、或选了 --turrets=toy / --art=legacy 时，退回原来的代码模型
	var file: String = ""
	if not art_legacy and turret_set != "toy":
		if kind == "meat":
			file = "meat_a.glb"   # 肉丸投石机只有这一个模型（两套炮塔共用）
		elif turret_set == "steam":
			file = "chili_a.glb" if kind == "chili" else "honey_a.glb"
		else:
			file = "turret_chili.glb" if kind == "chili" else "turret_honey.glb"
	var ps: PackedScene = _scene(file) if file != "" else null
	if ps == null:
		return _make_toy_chili() if kind == "chili" else _make_toy_honey()
	var holder := Node3D.new()
	holder.set_meta("zt_glb", true)
	var m: Node3D = ps.instantiate()
	holder.add_child(m)
	# 这些模型内部节点自带缩放和位移，不能用 _fit（它只看网格自身的包围盒）；这里按整棵节点树的包围盒定高并贴地
	var acc: Array = [AABB(), false]
	_tree_box(m, Transform3D.IDENTITY, acc)
	var box: AABB = acc[0]
	if bool(acc[1]) and box.size.y > 0.001:
		var k: float = TURRET_H / box.size.y
		var c: Vector3 = box.get_center()
		m.scale = Vector3.ONE * k
		m.position = Vector3(-c.x * k, -box.position.y * k, -c.z * k)
	m.rotation_degrees.y = float(TURRET_YAW.get(file, 0.0))
	# 这些模型的材质金属度很高，战斗场景没有环境反射，不处理会渲染成黑色；与主角、老鼠等用的是同一个处理函数
	_polish_pbr(m, 1.0 if turret_set == "steam" else 1.3, 0.08, 0.50)
	return holder


func _tree_box(n: Node3D, xf: Transform3D, acc: Array) -> void:
	var here: Transform3D = xf * n.transform
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		var b: AABB = here * (n as MeshInstance3D).mesh.get_aabb()
		acc[0] = (acc[0] as AABB).merge(b) if bool(acc[1]) else b
		acc[1] = true
	for ch in n.get_children():
		if ch is Node3D:
			_tree_box(ch, here, acc)


func _build(kind: String) -> void:
	if build_pad < 0 or build_pad >= pads.size():
		return
	var cost: int = int((TOWER_KINDS[kind] as Dictionary)["cost"])
	if gold < cost:
		_say("奶酪币不够，打老鼠和木箱能赚")
		return
	var p: Dictionary = pads[build_pad]
	if p["tower"] != null:
		return
	gold -= cost
	var node: Node3D = p["node"]
	var tlv: int = int(wk_lv.get(kind, 1))
	var inst := Node3D.new()
	node.add_child(inst)
	var raw_t: Node3D = _turret_model(kind)
	if raw_t.has_meta("zt_glb"):
		_contact_shadow(node, 2.5)
	if raw_t.has_meta("zt_glb"):
		raw_t.scale = Vector3.ONE * (1.12 if tlv >= 5 else 1.0)
	else:
		raw_t.scale = Vector3.ONE * (0.82 if tlv >= 5 else 0.72)
	inst.add_child(raw_t)
	if tlv >= 5:
		node.add_child(_ring(Color(1.0, 0.85, 0.22, 0.95), 0.95, 0.10))
	var full: Vector3 = inst.scale
	inst.scale = full * 0.2
	var tw := inst.create_tween()
	tw.tween_property(inst, "scale", full, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var reach: float = float((TOWER_KINDS[kind] as Dictionary)["reach"])
	var vis_r: float = float((TOWER_KINDS[kind] as Dictionary)["vis"])
	node.add_child(_disc(Color(1, 1, 1, 0.24), vis_r))
	node.add_child(_ring(Color(1, 1, 1, 0.85), vis_r, 0.08))
	p["tower"] = {"kind": kind, "cd": 0.3, "reach": reach, "inst": inst}
	_sfx("upgrade")
	_wave_ring(p["pos"], Color(1, 1, 1), 2.0)
	if demo:
		print("ZTEVENT build ", kind, " frame=", Engine.get_process_frames())


func _tower_k(t: Dictionary) -> float:
	return 1.0 + 0.6 * float(int(t.get("lv", 1)) - 1)


func _towers(dt: float) -> void:
	for p in pads:
		if p["tower"] == null:
			continue
		var t: Dictionary = p["tower"]
		var kind: String = String(t["kind"])
		var info: Dictionary = TOWER_KINDS.get(kind, TOWER_KINDS["chili"])
		if float(t.get("stun", 0.0)) > 0.0:
			# 被钳子鼠咬坏：停转几秒
			t["stun"] = float(t["stun"]) - dt
			continue
		t["cd"] = float(t["cd"]) - dt
		if float(t["cd"]) > 0.0:
			continue
		var target: Dictionary = {}
		var best: float = float(t["reach"])
		for r in rats:
			if r["dead"] or bool(r.get("under", false)):
				continue
			var d: float = (r["pos"] as Vector3).distance_to(p["pos"])
			# 蜂蜜罐优先挑还没被粘住的老鼠；肉丸投石机优先砸跑得最远（离奶酪台最近）的那只，这里用"离塔最远但在射程内"近似
			if kind == "honey" and float(r["slow"]) > 0.2:
				d += 3.0
			if kind == "meat":
				d = float(t["reach"]) - d
			if d < best and (r["pos"] as Vector3).distance_to(p["pos"]) < float(t["reach"]):
				best = d
				target = r
		if target.is_empty():
			continue
		t["cd"] = float(info["cd"]) * pow(0.85, float(int(t.get("lv", 1)) - 1))
		var inst: Node3D = t["inst"]
		inst.look_at(Vector3(target["pos"].x, inst.global_position.y, target["pos"].z), Vector3.UP, true)
		if kind == "chili":
			_tower_flame(p, t, info, target)
		elif kind == "honey":
			_tower_lob(p, t, info, target, "honey")
		else:
			_tower_lob(p, t, info, target, "meat")
		# 出手时塔身一缩一弹（投石机往后仰再甩回来）
		if jelly != null:
			jelly.jiggle(inst, 5.0 if kind == "meat" else 3.2)   # 果冻：开炮时炮台 Q 弹几下（代替下面的一缩一弹）
			continue
		var base_s: Vector3 = t.get("base_s", inst.scale)
		t["base_s"] = base_s
		var tw := inst.create_tween()
		if kind == "meat":
			tw.tween_property(inst, "scale", Vector3(base_s.x * 1.06, base_s.y * 0.86, base_s.z * 1.06), 0.10)
			tw.tween_property(inst, "scale", Vector3(base_s.x * 0.96, base_s.y * 1.10, base_s.z * 0.96), 0.08)
			tw.tween_property(inst, "scale", base_s, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		else:
			tw.tween_property(inst, "scale", Vector3(base_s.x * 1.04, base_s.y * 0.92, base_s.z * 1.04), 0.05)
			tw.tween_property(inst, "scale", base_s, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _tower_flame(p: Dictionary, t: Dictionary, info: Dictionary, target: Dictionary) -> void:
	# 辣椒塔：朝目标方向喷一道扇形火焰，扇形里的老鼠都挨烧并着火（着火期间每 0.5 秒掉一次血，身上冒火苗）
	var from: Vector3 = (p["pos"] as Vector3) + Vector3(0, 0.8, 0)
	var dir: Vector3 = (target["pos"] as Vector3) - (p["pos"] as Vector3)
	dir.y = 0.0
	dir = dir.normalized() if dir.length() > 0.01 else Vector3(1, 0, 0)
	var reach: float = float(t["reach"])
	var k: float = _tower_k(t)
	var hit: int = 0
	for r in rats:
		if r["dead"]:
			continue
		var v: Vector3 = (r["pos"] as Vector3) - (p["pos"] as Vector3)
		v.y = 0.0
		if v.length() < reach + 0.4 and (v.length() < 0.8 or v.normalized().dot(dir) > cos(float(info["cone"]))):
			r["burn"] = float(info["burn"])
			r["burn_dps"] = maxf(float(r.get("burn_dps", 0.0)), float(info["burn_dps"]) * k)
			hit_tag = "tower aoe fire"
			_hurt(r, float(info["dmg"]) * k, dir * 1.2, false)
			hit_tag = ""
			hit += 1
	_fx_jet("flame", from + dir * 0.5, dir, reach, 0.95, float(info["cone"]) * 0.7)
	# 地上同时闪一下橙色扇形，和主厨普攻的范围提示同一种表现，让人看清喷火覆盖哪里
	_ground_fx(p["pos"], atan2(dir.x, dir.z), reach, float(info["cone"]), Color(1.0, 0.45, 0.10, 0.30), 0.30)
	_sfx("swing")
	if demo and hit > 0:
		print("ZTTOWER chili hit=", hit, " t=", snappedf(clock, 0.1))


func _fx_jet(n: String, at: Vector3, dir: Vector3, length: float, size: float, half_ang: float) -> void:
	# 朝一个方向喷出的贴图粒子（喷火用）：和 _fx_parts 同一套贴图和淡出，只是方向是水平的
	var ps := CPUParticles3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(size, size)
	var m: StandardMaterial3D = _fx_mat(Color(1, 1, 1, 1), false)
	m.albedo_texture = _fx_tex(n)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.vertex_color_use_as_albedo = true
	qm.material = m
	ps.mesh = qm
	ps.amount = 34
	ps.lifetime = 0.42
	ps.one_shot = true
	ps.explosiveness = 0.55
	ps.direction = dir
	ps.spread = rad_to_deg(half_ang)
	ps.gravity = Vector3(0, 1.5, 0)
	ps.initial_velocity_min = length / 0.42 * 0.75
	ps.initial_velocity_max = length / 0.42
	ps.damping_min = 2.0
	ps.damping_max = 4.0
	ps.angle_min = -40.0
	ps.angle_max = 40.0
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.6, Color(1, 1, 1, 0.9))
	ps.color_ramp = g
	var cv := Curve.new()
	cv.add_point(Vector2(0.0, 0.35))
	cv.add_point(Vector2(0.4, 1.0))
	cv.add_point(Vector2(1.0, 1.6))
	ps.scale_amount_curve = cv
	add_child(ps)
	ps.position = at
	ps.emitting = true
	var tw := create_tween()
	tw.tween_interval(0.9)
	tw.tween_callback(ps.queue_free)


func _tower_lob(p: Dictionary, t: Dictionary, info: Dictionary, target: Dictionary, kind: String) -> void:
	# 蜂蜜罐、肉丸投石机：高抛弹，落点按目标当前位置往前提前一点（老鼠在走）
	var to: Vector3 = target["pos"]
	var flight: float = 0.75 if kind == "honey" else 0.95
	var lead: Vector3 = Vector3.ZERO
	if target.has("last_pos"):
		lead = ((target["pos"] as Vector3) - (target["last_pos"] as Vector3)) * 30.0 * flight * 0.6
	to += Vector3(lead.x, 0.0, lead.z)
	to.y = 0.0
	var node := Node3D.new()
	add_child(node)
	var file: String = "res://assets/zt/fx/meatball.glb" if kind == "meat" else "res://assets/zt/fx/honey_glob.glb"
	if ResourceLoader.exists(file):
		var m: Node3D = load(file).instantiate()
		node.add_child(m)
		_fit(m, 0.6 if kind == "meat" else 0.5)
	else:
		# 没有正式模型时的临时弹体（缺图清单里有 meatball.glb / honey_glob.glb）
		var s := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.32 if kind == "meat" else 0.26
		sm.height = sm.radius * 2.0
		s.mesh = sm
		s.material_override = _mat(Color(0.55, 0.27, 0.16) if kind == "meat" else Color(1.0, 0.72, 0.12), 0.25)
		node.add_child(s)
	var col: Color = Color(1.0, 0.75, 0.15) if kind == "honey" else Color(0.85, 0.45, 0.25)
	var from: Vector3 = (p["pos"] as Vector3) + Vector3(0, 1.6, 0)
	node.position = from
	shots.append({"node": node, "lob": true, "kind": kind, "from": from, "to": to, "t": 0.0, "dur": flight,
		"apex": 3.2 if kind == "honey" else 4.6, "col": col, "mult": _tower_k(t), "info": info})
	if kind == "meat":
		_sfx_k("impactWood_heavy", -12.0)
	else:
		_sfx_k("impactSoft_medium", -14.0)


func _lob_land(s: Dictionary) -> void:
	if String(s.get("kind", "")) == "hero":
		_hero_lob_land(s)
		return
	var at: Vector3 = s["to"]
	var info: Dictionary = s["info"]
	var k: float = float(s["mult"])
	if s["kind"] == "honey":
		# 蜂蜜团落地：砸一下，然后留下一滩蜂蜜
		var pr: float = float(info["pool_r"])
		for r in rats:
			if not r["dead"] and (r["pos"] as Vector3).distance_to(at) < pr:
				r["slow"] = maxf(float(r["slow"]), 0.6)
				hit_tag = "tower aoe"
				_hurt(r, float(info["dmg"]) * k, Vector3.ZERO, false)
				hit_tag = ""
		_honey_pool(at, pr, float(info["pool_t"]), float(info["pool_dps"]) * k)
		_sfx_k("impactSoft_heavy", -10.0)
	else:
		# 肉丸落地：范围爆炸，中心伤害最高、边缘一半，把老鼠往外震开
		var br: float = float(info["blast_r"])
		var hit: int = 0
		for r in rats:
			if r["dead"]:
				continue
			var v: Vector3 = (r["pos"] as Vector3) - at
			v.y = 0.0
			if v.length() < br:
				var f: float = lerpf(1.0, 0.5, v.length() / br)
				var away: Vector3 = v.normalized() if v.length() > 0.05 else Vector3(1, 0, 0)
				hit_tag = "tower aoe blunt"
				_hurt(r, float(info["dmg"]) * k * f, away * float(info["push"]), false)
				hit_tag = ""
				hit += 1
		_fx_parts("smoke", at + Vector3(0, 0.4, 0), 14, 4.5, 2.2, 0.9, 1.2, 85.0, br * 0.5)
		_fx_parts("crumb", at + Vector3(0, 0.5, 0), 16, 8.0, 0.55, 0.8, -14.0, 70.0, 0.3)
		_fx_parts("spark", at + Vector3(0, 0.6, 0), 12, 9.0, 0.6, 0.35, -4.0, 80.0, 0.2)
		_hit_star(at + Vector3(0, 0.6, 0), 3.2)
		_kglow("light_03", at + Vector3(0, 0.08, 0), br * 2.0, Color(1.0, 0.62, 0.25, 0.9), 0.45, true, 1.5)
		var sc: MeshInstance3D = _kglow("scorch_01", at + Vector3(0, 0.05, 0), br * 1.8, Color(1, 1, 1, 1), 0.0, true)
		if sc != null:
			# 地上留一块焦痕：普通混合（不是发光）染成深褐色，1.6 秒淡掉
			var scm: StandardMaterial3D = sc.material_override
			scm.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
			scm.albedo_color = Color(0.22, 0.11, 0.05, 0.8)
			var stw := sc.create_tween()
			stw.tween_interval(0.9)
			stw.tween_property(scm, "albedo_color:a", 0.0, 0.7)
			stw.tween_callback(sc.queue_free)
		_wave_ring(at, Color(1.0, 0.62, 0.30), br)
		shake = maxf(shake, 0.10)
		_sfx("boom")
		if demo:
			print("ZTTOWER meat hit=", hit, " t=", snappedf(clock, 0.1))


func _honey_pool(at: Vector3, radius: float, life: float, dps: float) -> void:
	# 地上的一滩蜂蜜：有正式贴图 assets/zt/fx/fx_honey_pool.png 就用它，没有暂时用 Kenney 的烟团贴图染成蜂蜜色
	var mi: MeshInstance3D
	var own: String = "res://assets/zt/fx/fx_honey_pool.png"
	if ResourceLoader.exists(own):
		mi = MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(radius * 2.3, radius * 2.3)
		qm.orientation = PlaneMesh.FACE_Y
		mi.mesh = qm
		var m: StandardMaterial3D = _fx_mat(Color(1, 1, 1, 1), false)
		m.albedo_texture = load(own)
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		mi.position = at + Vector3(0, 0.04, 0)
	else:
		# 临时：Kenney 烟团贴图按普通混合（不是发光叠加）染成深蜂蜜色，看起来像一滩不规则的糖浆；外圈加一道琥珀色亮边
		var tex_p: String = "res://assets/zt/fx/kp/smoke_07.png"
		if not ResourceLoader.exists(tex_p):
			return
		mi = MeshInstance3D.new()
		var qm2 := QuadMesh.new()
		qm2.size = Vector2(radius * 2.5, radius * 2.5)
		qm2.orientation = PlaneMesh.FACE_Y
		mi.mesh = qm2
		var m2: StandardMaterial3D = _fx_mat(Color(0.95, 0.58, 0.04, 1.0), false)
		m2.albedo_texture = load(tex_p)
		mi.material_override = m2
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		mi.position = at + Vector3(0, 0.04, 0)
		var rim: MeshInstance3D = _kglow("circle_03", Vector3(0, 0.02, 0), radius * 2.2, Color(1.0, 0.80, 0.25, 0.55), 0.0, true)
		if rim != null:
			rim.get_parent().remove_child(rim)
			mi.add_child(rim)
	if mi == null:
		return
	mi.rotation.y = randf() * TAU
	mi.scale = Vector3.ONE * 0.3
	var tw := mi.create_tween()
	tw.tween_property(mi, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	pools.append({"node": mi, "pos": at, "r": radius, "t": life, "dps": dps, "tick": 0.0})


func _pools(dt: float) -> void:
	for pl in pools.duplicate():
		pl["t"] = float(pl["t"]) - dt
		var node: MeshInstance3D = pl["node"]
		if float(pl["t"]) <= 0.0:
			pools.erase(pl)
			if is_instance_valid(node):
				var tw := node.create_tween()
				tw.tween_property(node, "scale", Vector3.ONE * 0.2, 0.3)
				tw.tween_callback(node.queue_free)
			continue
		pl["tick"] = float(pl["tick"]) - dt
		var tick: bool = float(pl["tick"]) <= 0.0
		if tick:
			pl["tick"] = 0.5
		for r in rats:
			if not r["dead"] and (r["pos"] as Vector3).distance_to(pl["pos"]) < float(pl["r"]):
				r["slow"] = maxf(float(r["slow"]), 0.3)
				if tick:
					hit_tag = "tower"
					_hurt(r, float(pl["dps"]) * 0.5, Vector3.ZERO, false, true)
					hit_tag = ""


func _burns(dt: float) -> void:
	# 着火的老鼠：每 0.5 秒掉一次血，身上冒火苗
	for r in rats:
		if r["dead"]:
			continue
		r["last_pos"] = r["pos"]
		if float(r.get("burn", 0.0)) <= 0.0:
			continue
		r["burn"] = float(r["burn"]) - dt
		r["burn_tick"] = float(r.get("burn_tick", 0.0)) - dt
		if float(r["burn_tick"]) <= 0.0:
			r["burn_tick"] = 0.5
			_fx_parts("flame", (r["pos"] as Vector3) + Vector3(0, 0.7, 0), 3, 1.2, 0.55, 0.45, 2.5, 30.0, 0.25)
			hit_tag = "tower fire"
			_hurt(r, float(r.get("burn_dps", 0.0)) * 0.5, Vector3.ZERO, false, true)
			hit_tag = ""
		if float(r["burn"]) <= 0.0:
			r["burn_dps"] = 0.0


func _shots(dt: float) -> void:
	_burns(dt)
	_pools(dt)
	for s in shots.duplicate():
		var node: Node3D = s["node"]
		if bool(s.get("lob", false)):
			s["t"] = float(s["t"]) + dt
			var u: float = clampf(float(s["t"]) / float(s["dur"]), 0.0, 1.0)
			var a: Vector3 = s["from"]
			var b: Vector3 = (s["to"] as Vector3) + Vector3(0, 0.3, 0)
			if is_instance_valid(node):
				node.position = a.lerp(b, u) + Vector3(0, 4.0 * float(s["apex"]) * u * (1.0 - u) * 0.5, 0)
				node.rotation.x += dt * 9.0
			if u >= 1.0:
				_lob_land(s)
				if is_instance_valid(node):
					node.queue_free()
				shots.erase(s)
			continue
		var r: Dictionary = s["rat"]
		if r["dead"] or not is_instance_valid(r["node"]):
			node.queue_free()
			shots.erase(s)
			continue
		var goal: Vector3 = r["pos"] + Vector3(0, 0.5, 0)
		var step: float = 16.0 * dt
		if node.position.distance_to(goal) <= step:
			var sm_k: float = float(s.get("mult", 1.0))
			hit_from = node.position
			if s["kind"] == "chili":
				hit_tag = "tower proj fire"
				_hurt(r, 13.0 * sm_k, Vector3.ZERO, false)
			else:
				r["slow"] = 2.2
				hit_tag = "tower proj"
				_hurt(r, 6.0 * sm_k, Vector3.ZERO, false)
			hit_tag = ""
			hit_from = Vector3.INF
			_burst(goal, s["col"], 8, 3.5)
			_wave_ring(r["pos"], s["col"], 0.9)
			node.queue_free()
			shots.erase(s)
		else:
			node.position = node.position.move_toward(goal, step)


# ---------- cheese: the pot, the fog, the count

func _drop_cheese(from: Vector3, to: Vector3) -> void:
	to = _push_out(to, 0.4)
	var node := Node3D.new()
	add_child(node)
	node.position = from + Vector3(0, 1.0, 0)
	_cheese_mesh(node, 0.75)
	var glow := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(1.6, 1.6)
	glow.mesh = qm
	var gm: StandardMaterial3D = _fx_mat(Color(1.0, 0.85, 0.3, 0.5), true)
	gm.albedo_texture = _glow()
	glow.material_override = gm
	glow.rotation_degrees.x = -90
	glow.position.y = 0.06
	node.add_child(glow)
	var ch: Dictionary = {"node": node, "pos": to, "fly": true}
	cheeses.append(ch)
	var mid: Vector3 = (from + to) * 0.5 + Vector3(0, 3.2, 0)
	var tw := node.create_tween()
	if _c3():
		# 平滑抛物线 + 空中翻转，落地压扁回弹；不再是折线先上后下
		var p0: Vector3 = node.position
		tw.tween_method(_cheese_arc.bind(node, p0, to), 0.0, 1.0, 0.50)
		tw.tween_callback(_cheese_landed.bind(ch))
		tw.tween_property(node, "scale", Vector3(1.25, 0.70, 1.25), 0.06)
		tw.tween_property(node, "scale", Vector3.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		return
	tw.tween_property(node, "position", mid, 0.25).set_ease(Tween.EASE_OUT)
	tw.tween_property(node, "position", to, 0.28).set_ease(Tween.EASE_IN)
	tw.tween_callback(_cheese_landed.bind(ch))


func _cheese_arc(t: float, node: Node3D, p0: Vector3, to: Vector3) -> void:
	if not is_instance_valid(node):
		return
	node.position = p0.lerp(to, t) + Vector3(0.0, 4.0 * 1.5 * t * (1.0 - t), 0.0)
	node.rotation.y = t * TAU


func _cheese_landed(ch: Dictionary) -> void:
	ch["fly"] = false


func _cheese_rules(dt: float) -> void:
	if stew != null:
		stew.rules(dt)
		return
	if brew != null:
		brew.rules(dt)
		return
	if king != null:
		king.frame(dt)
	match_t -= dt
	pot_t -= dt
	if pot_t <= 0.0 and cheeses.size() < 9:
		pot_t = 3.2 if bots.is_empty() else 7.0   # 3v3 时六个人一起捡，金锅吐得慢一些，一局才不会太快结束
		var from: Vector3 = _cell_pos(pot_cell)
		for tries in 12:
			var c := Vector2i(pot_cell.x + randi_range(-3, 3), pot_cell.y + randi_range(-2, 2))
			if _inside(c) and not solid.has(c) and c != pot_cell:
				_drop_cheese(from, _cell_pos(c) + Vector3(randf_range(-0.4, 0.4), 0, randf_range(-0.4, 0.4)))
				var pot: Node3D = blocks[pot_cell]
				var tw := pot.create_tween()
				tw.tween_property(pot, "scale", Vector3(1.15, 0.85, 1.15), 0.08)
				tw.tween_property(pot, "scale", Vector3.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
				break
	for ch in cheeses:
		if is_instance_valid(ch["node"]) and not ch["fly"]:
			ch["node"].rotation.y += dt * 2.0
	rat_t -= dt
	# 用户 2026-12-12：奶酪争霸先不刷小怪老鼠（太乱）。改回 true 即恢复；守卫战不受影响
	if CHEESE_RATS and rat_t <= 0.0 and rats.size() < 5 + stage:
		rat_t = maxf(2.2, 4.5 - clock * 0.02)
		# from a random edge, inside the fog line when it has closed in
		var ang: float = randf() * TAU
		var rad: float = minf(safe_r - 0.5, 15.0)
		var at := Vector3(cos(ang) * rad, 0, sin(ang) * rad * 0.6)
		at = _push_out(at, 0.5)
		if not solid.has(_pos_cell(at)):
			_spawn_rat(at, 60.0 + 8.0 * float(stage), 2.9)
	# the fog closes from 18.5 down to 7.5 over the first hundred seconds
	safe_r = lerpf(30.0, 11.0, clampf(clock / 150.0, 0.0, 1.0)) if big_map else lerpf(18.5, 7.5, clampf(clock / 100.0, 0.0, 1.0))
	fog_mat.set_shader_parameter("safe", safe_r)
	if chef["down"] <= 0.0 and Vector2(chef["pos"].x, chef["pos"].z).length() > safe_r:
		chef["fog"] = float(chef.get("fog", 0.0)) + dt
		if float(chef["fog"]) >= 0.5:
			chef["fog"] = 0.0
			_chef_hurt(7.0)
	if held >= 10:
		if count_t < 0.0:
			count_t = 12.0 if bots.is_empty() else 15.0
			_say("够 10 块了！撑住 %d 秒" % int(count_t))
		count_t -= dt
		if count_t <= 0.0:
			_finish(true)
	else:
		count_t = -1.0
	# 对手队伍（人机）同样规则：攒够 10 块并守住 12 秒就算他们赢
	if held_e >= 10:
		if count_e < 0.0:
			count_e = 15.0
			_say("对手攒够 10 块了！快把他们放倒")
		count_e -= dt
		if count_e <= 0.0:
			_finish(false)
			return
	else:
		count_e = -1.0
	if match_t <= 0.0:
		_finish(false)


# ---------- effects

func _pop(p: Vector3, txt: String, col: Color, big: bool) -> void:
	var l := Label3D.new()
	l.text = txt
	l.font = font
	l.font_size = 46 if big else 34
	l.pixel_size = 0.0085
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.modulate = col
	l.outline_size = 10
	l.outline_modulate = Color(0.1, 0.08, 0.2)
	add_child(l)
	l.position = p + Vector3(randf_range(-0.25, 0.25), 1.45, 0)
	l.scale = Vector3.ONE * (1.25 if big else 1.0)
	var tw := create_tween()
	tw.tween_property(l, "scale", Vector3.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "position:y", l.position.y + 1.0, 0.45)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.45).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(l, "outline_modulate:a", 0.0, 0.45).set_ease(Tween.EASE_IN)
	tw.tween_callback(l.queue_free)


func _burst(p: Vector3, col: Color, count: int, speed: float) -> void:
	var ps := CPUParticles3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.045
	sm.height = 0.09
	sm.radial_segments = 6
	sm.rings = 3
	sm.material = _fx_mat(col, false)
	ps.mesh = sm
	ps.amount = count
	ps.lifetime = 0.4
	ps.one_shot = true
	ps.explosiveness = 1.0
	ps.spread = 180.0
	ps.gravity = Vector3(0, -9, 0)
	ps.initial_velocity_min = speed * 0.5
	ps.initial_velocity_max = speed
	ps.scale_amount_min = 0.35
	ps.scale_amount_max = 0.72
	add_child(ps)
	ps.position = p
	ps.emitting = true
	var tw := create_tween()
	tw.tween_interval(0.7)
	tw.tween_callback(ps.queue_free)


func _wave_ring(p: Vector3, col: Color, radius: float) -> void:
	var r: MeshInstance3D = _ring(Color(col.r, col.g, col.b, 0.9), 1.0, 0.12)
	add_child(r)
	r.position = Vector3(p.x, 0.1, p.z)
	r.scale = Vector3(0.2, 0.2, 0.2)
	var m: StandardMaterial3D = r.material_override
	var tw := create_tween()
	tw.tween_property(r, "scale", Vector3(radius, 0.2, radius), 0.28).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(m, "albedo_color:a", 0.0, 0.28)
	tw.tween_callback(r.queue_free)


func _ground_fx(at: Vector3, yaw: float, radius: float, half_angle: float, col: Color, life: float) -> void:
	# 贴地的扇形 / 圆形范围提示：朝向 yaw，半径 radius，半角 half_angle（PI 就是整圆），淡出后自动删除
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n: int = 24
	for i in n:
		var a0: float = -half_angle + 2.0 * half_angle * float(i) / float(n)
		var a1: float = -half_angle + 2.0 * half_angle * float(i + 1) / float(n)
		st.add_vertex(Vector3.ZERO)
		st.add_vertex(Vector3(sin(a1), 0.0, cos(a1)) * radius)
		st.add_vertex(Vector3(sin(a0), 0.0, cos(a0)) * radius)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m: StandardMaterial3D = _fx_mat(col, false)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = at + Vector3(0.0, 0.06, 0.0)
	mi.rotation.y = yaw
	mi.scale = Vector3.ONE * 0.55
	add_child(mi)
	var tw := create_tween()
	tw.tween_property(mi, "scale", Vector3.ONE, life * 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(m, "albedo_color:a", 0.0, life * 0.65)
	tw.tween_callback(mi.queue_free)


func _flame_ring(at: Vector3, radius: float) -> void:
	# 大招的火焰环：地面一圈灼烧范围（与大招的实际伤害半径相同），内外两圈火苗先后喷起
	_ground_fx(at, 0.0, radius, PI, Color(1.0, 0.42, 0.08, 0.42), 0.75)
	_ground_fx(at, 0.0, radius * 0.55, PI, Color(1.0, 0.85, 0.25, 0.50), 0.50)
	for ring in 2:
		var rr: float = radius * (0.5 if ring == 0 else 0.95)
		var cnt: int = 8 if ring == 0 else 14
		var tw := create_tween()
		tw.tween_interval(0.10 * float(ring))
		for k in cnt:
			var ang: float = TAU * float(k) / float(cnt)
			var fp: Vector3 = at + Vector3(cos(ang) * rr, 0.3, sin(ang) * rr)
			tw.parallel().tween_callback(_burst.bind(fp, Color(1.0, 0.50 + 0.3 * float(k % 2), 0.10), 7, 5.5))


func _big_banner(txt: String, col: Color, top: float = 14.0, fsize: int = 132, badge: String = "") -> void:
	# 结算大字：在战斗真正结束的那一刻弹出，停留后淡出
	var layer := CanvasLayer.new()
	layer.layer = 60
	add_child(layer)
	var l := Label.new()
	l.text = txt
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", fsize)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.20, 0.08, 0.02))
	l.add_theme_constant_override("outline_size", 26)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.set_anchors_preset(Control.PRESET_TOP_WIDE)
	l.offset_top = top
	l.offset_bottom = top + 166.0
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if badge != "" and _fx_tex(badge) != null:
		# 照影片 A：VICTORY 字后面的金翼徽章（跟着字一起弹出）
		var bt := TextureRect.new()
		bt.texture = _fx_tex(badge)
		bt.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bt.size = Vector2(700, 262)
		bt.position = Vector2(get_viewport().get_visible_rect().size.x * 0.5 - 350.0, float(fsize) * 0.62 - 131.0)
		bt.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bt.show_behind_parent = true
		l.add_child(bt)
	layer.add_child(l)
	l.pivot_offset = Vector2(get_viewport().get_visible_rect().size.x * 0.5, 80.0)
	l.scale = Vector2(0.2, 0.2)
	var tw := create_tween()
	tw.tween_property(l, "scale", Vector2(1.12, 1.12), 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "scale", Vector2.ONE, 0.10)
	tw.tween_interval(1.6)
	tw.tween_property(l, "modulate:a", 0.0, 0.4)
	tw.tween_callback(layer.queue_free)


func _slash(at: Vector3, yaw: float, col: Color, reach: float) -> void:
	if not art_legacy and not _c3():
		# 普攻范围提示：每次真实挥砍时在地面显示一个扇形（奶酪争霸 3D 另有更轻的提示，不叠这层红色大扇形）
		_ground_fx(at, yaw, reach, 0.95, Color(1.0, 0.22, 0.18, 0.36), 0.30)
	if slash_mesh == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var n: int = 20
		for i in n:
			var quad: Array = []
			for t in [float(i) / float(n), float(i + 1) / float(n)]:
				var ang: float = lerpf(-1.3, 1.3, t)
				var wide: float = 0.4 * pow(sin(PI * t), 0.7)
				var dir := Vector3(sin(ang), 0.0, cos(ang))
				quad.append([dir, dir * (1.0 - wide), pow(t, 1.3)])
			for corner in [[0, 0], [0, 1], [1, 0], [0, 1], [1, 1], [1, 0]]:
				var e: Array = quad[int(corner[0])]
				var inner: bool = int(corner[1]) == 1
				st.set_color(Color(0.0, 0.0, 0.0, float(e[2])) if inner else Color(1.0, 1.0, 1.0, float(e[2])))
				st.add_vertex(e[1] if inner else e[0])
		slash_mesh = st.commit()
		slash_shader = Shader.new()
		slash_shader.code = SLASH_CODE
	var q := MeshInstance3D.new()
	q.mesh = slash_mesh
	var m := ShaderMaterial.new()
	m.shader = slash_shader
	m.set_shader_parameter("tint", col)
	q.material_override = m
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(q)
	q.position = at + Vector3(0.0, 1.1, 0.0)
	q.scale = Vector3(reach, 1.0, reach)
	q.rotation.y = yaw - 0.8
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(q, "rotation:y", yaw + 0.3, 0.16).set_ease(Tween.EASE_OUT)
	tw.tween_method(_slash_fade.bind(m), 1.6, 0.0, 0.16).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(q.queue_free)


func _slash_fade(v: float, m: ShaderMaterial) -> void:
	m.set_shader_parameter("fade", v)


# ---------- 奶酪争霸 3D 卡通特效：贴图是 assets/zt/fx/ 里的原创矢量图，只在真实战斗事件发生时调用

func _fx_tex(n: String) -> Texture2D:
	if not fx_tex.has(n):
		# 有手绘质感的 PNG 版就优先用（柔边、渐变、内发光），没有再用矢量版
		var p: String = "res://assets/zt/fx/fx_" + n + ".png"
		if not ResourceLoader.exists(p):
			p = "res://assets/zt/fx/fx_" + n + ".svg"
		fx_tex[n] = load(p) if ResourceLoader.exists(p) else null
	return fx_tex[n]


func _fx_quad(n: String, size: Vector2, flat: bool) -> MeshInstance3D:
	# flat = 贴地平铺；否则始终朝向镜头
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = size
	if flat:
		qm.orientation = PlaneMesh.FACE_Y
	mi.mesh = qm
	var m: StandardMaterial3D = _fx_mat(Color(1, 1, 1, 1), false)
	m.albedo_texture = _fx_tex(n)
	if not flat:
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.billboard_keep_scale = true
		m.no_depth_test = true
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _fx_parts(n: String, at: Vector3, count: int, speed: float, size: float, life: float, grav: float, spread: float, emit_r: float) -> void:
	# 一次性喷出的贴图粒子（烟团、火苗、碎屑、火花）；grav 为正是往上飘
	var ps := CPUParticles3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(size, size)
	var m: StandardMaterial3D = _fx_mat(Color(1, 1, 1, 1), false)
	m.albedo_texture = _fx_tex(n)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.vertex_color_use_as_albedo = true
	qm.material = m
	ps.mesh = qm
	ps.amount = count
	ps.lifetime = life
	ps.one_shot = true
	ps.explosiveness = 0.92
	ps.direction = Vector3(0, 1, 0)
	ps.spread = spread
	ps.gravity = Vector3(0, grav, 0)
	ps.initial_velocity_min = speed * 0.55
	ps.initial_velocity_max = speed
	ps.scale_amount_min = 0.6
	ps.scale_amount_max = 1.0
	if n != "spark":
		ps.angle_min = -40.0
		ps.angle_max = 40.0
	if emit_r > 0.0:
		ps.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		ps.emission_sphere_radius = emit_r
		ps.flatness = 0.8
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.55, Color(1, 1, 1, 1))
	ps.color_ramp = g
	var cv := Curve.new()
	cv.add_point(Vector2(0.0, 0.55))
	cv.add_point(Vector2(0.25, 1.0))
	cv.add_point(Vector2(1.0, 0.7))
	ps.scale_amount_curve = cv
	add_child(ps)
	ps.position = at
	ps.emitting = true
	var tw := create_tween()
	tw.tween_interval(life + 0.4)
	tw.tween_callback(ps.queue_free)


func _hit_star(p: Vector3, size: float) -> void:
	# 命中星爆：弹出、略放大、淡出，总共约 0.2 秒
	_kglow("star_07", p, size * 2.2, Color(1.0, 0.85, 0.45, 0.9), 0.20, false, 1.5)
	_kglow("circle_02", Vector3(p.x, 0.08, p.z), size * 1.3, Color(1.0, 0.80, 0.35, 0.8), 0.26, true, 1.9)
	var q: MeshInstance3D = _fx_quad("star", Vector2(size, size), false)
	q.position = p
	q.scale = Vector3.ONE * 0.35
	var m: StandardMaterial3D = q.material_override
	var tw := create_tween()
	tw.tween_property(q, "scale", Vector3.ONE * 1.1, 0.06).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(q, "scale", Vector3.ONE * 1.3, 0.14)
	tw.parallel().tween_property(m, "albedo_color:a", 0.0, 0.14).set_ease(Tween.EASE_IN)
	tw.tween_callback(q.queue_free)


func _fx_crescent(at: Vector3, yaw: float, reach: float, height: float, life: float) -> void:
	# 金色月牙刀光：水平放在腰部高度，顺着挥锅方向扫过
	var q: MeshInstance3D = _fx_quad("slash", Vector2(reach * 2.0, reach * 2.0), true)
	q.position = at + Vector3(0.0, height, 0.0)
	q.rotation.y = yaw - 1.0
	var m: StandardMaterial3D = q.material_override
	var tw := create_tween()
	tw.tween_property(q, "rotation:y", yaw + 0.5, life).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(m, "albedo_color:a", 0.0, life).set_ease(Tween.EASE_IN)
	tw.tween_callback(q.queue_free)


func _pop_heal(p: Vector3, txt: String) -> void:
	# 绿色粗描边回血数字（和红色伤害数字同一套样式，只换颜色、略小）
	var l := Label3D.new()
	l.text = txt
	l.font = font
	l.font_size = 56
	l.pixel_size = 0.0115
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.render_priority = 3
	l.outline_render_priority = 2
	l.modulate = Color(0.40, 1.0, 0.36)
	l.outline_size = 16
	l.outline_modulate = Color(0.03, 0.20, 0.05)
	add_child(l)
	l.position = p + Vector3(randf_range(-0.3, 0.3), 1.3, 0)
	l.scale = Vector3.ONE * 0.5
	var tw := create_tween()
	tw.tween_property(l, "scale", Vector3.ONE * 1.15, 0.09).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "scale", Vector3.ONE, 0.08)
	tw.tween_property(l, "position:y", l.position.y + 0.35, 0.55)
	tw.tween_property(l, "modulate:a", 0.0, 0.25).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(l, "outline_modulate:a", 0.0, 0.25).set_ease(Tween.EASE_IN)
	tw.tween_callback(l.queue_free)


var dmg_pops: Array = []   # 还在飘的伤害数字 {l, tw, p, v, t}：同一处连着出的合成一个，不叠成一串


func _pop_dmg(p: Vector3, txt: String) -> void:
	# 红色粗描边伤害数字：弹出后上飘淡出
	# 混战不乱（用户 2026-12-11）：0.7 秒内 1.3 米内又出伤害数字，就加到原来那个上（数字变大、重新弹一下），
	# 以前几下连打叠成 "-5414706540" 这样一长串看不清
	var val: int = int(txt.trim_prefix("-")) if txt.begins_with("-") and txt.trim_prefix("-").is_valid_int() else -1
	if val >= 0 and not (jelly != null and not jelly.crowd_on):   # --jellyraw 录对比时保持旧样子
		for dp in dmg_pops.duplicate():
			if not is_instance_valid(dp["l"]) or clock - float(dp["t"]) > 0.7:
				dmg_pops.erase(dp)
				continue
			var dd: Vector3 = (dp["p"] as Vector3) - p
			dd.y = 0.0
			if dd.length() < 1.3:
				var ml: Label3D = dp["l"]
				dp["v"] = int(dp["v"]) + val
				dp["t"] = clock
				ml.text = "-" + str(int(dp["v"]))
				if dp["tw"] != null and (dp["tw"] as Tween).is_valid():
					(dp["tw"] as Tween).kill()
				ml.modulate.a = 1.0
				ml.outline_modulate.a = 1.0
				ml.scale = Vector3.ONE * 0.9
				var mt := create_tween()
				mt.tween_property(ml, "scale", Vector3.ONE * 1.35, 0.07).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
				mt.tween_property(ml, "scale", Vector3.ONE * 1.1, 0.08)
				mt.tween_property(ml, "position:y", ml.position.y + 0.25, 0.60)
				mt.tween_property(ml, "modulate:a", 0.0, 0.28).set_ease(Tween.EASE_IN)
				mt.parallel().tween_property(ml, "outline_modulate:a", 0.0, 0.28).set_ease(Tween.EASE_IN)
				mt.tween_callback(ml.queue_free)
				dp["tw"] = mt
				return
	var l := Label3D.new()
	l.text = txt
	l.font = font
	l.font_size = 64
	l.pixel_size = 0.0125
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.render_priority = 3
	l.outline_render_priority = 2
	l.modulate = Color(1.0, 0.24, 0.16)
	l.outline_size = 18
	l.outline_modulate = Color(0.22, 0.02, 0.02)
	add_child(l)
	l.position = p + Vector3(randf_range(-0.5, 0.5), 1.3, 0)
	l.scale = Vector3.ONE * 0.4
	var tw := create_tween()
	tw.tween_property(l, "scale", Vector3.ONE * 1.25, 0.08).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "scale", Vector3.ONE, 0.08)
	tw.tween_property(l, "position:y", l.position.y + 0.25, 0.60)
	tw.tween_property(l, "modulate:a", 0.0, 0.28).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(l, "outline_modulate:a", 0.0, 0.28).set_ease(Tween.EASE_IN)
	tw.tween_callback(l.queue_free)
	if val >= 0:
		dmg_pops.append({"l": l, "tw": tw, "p": p, "v": val, "t": clock})


func _ko_badge(p: Vector3) -> void:
	# 漫画爆炸框 + K.O.! 字样：只在敌人真正被打到 0 血时出现
	var root := Node3D.new()
	add_child(root)
	root.position = p + Vector3(0.0, 1.9, 0.0)
	var q: MeshInstance3D = _fx_quad("badge", Vector2(2.2, 1.65), false)
	remove_child(q)
	root.add_child(q)
	(q.material_override as StandardMaterial3D).render_priority = 4
	var l := Label3D.new()
	l.text = "K.O.!"
	l.font = font
	l.font_size = 52
	l.pixel_size = 0.0085
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.render_priority = 6
	l.outline_render_priority = 5
	l.modulate = Color(0.86, 0.12, 0.08)
	l.outline_size = 16
	l.outline_modulate = Color(1.0, 0.98, 0.9)
	root.add_child(l)
	root.scale = Vector3.ONE * 0.2
	var tw := create_tween()
	tw.tween_property(root, "scale", Vector3.ONE * 1.15, 0.10).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(root, "scale", Vector3.ONE, 0.08)
	tw.tween_interval(0.42)
	tw.tween_property(root, "scale", Vector3.ONE * 0.05, 0.12).set_ease(Tween.EASE_IN)
	tw.tween_callback(root.queue_free)


func _ult_windup(at: Vector3) -> void:
	# 照影片 B：金色法阵在脚下旋转展开，主厨跳起，身边两道金色旋风
	_sfx_k("powerUp", -14.0)
	var rune: MeshInstance3D = _fx_quad("rune", Vector2(7.4, 7.4), true)
	rune.position = Vector3(at.x, 0.08, at.z)
	rune.scale = Vector3.ONE * 0.3
	var rm: StandardMaterial3D = rune.material_override
	var tw := create_tween()
	tw.tween_property(rune, "scale", Vector3.ONE, 0.20).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(rune, "rotation:y", 1.6, 0.95)
	tw.parallel().tween_property(rm, "albedo_color:a", 0.0, 0.40).set_delay(0.55)
	tw.tween_callback(rune.queue_free)
	for k in 2:
		var q: MeshInstance3D = _fx_quad("slash", Vector2(4.4, 4.4), true)
		q.position = at + Vector3(0.0, 1.2 + 1.0 * float(k), 0.0)
		q.rotation.y = PI * float(k)
		var qm: StandardMaterial3D = q.material_override
		var t2 := create_tween()
		t2.tween_property(q, "rotation:y", q.rotation.y + TAU * 1.2, 0.40)
		t2.parallel().tween_property(qm, "albedo_color:a", 0.0, 0.40).set_ease(Tween.EASE_IN)
		t2.tween_callback(q.queue_free)
	if chef.has("inst"):
		var inst: Node3D = chef["inst"]
		var y0: float = inst.position.y
		var hop := inst.create_tween()
		hop.tween_property(inst, "position:y", y0 + 2.2, 0.20).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		hop.tween_property(inst, "position:y", y0, 0.13).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func _ko_banner() -> void:
	# 照影片 B：大招击倒时屏幕右侧弹出带火焰底的 K.O.!!
	_sfx_k("impactSoft_heavy", -8.0)
	var layer := CanvasLayer.new()
	layer.layer = 59
	add_child(layer)
	var vs: Vector2 = get_viewport().get_visible_rect().size
	var root := Control.new()
	root.position = Vector2(vs.x * 0.80, vs.y * 0.52)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	var bg := TextureRect.new()
	bg.texture = _fx_tex("koflame")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.size = Vector2(400, 234)
	bg.position = -bg.size * 0.5
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bg)
	var l := Label.new()
	l.text = "K.O.!!"
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", 92)
	l.add_theme_color_override("font_color", Color(1.0, 0.80, 0.16))
	l.add_theme_color_override("font_outline_color", Color(0.22, 0.07, 0.02))
	l.add_theme_constant_override("outline_size", 22)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.size = Vector2(400, 120)
	l.position = Vector2(-200, -62)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(l)
	root.rotation = -0.10
	root.scale = Vector2(0.2, 0.2)
	var tw := create_tween()
	tw.tween_property(root, "scale", Vector2(1.15, 1.15), 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(root, "scale", Vector2.ONE, 0.08)
	tw.tween_interval(1.1)
	tw.tween_property(root, "modulate:a", 0.0, 0.3)
	tw.tween_callback(layer.queue_free)


func _fireworks() -> void:
	# 照影片 A：胜利时屏幕上方几朵烟花
	var layer := CanvasLayer.new()
	layer.layer = 57
	add_child(layer)
	var vs: Vector2 = get_viewport().get_visible_rect().size
	var spots: Array = [Vector2(0.72, 0.16), Vector2(0.14, 0.20), Vector2(0.88, 0.30), Vector2(0.30, 0.10)]
	var cols: Array = [Color(1.0, 0.55, 0.45), Color(1.0, 0.86, 0.30), Color(0.55, 0.90, 1.0), Color(1.0, 0.62, 0.86)]
	for i in spots.size():
		var ps := CPUParticles2D.new()
		ps.position = Vector2(vs.x * (spots[i] as Vector2).x, vs.y * (spots[i] as Vector2).y)
		ps.amount = 44
		ps.lifetime = 0.9
		ps.one_shot = true
		ps.explosiveness = 1.0
		ps.spread = 180.0
		ps.gravity = Vector2(0, 90)
		ps.initial_velocity_min = 120.0
		ps.initial_velocity_max = 230.0
		ps.damping_min = 120.0
		ps.damping_max = 160.0
		ps.scale_amount_min = 3.0
		ps.scale_amount_max = 6.0
		ps.color = cols[i]
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		ps.color_ramp = g
		ps.emitting = false
		layer.add_child(ps)
		var st := create_tween()
		st.tween_interval(0.15 + 0.38 * float(i))
		st.tween_callback(ps.set_emitting.bind(true))
	var tw := create_tween()
	tw.tween_interval(3.2)
	tw.tween_callback(layer.queue_free)


func _ult_fx(at: Vector3, radius: float) -> void:
	# 大招：整圈月牙刀光 + 地面熔岩裂纹（范围与实际伤害半径一致）+ 火苗 + 外扩烟圈
	# 发光层：外扩光环、中心强光、几道闪电
	_kglow("circle_03", Vector3(at.x, 0.10, at.z), radius * 2.0, Color(1.0, 0.72, 0.25, 0.95), 0.50, true, 1.25)
	_kglow("light_03", Vector3(at.x, 0.09, at.z), radius * 1.6, Color(1.0, 0.55, 0.15, 0.75), 0.60, true, 1.3, 1.2)
	_kglow("magic_05", at + Vector3(0.0, 1.2, 0.0), radius * 1.4, Color(1.0, 0.90, 0.60, 0.9), 0.28, false, 1.6)
	for li in 4:
		var la: float = TAU * float(li) / 4.0 + randf()
		_kglow("spark_02" if li % 2 == 0 else "spark_01", at + Vector3(cos(la) * radius * 0.55, 1.0, sin(la) * radius * 0.45), 3.2, Color(1.0, 0.85, 0.40, 0.95), 0.32, false, 1.2)
	var crack: MeshInstance3D = _fx_quad("crack", Vector2(5.0, 5.0), true)
	crack.position = Vector3(at.x, 0.07, at.z)
	crack.rotation.y = randf() * TAU
	crack.scale = Vector3.ONE * 0.25
	var cm: StandardMaterial3D = crack.material_override
	var tw := create_tween()
	tw.tween_property(crack, "scale", Vector3.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.25)
	tw.tween_property(cm, "albedo_color:a", 0.0, 0.35)
	tw.tween_callback(crack.queue_free)
	for k in 2:
		var q: MeshInstance3D = _fx_quad("slash", Vector2(5.6, 5.6), true)
		q.position = at + Vector3(0.0, 1.0 + 0.2 * float(k), 0.0)
		q.rotation.y = float(chef["yaw"]) + PI * float(k)
		var qm: StandardMaterial3D = q.material_override
		var t2 := create_tween()
		t2.tween_property(q, "rotation:y", q.rotation.y + TAU * 0.9, 0.34).set_ease(Tween.EASE_OUT)
		t2.parallel().tween_property(qm, "albedo_color:a", 0.0, 0.34).set_ease(Tween.EASE_IN)
		t2.tween_callback(q.queue_free)
	# 用户反馈：一大片火太夸张、会挡人。火和裂纹只留主厨身边一小圈，实际伤害范围只用一圈细光环示意
	# 照影片 B：落地一瞬间黄白色大星爆，随后一圈烟团、金币四溅
	_hit_star(at + Vector3(0.0, 1.0, 0.0), 6.5)
	_fx_parts("flame", at + Vector3(0.0, 0.4, 0.0), 7, 2.0, 0.9, 0.5, 5.0, 25.0, 1.6)
	_fx_parts("smoke", at + Vector3(0.0, 0.6, 0.0), 12, 6.5, 1.7, 0.75, 0.8, 90.0, 0.4)
	_fx_parts("coin", at + Vector3(0.0, 0.8, 0.0), 10, 8.0, 0.55, 1.0, -16.0, 60.0, 0.3)
	_wave_ring(at, Color(1.0, 1.0, 0.9), radius)


func _confetti() -> void:
	# 胜利彩带：从屏幕顶部落下
	var layer := CanvasLayer.new()
	layer.layer = 58
	add_child(layer)
	var vs: Vector2 = get_viewport().get_visible_rect().size
	var cols: Array = [Color(1.0, 0.82, 0.2), Color(0.3, 0.78, 1.0), Color(1.0, 0.36, 0.4), Color(0.5, 0.9, 0.45), Color(0.78, 0.5, 1.0)]
	for c in cols:
		var ps := CPUParticles2D.new()
		ps.amount = 26
		ps.lifetime = 3.2
		ps.preprocess = 0.3
		ps.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		ps.emission_rect_extents = Vector2(vs.x * 0.5, 8.0)
		ps.position = Vector2(vs.x * 0.5, -20.0)
		ps.direction = Vector2(0, 1)
		ps.spread = 35.0
		ps.gravity = Vector2(0, 260)
		ps.initial_velocity_min = 80.0
		ps.initial_velocity_max = 240.0
		ps.angular_velocity_min = -360.0
		ps.angular_velocity_max = 360.0
		ps.angle_max = 360.0
		ps.scale_amount_min = 8.0
		ps.scale_amount_max = 16.0
		ps.color = c
		layer.add_child(ps)
	var tw := create_tween()
	tw.tween_interval(4.5)
	tw.tween_callback(layer.queue_free)


func _victory_hop() -> void:
	# 胜利时主厨原地连跳两下（现有骨骼里没有专门的胜利动作，这里只做跳跃，不改模型）
	if not chef.has("inst"):
		return
	var inst: Node3D = chef["inst"]
	var v_an: AnimationPlayer = chef.get("anim")
	if v_an != null and v_an.has_animation("cheer"):
		# 有正式的欢呼动作就播它，不再用整体跳跃代替
		v_an.speed_scale = 1.0
		v_an.get_animation("cheer").loop_mode = Animation.LOOP_LINEAR
		v_an.play("cheer", 0.1)
		return
	var y0: float = inst.position.y
	var tw := inst.create_tween()
	for k in 3:
		tw.tween_property(inst, "position:y", y0 + 1.1, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(inst, "position:y", y0, 0.20).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_interval(0.08)


func _exit_tree() -> void:
	if c3_msaa_prev >= 0 and get_viewport() != null:
		get_viewport().msaa_3d = c3_msaa_prev as Viewport.MSAA


func _c3_rat_anims() -> AnimationPlayer:
	# 新老鼠是没有骨骼的整体模型：用整体的起伏、前后俯仰、左右摇摆和压扁拉伸做 walk / attack / die
	var ap := AnimationPlayer.new()
	ap.name = "AnimationPlayer"
	var lib := AnimationLibrary.new()
	var defs: Dictionary = {
		"walk": [0.36, [[0.0, Vector3(0, 0.0, 0), Vector3(0.05, 0, 0.07), Vector3(1.04, 0.94, 1.04)], [0.09, Vector3(0, 0.16, 0), Vector3(-0.10, 0, 0.0), Vector3(0.95, 1.10, 0.95)], [0.18, Vector3(0, 0.0, 0), Vector3(0.05, 0, -0.07), Vector3(1.04, 0.94, 1.04)], [0.27, Vector3(0, 0.16, 0), Vector3(-0.10, 0, 0.0), Vector3(0.95, 1.10, 0.95)], [0.36, Vector3(0, 0.0, 0), Vector3(0.05, 0, 0.07), Vector3(1.04, 0.94, 1.04)]]],
		"attack": [0.40, [[0.0, Vector3.ZERO, Vector3.ZERO, Vector3.ONE], [0.12, Vector3(0, 0.10, -0.28), Vector3(-0.35, 0, 0), Vector3(1.08, 0.88, 0.92)], [0.20, Vector3(0, 0.34, 0.55), Vector3(0.30, 0, 0), Vector3(0.90, 1.05, 1.22)], [0.28, Vector3(0, 0.05, 0.30), Vector3(0.12, 0, 0), Vector3(1.08, 0.90, 1.0)], [0.40, Vector3.ZERO, Vector3.ZERO, Vector3.ONE]]],
		"die": [0.50, [[0.0, Vector3.ZERO, Vector3.ZERO, Vector3.ONE], [0.14, Vector3(0, 0.70, -0.25), Vector3(-0.9, 0, 0.5), Vector3(0.92, 1.15, 0.92)], [0.32, Vector3(0, 0.30, -0.45), Vector3(-2.6, 0, 1.2), Vector3.ONE], [0.42, Vector3(0, 0.34, -0.5), Vector3(-3.14, 0, 1.57), Vector3(1.15, 0.75, 1.15)], [0.50, Vector3(0, 0.36, -0.5), Vector3(-3.14, 0, 1.57), Vector3.ONE]]]}
	for an in defs.keys():
		var a := Animation.new()
		a.length = float(defs[an][0])
		var tp: int = a.add_track(Animation.TYPE_VALUE)
		a.track_set_path(tp, "body_pivot:position")
		var tr: int = a.add_track(Animation.TYPE_VALUE)
		a.track_set_path(tr, "body_pivot:rotation")
		var ts: int = a.add_track(Animation.TYPE_VALUE)
		a.track_set_path(ts, "body_pivot:scale")
		for k in defs[an][1]:
			a.track_insert_key(tp, float(k[0]), k[1])
			a.track_insert_key(tr, float(k[0]), k[2])
			a.track_insert_key(ts, float(k[0]), k[3])
		lib.add_animation(an, a)
	ap.add_animation_library("", lib)
	return ap


# ---------- touch

func _ins() -> Vector4:
	# 刘海、灵动岛、底部横条要让开的距离（左、上、右、下，界面坐标），由全局 ZtScreen 算好；没有它时为 0
	var scr: Node = get_node_or_null("/root/ZtScreen")
	return scr.get("insets") if scr != null else Vector4.ZERO


func _safe() -> Rect2:
	var vs: Vector2 = get_viewport().get_visible_rect().size
	var i4: Vector4 = _ins()
	return Rect2(i4.x, i4.y, vs.x - i4.x - i4.z, vs.y - i4.y - i4.w)


func _hud_fit() -> void:
	# HUD 整体收进安全区：角落的血条、退出按钮、标题不被刘海挡住
	if hud == null:
		return
	var i4: Vector4 = _ins()
	hud.offset_left = i4.x
	hud.offset_top = i4.y
	hud.offset_right = -i4.z
	hud.offset_bottom = -i4.w


func _stick_home(left: bool) -> Vector2:
	var sr: Rect2 = _safe()
	return sr.position + (Vector2(sr.size.x * 0.126, sr.size.y * 0.775) if left else Vector2(sr.size.x * 0.865, sr.size.y * 0.688))



# 瞄准提示（单机 _chef 和联机 net 分支都调）：按住大招键脚下金圈；拖攻击摇杆时近战扇形 / 远程射程条 / 投掷落点圈跟着手指方向实时转
func _aim_view() -> void:
	if chef.is_empty() or fan == null:
		return
	# 按住大招键（能量满）：脚下显示大招范围圈，松手才放
	var ult_show: bool = ult_id != -1 and float(chef["energy"]) >= 100.0
	if ult_show and ult_prev == null:
		ult_prev = _ring(Color(1.0, 0.84, 0.25, 0.85), 5.6, 0.16)
		add_child(ult_prev)
	if ult_prev != null:
		ult_prev.visible = ult_show
		if ult_show:
			ult_prev.position = chef["pos"] + Vector3(0.0, 0.06, 0.0)
	# aiming fan follows the right stick
	var aiming: bool = aim_id != -1 and aim.length() > 0.25
	var hpj: Dictionary = chef_hero.get("projectile", {}) if mode != "soccer" else {}
	# 扇形和弹道条挂在主厨节点下：联机时这个节点会跟着朝向转，所以减掉它自己的朝向，保证指示永远朝手指拖的方向
	var hy: float = (fan.get_parent() as Node3D).global_rotation.y
	fan.visible = aiming and hpj.is_empty()
	if fan.visible:
		fan.rotation.y = atan2(aim.x, aim.y) - hy
	if aim_ray != null:
		var lob: bool = bool(hpj.get("lob", false))
		var show: bool = aiming and not hpj.is_empty()
		aim_ray.visible = show and not lob   # 直线远程：地上弹道条
		aim_spot.visible = show and lob      # 投掷：落点泡 + 空中抛物线，不画地上的白条
		aim_arc.visible = show and lob
		if show:
			var ay: float = atan2(aim.x, aim.y) - hy
			var arng: float = float(hpj.get("range", 7.0))
			var ad: float = arng
			if lob:
				# 投掷：摇杆推多远就扔多远
				ad = arng * clampf((aim.length() - 0.25) / 0.75, 0.15, 1.0)
				var br: float = float(hpj.get("blast", 1.8))
				var end := Vector3(sin(ay) * ad, 0.09, cos(ay) * ad)
				aim_spot.position = end
				aim_spot.scale = Vector3(br, 1.0, br)
				_aim_arc_draw(Vector3(0.0, 1.0, 0.0), end + Vector3(0.0, 0.3, 0.0), 1.2 + 1.3 * clampf(ad / maxf(arng, 0.1), 0.0, 1.0), ay)
			else:
				aim_ray.rotation.y = ay
				aim_ray.scale = Vector3(1.0, 1.0, maxf(0.1, ad))
				aim_ray.position = Vector3(sin(ay) * ad * 0.5, 0.075, cos(ay) * ad * 0.5)


func _aim_arc_draw(a: Vector3, b: Vector3, h: float, ay: float) -> void:
	# 抛物线做成一条平放的细带子：两头淡、中间亮，宽 0.22 米
	var im: ImmediateMesh = aim_arc.mesh
	im.clear_surfaces()
	var side := Vector3(cos(ay), 0.0, -sin(ay)) * 0.11
	var n: int = 24
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in n + 1:
		var t: float = float(i) / float(n)
		var p: Vector3 = a.lerp(b, t) + Vector3(0.0, 4.0 * h * t * (1.0 - t), 0.0)
		var al: float = 0.75 * smoothstep(0.0, 0.18, t) * (1.0 - 0.35 * smoothstep(0.7, 1.0, t))
		im.surface_set_color(Color(1, 1, 1, al))
		im.surface_add_vertex(p - side)
		im.surface_set_color(Color(1, 1, 1, al))
		im.surface_add_vertex(p + side)
	im.surface_end()

func _ult_home() -> Vector2:
	var sr: Rect2 = _safe()
	return sr.position + Vector2(sr.size.x * 0.720, sr.size.y * 0.780)


func _input(ev: InputEvent) -> void:
	if over or demo:
		return
	if stew != null and ((ev is InputEventScreenTouch and (ev as InputEventScreenTouch).pressed) or (ev is InputEventKey and (ev as InputEventKey).pressed and not (ev as InputEventKey).echo)):
		stew.tap()   # 被扛着时狂点屏幕挣脱
	if jelly != null and not jelly.puds.is_empty() and ((ev is InputEventScreenTouch and (ev as InputEventScreenTouch).pressed) or (ev is InputEventKey and (ev as InputEventKey).pressed and not (ev as InputEventKey).echo)):
		if jelly.pud_bar(chef) >= 0.0:
			jelly.pud_tap()   # 足球：变成布丁时狂点屏幕，挣满原地复活
			pud_flash = 1.0
	var vs: Vector2 = get_viewport().get_visible_rect().size
	if ev is InputEventScreenTouch:
		var t: InputEventScreenTouch = ev
		if t.pressed:
			if t.position.distance_to(_ult_home()) < 80.0 and ult_id == -1:
				ult_id = t.index
				_jw_mark("ult", true)
			elif t.position.x > vs.x * 0.55 and t.position.y > vs.y * 0.35 and aim_id == -1:
				aim_id = t.index
				aim_from = t.position
				aim = Vector2.ZERO
				_jw_mark("aim", true)
			elif t.position.x < vs.x * 0.45 and t.position.y > vs.y * 0.3 and move_id == -1:
				move_id = t.index
				move_from = t.position
				joy = Vector2.ZERO
				_jw_mark("move", true)
		else:
			if t.index == move_id:
				move_id = -1
				joy = Vector2.ZERO
				_jw_mark("move", false)
			elif t.index == ult_id:
				ult_id = -1
				want_ult = true
				_jw_mark("ult", false)
			elif t.index == aim_id:
				aim_id = -1
				_jw_mark("aim", false)
				# let go: swing where the stick pointed, or at the nearest rat after a plain tap
				atk_dir = Vector3(aim.x, 0, aim.y) if aim.length() > 0.25 else Vector3.ZERO
				aim_k = clampf((aim.length() - 0.25) / 0.75, 0.15, 1.0) if aim.length() > 0.25 else -1.0
				atk_buf = 0.12
				aim = Vector2.ZERO
	elif ev is InputEventScreenDrag:
		var d: InputEventScreenDrag = ev
		if d.index == move_id:
			joy = ((d.position - move_from) / 70.0).limit_length(1.0)
		elif d.index == aim_id:
			aim = ((d.position - aim_from) / AIM_PULL).limit_length(1.0)
	elif ev is InputEventKey and ev.pressed and not ev.echo:
		if ev.keycode == KEY_J or ev.keycode == KEY_SPACE:
			atk_dir = Vector3.ZERO
			aim_k = -1.0
			atk_buf = 0.12
		elif ev.keycode == KEY_K:
			want_ult = true


# ---------- hud

# 界面果冻化（2026-12-12 用户：各个按键都要像果冻一样 Q 弹）：摇杆和大招键按下先压扁再回到微扁，
# 松手先拉高再晃两下回原样。只改画的宽高比例，判定范围、位置都不变。
var jw_t: Dictionary = {"move": -9.0, "aim": -9.0, "ult": -9.0}
var jw_down: Dictionary = {"move": false, "aim": false, "ult": false}
var jw_clock: float = 0.0


func _jw_mark(k: String, down: bool) -> void:
	jw_t[k] = jw_clock
	jw_down[k] = down


func _jw(k: String) -> Vector2:
	var t: float = jw_clock - float(jw_t[k])
	var held: bool = bool(jw_down[k])
	var base: Vector2 = Vector2(1.03, 0.97) if held else Vector2.ONE
	if t > 1.0:
		return base
	var a: float = (0.13 if held else -0.11) * exp(-7.5 * t) * cos(t * 20.0)
	return base + Vector2(a, -a)


func _jrect(c: Vector2, half: Vector2, k: String) -> Rect2:
	# 底边略往下压（像果冻坐在桌上），不是正中心缩放
	var s: Vector2 = _jw(k)
	var sz: Vector2 = half * 2.0 * s
	return Rect2(Vector2(c.x - sz.x * 0.5, c.y + half.y * 0.7 - sz.y * 0.85), sz)


func _build_hud() -> void:
	ui = CanvasLayer.new()
	add_child(ui)
	hud = Control.new()
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(hud)
	hud.draw.connect(_draw_hud)
	_hud_fit()
	var scr0: Node = get_node_or_null("/root/ZtScreen")
	if scr0 != null and scr0.has_signal("changed"):
		scr0.connect("changed", _hud_fit)
	top_lab = _text(46, Color(1, 1, 1), 14)
	top_lab.set_anchors_preset(Control.PRESET_CENTER_TOP)
	top_lab.position = Vector2(-300, 14)
	top_lab.size = Vector2(600, 60)
	top_lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ui.add_child(top_lab)
	sub_lab = _text(24, Color(1.0, 0.9, 0.35), 8)
	sub_lab.set_anchors_preset(Control.PRESET_CENTER_TOP)
	sub_lab.position = Vector2(-300, 74)
	sub_lab.size = Vector2(600, 34)
	sub_lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ui.add_child(sub_lab)
	if mode == "guard":
		var track := Panel.new()
		track.add_theme_stylebox_override("panel", _flat(Color(0.12, 0.2, 0.16, 0.85), 10, Color(0.08, 0.12, 0.1), 4))
		track.position = Vector2(70, 26)
		track.size = Vector2(230, 40)
		ui.add_child(track)
		life_fill = Panel.new()
		life_fill.add_theme_stylebox_override("panel", _flat(Color(0.3, 0.86, 0.3), 6, Color(0, 0, 0, 0), 0))
		life_fill.position = Vector2(5, 5)
		life_fill.size = Vector2(220, 30)
		track.add_child(life_fill)
		life_lab = _text(24, Color(1, 1, 1), 8)
		life_lab.size = Vector2(230, 38)
		life_lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		life_lab.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		track.add_child(life_lab)
		var ic := TextureRect.new()
		ic.texture = cheese_icon
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.position = Vector2(18, 10)
		ic.size = Vector2(72, 66)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ui.add_child(ic)
		gold_lab = _text(26, Color(1.0, 0.88, 0.3), 8)
		gold_lab.position = Vector2(78, 72)
		ui.add_child(gold_lab)
		diff_lab = _text(22, Color(1, 1, 1), 7)
		diff_lab.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		diff_lab.position = Vector2(-330, 92)
		diff_lab.size = Vector2(310, 30)
		diff_lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		diff_lab.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ui.add_child(diff_lab)
		next_lab = _text(20, Color(1, 1, 1), 7)
		next_lab.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		next_lab.position = Vector2(-330, 120)
		next_lab.size = Vector2(310, 28)
		next_lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		ui.add_child(next_lab)
		if big_map:
			clock_pill = Panel.new()
			clock_pill.add_theme_stylebox_override("panel", _flat(Color(0.05, 0.06, 0.12, 0.72), 14, Color(0, 0, 0, 0), 0))
			clock_pill.set_anchors_preset(Control.PRESET_CENTER_TOP)
			clock_pill.position = Vector2(-58, 8)
			clock_pill.size = Vector2(116, 34)
			clock_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
			ui.add_child(clock_pill)
			clock_lab = _text(24, Color(1, 1, 1), 0)
			clock_lab.size = Vector2(116, 34)
			clock_lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			clock_lab.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			clock_pill.add_child(clock_lab)
			top_lab.offset_top += 30.0
			top_lab.offset_bottom += 30.0
			top_lab.add_theme_font_size_override("font_size", 38)
	tip_lab = _text(26, Color(1, 1, 1), 9)
	tip_lab.set_anchors_preset(Control.PRESET_CENTER_TOP)
	tip_lab.position = Vector2(-400, 118)
	tip_lab.size = Vector2(800, 36)
	tip_lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip_lab.modulate.a = 0.0
	ui.add_child(tip_lab)
	var quit := Button.new()
	quit.text = "退出"
	quit.focus_mode = Control.FOCUS_NONE
	quit.add_theme_font_override("font", font)
	quit.add_theme_font_size_override("font_size", 20)
	quit.add_theme_color_override("font_color", Color(1, 1, 1))
	for st in ["normal", "hover", "pressed"]:
		quit.add_theme_stylebox_override(st, _flat(Color(0.1, 0.14, 0.3, 0.55), 12, Color(1, 1, 1, 0.35), 2))
	quit.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	quit.position = Vector2(-96, 18)
	quit.size = Vector2(76, 42)
	quit.pressed.connect(_leave)
	ui.add_child(quit)
	quit.visible = false   # 用户 2026-12-10 决定：所有模式（人机和联机）对局中都不能中途退出，打完从结算页回大厅
	# shown only while the chef stands by an empty pad
	build_row = Control.new()
	build_row.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	build_row.visible = false
	ui.add_child(build_row)
	var x: float = -290.0
	for it in [["chili", "喷火辣椒  60", Color(0.95, 0.38, 0.25), "opt_chili.png"], ["honey", "蜂蜜罐  50", Color(0.98, 0.72, 0.15), "opt_honey.png"], ["meat", "肉丸投石  70", Color(0.72, 0.42, 0.28), "opt_meat.png"]]:
		var b := Button.new()
		b.text = "      " + String(it[1])
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_override("font", font)
		b.add_theme_font_size_override("font_size", 24)
		b.add_theme_color_override("font_color", Color(1, 1, 1))
		b.add_theme_color_override("font_outline_color", Color(0.1, 0.08, 0.2))
		b.add_theme_constant_override("outline_size", 8)
		for st in ["normal", "hover", "pressed"]:
			var sb := _flat(it[2], 18, Color(0.08, 0.08, 0.16), 4)
			sb.border_width_bottom = 9
			b.add_theme_stylebox_override(st, sb)
		b.position = Vector2(x, -110)
		b.size = Vector2(180, 70)
		b.pivot_offset = Vector2(90, 35)
		var pic := TextureRect.new()
		pic.texture = load(A + "ui/" + String(it[3]))
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.position = Vector2(8, 6)
		pic.size = Vector2(52, 52)
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(pic)
		b.button_down.connect(_squash.bind(b, true))
		b.button_up.connect(_squash.bind(b, false))
		b.pressed.connect(_build.bind(String(it[0])))
		build_row.add_child(b)
		x += 200.0
	if mode == "guard" and big_map:
		# 站到已建好的炮塔旁边时出现「升级」按钮：用项目里现成的升级图标 opt_up.png，下面挂价格牌 tag.png
		up_btn = TextureButton.new()
		up_btn.texture_normal = load(A + "ui/opt_up.png")
		up_btn.ignore_texture_size = true
		up_btn.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		up_btn.focus_mode = Control.FOCUS_NONE
		up_btn.position = Vector2(-55, -190)
		up_btn.size = Vector2(110, 110)
		up_btn.pivot_offset = Vector2(55, 55)
		var tag := TextureRect.new()
		tag.texture = load(A + "ui/tag.png")
		tag.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tag.stretch_mode = TextureRect.STRETCH_SCALE
		tag.position = Vector2(-10, 96)
		tag.size = Vector2(130, 46)
		tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		up_btn.add_child(tag)
		up_lab = Label.new()
		up_lab.add_theme_font_override("font", font)
		up_lab.add_theme_font_size_override("font_size", 22)
		up_lab.add_theme_color_override("font_color", Color(1.0, 0.92, 0.55))
		up_lab.add_theme_color_override("font_outline_color", Color(0.08, 0.06, 0.12))
		up_lab.add_theme_constant_override("outline_size", 6)
		up_lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		up_lab.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		up_lab.position = Vector2(-10, 96)
		up_lab.size = Vector2(130, 44)
		up_lab.mouse_filter = Control.MOUSE_FILTER_IGNORE
		up_btn.add_child(up_lab)
		up_btn.button_down.connect(_squash.bind(up_btn, true))
		up_btn.button_up.connect(_squash.bind(up_btn, false))
		up_btn.pressed.connect(_upgrade_tower)
		up_btn.visible = false
		var up_row := Control.new()
		up_row.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		up_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ui.add_child(up_row)
		up_row.add_child(up_btn)


func _squash(b: Control, down: bool) -> void:
	if down:
		JellyPress.press(b)
	else:
		JellyPress.release(b)
		_sfx("click")


func _hud_text() -> void:
	if mode == "guard":
		top_lab.text = "第 %d/%d 波" % [maxi(wave, 1), waves_n]
		if clock_lab != null:
			clock_lab.text = "%d:%02d" % [int(clock) / 60, int(clock) % 60]
		if next_lab != null:
			var gap_on: bool = rats.is_empty() and to_spawn <= 0 and wave < waves_n and start_t <= 0.0
			next_lab.text = ("下一波：0:%02d" % ceili(maxf(gap_t, 0.0))) if gap_on else ("剩余老鼠：%d" % (rats.size() + maxi(to_spawn, 0)))
		sub_lab.text = ""
		life_lab.text = "%d/%d" % [maxi(lives, 0), lives_max]
		life_fill.size.x = 220.0 * clampf(float(lives) / float(lives_max), 0.0, 1.0)
		gold_lab.text = "奶酪币 %d" % gold
	elif mode == "soccer":
		top_lab.text = "%d  -  %d" % [score_p, score_e]
		var sleft: int = int(ceil(maxf(soccer_t, 0.0)))
		sub_lab.text = "%d:%02d" % [sleft / 60, sleft % 60]
	else:
		top_lab.text = "" if team_top else "      %d / %d" % [held, _goal_n()]
		var left: int = int(ceil(maxf(match_t, 0.0)))
		sub_lab.text = ("撑住 %d 秒！" % int(ceil(count_t))) if count_t >= 0.0 else ("%d:%02d" % [left / 60, left % 60])
		if (stew != null and bool(stew.overtime)) or (brew != null and bool(brew.overtime)):
			sub_lab.text = "加时"
		if count_e >= 0.0:
			sub_lab.text += "   对手还差 %d 秒" % int(ceil(count_e))


func _bar(at: Vector3, w: float, frac: float, col: Color) -> Vector2:
	var p: Vector2 = cam.unproject_position(at)
	if _c3():
		# 原图样式：深色圆角描边底 + 圆角填充 + 顶部一道高光，尺寸随屏幕高度缩放
		var k: float = get_viewport().get_visible_rect().size.y / 720.0
		var bw: float = w * 1.15 * k
		var bh: float = 13.0 * k
		var rr := Rect2(p.x - bw * 0.5, p.y, bw, bh)
		hud.draw_style_box(_flat(Color(0.10, 0.13, 0.24, 0.95), int(6.0 * k), Color(0.05, 0.06, 0.14, 1.0), int(maxf(2.0, 2.5 * k))), rr.grow(3.0 * k))
		var fw: float = bw * clampf(frac, 0.0, 1.0)
		if fw > 2.0:
			hud.draw_style_box(_flat(col, int(4.0 * k), Color(0, 0, 0, 0), 0), Rect2(rr.position, Vector2(fw, bh)))
			hud.draw_style_box(_flat(Color(1, 1, 1, 0.38), int(3.0 * k), Color(0, 0, 0, 0), 0), Rect2(rr.position + Vector2(2.0 * k, 1.5 * k), Vector2(maxf(0.0, fw - 4.0 * k), bh * 0.32)))
		return p
	var r := Rect2(p.x - w * 0.5, p.y, w, 11.0)
	hud.draw_rect(r.grow(2.5), Color(0.1, 0.12, 0.22, 0.9))
	hud.draw_rect(Rect2(r.position, Vector2(w * clampf(frac, 0.0, 1.0), r.size.y)), col)
	return p


func _lv_badge(bp: Vector2, bar_w: float, level: int, k: float, frac: float, foe: bool) -> void:
	# 血条左边的等级小牌：深色圆角底 + 等级数字；主角的牌底下多一条金色经验进度
	var sz: float = 36.0 * k
	var r := Rect2(bp.x - bar_w * 1.15 * k * 0.5 - sz - 2.0 * k, bp.y - 13.0 * k, sz, sz * 80.0 / 75.0)
	if lv_tex == null:
		lv_tex = load(A + "ui/lobby_c/hex_dark.png")   # 照参考影片：头顶等级是深藏青色小六角牌、白色数字（用大厅现成的深色六角牌）
	# 对手的牌偏红，自己和队友用原色
	hud.draw_texture_rect(lv_tex, r, false, Color(1.0, 0.55, 0.55) if foe else Color(1, 1, 1))
	var tp := Vector2(r.position.x, r.position.y + r.size.y * 0.70)
	hud.draw_string_outline(font, tp, str(level), HORIZONTAL_ALIGNMENT_CENTER, sz, int(21.0 * k), int(5.0 * k), Color(0.05, 0.06, 0.14))
	hud.draw_string(font, tp, str(level), HORIZONTAL_ALIGNMENT_CENTER, sz, int(21.0 * k), Color(1, 1, 1))
	if frac >= 0.0:
		var xr := Rect2(r.position.x + 2.0 * k, r.end.y + 2.0 * k, sz - 4.0 * k, 4.0 * k)
		hud.draw_rect(xr.grow(1.5 * k), Color(0.05, 0.06, 0.14, 0.9))
		hud.draw_rect(Rect2(xr.position, Vector2(sz * clampf(frac, 0.0, 1.0), xr.size.y)), Color(1.0, 0.82, 0.20))


func _hp_num(bp: Vector2, v: int, k: float) -> void:
	# 血条上的血量数字（照新影片）
	var fs: int = int(14.0 * k)
	var p := Vector2(bp.x - 60.0 * k, bp.y + 11.5 * k)
	hud.draw_string_outline(font, p, str(v), HORIZONTAL_ALIGNMENT_CENTER, 120.0 * k, fs, int(4.0 * k), Color(0.05, 0.06, 0.14))
	hud.draw_string(font, p, str(v), HORIZONTAL_ALIGNMENT_CENTER, 120.0 * k, fs, Color(1, 1, 1))


# 把对手下锅：汤圆（含被扛着的）头顶不画名字血条（人物已藏起来换成汤圆壳，0 血的条叠在扛人的人头上很乱）
func _jelly_pips(c: Vector2, n: int, total: int, k: float) -> void:
	# 果冻"软化"格子（照调研建议：打瘫要有看得见的进度，不是看不出规律）：还差几下被打瘫。没挨打时不画，免得头顶更挤
	if n <= 0:
		return
	var w: float = 9.0 * k
	var gap: float = 3.0 * k
	var x0: float = c.x - (w * float(total) + gap * float(total - 1)) * 0.5
	for i in total:
		var r := Rect2(x0 + (w + gap) * float(i), c.y, w, 5.0 * k)
		var on: bool = i < n
		var col: Color = Color(1.0, 0.45, 0.72) if n < total - 1 else Color(1.0, 0.30, 0.45)   # 差一下时变深，提醒"再打一下就瘫"
		hud.draw_style_box(_flat(col if on else Color(0.10, 0.12, 0.22, 0.85), int(2.0 * k), Color(0.05, 0.05, 0.12), int(maxf(1.0, 1.5 * k))), r)


func _stew_hide_bar(b: Dictionary) -> bool:
	if jelly != null and jelly.crowd_on and not is_same(b, chef) and jelly.flopping(b):
		return true   # 混战不乱：被打瘫躺着的人头顶不画名字和血条（自己的条照画）
	if stew == null:
		return false
	if net != null:
		return not bool(b["node"].visible)
	return stew.is_dump(b)


# 把对手下锅：被扛着的汤圆头上画挣扎条（照第五人格绑气球的挣扎进度）；自己被扛时屏幕下方再画一条大的
var pud_flash: float = 0.0


func _stew_bars() -> void:
	var k: float = get_viewport().get_visible_rect().size.y / 720.0
	var vs: Vector2 = get_viewport().get_visible_rect().size
	var tf: float = 0.0
	if stew != null:
		stew.tap_flash = maxf(0.0, float(stew.tap_flash) - get_process_delta_time() * 6.0)
		tf = float(stew.tap_flash)
	else:
		pud_flash = maxf(0.0, pud_flash - get_process_delta_time() * 6.0)
		tf = pud_flash
	for e in (stew.bars() if stew != null else jelly.pud_bars()):
		var f: float = float(e["f"])
		# 画在扛人的人名字血条再往上一层，不和他的条叠在一起
		var sp: Vector2 = cam.unproject_position((e["at"] as Vector3) + Vector3(0, _hero_h() * 0.28 + 1.9, 0))
		var w: float = 74.0 * k
		var r := Rect2(sp.x - w * 0.5, sp.y - 6.0 * k, w, 11.0 * k)
		hud.draw_style_box(_flat(Color(0.10, 0.13, 0.24, 0.95), int(5.0 * k), Color(0.05, 0.06, 0.14), int(maxf(2.0, 2.5 * k))), r.grow(2.0 * k))
		if f > 0.01:
			hud.draw_style_box(_flat(Color(1.0, 0.78, 0.20).lerp(Color(0.40, 0.92, 0.36), f), int(4.0 * k), Color(0, 0, 0, 0), 0), Rect2(r.position, Vector2(r.size.x * f, r.size.y)))
		var lt: String = ZtLang.t("挣扎")
		var lp := Vector2(sp.x - 60.0 * k, r.position.y - 5.0 * k)
		hud.draw_string_outline(font, lp, lt, HORIZONTAL_ALIGNMENT_CENTER, 120.0 * k, int(14.0 * k), int(5.0 * k), Color(0.06, 0.07, 0.16))
		hud.draw_string(font, lp, lt, HORIZONTAL_ALIGNMENT_CENTER, 120.0 * k, int(14.0 * k), Color(1, 1, 1))
		if bool(e["me"]):
			# 自己被扛：屏幕下方中间一条大的挣扎条 + 狂点提示，点一下闪一下
			var pul: float = 1.0 + 0.06 * tf
			var bw: float = 380.0 * k * pul   # 窄一点、高一点：别压到右下角大招键
			var br := Rect2(vs.x * 0.5 - bw * 0.5, vs.y - 230.0 * k, bw, 30.0 * k * pul)
			hud.draw_style_box(_flat(Color(0.10, 0.13, 0.24, 0.95), int(12.0 * k), Color(0.05, 0.06, 0.14), int(4.0 * k)), br.grow(4.0 * k))
			if f > 0.01:
				var fc: Color = Color(1.0, 0.78, 0.20).lerp(Color(0.40, 0.92, 0.36), f).lerp(Color(1, 1, 1), tf * 0.5)
				hud.draw_style_box(_flat(fc, int(10.0 * k), Color(0, 0, 0, 0), 0), Rect2(br.position, Vector2(br.size.x * f, br.size.y)))
			var pt: String = ZtLang.t(("狂点屏幕挣脱！ %d%%" if stew != null else "狂点屏幕复活！ %d%%") % int(round(f * 100.0)))
			var tp := Vector2(br.position.x, br.position.y - 12.0 * k)
			var tfs: int = int(30.0 * k * (1.0 + 0.05 * sin(clock * 14.0)))
			hud.draw_string_outline(font, tp, pt, HORIZONTAL_ALIGNMENT_CENTER, br.size.x, tfs, int(8.0 * k), Color(0.06, 0.07, 0.16))
			hud.draw_string(font, tp, pt, HORIZONTAL_ALIGNMENT_CENTER, br.size.x, tfs, Color(1.0, 0.95, 0.7))


func _draw_hud() -> void:
	if cam == null or chef.is_empty():
		return
	# hud 节点本身已收进安全区；这里的绘制仍用整屏坐标（头顶血条要跟着 3D 位置），所以把节点的偏移抵消掉
	hud.draw_set_transform(-hud.position, 0.0, Vector2.ONE)
	var ins4: Vector4 = _ins()
	# bars over heads, drawn flat so they stay crisp
	for r in rats:
		if not r["dead"] and not bool(r.get("under", false)) and not (jelly != null and jelly.crowd_on and jelly.flopping(r)):
			# 进化鼠：茧和叠罗汉更高，血条跟着抬高；钻在地下时不画
			var ev_up: float = 2.0 if String(r.get("evo", "")) == "cocoon" else (1.9 if int(r.get("stack", 0)) > 1 else 0.0)
			_bar(r["pos"] + Vector3(0, (((RAT_V2_H + 1.0) if ResourceLoader.exists(A + RAT_V2) else (C3_RAT_H + 1.0)) if _c3() else 1.85) + ev_up, 0), 66.0, float(r["hp"]) / float(r["max"]), Color(0.95, 0.25, 0.25))
	# 几个人挤在一起时头顶的名字和血条会叠成一团看不清：后画的往上错开一层
	var kb0: float = get_viewport().get_visible_rect().size.y / 720.0
	var used: Array = [] if _stew_hide_bar(chef) else [cam.unproject_position(chef["pos"] + Vector3(0, _hero_h() + 1.1 + _fat_up(chef), 0))]   # 自己变汤圆时头顶没条，别把扛我的人的条往上挤
	for b in bots:
		if float(b["down"]) <= 0.0 and not (int(b["team"]) == 1 and _hid(b)) and not _stew_hide_bar(b):
			var foe_b: bool = int(b["team"]) == 1
			var lift: float = 0.0
			for try in 3:
				var sp: Vector2 = cam.unproject_position(b["pos"] + Vector3(0, _hero_h() + 0.9 + lift + _fat_up(b), 0))
				var clash: bool = false
				for u in used:
					if absf((u as Vector2).x - sp.x) < 96.0 * kb0 and absf((u as Vector2).y - sp.y) < 40.0 * kb0:
						clash = true
						break
				if not clash:
					break
				lift += 0.85
			used.append(cam.unproject_position(b["pos"] + Vector3(0, _hero_h() + 0.9 + lift + _fat_up(b), 0)))
			var slim: bool = jelly != null and jelly.slim_bar(b)
			if slim:
				# 混战：只留一根细血条，名字、等级、数字都不画（血量看身上的果冻皮）
				_bar(b["pos"] + Vector3(0, _hero_h() + 0.9 + _fat_up(b), 0), 38.0, float(b["hp"]) / BOT_HP, Color(0.95, 0.25, 0.25) if foe_b else Color(0.30, 0.62, 1.0))
				continue
			var bp: Vector2 = _bar(b["pos"] + Vector3(0, _hero_h() + 0.9 + lift + _fat_up(b), 0), 64.0, float(b["hp"]) / BOT_HP, Color(0.95, 0.25, 0.25) if foe_b else Color(0.30, 0.62, 1.0))
			var kb: float = get_viewport().get_visible_rect().size.y / 720.0
			var fs: int = int(13.0 * kb)   # 照参考影片：别人头顶的名字和血条都很小，不抢人物
			var np2 := Vector2(bp.x - 90.0 * kb, bp.y - 6.0 * kb)
			hud.draw_string_outline(font, np2, ZtLang.t(String(b["name"])), HORIZONTAL_ALIGNMENT_CENTER, 180.0 * kb, fs, int(5.0 * kb), Color(0.06, 0.07, 0.16))
			hud.draw_string(font, np2, ZtLang.t(String(b["name"])), HORIZONTAL_ALIGNMENT_CENTER, 180.0 * kb, fs, Color(1.0, 0.62, 0.58) if foe_b else Color(0.70, 0.86, 1.0))
			_hp_num(bp, int(maxf(0.0, float(b["hp"])) * HP_SHOW * 100.0 / BOT_HP * 1.72), kb)
			_lv_badge(bp, 80.0, int(b.get("lv", 1)), kb * 0.8, -1.0, foe_b)   # 牌缩小到 0.8，条宽按 64 / 0.8 换算
			if jelly != null:
				_jelly_pips(Vector2(bp.x, bp.y + 12.0 * kb), jelly.stacks(b), jelly.need_stacks(b), kb)
	if stew != null or (jelly != null and not jelly.puds.is_empty()):
		_stew_bars()   # 足球变布丁也用这套挣扎条
	if brew != null:
		brew.draw_hud(hud, ins4)
	_team_hud_tick()
	if not bots.is_empty() and mode == "cheese" and not team_top:
		# 顶部对手队奶酪数：红色小牌，贴在我方计数右边
		var kt: float = get_viewport().get_visible_rect().size.y / 720.0
		var vsz: Vector2 = get_viewport().get_visible_rect().size
		var pr := Rect2(vsz.x * 0.5 + 138.0 * kt, (22.0 + ins4.y) * kt if false else 22.0 * kt + ins4.y, 118.0 * kt, 46.0 * kt)
		hud.draw_style_box(_flat(Color(0.86, 0.22, 0.18, 0.96), int(14.0 * kt), Color(0.06, 0.05, 0.12), int(3.0 * kt)), pr)
		var pt := Vector2(pr.position.x, pr.position.y + 33.0 * kt)
		hud.draw_string_outline(font, pt, "%d / %d" % [held_e, _goal_n()], HORIZONTAL_ALIGNMENT_CENTER, pr.size.x, int(26.0 * kt), int(6.0 * kt), Color(0.10, 0.05, 0.08))
		hud.draw_string(font, pt, "%d / %d" % [held_e, _goal_n()], HORIZONTAL_ALIGNMENT_CENTER, pr.size.x, int(26.0 * kt), Color(1, 1, 1))
	if chef["down"] <= 0.0 and not _stew_hide_bar(chef):
		var p: Vector2 = _bar(chef["pos"] + Vector3(0, ((_hero_h() + 1.1) if _c3() else 2.8) + _fat_up(chef), 0), 92.0, float(chef["hp"]) / 100.0, Color(0.3, 0.9, 0.3))
		if _c3():
			_lv_badge(p, 92.0, lv, get_viewport().get_visible_rect().size.y / 720.0, 1.0 if lv >= LV_MAX else xp / float(LV_NEED[lv]), false)
		if not bots.is_empty():
			_hp_num(p, int(maxf(0.0, float(chef["hp"])) * HP_SHOW), get_viewport().get_visible_rect().size.y / 720.0)
		if jelly != null and _c3():
			var kj: float = get_viewport().get_visible_rect().size.y / 720.0
			_jelly_pips(Vector2(p.x, p.y + 40.0 * kj), jelly.stacks(chef), jelly.need_stacks(chef), kj)
		for i in 3:
			if _c3():
				var k2: float = get_viewport().get_visible_rect().size.y / 720.0
				var sw: float = 31.0 * k2
				var sg := Rect2(p.x - 53.0 * k2 + (sw + 6.5 * k2) * float(i), p.y + 21.0 * k2, sw, 8.0 * k2)
				hud.draw_style_box(_flat(Color(0.10, 0.13, 0.24, 0.95), int(4.0 * k2), Color(0.05, 0.06, 0.14, 1.0), int(maxf(2.0, 2.0 * k2))), sg.grow(2.5 * k2))
				var fl: float = clampf(float(chef["ammo"]) - float(i), 0.0, 1.0)
				if fl > 0.05:
					hud.draw_style_box(_flat(Color(1.0, 0.62, 0.16), int(3.0 * k2), Color(0, 0, 0, 0), 0), Rect2(sg.position, Vector2(sw * fl, sg.size.y)))
				continue
			var seg := Rect2(p.x - 46.0 + 32.0 * float(i), p.y + 16.0, 28.0, 8.0)
			hud.draw_rect(seg.grow(2.0), Color(0.1, 0.12, 0.22, 0.9))
			var fill: float = clampf(float(chef["ammo"]) - float(i), 0.0, 1.0)
			hud.draw_rect(Rect2(seg.position, Vector2(28.0 * fill, 8.0)), Color(1.0, 0.6, 0.15))
	var vs0: Vector2 = get_viewport().get_visible_rect().size
	if mode == "cheese":
		# Soft-feathered glowing bubbly purple poison fog PNG frame matching Target #2!
		if FOG_FRAME and fog_overlay_tex != null and stew == null and brew == null:   # 把对手下锅没有毒雾，四角不画紫雾框
			var pulse_s: float = 1.0 + sin(clock * 2.2) * 0.018
			# 奶酪争霸 3D：毒雾边框放大一些，只压住四个角（和目标图一样），不盖住岛台和木箱
			var f_sz: Vector2 = vs0 * pulse_s * (1.26 if _c3() else 1.0)
			hud.draw_texture_rect(fog_overlay_tex, Rect2((vs0 - f_sz) * 0.5, f_sz), false)
		if team_top:
			_team_bars(vs0)
		else:
			var pill := Rect2(vs0.x * 0.5 - 130.0, 12.0 + ins4.y, 260.0, 62.0)
			hud.draw_style_box(_flat(Color(0.23, 0.14, 0.31, 0.9), 18, Color(0.11, 0.06, 0.16), 3), pill)
			var s_ic: Texture2D = _score_icon()
			if s_ic != null:
				hud.draw_texture_rect(s_ic, Rect2(pill.position + Vector2(22, 6), Vector2(54, 50)), false)
	elif mode == "soccer":
		# Dark rounded score & timer pill matching Target #1!
		var sp1 := Rect2(vs0.x * 0.5 - 128.0, 10.0 + ins4.y, 256.0, 58.0)
		hud.draw_style_box(_flat(Color(0.23, 0.14, 0.31, 0.9), 22, Color(0.11, 0.06, 0.16), 3), sp1)
		var sp2 := Rect2(vs0.x * 0.5 - 66.0, 68.0 + ins4.y, 132.0, 38.0)
		hud.draw_style_box(_flat(Color(0.23, 0.14, 0.31, 0.9), 16, Color(0.11, 0.06, 0.16), 3), sp2)
		# 踢球方向：改成 3D 地面上的长条（_ball_view 里的 kick_line），这里不再画 2D 箭头
		pass
	if team_top and chef.has("hp"):
		# 新顶部：左上不再放主角血条（血量在头顶），只把身上糖果加成写在蓝色进度条下面
		var ck2: int = int(round((_cheese_k(chef) - 1.0) * 100.0))
		if ck2 > 0:
			var bt2: String = ZtLang.t("攻击 +%d%%  血量 +%d%%" % [ck2, ck2])
			var bp2 := Vector2(96.0 + ins4.x, 76.0 + ins4.y)
			hud.draw_string_outline(font, bp2, bt2, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, 6, Color(0.20, 0.10, 0.02))
			hud.draw_string(font, bp2, bt2, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1.0, 0.88, 0.30))
	elif _c3() and mode != "guard" and chef.has("hp"):
		# 照目标影片：左上角奶酪图标 + 绿色血条（主厨生命，满值显示 20/20）
		var hb := Rect2(62.0 + ins4.x, 22.0 + ins4.y, 190.0, 32.0)
		hud.draw_style_box(_flat(Color(0.23, 0.14, 0.31, 0.95), 9, Color(0.11, 0.06, 0.16), 3), hb.grow(3.0))
		var hf: float = clampf(float(chef["hp"]) / 100.0, 0.0, 1.0)
		if hf > 0.02:
			hud.draw_style_box(_flat(Color(0.36, 0.86, 0.30), 7, Color(0, 0, 0, 0), 0), Rect2(hb.position, Vector2(hb.size.x * hf, hb.size.y)))
			hud.draw_style_box(_flat(Color(1, 1, 1, 0.30), 5, Color(0, 0, 0, 0), 0), Rect2(hb.position + Vector2(4, 3), Vector2(maxf(0.0, hb.size.x * hf - 8.0), 9.0)))
		var ht: String = "%d/20" % int(ceil(hf * 20.0))
		hud.draw_string_outline(font, hb.position + Vector2(0, 24), ht, HORIZONTAL_ALIGNMENT_CENTER, hb.size.x, 22, 6, Color(0.08, 0.10, 0.18))
		hud.draw_string(font, hb.position + Vector2(0, 24), ht, HORIZONTAL_ALIGNMENT_CENTER, hb.size.x, 22, Color(1, 1, 1))
		if mode == "cheese":   # 糖果争霸才显示糖果图标；足球等模式这里只留血条
			hud.draw_texture_rect(cheese_icon, Rect2(Vector2(12 + ins4.x, 6 + ins4.y), Vector2(62, 62)), false)
		var ck: int = int(round((_cheese_k(chef) - 1.0) * 100.0))
		if ck > 0:
			# 身上奶酪的加成（像荒野乱斗能量方块）：血条下面一行金字
			var bt: String = ZtLang.t("攻击 +%d%%  血量 +%d%%" % [ck, ck])
			hud.draw_string_outline(font, hb.position + Vector2(0, 58), bt, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, 6, Color(0.20, 0.10, 0.02))
			hud.draw_string(font, hb.position + Vector2(0, 58), bt, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1.0, 0.88, 0.30))
	if replay_mode:
		return   # 回放：不画摇杆和大招键（下面是回放自己的播放条）
	# 1:1 原图精裁高清单件按键 + 精确比例外环（坐标与半径按原图 2150x1201 像素对齐）
	var lh: Vector2 = move_from if move_id != -1 else _stick_home(true)
	if tex_joy_bg != null:
		hud.draw_texture_rect(tex_joy_bg, _jrect(lh, Vector2(88, 88), "move"), false)
	var lk: Vector2 = lh + joy * 46.0
	if tex_joy_knob != null:
		hud.draw_texture_rect(tex_joy_knob, _jrect(lk, Vector2(47, 47), "move"), false)
	# 攻击摇杆（照荒野乱斗）：底座固定在原位，摇杆头跟着手指拖到外圈边上；按下时底座亮一点
	var rh: Vector2 = _stick_home(false)
	if tex_atk_bg != null:
		var ra: float = 1.18 if aim_id != -1 else 1.0
		hud.draw_texture_rect(tex_atk_bg, _jrect(rh, Vector2(92, 92) * ra, "aim"), false)
	var rk: Vector2 = rh + aim * AIM_KNOB
	if tex_atk_knob != null:
		hud.draw_texture_rect(tex_atk_knob, _jrect(rk, Vector2(46, 46), "aim"), false)
	if mode == "soccer" and is_same(ball_holder, chef) and (ball_icon if ball_icon != null else cheese_icon) != null:
		# 照荒野乱斗：带球时攻击键换成球的图标（这一下是踢球，不是挥锅）
		hud.draw_texture_rect(ball_icon if ball_icon != null else cheese_icon, Rect2(rk - Vector2(40, 40), Vector2(80, 80)), false)
	var uh: Vector2 = _ult_home()
	var charge: float = clampf(float(chef["energy"]) / 100.0, 0.0, 1.0)
	var charged: bool = charge >= 1.0
	var pulse: float = 1.0 + (0.04 * sin(float(Time.get_ticks_msec()) * 0.008) if charged else 0.0)
	if tex_ult_bg != null:
		var br: float = 84.0 * pulse
		hud.draw_texture_rect(tex_ult_bg, _jrect(uh, Vector2(br, br), "ult"), false, Color(1, 1, 1, 1.0 if charged else (0.55 if _c3() else 0.78)))
	if tex_ult_knob != null:
		var kr: float = 44.0 * pulse
		hud.draw_texture_rect(tex_ult_knob, _jrect(uh, Vector2(kr, kr), "ult"), false, Color(1, 1, 1, 1.0) if (charged or not _c3()) else Color(0.72, 0.72, 0.78, 0.92))
	if _c3():
		# 大招充能环（这类对战手游的通用做法）：没充满时按钮压暗，外圈一段金色弧线显示充能进度；充满后整圈亮起并呼吸
		hud.draw_arc(uh, 58.0 * pulse, 0.0, TAU, 48, Color(0.10, 0.08, 0.05, 0.55), 9.0, true)
		if charge > 0.01:
			hud.draw_arc(uh, 58.0 * pulse, -PI * 0.5, -PI * 0.5 + TAU * charge, 48, Color(1.0, 0.86, 0.22) if charged else Color(1.0, 0.70, 0.16), 7.0, true)
		if charged:
			hud.draw_arc(uh, 66.0 * pulse, 0.0, TAU, 48, Color(1.0, 0.95, 0.60, 0.35 + 0.25 * sin(float(Time.get_ticks_msec()) * 0.008)), 4.0, true)
	if mode == "cheese" or _c3():
		# 外语按译文宽度缩字，居中在原来 56 像素的位置
		var ult_t: String = ZtLang.t("大招")
		var ult_fs: int = 24
		var ult_w: float = font.get_string_size(ult_t, HORIZONTAL_ALIGNMENT_LEFT, -1, ult_fs).x
		if ult_w > 96.0:
			ult_fs = maxi(13, int(24.0 * 96.0 / ult_w))
		hud.draw_string_outline(font, uh + Vector2(-60, 66), ult_t, HORIZONTAL_ALIGNMENT_CENTER, 120, ult_fs, 6, Color(0.22, 0.10, 0.02))
		hud.draw_string(font, uh + Vector2(-60, 66), ult_t, HORIZONTAL_ALIGNMENT_CENTER, 120, ult_fs, Color(1.0, 0.98, 0.88))


# ---------- the end

func _finish(win: bool) -> void:
	if over:
		return
	over = true
	won = win
	Engine.time_scale = 1.0
	if not art_legacy:
		if win and _c3() and not bots.is_empty():
			# 照新影片：镜头推近主厨，欢呼、烟花、「胜利！VICTORY」
			win_cam = true
			var zt := create_tween()
			zt.tween_property(self, "cam_dist", 0.52, 0.8).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			_big_banner("胜利！", Color(1.0, 0.86, 0.22), 70.0, 100, "victory")   # 放在上方，不挡主厨
			for hn in [hud, top_lab, sub_lab]:
				var ht := create_tween()
				ht.tween_property(hn, "modulate:a", 0.0, 0.22)
			_fireworks()
			var fw2 := create_tween()
			fw2.tween_interval(0.7)
			fw2.tween_callback(_fireworks)
		elif win and _c3():
			_big_banner("VICTORY!", Color(1.0, 0.86, 0.22), 112.0, 104, "victory")
			_fireworks()
			if chef.has("pos"):
				_fx_parts("coin", chef["pos"] + Vector3(0.0, 1.0, 0.0), 16, 8.5, 0.6, 1.4, -14.0, 70.0, 0.5)
		else:
			_big_banner("VICTORY!" if win else "失败", Color(1.0, 0.82, 0.18) if win else Color(0.85, 0.88, 0.95))
		if win and _c3():
			_confetti()
			_victory_hop()
		if win and chef.has("pos"):
			for k in 6:
				_burst(chef["pos"] + Vector3(randf_range(-3.0, 3.0), 1.0, randf_range(-2.0, 2.0)), Color(1.0, 0.85, 0.25) if k % 2 == 0 else Color(0.45, 0.85, 1.0), 14, 7.0)
	var stars_n: int = 0
	if win:
		stars_n = 1
		if mode == "guard":
			stars_n = 3 if lives * 10 >= lives_max * 9 else (2 if lives * 2 >= lives_max else 1)
		else:
			stars_n = 3 if match_t >= (140.0 if not bots.is_empty() else 80.0) else (2 if match_t >= (100.0 if not bots.is_empty() else 40.0) else 1)
	var reward: int = (60 + 30 * stars_n) if win else 15
	if evo != null:
		reward += evo.bonus()
		if demo:
			print(evo.report())
	# 奖杯：每个英雄各记各的（荒野乱斗结算左上「🏆 -5」），赢 +8，输 -3，不低于 0
	trophy_delta = 8 if win else -3
	print("ZTARENA mode=", mode, " stage=", stage, " ", "WON" if win else "LOST", " stars=", stars_n, " clock=", int(clock), " kills=", kills, " lives=", lives, " held=", held)
	if not demo:
		var cfg := ConfigFile.new()
		cfg.load(SAVE)
		cfg.set_value("wallet", "cheese", int(cfg.get_value("wallet", "cheese", 300)) + reward)
		var t_old: int = int(cfg.get_value("trophies", hero_id, 0))
		trophy_delta = maxi(t_old + trophy_delta, 0) - t_old
		cfg.set_value("trophies", hero_id, t_old + trophy_delta)
		cfg.save(SAVE)
		if mode != "guard":
			ZT_SKILL.record(win)   # 按输赢调玩家水平：下一局人机强弱、联机按水平匹配都用它
			cfg.load(SAVE)
		if win and mode == "guard" and big_map:
			# 赢下这一档难度，解锁下一档（菜单的选难度弹窗读这个）
			cfg.set_value("arena", "guard_diff_open", maxi(int(cfg.get_value("arena", "guard_diff_open", 1)), mini(diff + 1, _diff_max())))
			# 和荒野乱斗一样：赢了自动升到下一档（玩家可以在选模式卡上用左右箭头调回去）
			if diff >= int(cfg.get_value("arena", "guard_diff", 1)):
				cfg.set_value("arena", "guard_diff", mini(diff + 1, _diff_max()))
		var key: String = mode + "_stars"
		var got: Array = cfg.get_value("arena", key, [])
		while got.size() < STAGE_NAMES[mode].size():
			got.append(0)
		got[stage - 1] = maxi(int(got[stage - 1]), stars_n)
		cfg.set_value("arena", key, got)
		if win:
			cfg.set_value("arena", mode + "_open", maxi(int(cfg.get_value("arena", mode + "_open", 1)), stage + 1))
			cfg.set_value("pass", "xp", int(cfg.get_value("pass", "xp", 0)) + 40 + 20 * stars_n)
		# today's jobs on the pass page count battles, rats and cheese
		var today: String = Time.get_date_string_from_system()
		if String(cfg.get_value("tasks", "day", "")) != today:
			if cfg.has_section("tasks"):
				cfg.erase_section("tasks")
			cfg.set_value("tasks", "day", today)
		cfg.set_value("tasks", "battles", int(cfg.get_value("tasks", "battles", 0)) + 1)
		if evo != null:
			evo.save(cfg)
		cfg.set_value("tasks", "kills", int(cfg.get_value("tasks", "kills", 0)) + kills)
		cfg.set_value("tasks", "cheese", int(cfg.get_value("tasks", "cheese", 0)) + held)
		cfg.save(SAVE)
	if rec != null:
		rec.call("finish", win)   # 存进战绩和回放（scripts/zt_replay_rec.gd）
	_sfx("win" if win else "boom")
	if _c3() and not bots.is_empty():
		_result_board(win, reward, 2.8 if win else 1.2)
		if demo:
			var bye2 := create_tween()
			bye2.tween_interval(5.0)
			bye2.tween_callback(get_tree().quit)
		return
	var shade := ColorRect.new()
	shade.color = Color(0.06, 0.16, 0.5, 0.0)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.add_child(shade)
	var card := Panel.new()
	card.add_theme_stylebox_override("panel", _flat(Color(0.12, 0.2, 0.5, 0.96), 28, Color(1, 1, 1, 0.5), 4))
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.position = Vector2(-290, -210)
	card.size = Vector2(580, 420)
	card.pivot_offset = Vector2(290, 210)
	card.scale = Vector2(0.7, 0.7)
	card.modulate.a = 0.0
	shade.add_child(card)
	var head := _text(64, Color(1.0, 0.86, 0.25) if win else Color(0.85, 0.88, 1.0), 16)
	head.text = "胜利！" if win else "失败"
	if mode == "guard" and big_map:
		# 荒野乱斗打机器人模式的结算标题：「CHALLENGE: INSANE V CLEARED!」
		head.text = ("「%s」已完成！" % String(_gd(diff)["name"])) if win else ("「%s」失败" % String(_gd(diff)["name"]))
		head.add_theme_font_size_override("font_size", 50)
	head.position = Vector2(0, 22)
	head.size = Vector2(580, 84)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	card.add_child(head)
	var tw := create_tween()
	if win and _c3():
		# 先让 VICTORY 大字、彩带和主厨的胜利跳跃露出来，再盖上结算面板
		tw.tween_interval(1.1)
	tw.tween_property(shade, "color:a", 0.72, 0.22).set_trans(Tween.TRANS_CUBIC)
	tw.parallel().tween_property(card, "modulate:a", 1.0, 0.12)
	tw.parallel().tween_property(card, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for i in 3:
		var star := _text(84, Color(1.0, 0.84, 0.2) if i < stars_n else Color(0.3, 0.36, 0.6), 14)
		star.text = "★"
		star.position = Vector2(140 + 100 * i, 104)
		star.size = Vector2(100, 100)
		star.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		star.pivot_offset = Vector2(50, 50)
		star.scale = Vector2(2.2, 2.2)
		star.modulate.a = 0.0
		card.add_child(star)
		tw.tween_property(star, "modulate:a", 1.0, 0.05).set_delay(0.12)
		tw.parallel().tween_property(star, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var info := _text(28, Color(1, 1, 1), 8)
	info.text = ("守住了 %d/%d · 击退 %d 只" % [maxi(lives, 0), lives_max, kills]) if mode == "guard" else (("下锅 %d 个" % held) if stew != null else ("得分 %d · 出菜 %d 道" % [held, int(brew.stat["dish"])]) if brew != null else ("奶酪 %d 块 · 击退 %d 只" % [held, kills]))
	info.position = Vector2(0, 214)
	info.size = Vector2(580, 40)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	card.add_child(info)
	var pay := _text(30, Color(1.0, 0.9, 0.35), 8)
	pay.text = "奶酪 +%d" % reward
	pay.position = Vector2(0, 256)
	pay.size = Vector2(580, 40)
	pay.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	card.add_child(pay)
	var x: float = 50.0
	for it in [["再来一局", Color(0.25, 0.62, 0.98), "again"], ["返回大厅", Color(1.0, 0.78, 0.16), "home"]]:
		var b := Button.new()
		b.text = String(it[0])
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_override("font", font)
		b.add_theme_font_size_override("font_size", 30)
		b.add_theme_color_override("font_color", Color(1, 1, 1))
		b.add_theme_color_override("font_outline_color", Color(0.1, 0.08, 0.2))
		b.add_theme_constant_override("outline_size", 10)
		for st in ["normal", "hover", "pressed"]:
			var jsb: StyleBox = JellySkin.button(it[1], Vector2(230, 78), st)   # 果冻按钮图（没图时退回平涂）
			if jsb != null:
				b.add_theme_stylebox_override(st, jsb)
				continue
			var sb := _flat(it[1], 18, Color(0.06, 0.08, 0.16), 5)
			sb.border_width_bottom = 11
			b.add_theme_stylebox_override(st, sb)
		b.position = Vector2(x, 318)
		b.size = Vector2(230, 78)
		b.pivot_offset = Vector2(115, 39)
		b.button_down.connect(_squash.bind(b, true))
		b.button_up.connect(_squash.bind(b, false))
		b.pressed.connect(_after.bind(String(it[2])))
		card.add_child(b)
		x += 250.0
	if demo:
		var bye := create_tween()
		bye.tween_interval(2.5)
		bye.tween_callback(get_tree().quit)


func _after(what: String) -> void:
	_go("res://zt_arena.tscn" if what == "again" else "res://zt_menu.tscn")


func _leave() -> void:
	_sfx("click")
	_go("res://zt_menu.tscn")


func _go(scene: String) -> void:
	Engine.time_scale = 1.0
	veil.move_to_front()
	var tw := create_tween()
	tw.tween_property(veil, "modulate:a", 1.0, 0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_callback(get_tree().change_scene_to_file.bind(scene))


# ---------- self-play, for the recorded runs

func _demo(_dt: float) -> void:
	if stew != null:
		stew.demo(_dt)
		return
	if brew != null:
		brew.demo(_dt)
		return
	if king != null and king.demo(_dt):
		return
	if swap != null and swap.demo(_dt):
		return
	if jelly != null and jelly.demo(_dt):
		return   # 演示：去捡辣椒 / 冰沙、踩躺着的人弹起来
	if fat_show >= 0.0 and mode == "cheese" and not fat_doors.is_empty():
		_fat_show_demo(_dt)
		return
	if demo_idle:
		joy = Vector2.ZERO
		return
	var here: Vector3 = chef["pos"]
	var goal: Vector3 = here
	var stop: float = 2.2
	var fight: Dictionary = _nearest_rat(here, 40.0)
	if mode == "guard":
		# 演示：有老鼠在啃奶酪台就先回去救（真人玩家也会这样），否则照旧先建塔再迎击
		for rr in rats:
			if not rr["dead"] and bool(rr.get("chew", false)):
				fight = rr
				break
		if not fight.is_empty() and bool(fight.get("chew", false)):
			goal = fight["pos"]
		# spend on the nearest empty pad first, then go and meet the rats
		var want_pad: int = -1
		var best: float = 999.0
		for i in pads.size():
			if pads[i]["tower"] == null and pads[i]["pos"].distance_to(here) < best:
				best = pads[i]["pos"].distance_to(here)
				want_pad = i
		# 大地图上老鼠几乎一直在附近：钱够两座塔就先去建，不再等到身边没老鼠
		if want_pad != -1 and gold >= 60 and (fight.is_empty() or fight["pos"].distance_to(here) > 5.0 or (big_map and gold >= 120)):
			goal = pads[want_pad]["pos"]
			stop = 1.9
			if best < 2.25:
				build_pad = want_pad
				_build(["chili", "honey", "meat"][want_pad % 3])
		elif want_pad == -1 and big_map and (fight.is_empty() or fight["pos"].distance_to(here) > 4.0):
			# 炮塔位都建满了：钱够就去升级最近的一座
			var up_i: int = -1
			var up_d: float = 999.0
			for i in pads.size():
				var tt = pads[i]["tower"]
				if tt != null and int(tt.get("lv", 1)) < TOWER_LV_MAX and gold >= _up_cost(tt) and pads[i]["pos"].distance_to(here) < up_d:
					up_d = pads[i]["pos"].distance_to(here)
					up_i = i
			if up_i != -1:
				goal = pads[up_i]["pos"]
				stop = 1.9
				if up_d < 2.25:
					up_pad = up_i
					_upgrade_tower()
			elif not fight.is_empty():
				goal = fight["pos"]
		elif not fight.is_empty():
			goal = fight["pos"]
	elif mode == "soccer":
		# 演示：没球就去拿球，拿到球就往对方球门带，近了射门；对手带球就去堵他
		var hwx: float = float(COLS) * CELL * 0.5
		stop = 0.3
		if is_same(ball_holder, chef):
			goal = Vector3(hwx - 1.0, 0.0, clampf(here.z * 0.5, -2.0, 2.0))
			if hwx - here.x < 8.0 and chef["state"] != "attack":
				atk_dir = Vector3(hwx, 0.0, randf_range(-1.5, 1.5)) - here
				atk_buf = 0.12
			fight = {}
		elif not ball_holder.is_empty() and _ball_team(ball_holder) == 0:
			goal = (ball_holder["pos"] as Vector3) + Vector3(3.0, 0.0, 3.0)
			stop = 1.0
		else:
			goal = ball_pos
			var foe_b: Dictionary = {}
			for ob in bots:
				if int(ob["team"]) == 1 and float(ob["down"]) <= 0.0 and here.distance_to(ob["pos"]) < REACH - 0.3:
					foe_b = ob
			fight = foe_b
	else:
		var near_c: Dictionary = {}
		var best_c: float = 999.0
		for ch in cheeses:
			if not ch["fly"] and Vector2(ch["pos"].x, ch["pos"].z).length() < safe_r - 1.0 and ch["pos"].distance_to(here) < best_c:
				best_c = ch["pos"].distance_to(here)
				near_c = ch
		if not fight.is_empty() and fight["pos"].distance_to(here) < 3.6:
			goal = fight["pos"]
		elif not near_c.is_empty():
			goal = near_c["pos"]
			stop = 0.4
		elif not fight.is_empty() and int(fight["carry"]) > 0:
			goal = fight["pos"]
		else:
			goal = _cell_pos(pot_cell) + Vector3(0, 0, 2.6)
		if Vector2(here.x, here.z).length() > safe_r - 1.5:
			goal = Vector3.ZERO
			stop = 0.5
	# walk there along the open cells
	var to: Vector3 = goal - here
	to.y = 0.0
	joy = Vector2.ZERO
	if to.length() > stop:
		var path_goal: Vector2i = _pos_cell(goal)
		var step: Vector3 = _walk_toward(path_goal, goal)
		joy = Vector2(step.x, step.z).normalized()
	if not fight.is_empty():
		var gap: Vector3 = fight["pos"] - here
		gap.y = 0.0
		if gap.length() < REACH - 0.3 and chef["state"] != "attack":
			atk_dir = gap
			atk_buf = 0.12
		if float(chef["energy"]) >= 100.0 and gap.length() < 4.6:
			want_ult = true


func _walk_toward(goal_cell: Vector2i, goal: Vector3) -> Vector3:
	# a short search from the goal back to the chef; step to the neighbour that is closer
	var from: Vector2i = _pos_cell(chef["pos"])
	if from == goal_cell:
		return goal - chef["pos"]
	var seen: Dictionary = {goal_cell: 0}
	var todo: Array = [goal_cell]
	var head: int = 0
	while head < todo.size() and not seen.has(from):
		var c: Vector2i = todo[head]
		head += 1
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if _inside(n) and not seen.has(n) and (not solid.has(n) or n == from):
				seen[n] = int(seen[c]) + 1
				todo.append(n)
	if not seen.has(from):
		return goal - chef["pos"]
	var best: Vector2i = from
	var best_d: int = int(seen[from])
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var n: Vector2i = from + d
		if seen.has(n) and int(seen[n]) < best_d and (not solid.has(n) or n == goal_cell):
			best_d = int(seen[n])
			best = n
	return _cell_pos(best) - chef["pos"]


# ---------- auto-fill AI teammates (4-player squad) & Cheese Soccer mode

func _spawn_allies() -> void:
	allies.clear()
	var count: int = maxi(1, team_ai_count) if not demo else 0
	if mode == "cheese" or _c3():
		# 新 3D 场景里的队友改由 _spawn_bots 生成（机甲主厨模型）
		# 奶酪争霸只保留玩家主厨一人，不再生成 AI 队友（旧的金色厨师）。守卫战和足球不变
		count = 0
	for i in count:
		var holder := Node3D.new()
		add_child(holder)
		var turn := Node3D.new()
		holder.add_child(turn)
		var inst: Node3D = load(A + "chef.glb").instantiate()
		turn.add_child(inst)
		_fit(inst, 0.96 if art_legacy else _hero_h() * 0.94)
		Outfit.apply(inst, "gold" if i % 2 == 0 else "flame")
		_contact_shadow(holder, 1.8)
		holder.add_child(_ring(Color(0.35, 0.95, 0.65, 0.85), 0.72, 0.08))
		var p: Vector3 = chef["pos"] + Vector3(-2.0, 0.0, (float(i) - 0.5) * 2.4)
		holder.position = p
		var al_anim: AnimationPlayer = inst.find_child("AnimationPlayer", true, false)
		if al_anim != null and not art_legacy:
			for an in al_anim.get_animation_list():
				al_anim.get_animation(an).loop_mode = Animation.LOOP_LINEAR if (an == "walk" or an == "idle") else Animation.LOOP_NONE
		allies.append({"node": holder, "turn": turn, "pos": p, "cd": 0.4, "yaw": 0.0, "anim": al_anim, "inst": inst})


func _allies(dt: float) -> void:
	for al in allies:
		al["cd"] = maxf(0.0, float(al["cd"]) - dt)
		var target_pos: Vector3 = chef["pos"] + Vector3(-2.0, 0.0, 1.8)
		var best_rat: Dictionary = _nearest_rat(al["pos"], 9.5)
		if not best_rat.is_empty():
			target_pos = best_rat["pos"]
		var diff: Vector3 = target_pos - al["pos"]
		diff.y = 0.0
		if diff.length() > 1.8:
			var step: Vector3 = diff.normalized() * 5.2 * dt
			al["pos"] = _push_out(al["pos"] + step, 0.55)
			al["node"].position = al["pos"]
			if art_legacy:
				al["yaw"] = atan2(diff.x, diff.z)
			else:
				al["yaw"] = lerp_angle(float(al["yaw"]), atan2(diff.x, diff.z), 1.0 - exp(-dt * 12.0))
			al["turn"].rotation.y = al["yaw"]
			_ally_anim(al, "walk", 5.2)
		elif not best_rat.is_empty() and float(al["cd"]) <= 0.0:
			al["cd"] = 0.78
			var push: Vector3 = (best_rat["pos"] - al["pos"]).normalized() * 5.0
			hit_tag = "melee"
			hit_from = al["pos"]
			_hurt(best_rat, 22.0, push, false)
			hit_tag = ""
			hit_from = Vector3.INF
			_slash(al["pos"], float(al["yaw"]), Color(0.45, 0.95, 1.0), 2.3)
			_ally_anim(al, "attack", 0.0)
		else:
			_ally_anim(al, "idle", 0.0)


func _ally_anim(al: Dictionary, want: String, speed: float) -> void:
	var an: AnimationPlayer = al.get("anim", null)
	if art_legacy or an == null or not an.has_animation(want):
		return
	var cur: String = String(an.current_animation)
	if want == "attack":
		an.speed_scale = an.get_animation("attack").length / ATTACK_TIME
		an.play("attack", 0.05)
		return
	if cur == "attack" and an.is_playing():
		return
	if cur != want:
		an.play(want, 0.2)
	if want == "walk":
		var cycle_v: float = CHEF_STRIDE * (al["inst"] as Node3D).scale.x / an.get_animation("walk").length
		an.speed_scale = clampf(speed / maxf(0.01, cycle_v), 0.45, 3.2)
	else:
		an.speed_scale = 1.0


# ---------- 3v3 人机（2026-12-09）：队友和对手的空位都由电脑补齐。只在新 3D 场景里生效，--map=2d 保持原样
# 现在只有机甲主厨一个角色模型，所以人机都用它：队友原色蓝甲，对手换成红甲（同一模型同一贴图，着色器里换色）

const BOT_NAMES: Array = ["番茄小厨", "锅铲达人", "辣椒酱酱", "奶酪猎手", "蜂蜜罐罐", "煎蛋侠", "饺子王", "胡椒粉", "寿司卷卷", "炸鸡腿"]
const BOT_HP: float = 120.0
# 脱战回血（照荒野乱斗官方 wiki 新手指南：3 秒没攻击也没挨打，就每秒回最大血量的 13%；走动不打断，所有模式都有）
const REGEN_DELAY: float = 3.0
const REGEN_TICK: float = 1.0
const REGEN_PCT: float = 0.13


func _regen(u: Dictionary, max_hp: float, dt: float) -> void:
	u["calm"] = float(u.get("calm", 0.0)) + dt
	if float(u["hp"]) >= max_hp or float(u["calm"]) < REGEN_DELAY:
		u["regen_t"] = 0.0
		return
	u["regen_t"] = float(u.get("regen_t", 0.0)) - dt
	if float(u["regen_t"]) > 0.0:
		return
	u["regen_t"] = REGEN_TICK
	var add: float = minf(max_hp * REGEN_PCT, max_hp - float(u["hp"]))
	u["hp"] = float(u["hp"]) + add
	if demo:
		print("ZTREGEN ", "chef" if is_same(u, chef) else String(u.get("name", "?")), " +", snappedf(add, 0.1), " hp=", snappedf(float(u["hp"]), 0.1), " t=", snappedf(clock, 0.1), " f=", Engine.get_frames_drawn())
	# 头顶飘绿色 +N（数字和头顶血量数字同一换算），敌方人机也显示，和荒野乱斗一样
	var shown: float = add * HP_SHOW
	if not is_same(u, chef):
		shown *= 100.0 / BOT_HP * 1.72
	_pop_heal((u["pos"] as Vector3) + Vector3(0, 1.5, 0), "+" + str(int(shown)))


# 2026-12-10 用户提醒：交接 ZIP 里本来就有另外几个带骨骼的角色（walk / attack / die）。队友用厨师一方，对手用老鼠一方；文件缺了就退回机甲主厨
# 2026-12-10：kitchen/m 的角色原来只有走路动作，跑起来脚底打滑 50–88%。assets/zt/bots/ 是同一批模型补了 run/idle/hit/cheer 的新文件（旧文件保留）
# 新英雄接入（2026-12-10）：英雄线程按 tools/hero_pipeline 流程交付的角色，每个一份 hero.json。
# 加一个英雄只需在 HERO_DEFS 里加一行；凡是上场模型路径等于某个英雄的 model，就自动用英雄着色、英雄动作和它自己的弹道
const HERO_DEFS: Array = [
	"res://assets/zt/heroes/wine_cannon/hero.json",
	"res://assets/zt/heroes/captain_wobble/hero.json",   # 甜品英雄（2026-12-12）
	"res://assets/zt/heroes/madame_brulee/hero.json",   # 甜品英雄（2026-12-12）
	"res://assets/zt/heroes/jelly_jab/hero.json",   # 甜品英雄（2026-12-12）
	"res://assets/zt/heroes/fizzy/hero.json",   # 甜品英雄（2026-12-12）
	"res://assets/zt/heroes/grandpa_fruitcake/hero.json",   # 甜品英雄（2026-12-12）
	"res://assets/zt/heroes/brain_freeze/hero.json",   # 甜品英雄（2026-12-12）
	"res://assets/zt/heroes/molten/hero.json",   # 甜品英雄（2026-12-12）
	"res://assets/zt/heroes/floss/hero.json",   # 甜品英雄（2026-12-12）
]
var hero_defs: Dictionary = {}   # 模型路径 -> hero.json 内容
var hero_defs_ok: bool = false
var chef_model: String = ""     # 玩家模型路径（顶部头像用）
var team_ui: Array = []          # 顶部两侧头像格：[{panel, pic, num, dim, cd, who}]
var team_built: bool = false
var team_top: bool = false       # 3v3 顶部改成两条队伍进度条（学参考影片）
var chef_hero: Dictionary = {}   # 玩家这局用的新英雄（大厅写入 Engine meta zt_hero_json，或测试参数 --hero=路径）；空 = 机甲主厨
var hero_arg: String = ""
const BOT_ALLY_MODELS: Array = ["res://assets/zt/hero_flame.glb", "res://assets/zt/heroes/wine_cannon/wine_cannon.glb", "res://assets/zt/bots/cat.glb", "res://assets/zt/bots/chef_apron.glb", "res://assets/zt/bots/chef_toon.glb"]
const DESSERT_BOT_DEFS: Array = ["res://assets/zt/heroes/captain_wobble/hero.json", "res://assets/zt/heroes/madame_brulee/hero.json", "res://assets/zt/heroes/jelly_jab/hero.json", "res://assets/zt/heroes/fizzy/hero.json",
	"res://assets/zt/heroes/grandpa_fruitcake/hero.json", "res://assets/zt/heroes/brain_freeze/hero.json", "res://assets/zt/heroes/molten/hero.json", "res://assets/zt/heroes/floss/hero.json"]
var bot_dessert: Array = []   # 这局人机按位置用的甜品英雄模型（_spawn_bots 抽好；位置编号同 _make_bot）
const BOT_ENEMY_MODELS: Array = ["res://assets/zt/bots/king.glb", "res://assets/zt/bots/bomber.glb", "res://assets/zt/bots/shield.glb"]
const BOT_SPEED: float = 4.3
const ZT_SKILL = preload("res://scripts/pvp/zt_skill.gd")
const MIND = preload("res://scripts/pvp/zt_bot_mind.gd")   # 人机"演员"性格（反应、撤退、横移、失误……），--botraw 关掉对比
const BODY_GAP: float = 1.4   # 两个角色中心的最小距离
const BOT_RED := "shader_type spatial;\nuniform sampler2D tex : source_color, filter_linear_mipmap;\nvoid fragment() {\n\tvec3 c = texture(tex, UV).rgb;\n\tfloat sat = max(c.r, max(c.g, c.b)) - min(c.r, min(c.g, c.b));\n\tALBEDO = vec3(c.b, c.g * mix(1.0, 0.55, clamp(sat * 2.0, 0.0, 1.0)), c.r) * 0.94;\n\tROUGHNESS = 0.7;\n\tMETALLIC = 0.0;\n\tSPECULAR = 0.18;\n}\n"
var bot_red: Shader = null


func _team_hud_build() -> void:
	# 学参考影片的顶部：两条队伍进度条（左蓝右红，中间计时），两侧竖排每个人的头像（用各自 3D 模型拍的半身照）。
	# 头像下的小牌：奶酪争霸=身上带的糖果数；死了头像变灰、显示复活倒计时
	team_ui.clear()
	if not _c3() or mode == "guard" or bots.is_empty() or replay_mode:
		return
	team_top = mode == "cheese"
	if team_top and sub_lab != null:
		sub_lab.position.y = 16.0
		sub_lab.add_theme_font_size_override("font_size", 30)
		sub_lab.add_theme_color_override("font_color", Color(1, 1, 1))
	var por: Node = load("res://scripts/zt_portrait.gd").new()
	add_child(por)
	var who: Array = [chef]
	for b in bots:
		if int(b["team"]) == 0:
			who.append(b)
	for b in bots:
		if int(b["team"]) == 1:
			who.append(b)
	for w in who:
		var foe: bool = not is_same(w, chef) and int(w["team"]) == 1
		var pn := Panel.new()
		pn.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pn.size = Vector2(54, 54)
		var tc: Color = Color(0.93, 0.26, 0.33) if foe else Color(0.25, 0.62, 0.98)
		pn.add_theme_stylebox_override("panel", _flat(Color(0.23, 0.14, 0.31, 0.92), 12, tc.darkened(0.45), 3))
		ui.add_child(pn)
		var hi := Panel.new()   # 队伍色的底边厚度带（和果冻按钮一样的“底边深色带”）
		hi.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hi.position = Vector2(3, 40)
		hi.size = Vector2(48, 11)
		hi.add_theme_stylebox_override("panel", _flat(tc, 8, Color(0, 0, 0, 0), 0))
		pn.add_child(hi)
		var pic := TextureRect.new()
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		pic.position = Vector2(4, 3)
		pic.size = Vector2(46, 46)
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pn.add_child(pic)
		var mp: String = chef_model if is_same(w, chef) else String(w.get("model", ""))
		por.want(mp, pic)
		var dim := ColorRect.new()
		dim.color = Color(0.08, 0.04, 0.12, 0.62)
		dim.position = Vector2(3, 3)
		dim.size = Vector2(48, 48)
		dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dim.visible = false
		pn.add_child(dim)
		var cd := _text(26, Color(1, 1, 1), 6)
		cd.size = Vector2(54, 54)
		cd.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cd.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		dim.add_child(cd)
		cd.position = Vector2(-3, -3)
		var num := _text(20, Color(1, 1, 1), 6)
		num.size = Vector2(30, 26)
		num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		num.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var nb := Panel.new()
		nb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		nb.size = Vector2(30, 26)
		nb.add_theme_stylebox_override("panel", _flat(Color(1.0, 0.79, 0.24), 9, Color(0.42, 0.22, 0.05), 3))
		nb.add_child(num)
		num.add_theme_color_override("font_color", Color(0.30, 0.13, 0.04))
		num.add_theme_constant_override("outline_size", 0)
		pn.add_child(nb)
		nb.position = Vector2(-10, 34) if foe else Vector2(34, 34)
		if is_same(w, chef):
			pn.add_theme_stylebox_override("panel", _flat(Color(0.23, 0.14, 0.31, 0.92), 12, Color(1.0, 0.86, 0.30), 4))   # 自己：金边
		team_ui.append({"panel": pn, "pic": pic, "num": num, "nb": nb, "dim": dim, "cd": cd, "who": w, "foe": foe})


func _team_hud_tick() -> void:
	if not team_built and ui != null and sub_lab != null:
		team_built = true
		_team_hud_build()
	if team_ui.is_empty():
		return
	var ins4: Vector4 = _ins()
	var vs: Vector2 = get_viewport().get_visible_rect().size
	var li: int = 0
	var ri: int = 0
	var y0: float = (96.0 if team_top else 84.0) + ins4.y
	for t in team_ui:
		var pn: Panel = t["panel"]
		var w: Dictionary = t["who"]
		if bool(t["foe"]):
			pn.position = Vector2(vs.x - 14.0 - ins4.x - 54.0, y0 + 62.0 * float(ri))
			ri += 1
		else:
			pn.position = Vector2(14.0 + ins4.x, y0 + 62.0 * float(li))
			li += 1
		var dn: float = float(w.get("down", 0.0))
		(t["dim"] as ColorRect).visible = dn > 0.0
		(t["cd"] as Label).text = str(int(ceil(dn))) if dn > 0.0 else ""
		var c: int = int(w.get("carry", 0))
		(t["nb"] as Panel).visible = mode == "cheese" and stew == null and brew == null and c > 0
		(t["num"] as Label).text = str(c)


func _team_bars(vs: Vector2) -> void:
	# 顶部两条队伍进度条：左边我方蓝、右边对手红，中间留给计时（学参考影片的顶栏，配色用果冻规范）
	var ins4: Vector4 = _ins()
	var goal: float = float(maxi(_goal_n(), 1))
	var mine: float = float(held)
	var theirs: float = float(held_e)
	var top: float = 10.0 + ins4.y
	var half: float = vs.x * 0.5
	var lw: float = half - 86.0 - (14.0 + ins4.x)
	var lr := Rect2(14.0 + ins4.x, top, lw, 46.0)
	var rr := Rect2(half + 86.0, top, lw, 46.0)
	var ic: Texture2D = _score_icon()
	for side in 2:
		var r: Rect2 = lr if side == 0 else rr
		var col: Color = Color(0.25, 0.62, 0.98) if side == 0 else Color(0.93, 0.26, 0.33)
		var f: float = clampf((mine if side == 0 else theirs) / goal, 0.0, 1.0)
		hud.draw_style_box(_flat(Color(0.23, 0.14, 0.31, 0.94), 16, col.darkened(0.55), 4), r)
		var inner := Rect2(r.position + Vector2(56, 9), Vector2(r.size.x - 66 - 70, 26))
		if side == 1:
			inner.position.x = r.position.x + 80.0
		hud.draw_style_box(_flat(Color(0.12, 0.06, 0.17, 1.0), 10, Color(0, 0, 0, 0), 0), inner)
		if f > 0.01:
			var fw: float = maxf(20.0, inner.size.x * f)
			var fr := Rect2(inner.position, Vector2(fw, inner.size.y))
			if side == 1:
				fr.position.x = inner.end.x - fw
			hud.draw_style_box(_flat(col, 10, Color(0, 0, 0, 0), 0), fr)
			hud.draw_style_box(_flat(col.darkened(0.25), 10, Color(0, 0, 0, 0), 0), Rect2(fr.position + Vector2(0, fr.size.y - 7), Vector2(fr.size.x, 7)))
			hud.draw_style_box(_flat(Color(1, 1, 1, 0.38), 5, Color(0, 0, 0, 0), 0), Rect2(fr.position + Vector2(6, 4), Vector2(maxf(0.0, fr.size.x - 12), 6)))
		var ip := Vector2(r.position.x + 6, top - 2) if side == 0 else Vector2(r.end.x - 56, top - 2)
		if ic != null:
			hud.draw_texture_rect(ic, Rect2(ip, Vector2(50, 50)), false)
		var txt: String = "%d/%d" % [int(mine if side == 0 else theirs), int(goal)]
		var tp := Vector2(inner.end.x + 4, top + 33) if side == 0 else Vector2(r.position.x + 4, top + 33)
		hud.draw_string_outline(font, tp, txt, HORIZONTAL_ALIGNMENT_CENTER, 70, 26, 6, Color(0.10, 0.05, 0.14))
		hud.draw_string(font, tp, txt, HORIZONTAL_ALIGNMENT_CENTER, 70, 26, Color(1, 1, 1))


func _spawn_bots() -> void:
	bots.clear()
	if mode != "guard":
		var sk: float = ZT_SKILL.value()
		bot_k = [ZT_SKILL.ally_k(sk), ZT_SKILL.foe_k(sk)]
	if not _c3() or chef.is_empty():
		return
	var file: String = HERO_V5 if ResourceLoader.exists(A + HERO_V5) else HERO_V4 if ResourceLoader.exists(A + HERO_V4) else (HERO_V3 if ResourceLoader.exists(A + HERO_V3) else HERO_V2)
	if not ResourceLoader.exists(A + file):
		return
	var rg_n := RandomNumberGenerator.new()
	rg_n.randomize()
	var names: Array = MIND.names(rg_n, 6, "厨神%04d")   # 没走匹配界面时（测试、直接开战）也用和联机同一份昵称
	# 匹配界面定下的这局名单（第 0 个是玩家），有就用它，头顶名字和匹配时看到的一致
	var mn: Array = Engine.get_meta("zt_match_names", []) if Engine.has_meta("zt_match_names") else []
	if mn.size() >= 6 or (mode == "guard" and mn.size() >= 4):
		names = mn.slice(1)
	var cp: Vector3 = chef["pos"]
	var hw: float = float(COLS) * CELL * 0.5
	var ally_home: Array = [cp + Vector3(-1.6, 0, -2.6), cp + Vector3(-1.6, 0, 2.6), cp + Vector3(-3.4, 0, 0)]
	var enemy_home: Array = [Vector3(hw - 5.0, 0, 0), Vector3(hw - 3.4, 0, -2.6), Vector3(hw - 3.4, 0, 2.6)]
	var n_ally: int = 2
	var n_enemy: int = 3
	if mode == "cheese":
		# 对手出生点和我方关于金锅对称
		var pp: Vector3 = _cell_pos(pot_cell)
		var dx: float = maxf(3.0, pp.x - cp.x)
		enemy_home = [pp + Vector3(dx, 0, 0), pp + Vector3(dx + 1.6, 0, -2.6), pp + Vector3(dx + 1.6, 0, 2.6)]
	if mode == "guard":
		# 守卫战是合作打老鼠（4 人一队），没有对手厨师
		n_ally = 3
		n_enemy = 0
		ally_home = [Vector3(-3.0, 0, -1.6), Vector3(1.0, 0, 3.0), Vector3(6.0, 0, 0.4)]
		if big_map:
			# 大地图：三个队友分守上路、下路和奶酪台前
			ally_home = [Vector3(-13.0, 0, -7.0), Vector3(-13.0, 0, 7.0), Vector3(14.0, 0, 0.0)]
	elif mode == "soccer":
		ally_home = [Vector3(-3.0, 0, -2.4), Vector3(-hw + 4.0, 0, 1.0), Vector3(-5.0, 0, 2.4)]
		enemy_home = [Vector3(3.0, 0, 2.4), Vector3(5.5, 0, -2.4), Vector3(hw - 3.2, 0, 0.0)]
	# 果冻改版（2026-12-12）：人机队友和对手都从 8 个甜品英雄里抽，不和玩家撞、整局不重复（--oldbots 回到旧厨师）
	bot_dessert.clear()
	if not OS.get_cmdline_user_args().has("--oldbots"):
		var dp: Array = []
		for hp in DESSERT_BOT_DEFS:
			var dd: Dictionary = ZtHero.load_def(String(hp))
			var dm: String = String(dd.get("model", ""))
			if dm != "" and ResourceLoader.exists(dm) and dm != String(chef_hero.get("model", "")):
				dp.append(dm)
		dp.shuffle()
		bot_dessert = dp
	for i in n_ally:
		_make_bot(file, 0, i, ally_home[i], String(names[i]))
	for i in n_enemy:
		_make_bot(file, 1, i, enemy_home[i], String(names[3 + i]))


func _make_bot(file: String, team: int, idx: int, home: Vector3, bname: String) -> void:
	var holder := Node3D.new()
	add_child(holder)
	var turn := Node3D.new()
	holder.add_child(turn)
	var pool: Array = BOT_ALLY_MODELS if team == 0 else BOT_ENEMY_MODELS
	var own: String = String(pool[idx % pool.size()])
	var di: int = idx + (0 if team == 0 else (3 if mode == "guard" else 2))
	if di < bot_dessert.size():
		own = String(bot_dessert[di])
	elif team == 0 and not chef_hero.is_empty():
		# 玩家自己用了某个英雄时，队友不再出同一个：顺延到名单里后面的角色
		var free_pool: Array = pool.filter(func(pm): return String(pm) != String(chef_hero.get("model", "")))
		own = String(free_pool[idx % free_pool.size()])
	# 菜单 VS 界面可以指定这局每个位置用哪个模型：Engine meta zt_match_roster = [{name, model}, …]，
	# 第 0 项是玩家，接着是队友，再接着是对手；model 写 res:// 路径，没写或文件不存在就用默认顺序
	var ro: Array = Engine.get_meta("zt_match_roster", []) if Engine.has_meta("zt_match_roster") else []
	var ri: int = 1 + idx + (0 if team == 0 else (3 if mode == "guard" else 2))
	if ri < ro.size() and ro[ri] is Dictionary and ResourceLoader.exists(String((ro[ri] as Dictionary).get("model", ""))):
		own = String((ro[ri] as Dictionary)["model"])
	var has_own: bool = ResourceLoader.exists(own)
	var hdef: Dictionary = _hero_for(own)
	if OS.get_cmdline_user_args().has("--ccbots"):
		# 测试用：人机全部用捏角色的预设人物（看果冻身体在捏角色上的效果）
		var pr: Array = ZtCC.PRESETS[(idx * 3 + team * 7 + 1) % ZtCC.PRESETS.size()]
		hdef = ZtCC.make_def(pr[1], String(pr[0]))
		has_own = true
	var inst: Node3D = ZtHero.spawn(hdef) if not hdef.is_empty() else null
	ZtHero.battle_head(inst, hdef)
	if inst == null:
		hdef = {}
		inst = load(own if has_own else A + file).instantiate()
	turn.add_child(inst)
	_fit(inst, _hero_h() * 0.94 * float(hdef.get("fit_k", 1.0)))
	if not hdef.is_empty():
		pass   # 英雄自带着色（ZtHero.spawn 已换好），不再套通用材质
	elif has_own:
		_polish_pbr(inst, 1.0, 0.0, 0.70)
	elif team == 0:
		_polish_pbr(inst, 0.94, 0.0, 0.70)
	else:
		if bot_red == null:
			bot_red = Shader.new()
			bot_red.code = BOT_RED
		for mn in inst.find_children("*", "MeshInstance3D", true, false):
			var mi: MeshInstance3D = mn
			if mi.mesh == null:
				continue
			for si in mi.mesh.get_surface_count():
				var m0: Material = mi.get_active_material(si)
				if m0 is StandardMaterial3D and (m0 as StandardMaterial3D).albedo_texture != null:
					var sm := ShaderMaterial.new()
					sm.shader = bot_red
					sm.set_shader_parameter("tex", (m0 as StandardMaterial3D).albedo_texture)
					mi.set_surface_override_material(si, sm)
	var anim: AnimationPlayer = inst.find_child("AnimationPlayer", true, false)
	if anim != null:
		for an in anim.get_animation_list():
			anim.get_animation(an).loop_mode = Animation.LOOP_LINEAR if (an == "walk" or an == "idle" or an == "run") else Animation.LOOP_NONE
		_ensure_idle(anim)
	var stride_w: Dictionary = _measure_stride(inst, anim)
	if demo or OS.get_cmdline_user_args().has("--botlog"):
		print("ZTBOT ", own.get_file() if has_own else file, " stride=", stride_w)
	if anim != null:
		if anim.has_animation("idle"):
			anim.get_animation("idle").loop_mode = Animation.LOOP_LINEAR
			anim.play("idle")
	_contact_shadow(holder, 2.0)
	var rc: Color = Color(0.30, 0.62, 1.0, 0.95) if team == 0 else Color(1.0, 0.32, 0.26, 0.95)
	holder.add_child(_disc(Color(rc.r, rc.g, rc.b, 0.20), 0.8))
	holder.add_child(_ring(rc, 0.86, 0.1))
	var p: Vector3 = _push_out(home, 0.6)
	holder.position = p
	var yaw0: float = PI * 0.5 if team == 0 else -PI * 0.5
	turn.rotation.y = yaw0
	bots.append({"node": holder, "turn": turn, "inst": inst, "anim": anim, "team": team, "idx": idx, "name": bname, "home": p, "pos": p, "yaw": yaw0,
		"ps": _bot_persona(team), "model": own if has_own else A + file, "hp": BOT_HP, "down": 0.0, "safe": 1.0, "cd": randf_range(0.3, 0.9), "push": Vector3.ZERO, "carry": 0, "stuck": 0.0, "side_t": 0.0, "side": Vector3.ZERO, "atk_t": 0.0, "stride": stride_w, "hero": hdef})


func _bot_foe(b: Dictionary, reach: float) -> Dictionary:
	# 最近的对方目标：{"kind": "chef" / "bot" / "rat", "ref": ..., "pos": ...}
	# 人机有性格（b.ps）时不是死板地打最近的：残血的看起来更近（会追残血），正在打的人不随便换（真人会盯住一个人打）
	var best: Dictionary = {}
	var best_s: float = INF
	var pos: Vector3 = b["pos"]
	var ps: Dictionary = b.get("ps", {})
	var cur = b.get("tgt_ref", null)
	var cands: Array = []   # [kind, ref, hp 比例]
	if int(b["team"]) == 1:
		if float(chef["down"]) <= 0.0 and float(chef["safe"]) <= 0.0 and not _hid(chef):
			cands.append(["chef", chef, float(chef["hp"]) / 100.0])
		if mode == "cheese":
			# 奶酪争霸：小怪老鼠会来咬领先的队，对手队也要还手打老鼠
			for r in rats:
				if not r["dead"] and not bool(r.get("under", false)) and int(r.get("foe_team", -1)) != 0:
					cands.append(["rat", r, 1.0])
	else:
		for r in rats:
			if not r["dead"] and not bool(r.get("under", false)):
				cands.append(["rat", r, 1.0])
	for o in bots:
		if int(o["team"]) != int(b["team"]) and float(o["down"]) <= 0.0 and float(o["safe"]) <= 0.0 and not _hid(o):
			cands.append(["bot", o, float(o["hp"]) / BOT_HP])
	for c in cands:
		var cp: Vector3 = (c[1] as Dictionary)["pos"]
		var d: float = pos.distance_to(cp)
		if d >= reach:
			continue
		var sc: float = d
		if not ps.is_empty() and String(c[0]) != "rat":
			sc = MIND.target_score(ps, d, float(c[2]), cur != null and is_same(cur, c[1]))
		if sc < best_s:
			best_s = sc
			best = {"kind": "chef", "pos": cp} if String(c[0]) == "chef" else {"kind": String(c[0]), "ref": c[1], "pos": cp}
	return best


func _cheese_side(team: int, seen_only: bool = false) -> Array:
	# 一队里还站着的人（主厨算我方 0 队）；seen_only 时去掉藏在草里看不见的
	var out: Array = []
	if team == 0 and not chef.is_empty() and float(chef["down"]) <= 0.0 and not (seen_only and _hid(chef)):
		out.append(chef)
	for o in bots:
		if int(o["team"]) == team and float(o["down"]) <= 0.0 and not (seen_only and _hid(o)):
			out.append(o)
	return out


func _cheese_keeper(team: int) -> Dictionary:
	# 一队里"奶酪在谁身上"：对手按各自 carry 算最多的那个；我方奶酪是全队一起记的，算在主厨身上（主厨倒了就随便一个队友）
	var side: Array = _cheese_side(team)
	if side.is_empty():
		return {}
	if team == 0:
		return side[0]
	var best: Dictionary = side[0]
	for o in side:
		if int(o.get("carry", 0)) > int(best.get("carry", 0)):
			best = o
	return best


func _cheese_plan(b: Dictionary) -> Dictionary:
	# 返回 {goal, stop, engage(看到多远的敌人就打), chase(要不要追过去打), hunt}
	var team: int = int(b["team"])
	var pos: Vector3 = b["pos"]
	var mine: int = held if team == 0 else held_e
	var my_count: bool = (count_t if team == 0 else count_e) >= 0.0
	var their_count: bool = (count_e if team == 0 else count_t) >= 0.0
	var foes: Array = _cheese_side(1 - team, true)
	if my_count and not their_count:
		# 自己队凑够 10 块、在倒计时：别硬刚。带奶酪的人往自家后方躲开敌人，其他人护在他和最近的敌人中间
		var keeper: Dictionary = _cheese_keeper(team)
		var near_e: Dictionary = {}
		var nd: float = 1e9
		var kp: Vector3 = keeper["pos"] if not keeper.is_empty() else pos
		for f in foes:
			var d: float = kp.distance_to(f["pos"])
			if d < nd:
				nd = d
				near_e = f
		if is_same(keeper, b) or int(b.get("carry", 0)) >= 3:
			var away: Vector3 = (b["home"] as Vector3)
			if not near_e.is_empty():
				var dv: Vector3 = pos - (near_e["pos"] as Vector3)
				dv.y = 0.0
				if dv.length() > 0.1 and nd < 9.0:
					away = pos + dv.normalized() * 4.0
			var lim := Vector2(float(COLS) * CELL * 0.5 - 1.5, float(ROWS) * CELL * 0.5 - 1.5)
			away = Vector3(clampf(away.x, -lim.x, lim.x), 0.0, clampf(away.z, -lim.y, lim.y))
			if Vector2(away.x, away.z).length() > safe_r - 1.5:
				away = away.normalized() * maxf(1.0, safe_r - 1.5)   # 别躲进毒雾里
			# 附近有草丛就躲进草里（敌人看不见，照荒野乱斗的打法）
			var gbest: float = 7.0
			for gc in grass:
				var gp: Vector3 = _cell_pos(gc)
				if Vector2(gp.x, gp.z).length() > safe_r - 1.0:
					continue
				var gd: float = gp.distance_to(pos)
				if not near_e.is_empty() and gp.distance_to(near_e["pos"]) < 4.0:
					continue
				if gd < gbest:
					gbest = gd
					away = gp
			return {"goal": away, "stop": 0.6, "engage": 2.3, "chase": false}
		if not near_e.is_empty() and nd < 9.0:
			var guard_at: Vector3 = kp + ((near_e["pos"] as Vector3) - kp).normalized() * 2.4
			return {"goal": guard_at, "stop": 0.8, "engage": 5.0, "chase": nd < 5.5}
		return {"goal": kp + Vector3(-1.8 if team == 0 else 1.8, 0.0, (float(int(b["idx"])) - 0.5) * 3.0), "stop": 1.0, "engage": 4.0, "chase": false}
	if their_count:
		# 对方在倒计时：全队去找他们带奶酪最多的人抢回来
		var tk: Dictionary = _cheese_keeper(1 - team)
		if not tk.is_empty() and _hid(tk):
			# 带奶酪的人躲进草里了：去他最后藏身的那片草附近搜
			tk = {"pos": tk.get("seen_at", tk["pos"])}
		if not tk.is_empty():
			return {"goal": tk["pos"], "stop": 4.0 if _hero_ranged(b) else 1.6, "engage": 6.0, "chase": true, "hunt": true}
	# 平时：1 号偷偷绕开打架去捡奶酪；其他人边捡边打。身上奶酪多的对手人机（4 块以上）在领先时也会躲着点
	var idx: int = int(b["idx"])
	var careful: bool = team == 1 and int(b.get("carry", 0)) >= 4 and mine >= 6
	var sneak: bool = idx == 1 or careful
	var best: Vector3 = b["home"] if team == 1 else chef["pos"] + Vector3(-2.2, 0.0, (float(idx) - 0.5) * 4.0)
	var best_d: float = 30.0 if sneak else 14.0
	for ch in cheeses:
		if not ch["fly"]:
			var d: float = pos.distance_to(ch["pos"])
			if sneak:
				# 偷捡的人挑离敌人远的奶酪
				for f in foes:
					if (f["pos"] as Vector3).distance_to(ch["pos"]) < 4.0:
						d += 8.0
			if d < best_d:
				best_d = d
				best = ch["pos"]
	if sneak:
		return {"goal": best, "stop": 0.5, "engage": 2.3, "chase": false}
	return {"goal": best, "stop": 0.5, "engage": 4.0, "chase": true}


func _cheese_rat_foe(r: Dictionary, pos: Vector3) -> Dictionary:
	# 奶酪争霸的小怪老鼠是"扶弱"的：哪队奶酪多就去咬哪队（领先换了就跟着换）；两队一样多时谁近咬谁
	var lead: int = -1
	if held > held_e:
		lead = 0
	elif held_e > held:
		lead = 1
	var best: Dictionary = {}
	var best_d: float = 16.0 if lead >= 0 else 6.0
	var cands: Array = []
	for t in [0, 1]:
		if lead == -1 or lead == t:
			cands.append_array(_cheese_side(t, true))
	for u in cands:
		if float(u.get("safe", 0.0)) > 0.0:
			continue
		var d: float = pos.distance_to(u["pos"])
		if d < best_d:
			best_d = d
			best = {"kind": "chef" if is_same(u, chef) else "bot", "ref": u, "pos": u["pos"]}
	r["foe_team"] = lead
	return best


func _bush_tint(gh: Node3D) -> void:
	# 草丛比花坛矮一点、颜色亮一点，一眼能分清能藏人的草和挡路的花坛
	gh.scale = Vector3(1.0, 0.92, 1.0)


func _in_grass(pos: Vector3) -> bool:
	return grass.has(_pos_cell(pos))


func _hid(u: Dictionary) -> bool:
	# 这个人此刻对敌人是不是隐身的（_grass_tick 每帧算）
	return bool(u.get("hid", false))


func _grass_tick() -> void:
	if grass.is_empty():
		return
	var units: Array = []
	if not chef.is_empty():
		units.append(chef)
	units.append_array(bots)
	for u in units:
		var team: int = _ball_team(u)
		var hid: bool = float(u.get("down", 0.0)) <= 0.0 and _in_grass(u["pos"]) and float(u.get("calm", 9.0)) >= GRASS_SHOW_T
		if hid and mode == "soccer" and is_same(ball_holder, u):
			hid = false   # 球在手上看得见，持球人藏不住
		if hid:
			for o in units:
				if _ball_team(o) != team and float(o.get("down", 0.0)) <= 0.0 and (o["pos"] as Vector3).distance_to(u["pos"]) < GRASS_SEE_R:
					hid = false
					break
		if hid and team == 0:
			for r in rats:
				if not r["dead"] and (r["pos"] as Vector3).distance_to(u["pos"]) < GRASS_SEE_R:
					hid = false
					break
		u["hid"] = hid
		if not hid:
			u["seen_at"] = u["pos"]
		# 画面：对手藏进草里就看不见（连头顶血条一起，见 _draw_hud）；我方的人照常显示
		if team == 1 and float(u.get("down", 0.0)) <= 0.0 and not (stew != null and stew.is_dump(u)):
			(u["node"] as Node3D).visible = not hid   # 下锅模式里变成汤圆的人本体一直藏着，只显示汤圆
	# 我方的人在草里：那一格草变半透明，看得到自己（照荒野乱斗）
	for c in grass:
		var gh: Node3D = grass[c]
		var see_through: bool = false
		for u in units:
			if _ball_team(u) == 0 and float(u.get("down", 0.0)) <= 0.0 and (u["pos"] as Vector3).distance_to(gh.position) < 1.9:
				see_through = true
				break
		var want: float = 0.55 if see_through else 0.0
		if absf(float(gh.get_meta("tp", 0.0)) - want) > 0.01:
			gh.set_meta("tp", want)
			for mi in gh.find_children("*", "GeometryInstance3D", true, false):
				(mi as GeometryInstance3D).transparency = want


func _soccer_foe(b: Dictionary) -> Dictionary:
	# 足球里没带球的人机先盯对方持球人（10 米内），其次打身边 6 米内的对手
	if not ball_holder.is_empty() and _ball_team(ball_holder) != int(b["team"]):
		var hp_: Vector3 = ball_holder["pos"]
		if (b["pos"] as Vector3).distance_to(hp_) < 10.0 and float(ball_holder.get("safe", 0.0)) <= 0.0:
			if is_same(ball_holder, chef):
				return {"kind": "chef", "pos": hp_, "carrier": true}
			return {"kind": "bot", "ref": ball_holder, "pos": hp_, "carrier": true}
	return _bot_foe(b, 6.0)


func _bot_goal(b: Dictionary) -> Vector3:
	var pos: Vector3 = b["pos"]
	var team: int = int(b["team"])
	if mode == "soccer":
		var hw: float = float(COLS) * CELL * 0.5
		var gdir: float = 1.0 if team == 0 else -1.0
		var aim: Vector3 = Vector3(gdir * hw, 0.0, 0.0) - ball_pos
		aim.y = 0.0
		var behind: Vector3 = ball_pos
		var idx: int = int(b["idx"])
		var own_half: bool = ball_pos.x * gdir < 0.0
		if not ball_holder.is_empty():
			if is_same(ball_holder, b):
				# 自己带球：往对方球门冲，走中路略偏开对手
				return Vector3(gdir * (hw - 1.0), 0.0, clampf(pos.z * 0.5, -2.0, 2.0))
			var hp_: Vector3 = ball_holder["pos"]
			if _ball_team(ball_holder) == team:
				# 队友带球：在他前方侧面跟进，守门的留在后面
				if idx == 2:
					return Vector3(-gdir * (hw - 3.0), 0.0, clampf(hp_.z * 0.4, -2.0, 2.0))
				return Vector3(clampf(hp_.x + gdir * 3.0, -hw + 1.5, hw - 1.5), 0.0, clampf(hp_.z + (3.0 if idx == 0 else -3.0), -4.0, 4.0))
			# 对手带球：前两个去堵持球人（站到他和我方球门之间，而不是跟在屁股后面追），守门的在门前等，近了再上
			var own_g := Vector3(-gdir * hw, 0.0, 0.0)
			var cut: Vector3 = hp_ + (own_g - hp_).normalized() * minf(2.2, hp_.distance_to(own_g) * 0.5)
			if idx < 2 or hp_.distance_to(own_g) < 4.5:
				return cut if pos.distance_to(hp_) > 2.0 else hp_
			# 守门的站在门线前、挡在持球人和球门中间，射门打到身上就会被他接住
			return Vector3(-gdir * (hw - 1.8), 0.0, clampf(hp_.z * 0.45, -2.0, 2.0))
		if idx == 0:
			return behind
		if idx == 1:
			return behind if own_half else Vector3(-gdir * 3.0, 0.0, clampf(ball_pos.z, -3.5, 3.5))
		# 守门：站在自家门前，球靠近才上去
		if ball_pos.x * gdir < -(hw - 7.0):
			return behind
		return Vector3(-gdir * (hw - 3.0), 0.0, clampf(ball_pos.z * 0.6, -2.0, 2.0))
	if mode == "cheese":
		var best: Vector3 = b["home"] if team == 1 else chef["pos"] + Vector3(-2.2, 0.0, (float(int(b["idx"])) - 0.5) * 4.0)
		var best_d: float = 14.0
		for ch in cheeses:
			if not ch["fly"]:
				var d: float = pos.distance_to(ch["pos"])
				if d < best_d:
					best_d = d
					best = ch["pos"]
		return best
	# 守卫战：追最近的老鼠，没有老鼠就回自己的站位
	var nr: Dictionary = _nearest_rat(pos, 15.0 if big_map else 11.0)
	return nr["pos"] if not nr.is_empty() else b["home"]


func _bots(dt: float) -> void:
	for b in bots:
		var bj_flop: bool = jelly != null and jelly.frame(b, dt)
		if float(b["down"]) > 0.0:
			b["down"] = float(b["down"]) - dt
			if float(b["down"]) <= 0.0:
				if jelly != null:
					jelly.reset(b)
				b["hp"] = BOT_HP
				b["pos"] = b["home"]
				b["safe"] = 1.5
				b["flee"] = false
				b["tgt_ref"] = null
				b["push"] = Vector3.ZERO
				b["node"].position = b["pos"]
				b["node"].visible = true
				b["node"].scale = Vector3.ONE
				_bot_anim(b, "idle", 0.0)
			continue
		if bj_flop:
			b["atk_t"] = 0.0
			continue   # 果冻：被打瘫了
		if stew != null and stew.bot_frame(b, dt):
			continue
		if swap != null and swap.drive(b, dt):
			continue   # 换身汤：这个身体现在由玩家开
		b["cd"] = maxf(0.0, float(b["cd"]) - dt)
		b["safe"] = maxf(0.0, float(b["safe"]) - dt)
		_regen(b, BOT_HP, dt)
		b["atk_t"] = maxf(0.0, float(b["atk_t"]) - dt)
		var pos: Vector3 = b["pos"]
		var goal: Vector3 = _bot_goal(b)
		var stop_r: float = 0.5
		var hunt_b: bool = false
		var plan: Dictionary = {}
		if mode == "cheese":
			# 奶酪争霸看局势出手（用户 2026-12-10：像荒野乱斗宝石争霸那样灵活，不要一味硬刚）
			plan = stew.bot_plan(b, dt) if stew != null else (brew.bot_plan(b, dt) if brew != null else _cheese_plan(b))
			if king != null:
				var kp: Dictionary = king.bot_plan(b)
				if not kp.is_empty():
					plan = kp   # 收买鼠王：这个人机去喂鼠王
			goal = plan["goal"]
			stop_r = float(plan.get("stop", 0.5))
			hunt_b = bool(plan.get("hunt", false))
		if swap != null:
			var sp: Dictionary = swap.bot_plan(b)
			if not sp.is_empty():
				goal = sp["goal"]   # 换身汤：去捡汤 / 拿着汤去找人泼
				stop_r = float(sp.get("stop", 0.5))
				hunt_b = true
		if jelly != null and not (mode == "soccer" and is_same(ball_holder, b)):
			var pg: Vector3 = jelly.bot_pick(b)
			if pg != Vector3.INF:
				goal = pg   # 果冻冷热：附近有辣椒 / 冰沙就顺路去捡
				stop_r = 0.3
		var b_carry: bool = (mode == "soccer" and is_same(ball_holder, b)) or (stew != null and stew.carrying(b))
		var foe: Dictionary = _soccer_foe(b) if mode == "soccer" and not b_carry else _bot_foe(b, 5.0 if mode == "guard" else (2.6 if mode == "soccer" else float(plan.get("engage", 3.2))))
		# 演员层（用户 2026-12-12：人机要像真人）：反应时间、残血撤退、犹豫停顿。没有性格（--botraw）时全部跳过
		var hm: bool = not (b.get("ps", {}) as Dictionary).is_empty()
		var ps: Dictionary = b.get("ps", {})
		var fleeing: bool = false
		if hm:
			_bot_mind(b, dt, foe)
			fleeing = bool(b.get("flee", false)) and not b_carry
			if fleeing:
				goal = b.get("flee_goal", goal)
				stop_r = 0.6
				hunt_b = true
			elif foe.is_empty() and not b_carry and float(b.get("pz_t", 0.0)) > 0.0:
				goal = pos   # 犹豫一下：站住看看
				hunt_b = true
		var ready_hit: bool = not hm or float(b.get("react_t", 0.0)) <= 0.0
		var cd_before: float = float(b["cd"])
		if foe.is_empty() and (goal - pos).length() < 3.0 and not hunt_b and not (mode == "soccer" and goal.distance_to(ball_pos) < 1.6):
			# 没事做的时候不呆站：在站位附近小范围来回走动
			b["wob_t"] = float(b.get("wob_t", 0.0)) - dt
			if float(b["wob_t"]) <= 0.0:
				b["wob_t"] = randf_range(0.9, 2.0)
				var wa: float = randf() * TAU
				b["wob"] = Vector3(cos(wa), 0.0, sin(wa)) * randf_range(0.6, 1.8)
			goal += b.get("wob", Vector3.ZERO)
		if not foe.is_empty() and not b_carry:
			var fd: float = pos.distance_to(foe["pos"])
			if fd < 2.3 and float(b["cd"]) <= 0.0 and not _hero_ranged(b) and ready_hit:
				_bot_attack(b, foe)
			if fleeing:
				pass   # 撤退中：只在贴脸时还手，不追
			elif mode != "soccer" and (mode != "cheese" or bool(plan.get("chase", true))):
				goal = foe["pos"]
				stop_r = 4.0 if _hero_ranged(b) else 1.7
				if hm:
					var jk: Array = _bot_juke(b, dt, pos, goal, stop_r)
					goal = jk[0]
					stop_r = jk[1]
			elif mode == "soccer" and (bool(foe.get("carrier", false)) or fd < 4.5):
				# 足球（用户要求像荒野乱斗那样抢球要打）：对方带球就冲上去打他，把他打倒球就掉；
				# 球不在对方脚下时，身边 4.5 米内有对手也先打（追散球的 1 号除外，不然没人去捡球）
				var loose: bool = ball_holder.is_empty()
				if bool(foe.get("carrier", false)) or not (loose and int(b["idx"]) == 0):
					goal = foe["pos"]
					stop_r = 4.0 if _hero_ranged(b) else 1.5
		if not b_carry and float(b["cd"]) <= 0.0 and ready_hit:
			# 够不着近身时远程出手
			var far: Dictionary = _bot_foe(b, 7.5)
			if not far.is_empty() and _hero_ranged(b):
				# 远程英雄：不近身挥砍，任何距离都用自己的弹道（从炮口发射）
				if pos.distance_to(far["pos"]) <= float((b["hero"] as Dictionary)["projectile"].get("range", 7.0)) + 0.5:
					bot_atk_n[int(b["team"])] += 1
					_hero_fire(b, far)
			elif not far.is_empty() and pos.distance_to(far["pos"]) > 2.3:
				var fd2: Vector3 = far["pos"] - pos
				b["yaw"] = atan2(fd2.x, fd2.z) + _bot_aim_err(b)
				b["cd"] = 1.4 / float(bot_k[int(b["team"])])
				b["calm"] = 0.0
				b["atk_t"] = ATTACK_TIME
				_bot_anim(b, "attack", 0.0)
				bot_atk_n[int(b["team"])] += 1
				_bolt(pos, float(b["yaw"]), int(b["team"]), 14.0 * float(bot_k[int(b["team"])]), b, false)
		if b_carry and soccer_ball != null:
			b["carry_t"] = float(b.get("carry_t", 0.0)) + dt
			# 带球人机：离球门够近、或被对手贴身、或带太久，就朝球门射门（带一点左右偏差）
			var gx: float = (1.0 if int(b["team"]) == 0 else -1.0) * float(COLS) * CELL * 0.5
			var gd: float = absf(gx - pos.x)
			var pressed: bool = not foe.is_empty() and pos.distance_to(foe["pos"]) < 2.0
			# 被贴身时不管在哪都先把球踢出去（解围/传球），免得在自家门前被放倒丢球
			if gd < 8.5 or (pressed and float(b["carry_t"]) > 0.7) or float(b["carry_t"]) > 6.0:
				var kd: Vector3 = Vector3(gx, 0.0, randf_range(-2.0, 2.0)) - pos
				kd.y = 0.0
				if pressed and gd >= 8.5:
					# 解围：贴身的人挡在前面就往斜前方踢，别直接踢到他身上
					var fdir: Vector3 = (foe["pos"] as Vector3) - pos
					fdir.y = 0.0
					if fdir.length() > 0.05 and fdir.normalized().dot(kd.normalized()) > 0.4:
						var side: float = 1.0 if (pos.z < 0.0) else -1.0
						kd = kd.normalized().rotated(Vector3.UP, side * deg_to_rad(65.0))
				b["cd"] = 0.8
				b["atk_t"] = ATTACK_TIME
				b["yaw"] = atan2(kd.x, kd.z)
				b["carry_t"] = 0.0
				_bot_anim(b, "attack", 0.0)
				_ball_kick(b, kd, 15.0 if int(b["team"]) == 0 else 13.5)
		elif mode == "soccer":
			b["carry_t"] = 0.0
		if hm and float(b["cd"]) > cd_before + 0.01:
			# 真人不会掐着冷却秒按：出手间隔随机拉长一点，偶尔走神多等一会儿
			b["cd"] = MIND.gap(ps, float(b["cd"]), randf(), randf())
		var to: Vector3 = goal - pos
		to.y = 0.0
		var moving: bool = false
		if to.length() > stop_r:
			var dir: Vector3 = to.normalized()
			if float(b["side_t"]) > 0.0:
				b["side_t"] = float(b["side_t"]) - dt
				dir = (dir * 0.4 + b["side"]).normalized()
			# 起步有加速，不是一下子满速；出手时不急停，只是慢下来边走边打
			var v_want: float = BOT_SPEED * (0.4 if float(b["atk_t"]) > 0.0 else 1.0) * lerpf(0.88, 1.06, clampf((float(bot_k[int(b["team"])]) - 0.5) / 0.75, 0.0, 1.0)) * _fat_mv(b) * (stew.mv(b) if stew != null else 1.0) * (brew.spd(b) if brew != null else 1.0) * ((jelly.spd_k(b) * jelly.hop_spd(b)) if jelly != null else 1.0)
			# 越吃越胖：胖子前面 1.6 米是窄门就绕开（会卡两秒），除非要去的地方就在门里
			if int(b.get("carry", 0)) >= FAT.DOOR_N and not fat_doors.is_empty() and float(b["side_t"]) <= 0.0:
				var ahead: Vector2i = _pos_cell(pos + dir * 1.6)
				if fat_doors.has(ahead) and _pos_cell(goal) != ahead and not fat_doors.has(_pos_cell(pos)):
					b["side_t"] = 0.9
					b["side"] = Vector3(-dir.z, 0.0, dir.x) * (1.0 if (Vector3(-dir.z, 0.0, dir.x)).dot(goal - pos) >= 0.0 else -1.0)
			# 换方向是拐弯过去，不是瞬间折线；掉头时先减速
			var old_dir: Vector3 = b.get("vdir", dir)
			if old_dir.dot(dir) < -0.2:
				v_want *= 0.35
			var steer: Vector3 = old_dir.lerp(dir, 1.0 - exp(-dt * (9.0 if float(b.get("v", 0.0)) > 1.5 else 30.0) * (brew.acc() if brew != null else 1.0)))
			dir = steer.normalized() if steer.length() > 0.05 else dir
			b["v"] = lerpf(float(b.get("v", 0.0)), v_want, 1.0 - exp(-dt * 7.0))
			b["vdir"] = dir
			var spd: float = maxf(0.6, float(b["v"]))
			var np: Vector3 = _push_out(pos + dir * spd * dt, 0.55)
			var moved: float = Vector2(np.x - pos.x, np.z - pos.z).length()
			if moved < spd * dt * 0.4:
				b["stuck"] = float(b["stuck"]) + dt
				if float(b["stuck"]) > 0.3:
					# 被树篱或岛台挡住：往侧面绕一下
					b["stuck"] = 0.0
					b["side_t"] = 0.9
					b["side"] = Vector3(-dir.z, 0.0, dir.x) * (1.0 if randf() < 0.5 else -1.0)
			else:
				b["stuck"] = maxf(0.0, float(b["stuck"]) - dt)
			pos = np
			if float(b["atk_t"]) <= 0.0:
				b["yaw"] = lerp_angle(float(b["yaw"]), atan2(dir.x, dir.z), 1.0 - exp(-dt * 12.0))
			moving = true
		else:
			# 停下有减速：顺着原方向滑一小段再站住
			b["v"] = lerpf(float(b.get("v", 0.0)), 0.0, 1.0 - exp(-dt * 10.0))
			if float(b["v"]) > 0.3:
				pos = _push_out(pos + (b.get("vdir", Vector3.ZERO) as Vector3) * float(b["v"]) * dt, 0.55)
		var v_now: float = float(b.get("v", 0.0))
		moving = v_now > 0.8
		pos += b["push"] * dt
		b["push"] = (b["push"] as Vector3).lerp(Vector3.ZERO, 1.0 - exp(-dt * 9.0))
		# 角色之间有边界（用户要求：碰到不能叠在一起、不能粘住）。每个角色半径 0.7 米，中心距不小于 1.4 米；
		# 人机之间各让一半，人机和主厨之间人机让七成、主厨让三成（主厨也不能穿过人机）；每帧最多推 0.3 米，避免瞬移
		var cg: Vector3 = pos - chef["pos"]
		cg.y = 0.0
		var gap_c: float = _fat_gap(b, chef)
		if float(chef.get("down", 0.0)) <= 0.0 and not chef.has("fl") and cg.length() < gap_c:
			var cn: Vector3 = cg.normalized() if cg.length() > 0.001 else Vector3(1, 0, 0).rotated(Vector3.UP, float(b["idx"]) * 2.1 + float(b["team"]))
			var ov: float = minf(gap_c - cg.length(), 0.3)
			_fat_bump(b, chef, -cn)
			_fat_bump(chef, b, cn)
			pos += cn * ov * 0.7
			chef["pos"] = _push_out(chef["pos"] - cn * ov * 0.3, 0.6)
		for o in bots:
			if not is_same(o, b) and float(o["down"]) <= 0.0 and not o.has("fl"):
				var gap: Vector3 = pos - o["pos"]
				gap.y = 0.0
				var gap_o: float = _fat_gap(b, o)
				if gap.length() < gap_o:
					var gn: Vector3 = gap.normalized() if gap.length() > 0.001 else Vector3(1, 0, 0).rotated(Vector3.UP, float(b["idx"]) * 2.1 + float(b["team"]))
					var ov2: float = minf(gap_o - gap.length(), 0.3)
					_fat_bump(b, o, -gn)
					pos += gn * ov2 * 0.5
					o["pos"] = _push_out((o["pos"] as Vector3) - gn * ov2 * 0.5, 0.55)
					(o["node"] as Node3D).position = (o["pos"] as Vector3) + Vector3(0.0, jelly.hop_y(o) if jelly != null else 0.0, 0.0)
		pos = _push_out(pos, 0.55)
		b["pos"] = pos
		b["node"].position = pos + Vector3(0.0, jelly.hop_y(b) if jelly != null else 0.0, 0.0)
		_fat_door_fx(b)
		b["yaw_show"] = lerp_angle(float(b.get("yaw_show", b["yaw"])), float(b["yaw"]), 1.0 - exp(-dt * 13.0))
		_lively(b, b["turn"], dt, v_now, float(b["yaw_show"]), (1.0 - float(b["atk_t"]) / ATTACK_TIME) if float(b["atk_t"]) > 0.0 else -1.0)
		if float(b.get("spin", 0.0)) > 0.0:
			# 打倒人后原地转一圈、蹦一下（真人玩家常这样得意一下）
			b["spin"] = maxf(0.0, float(b["spin"]) - dt / 0.55)
			var sp_k: float = 1.0 - float(b["spin"])
			(b["turn"] as Node3D).rotation.y += TAU * (sp_k * sp_k * (3.0 - 2.0 * sp_k))
			(b["turn"] as Node3D).position.y += sin(sp_k * PI) * 0.45
		if float(b["atk_t"]) <= 0.0:
			_bot_anim(b, "walk" if moving else "idle", v_now)
		if mode == "cheese":
			for ch in cheeses.duplicate():
				if not ch["fly"] and ch["pos"].distance_to(pos) < 1.0:
					ch["node"].queue_free()
					cheeses.erase(ch)
					if int(b["team"]) == 0:
						held += 1
						b["carry"] = int(b["carry"]) + 1
						_pop(pos + Vector3(0, 1.4, 0), "+1", Color(1.0, 0.9, 0.3), false)
					else:
						b["carry"] = int(b["carry"]) + 1
						held_e += 1
					break


# ---------- 人机"演员"层（用户 2026-12-12：匹配不到真人时人机要像真人玩家，不能一眼识破）
# 性格数字在 scripts/pvp/zt_bot_mind.gd（联机服务器的补位人机用同一份）。--botraw 关掉，回到原来的打法对比
func _bot_persona(team: int) -> Dictionary:
	if OS.get_cmdline_user_args().has("--botraw"):
		return {}
	var rg := RandomNumberGenerator.new()
	rg.randomize()
	var s: float = clampf((float(bot_k[team]) - 0.5) / 0.75, 0.0, 1.0)
	return MIND.persona(rg, s)


func _bot_mind(b: Dictionary, dt: float, foe: Dictionary) -> void:
	var ps: Dictionary = b["ps"]
	var pos: Vector3 = b["pos"]
	# 1) 反应时间：换了新目标要先"看见"一会儿才出手；目标丢了 1 秒以上，下一个算新目标
	b["react_t"] = maxf(0.0, float(b.get("react_t", 0.0)) - dt)
	if foe.is_empty():
		b["lost_t"] = float(b.get("lost_t", 0.0)) + dt
		if float(b["lost_t"]) > 1.0:
			b["tgt_ref"] = null
	else:
		b["lost_t"] = 0.0
		var ref = foe.get("ref", chef if String(foe["kind"]) == "chef" else null)
		var cur = b.get("tgt_ref", null)
		if cur == null or not is_same(cur, ref):
			if cur == null:
				b["react_t"] = float(ps["react"]) * randf_range(0.8, 1.3)
			else:
				b["react_t"] = maxf(float(b["react_t"]), float(ps["react"]) * 0.5)   # 换目标比第一次看见快一点
			b["tgt_ref"] = ref
	# 2) 残血撤退：血少、附近有敌人就往后撤（躲草丛），回到 back_hp 再上。守卫战打老鼠不撤
	var hpf: float = float(b["hp"]) / BOT_HP
	if mode == "guard":
		b["flee"] = false
	elif bool(b.get("flee", false)):
		if hpf >= float(ps["back_hp"]):
			b["flee"] = false
		else:
			b["flee_re"] = float(b.get("flee_re", 0.0)) - dt
			if float(b["flee_re"]) <= 0.0:
				b["flee_re"] = 0.6
				b["flee_goal"] = _bot_flee_goal(b)
	elif hpf < float(ps["flee_hp"]):
		var th: Dictionary = _bot_foe(b, 7.0)
		if not th.is_empty():
			b["flee"] = true
			b["flee_re"] = 0.6
			b["flee_goal"] = _bot_flee_goal(b)
			bot_flee_n += 1
			if demo:
				print("ZTFLEE f=", Engine.get_frames_drawn(), " t=", snappedf(clock, 0.1), " ", String(b.get("name", "")), " hp=", int(hpf * 100.0), "% goal=", (b["flee_goal"] as Vector3).snapped(Vector3(0.1, 0.1, 0.1)), " grass=", _in_grass(b["flee_goal"]))
	# 3) 偶尔犹豫：没敌人的时候每隔几秒有机会站住 0.3~0.8 秒（看看地图）
	b["pz_t"] = float(b.get("pz_t", 0.0)) - dt
	b["pz_next"] = float(b.get("pz_next", randf_range(2.0, 6.0))) - dt
	if float(b["pz_next"]) <= 0.0:
		b["pz_next"] = randf_range(3.0, 7.0)
		if randf() < float(ps["pause"]):
			b["pz_t"] = randf_range(0.3, 0.8)


func _bot_flee_goal(b: Dictionary) -> Vector3:
	# 往离最近敌人的反方向撤 5 米；附近有不挨着敌人的草丛就钻草里
	var pos: Vector3 = b["pos"]
	var th: Dictionary = _bot_foe(b, 12.0)
	var away: Vector3 = b["home"]
	if not th.is_empty():
		var dv: Vector3 = pos - (th["pos"] as Vector3)
		dv.y = 0.0
		if dv.length() > 0.1:
			away = pos + dv.normalized() * 5.0
	for gc in grass:
		var gp: Vector3 = _cell_pos(gc)
		if Vector2(gp.x, gp.z).length() > safe_r - 1.0 or gp.distance_to(pos) > 7.0:
			continue
		if not th.is_empty() and gp.distance_to(th["pos"]) < pos.distance_to(th["pos"]):
			continue   # 草在敌人那边，不往那钻
		away = gp
		break
	var lim := Vector2(float(COLS) * CELL * 0.5 - 1.5, float(ROWS) * CELL * 0.5 - 1.5)
	away = Vector3(clampf(away.x, -lim.x, lim.x), 0.0, clampf(away.z, -lim.y, lim.y))
	if Vector2(away.x, away.z).length() > safe_r - 1.5:
		away = away.normalized() * maxf(1.0, safe_r - 1.5)
	return away


func _bot_juke(b: Dictionary, dt: float, pos: Vector3, goal: Vector3, stop_r: float) -> Array:
	# 打架时左右横移（真人会搓摇杆躲子弹），隔一会儿换方向；站定射击的远程也会边打边挪
	var ps: Dictionary = b["ps"]
	var amp: float = float(ps["juke"])
	var to: Vector3 = goal - pos
	to.y = 0.0
	if amp <= 0.0 or to.length() > 6.5 or to.length() < 0.05:
		return [goal, stop_r]
	b["jk_t"] = float(b.get("jk_t", 0.0)) - dt
	if float(b["jk_t"]) <= 0.0:
		b["jk_t"] = float(ps["juke_t"]) * randf_range(0.7, 1.4)
		b["jk_s"] = -float(b.get("jk_s", 1.0)) if randf() < 0.8 else float(b.get("jk_s", 1.0))
		bot_juke_n += 1
	var side: Vector3 = Vector3(-to.z, 0.0, to.x).normalized() * float(b.get("jk_s", 1.0))
	if to.length() <= stop_r + 0.4:
		return [pos + side * amp, 0.25]   # 已经在出手距离：横着挪
	return [goal + side * amp * 0.6, stop_r]   # 冲过去的路上走点 Z 字


func _bot_aim_err(b: Dictionary) -> float:
	var ps: Dictionary = b.get("ps", {})
	if ps.is_empty():
		return 0.0
	var e: float = float(ps["aim"])
	return randf_range(-e, e) * (2.5 if randf() < 0.1 else 1.0)   # 偶尔明显打偏


func _bot_flair(u: Dictionary) -> void:
	var ps: Dictionary = u.get("ps", {})
	if not ps.is_empty() and u.has("turn") and randf() < float(ps["flair"]):
		u["spin"] = 1.0
		if demo:
			print("ZTFLAIR f=", Engine.get_frames_drawn(), " t=", snappedf(clock, 0.1), " ", String(u.get("name", "")))


func _bot_attack(b: Dictionary, foe: Dictionary) -> void:
	bot_atk_n[int(b["team"])] += 1
	b["calm"] = 0.0
	var bk: float = float(bot_k[int(b["team"])])
	b["cd"] = (0.95 if int(b["team"]) == 0 else 1.3) / bk
	b["atk_t"] = ATTACK_TIME
	var to: Vector3 = foe["pos"] - b["pos"]
	to.y = 0.0
	var dir: Vector3 = to.normalized() if to.length() > 0.05 else Vector3(1, 0, 0)
	b["yaw"] = atan2(dir.x, dir.z)
	b["turn"].rotation.y = float(b["yaw"])
	_bot_anim(b, "attack", 0.0)
	var kind: String = String(foe["kind"])
	var ps: Dictionary = b.get("ps", {})
	if not ps.is_empty() and kind != "rat" and randf() < float(ps["miss"]):
		bot_miss_n += 1
		return   # 挥空了（真人不会每刀都中）：动作照播，不算伤害
	atk_src = b
	if kind == "chef":
		var hunt: bool = mode == "cheese" and count_t >= 0.0
		b["dmg"] = float(b.get("dmg", 0.0)) + (9.0 if hunt else 6.0) * bk
		_chef_hurt((9.0 if hunt else 6.0) * bk)
		_hit_star(chef["pos"] + Vector3(0.0, 1.0, 0.0), 1.2)
	elif kind == "rat":
		hit_tag = "melee" if to.length() < 2.6 else "proj"
		hit_from = b["pos"]
		_hurt(foe["ref"], 22.0, dir * 5.0, false)
		hit_tag = ""
		hit_from = Vector3.INF
	else:
		_bot_hurt(foe["ref"], 20.0 * bk, dir * 4.0, false)
	atk_src = {}


func _bot_hurt(b: Dictionary, dmg: float, push: Vector3, by_chef: bool) -> void:
	if float(b["down"]) > 0.0 or float(b["safe"]) > 0.0:
		return
	dmg *= _atk_k(by_chef)
	if brew != null:
		dmg *= brew.hurt_k(int(b["team"]))
		push *= brew.knock()
	dmg /= _cheese_k(b)
	if jelly != null:
		dmg *= jelly.dmg_k(b)   # 被打瘫躺着的时候更怕打
	_xp_hit(by_chef, dmg)
	b["hp"] = float(b["hp"]) - dmg
	b["calm"] = 0.0
	b["push"] = push
	if jelly != null:
		jelly.hit(b, dmg, push, by_chef, float(b["hp"]) <= 0.0)
	if stew != null:
		stew.hurt(b, dmg)
	var pos: Vector3 = b["pos"]
	if by_chef:
		me_dmg += dmg
	elif not atk_src.is_empty():
		atk_src["dmg"] = float(atk_src.get("dmg", 0.0)) + dmg
	if by_chef:
		_pop_dmg(pos + Vector3(0, 1.6, 0), "-" + str(int(dmg * HP_SHOW)))
		_hit_star(pos + Vector3(0.0, 1.0, 0.0) - push.normalized() * 0.3, 1.7 if dmg < 60.0 else 2.2)
		_fx_parts("spark", pos + Vector3(0.0, 1.0, 0.0), 7, 9.0, 0.9, 0.22, 0.0, 180.0, 0.0)
	else:
		_hit_star(pos + Vector3(0.0, 1.0, 0.0), 1.1)
	if flash_mat == null:
		flash_mat = StandardMaterial3D.new()
		flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		flash_mat.albedo_color = Color(1.0, 0.96, 0.85)
	var lit: Array = (b["inst"] as Node3D).find_children("*", "MeshInstance3D", true, false)
	for mi in lit:
		mi.material_overlay = flash_mat
	var un := create_tween()
	un.tween_interval(0.08)
	un.tween_callback(_unflash.bind(lit))
	var an: AnimationPlayer = b["anim"]
	if float(b["hp"]) > 0.0:
		_fat_spit(b, push)
		if an != null and an.has_animation("hit") and float(b["atk_t"]) <= 0.0 and not (jelly != null and jelly.flopping(b)):
			an.speed_scale = 1.0
			an.play("hit", 0.05)
			b["atk_t"] = minf(0.3, an.get_animation("hit").length)
		return
	if stew != null:
		stew.zero(b)   # 把对手下锅：血打空变汤圆，不倒地
		return
	# 被放倒：倒地、掉出身上的奶酪，4 秒后在自家出生点回场
	if brew != null:
		brew.ko(b)
	bot_ko_n[int(b["team"])] += 1
	b["down"] = 4.0
	b["d"] = int(b.get("d", 0)) + 1
	_xp_add(by_chef, 30.0)
	_say("%s 击倒了 %s" % ["你" if by_chef else (String(atk_src.get("name", "队友")) if not atk_src.is_empty() else "队友"), String(b["name"])])
	if not by_chef and not atk_src.is_empty():
		atk_src["k"] = int(atk_src.get("k", 0)) + 1
		_bot_flair(atk_src)
	if by_chef:
		me_k += 1
		kills += 1
		_ko_badge(pos)
	_fx_parts("smoke", pos + Vector3(0.0, 0.5, 0.0), 6, 3.2, 1.3, 0.5, 1.0, 180.0, 0.3)
	if mode == "cheese":
		var lose: int = int(b["carry"]) if int(b["team"]) == 1 else mini(int(b["carry"]), held)
		b["carry"] = 0
		if int(b["team"]) == 1:
			held_e = maxi(0, held_e - lose)
		else:
			held -= lose
		for i in lose:
			_drop_cheese(pos, pos + Vector3(randf_range(-1.6, 1.6), 0, randf_range(-1.6, 1.6)))
	if jelly == null and an != null and an.has_animation("die"):
		an.speed_scale = an.get_animation("die").length / 1.05
		an.play("die", 0.05)
	var node: Node3D = b["node"]
	if jelly != null and jelly.pud_on():
		jelly.pud_ko(b)   # 足球：原地变布丁，挣满原地复活
		return
	var tw := node.create_tween()
	tw.tween_interval(1.1 if jelly == null else 2.2)   # 果冻：先弹飞、躺一会儿再消失
	tw.tween_property(node, "scale", Vector3.ONE * 0.05, 0.2)
	tw.tween_callback(node.set.bind("visible", false))


func _bot_anim(b: Dictionary, want: String, speed: float) -> void:
	var an: AnimationPlayer = b["anim"]
	if an == null or not an.has_animation(want):
		return
	if want == "attack":
		an.speed_scale = an.get_animation("attack").length / ATTACK_TIME
		an.play("attack", 0.05)
		return
	if want == "walk" and an.has_animation("run"):
		# 走还是跑：哪个动作按原速播更接近现在的移动速度就用哪个（带一点回差，免得在临界速度来回切）
		var cur_run: bool = String(an.current_animation) == "run"
		if speed > _run_at(b.get("stride", {}), an, 1.0) * (0.85 if cur_run else 1.1):
			want = "run"
	if String(an.current_animation) != want:
		an.play(want, 0.2)
	if want == "walk" or want == "run":
		# 步频跟着实际速度走：每个角色的步幅是开场时从它自己的动作里量出来的，脚才不会在地上滑
		var strides: Dictionary = b.get("stride", {})
		var st_w: float = float(strides.get(want, float(chef_stride.get(want, 0.5)) * (b["inst"] as Node3D).scale.x))
		an.speed_scale = clampf(speed / maxf(0.01, st_w / an.get_animation(want).length), 0.55, 2.0 if want == "run" else 2.4)
	else:
		an.speed_scale = 1.0


func _run_at(strides: Dictionary, an: AnimationPlayer, k: float) -> float:
	# 走和跑两个动作原速时各自对应的移动速度，取几何平均作为切换速度；strides 是每循环前进距离（乘 k 换成世界单位）
	if an == null or not strides.has("walk") or not strides.has("run") or not an.has_animation("walk") or not an.has_animation("run"):
		return 3.5
	var vw: float = float(strides["walk"]) * k / an.get_animation("walk").length
	var vr: float = float(strides["run"]) * k / an.get_animation("run").length
	return sqrt(maxf(0.01, vw * vr))


func _bone_side(bn: String) -> int:
	# 骨骼名分左右：-1 左，1 右，0 分不出。认 left/right、.l/.r、_l/_r（结尾或中间分隔）
	if bn.contains("left"):
		return -1
	if bn.contains("right"):
		return 1
	for sep in [".", "_", "-"]:
		if bn.ends_with(sep + "l") or bn.contains(sep + "l" + sep):
			return -1
		if bn.ends_with(sep + "r") or bn.contains(sep + "r" + sep):
			return 1
	return 0


func _measure_stride(inst: Node3D, an: AnimationPlayer) -> Dictionary:
	# 量出走/跑动作里"踩在地上的那只脚"向后蹬的速度（世界单位/秒），乘动作时长 = 一个循环身体该前进的距离。
	# 按这个距离配步频，着地脚相对地面才是静止的（带腾空的跑步动作也量得准，光量摆幅会偏小）
	var out: Dictionary = {}
	var sk: Skeleton3D = null
	for n in inst.find_children("*", "Skeleton3D", true, false):
		sk = n
		break
	if sk == null or an == null:
		return out
	# 一左一右各取一根脚骨。以前直接取名字里带 toe 的前两根，Mixamo 骨架（mixamorig_LeftToeBase、mixamorig_LeftToe_End）
	# 会取到同一只左脚的两根骨头，量出的步幅只有 0.2–0.3，英雄在战斗里腿转得飞快。名字带 end 的末端骨不要
	var feet: Array = []
	for key in ["toe", "foot", "ankle", "shin", "leg"]:
		var lb: int = -1
		var rb: int = -1
		var any: Array = []
		for bi in sk.get_bone_count():
			var bn: String = sk.get_bone_name(bi).to_lower()
			if not bn.contains(key) or bn.contains("end"):
				continue
			any.append(bi)
			var sd: int = _bone_side(bn)
			if sd < 0 and lb < 0:
				lb = bi
			elif sd > 0 and rb < 0:
				rb = bi
		if lb >= 0 and rb >= 0:
			feet = [lb, rb]
			break
		if any.size() >= 2 and feet.is_empty():
			feet = [any[0], any[1]]   # 分不出左右的骨架才退回老办法，但继续找更好的关键字
	if feet.size() < 2:
		return out
	if OS.has_environment("ZT_STRIDE_DEBUG"):
		print("ZTSTRIDE skel=", sk.name, " bones=", sk.get_bone_count(), " feet=", sk.get_bone_name(feet[0]), ",", sk.get_bone_name(feet[1]), " scale=", sk.global_transform.basis.get_scale())
	# 用骨骼的世界坐标量：Mixamo 骨架整个是转过 90° 的（骨骼空间里 y 是前后、z 才是上下），
	# 只乘缩放会把抬脚当成蹬地，量出的步幅偏小好几倍
	var gt: Transform3D = sk.global_transform
	var k: float = 1.0
	var steps: int = 48
	for nm in ["walk", "run"]:
		if not an.has_animation(nm):
			continue
		var ln: float = an.get_animation(nm).length
		var pts: Array = []
		var y_lo: float = 1e9
		var y_hi: float = -1e9
		an.play(nm)
		for i in steps + 1:
			an.seek(ln * float(i % steps) / float(steps), true)
			var pa: Vector3 = gt * sk.get_bone_global_pose(feet[0]).origin
			var pb: Vector3 = gt * sk.get_bone_global_pose(feet[1]).origin
			pts.append([pa, pb])
			y_lo = minf(y_lo, minf(pa.y, pb.y))
			y_hi = maxf(y_hi, maxf(pa.y, pb.y))
		var near: float = y_lo + maxf(0.02 / maxf(0.001, k), (y_hi - y_lo) * 0.35)
		var dist: float = 0.0
		var cnt: int = 0
		for i in steps:
			var f0: int = 0 if (pts[i][0] as Vector3).y <= (pts[i][1] as Vector3).y else 1
			var f1: int = 0 if (pts[i + 1][0] as Vector3).y <= (pts[i + 1][1] as Vector3).y else 1
			if f0 != f1 or (pts[i][f0] as Vector3).y > near:
				continue
			var d: Vector3 = (pts[i + 1][f0] as Vector3) - (pts[i][f0] as Vector3)
			dist += Vector2(d.x, d.z).length()
			cnt += 1
		if cnt >= 6:
			var per_cycle: float = dist / float(cnt) * float(steps) * k
			if per_cycle > 0.1:
				out[nm] = per_cycle
	return out


# ---------- 更生动的身体动态（2026-12-09 用户反馈"机械"）：跑动前倾、转弯侧倾、急停下蹲回弹、出手前冲。骨骼动作照常播放，这里只动外层节点

# ---------- 远程普攻（2026-12-09 照参考影片：出手会飞出一道刀光，打中第一个敌人；人机也会用）。贴图用现成的 fx_slash，不另画

func _bolt(from: Vector3, yaw: float, team: int, dmg: float, src: Dictionary, by_chef: bool) -> void:
	var mi: MeshInstance3D = _fx_quad("slash", Vector2(1.9, 1.9), true)
	mi.position = from + Vector3(0.0, 1.0, 0.0)
	mi.rotation.y = yaw
	if team == 1:
		(mi.material_override as StandardMaterial3D).albedo_color = Color(1.0, 0.45, 0.40)
	var gl: MeshInstance3D = _kglow("star_06", mi.position, 2.6, Color(0.45, 0.85, 1.0, 0.85) if team == 0 else Color(1.0, 0.40, 0.30, 0.85), 0.0, false)
	if gl != null:
		gl.reparent(mi)
		gl.position = Vector3.ZERO
	_kglow("flare_01", mi.position, 3.0, Color(1.0, 0.95, 0.80, 0.9), 0.14, false, 1.6)
	bolts.append({"node": mi, "pos": from, "dir": Vector3(sin(yaw), 0.0, cos(yaw)), "left": 9.0, "team": team, "dmg": dmg, "src": src, "chef": by_chef, "t": 0.0})


func _hero_for(model_path: String) -> Dictionary:
	if not hero_defs_ok:
		hero_defs_ok = true
		for hp in HERO_DEFS:
			var d: Dictionary = ZtHero.load_def(String(hp))
			if d.has("model"):
				hero_defs[String(d["model"])] = d
	return hero_defs.get(model_path, {})


func _hero_ranged(b: Dictionary) -> bool:
	var h: Dictionary = b.get("hero", {})
	return mode != "soccer" and h.has("projectile") and ResourceLoader.exists(String((h["projectile"] as Dictionary).get("model", "")))


func _hero_fire(b: Dictionary, foe: Dictionary) -> void:
	b["calm"] = 0.0
	var h: Dictionary = b["hero"]
	var to: Vector3 = (foe["pos"] as Vector3) - (b["pos"] as Vector3)
	to.y = 0.0
	b["yaw"] = atan2(to.x, to.z) + _bot_aim_err(b)
	b["cd"] = 1.4
	b["atk_t"] = ATTACK_TIME
	_bot_anim(b, "attack", 0.0)
	# 动作被压到 ATTACK_TIME 里播，发射时刻按同样比例换算
	var an: AnimationPlayer = b["anim"]
	var k: float = (ATTACK_TIME / an.get_animation("attack").length) if an != null and an.has_animation("attack") else 1.0
	var tw := create_tween()
	tw.tween_interval(maxf(0.02, float(h.get("attack_fire_s", 0.12)) * k))
	tw.tween_callback(_hero_shot.bind(b, false))


func _hero_shot(b: Dictionary, by_chef: bool) -> void:
	if not is_instance_valid(b.get("inst")) or float(b["down"]) > 0.0 or over:
		return
	var h: Dictionary = b["hero"]
	var pj: Dictionary = h["projectile"]
	if bool(pj.get("lob", false)):
		_hero_lob(b, by_chef, pj)
		return
	var node: Node3D = (load(String(pj["model"])) as PackedScene).instantiate()
	add_child(node)
	ZtHero.apply_toon(node, {})
	_fit(node, 1.0)
	var sz: float = float(pj.get("size_m", 0.6))
	node.scale *= sz
	var from: Vector3 = ZtHero.muzzle(b["inst"], h)
	node.global_position = from
	if demo:
		print("ZTHERO shot f=", Engine.get_process_frames(), " ", String(h.get("id", "")), " from=", from.snapped(Vector3(0.01, 0.01, 0.01)))
	var yaw: float = float(b["yaw"])
	_kglow("smoke_07", from, 1.6, Color(1.0, 0.92, 0.6, 0.9), 0.22, false, 1.5)
	_kglow("flare_01", from, 2.2, Color(1.0, 0.95, 0.80, 0.9), 0.12, false, 1.5)
	_sfx("swing")
	bolts.append({"node": node, "pos": Vector3(from.x, 0.0, from.z), "dir": Vector3(sin(yaw), 0.0, cos(yaw)), "left": float(pj.get("range", 7.0)), "team": int(b["team"]), "dmg": float(pj.get("dmg", 26.0)) * (1.0 if by_chef else 0.62), "src": {} if by_chef else b, "chef": by_chef, "t": 0.0,
		"model": true, "y0": from.y, "range": float(pj.get("range", 7.0)), "speed": float(pj.get("speed", 13.0)), "arc": float(pj.get("arc_h", 0.5)), "spin": float(pj.get("spin_deg", 900.0)), "yaw": yaw})


func _hero_lob(b: Dictionary, by_chef: bool, pj: Dictionary) -> void:
	# 投掷类英雄（hero.json 的 projectile.lob = true）：高抛到前方，落地范围伤害；落点优先对准射程内、朝向前方的最近敌人
	var from: Vector3 = ZtHero.muzzle(b["inst"], b["hero"])
	var yaw: float = float(b["yaw"])
	var fw := Vector3(sin(yaw), 0.0, cos(yaw))
	var rng: float = float(pj.get("range", 7.0))
	var base: Vector3 = Vector3((b["pos"] as Vector3).x, 0.0, (b["pos"] as Vector3).z)
	var to: Vector3 = base + fw * rng
	var best: float = rng + 0.01
	if by_chef and aim_k > 0.0:
		# 玩家自己拖动瞄准：扔到摇杆指的那个距离，不再吸附敌人
		to = base + fw * rng * aim_k
		best = -1.0
	var cands: Array = []
	for r in rats:
		if not r["dead"]:
			cands.append(r["pos"])
	for ob in bots:
		if int(ob["team"]) != int(b["team"]) and float(ob["down"]) <= 0.0:
			cands.append(ob["pos"])
	for cp in cands:
		var v: Vector3 = (cp as Vector3) - base
		v.y = 0.0
		if best > 0.0 and v.length() < best and v.length() > 0.5 and fw.dot(v.normalized()) > 0.8:
			best = v.length()
			to = Vector3((cp as Vector3).x, 0.0, (cp as Vector3).z)
	var node := Node3D.new()
	add_child(node)
	var m: Node3D = (load(String(pj["model"])) as PackedScene).instantiate()
	node.add_child(m)
	ZtHero.apply_toon(m, {})
	_fit(m, float(pj.get("size_m", 0.5)))
	node.position = from
	_sfx("swing")
	if demo:
		print("ZTHERO lob f=", Engine.get_process_frames(), " to=", to.snapped(Vector3(0.1, 0.1, 0.1)))
	shots.append({"node": node, "lob": true, "kind": "hero", "from": from, "to": to, "t": 0.0, "dur": float(pj.get("flight", 0.8)),
		"apex": float(pj.get("apex", 3.6)), "col": Color(1.0, 0.7, 0.3), "mult": 1.0, "info": {},
		"blast": float(pj.get("blast", 1.8)), "dmg": float(pj.get("dmg", 30.0)) * (1.0 if by_chef else 0.62), "team": int(b["team"]), "chef": by_chef})


func _hero_lob_land(s: Dictionary) -> void:
	var at: Vector3 = s["to"]
	var br: float = float(s["blast"])
	var by_chef: bool = bool(s["chef"])
	for r in rats:
		if r["dead"]:
			continue
		var v: Vector3 = (r["pos"] as Vector3) - at
		v.y = 0.0
		if v.length() < br:
			hit_tag = "aoe"
			_hurt(r, float(s["dmg"]) * lerpf(1.0, 0.6, v.length() / br), (v.normalized() if v.length() > 0.05 else Vector3(1, 0, 0)) * 3.0, by_chef)
			hit_tag = ""
	for ob in bots:
		if int(ob["team"]) == int(s["team"]) or float(ob["down"]) > 0.0:
			continue
		var v: Vector3 = (ob["pos"] as Vector3) - at
		v.y = 0.0
		if v.length() < br:
			_bot_hurt(ob, float(s["dmg"]) * lerpf(1.0, 0.6, v.length() / br), (v.normalized() if v.length() > 0.05 else Vector3(1, 0, 0)) * 4.0, by_chef)
	if int(s["team"]) != 0 and float(chef["down"]) <= 0.0 and float(chef["safe"]) <= 0.0:
		# 对方投掷类人机砸中主厨（和对方远程弹道打主厨同一档：6）
		var vc: Vector3 = (chef["pos"] as Vector3) - at
		vc.y = 0.0
		if vc.length() < br:
			_chef_hurt(6.0 * lerpf(1.0, 0.6, vc.length() / br))
	_fx_parts("smoke", at + Vector3(0, 0.4, 0), 12, 4.0, 2.0, 0.8, 1.2, 85.0, br * 0.5)
	_fx_parts("spark", at + Vector3(0, 0.6, 0), 12, 9.0, 0.6, 0.35, -4.0, 80.0, 0.2)
	_hit_star(at + Vector3(0, 0.6, 0), 2.6)
	_kglow("light_03", at + Vector3(0, 0.08, 0), br * 2.0, Color(1.0, 0.7, 0.3, 0.9), 0.4, true, 1.5)
	_sfx_k("impactWood_heavy", -12.0)


func _bolts(dt: float) -> void:
	var hw: float = float(COLS) * CELL * 0.5
	var hd: float = float(ROWS) * CELL * 0.5
	for bo in bolts.duplicate():
		var step: float = float(bo.get("speed", 20.0)) * dt
		var pos: Vector3 = bo["pos"] + bo["dir"] * step
		bo["pos"] = pos
		bo["left"] = float(bo["left"]) - step
		var dir: Vector3 = bo["dir"]
		var done: bool = float(bo["left"]) <= 0.0 or absf(pos.x) > hw or absf(pos.z) > hd or solid.has(_pos_cell(pos))
		if not done:
			atk_src = bo["src"]
			if int(bo["team"]) == 0:
				for r in rats:
					if not r["dead"] and not bool(r.get("under", false)) and pos.distance_to(r["pos"]) < 1.0:
						hit_tag = "proj"
						hit_from = pos - dir * 3.0
						_hurt(r, float(bo["dmg"]), dir * 4.0, bool(bo["chef"]))
						hit_tag = ""
						hit_from = Vector3.INF
						done = true
						break
			elif float(chef["down"]) <= 0.0 and float(chef["safe"]) <= 0.0 and pos.distance_to(chef["pos"]) < 1.0:
				if not atk_src.is_empty():
					atk_src["dmg"] = float(atk_src.get("dmg", 0.0)) + 6.0
				_chef_hurt(6.0)
				_hit_star(chef["pos"] + Vector3(0.0, 1.0, 0.0), 1.2)
				done = true
			if not done:
				for o in bots:
					if int(o["team"]) != int(bo["team"]) and float(o["down"]) <= 0.0 and float(o["safe"]) <= 0.0 and pos.distance_to(o["pos"]) < 1.0:
						_bot_hurt(o, float(bo["dmg"]), dir * 4.0, bool(bo["chef"]))
						done = true
						break
			atk_src = {}
		if done:
			_fx_parts("spark", pos + Vector3(0.0, 1.0, 0.0), 5, 6.0, 0.6, 0.2, 0.0, 180.0, 0.0)
			_kglow("scorch_01", pos + Vector3(0.0, 1.0, 0.0), 2.4, Color(1.0, 0.85, 0.50, 0.9), 0.18, false, 1.5)
			bo["node"].queue_free()
			bolts.erase(bo)
		elif bo.has("model"):
			# 英雄弹道：抛物线飞行加翻转（参数来自 hero.json），落点高度约到胸口
			var x: float = 1.0 - float(bo["left"]) / float(bo["range"])
			var y: float = lerpf(float(bo["y0"]), 0.9, x) + 4.0 * float(bo["arc"]) * x * (1.0 - x)
			var bn: Node3D = bo["node"]
			bn.position = Vector3(pos.x, y, pos.z)
			bo["t"] = float(bo["t"]) + dt
			bn.rotation = Vector3(0.0, float(bo["yaw"]), 0.0)
			bn.rotate_object_local(Vector3.RIGHT, PI * 0.5 + deg_to_rad(float(bo["spin"])) * float(bo["t"]))
		else:
			bo["node"].position = pos + Vector3(0.0, 1.0, 0.0)


# ---------- 发光叠加特效（2026-12-10）：贴图来自 Kenney Particle Pack（CC0，画师做的现成素材），不再用代码画。加色混合，叠在卡通特效下面

func _kglow(tex: String, at: Vector3, size: float, col: Color, life: float, flat: bool, grow: float = 1.4, spin: float = 0.0) -> MeshInstance3D:
	var path: String = "res://assets/zt/fx/kp/" + tex + ".png"
	if not ResourceLoader.exists(path):
		return null
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(size, size)
	if flat:
		qm.orientation = PlaneMesh.FACE_Y
	mi.mesh = qm
	var m: StandardMaterial3D = _fx_mat(col, true)
	m.albedo_texture = load(path)
	if not flat:
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.billboard_keep_scale = true
		m.no_depth_test = true
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.position = at
	if life > 0.0:
		mi.scale = Vector3.ONE * 0.5
		var tw := create_tween()
		tw.tween_property(mi, "scale", Vector3.ONE * grow, life).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(m, "albedo_color:a", 0.0, life).set_ease(Tween.EASE_IN)
		if spin != 0.0 and flat:
			tw.parallel().tween_property(mi, "rotation:y", spin, life)
		tw.tween_callback(mi.queue_free)
	return mi


func _count_num(txt: String) -> void:
	# 开场倒计时的大数字：砸下来再淡出
	var l := _text(190, Color(1.0, 0.86, 0.22), 30)
	l.text = txt
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ui.add_child(l)
	l.pivot_offset = get_viewport().get_visible_rect().size * 0.5
	l.scale = Vector2(1.8, 1.8)
	l.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(l, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(l, "modulate:a", 1.0, 0.08)
	tw.tween_interval(0.16)
	tw.tween_property(l, "modulate:a", 0.0, 0.14)
	tw.tween_callback(l.queue_free)
	_sfx_k("confirmation", -16.0)


func _lively(d: Dictionary, turn_n: Node3D, dt: float, spd: float, yaw: float, atk: float) -> void:
	var yr: float = angle_difference(float(d.get("j_yaw", yaw)), yaw) / maxf(dt, 0.001)
	d["j_yaw"] = yaw
	d["j_lean"] = lerpf(float(d.get("j_lean", 0.0)), clampf(spd / 6.2, 0.0, 1.0) * 0.17, 1.0 - exp(-dt * 9.0))
	d["j_bank"] = lerpf(float(d.get("j_bank", 0.0)), clampf(-yr * 0.04, -0.24, 0.24), 1.0 - exp(-dt * 8.0))
	var was: float = float(d.get("j_spd", 0.0))
	d["j_spd"] = spd
	if was > 2.6 and spd <= 2.6:
		d["j_sq"] = 1.0
	elif was < 1.0 and spd >= 1.0:
		d["j_go"] = 1.0
	d["j_sq"] = maxf(0.0, float(d.get("j_sq", 0.0)) - dt * 5.0)
	d["j_go"] = maxf(0.0, float(d.get("j_go", 0.0)) - dt * 6.0)
	var sq: float = sin(float(d["j_sq"]) * PI) * 0.07 - sin(float(d["j_go"]) * PI) * 0.05
	var lunge: float = sin(clampf(atk, 0.0, 1.0) * PI) if atk >= 0.0 else 0.0
	turn_n.rotation = Vector3(float(d["j_lean"]) + lunge * 0.20 - sin(float(d["j_sq"]) * PI) * 0.10, yaw, float(d["j_bank"]))
	turn_n.scale = Vector3(1.0 + sq + lunge * 0.05, 1.0 - sq - lunge * 0.05, 1.0 + sq + lunge * 0.05) * _fat_size(d, dt) * (brew.size_k(d) if brew != null else 1.0) * (jelly.body_scale(d, dt) if jelly != null else Vector3.ONE)
	turn_n.position = Vector3(sin(yaw), 0.0, cos(yaw)) * lunge * 0.45


# ---------- 3v3 结算：胜利特写之后是两队战绩页（结构参考组队对战手游的结算：左我方右对方、每人击倒/倒地/伤害、MVP、再来一场/继续；美术全部自绘）

func _sad_pose(inst: Node3D, on: bool = true) -> void:
	# 输方 / 被进球的一方：在当前动作上低头、含胸（scripts/zt_sad_pose.gd）
	var sks: Array = inst.find_children("*", "Skeleton3D", true, false)
	if sks.is_empty():
		return
	var sk: Skeleton3D = sks[0]
	var old: Node = sk.get_node_or_null("ZtSad")
	if not on:
		if old != null:
			old.queue_free()
		return
	if old != null:
		return
	var m: Node = SAD_POSE.new()
	m.name = "ZtSad"
	m.ref = inst
	sk.add_child(m)


func _card_model(path: String, cheer: bool, sz: Vector2, at: Vector2) -> Control:
	var box := SubViewportContainer.new()
	box.stretch = true
	box.position = at
	box.size = sz
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_2X
	vp.size = Vector2i(int(sz.x * 2.0), int(sz.y * 2.0))
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	box.add_child(vp)
	var we := WorldEnvironment.new()
	var en := Environment.new()
	en.background_mode = Environment.BG_COLOR
	en.background_color = Color(0, 0, 0, 0)
	en.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	en.ambient_light_color = Color(0.58, 0.66, 0.94)
	en.ambient_light_energy = 0.85
	we.environment = en
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42.0, -28.0, 0.0)
	sun.light_energy = 1.15
	vp.add_child(sun)
	var c_hdef: Dictionary = _hero_for(path)
	var inst: Node3D = ZtHero.spawn(c_hdef) if not c_hdef.is_empty() else null
	if inst == null:
		inst = load(path).instantiate()
	vp.add_child(inst)
	_fit(inst, 2.0)
	inst.rotation.y = deg_to_rad(-14.0)
	var an: AnimationPlayer = inst.find_child("AnimationPlayer", true, false)
	if an != null:
		var nm: String = "cheer" if cheer and an.has_animation("cheer") else ("idle" if an.has_animation("idle") else "")
		if nm != "":
			an.get_animation(nm).loop_mode = Animation.LOOP_LINEAR
			an.play(nm)
			if not cheer:
				an.speed_scale = 0.55
	if not cheer:
		_sad_pose(inst)
	var c3 := Camera3D.new()
	c3.fov = 30.0
	c3.position = Vector3(0.0, 1.15, 5.2)
	c3.rotation_degrees.x = -1.2
	vp.add_child(c3)
	return box


func _cam_clamp(p: Vector3) -> Vector3:
	# 镜头焦点的跟随范围：焦点走到离墙还剩半屏时停住，画面不露出墙外。
	# 半屏宽、半屏深按镜头距离倍数换算（1.03 倍时约 9.6 米宽、6.2 米深，和原来 12 × 7 地图的跟随范围一致）
	var hw: float = float(COLS) * CELL * 0.5
	var hd: float = float(ROWS) * CELL * 0.5
	var lx: float = maxf(0.0, hw + 1.6 - 9.6 * cam_dist / 1.03)
	var lz0: float = maxf(0.0, hd + 1.4 - 6.2 * cam_dist / 1.03)
	var lz1: float = maxf(0.0, hd + 1.0 - 6.2 * cam_dist / 1.03)
	return Vector3(clampf(p.x, -lx, lx), 0.0, clampf(p.z, -lz0, lz1))


func _intro_start() -> void:
	# 开场镜头巡游：从对手出生点（守卫战从地图另一头）经地图中心飞回主角，约 2.8 秒。
	# 用暂停时也照常走的补间来驱动，这样菜单过场把树暂停着倒数时镜头也在动；俯角和 fov 不变，只移动焦点
	if not _c3() or cam == null or chef.is_empty() or cam_test != "" or cam_dist_set and not big_map:
		return
	var far: Vector3 = Vector3(float(COLS) * CELL * 0.5 - 5.0, 0.0, 0.0)
	var n_e: int = 0
	var sum := Vector3.ZERO
	for b in bots:
		if int(b["team"]) == 1:
			sum += b["pos"]
			n_e += 1
	if n_e > 0:
		far = sum / float(n_e)
	intro_pts = []
	for p in [far, (far + chef["pos"]) * 0.5 + Vector3(0.0, 0.0, -1.2), chef["pos"]]:
		intro_pts.append(_cam_clamp(p))
	if (intro_pts[0] as Vector3).distance_to(intro_pts[2]) < 2.0:
		return
	intro_on = true
	_intro_cam(0.0)
	# 直接启动时前面盖着开屏加载画面：等它收起再飞，不然飞完了才看得见
	var fade: Node = get_node_or_null("/root/ZtFade")
	if fade != null and bool(fade.get("splash_on")) and fade.has_signal("splash_done"):
		await fade.splash_done
	if not is_inside_tree():
		return
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_interval(0.5)
	tw.tween_method(_intro_cam, 0.0, 1.0, 2.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func(): intro_on = false)


func _intro_cam(p: float) -> void:
	if cam == null or intro_pts.size() < 3:
		return
	# 三点二次曲线
	var a: Vector3 = (intro_pts[0] as Vector3).lerp(intro_pts[1], p)
	var b: Vector3 = (intro_pts[1] as Vector3).lerp(intro_pts[2], p)
	cam_at = a.lerp(b, p)
	var look: Vector3 = cam_at + Vector3(0.0, 0.2, 0.4)
	var eye: Vector3 = look + (cam_at + Vector3(0.0, 16.2, 11.4) - look) * cam_dist
	cam.look_at_from_position(eye, look, Vector3.UP)


func _stat_rows() -> Array:
	var rows: Array = [{"name": "我", "team": 0, "k": me_k, "d": me_d, "dmg": me_dmg, "me": true, "model": String((chef["inst"] as Node).scene_file_path) if not chef.is_empty() else ""}]
	for b in bots:
		rows.append({"name": String(b["name"]), "team": int(b["team"]), "k": int(b.get("k", 0)), "d": int(b.get("d", 0)), "dmg": float(b.get("dmg", 0.0)), "me": false, "model": String((b["inst"] as Node).scene_file_path)})
	return rows


func _result_board(win: bool, reward: int, delay: float) -> void:
	# 照用户给的荒野乱斗结算图（zt_cheese_refs/brawl_ref/荒野乱斗_结算界面.jpeg）：
	# 左蓝右红、分界线接近竖直略斜；我方人物站在左下、脚下一排连在一起的战绩条（顶上名字条）；
	# 对方人物在右上、战绩条在人物下面；左上角大字「胜利/战败」+ 下面奖励变化；右下黄「再来一场」蓝「继续」
	var vs: Vector2 = get_viewport().get_visible_rect().size
	var sr: Rect2 = _safe()
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.modulate.a = 0.0
	ui.add_child(root)
	var rows: Array = _stat_rows()
	var mine: Array = rows.filter(func(r): return int(r["team"]) == 0)
	var foes: Array = rows.filter(func(r): return int(r["team"]) == 1)
	var blue := ColorRect.new()
	blue.color = Color(0.16, 0.40, 0.90)
	blue.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(blue)
	if not foes.is_empty():
		var red := Polygon2D.new()
		red.color = Color(0.90, 0.16, 0.12)
		red.polygon = PackedVector2Array([Vector2(vs.x * 0.47, 0), Vector2(vs.x, 0), Vector2(vs.x, vs.y), Vector2(vs.x * 0.55, vs.y)])
		root.add_child(red)
	# 它的底色上有一层很淡的图案：我们用大厅同款厨房暗纹（美术图）
	var pat_path: String = "res://assets/zt/ui/lobby_c/pattern_kitchen.png"
	if ResourceLoader.exists(pat_path):
		var pat := TextureRect.new()
		pat.texture = load(pat_path)
		pat.stretch_mode = TextureRect.STRETCH_TILE
		pat.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pat.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		pat.modulate = Color(1, 1, 1, 0.10)
		pat.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(pat)
	# 左上：大字标题（橙黄斜体感，粗黑边）+ 奖励变化
	var head := _text(64, Color(1.0, 0.74, 0.20) if win else Color(1.0, 0.56, 0.22), 14)
	head.text = "胜利" if win else "战败"
	head.position = sr.position + Vector2(36, 6)
	head.size = Vector2(760, 80)
	root.add_child(head)
	if mode == "guard" and big_map:
		# 打机器人模式的标题是「CHALLENGE: INSANE V CLEARED!」，赢了左下写「AND NOW INSANE 16」
		var dn: String = String(_gd(diff)["name"])
		head.text = ("「%s」已完成！" % dn) if win else ("「%s」失败" % dn)
		head.add_theme_font_size_override("font_size", 50)
		if win and diff < _diff_max():
			var nxt := _text(44, Color(1, 1, 1), 12)
			nxt.text = "接下来：" + String(_gd(diff + 1)["name"])
			nxt.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
			nxt.position = Vector2(sr.position.x + 36, -86)
			nxt.size = Vector2(620, 60)
			root.add_child(nxt)
	var pay_row := HBoxContainer.new()
	pay_row.position = sr.position + Vector2(40, 82)
	pay_row.add_theme_constant_override("separation", 6)
	pay_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(pay_row)
	var tro_tex: String = "res://assets/zt/ui/lobby_c/trophy.png"
	if ResourceLoader.exists(tro_tex):
		var ti := TextureRect.new()
		ti.texture = load(tro_tex)
		ti.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ti.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ti.custom_minimum_size = Vector2(40, 36)
		pay_row.add_child(ti)
	var tl := _text(30, Color(1, 1, 1), 9)
	tl.text = ("+%d" % trophy_delta) if trophy_delta >= 0 else str(trophy_delta)
	tl.custom_minimum_size = Vector2(70, 0)
	pay_row.add_child(tl)
	var coin_tex: Texture2D = load(A + "ui/jelly/coin@2x.png") if ResourceLoader.exists(A + "ui/jelly/coin@2x.png") else cheese_icon
	if coin_tex != null:
		var pi := TextureRect.new()
		pi.texture = coin_tex
		pi.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pi.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pi.custom_minimum_size = Vector2(40, 36)
		pay_row.add_child(pi)
	var pay := _text(30, Color(1, 1, 1), 9)
	pay.text = "+%d" % reward
	pay_row.add_child(pay)
	# MVP：胜方伤害最高；它在战绩条下面用黄字写「击杀次数最多」「造成伤害最高」
	var win_team: int = 0 if win else 1
	var mvp: Dictionary = {}
	var top_k: Dictionary = {}
	var top_d: Dictionary = {}
	for r in rows:
		if int(r["team"]) == win_team and (mvp.is_empty() or float(r["dmg"]) > float(mvp["dmg"])):
			mvp = r
		if top_k.is_empty() or int(r["k"]) > int(top_k["k"]):
			top_k = r
		if top_d.is_empty() or float(r["dmg"]) > float(top_d["dmg"]):
			top_d = r
	var tw := create_tween()
	tw.tween_interval(delay)
	tw.tween_property(root, "modulate:a", 1.0, 0.22).set_trans(Tween.TRANS_CUBIC)
	var kill_ic: Texture2D = load("res://assets/zt/ui/lobby_c/swords.png") if ResourceLoader.exists("res://assets/zt/ui/lobby_c/swords.png") else null
	# 我方：左下一排；没有对手（守卫战）就居中排开、大一点
	var solo: bool = foes.is_empty()
	var pw: float = 200.0 if solo else 152.0
	var my_y: float = sr.end.y - (250.0 if solo else 214.0)
	var my_x: float = sr.position.x + (sr.size.x - pw * float(mine.size())) * 0.5 if solo else sr.position.x + 40.0
	var lists: Array = [[mine, my_x, my_y, pw, false]]
	if not solo:
		var fw: float = 138.0
		lists.append([foes, sr.end.x - 30.0 - fw * float(foes.size()), sr.position.y + vs.y * 0.43, fw, true])
	var n: int = 0
	for L in lists:
		var x: float = float(L[1])
		var y: float = float(L[2])
		var w: float = float(L[3])
		var foe: bool = bool(L[4])
		for r in L[0]:
			# 人物：站在战绩条上方，没有卡框
			var mdl: String = String(r.get("model", ""))
			if mdl != "" and ResourceLoader.exists(mdl):
				var mh: float = w * 1.75
				var mb := _card_model(mdl, (foe != win) or (not foe and win), Vector2(w + 110.0, mh), Vector2(x - 55.0, y - mh + 14.0))
				mb.modulate.a = 0.0
				root.add_child(mb)
				tw.parallel().tween_property(mb, "modulate:a", 1.0, 0.22).set_delay(0.05 * float(n))
			# 战绩条：深蓝底、粗黑边；顶上一条名字条（我自己黄字，其他白字）
			var pnl := Panel.new()
			pnl.add_theme_stylebox_override("panel", _flat(Color(0.10, 0.16, 0.36, 0.97) if not foe else Color(0.30, 0.06, 0.08, 0.97), 3, Color(0.02, 0.03, 0.08), 3))
			pnl.position = Vector2(x, y)
			pnl.size = Vector2(w, 92)
			pnl.modulate.a = 0.0
			root.add_child(pnl)
			tw.parallel().tween_property(pnl, "modulate:a", 1.0, 0.16).set_delay(0.05 * float(n))
			var nb := Panel.new()
			nb.add_theme_stylebox_override("panel", _flat(Color(0.05, 0.08, 0.20) if not foe else Color(0.16, 0.02, 0.04), 2, Color(0, 0, 0, 0), 0))
			nb.position = Vector2(3, 3)
			nb.size = Vector2(w - 6.0, 26)
			pnl.add_child(nb)
			var nm := _text(17, Color(1.0, 0.86, 0.25) if bool(r["me"]) else Color(1, 1, 1), 4)
			nm.text = String(r["name"])   # 用户 2026-12-10：不显示谁是 AI（人少时人机补位，看起来和真人一样）
			nm.position = Vector2(8, 3)
			nm.size = Vector2(w - 16.0, 26)
			nm.clip_text = true
			pnl.add_child(nm)
			# 第一行：击倒（图标+数）、倒地；第二行：伤害
			if kill_ic != null:
				var ki := TextureRect.new()
				ki.texture = kill_ic
				ki.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				ki.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				ki.position = Vector2(8, 32)
				ki.size = Vector2(30, 26)
				pnl.add_child(ki)
			var k_l := _text(22, Color(1, 1, 1), 6)
			k_l.text = str(int(r["k"]))
			k_l.position = Vector2(40, 30)
			k_l.size = Vector2(44, 28)
			pnl.add_child(k_l)
			# 倒地：用户出图 assets/zt/ui/icons/down.png 就换成图标，没有图先写「倒地」两字（占位）
			var down_p: String = "res://assets/zt/ui/icons/down.png"
			var d_l := _text(17 if not ResourceLoader.exists(down_p) else 22, Color(0.78, 0.84, 1.0) if not ResourceLoader.exists(down_p) else Color(1, 1, 1), 5 if not ResourceLoader.exists(down_p) else 6)
			if ResourceLoader.exists(down_p):
				var di := TextureRect.new()
				di.texture = load(down_p)
				di.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				di.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				di.position = Vector2(w * 0.5, 32)
				di.size = Vector2(30, 26)
				pnl.add_child(di)
				d_l.text = str(int(r["d"]))
				d_l.position = Vector2(w * 0.5 + 32.0, 30)
			else:
				d_l.text = "倒地 %d" % int(r["d"])
				d_l.position = Vector2(w * 0.5, 33)
			d_l.size = Vector2(w * 0.5 - 6.0, 26)
			pnl.add_child(d_l)
			var g_l := _text(20, Color(1, 1, 1), 6)
			g_l.text = "伤害 %d" % int(float(r["dmg"]) * HP_SHOW)
			g_l.position = Vector2(8, 60)
			g_l.size = Vector2(w - 16.0, 28)
			pnl.add_child(g_l)
			if is_same(r, mvp):
				var mv := _text(22, Color(1.0, 0.86, 0.25), 7)
				mv.text = "MVP"
				mv.position = Vector2(x, y - 30.0)
				mv.size = Vector2(w, 28)
				mv.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
				root.add_child(mv)
			var cap: String = "造成伤害最高" if is_same(r, top_d) and float(r["dmg"]) > 0.0 else ("击倒次数最多" if is_same(r, top_k) and int(r["k"]) > 0 else "")
			if cap != "":
				var cl := _text(16, Color(1.0, 0.86, 0.25), 5)
				cl.text = cap
				cl.position = Vector2(x, y + 92.0)
				cl.size = Vector2(w, 24)
				cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				root.add_child(cl)
			x += w
			n += 1
	# 右下：黄「再来一场」（黑字）+ 蓝「继续」（白字），方角粗黑边
	var bx: float = sr.end.x - 30.0 - 230.0 * 2.0 - 14.0
	for it in [["再来一场", Color(1.0, 0.82, 0.12), "again", Color(0.08, 0.07, 0.05), 0], ["继续", Color(0.16, 0.56, 1.0), "home", Color(1, 1, 1), 8]]:
		var b := Button.new()
		b.text = String(it[0])
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_override("font", font)
		b.add_theme_font_size_override("font_size", 30)
		b.add_theme_color_override("font_color", it[3])
		b.add_theme_color_override("font_pressed_color", it[3])
		b.add_theme_color_override("font_hover_color", it[3])
		b.add_theme_color_override("font_outline_color", Color(0.05, 0.06, 0.14))
		b.add_theme_constant_override("outline_size", int(it[4]))
		for stn in ["normal", "hover", "pressed"]:
			var jsb: StyleBox = JellySkin.button(it[1], Vector2(230, 72), stn)   # 果冻按钮图（没图时退回平涂）
			if jsb != null:
				b.add_theme_stylebox_override(stn, jsb)
				continue
			var sb := _flat(it[1], 6, Color(0.03, 0.04, 0.08), 4)
			sb.border_width_bottom = 9
			b.add_theme_stylebox_override(stn, sb)
		b.position = Vector2(bx, sr.end.y - 92.0)
		b.size = Vector2(230, 72)
		b.pivot_offset = Vector2(115, 36)
		b.button_down.connect(_squash.bind(b, true))
		b.button_up.connect(_squash.bind(b, false))
		b.pressed.connect(_after.bind(String(it[2])))
		root.add_child(b)
		bx += 244.0


func _setup_soccer() -> void:
	score_p = 0
	score_e = 0
	# 新 3D 足球一局 3 分 30 秒（之前这里把上面设的 210 又改回了 105，实际只有 1 分 45 秒）
	soccer_t = 210.0 if _c3() else 105.0
	ball_pos = Vector3.ZERO   # 照荒野乱斗：开球时球在中圈正中，两队一样远（以前放在我方这边 -1.8）
	ball_vel = Vector3.ZERO
	ball_holder = {}
	ball_kicker = {}
	ball_lock = 0.0
	soccer_ball = Node3D.new()
	add_child(soccer_ball)
	# ball.glb 的网格是以原点为球心的整球（-0.5..0.5）。以前用 _fit 按"底在 0"缩放，球心落在地面上，
	# 下半个球埋进地砖，看起来只有半个奶酪。现在球心抬到半径高度，整球露出来。
	ball_spin = Node3D.new()
	ball_spin.position.y = BALL_D * 0.5
	soccer_ball.add_child(ball_spin)
	ball_view_last = ball_pos
	_ball_ring_make()
	var b_ps: PackedScene = _scene("ball.glb" if jtheme.is_empty() else JellyMap.file("jelly_ball", "ball.glb"))   # 果冻主题：jelly_map/jelly_ball.glb 到了就换（只换外观，球径照旧按 BALL_D）
	if b_ps != null:
		var bi: Node3D = b_ps.instantiate()
		ball_spin.add_child(bi)
		var bb := AABB()
		var first: bool = true
		for n in bi.find_children("*", "MeshInstance3D", true, false):
			var ab: AABB = (n as MeshInstance3D).get_aabb()
			bb = ab if first else bb.merge(ab)
			first = false
		var big: float = maxf(bb.size.x, maxf(bb.size.y, bb.size.z))
		if big > 0.01:
			bi.scale = Vector3.ONE * (BALL_D / big)
			bi.position = -(bb.position + bb.size * 0.5) * bi.scale.x
		for mn in bi.find_children("*", "MeshInstance3D", true, false):
			var m0: Material = (mn as MeshInstance3D).get_active_material(0)
			if m0 is StandardMaterial3D:
				var md: StandardMaterial3D = m0.duplicate()
				md.albedo_color = Color(1.5, 1.4, 1.0)
				md.emission_enabled = true
				md.emission = Color(1.0, 0.82, 0.16)
				md.emission_energy_multiplier = 0.25
				(mn as MeshInstance3D).set_surface_override_material(0, md)
	else:
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = BALL_D * 0.5
		sm.height = BALL_D
		mi.mesh = sm
		mi.material_override = _mat(Color(1.0, 0.82, 0.16), 0.3)
		ball_spin.add_child(mi)
	# Goal & oven live cleanly in the 2.5D stage; ball.glb stays real 3D!
	if _use_3d():
		_soccer_goals_3d()
	# Spawn 3 defender rats
	for k in 3:
		_spawn_rat(Vector3(6.0 + float(k) * 1.8, 0.0, (float(k) - 1.0) * 3.0), 110.0, 3.2)


func _soccer_rules(dt: float) -> void:
	soccer_t -= dt
	if soccer_t <= 0.0:
		_finish(score_p >= score_e)
		return
	if rats.size() < (1 if not bots.is_empty() else 3):
		_spawn_rat(Vector3(9.0, 0.0, randf_range(-4.0, 4.0)), 110.0, 3.2)
	ball_lock = maxf(0.0, ball_lock - dt)
	if not ball_holder.is_empty():
		if float(ball_holder.get("down", 0.0)) > 0.0:
			_ball_drop()
		else:
			# 球拿在持球人身前，跟着他走
			var hy: float = float(ball_holder.get("yaw_show", ball_holder["yaw"]))
			# 镜头从南边斜着往下看，人朝北（远离镜头）走时，身前 1 米的球会被身体挡住看不见；
			# 朝北时把球再往前放一点（最多多 0.9 米），保证任何方向都看得到手上的球
			var hf := Vector3(sin(hy), 0.0, cos(hy))
			ball_pos = (ball_holder["pos"] as Vector3) + hf * (BALL_HOLD_FWD + 0.9 * maxf(0.0, -hf.z))
			ball_pos.y = 0.0
			ball_vel = Vector3.ZERO
	if ball_holder.is_empty():
		ball_pos += ball_vel * dt
		# 球的减速（用户 2026-12-11：踢出去像撞了空气墙，落不到角落）。原来每秒衰减 2.5 倍，普通一脚只滚 6.6 米就停；
		# 现在按"比例阻力 + 恒定摩擦"：普通踢约 12.7 米、大招约 20 米，最后干脆停住，不会拖着慢慢蹭
		var bsp: float = ball_vel.length()
		if bsp > 0.0:
			var nsp: float = maxf(0.0, bsp - (BALL_DRAG * bsp + BALL_FRICTION) * dt)
			ball_vel = ball_vel * (nsp / bsp)
		# 球撞到木箱、岛台、台面这些实心格会弹开，不会穿进去停在人够不着的地方（用户 2026-12-11：球要在任何地方都踢得到）
		var bp1: Vector3 = _push_out(ball_pos, BALL_D * 0.42)
		var bn: Vector3 = bp1 - ball_pos
		bn.y = 0.0
		if bn.length() > 0.001:
			bn = bn.normalized()
			var vn: float = ball_vel.dot(bn)
			if jelly != null and vn < -4.0:
				jelly.jiggle(jelly.block_at(ball_pos - bn * 1.0), 1.5 - vn * 0.25, -bn)   # 球撞到的岛台 / 木箱 Q 弹
			if vn < 0.0:
				ball_vel -= bn * vn * (1.0 + BALL_BOUNCE)
			ball_pos = bp1
		if jelly != null and ball_vel.length() > 9.0 and ball_lock < 0.3:
			# 果冻：射出去的快球砸到对手（踢球人的对手），对手被弹倒，球往回弹一点
			for u in ([chef] + bots):
				if u.is_empty() or _ball_team(u) == _ball_team(ball_kicker) or ball_kicker.is_empty():
					continue
				var bd: Vector3 = (u["pos"] as Vector3) - ball_pos
				bd.y = 0.0
				if bd.length() < 1.0 and jelly.ball_hit(u, ball_vel, ball_kicker):
					ball_vel = -ball_vel * 0.25 + Vector3(randf_range(-1.5, 1.5), 0.0, randf_range(-1.5, 1.5))
					break
		_ball_pickup()
	var lim_x: float = float(COLS) * CELL * 0.5 - 0.8
	var lim_z: float = float(ROWS) * CELL * 0.5 - 0.8
	if absf(ball_pos.z) > lim_z:
		ball_pos.z = clampf(ball_pos.z, -lim_z, lim_z)
		ball_vel.z = -ball_vel.z * BALL_BOUNCE
	if ball_pos.x > lim_x and absf(ball_pos.z) < 2.8:
		score_p += 1
		_xp_add(true, 25.0)
		_sfx("win")
		_say("漂亮破门！ %d - %d" % [score_p, score_e])
		if _c3():
			_goal_show(0, Vector3(lim_x + 0.4, 1.0, clampf(ball_pos.z, -2.4, 2.4)), score_p < 2)
		ball_pos = Vector3.ZERO
		ball_vel = Vector3.ZERO
		ball_holder = {}
		if score_p >= 2:
			_finish(true)
			return
	elif ball_pos.x < -lim_x and absf(ball_pos.z) < 2.8:
		score_e += 1
		_say(("对手进球了！ %d - %d" if not bots.is_empty() else "被老鼠进了球！ %d - %d") % [score_p, score_e])
		if _c3():
			_goal_show(1, Vector3(-lim_x - 0.4, 1.0, clampf(ball_pos.z, -2.4, 2.4)), score_e < 2)
		ball_pos = Vector3.ZERO
		ball_vel = Vector3.ZERO
		ball_holder = {}
		if score_e >= 2:
			# 和我方一样先进 2 球的一方直接赢（之前对方进几个球都不结束，只能等时间到）
			_finish(false)
			return
	elif absf(ball_pos.x) > lim_x:
		ball_pos.x = clampf(ball_pos.x, -lim_x, lim_x)
		ball_vel.x = -ball_vel.x * BALL_BOUNCE
	if _c3() and ball_vel.length() > 9.0:
		# 照影片 A：被锅击飞的奶酪球拖着一条火焰
		ball_fx_t -= dt
		if ball_fx_t <= 0.0:
			ball_fx_t = 0.035
			_fx_parts("flame", ball_pos + Vector3(0.0, 0.7, 0.0) - ball_vel.normalized() * 0.7, 3, 1.0, 1.9, 0.36, 1.0, 40.0, 0.25)
	if soccer_ball != null:
		soccer_ball.position = ball_pos
	_ball_view(dt)


func _goal_show(team: int, gp: Vector3, pause: bool) -> void:
	# 进球演出（两边都有）：球门口炸开白烟、碎片和火花，弹大字；进球方的人全体欢呼，丢球方低头垂肩
	if demo:
		print("ZTGOAL team=", team, " score=", score_p, "-", score_e, " t=", snappedf(clock, 0.1))
	_fx_parts("smoke", gp, 9, 3.2, 1.5, 0.8, 1.5, 70.0, 0.6)
	_fx_parts("crumb", gp, 14, 8.0, 0.6, 1.0, -14.0, 75.0, 0.3)
	_fx_parts("spark", gp, 16, 10.0, 0.5, 0.5, -6.0, 80.0, 0.2)
	_hit_star(gp + Vector3(0, 0.6, 0), 3.4)
	if team == 0:
		_sfx_k("confirmation", -10.0)
		_big_banner("GOAL!!", Color(1.0, 0.78, 0.16), 104.0, 112)   # 放在比分下面，不挡比分
		_confetti()
	else:
		_sfx_k("impactSoft_heavy", -8.0)
		_big_banner("对方进球！", Color(1.0, 0.42, 0.36), 104.0, 96)
	if not pause:
		return   # 这一球直接赢了：结算自己有欢呼，不再停顿
	goal_show_t = 1.9
	goal_show_team = team
	# 镜头转过去看进球的球门口（进球方在门前欢呼），停顿完再回到主厨
	cam_focus_p = Vector3(gp.x * 0.82, 0.0, 0.0)
	cam_focus_t = 1.9
	var units: Array = bots.duplicate()
	if not chef.is_empty() and float(chef.get("down", 0.0)) <= 0.0:
		units.append(chef)
	for u in units:
		if float(u.get("down", 0.0)) > 0.0:
			continue
		var an: AnimationPlayer = u.get("anim")
		var inst: Node3D = u.get("inst")
		if an == null:
			continue
		if _ball_team(u) == team:
			if an.has_animation("cheer"):
				an.speed_scale = 1.0
				an.get_animation("cheer").loop_mode = Animation.LOOP_LINEAR
				an.play("cheer", 0.15)
		else:
			if an.has_animation("idle"):
				an.play("idle", 0.2)
				an.speed_scale = 0.55
			if inst != null:
				_sad_pose(inst)


func _goal_show_end() -> void:
	# 庆祝完：所有人回开球位，球放回中圈
	ball_pos = Vector3.ZERO
	ball_vel = Vector3.ZERO
	ball_holder = {}
	for b in bots:
		if b.get("inst") != null:
			_sad_pose(b["inst"], false)
		if float(b["down"]) <= 0.0:
			b["pos"] = b["home"]
			b["v"] = 0.0
			b["push"] = Vector3.ZERO
			(b["node"] as Node3D).position = b["pos"]
			_bot_anim(b, "idle", 0.0)
	if chef.get("inst") != null:
		_sad_pose(chef["inst"], false)
	if float(chef.get("down", 0.0)) <= 0.0:
		chef["pos"] = _cell_pos(start_cell)
		chef["vel"] = Vector3.ZERO
		var an: AnimationPlayer = chef.get("anim")
		if an != null and an.has_animation("idle"):
			an.speed_scale = 1.0
			an.play("idle", 0.2)
	if soccer_ball != null:
		soccer_ball.position = ball_pos


func _ball_team(u: Dictionary) -> int:
	return 0 if is_same(u, chef) else int(u.get("team", 0))


func _ball_pickup() -> void:
	# 球在地上：谁先碰到谁拿（踢球的人刚踢出的 0.45 秒内自己捡不回来）
	var best: Dictionary = {}
	var best_d: float = BALL_GRAB_R
	var cands: Array = []
	if not chef.is_empty() and float(chef.get("down", 0.0)) <= 0.0:
		cands.append(chef)
	for b in bots:
		if float(b["down"]) <= 0.0:
			cands.append(b)
	for u in cands:
		# 刚踢出的前 0.2 秒谁都接不住（球先飞出去），踢球的人自己 0.45 秒内接不住
		if ball_lock > 0.25 or (ball_lock > 0.0 and is_same(u, ball_kicker)):
			continue
		var d: Vector3 = (u["pos"] as Vector3) - ball_pos
		d.y = 0.0
		if d.length() < best_d:
			best_d = d.length()
			best = u
	if best.is_empty():
		return
	if demo:
		print("ZTBALL pickup ", "chef" if is_same(best, chef) else String(best.get("name", "?")), " team=", _ball_team(best) if not best.is_empty() else -1, " pos=", ball_pos.snapped(Vector3(0.1,0.1,0.1)), " t=", snappedf(clock, 0.1))
	ball_holder = best
	ball_vel = Vector3.ZERO
	_sfx("coin")
	if _c3():
		_wave_ring(best["pos"], Color(1.0, 0.92, 0.45) if _ball_team(best) == 0 else Color(1.0, 0.45, 0.4), 1.3)
	if is_same(best, chef):
		_pop(chef["pos"] + Vector3(0, 2.2, 0), "拿到球！", Color(1.0, 0.92, 0.4), false)


func _ball_kick(u: Dictionary, dir: Vector3, speed: float) -> void:
	# 持球人把球踢出去
	dir.y = 0.0
	if dir.length() < 0.05:
		var yw: float = float(u["yaw"])
		dir = Vector3(sin(yw), 0.0, cos(yw))
	dir = dir.normalized()
	if demo:
		print("ZTBALL kick ", "chef" if is_same(u, chef) else String(u.get("name", "?")), " team=", _ball_team(u) if not u.is_empty() else -1, " pos=", ball_pos.snapped(Vector3(0.1,0.1,0.1)), " t=", snappedf(clock, 0.1))
	ball_holder = {}
	ball_kicker = u
	u["calm"] = 0.0   # 踢球也算出手
	ball_lock = 0.45
	ball_pos = (u["pos"] as Vector3) + dir * BALL_HOLD_FWD
	ball_pos.y = 0.0
	ball_vel = dir * speed
	_burst(ball_pos + Vector3(0, BALL_D * 0.5, 0), Color(1.0, 0.85, 0.2), 10 if is_same(u, chef) else 6, 5.0)
	if _c3():
		_fx_parts("smoke", ball_pos + Vector3(0, 0.3, 0), 4, 2.4, 0.9, 0.5, 0.8, 60.0, 0.4)


func _ball_drop() -> void:
	# 持球人被击倒：球掉在原地，轻轻弹开一点
	if demo:
		print("ZTBALL drop ", "chef" if is_same(ball_holder, chef) else String(ball_holder.get("name", "?")), " team=", _ball_team(ball_holder) if not ball_holder.is_empty() else -1, " pos=", ball_pos.snapped(Vector3(0.1,0.1,0.1)), " t=", snappedf(clock, 0.1))
	var a: float = randf() * TAU
	ball_holder = {}
	ball_kicker = {}
	ball_lock = 0.0
	ball_vel = Vector3(cos(a), 0.0, sin(a)) * 2.5


func _ball_ring_make() -> void:
	# 白色缺口圆环（照荒野乱斗：球在地上没人拿时，球周围有一圈慢慢转的白色弧线）
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform float arc = 0.78;
uniform float alpha = 0.95;
uniform vec3 tint = vec3(1.0);
void fragment() {
	vec2 c = UV - vec2(0.5);
	float ang = atan(c.y, c.x) / 6.2831853 + 0.5;
	float m = smoothstep(0.0, 0.015, arc - ang) * smoothstep(0.0, 0.015, ang);
	vec4 t = texture(tex, UV);
	ALBEDO = tint;
	ALPHA = clamp(t.a * m * alpha, 0.0, 1.0);
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("arc", 0.78)
	mat.set_shader_parameter("alpha", 0.95)
	var rt: String = "res://assets/zt/fx/kp/circle_03.png"
	if ResourceLoader.exists(rt):
		mat.set_shader_parameter("tex", load(rt))
	ball_ring = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(BALL_D * 1.85, BALL_D * 1.85)
	q.orientation = PlaneMesh.FACE_Y
	ball_ring.mesh = q
	ball_ring.material_override = mat
	ball_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ball_ring.position.y = 0.04
	soccer_ball.add_child(ball_ring)
	# 持球人脚下的圈：同一张圆环贴图、整圈、染队伍颜色，挂在场景根上跟着持球人走
	carry_ring = MeshInstance3D.new()
	var q2 := QuadMesh.new()
	q2.size = Vector2(2.7, 2.7)
	q2.orientation = PlaneMesh.FACE_Y
	carry_ring.mesh = q2
	var cm: ShaderMaterial = mat.duplicate()
	cm.set_shader_parameter("arc", 1.01)
	cm.set_shader_parameter("alpha", 0.0)
	carry_ring.material_override = cm
	carry_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(carry_ring)
	# 圈里再加一道实心细环，颜色跟队伍走，远处也看得清
	var inner: MeshInstance3D = _ring(Color(1, 1, 1, 0.95), 1.02, 0.11)
	inner.name = "inner"
	carry_ring.add_child(inner)
	# 踢球路线长条
	var ksh := Shader.new()
	ksh.code = """shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform float alpha = 0.0;
void fragment() {
	// UV.x 横向（0..1），UV.y 沿长度（0=球这头，1=最远处）
	float edge = smoothstep(0.30, 0.48, abs(UV.x - 0.5));
	float body = mix(0.30, 0.85, edge);
	float tail = smoothstep(1.0, 0.82, UV.y) * smoothstep(0.0, 0.06, UV.y);
	ALBEDO = vec3(1.0);
	ALPHA = body * tail * alpha;
}
"""
	var km := ShaderMaterial.new()
	km.shader = ksh
	km.set_shader_parameter("alpha", 0.0)
	kick_line = MeshInstance3D.new()
	var q3 := QuadMesh.new()
	q3.size = Vector2(BALL_D * 0.9, 1.0)
	q3.orientation = PlaneMesh.FACE_Y
	kick_line.mesh = q3
	kick_line.material_override = km
	kick_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(kick_line)


func _ball_view(dt: float) -> void:
	# 球的显示：滚动、持球时轻微上下颠、地上无人持球时的白圈。联机时也每帧调用（位置由服务器给）
	if soccer_ball == null or ball_spin == null:
		return
	# 联机代码会直接转外层节点的 rotation.z；外层一转，抬高的球会绕地面画圈，所以把它清掉，滚动只转球体本身
	soccer_ball.rotation = Vector3.ZERO
	var mv: Vector3 = ball_pos - ball_view_last
	mv.y = 0.0
	ball_view_last = ball_pos
	if mv.length() > 0.0005 and mv.length() < 3.0:
		var ax: Vector3 = Vector3.UP.cross(mv.normalized())
		ball_spin.transform.basis = Basis(ax, mv.length() / (BALL_D * 0.5)) * ball_spin.transform.basis
		ball_spin.transform.basis = ball_spin.transform.basis.orthonormalized()
	var held: bool = not ball_holder.is_empty()
	var lift: float = BALL_D * 0.5
	if held:
		# 带球跑时球贴着脚前一颠一颠
		var spd: float = mv.length() / maxf(dt, 0.0001)
		lift += 0.12 + absf(sin(clock * 9.0)) * 0.16 * clampf(spd / 5.0, 0.0, 1.0)
	ball_spin.position.y = lerpf(ball_spin.position.y, lift, 1.0 - exp(-dt * 18.0))
	if carry_ring != null:
		var cmat: ShaderMaterial = carry_ring.material_override
		var ca: float = float(cmat.get_shader_parameter("alpha"))
		if held:
			var hp3: Vector3 = ball_holder["pos"]
			carry_ring.position = Vector3(hp3.x, 0.05, hp3.z)
			var mine: bool = _ball_team(ball_holder) == 0
			cmat.set_shader_parameter("tint", Vector3(0.35, 0.75, 1.0) if mine else Vector3(1.0, 0.35, 0.30))
			var inner_m: StandardMaterial3D = (carry_ring.get_node("inner") as MeshInstance3D).material_override
			if inner_m != null:
				inner_m.albedo_color = Color(0.45, 0.85, 1.0, minf(0.95, 0.53 * ca)) if mine else Color(1.0, 0.40, 0.32, minf(0.95, 0.53 * ca))
			carry_ring.rotation.y += dt * 1.6
			var pulse: float = 1.0 + 0.06 * sin(clock * 6.0)
			carry_ring.scale = Vector3(pulse, 1.0, pulse)
		cmat.set_shader_parameter("alpha", lerpf(ca, 1.8 if held else 0.0, 1.0 - exp(-dt * 14.0)))
		if not held:
			var im2: StandardMaterial3D = (carry_ring.get_node("inner") as MeshInstance3D).material_override
			if im2 != null:
				im2.albedo_color.a = 0.0
	if kick_line != null:
		var kmat: ShaderMaterial = kick_line.material_override
		var ka: float = float(kmat.get_shader_parameter("alpha"))
		var mine_c: bool = held and is_same(ball_holder, chef)
		if mine_c:
			# 方向：拉右摇杆=摇杆方向，否则=对方球门（和点一下攻击自动踢的方向一致）；长度=这一脚球大约能滚多远
			var kdir := Vector3(aim.x, 0.0, aim.y) if (aim_id != -1 and aim.length() > 0.2) else Vector3(float(COLS) * CELL * 0.5, 0.0, 0.0) - (chef["pos"] as Vector3)
			kdir.y = 0.0
			if kdir.length() > 0.05:
				kdir = kdir.normalized()
				var klen: float = (24.0 if float(chef.get("energy", 0.0)) >= 100.0 and want_ult else 16.5) / 2.5
				var start: Vector3 = ball_pos + kdir * (BALL_D * 0.5)
				kick_line.position = start + kdir * (klen * 0.5) + Vector3(0, 0.06, 0)
				kick_line.rotation = Vector3(0.0, atan2(kdir.x, kdir.z), 0.0)
				kick_line.scale = Vector3(1.0, 1.0, klen)
		kmat.set_shader_parameter("alpha", lerpf(ka, 1.0 if mine_c else 0.0, 1.0 - exp(-dt * 16.0)))
	if ball_ring != null:
		ball_ring.rotation.y -= dt * 2.2
		var want_a: float = 0.0 if held else 0.95
		var mat: ShaderMaterial = ball_ring.material_override
		var a0: float = float(mat.get_shader_parameter("alpha"))
		mat.set_shader_parameter("alpha", lerpf(a0, want_a, 1.0 - exp(-dt * 12.0)))


func _sway_bushes(dt: float) -> void:
	for bc in bushes:
		if not blocks.has(bc):
			continue
		var holder: Node3D = blocks[bc]
		if not is_instance_valid(holder) or not holder.has_meta("sway_node"):
			continue
		var sw: Node3D = holder.get_meta("sway_node")
		var bpos: Vector3 = holder.position
		var target_tilt := Vector3.ZERO
		# Check chef proximity -> bush bends away and rustles!
		if not chef.is_empty():
			var d: Vector3 = bpos - chef["pos"]
			d.y = 0.0
			if d.length() < 2.2:
				var push: Vector3 = d.normalized() if d.length() > 0.05 else Vector3(1, 0, 0)
				var rustle: float = sin(clock * 22.0) * 6.0
				target_tilt = Vector3(push.z * 16.0 + rustle, 0.0, -push.x * 16.0 + rustle)
		# Check rat proximity too
		for r in rats:
			if not r["dead"]:
				var dr: Vector3 = bpos - r["pos"]
				dr.y = 0.0
				if dr.length() < 1.8:
					var pr: Vector3 = dr.normalized() if dr.length() > 0.05 else Vector3(1, 0, 0)
					target_tilt += Vector3(pr.z * 11.0, 0.0, -pr.x * 11.0)
		sw.rotation_degrees = sw.rotation_degrees.lerp(target_tilt, minf(1.0, dt * 10.0))
