extends Node2D
# Roguelike tower defense, level 1. Everything is drawn in _draw(); the HUD is
# built from Control nodes in code. `-- --demo` plays itself for preview renders.

const VW: float = 1280.0
const VH: float = 720.0
var MW: float = 2400.0
var MH: float = 1400.0
const G: String = "res://assets/dl/game/"
const ROAD: float = 46.0
const LANES: Array = [
	[Vector2(-80, 240), Vector2(300, 220), Vector2(560, 330), Vector2(620, 560), Vector2(860, 640), Vector2(1060, 520), Vector2(1080, 330), Vector2(1300, 250), Vector2(1520, 340), Vector2(1560, 560), Vector2(1640, 700), Vector2(1900, 720), Vector2(2215, 700)],
	[Vector2(-80, 1160), Vector2(260, 1180), Vector2(450, 1040), Vector2(520, 880), Vector2(760, 840), Vector2(940, 960), Vector2(1000, 1160), Vector2(1240, 1230), Vector2(1460, 1120), Vector2(1540, 900), Vector2(1640, 700), Vector2(1900, 720), Vector2(2215, 700)],
]
const RIVER: Array = [Vector2(1850, -80), Vector2(1790, 220), Vector2(1840, 480), Vector2(1800, 712), Vector2(1760, 950), Vector2(1830, 1200), Vector2(1780, 1480)]
const GATE: Vector2 = Vector2(2215, 700)
# Hand-painted level (kit background 5, 1920x1080): one entrance over the bridge, two exits at the bottom.
const BG_LANES: Array = [
	[Vector2(-90, 147), Vector2(180, 147), Vector2(600, 144), Vector2(1050, 144), Vector2(1320, 158), Vector2(1448, 225), Vector2(1478, 338), Vector2(1425, 435), Vector2(1290, 477), Vector2(1110, 483), Vector2(975, 510), Vector2(900, 600), Vector2(870, 705), Vector2(855, 810), Vector2(960, 885), Vector2(1110, 930), Vector2(1200, 1020), Vector2(1215, 1150)],
	[Vector2(-90, 147), Vector2(180, 147), Vector2(600, 144), Vector2(1050, 144), Vector2(1320, 158), Vector2(1448, 225), Vector2(1478, 338), Vector2(1425, 435), Vector2(1290, 477), Vector2(1110, 483), Vector2(975, 510), Vector2(900, 600), Vector2(870, 705), Vector2(855, 810), Vector2(720, 870), Vector2(600, 930), Vector2(540, 1035), Vector2(525, 1150)],
]
# kitchen level 1: two entrances (left, top) merging before the exit. Points sit on the measured
# centre of the painted road (1672x941 map image); the road is about 72 px wide there.
const K_LANES: Array = [
	[Vector2(-90, 445), Vector2(37, 440), Vector2(76, 438), Vector2(116, 438), Vector2(155, 441), Vector2(194, 443), Vector2(233, 441), Vector2(271, 434), Vector2(306, 421), Vector2(338, 400), Vector2(367, 374), Vector2(395, 346), Vector2(423, 318), Vector2(452, 292), Vector2(477, 269), Vector2(496, 251), Vector2(512, 240), Vector2(535, 236), Vector2(566, 234), Vector2(602, 231), Vector2(641, 226), Vector2(679, 222), Vector2(717, 223), Vector2(753, 234), Vector2(783, 253), Vector2(806, 281), Vector2(818, 315), Vector2(819, 350), Vector2(809, 383), Vector2(789, 409), Vector2(760, 428), Vector2(726, 442), Vector2(691, 455), Vector2(659, 472), Vector2(634, 496), Vector2(618, 527), Vector2(613, 559), Vector2(621, 588), Vector2(641, 611), Vector2(668, 630), Vector2(698, 647), Vector2(729, 660), Vector2(761, 665), Vector2(796, 662), Vector2(832, 655), Vector2(869, 645), Vector2(905, 631), Vector2(936, 610), Vector2(962, 583), Vector2(980, 551), Vector2(990, 515), Vector2(996, 477), Vector2(1000, 442), Vector2(1005, 411), Vector2(1014, 385), Vector2(1029, 361), Vector2(1052, 340), Vector2(1083, 326), Vector2(1118, 321), Vector2(1154, 326), Vector2(1188, 339), Vector2(1219, 360), Vector2(1241, 387), Vector2(1255, 420), Vector2(1258, 457), Vector2(1254, 495), Vector2(1245, 532), Vector2(1237, 567), Vector2(1234, 601), Vector2(1239, 635), Vector2(1253, 668), Vector2(1275, 698), Vector2(1305, 721), Vector2(1340, 737), Vector2(1378, 744), Vector2(1417, 745), Vector2(1456, 740), Vector2(1494, 733), Vector2(1532, 728), Vector2(1570, 726), Vector2(1606, 725), Vector2(1640, 725), Vector2(1760, 722)],
	[Vector2(455, -90), Vector2(468, 20), Vector2(459, 59), Vector2(454, 97), Vector2(455, 135), Vector2(466, 171), Vector2(486, 200), Vector2(514, 220), Vector2(549, 231), Vector2(587, 233), Vector2(625, 229), Vector2(664, 224), Vector2(702, 223), Vector2(739, 229), Vector2(772, 245), Vector2(798, 270), Vector2(814, 302), Vector2(819, 337), Vector2(813, 371), Vector2(797, 401), Vector2(771, 423), Vector2(739, 438), Vector2(704, 450), Vector2(670, 465), Vector2(642, 486), Vector2(623, 514), Vector2(615, 546), Vector2(619, 576), Vector2(634, 602), Vector2(658, 622), Vector2(688, 640), Vector2(718, 653), Vector2(749, 661), Vector2(783, 661), Vector2(818, 657), Vector2(856, 649), Vector2(892, 636), Vector2(925, 618), Vector2(953, 594), Vector2(975, 563), Vector2(988, 528), Vector2(995, 491), Vector2(998, 454), Vector2(1001, 421), Vector2(1007, 393), Vector2(1021, 369), Vector2(1043, 347), Vector2(1072, 329), Vector2(1107, 320), Vector2(1144, 322), Vector2(1179, 333), Vector2(1211, 352), Vector2(1236, 378), Vector2(1253, 410), Vector2(1259, 447), Vector2(1256, 485), Vector2(1247, 522), Vector2(1237, 558), Vector2(1232, 592), Vector2(1234, 626), Vector2(1246, 658), Vector2(1266, 689), Vector2(1294, 714), Vector2(1328, 732), Vector2(1364, 742), Vector2(1403, 745), Vector2(1442, 741), Vector2(1481, 735), Vector2(1519, 729), Vector2(1557, 726), Vector2(1591, 725), Vector2(1618, 725), Vector2(1640, 725), Vector2(1760, 722)],
]
const K_SPOTS: Array = [Vector2(318, 185), Vector2(568, 140), Vector2(856, 165), Vector2(1202, 235), Vector2(232, 345), Vector2(706, 335), Vector2(1120, 430), Vector2(1404, 447), Vector2(165, 558), Vector2(470, 525), Vector2(862, 535), Vector2(1364, 637), Vector2(572, 740), Vector2(887, 755), Vector2(1134, 738)]
# kitchen reskin: tower -> [name, note, sprite, facing of the art (1 right, -1 left, 0 never flip), height]
const K_TOWERS: Dictionary = {
	"fire": ["辣椒喷枪", "射速快 灼烧", "tw_fire", 1, 176.5, Vector2(0.95, 0.40)],
	"rock": ["肉丸投石机", "范围爆炸", "tw_rock", 1, 200.3, Vector2(0.20, 0.12)],
	"chain": ["高压锅", "蒸汽范围减速", "tw_chain", 0, 195.1, Vector2(0.5, 0.12)],
	"spike": ["胡椒炮", "单体重击", "tw_spike", 1, 230.4, Vector2(0.93, 0.42)],
	"cat": ["猫厨师营", "三只猫上路堵住老鼠", "tw_cat", 0, 238.0, Vector2(0.5, 0.5)],
}
# foe -> [sprite, height, tint]
const K_FOES: Dictionary = {
	"grunt": ["r1", 68.9, Color(1, 1, 1)],
	"goblin": ["r1", 53.8, Color(1.0, 0.92, 0.8)],
	"runner": ["r2", 37.0, Color(1, 1, 1)],
	"swarm": ["r2", 26.9, Color(0.92, 0.88, 1.0)],
	"knight": ["r3", 70.6, Color(1, 1, 1)],
	"orc": ["r3", 84.0, Color(0.86, 0.8, 0.78)],
	"mage": ["r5", 77.3, Color(0.85, 1.0, 0.85)],
	"tank": ["r4", 90.7, Color(1, 1, 1)],
	"golem": ["r4", 117.6, Color(0.8, 0.74, 0.74)],
	"zombie": ["r1", 77.3, Color(0.78, 0.95, 0.74)],
	"ghoul": ["r5", 72.2, Color(1, 1, 1)],
	"boss": ["r6", 147.8, Color(1, 1, 1)],
}
# tower -> [seconds between shots, damage]
const K_PACE: Dictionary = {"fire": [0.22, 4.6], "rock": [2.4, 46.0], "chain": [2.2, 14.0], "spike": [1.0, 40.0]}
# swivelling tops: kind -> [length, pivot inside the art (0..1), muzzle inside the art (0..1)]
# swivelling barrels cut out of the one-piece tower art (tools/split_turret.py prints these numbers):
# kind -> [barrel length / tower height, pivot in barrel art, muzzle in barrel art, pivot in tower art, art's own angle, barrel behind base]
const K_TT: Dictionary = {
	"fire": [0.494, Vector2(0.190, 0.5), Vector2(0.882, 0.5), Vector2(0.617, 0.303), -0.735, false],
	"spike": [1.089, Vector2(0.465, 0.532), Vector2(0.968, 0.532), Vector2(0.464, 0.309), -0.164, true],
}
# on-screen scale of rats and towers; small units on a wide road make the map read as big
# units are small, like an army seen from above (Kingdom Rush scale), and come in bigger numbers
const K_UNIT: float = 0.47
const K_HORDE: float = 1.0
# rendered art: sprite -> [height on screen, the kind height it was sized for]
const K3_H: Dictionary = {"r1": [40.0, 68.9], "r2": [27.0, 37.0], "r3": [52.0, 70.6], "r4": [72.0, 90.7], "r5": [54.0, 72.2], "r6": [104.0, 147.8]}
const K_TW: float = 0.8
# jointed rat built from separate body parts (tools/rig_parts.py). Lengths are in part pixels; the whole
# figure stands K_RIG_H tall. pivot = where each part hinges, as a fraction of its own image.
const K_RIG_H: float = 334.0
const K_RIG: Dictionary = {
	"hip": 86.0, "bob": 5.0, "torso_rot": 0.30, "torso_sway": 0.03, "neck": Vector2(16, -110), "head_rot": -0.30, "head_sway": 0.05,
	"sh_f": Vector2(16, -73), "sh_b": Vector2(30, -76), "arm_rot": -0.30, "arm_swing": 0.10, "hand": Vector2(20, 74),
	"tail_at": Vector2(-49, -23), "tail_rot": -0.30, "tail_wag": 0.22, "leg_f_dx": 8.0, "leg_b_dx": -12.0, "leg_swing": 0.5, "leg_lift": 8.0,
}
const K_RIG_PIVOT: Dictionary = {
	"torso": Vector2(0.5, 0.88), "head": Vector2(0.36, 0.88), "arm_f": Vector2(0.47, 0.15), "arm_b": Vector2(0.62, 0.15),
	"tail": Vector2(0.93, 0.38), "leg_f": Vector2(0.36, 0.2), "leg_b": Vector2(0.42, 0.2), "spear": Vector2(0.46, 0.5),
}
const K_RIG_ORDER: Array = ["tail", "leg_b", "arm_b", "torso", "leg_f", "head", "spear", "arm_f"]
# jointed cat chef (same scheme as the rat rig)
const K_CRIG_H: float = 463.0
const K_CRIG: Dictionary = {
	"hip": 142.0, "bob": 5.0, "neck": Vector2(-1, -146), "head_rot": -0.08,
	"sh_f": Vector2(-9, -114), "hand_f": Vector2(-10, 113), "sh_b": Vector2(6, -112), "hand_b": Vector2(-10, 111), "lid_sx": 0.5,
	"tail_at": Vector2(-29, -4), "leg_f_dx": 8.0, "leg_b_dx": -12.0,
}
const K_CRIG_PIVOT: Dictionary = {
	"torso": Vector2(0.59, 0.73), "head": Vector2(0.62, 0.96), "arm_f": Vector2(0.76, 0.11), "arm_b": Vector2(0.73, 0.11), "tail": Vector2(0.9, 0.65),
	"leg_f": Vector2(0.68, 0.12), "leg_b": Vector2(0.64, 0.12), "pin": Vector2(0.17, 0.4), "lid": Vector2(0.5, 0.5),
}
const K_CRIG_ORDER: Array = ["tail", "leg_b", "leg_f", "arm_b", "torso", "lid", "head", "pin", "arm_f"]
# how many bites each kind of rat takes out of the cheese
const K_BITE: Dictionary = {"grunt": 1, "goblin": 1, "runner": 1, "swarm": 1, "knight": 2, "zombie": 2, "ghoul": 2, "mage": 2, "orc": 3, "tank": 3, "golem": 4, "boss": 8}
var K_CHEESE_BACK: float = 200.0
var K_CANNON: Vector2 = Vector2(1160, 985)
# level 2: the stove. Three lanes (left edge, top edge, and a hole by the burner), 17 pans.
const K_LANES2: Array = [
	[Vector2(-90, 372), Vector2(35, 373), Vector2(79, 374), Vector2(123, 377), Vector2(165, 384), Vector2(205, 395), Vector2(245, 407), Vector2(282, 410), Vector2(315, 398), Vector2(341, 372), Vector2(363, 338), Vector2(387, 305), Vector2(418, 277), Vector2(453, 254), Vector2(491, 236), Vector2(531, 221), Vector2(572, 210), Vector2(614, 203), Vector2(658, 200), Vector2(700, 202), Vector2(741, 211), Vector2(777, 229), Vector2(806, 257), Vector2(825, 292), Vector2(836, 331), Vector2(836, 368), Vector2(822, 395), Vector2(793, 409), Vector2(753, 415), Vector2(710, 418), Vector2(667, 424), Vector2(627, 435), Vector2(593, 455), Vector2(567, 485), Vector2(546, 519), Vector2(523, 551), Vector2(492, 572), Vector2(454, 581), Vector2(413, 579), Vector2(370, 575), Vector2(327, 573), Vector2(285, 578), Vector2(247, 591), Vector2(217, 614), Vector2(202, 646), Vector2(206, 680), Vector2(227, 708), Vector2(260, 729), Vector2(300, 740), Vector2(343, 746), Vector2(386, 746), Vector2(430, 741), Vector2(472, 732), Vector2(511, 719), Vector2(549, 701), Vector2(585, 678), Vector2(620, 653), Vector2(655, 627), Vector2(692, 605), Vector2(731, 591), Vector2(773, 584), Vector2(815, 585), Vector2(855, 595), Vector2(889, 615), Vector2(912, 643), Vector2(921, 678), Vector2(914, 714), Vector2(900, 751), Vector2(890, 787), Vector2(894, 819), Vector2(916, 844), Vector2(951, 860), Vector2(992, 868), Vector2(1036, 870), Vector2(1079, 867), Vector2(1122, 860), Vector2(1162, 849), Vector2(1201, 833), Vector2(1238, 812), Vector2(1274, 788), Vector2(1309, 763), Vector2(1345, 740), Vector2(1381, 724), Vector2(1419, 720), Vector2(1455, 731), Vector2(1487, 754), Vector2(1514, 786), Vector2(1539, 819), Vector2(1567, 850), Vector2(1595, 872), Vector2(1620, 885), Vector2(1638, 891), Vector2(1760, 900)],
	[Vector2(925, -90), Vector2(920, 35), Vector2(911, 76), Vector2(907, 118), Vector2(910, 159), Vector2(921, 199), Vector2(934, 238), Vector2(942, 277), Vector2(940, 317), Vector2(934, 357), Vector2(931, 393), Vector2(941, 423), Vector2(967, 446), Vector2(1002, 462), Vector2(1041, 475), Vector2(1077, 492), Vector2(1105, 517), Vector2(1124, 549), Vector2(1142, 584), Vector2(1167, 615), Vector2(1201, 637), Vector2(1240, 651), Vector2(1281, 661), Vector2(1321, 672), Vector2(1357, 685), Vector2(1392, 699), Vector2(1427, 714), Vector2(1461, 734), Vector2(1492, 760), Vector2(1519, 792), Vector2(1544, 826), Vector2(1572, 855), Vector2(1604, 876), Vector2(1638, 891), Vector2(1760, 900)],
	[Vector2(1121, 265), Vector2(1133, 226), Vector2(1151, 190), Vector2(1180, 161), Vector2(1216, 141), Vector2(1256, 129), Vector2(1298, 125), Vector2(1339, 129), Vector2(1379, 142), Vector2(1414, 163), Vector2(1442, 192), Vector2(1460, 228), Vector2(1465, 267), Vector2(1456, 306), Vector2(1436, 341), Vector2(1405, 368), Vector2(1369, 388), Vector2(1329, 403), Vector2(1289, 415), Vector2(1249, 430), Vector2(1212, 449), Vector2(1180, 474), Vector2(1154, 503), Vector2(1139, 535), Vector2(1139, 569), Vector2(1154, 601), Vector2(1183, 627), Vector2(1220, 645), Vector2(1261, 656), Vector2(1302, 667), Vector2(1341, 679), Vector2(1377, 692), Vector2(1411, 706), Vector2(1445, 723), Vector2(1478, 746), Vector2(1506, 776), Vector2(1532, 809), Vector2(1559, 841), Vector2(1587, 866), Vector2(1614, 882), Vector2(1638, 891), Vector2(1760, 900)],
]
const K_SPOTS2: Array = [Vector2(507, 127), Vector2(748, 90), Vector2(1047, 110), Vector2(246, 236), Vector2(693, 295), Vector2(494, 350), Vector2(1071, 363), Vector2(1573, 357), Vector2(157, 490), Vector2(683, 497), Vector2(966, 540), Vector2(1280, 540), Vector2(330, 648), Vector2(767, 697), Vector2(1180, 727), Vector2(1020, 782), Vector2(566, 826)]
const K_BURNER: Vector2 = Vector2(1295, 265)
const K_LEVELS: int = 2
static var level: int = 1
static var _lvl_loaded: bool = false
var burner_t: float = 9.0
var burner_fx: float = 0.0
const BG_SPOTS: Array = [Vector2(540, 300), Vector2(862, 293), Vector2(1252, 328), Vector2(1050, 663), Vector2(518, 750), Vector2(698, 990), Vector2(1035, 998)]

var TOWERS: Dictionary = {
	"fire": {"name": "烈焰塔", "note": "射速快 灼烧", "cost": 60, "dmg": 7.0, "rate": 0.34, "range": 175.0, "imgs": [12, 13, 14], "proj": 35},
	"rock": {"name": "投石塔", "note": "范围爆炸", "cost": 70, "dmg": 24.0, "rate": 1.25, "range": 190.0, "imgs": [3, 6, 7], "proj": 29, "splash": 62.0},
	"chain": {"name": "锁链塔", "note": "范围减速", "cost": 80, "dmg": 9.0, "rate": 1.05, "range": 180.0, "imgs": [24, 25, 26], "proj": 52, "splash": 72.0},
	"spike": {"name": "铁刺塔", "note": "单体重击", "cost": 100, "dmg": 62.0, "rate": 1.6, "range": 235.0, "imgs": [15, 16, 17], "proj": 49},
}
var ORDER: Array = ["fire", "rock", "chain", "spike"]
var FOES: Dictionary = {
	"grunt": {"mon": "A1", "hp": 30.0, "sp": 78.0, "h": 76.0, "pay": 6},
	"goblin": {"mon": "A4", "hp": 16.0, "sp": 122.0, "h": 58.0, "pay": 4},
	"runner": {"mon": "B1", "hp": 22.0, "sp": 146.0, "h": 46.0, "pay": 5},
	"swarm": {"mon": "A10", "hp": 10.0, "sp": 112.0, "h": 50.0, "pay": 2},
	"knight": {"mon": "A3", "hp": 72.0, "sp": 64.0, "h": 84.0, "pay": 10},
	"orc": {"mon": "A9", "hp": 98.0, "sp": 58.0, "h": 92.0, "pay": 12},
	"mage": {"mon": "B2", "hp": 80.0, "sp": 60.0, "h": 106.0, "pay": 14},
	"tank": {"mon": "A7", "hp": 135.0, "sp": 50.0, "h": 108.0, "pay": 15},
	"golem": {"mon": "A2", "hp": 270.0, "sp": 40.0, "h": 126.0, "pay": 28},
	"zombie": {"mon": "Z1", "hp": 170.0, "sp": 44.0, "h": 98.0, "pay": 12},
	"ghoul": {"mon": "Z2", "hp": 120.0, "sp": 70.0, "h": 94.0, "pay": 11},
	"boss": {"mon": "B10", "hp": 1600.0, "sp": 38.0, "h": 176.0, "pay": 120},
}
const WAVES: Array = [
	[["grunt", 12, 0.7]],
	[["grunt", 10, 0.6], ["goblin", 12, 0.35]],
	[["runner", 12, 0.35], ["grunt", 12, 0.5]],
	[["knight", 7, 0.9], ["goblin", 16, 0.3]],
	[["orc", 7, 0.9], ["grunt", 14, 0.45], ["mage", 2, 1.5]],
	[["swarm", 34, 0.16], ["runner", 14, 0.3], ["zombie", 6, 1.2]],
	[["tank", 7, 1.0], ["knight", 9, 0.7], ["mage", 3, 1.2]],
	[["golem", 2, 2.5], ["orc", 9, 0.7], ["swarm", 24, 0.16], ["ghoul", 10, 0.6]],
	[["tank", 9, 0.8], ["runner", 18, 0.28], ["mage", 4, 1.0], ["knight", 9, 0.6], ["zombie", 10, 0.9]],
	[["golem", 3, 2.0], ["grunt", 18, 0.35], ["boss", 1, 1.0], ["swarm", 28, 0.16]],
]
const PERKS: Array = [
	["连发", "烈焰塔攻速 +30%", "fire_rate"], ["烈火", "灼烧伤害翻倍", "burn"],
	["长臂", "投石塔射程 +25%", "rock_range"], ["碎石", "投石爆炸范围 +35%", "splash"],
	["重锁", "锁链减速更强，持续更久", "slow"], ["碎骨", "被减速的敌人受到伤害 +25%", "shatter"],
	["淬火", "铁刺塔伤害 +40%", "spike_dmg"], ["速装", "铁刺塔攻速 +25%", "spike_rate"],
	["精准", "所有塔 15% 概率双倍伤害", "crit"], ["战利品", "击杀金币 +25%", "gold"],
	["工兵", "建造和升级花费 -15%", "cost"], ["急装", "主炮冷却 -25%", "cannon_cd"], ["巨石", "主炮范围 +30%", "cannon_r"], ["火油", "主炮命中后点燃敌人", "cannon_burn"], ["拨款", "立刻获得 120 金币", "cash"], ["固门", "生命 +4", "life"],
]

var cums: Array = []
var totals: Array = []
var cam: Vector2 = Vector2(700, 330)
var zoom: float = 0.85
var touches: Dictionary = {}
var press_pos: Vector2 = Vector2.ZERO
var moved: float = 0.0
var pinch0: float = 0.0
var houses: Array = []
var paths: Array = []
var coarse: Array = []
var river: Array = []
var spots: Array = []
var trees: Array = []
var props: Array = []
var fringe: Array = []
var patches: Array = []
var demo_prio: Array = []
var cannon_cd: float = 0.0
var aiming: bool = false
var aim_moved: bool = false
var aim_pos: Vector2 = Vector2.ZERO
var btn_cannon: Button
var hero: Dictionary = {}
var hero_sel: bool = false
var use_bg: bool = false
var kitchen: bool = false
var cheese_hit: float = 0.0
var _snd: Dictionary = {}
var _snd_last: Dictionary = {}
var _players: Array = []
var _pl_i: int = 0
var cats: Array = []
var _kface: Dictionary = {}
var _flinch: float = 0.0
var _face: String = ""
var bg_tex: Variant = null
var ES: float = 1.0
var SPD: float = 1.0
var hero_cx: float = 0.5
var decals: Array = []
var flash_t: float = 0.0
var banner_t: float = 0.0
var flash_rect: ColorRect
var banner: Label
var M: Dictionary = {}
var gold: float = 260.0
var lives: int = 20
var wave: int = 0
var state: String = "menu"
var towers: Array = []
var foes: Array = []
var shots: Array = []
var fx: Array = []
var texts: Array = []
var queue: Array = []
var spawn_t: float = 0.0
var sel: int = -1
var ring_t: float = 0.0
var ring_sel: int = -2
var gold_show: float = 260.0
var gold_pulse: float = 0.0
var speed: int = 1
var time: float = 0.0
var shake: float = 0.0
var perk_choices: Array = []
var _off: Vector2 = Vector2.ZERO

var _tc: Dictionary = {}
var _fc: Dictionary = {}
var font: SystemFont
var blobs: Array = []
var tufts: Array = []
var pebbles: Array = []
var bushes: Array = []

var lbl_wave: Label
var lbl_life: Label
var lbl_gold: Label
var btn_speed: Button
var hint: Label
var lbl_order: Label
# recipes: two different gadgets on neighbouring pans cook up an extra effect
const K_RECIPES: Array = [
	["fire", "chain", "麻辣蒸汽", "高压锅的蒸汽也会点着老鼠"],
	["rock", "spike", "胡椒肉丸", "肉丸炸开让老鼠打喷嚏停一下"],
	["cat", "fire", "铁板烧", "猫的擀面杖带火"],
	["cat", "rock", "加餐", "猫吃饱了 血量+50%"],
	["chain", "spike", "高压胡椒", "胡椒炮伤害+25%"],
]
const K_NEAR: float = 300.0
var links: Array = []
var link_keys: Dictionary = {}
var link_cd: float = 0.0
# orders: one small job per wave, paid in gold
const K_ORDERS: Array = [
	["burn", "烤到全熟", "打死 %d 只着火的老鼠"],
	["slow", "慢火细炖", "打死 %d 只被减速的老鼠"],
	["cat", "猫爪料理", "在猫面前打死 %d 只"],
	["clean", "一口不让", "这一波奶酪不被咬"],
]
var order: Dictionary = {}
var offers: Array = []
var offer_pick: int = -1
var offer_t: float = 0.0
var offer_open: bool = true
var order_ui: Control
var menu: Control = null
# permanent progress: stars earned per level buy gadgets and small head starts in the pantry
const K_SHOP: Array = [
	["chain", "高压锅", "范围减速。解锁后还能搭出麻辣蒸汽、高压胡椒", 2],
	["spike", "胡椒炮", "单体重击。解锁后还能搭出胡椒肉丸、高压胡椒", 3],
	["gold", "备用零钱", "每关开局多 30 金币", 1],
	["life", "大块奶酪", "奶酪多 3 口", 1],
	["cannon", "快手装填", "主炮冷却缩短 2 秒", 2],
]
static var save: Dictionary = {"best": {}, "own": []}
static var save_loaded: bool = false
var orders_ok: int = 0
# weekly challenge: everyone plays the same ten waves; three recorded rivals play alongside in small windows
static var challenge: bool = false
var rec_name: String = ""
var rec: Array = []
var rec_t: float = 0.0
var run_t: float = 0.0
var kills: int = 0
var ghosts: Array = []
const K_TKEYS: Array = ["fire", "cat", "rock", "chain", "spike"]
const K_TIERS: Array = [["名厨", Color("ffd23a")], ["主厨", Color("d8402f")], ["帮厨", Color("5fb4e8")], ["学徒", Color("b9b4ae")]]
# head chefs: pick one before a level; each brings one skill on its own button
const K_CHEFS: Array = [
	["cat", "主厨 雷恩", "全员开工", "全场厨具 6 秒内出手快一倍", 35.0, 0],
	["granny", "烧烤师 阿烬", "喷火", "烧伤最靠近奶酪的一群老鼠", 30.0, 3],
	["kid", "刀工 白鸢", "飞刀", "钉住领头的一群老鼠 3 秒\n另外每关开局多 50 金币", 40.0, 2],
]
var chef_cd: float = 0.0
# the chef walks the kitchen: the gadget he stands at is "in his hands" and works much better
var chef_pos: Vector2 = Vector2.ZERO
# ingredient cards: three come into a level; tap one, then tap a gadget or the road. Won from the delivery crate.
# id, name, rarity (0 common, 1 rare, 2 signature), where it goes, what it does, cooldown, colour
const K_CARDS: Array = [
	["chili", "辣椒", 0, "tower", "塞进一座厨具: 8 秒内伤害 +80%", 22.0, Color("d8402f")],
	["ice", "冰块", 0, "road", "砸在路上: 冻住一片老鼠 3 秒", 26.0, Color("5fb4e8")],
	["butter", "黄油", 0, "road", "抹在路上: 一片老鼠滑回去一大段", 28.0, Color("f2c94c")],
	["garlic", "大蒜", 1, "now", "猫全部回满血 8 秒内三倍伤害", 36.0, Color("efe6d2")],
	["turkey", "整只火鸡", 2, "road", "砸在路上堵路 8 秒", 45.0, Color("b5703a")],
]
var hand: Array = []
var hand_cd: Array = [0.0, 0.0, 0.0]
var armed: int = -1
var garlic_t: float = 0.0
var blocks: Array = []
var crate_card: String = ""
var crate_t: float = 0.0
var chef_spot: int = -1
# the hero is a real unit on the floor: tap him, tap a place, he walks there and fights whatever comes close
var hero_goal: Variant = null
var kh_sel: bool = false
var hero_hp: float = 320.0
const K_HERO_HP: float = 320.0
const K_HERO_ART: Dictionary = {"cat": "hero_chef", "granny": "hero_fire", "kid": "hero_blade"}
var hero_down: float = 0.0
var hero_atk: float = 0.0
var hero_cd: float = 0.0
var hero_face: float = 1.0
var hero_walk: float = 0.0
var hero_moving: bool = false
var hero_hits: int = 0
var hero_falls: int = 0
var hero_bar: Dictionary = {"hp": 320.0, "max": 320.0}
var chef_at: int = -1
const K_CHEF_BOOST: Dictionary = {"cat": "出手快一倍", "granny": "伤害翻倍", "kid": "射程多一半 伤害+30%"}
var shout_t: float = 0.0
var btn_chef: Button
var all_open: bool = false
var start3: bool = false
var btn_next: Button
var build_box: HBoxContainer
var build_btns: Array = []
var act_box: HBoxContainer
var btn_up: Button
var btn_sell: Button
var modal: ColorRect
var modal_box: VBoxContainer

var demo: bool = false
var walktest: bool = false
var out_dir: String = "res://preview"
var frame: int = 0
var demo_t: float = 0.0
var perk_wait: float = 0.0
var perk_shot: bool = false
# automatic playtest (--sim): the demo player plays all ten waves at high speed and prints how it went
var sim: bool = false
var sim_strat: String = "all"
var k_pay: float = 0.6
var k_hpx: float = 1.4
var k_upx: float = 1.25
var k_l2: float = 0.85
var ai_i: int = 0
var build_t: float = 0.0
# ring menu: the first tap on a tower button picks it (preview + tick), the second tap confirms
var ring_pick: String = ""
const K_BUILD_T: float = 0.9


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "--demo":
			demo = true
		elif a.begins_with("--sim"):
			sim = true
			demo = true
			if a.begins_with("--sim="):
				sim_strat = a.substr(6)
		elif a.begins_with("--level="):
			level = a.substr(8).to_int()
		elif a == "--walktest":
			walktest = true
		elif a == "--challenge":
			challenge = true
		elif a.begins_with("--rec="):
			rec_name = a.substr(6)
			challenge = true
		elif a == "--start3":
			start3 = true
		elif a.begins_with("--l2="):
			k_l2 = a.substr(5).to_float()
		elif a.begins_with("--pay="):
			k_pay = a.substr(6).to_float()
		elif a.begins_with("--hpx="):
			k_hpx = a.substr(6).to_float()
		elif a.begins_with("--upx="):
			k_upx = a.substr(6).to_float()
		elif a.begins_with("--out="):
			out_dir = a.substr(6)
	var cxp: String = G + "hero/E3/cx.txt"
	if FileAccess.file_exists(cxp):
		hero_cx = FileAccess.get_file_as_string(cxp).to_float()
	var lane_src: Array = LANES
	var spot_src: Array = BG_SPOTS
	if not demo and FileAccess.file_exists("user://level.txt") and not _lvl_loaded:
		level = clampi(FileAccess.get_file_as_string("user://level.txt").to_int(), 1, K_LEVELS)
	_lvl_loaded = true
	if not ResourceLoader.exists("res://assets/kitchen/map%d.png" % level):
		level = 1
	if ResourceLoader.exists("res://assets/kitchen/map1.png"):
		bg_tex = load("res://assets/kitchen/map%d.png" % level)
		if level == 2:
			K_CANNON = Vector2(804, 1016)
			K_CHEESE_BACK = 600.0
		kitchen = true
		# barracks: cats that stand on the road and fight rats hand to hand
		TOWERS["cat"] = {"name": "", "note": "", "cost": 70, "dmg": 9.0, "rate": 0.95, "range": 170.0, "imgs": [15, 16, 17], "proj": 49}
		ORDER = ["fire", "cat", "rock", "chain", "spike"]
		save_load()
		all_open = ((demo or sim) and not start3) or challenge
		if not all_open:
			ORDER = ["fire", "cat", "rock"]
			for it in K_SHOP:
				if TOWERS.has(it[0]) and owns(it[0]):
					ORDER.append(it[0])
		for k in K_TOWERS:
			TOWERS[k]["name"] = K_TOWERS[k][0]
			TOWERS[k]["note"] = K_TOWERS[k][1]
		for k in K_FOES:
			FOES[k]["h"] = K_FOES[k][1] * K_UNIT
		# pacing modelled on classic lane tower defence: slow march, deliberate shots
		for k in K_PACE:
			TOWERS[k]["rate"] = K_PACE[k][0]
			TOWERS[k]["dmg"] = K_PACE[k][1]
		TOWERS["chain"]["splash"] = 185.0
		var ks: float = 1920.0 / 1672.0
		lane_src = []
		for ln in (K_LANES2 if level == 2 else K_LANES):
			var kl: Array = []
			for p in ln:
				kl.append(p * ks)
			lane_src.append(kl)
		spot_src = []
		for p in (K_SPOTS2 if level == 2 else K_SPOTS):
			spot_src.append(p * ks)
	else:
		bg_tex = tx("bg/5.png")
		if bg_tex != null:
			lane_src = BG_LANES
	if bg_tex != null:
		use_bg = true
		MW = 1920.0
		MH = 1080.0
		ES = 1.0 if kitchen else 1.28
		SPD = 0.7 if kitchen else 1.15
		cam = Vector2.ZERO
		zoom = VW / MW
	for ln in lane_src:
		var wp: Array = smooth(ln, 14.0)
		var c: Array = [0.0]
		for i in range(1, wp.size()):
			c.append(c[i - 1] + wp[i - 1].distance_to(wp[i]))
		paths.append(wp)
		cums.append(c)
		totals.append(c[c.size() - 1])
		var cs: Array = []
		for i in range(0, wp.size(), 4):
			cs.append(wp[i])
		cs.append(wp[wp.size() - 1])
		coarse.append(cs)
	if use_bg:
		spots = spot_src.duplicate()
		var idx: Array = range(spots.size())
		var mid: Vector2 = Vector2(960, 480) if kitchen else Vector2(870, 760)
		idx.sort_custom(func(x, y): return spots[x].distance_to(mid) < spots[y].distance_to(mid))
		demo_prio = idx
	else:
		river = smooth(RIVER, 30.0)
		_make_spots()
	font = SystemFont.new()
	font.font_names = PackedStringArray(["PingFang SC", "Noto Sans CJK SC", "Noto Sans SC", "Microsoft YaHei", "sans-serif"])
	font.font_weight = 600
	if not use_bg:
		_scatter()
	_build_ui()
	if kitchen:
		snd_setup()
	_reset()
	if demo:
		speed = 1 if kitchen else 2
		modal.visible = false
		state = "build"
		if sim:
			speed = 6
		elif not challenge:
			wave = 3
			gold = 520.0 if kitchen else 900.0
		_refresh()
	else:
		_show_intro()


# ---------- helpers ----------
func tx(rel: String):
	if _tc.has(rel):
		return _tc[rel]
	var t: Variant = null
	if ResourceLoader.exists(G + rel):
		t = load(G + rel)
	_tc[rel] = t
	return t


func kimg(n: String):
	var key: String = "k:" + n
	if _tc.has(key):
		return _tc[key]
	var t: Variant = null
	var path: String = "res://assets/kitchen/s/%s.png" % n
	if ResourceLoader.exists(path):
		t = load(path)
	_tc[key] = t
	return t


func kwalk(n: String) -> Array:
	var key: String = "kw:" + n
	if _fc.has(key):
		return _fc[key]
	var arr: Array = []
	for i in 12:
		var t = kimg("%s_w%d" % [n, i])
		if t == null:
			break
		arr.append(t)
	_fc[key] = arr
	return arr


func tw(n: int):
	return tx("tw/%d.png" % n)


func frames(mon: String, anim: String) -> Array:
	var key: String = mon + anim
	if _fc.has(key):
		return _fc[key]
	var arr: Array = []
	for i in 40:
		var t = tx("mon/%s/%s_%d.png" % [mon, anim, i])
		if t == null:
			break
		arr.append(t)
	_fc[key] = arr
	return arr


func smooth(ctrl: Array, step: float) -> Array:
	var out: Array = []
	var n: int = ctrl.size()
	for i in n - 1:
		var p0: Vector2 = ctrl[maxi(i - 1, 0)]
		var p1: Vector2 = ctrl[i]
		var p2: Vector2 = ctrl[i + 1]
		var p3: Vector2 = ctrl[mini(i + 2, n - 1)]
		var seg: int = maxi(2, int(p1.distance_to(p2) / step))
		for j in seg:
			var t: float = float(j) / seg
			out.append(0.5 * ((2.0 * p1) + (p2 - p0) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t * t + (3.0 * p1 - p0 - 3.0 * p2 + p3) * t * t * t))
	out.append(ctrl[n - 1])
	return out


func _seg(pi: int, d: float) -> int:
	return clampi(cums[pi].bsearch(d), 1, paths[pi].size() - 1)


func pos_at(pi: int, d: float) -> Vector2:
	d = clampf(d, 0.0, totals[pi])
	var i: int = _seg(pi, d)
	var a: float = cums[pi][i - 1]
	return paths[pi][i - 1].lerp(paths[pi][i], (d - a) / maxf(0.001, cums[pi][i] - a))


func dir_at(pi: int, d: float) -> Vector2:
	var i: int = _seg(pi, clampf(d, 0.0, totals[pi]))
	return (paths[pi][i] - paths[pi][i - 1]).normalized()


func line_dist(pts: Array, p: Vector2) -> float:
	var best: float = 1e9
	for i in range(1, pts.size()):
		var a: Vector2 = pts[i - 1]
		var b: Vector2 = pts[i]
		var ab: Vector2 = b - a
		var t: float = clampf((p - a).dot(ab) / maxf(0.001, ab.length_squared()), 0.0, 1.0)
		best = minf(best, p.distance_to(a + ab * t))
	return best


func path_dist(p: Vector2) -> float:
	return minf(line_dist(coarse[0], p), line_dist(coarse[1], p))


func river_dist(p: Vector2) -> float:
	return line_dist(river, p)


func _spot_ok(p: Vector2) -> bool:
	if p.x < 80 or p.x > 2120 or p.y < 120 or p.y > MH - 70:
		return false
	if path_dist(p) < ROAD + 50.0 or river_dist(p) < 112.0:
		return false
	for sp in spots:
		if p.distance_to(sp) < 128.0:
			return false
	return true


func _make_spots() -> void:
	for pi in 2:
		var d: float = 190.0
		var side: float = 1.0 if pi == 0 else -1.0
		while d < totals[pi] - 170.0:
			var base: Vector2 = pos_at(pi, d)
			var nrm: Vector2 = dir_at(pi, d).orthogonal()
			var a: Vector2 = base + nrm * side * (ROAD + 68.0)
			var b: Vector2 = base - nrm * side * (ROAD + 68.0)
			if _spot_ok(a):
				spots.append(a)
			elif _spot_ok(b):
				spots.append(b)
			side = -side
			d += 205.0
	var idx: Array = range(spots.size())
	idx.sort_custom(func(x, y): return spots[x].distance_to(Vector2(1640, 700)) < spots[y].distance_to(Vector2(1640, 700)))
	demo_prio = idx


func _scatter() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261130
	var noise := FastNoiseLite.new()
	noise.seed = 9
	noise.frequency = 0.0032
	for i in 420:
		blobs.append([Vector2(rng.randf_range(0, MW), rng.randf_range(0, MH)), rng.randf_range(40, 130), rng.randf_range(-1.0, 1.0)])
	for i in 900:
		var p := Vector2(rng.randf_range(8, MW - 8), rng.randf_range(8, MH - 8))
		if path_dist(p) > ROAD + 22 and river_dist(p) > 80:
			tufts.append([p, rng.randf_range(0.7, 1.3), rng.randi_range(0, 9)])
	for pi in 2:
		var d: float = 0.0
		var k: int = 0
		while d < totals[pi]:
			var c: Vector2 = pos_at(pi, d)
			var n: Vector2 = dir_at(pi, d).orthogonal()
			# ragged grass edge on both sides of the road
			for sd in [-1.0, 1.0]:
				fringe.append([c + n * sd * (ROAD + rng.randf_range(4.0, 12.0)), rng.randf_range(9.0, 19.0)])
			if k % 3 == 0:
				patches.append([c + n * rng.randf_range(-ROAD * 0.5, ROAD * 0.5), rng.randf_range(16.0, 30.0)])
			if k % 2 == 0:
				var pp: Vector2 = c + n * rng.randf_range(-ROAD + 10, ROAD - 10)
				pebbles.append([pp, rng.randf_range(2.5, 5.5), rng.randf_range(0.0, 1.0)])
			d += 15.0
			k += 1
	for h in [Vector2(2040, 420), Vector2(2170, 360), Vector2(2290, 440), Vector2(2060, 990), Vector2(2200, 1050), Vector2(2310, 960), Vector2(2130, 250), Vector2(2260, 1190)]:
		houses.append([h, rng.randf_range(0.9, 1.2), rng.randi_range(0, 2)])
	# forest masses: dense canopies wherever there is room, thickest at the map edges
	var y: float = -10.0
	while y < MH + 50.0:
		var x: float = -20.0
		while x < MW + 40.0:
			var q := Vector2(x + rng.randf_range(-22, 22), y + rng.randf_range(-15, 15))
			x += 56.0
			var edge: float = minf(minf(q.x, q.y), minf(MW - q.x, MH - q.y))
			if not (noise.get_noise_2d(q.x, q.y) > 0.1 or edge < 100.0):
				continue
			if path_dist(q) < 150.0 or river_dist(q) < 125.0:
				continue
			if q.x > 2130 and absf(q.y - 700) < 250:
				continue
			var ok: bool = true
			for sp in spots:
				if q.distance_to(sp) < 108:
					ok = false
			for hh in houses:
				if q.distance_to(hh[0]) < 112:
					ok = false
			if ok:
				trees.append([q, rng.randf_range(34.0, 52.0), rng.randi_range(0, 2)])
		y += 42.0
	trees.sort_custom(func(a, b): return a[0].y < b[0].y)
	# camp props beside the roads
	var tries: int = 0
	while props.size() < 54 and tries < 5000:
		tries += 1
		var r := Vector2(rng.randf_range(40, 2100), rng.randf_range(60, MH - 50))
		var pd: float = path_dist(r)
		if pd < ROAD + 44.0 or pd > ROAD + 150.0 or river_dist(r) < 105.0:
			continue
		var good: bool = true
		for sp in spots:
			if r.distance_to(sp) < 96:
				good = false
		for pr in props:
			if r.distance_to(pr[0]) < 86:
				good = false
		for tr in trees:
			if r.distance_to(tr[0]) < 52:
				good = false
				break
		if good:
			props.append([r, rng.randi_range(0, 7), rng.randf_range(0.9, 1.15)])
	props.sort_custom(func(a, b): return a[0].y < b[0].y)


func _reset() -> void:
	M = {"fire_rate": 1.0, "burn": 1.0, "rock_range": 1.0, "splash": 1.0, "slow": 0.0, "slow_t": 0.0, "shatter": 0.0, "spike_dmg": 1.0, "spike_rate": 1.0, "crit": 0.0, "gold": 1.0, "cost": 1.0, "cannon_cd": 1.0, "cannon_r": 1.0, "cannon_burn": 0.0}
	if kitchen and not all_open and owns("cannon"):
		M["cannon_cd"] = 10.0 / 12.0
	gold = 330.0 if level == 2 else 260.0
	lives = 20
	orders_ok = 0
	if kitchen and not all_open:
		if chef_id() == "kid":
			gold += 50.0
		if owns("gold"):
			gold += 30.0
		if owns("life"):
			lives += 3
	wave = 0
	state = "build"
	towers.clear()
	cats.clear()
	decals.clear()
	foes.clear()
	shots.clear()
	fx.clear()
	texts.clear()
	queue.clear()
	kills = 0
	run_t = 0.0
	rec_t = 0.0
	rec.clear()
	if challenge:
		ghosts_load()
	hero_goal = null
	kh_sel = false
	hero_hp = K_HERO_HP
	hero_down = 0.0
	hand_setup()
	chef_spot = -1
	chef_at = -1
	chef_pos = K_CANNON + Vector2(-130, -10)
	chef_cd = 0.0
	shout_t = 0.0
	order = {}
	offers.clear()
	link_keys = {}
	sel = -1
	cannon_cd = 0.0
	aiming = false
	var hp0: Vector2 = Vector2(905, 700) if use_bg else Vector2(1690, 630)
	if kitchen:
		hp0 = Vector2(-9000, -9000)
	hero = {"pos": hp0, "to": hp0, "cd": 0.0, "atk": 0.0, "face": -1.0, "walk": false}
	hero_sel = false
	_refresh()


func cost_of(k: String, lvl: int) -> int:
	var c: float = TOWERS[k]["cost"]
	if lvl > 0:
		c *= 0.8 * lvl * (k_upx if kitchen else 1.0)
	return int(round(c * M["cost"]))


func tower_at(spot: int):
	for t in towers:
		if t["spot"] == spot:
			return t
	return null


func stat(t: Dictionary) -> Dictionary:
	var d: Dictionary = TOWERS[t["k"]]
	var lv: int = t["lvl"] - 1
	var dmg: float = d["dmg"] * pow(1.6, lv)
	var rng: float = d["range"] + 22.0 * lv
	var rate: float = d["rate"]
	if t["k"] == "fire":
		rate *= M["fire_rate"]
	elif t["k"] == "rock":
		rng *= M["rock_range"]
	elif t["k"] == "spike":
		dmg *= M["spike_dmg"] * (1.25 if has_cb(t, "高压胡椒") else 1.0)
		rate *= M["spike_rate"]
	if shout_t > 0.0:
		rate *= 0.5
	if t.get("chili", 0.0) > 0.0:
		dmg *= 1.8
	if kitchen and chef_at == t["spot"]:
		match chef_id():
			"cat": rate *= 0.5
			"granny": dmg *= 2.0
			"kid":
				rng *= 1.5
				dmg *= 1.3
	return {"dmg": dmg, "range": rng * ES, "rate": rate}


func sell_value(t: Dictionary) -> int:
	var v: float = TOWERS[t["k"]]["cost"]
	for l in range(1, t["lvl"]):
		v += TOWERS[t["k"]]["cost"] * 0.8 * l
	return int(round(v * 0.6))


# ---------- UI ----------
func sbox(bg: Color, border: Color, radius: int = 16, bw: int = 4) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	s.content_margin_left = 14
	s.content_margin_right = 14
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	s.anti_aliasing = true
	return s


func ktex(n: String):
	var path: String = "res://assets/kitchen/ui/%s.png" % n
	if kitchen and ResourceLoader.exists(path):
		return load(path)
	return null


func tbox(n: String, mx: float, my: float, pad_x: float, pad_y: float, tint: Color = Color.WHITE) -> StyleBoxTexture:
	# hand-drawn panel stretched nine-patch style: corners keep their shape, the middle stretches
	var sb := StyleBoxTexture.new()
	sb.texture = ktex(n)
	sb.texture_margin_left = mx
	sb.texture_margin_right = mx
	sb.texture_margin_top = my
	sb.texture_margin_bottom = my
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	sb.modulate_color = tint
	return sb


func mk_button(text: String, kind: String) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.button_down.connect(_press_fx.bind(b, true))
	b.button_up.connect(_press_fx.bind(b, false))
	if ktex("button") != null:
		var art: String = "button" if kind == "gold" else "card"
		var mxy: Vector2 = Vector2(46, 36) if kind == "gold" else Vector2(22, 22)
		var pad: Vector2 = Vector2(34, 14) if kind == "gold" else Vector2(20, 12)
		var dim: Color = Color(0.72, 0.62, 0.5) if kind == "dark" else Color.WHITE
		b.add_theme_stylebox_override("normal", tbox(art, mxy.x, mxy.y, pad.x, pad.y, dim))
		b.add_theme_stylebox_override("hover", tbox(art, mxy.x, mxy.y, pad.x, pad.y, dim.lightened(0.06)))
		b.add_theme_stylebox_override("pressed", tbox(art, mxy.x, mxy.y, pad.x, pad.y, dim.darkened(0.16)))
		b.add_theme_stylebox_override("disabled", tbox(art, mxy.x, mxy.y, pad.x, pad.y, Color(dim.r * 0.6, dim.g * 0.6, dim.b * 0.6, 0.85)))
		for n2 in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(n2, Color("3a2110"))
		b.add_theme_color_override("font_disabled_color", Color(0.23, 0.13, 0.06, 0.6))
		return b
	var ink := Color("2b1a0e")
	var base := Color("f2c14e")
	if kind == "card":
		base = Color("f3e2b5")
	elif kind == "dark":
		base = Color("6b4a2c")
	b.add_theme_stylebox_override("normal", sbox(base, ink))
	b.add_theme_stylebox_override("hover", sbox(base.lightened(0.08), ink))
	b.add_theme_stylebox_override("pressed", sbox(base.darkened(0.12), ink))
	b.add_theme_stylebox_override("disabled", sbox(Color(base.r, base.g, base.b, 0.45), Color(ink.r, ink.g, ink.b, 0.5)))
	var fc := ink if kind != "dark" else Color("f6ead0")
	for n in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(n, fc)
	b.add_theme_color_override("font_disabled_color", Color(fc.r, fc.g, fc.b, 0.55))
	return b


func mk_label(text: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	root.size = Vector2(VW, VH)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var th := Theme.new()
	th.default_font = font
	th.default_font_size = 24
	root.theme = th
	layer.add_child(root)

	var top := PanelContainer.new()
	var skinned: bool = ktex("plaque") != null
	if skinned:
		top.add_theme_stylebox_override("panel", tbox("plaque_s", 22, 18, 26, 6))
	else:
		top.add_theme_stylebox_override("panel", sbox(Color("5b3a21"), Color("2b1a0e"), 18))
	top.position = Vector2(8, 6)
	top.size = Vector2(300 if skinned else 620, 46 if skinned else 60)
	root.add_child(top)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 5 if skinned else 22)
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_child(hb)
	var cream := Color("f6ead0")
	lbl_wave = mk_label("", 18 if skinned else 24, cream)
	lbl_life = mk_label("", 18 if skinned else 24, cream if skinned else Color("ff8f7a"))
	lbl_gold = mk_label("", 18 if skinned else 24, cream if skinned else Color("ffd76a"))
	for pr in [["heart", lbl_life], ["coin", lbl_gold], ["skull", lbl_wave]]:
		if skinned:
			var ic2 := TextureRect.new()
			ic2.texture = kimg("cheese") if (pr[0] == "heart" and kimg("cheese") != null) else ktex(pr[0])
			ic2.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ic2.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ic2.custom_minimum_size = Vector2(24, 24)
			hb.add_child(ic2)
			pr[1].add_theme_color_override("font_outline_color", Color("2b1a0e"))
			pr[1].add_theme_constant_override("outline_size", 5)
			pr[1].custom_minimum_size = Vector2(40, 0)
	if not skinned:
		hb.add_child(lbl_wave)
	hb.add_child(lbl_life)
	hb.add_child(lbl_gold)
	if skinned:
		hb.move_child(lbl_life, 1)
		hb.move_child(lbl_gold, 3)
		hb.add_child(lbl_wave)
	btn_speed = mk_button("×1", "card")
	btn_speed.custom_minimum_size = Vector2(76, 0)
	btn_speed.pressed.connect(_on_speed)
	if skinned:
		btn_speed.position = Vector2(314, 7)
		btn_speed.size = Vector2(58, 44)
		btn_speed.add_theme_font_size_override("font_size", 18)
		for stn in ["normal", "hover", "pressed", "disabled"]:
			btn_speed.add_theme_stylebox_override(stn, tbox("card_s", 13, 13, 8, 4))
		root.add_child(btn_speed)
	else:
		hb.add_child(btn_speed)

	order_ui = Control.new()
	order_ui.size = Vector2(VW, VH)
	order_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	order_ui.draw.connect(_order_draw)
	root.add_child(order_ui)
	hint = mk_label("点一块石台来建塔", 22, Color("fff6dc"))
	hint.position = Vector2(0, 548)
	hint.size = Vector2(VW, 36)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_color_override("font_outline_color", Color("2b1a0e"))
	hint.add_theme_constant_override("outline_size", 8)
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hint)
	flash_rect = ColorRect.new()
	flash_rect.color = Color(0.85, 0.08, 0.04, 0.0)
	flash_rect.size = Vector2(VW, VH)
	flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(flash_rect)
	banner = mk_label("", 68, Color("fff6dc"))
	banner.position = Vector2(0, 230)
	banner.size = Vector2(VW, 96)
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.add_theme_color_override("font_outline_color", Color("2b1a0e"))
	banner.add_theme_constant_override("outline_size", 16)
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.modulate.a = 0.0
	root.add_child(banner)
	btn_next = mk_button("开始第 1 波", "gold")
	btn_next.position = Vector2(480, 612)
	btn_next.size = Vector2(320, 78)
	btn_next.add_theme_font_size_override("font_size", 30)
	btn_next.pressed.connect(start_wave)
	root.add_child(btn_next)

	btn_cannon = mk_button("主炮", "gold")
	btn_cannon.position = Vector2(1104, 592)
	btn_cannon.size = Vector2(160, 108)
	btn_cannon.add_theme_font_size_override("font_size", 24)
	btn_cannon.button_down.connect(_on_cannon_down)
	root.add_child(btn_cannon)
	if kitchen:
		btn_chef = mk_button("", "card")
		btn_chef.position = Vector2(1154, 474)
		btn_chef.size = Vector2(110, 110)
		btn_chef.expand_icon = true
		btn_chef.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		btn_chef.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		btn_chef.add_theme_font_size_override("font_size", 15)
		btn_chef.add_theme_color_override("font_outline_color", Color("2b1a0e"))
		btn_chef.add_theme_constant_override("outline_size", 6)
		btn_chef.add_theme_color_override("font_color", Color("fff6dc"))
		btn_chef.add_theme_color_override("font_disabled_color", Color("fff6dc"))
		btn_chef.pressed.connect(chef_skill)
		root.add_child(btn_chef)

	build_box = HBoxContainer.new()
	build_box.position = Vector2(212 if kitchen else 295, 590)
	build_box.size = Vector2(880 if kitchen else 692, 112)
	build_box.add_theme_constant_override("separation", 10)
	root.add_child(build_box)
	for k in ORDER:
		var b := mk_button("", "card")
		b.custom_minimum_size = Vector2(165, 112)
		b.add_theme_font_size_override("font_size", 20)
		var ic = tw(TOWERS[k]["imgs"][0])
		if kitchen:
			ic = kimg(K_TOWERS[k][2])
		if ic != null:
			b.icon = ic
			b.expand_icon = true
			b.add_theme_constant_override("icon_max_width", 58)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(_on_build.bind(k))
		build_box.add_child(b)
		build_btns.append(b)

	act_box = HBoxContainer.new()
	act_box.position = Vector2(340, 612)
	act_box.size = Vector2(600, 78)
	act_box.add_theme_constant_override("separation", 20)
	root.add_child(act_box)
	btn_up = mk_button("升级", "gold")
	btn_up.custom_minimum_size = Vector2(340, 78)
	btn_up.pressed.connect(_on_upgrade)
	act_box.add_child(btn_up)
	btn_sell = mk_button("出售", "dark")
	btn_sell.custom_minimum_size = Vector2(240, 78)
	btn_sell.pressed.connect(_on_sell)
	act_box.add_child(btn_sell)

	modal = ColorRect.new()
	modal.color = Color(0.05, 0.03, 0.02, 0.62)
	modal.size = Vector2(VW, VH)
	root.add_child(modal)
	var pc := PanelContainer.new()
	var ps: StyleBox = sbox(Color("f3e2b5"), Color("2b1a0e"), 26, 6)
	if ktex("panel") != null:
		ps = tbox("panel", 70, 70, 56, 52)
	else:
		ps.content_margin_left = 30
		ps.content_margin_right = 30
		ps.content_margin_top = 28
		ps.content_margin_bottom = 30
	pc.add_theme_stylebox_override("panel", ps)
	pc.position = Vector2(350, 90)
	pc.size = Vector2(580, 0)
	modal.add_child(pc)
	modal_box = VBoxContainer.new()
	modal_box.add_theme_constant_override("separation", 16)
	pc.add_child(modal_box)


func _pop_modal() -> void:
	# panels fade in behind and spring open instead of snapping on
	var pc: Control = modal_box.get_parent()
	pc.pivot_offset = Vector2(290, 220)
	pc.scale = Vector2(0.6, 0.6)
	modal.modulate.a = 0.0
	var tw9 := create_tween().set_parallel(true)
	tw9.tween_property(pc, "scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw9.tween_property(modal, "modulate:a", 1.0, 0.16)


func _press_fx(b: Button, down: bool) -> void:
	b.pivot_offset = b.size * 0.5
	var tw8 := create_tween()
	if down:
		tw8.tween_property(b, "scale", Vector2(0.92, 0.92), 0.06)
	else:
		tw8.tween_property(b, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _clear_modal() -> void:
	if menu != null:
		menu.queue_free()
		menu = null
	modal_box.get_parent().visible = true
	modal.color = Color(0.05, 0.03, 0.02, 0.62)
	for c in modal_box.get_children():
		modal_box.remove_child(c)
		c.queue_free()


func _modal_title(t: String, sub: String) -> void:
	var a := mk_label(t, 42, Color("2b1a0e"))
	a.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	modal_box.add_child(a)
	if sub != "":
		var b := mk_label(sub, 23, Color("6b4a2c"))
		b.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.custom_minimum_size = Vector2(500, 0)
		modal_box.add_child(b)


func card_row(id: String) -> Array:
	for c in K_CARDS:
		if c[0] == id:
			return c
	return K_CARDS[0]


func card_lvl(id: String) -> int:
	if all_open:
		return 1
	return clampi(int(save.get("cards", {}).get(id, 0)), 0, 5)


func hand_setup() -> void:
	if not save.has("cards"):
		save["cards"] = {"chili": 1, "ice": 1}
	hand = []
	if all_open:
		hand = ["garlic", "turkey", "butter"] if level == 2 else ["chili", "ice", "butter"]
	else:
		for id in save.get("hand", []):
			if card_lvl(id) > 0 and hand.size() < 3:
				hand.append(id)
		for c in K_CARDS:
			if hand.size() < 3 and card_lvl(c[0]) > 0 and not hand.has(c[0]):
				hand.append(c[0])
	hand_cd = [0.0, 0.0, 0.0]
	armed = -1
	blocks.clear()
	garlic_t = 0.0


func card_rect(i: int) -> Rect2:
	return Rect2(14 + i * 112, 584, 104, 124)


func card_use(i: int, w: Vector2) -> bool:
	# returns true when the card was spent
	var c: Array = card_row(hand[i])
	var pw: float = 1.0 + 0.2 * (card_lvl(c[0]) - 1)
	match c[0]:
		"chili":
			var best: Variant = null
			for t in towers:
				if t["k"] != "cat" and spots[t["spot"]].distance_to(w + Vector2(0, 30)) < 95.0:
					best = t
			if best == null:
				texts.append({"p": w, "s": "要塞进厨具里", "t": 0.0, "col": Color("ffe58a"), "sz": 24})
				return false
			best["chili"] = 8.0 * pw
			fx.append({"kind": "ring", "p": spots[best["spot"]] + Vector2(0, -20), "t": 0.0, "life": 0.5, "r": 80.0, "col": Color("ff6a3a")})
			texts.append({"p": spots[best["spot"]] + Vector2(-40, -120), "s": "加辣!", "t": 0.0, "col": Color("ff6a3a"), "sz": 34})
		"ice":
			fx.append({"kind": "ring", "p": w, "t": 0.0, "life": 0.5, "r": 180.0, "col": Color("9fdcff")})
			chips(w, Color("cdeeff"), 22, 380.0)
			texts.append({"p": w + Vector2(-30, -90), "s": "冻住!", "t": 0.0, "col": Color("9fdcff"), "sz": 34})
			for e in foes:
				if not e["dead"] and e["pos"].distance_to(w) < 175.0 and e["k"] != "boss":
					e["slow_t"] = 3.0 * pw
					e["slow_f"] = 0.97
		"butter":
			fx.append({"kind": "ring", "p": w, "t": 0.0, "life": 0.5, "r": 170.0, "col": Color("ffe27a")})
			texts.append({"p": w + Vector2(-40, -90), "s": "打滑!", "t": 0.0, "col": Color("ffe27a"), "sz": 34})
			for e in foes:
				if not e["dead"] and e["pos"].distance_to(w) < 165.0 and e["k"] != "boss" and e.get("blk") == null:
					e["d"] = maxf(0.0, e["d"] - 190.0 * pw)
					e["kb"] = 0.25
		"garlic":
			garlic_t = 8.0 * pw
			for ct in cats:
				if not ct["dead"]:
					ct["hp"] = ct["max"]
					fx.append({"kind": "ring", "p": ct["pos"], "t": 0.0, "life": 0.4, "r": 50.0, "col": Color("f4efe4")})
			banner.text = "大蒜味上头: 猫暴走了"
			banner_t = 1.4
		"turkey":
			blocks.append({"p": w, "t": 8.0 * pw, "max": 8.0 * pw})
			boom(w, 40.0)
			texts.append({"p": w + Vector2(-30, -110), "s": "咚!", "t": 0.0, "col": Color("ffd9a0"), "sz": 44})
	sfx("up", -5.0)
	hand_cd[i] = c[5]
	return true


func crate_roll() -> String:
	# delivery crate after a win: 60% common, 30% rare, 10% signature
	var r: float = randf()
	var tier: int = 0 if r < 0.6 else (1 if r < 0.9 else 2)
	var pool: Array = []
	for c in K_CARDS:
		if c[2] == tier:
			pool.append(c[0])
	var id: String = pool[randi() % pool.size()]
	if not save.has("cards"):
		save["cards"] = {"chili": 1, "ice": 1}
	save["cards"][id] = int(save["cards"].get(id, 0)) + 1
	save_write()
	return id


func _card(c: Control, r: Rect2, id: String, lvl: int, cd: float, lit: bool, sc: float) -> void:
	var row: Array = card_row(id)
	var ctr: Vector2 = r.position + r.size * 0.5
	c.draw_set_transform(ctr, 0.0, Vector2(sc, sc))
	var w: float = r.size.x
	var h: float = r.size.y
	var x: float = -w * 0.5
	var y: float = -h * 0.5
	var edge: Color = [Color("6b4a2a"), Color("3f6fb5"), Color("c9861a")][row[2]]
	c.draw_rect(Rect2(x + 3, y + 5, w, h), Color(0, 0, 0, 0.3))
	if lit:
		c.draw_rect(Rect2(x - 5, y - 5, w + 10, h + 10), Color("ffd23a"))
	c.draw_rect(Rect2(x, y, w, h), Color("2b1a0e"))
	c.draw_rect(Rect2(x + 3, y + 3, w - 6, h - 6), edge)
	c.draw_rect(Rect2(x + 7, y + 7, w - 14, h - 34), Color("f7ecd2"))
	# simple drawn ingredient until real art arrives
	var o: Vector2 = Vector2(0, y + 7 + (h - 34) * 0.5)
	var col: Color = row[6]
	var dk: Color = Color("2b1a0e")
	var u: float = w / 92.0
	var art = kimg("card_" + id)
	if art != null:
		# real art when it exists; the drawn shapes below are only stand-ins
		var ah: float = h - 42.0
		var aw: float = minf(w - 16.0, ah * art.get_width() / float(art.get_height()))
		ah = aw * art.get_height() / float(art.get_width())
		c.draw_texture_rect(art, Rect2(o.x - aw * 0.5, o.y - ah * 0.5, aw, ah), false)
		id = ""
	match id:
		"chili":
			var pts := PackedVector2Array()
			for k in 9:
				var a: float = -0.4 + k * 0.32
				pts.append(o + Vector2(cos(a) * 26.0 - 6.0, sin(a) * 22.0 - 4.0) * u)
			c.draw_polyline(pts, dk, 17.0 * u, true)
			c.draw_polyline(pts, col, 11.0 * u, true)
			c.draw_line(o + Vector2(18, -14) * u, o + Vector2(27, -24) * u, Color("3f7d22"), 6.0 * u, true)
		"ice":
			c.draw_rect(Rect2(o + Vector2(-22, -22) * u, Vector2(44, 44) * u), dk)
			c.draw_rect(Rect2(o + Vector2(-18, -18) * u, Vector2(36, 36) * u), col)
			c.draw_rect(Rect2(o + Vector2(-13, -13) * u, Vector2(14, 8) * u), Color(1, 1, 1, 0.8))
		"butter":
			c.draw_rect(Rect2(o + Vector2(-28, -14) * u, Vector2(56, 30) * u), dk)
			c.draw_rect(Rect2(o + Vector2(-24, -10) * u, Vector2(48, 22) * u), col)
			c.draw_rect(Rect2(o + Vector2(-24, -10) * u, Vector2(48, 6) * u), Color("fff0a8"))
		"garlic":
			c.draw_circle(o + Vector2(0, 5) * u, 24.0 * u, dk)
			c.draw_circle(o + Vector2(0, 5) * u, 20.0 * u, col)
			c.draw_line(o + Vector2(0, -14) * u, o + Vector2(3, -28) * u, dk, 9.0 * u, true)
			c.draw_line(o + Vector2(0, -14) * u, o + Vector2(3, -27) * u, col, 5.0 * u, true)
			c.draw_arc(o + Vector2(0, 5) * u, 12.0 * u, -1.2, 1.2, 10, Color("b8ac90"), 2.0 * u)
		"turkey":
			c.draw_circle(o + Vector2(-3, 3) * u, 26.0 * u, dk)
			c.draw_circle(o + Vector2(-3, 3) * u, 22.0 * u, col)
			c.draw_line(o + Vector2(14, -8) * u, o + Vector2(32, -22) * u, dk, 12.0 * u, true)
			c.draw_line(o + Vector2(14, -8) * u, o + Vector2(31, -21) * u, Color("f4efe4"), 6.0 * u, true)
			c.draw_circle(o + Vector2(-10, -6) * u, 6.0 * u, Color("d99a5a"))
	c.draw_string(font, Vector2(x, y + h - 9), row[1], HORIZONTAL_ALIGNMENT_CENTER, w, int(15 * u), Color("fff6dc"))
	if lvl > 1:
		c.draw_circle(Vector2(x + w - 13, y + 14), 11.0, dk)
		c.draw_string(font, Vector2(x + w - 24, y + 20), str(lvl), HORIZONTAL_ALIGNMENT_CENTER, 22, 15, Color("ffd23a"))
	if cd > 0.0:
		var fr: float = clampf(cd / row[5], 0.0, 1.0)
		c.draw_rect(Rect2(x, y, w, h * fr), Color(0.05, 0.03, 0.02, 0.5))
		c.draw_string(font, Vector2(x, 8), str(int(ceil(cd))), HORIZONTAL_ALIGNMENT_CENTER, w, 26, Color("fff6dc"))
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func score_now() -> int:
	return kills * 5 + maxi(0, wave - 1) * 200 + maxi(0, lives) * 40


func snap() -> Dictionary:
	# one moment of a run, small enough to store a whole run: time, score, cheese, wave, gadgets, rats, hero
	var tw: Array = []
	for t in towers:
		tw.append_array([t["spot"], K_TKEYS.find(t["k"]), t["lvl"]])
	var fo: Array = []
	for e in foes:
		if not e["dead"] and fo.size() < 120:
			fo.append_array([int(e["pos"].x), int(e["pos"].y)])
	return {"t": snappedf(run_t, 0.1), "s": score_now(), "l": lives, "w": wave, "tw": tw, "f": fo, "h": [int(chef_pos.x), int(chef_pos.y), 0 if hero_down > 0.0 else 1]}


func ghosts_load() -> void:
	ghosts.clear()
	var names: Array = [["锅铲侠", 0, "granny"], ["Mia_Cooks", 1, "kid"], ["老周", 2, "cat"]]
	for i in 3:
		var p: String = "res://assets/ghosts/L%d_g%d.json" % [level, i + 1]
		if not FileAccess.file_exists(p):
			continue
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(p))
		if d is Array and d.size() > 2:
			ghosts.append({"name": names[i][0], "tier": names[i][1], "chef": names[i][2], "run": d, "i": 0})


func ghost_at(g: Dictionary) -> Dictionary:
	var r: Array = g["run"]
	while g["i"] < r.size() - 1 and r[g["i"] + 1]["t"] <= run_t:
		g["i"] += 1
	return r[g["i"]]


func _ghost_draw(c: Control) -> void:
	# three small live windows down the right edge and a running order of who is ahead
	var rows: Array = [[score_now(), "你", -1]]
	for gi in ghosts.size():
		rows.append([int(ghost_at(ghosts[gi])["s"]), ghosts[gi]["name"], gi])
	rows.sort_custom(func(a, b): return a[0] > b[0])
	var gw: float = 178.0
	var gh: float = 100.0
	for gi in ghosts.size():
		var g: Dictionary = ghosts[gi]
		var sn: Dictionary = ghost_at(g)
		var x: float = 1280.0 - gw - 10.0
		var y: float = 62.0 + gi * (gh + 34.0)
		var done: bool = g["i"] >= g["run"].size() - 1
		c.draw_rect(Rect2(x - 4, y - 26, gw + 8, gh + 30), Color("2b1a0e"))
		c.draw_rect(Rect2(x - 2, y - 24, gw + 4, 22), K_TIERS[g["tier"]][1].darkened(0.35))
		var fc = kimg("chefi_" + g["chef"])
		if fc != null:
			c.draw_texture_rect(fc, Rect2(x, y - 24, 22, 22), false)
		c.draw_string(font, Vector2(x + 26, y - 7), g["name"], HORIZONTAL_ALIGNMENT_LEFT, 96, 14, Color("fff6dc"))
		c.draw_string(font, Vector2(x + gw - 62, y - 7), str(int(sn["s"])), HORIZONTAL_ALIGNMENT_RIGHT, 60, 15, Color("ffe58a"))
		if bg_tex != null:
			c.draw_texture_rect(bg_tex, Rect2(x, y, gw, gh), false, Color(0.8, 0.8, 0.8))
		var kx: float = gw / MW
		var ky: float = gh / MH
		var tw: Array = sn["tw"]
		for k in range(0, tw.size() - 2, 3):
			var sp: Vector2 = spots[int(tw[k])]
			var ti = kimg("tf_rock_w0") if K_TKEYS[int(tw[k + 1])] == "rock" else kimg(K_TOWERS[K_TKEYS[int(tw[k + 1])]][2])
			if ti != null:
				var th: float = 20.0 + 3.0 * int(tw[k + 2])
				var tw2: float = th * ti.get_width() / float(ti.get_height())
				c.draw_texture_rect(ti, Rect2(x + sp.x * kx - tw2 * 0.5, y + sp.y * ky - th + 3.0, tw2, th), false)
		var fo: Array = sn["f"]
		for k2 in range(0, fo.size() - 1, 2):
			c.draw_circle(Vector2(x + fo[k2] * kx, y + fo[k2 + 1] * ky), 2.4, Color("2b1a0e"))
			c.draw_circle(Vector2(x + fo[k2] * kx, y + fo[k2 + 1] * ky), 1.6, Color("d8402f"))
		if sn["h"][2] == 1:
			c.draw_circle(Vector2(x + sn["h"][0] * kx, y + sn["h"][1] * ky), 3.6, Color("2b1a0e"))
			c.draw_circle(Vector2(x + sn["h"][0] * kx, y + sn["h"][1] * ky), 2.6, Color("7dff7d"))
		c.draw_rect(Rect2(x, y + gh - 16, gw, 16), Color(0, 0, 0, 0.55))
		c.draw_string(font, Vector2(x + 4, y + gh - 3), "奶酪 %d   第 %d 波%s" % [int(sn["l"]), int(sn["w"]), "  已打完" if done else ""], HORIZONTAL_ALIGNMENT_LEFT, gw - 8, 12, Color("fff6dc"))
	# live order
	var ox: float = 318.0
	c.draw_rect(Rect2(ox - 6, 6, 4 * 148 + 12, 34), Color(0.17, 0.1, 0.05, 0.85))
	for ri in rows.size():
		var me: bool = rows[ri][2] < 0
		var rx: float = ox + ri * 148.0
		if me:
			c.draw_rect(Rect2(rx - 2, 9, 144, 28), Color("ffd23a"))
		c.draw_string(font, Vector2(rx + 4, 30), "%d. %s" % [ri + 1, rows[ri][1]], HORIZONTAL_ALIGNMENT_LEFT, 92, 15, Color("2b1a0e") if me else Color("fff6dc"))
		c.draw_string(font, Vector2(rx + 84, 30), str(rows[ri][0]), HORIZONTAL_ALIGNMENT_RIGHT, 56, 15, Color("2b1a0e") if me else Color("ffe58a"))


func chef_id() -> String:
	var c: String = str(save.get("chef", "cat"))
	if demo:
		c = "granny" if level == 2 else "cat"
	return c


func chef_row() -> Array:
	for c in K_CHEFS:
		if c[0] == chef_id():
			return c
	return K_CHEFS[0]


func chef_open(c: Array) -> bool:
	return c[5] == 0 or owns("chef_" + c[0]) or all_open


func chef_lead() -> Variant:
	var lead: Variant = null
	for e in foes:
		if not e["dead"] and (lead == null or totals[e["pi"]] - e["d"] < totals[lead["pi"]] - lead["d"]):
			lead = e
	return lead


func chef_skill() -> void:
	if state != "wave" or chef_cd > 0.0:
		return
	var c: Array = chef_row()
	var lead: Variant = chef_lead()
	if c[0] != "cat" and lead == null:
		return
	chef_cd = c[4]
	banner.text = "%s: %s!" % [c[1], c[2]]
	banner_t = 1.4
	match c[0]:
		"cat":
			shout_t = 6.0
			sfx("gong", -6.0)
			for t in towers:
				fx.append({"kind": "ring", "p": spots[t["spot"]] + Vector2(0, -20), "t": 0.0, "life": 0.5, "r": 70.0, "col": Color("ffd23a")})
		"granny":
			var at: Vector2 = lead["pos"]
			sfx("boom", -8.0, 0.1, 0.4)
			fx.append({"kind": "ring", "p": at, "t": 0.0, "life": 0.5, "r": 230.0, "col": Color("ffb347")})
			for i in 26:
				var a: float = randf() * TAU
				var rr: float = randf() * 210.0
				fx.append({"kind": "smoke", "p": at + Vector2(cos(a) * rr, sin(a) * rr * 0.7), "v": Vector2(randf_range(-20, 20), randf_range(-70, -30)), "t": -randf() * 0.2, "life": randf_range(0.6, 1.0), "r": randf_range(12.0, 20.0), "col": Color(1.0, 0.82, 0.5, 0.7)})
			texts.append({"p": at + Vector2(-30, -110), "s": "烧!", "t": 0.0, "col": Color("ffb347"), "sz": 44})
			for e in foes:
				if not e["dead"] and e["pos"].distance_to(at) < 220.0:
					e["burn_t"] = 4.0
					hurt(e, 55.0 + wave * 12.0, true)
		"kid":
			var at2: Vector2 = lead["pos"]
			sfx("hit1", -3.0, 0.1, 0.4)
			chips(at2, Color("f4efe4"), 26, 420.0)
			fx.append({"kind": "ring", "p": at2, "t": 0.0, "life": 0.4, "r": 210.0, "col": Color("ffffff")})
			texts.append({"p": at2 + Vector2(-50, -110), "s": "钉住!", "t": 0.0, "col": Color("ffffff"), "sz": 44})
			for e in foes:
				if not e["dead"] and e["k"] != "boss" and e["pos"].distance_to(at2) < 200.0:
					e["slow_t"] = 3.0
					e["slow_f"] = 0.95
	_refresh()


func _chef_pick_ui() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	for c in K_CHEFS:
		var open: bool = chef_open(c)
		var cur: bool = c[0] == chef_id()
		var b := mk_button("%s%s\n%s" % ["✔ " if cur else "", c[1], (c[2] + ": " + c[3]) if open else ("储藏室解锁  ★ × %d" % c[5])], "dark")
		b.icon = kimg("chefi_" + c[0])
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.custom_minimum_size = Vector2(190, 210)
		b.add_theme_font_size_override("font_size", 14)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.disabled = not open
		if cur:
			b.modulate = Color(1.0, 0.95, 0.7)
		b.pressed.connect(func():
			save["chef"] = c[0]
			save_write()
			_reset()
			_show_intro())
		row.add_child(b)
	modal_box.add_child(row)


func save_load() -> void:
	if save_loaded:
		return
	save_loaded = true
	if FileAccess.file_exists("user://save.json"):
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://save.json"))
		if d is Dictionary and d.has("best") and d.has("own"):
			save = d


func save_write() -> void:
	var f := FileAccess.open("user://save.json", FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(save))


func owns(id: String) -> bool:
	return save["own"].has(id)


func stars_total() -> int:
	var n: int = 0
	for k in save["best"]:
		n += int(save["best"][k])
	return n


func stars_free() -> int:
	var n: int = stars_total()
	for it in K_SHOP:
		if owns(it[0]):
			n -= it[3]
	for c in K_CHEFS:
		if c[5] > 0 and owns("chef_" + c[0]):
			n -= c[5]
	return n


func _show_crate() -> void:
	var id: String = crate_roll()
	var row: Array = card_row(id)
	var n: int = int(save["cards"][id])
	_clear_modal()
	_modal_title("到货了", ["家常货", "好东西", "招牌货"][row[2]])
	var pic := Control.new()
	pic.custom_minimum_size = Vector2(500, 250)
	var born: float = Time.get_ticks_msec() / 1000.0
	pic.draw.connect(func():
		var u: float = clampf(Time.get_ticks_msec() / 1000.0 - born, 0.0, 1.0)
		var sc: float = 2.0 * back_out(clampf(u / 0.35, 0.0, 1.0))
		for k in 12:
			var a: float = k * TAU / 12.0 + Time.get_ticks_msec() / 2500.0
			pic.draw_line(Vector2(250, 125), Vector2(250, 125) + Vector2(cos(a), sin(a)) * 220.0 * sc * 0.5, Color(1.0, 0.85, 0.3, 0.35), 14.0)
		_card(pic, Rect2(204, 70, 92, 110), id, mini(n, 5), 0.0, row[2] == 2, sc)
		pic.queue_redraw())
	modal_box.add_child(pic)
	var info := mk_label("%s  %s\n%s" % [row[1], "新食材!" if n == 1 else ("升到 %d 级" % mini(n, 5)), row[4]], 20, Color("3a2413"))
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	modal_box.add_child(info)
	var ok := mk_button("收下", "gold")
	ok.custom_minimum_size = Vector2(0, 64)
	ok.pressed.connect(func(): get_tree().reload_current_scene())
	modal_box.add_child(ok)
	modal.visible = true
	_pop_modal()


func _show_shop() -> void:
	_clear_modal()
	_modal_title("储藏室", "手头有 %d 颗星" % stars_free())
	var goods: Array = K_SHOP.duplicate()
	for c in K_CHEFS:
		if c[5] > 0:
			goods.append(["chef_" + c[0], "主厨 " + c[1], c[2] + ": " + c[3].replace("\n", " "), c[5]])
	for it in goods:
		var have: bool = owns(it[0])
		var b := mk_button("%s    %s\n%s" % [it[1], "已拥有" if have else ("★ × %d" % it[3]), it[2]], "dark")
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(0, 58)
		b.add_theme_font_size_override("font_size", 16)
		b.disabled = have or stars_free() < it[3]
		b.pressed.connect(func():
			save["own"].append(it[0])
			save_write()
			sfx("up", -4.0)
			_show_shop())
		modal_box.add_child(b)
	var back := mk_button("回去开工", "gold")
	back.custom_minimum_size = Vector2(0, 54)
	back.pressed.connect(func(): get_tree().reload_current_scene())
	modal_box.add_child(back)
	modal.visible = true


func mk_flat(text: String, primary: bool, fs: int) -> Button:
	# plain modern button: solid colour, round corners, no wood or parchment
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	var base: Color = Color("ff7a2f") if primary else Color("2a2629")
	for st in [["normal", base], ["hover", base.lightened(0.08)], ["pressed", base.darkened(0.18)], ["disabled", base.darkened(0.4)]]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = st[1]
		sb.set_corner_radius_all(12)
		sb.set_border_width_all(0 if primary else 2)
		sb.border_color = Color("4a4347")
		sb.content_margin_left = 18
		sb.content_margin_right = 18
		b.add_theme_stylebox_override(st[0], sb)
	b.add_theme_font_override("font", font)
	b.add_theme_font_size_override("font_size", fs)
	for n2 in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(n2, Color("1a1416") if primary else Color("f1ece6"))
	return b


func _show_fridge() -> void:
	# start screen drawn as an old fridge door: hero photos under magnets, sticky notes for buttons
	_clear_modal()
	modal_box.get_parent().visible = false
	modal.color = Color(0, 0, 0, 1)
	menu = Control.new()
	menu.size = Vector2(VW, VH)
	modal.add_child(menu)
	var k: float = VW / 1672.0
	var bg := TextureRect.new()
	bg.texture = load("res://assets/kitchen/ui/fridge.png")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.size = Vector2(VW, VH)
	menu.add_child(bg)
	var ink: Color = Color("3a2413")
	var put := func(text: String, c: Vector2, w: float, fs: int, col: Color, rot: float) -> Label:
		var l := mk_label(text, fs, col)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size = Vector2(w * k, fs * 3.2)
		l.position = c * k - l.size * 0.5
		l.pivot_offset = l.size * 0.5
		l.rotation = rot
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		menu.add_child(l)
		return l
	var hit := func(r: Rect2, cb: Callable, enabled: bool) -> void:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		for st in ["normal", "hover", "pressed", "disabled", "focus"]:
			b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		b.position = r.position * k
		b.size = r.size * k
		b.disabled = not enabled
		b.pressed.connect(cb)
		menu.add_child(b)
	put.call("后厨保卫战", Vector2(455, 100), 560, 40, ink, -0.02)
	put.call("每周挑战赛 · 同场 3 位对手" if challenge else ("第 %d 关" % level), Vector2(455, 168), 560, 17, Color("8a4a1c"), -0.02)
	var pc: Array = [Vector2(365, 470), Vector2(735, 465), Vector2(1100, 480)]
	var strip: Array = [Vector2(388, 690), Vector2(738, 688), Vector2(1082, 702)]
	var rot: Array = [-0.06, 0.0, 0.07]
	var rects: Array = [Rect2(185, 270, 365, 470), Rect2(552, 255, 368, 480), Rect2(925, 270, 355, 480)]
	var cur_i: int = 0
	for i in K_CHEFS.size():
		var c: Array = K_CHEFS[i]
		var open: bool = chef_open(c)
		if c[0] == chef_id():
			cur_i = i
		put.call(c[1], strip[i], 300, 23, ink if open else Color(0.23, 0.14, 0.07, 0.45), rot[i])
		if not open:
			var lk: Label = put.call("★ × %d  储藏室解锁" % c[5], pc[i], 300, 22, Color("fff6dc"), rot[i])
			lk.add_theme_color_override("font_outline_color", Color("2b1a0e"))
			lk.add_theme_constant_override("outline_size", 8)
		hit.call(rects[i], func():
			save["chef"] = c[0]
			save_write()
			_reset()
			_show_fridge(), open)
	var cr: Array = K_CHEFS[cur_i]
	put.call("%s 的本事: %s — %s" % [cr[1].split(" ")[-1], cr[2], cr[3].replace("\n", "，")], Vector2(830, 835), 780, 19, ink, -0.01)
	put.call("开 始", Vector2(1450, 292), 320, 50, Color("3a1c08"), -0.05)
	put.call("回到闯关" if challenge else "每周挑战赛", Vector2(1458, 545), 260, 24, ink, 0.02)
	put.call("储藏室  ★ %d" % stars_free(), Vector2(1460, 712), 270, 24, ink, -0.02)
	hit.call(Rect2(1270, 140, 370, 305), func(): modal.visible = false, true)
	hit.call(Rect2(1315, 475, 285, 140), func():
		challenge = not challenge
		get_tree().reload_current_scene(), true)
	hit.call(Rect2(1310, 635, 295, 150), _show_shop, true)
	# the pick: a red marker scribble round the chosen photo, drawn in as if by hand
	var mk := Control.new()
	mk.size = Vector2(VW, VH)
	mk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu.add_child(mk)
	var born: float = Time.get_ticks_msec() / 1000.0
	var mc: Vector2 = pc[cur_i] * k
	mk.draw.connect(func():
		var u: float = clampf((Time.get_ticks_msec() / 1000.0 - born) / 0.35, 0.0, 1.0)
		var red: Color = Color(0.84, 0.13, 0.1, 0.9)
		var rng := RandomNumberGenerator.new()
		rng.seed = 7 + cur_i
		for lp in 2:
			var pts := PackedVector2Array()
			var n: int = int(46 * u) + 2
			var a0: float = -2.2 + lp * 0.5
			for j in n:
				var a: float = a0 + j * (TAU * 1.06) / 46.0
				var rr: float = 1.0 + 0.03 * sin(a * 3.0 + lp) + rng.randf_range(-0.012, 0.012) + lp * 0.035
				pts.append(mc + Vector2(cos(a) * 132.0 * rr, -8.0 + sin(a) * 150.0 * rr))
			mk.draw_polyline(pts, red, 4.5, true)
		if u >= 1.0:
			# a quick double underline beneath the name instead of an arrow, so nothing lands on the title
			var un: Vector2 = strip[cur_i] * k + Vector2(0, 19)
			mk.draw_line(un + Vector2(-78, 2), un + Vector2(80, -3), red, 4.0, true)
			mk.draw_line(un + Vector2(-66, 9), un + Vector2(70, 5), red, 3.0, true)
		else:
			mk.queue_redraw())
	modal.visible = true
	menu.modulate.a = 0.0
	create_tween().tween_property(menu, "modulate:a", 1.0, 0.25)


func _show_menu() -> void:
	if ResourceLoader.exists("res://assets/kitchen/ui/fridge.png"):
		_show_fridge()
		return
	# start screen: dark full-screen stage, three hero cards with full-body art, clean buttons on the right
	_clear_modal()
	modal_box.get_parent().visible = false
	modal.color = Color(0.06, 0.05, 0.06, 0.93)
	menu = Control.new()
	menu.size = Vector2(VW, VH)
	modal.add_child(menu)
	var bar := ColorRect.new()
	bar.color = Color("ff7a2f")
	bar.position = Vector2(60, 44)
	bar.size = Vector2(6, 58)
	menu.add_child(bar)
	var ttl := mk_label("后厨保卫战", 40, Color("f6f1ea"))
	ttl.position = Vector2(80, 34)
	menu.add_child(ttl)
	var sub := mk_label("每周挑战赛 · 同场 3 位对手 · 计入排名" if challenge else "选一位主厨上场", 18, Color("ff9a55") if challenge else Color("a39a94"))
	sub.position = Vector2(82, 84)
	menu.add_child(sub)
	for i in K_CHEFS.size():
		var c: Array = K_CHEFS[i]
		var open: bool = chef_open(c)
		var cur: bool = c[0] == chef_id()
		var card := Panel.new()
		var cs := StyleBoxFlat.new()
		cs.bg_color = Color("241f22") if cur else Color("1a1719")
		cs.set_corner_radius_all(16)
		cs.set_border_width_all(4 if cur else 2)
		cs.border_color = Color("ff7a2f") if cur else Color("3a3438")
		card.add_theme_stylebox_override("panel", cs)
		card.position = Vector2(60 + i * 312, 132 - (10 if cur else 0))
		card.size = Vector2(292, 520 + (10 if cur else 0))
		card.clip_contents = true
		menu.add_child(card)
		var glow := ColorRect.new()
		glow.color = Color(1.0, 0.48, 0.18, 0.16) if cur else Color(1, 1, 1, 0.03)
		glow.position = Vector2(4, 4)
		glow.size = Vector2(284, 330)
		card.add_child(glow)
		var art := TextureRect.new()
		art.texture = kimg(K_HERO_ART[c[0]])
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art.position = Vector2(16, 14)
		art.size = Vector2(260, 330)
		art.modulate = Color.WHITE if open else Color(0.25, 0.25, 0.28)
		card.add_child(art)
		var parts: PackedStringArray = c[1].split(" ")
		var role := mk_label(parts[0], 15, Color("ff9a55"))
		role.position = Vector2(20, 352)
		card.add_child(role)
		var nm := mk_label(parts[1] if parts.size() > 1 else c[1], 30, Color("f6f1ea"))
		nm.position = Vector2(20, 370)
		card.add_child(nm)
		var sk := mk_label(("技能  " + c[2] + "\n" + c[3]) if open else ("储藏室解锁  ★ × %d" % c[5]), 15, Color("b8afa9"))
		sk.position = Vector2(20, 416)
		sk.size = Vector2(254, 96)
		sk.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		card.add_child(sk)
		if cur:
			var tag := mk_label("已选", 14, Color("1a1416"))
			var tg := Panel.new()
			var ts := StyleBoxFlat.new()
			ts.bg_color = Color("ff7a2f")
			ts.set_corner_radius_all(8)
			tg.add_theme_stylebox_override("panel", ts)
			tg.position = Vector2(222, 16)
			tg.size = Vector2(54, 26)
			card.add_child(tg)
			tag.position = Vector2(12, 3)
			tg.add_child(tag)
		var hit := Button.new()
		hit.flat = true
		hit.focus_mode = Control.FOCUS_NONE
		hit.size = card.size
		hit.disabled = not open
		hit.pressed.connect(func():
			save["chef"] = c[0]
			save_write()
			_reset()
			_show_menu())
		card.add_child(hit)
	var go := mk_flat("开 始", true, 30)
	go.position = Vector2(1010, 132)
	go.size = Vector2(210, 96)
	go.pressed.connect(func(): modal.visible = false)
	menu.add_child(go)
	var cbn := mk_flat("回到闯关" if challenge else "每周挑战赛", false, 20)
	cbn.position = Vector2(1010, 250)
	cbn.size = Vector2(210, 64)
	cbn.pressed.connect(func():
		challenge = not challenge
		get_tree().reload_current_scene())
	menu.add_child(cbn)
	var sb := mk_flat("储藏室   ★ %d" % stars_free(), false, 20)
	sb.position = Vector2(1010, 330)
	sb.size = Vector2(210, 64)
	sb.pressed.connect(_show_shop)
	menu.add_child(sb)
	var tip := mk_label("第 %d 关" % level, 16, Color("7d756f"))
	tip.position = Vector2(1012, 410)
	menu.add_child(tip)
	modal.visible = true
	menu.modulate.a = 0.0
	create_tween().tween_property(menu, "modulate:a", 1.0, 0.25)


func _show_intro() -> void:
	if kitchen:
		_show_menu()
		return
	_clear_modal()
	_modal_title("后厨保卫战" if kitchen else "守线", ("今天谁掌勺?" if kitchen else "点石台建塔，守住城门。\n每守住一波，三选一拿一个强化。"))
	if kitchen:
		_chef_pick_ui()
	var b := mk_button("开始", "gold")
	b.custom_minimum_size = Vector2(0, 76)
	b.add_theme_font_size_override("font_size", 30)
	b.pressed.connect(func(): modal.visible = false)
	modal_box.add_child(b)
	if kitchen:
		var cbn := mk_button("退出挑战赛" if challenge else "每周挑战赛  同场 3 位对手", "dark")
		cbn.custom_minimum_size = Vector2(0, 60)
		cbn.pressed.connect(func():
			challenge = not challenge
			get_tree().reload_current_scene())
		modal_box.add_child(cbn)
		var sb := mk_button("储藏室  ★ %d" % stars_free(), "dark")
		sb.custom_minimum_size = Vector2(0, 60)
		sb.pressed.connect(_show_shop)
		modal_box.add_child(sb)
	modal.visible = true
	_pop_modal()


func _show_perks() -> void:
	_clear_modal()
	_modal_title("第 %d 波守住了" % wave, "选一个强化")
	var pool: Array = PERKS.duplicate()
	pool.shuffle()
	perk_choices = pool.slice(0, 3)
	for i in 3:
		var p: Array = perk_choices[i]
		var b := mk_button("%s\n%s" % [p[0], p[1]], "dark")
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(0, 96)
		b.add_theme_font_size_override("font_size", 23)
		b.pressed.connect(pick_perk.bind(i))
		modal_box.add_child(b)
	modal.visible = true
	_pop_modal()


func pick_perk(i: int) -> void:
	if state != "perk":
		return
	var id: String = perk_choices[i][2]
	match id:
		"fire_rate": M["fire_rate"] *= 0.77
		"burn": M["burn"] *= 2.0
		"rock_range": M["rock_range"] *= 1.25
		"splash": M["splash"] *= 1.35
		"slow":
			M["slow"] += 0.12
			M["slow_t"] += 0.6
		"shatter": M["shatter"] += 0.25
		"spike_dmg": M["spike_dmg"] *= 1.4
		"spike_rate": M["spike_rate"] *= 0.8
		"crit": M["crit"] += 0.15
		"gold": M["gold"] *= 1.25
		"cost": M["cost"] *= 0.85
		"cannon_cd": M["cannon_cd"] *= 0.75
		"cannon_r": M["cannon_r"] *= 1.3
		"cannon_burn": M["cannon_burn"] = 1.0
		"cash": gold += 120
		"life": lives += 4
	modal.visible = false
	state = "build"
	_refresh()


func _show_end(win: bool) -> void:
	state = "over"
	if rec_name != "":
		rec.append(snap())
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/ghosts"))
		var gf := FileAccess.open("res://assets/ghosts/%s.json" % rec_name, FileAccess.WRITE)
		if gf != null:
			gf.store_string(JSON.stringify(rec))
		print("SIM REC %s snaps=%d score=%d" % [rec_name, rec.size(), score_now()])
	if sim:
		print("SIM END L" + str(level) + (" start3" if start3 else "") + " l2=" + str(k_l2) + " %s strat=%s pay=%.2f hpx=%.2f upx=%.2f wave=%d lives=%d" % ["WIN" if win else "LOSE", sim_strat, k_pay, k_hpx, k_upx, wave, lives])
		get_tree().quit()
		return
	_clear_modal()
	if win:
		var st: int = 3 if lives >= 16 else (2 if lives >= 8 else 1)
		if kitchen:
			if orders_ok >= 6:
				st += 1
			var old: int = int(save["best"].get(str(level), 0))
			if st > old:
				save["best"][str(level)] = st
				save_write()
			_modal_title("守住了", "★".repeat(st) + "☆".repeat(4 - st) + "\n奶酪还剩 %d 口    订单做完 %d 张%s" % [lives, orders_ok, ("\n新拿到 %d 颗星" % (st - old)) if st > old else ""])
		else:
			_modal_title("胜利", "★".repeat(st) + "☆".repeat(3 - st) + "\n剩余生命 %d" % lives)
	else:
		_modal_title("防线失守", "撑到了第 %d 波" % wave)
	if win and level < K_LEVELS:
		var nb := mk_button("下一关", "gold")
		nb.custom_minimum_size = Vector2(0, 76)
		nb.pressed.connect(func():
			level += 1
			var fsv := FileAccess.open("user://level.txt", FileAccess.WRITE)
			if fsv != null:
				fsv.store_string(str(level))
			get_tree().reload_current_scene())
		modal_box.add_child(nb)
	var b := mk_button("再来一次", "gold")
	b.custom_minimum_size = Vector2(0, 76)
	b.pressed.connect(func():
		modal.visible = false
		_reset())
	modal_box.add_child(b)
	if kitchen and win:
		var cb := mk_button("开今天的货箱", "gold")
		cb.custom_minimum_size = Vector2(0, 70)
		cb.pressed.connect(_show_crate)
		modal_box.add_child(cb)
		modal_box.move_child(cb, 2)
	if kitchen:
		var sb2 := mk_button("储藏室  ★ %d" % stars_free(), "dark")
		sb2.custom_minimum_size = Vector2(0, 60)
		sb2.pressed.connect(_show_shop)
		modal_box.add_child(sb2)
	modal.visible = true
	_pop_modal()


func _refresh() -> void:
	if kitchen:
		lbl_wave.text = "%d/10" % mini(wave, 10)
		lbl_life.text = "%d" % maxi(0, lives)
		lbl_gold.text = "%d" % int(round(gold_show))
	else:
		lbl_wave.text = "波次 %d/10" % mini(wave, 10)
		lbl_life.text = "生命 %d" % maxi(0, lives)
		lbl_gold.text = "金币 %d" % int(gold)
	if btn_chef != null:
		var cr: Array = chef_row()
		btn_chef.icon = kimg("chefi_" + cr[0])
		btn_chef.text = ("%d 秒" % int(ceil(chef_cd))) if chef_cd > 0.0 else cr[2]
		btn_chef.disabled = false
		btn_chef.modulate = Color.WHITE
		btn_chef.self_modulate = Color(1, 1, 1, 0.92)
	if cannon_cd > 0.0:
		btn_cannon.text = "主炮\n%d 秒" % int(ceil(cannon_cd))
		btn_cannon.disabled = true
	else:
		btn_cannon.text = "主炮\n按住拖动" if kitchen else "主炮\n按住拖到目标"
		btn_cannon.disabled = false
	var t: Variant = null
	if sel >= 0:
		t = tower_at(sel)
	var building: bool = sel >= 0 and t == null
	build_box.visible = building and not kitchen
	act_box.visible = t != null and not kitchen
	btn_next.visible = sel < 0 and state == "build"
	btn_next.text = "开始第 %d 波" % (wave + 1)
	if building and kitchen:
		hint.text = "点圆圈里的图标造塔"
	elif t != null and kitchen:
		hint.text = TOWERS[t["k"]]["note"]
	elif building:
		hint.text = "选一种塔"
		for i in ORDER.size():
			var k: String = ORDER[i]
			build_btns[i].text = "%s\n%d 金" % [TOWERS[k]["name"], cost_of(k, 0)]
			build_btns[i].disabled = gold < cost_of(k, 0)
	elif t != null:
		hint.text = "%s  %d 级  %s" % [TOWERS[t["k"]]["name"], t["lvl"], TOWERS[t["k"]]["note"]]
		if t["lvl"] >= 3:
			btn_up.text = "已满级"
			btn_up.disabled = true
		else:
			btn_up.text = "升级  %d 金" % cost_of(t["k"], t["lvl"])
			btn_up.disabled = gold < cost_of(t["k"], t["lvl"])
		btn_sell.text = "出售 +%d" % sell_value(t)
	elif state == "wave":
		hint.text = "" if kitchen else "第 %d 波进行中，点石台可以继续建塔" % wave
	else:
		hint.text = ("点空位造塔" if wave == 0 else "") if kitchen else "点一块石台来建塔"
	if hero_sel:
		hint.text = "点地图上任意位置，英雄会走过去"
	if aiming:
		hint.text = "拖到敌人堆里，松手发射"


func _on_speed() -> void:
	speed = 2 if speed == 1 else 1
	btn_speed.text = "×%d" % speed


func _on_build(k: String) -> void:
	build(sel, k)
	sel = -1
	_refresh()


func build(spot: int, k: String) -> bool:
	if spot < 0 or tower_at(spot) != null or gold < cost_of(k, 0):
		return false
	gold -= cost_of(k, 0)
	towers.append({"k": k, "spot": spot, "lvl": 1, "cd": 0.5, "flash": 0.0, "anim": 0.0, "born": 0.0, "pop": 0.0})
	if kitchen and not sim:
		towers[towers.size() - 1]["bt"] = K_BUILD_T
	if k == "cat":
		# rally point: the nearest stretch of road; three cats take up posts across it
		var tref: Dictionary = towers[towers.size() - 1]
		var rally: Vector2 = spots[spot]
		var bestd: float = 1e9
		for wp in paths:
			for q in wp:
				var dq: float = q.distance_to(spots[spot])
				if dq < bestd:
					bestd = dq
					rally = q
		for ci in 3:
			var post: Vector2 = rally + [Vector2(-34, -12), Vector2(34, -6), Vector2(0, 24)][ci]
			cats.append({"t": tref, "pos": spots[spot], "post": post, "hp": 70.0, "max": 70.0, "cd": 0.3, "tg": null, "dead": tref.has("bt"), "resp": K_BUILD_T + 0.15 * ci, "face": 1.0, "atk": 0.0, "d": 0.0, "moving": false})
	sfx("build", -6.0)
	if kitchen:
		texts.append({"p": spots[spot] + Vector2(-20, -90), "s": "-%d" % cost_of(k, 0), "t": 0.0, "col": Color("ffd76a"), "sz": 26})
		for di3 in 8:
			var da3: float = TAU * di3 / 8.0
			fx.append({"kind": "smoke", "p": spots[spot] + Vector2(cos(da3) * 26.0, 8.0 + sin(da3) * 8.0), "v": Vector2(cos(da3) * 90.0, sin(da3) * 28.0 - 16.0), "t": 0.0, "life": randf_range(0.4, 0.6), "r": randf_range(9.0, 14.0), "col": Color(0.98, 0.95, 0.86, 0.7)})
	if not towers[towers.size() - 1].has("bt"):
		_built_fx(spot)
	return true


func _built_fx(spot: int) -> void:
	# the moment a gadget is finished: flash ring, burst of dust and a few stars
	fx.append({"kind": "ring", "p": spots[spot] + Vector2(0, 4), "t": 0.0, "life": 0.4, "r": 78.0, "col": Color("f6ead0")})
	for i in 14:
		var a: float = randf() * TAU
		fx.append({"kind": "dot", "p": spots[spot] + Vector2(cos(a) * 30, 6 + sin(a) * 10), "v": Vector2(cos(a) * 150, sin(a) * 50 - 30), "t": 0.0, "life": 0.5, "col": Color("e9dcc0"), "r": randf_range(4.0, 8.0)})
	for i2 in 5:
		fx.append({"kind": "star", "p": spots[spot] + Vector2(randf_range(-34, 34), -40 - randf() * 50), "v": Vector2(0, -50), "t": 0.0, "life": 0.6, "col": Color("ffe58a"), "r": 6.0})


func upgrade(t: Dictionary) -> bool:
	if t["lvl"] >= 3 or gold < cost_of(t["k"], t["lvl"]):
		return false
	gold -= cost_of(t["k"], t["lvl"])
	t["lvl"] += 1
	t["pop"] = 0.35
	sfx("up", -6.0)
	for c in cats:
		if is_same(c["t"], t):
			c["max"] = 70.0 * pow(1.5, t["lvl"] - 1)
			c["hp"] = c["max"]
	fx.append({"kind": "ring", "p": spots[t["spot"]] + Vector2(0, -30), "t": 0.0, "life": 0.45, "r": 96.0, "col": Color("ffd76a")})
	for i in 18:
		var a: float = randf() * TAU
		fx.append({"kind": "star", "p": spots[t["spot"]] + Vector2(randf_range(-36, 36), randf_range(-70, 10)), "v": Vector2(cos(a) * 40, -randf_range(60, 190)), "t": 0.0, "life": randf_range(0.4, 0.8), "col": Color("ffe58a"), "r": randf_range(4.0, 8.0)})
	return true


func _on_upgrade() -> void:
	var t = tower_at(sel)
	if t != null:
		upgrade(t)
	_refresh()


func recipe_of(a: String, b: String) -> int:
	for i in K_RECIPES.size():
		if (K_RECIPES[i][0] == a and K_RECIPES[i][1] == b) or (K_RECIPES[i][0] == b and K_RECIPES[i][1] == a):
			return i
	return -1


func has_cb(t: Dictionary, name: String) -> bool:
	return t.get("cb", {}).has(name)


func recipes_update() -> void:
	# pair up neighbouring gadgets; announce a recipe the first time it forms
	links.clear()
	var seen: Dictionary = {}
	for t in towers:
		t["cb"] = {}
	for i in towers.size():
		for j in range(i + 1, towers.size()):
			var a: Dictionary = towers[i]
			var b: Dictionary = towers[j]
			if a.has("bt") or b.has("bt"):
				continue
			var ri: int = recipe_of(a["k"], b["k"])
			if ri < 0 or spots[a["spot"]].distance_to(spots[b["spot"]]) > K_NEAR:
				continue
			var nm: String = K_RECIPES[ri][2]
			a["cb"][nm] = true
			b["cb"][nm] = true
			links.append([a["spot"], b["spot"], ri])
			var key: String = "%d-%d-%d" % [mini(a["spot"], b["spot"]), maxi(a["spot"], b["spot"]), ri]
			seen[key] = true
			if not link_keys.has(key):
				var mid: Vector2 = (spots[a["spot"]] + spots[b["spot"]]) * 0.5
				texts.append({"p": mid + Vector2(-60, -70), "s": "搭配: " + nm + "!", "t": 0.0, "col": Color("ffe58a"), "sz": 30})
				fx.append({"kind": "ring", "p": mid, "t": 0.0, "life": 0.5, "r": 90.0, "col": Color("ffe58a")})
				sfx("up", -6.0)
	link_keys = seen
	for c in cats:
		var want: float = 70.0 * pow(1.5, c["t"]["lvl"] - 1) * (1.5 if has_cb(c["t"], "加餐") else 1.0)
		if absf(c["max"] - want) > 0.5:
			c["hp"] = c["hp"] * want / c["max"]
			c["max"] = want


func order_offers() -> void:
	# three tickets on the rail before each wave: small, medium and big job; the player picks one
	order = {}
	offers.clear()
	offer_pick = -1
	offer_open = true
	offer_t = 0.0
	var pool: Array = K_ORDERS.duplicate()
	pool.shuffle()
	var w: int = wave + 1
	for i in 3:
		var o: Array = pool[i]
		var base: int = {"burn": 4 + w, "slow": 4 + w, "cat": 2 + w / 2, "clean": 0}[o[0]]
		var n: int = int(round(base * [1.0, 1.5, 2.2][i]))
		var pay: int = int(round((18 + w * 4) * [1.0, 1.7, 2.6][i]))
		if o[0] == "clean":
			pay = int(round((18 + w * 4) * 1.7))
		offers.append({"k": o[0], "name": o[1], "text": (o[2] % n) if n > 0 else o[2], "n": n, "got": 0, "pay": pay, "done": false, "fail": false, "lives": lives, "tier": i, "t": 0.0})


func order_new() -> void:
	if offers.is_empty():
		order_offers()
	order = offers[maxi(0, offer_pick)]
	order["lives"] = lives
	order["t"] = 0.0
	offers.clear()


func order_show() -> void:
	pass


func pay_buys(pay: int) -> String:
	# what a reward is worth, in things the player actually buys
	var best: String = ""
	var bc: int = 0
	for k in ORDER:
		var cst: int = cost_of(k, 0)
		if cst <= pay and cst > bc:
			bc = cst
			best = k
	if best != "":
		return "够建 " + TOWERS[best]["name"]
	var up: int = cost_of("fire", 1)
	if pay >= up:
		return "够升一级喷枪"
	return "够付半座喷枪" if pay >= cost_of("fire", 0) / 2 else "一点零花钱"


func order_rect(i: int) -> Rect2:
	return Rect2(404 + i * 196, 16, 186, 106)


func _ticket(c: Control, at: Vector2, rot: float, sc: float, o: Dictionary, picked: bool, dim: float) -> void:
	# a paper order slip hanging from the rail by a clip
	var w: float = 186.0
	var h: float = 106.0
	c.draw_set_transform(at + Vector2(w * 0.5, 0), rot, Vector2(sc, sc))
	var x: float = -w * 0.5
	var paper := PackedVector2Array([Vector2(x, 0), Vector2(x + w, 0), Vector2(x + w, h - 6)])
	for z in 12:
		paper.append(Vector2(x + w - (z + 0.5) * w / 12.0, h if z % 2 == 0 else h - 6))
	paper.append(Vector2(x, h - 6))
	var sh := PackedVector2Array()
	for v in paper:
		sh.append(v + Vector2(3, 5))
	c.draw_colored_polygon(sh, Color(0, 0, 0, 0.3 * dim))
	if picked:
		var gl := PackedVector2Array()
		for v2 in paper:
			gl.append(Vector2(v2.x * 1.05, (v2.y - h * 0.5) * 1.08 + h * 0.5))
		c.draw_colored_polygon(gl, Color("ffd23a"))
	c.draw_colored_polygon(paper, Color(0.97, 0.93, 0.83, 1.0) * Color(dim, dim, dim, 1.0))
	var band: Color = [Color("5b9a3c"), Color("d9822b"), Color("c2412d")][o["tier"]]
	c.draw_rect(Rect2(x, 0, w, 28), band * Color(dim, dim, dim, 1.0))
	c.draw_string(font, Vector2(x, 21), o["name"], HORIZONTAL_ALIGNMENT_CENTER, w, 18, Color("fff6dc"))
	for d in 3:
		c.draw_circle(Vector2(x + 14 + d * 9, 14), 3.0, Color("fff6dc") if d <= o["tier"] else Color(1, 1, 1, 0.3))
	c.draw_multiline_string(font, Vector2(x + 10, 47), o["text"], HORIZONTAL_ALIGNMENT_LEFT, w - 20, 14, 2, Color("3a2413"))
	var coin = ktex("coin")
	if coin != null:
		c.draw_texture_rect(coin, Rect2(x + w - 74, h - 36, 22, 22), false)
	c.draw_string(font, Vector2(x + w - 50, h - 18), "+%d" % o["pay"], HORIZONTAL_ALIGNMENT_LEFT, 60, 17, Color("9a5a12"))
	if o["n"] > 0 and state != "build":
		var pr: float = clampf(o["got"] / float(o["n"]), 0.0, 1.0)
		c.draw_rect(Rect2(x + 10, h - 30, 86, 12), Color("3a2413"))
		c.draw_rect(Rect2(x + 12, h - 28, 82 * pr, 8), Color("79d93f"))
		c.draw_string(font, Vector2(x + 10, h - 34), "%d/%d" % [o["got"], o["n"]], HORIZONTAL_ALIGNMENT_LEFT, 90, 13, Color("3a2413"))
	else:
		c.draw_string(font, Vector2(x + 10, h - 20), pay_buys(o["pay"]), HORIZONTAL_ALIGNMENT_LEFT, 104, 12, Color("6b4a2a"))
	# metal clip
	c.draw_rect(Rect2(-13, -12, 26, 20), Color("2b1a0e"))
	c.draw_rect(Rect2(-10, -10, 20, 15), Color("b9b4ae"))
	c.draw_rect(Rect2(-10, -10, 20, 5), Color("e6e2dc"))
	if o["done"] or o["fail"]:
		# rubber stamp slams down
		var u: float = clampf(o["t"] / 0.22, 0.0, 1.0)
		var ss: float = 2.2 - 1.2 * u
		var scol: Color = Color(0.8, 0.12, 0.1, 0.9 * u) if o["done"] else Color(0.3, 0.3, 0.3, 0.8 * u)
		c.draw_set_transform(at + Vector2(w * 0.5, h * 0.58), rot - 0.28, Vector2(sc * ss, sc * ss))
		c.draw_arc(Vector2.ZERO, 34, 0, TAU, 40, scol, 4.0, true)
		c.draw_arc(Vector2.ZERO, 27, 0, TAU, 40, scol, 1.5, true)
		c.draw_string(font, Vector2(-34, 8), "完成" if o["done"] else "没做完", HORIZONTAL_ALIGNMENT_CENTER, 68, 20 if o["done"] else 15, scol)
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _order_draw() -> void:
	var c: Control = order_ui
	var now: float = Time.get_ticks_msec() / 1000.0
	if challenge and (state == "wave" or state == "build") and ghosts.size() > 0:
		_ghost_draw(c)
	if state == "wave" or state == "build":
		for i in hand.size():
			_card(c, card_rect(i), hand[i], card_lvl(hand[i]), hand_cd[i], armed == i, 1.08 if armed == i else 1.0)
		if armed >= 0:
			var tip: String = card_row(hand[armed])[4] + "   再点一下卡取消"
			c.draw_string_outline(font, Vector2(14, 574), tip, HORIZONTAL_ALIGNMENT_LEFT, 700, 16, 6, Color("2b1a0e"))
			c.draw_string(font, Vector2(14, 574), tip, HORIZONTAL_ALIGNMENT_LEFT, 700, 16, Color("ffe58a"))
	if state == "build" and not offers.is_empty() and offer_pick >= 0 and not offer_open:
		_ticket(c, Vector2(10, 64), sin(now * 1.3) * 0.02, 0.92, offers[offer_pick], true, 1.0)
		c.draw_string_outline(font, Vector2(10, 180), "点小票可换单", HORIZONTAL_ALIGNMENT_LEFT, 200, 13, 5, Color("2b1a0e"))
		c.draw_string(font, Vector2(10, 180), "点小票可换单", HORIZONTAL_ALIGNMENT_LEFT, 200, 13, Color("fff6dc"))
	elif state == "build" and not offers.is_empty():
		# the rail
		c.draw_rect(Rect2(392, 6, 606, 10), Color("2b1a0e"))
		c.draw_rect(Rect2(394, 8, 602, 4), Color("8f8a84"))
		if sel < 0:
			c.draw_string_outline(font, Vector2(392, 142), "今日订单  点一张接单", HORIZONTAL_ALIGNMENT_CENTER, 606, 15, 6, Color("2b1a0e"))
			c.draw_string(font, Vector2(392, 142), "今日订单  点一张接单", HORIZONTAL_ALIGNMENT_CENTER, 606, 15, Color("fff6dc"))
		for i in offers.size():
			var r: Rect2 = order_rect(i)
			var drop: float = back_out(clampf((offer_t - 0.08 * i) / 0.3, 0.0, 1.0))
			var sway: float = sin(now * 1.6 + i * 1.7) * 0.025
			var pk: bool = offer_pick == i
			_ticket(c, Vector2(r.position.x, r.position.y - 130.0 * (1.0 - drop) + (4.0 if pk else 0.0)), sway, 1.06 if pk else 1.0, offers[i], pk, 1.0 if (offer_pick < 0 or pk) else 0.62)
	elif not order.is_empty():
		_ticket(c, Vector2(10, 64), sin(now * 1.3) * 0.02, 0.92, order, false, 1.0)


func order_done() -> void:
	order["done"] = true
	orders_ok += 1
	order["t"] = 0.0
	gold += order["pay"]
	sfx("up", -4.0)
	banner.text = "订单完成  +%d" % order["pay"]
	banner_t = 1.6
	order_show()


func order_kill(e: Dictionary) -> void:
	if order.is_empty() or order["done"] or order["n"] <= 0:
		return
	var hit: bool = false
	match order["k"]:
		"burn": hit = e["burn_t"] > 0.0
		"slow": hit = e["slow_t"] > 0.0
		"cat":
			hit = e.get("blk") != null or (hero_down <= 0.0 and e["pos"].distance_to(chef_pos) < 110.0)
			for c9 in cats:
				if not c9["dead"] and c9["pos"].distance_to(e["pos"]) < 110.0:
					hit = true
	if hit:
		order["got"] += 1
		if order["got"] >= order["n"]:
			order_done()
		else:
			order_show()


func _on_sell() -> void:
	var t = tower_at(sel)
	if t != null:
		gold += sell_value(t)
		towers.erase(t)
		for ci in range(cats.size() - 1, -1, -1):
			if is_same(cats[ci]["t"], t):
				cats[ci]["dead"] = true
				cats.remove_at(ci)
	sel = -1
	_refresh()


func _on_cannon_down() -> void:
	if cannon_cd > 0.0 or demo or modal.visible or state == "over":
		return
	aiming = true
	aim_moved = false
	aim_pos = to_world(get_viewport().get_mouse_position())
	sel = -1
	_refresh()


func _input(ev: InputEvent) -> void:
	if not aiming:
		return
	if ev is InputEventScreenDrag:
		aim_pos = to_world(ev.position)
		if not Rect2(btn_cannon.position, btn_cannon.size).has_point(ev.position):
			aim_moved = true
		get_viewport().set_input_as_handled()
	elif ev is InputEventScreenTouch and not ev.pressed:
		aiming = false
		if aim_moved and not Rect2(btn_cannon.position, btn_cannon.size).has_point(ev.position):
			fire_cannon(to_world(ev.position))
		_refresh()


func fire_cannon(target: Vector2) -> void:
	if cannon_cd > 0.0:
		return
	cannon_cd = 12.0 * M["cannon_cd"]
	var from: Vector2 = cannon_from()
	shots.append({"kind": "cannon", "from": from, "to": target, "p": 0.0, "dur": clampf(from.distance_to(target) / 950.0, 0.55, 1.3), "rot": randf() * TAU})
	puff(from, Color("e9dcc0"), 14)
	sfx("plop", -4.0)
	shake = maxf(shake, 0.08)
	_refresh()


func cannon_from() -> Vector2:
	if kitchen:
		return K_CANNON + Vector2(44, -112)
	if use_bg:
		return Vector2(MW * 0.5, MH + 80.0)
	return GATE + Vector2(30, -150)


func boom(at: Vector2, r: float) -> void:
	# layered blast: flash, fireball puffs, rising smoke, flying crumbs, and a scorch mark that stays
	sfx("boom", -5.0 if r > 60.0 else -9.0, 0.08, 0.12)
	if kwalk("ex").size() > 0:
		fx.append({"kind": "kseq", "p": at + Vector2(0, r * 0.3), "t": 0.0, "life": 0.52, "size": r * 2.3})
		fx.append({"kind": "ring", "p": at, "t": 0.0, "life": 0.3, "r": r * 1.1, "col": Color("fff1c9")})
		chips(at, Color("5a4030"), int(r / 7.0), r * 4.0)
		decals.append({"p": at, "r": r * 0.95, "t": 0.0, "life": 7.0, "scorch": true, "seed": randf() * TAU})
		return
	var c0: Vector2 = at + Vector2(0, -r * 0.25)
	fx.append({"kind": "burst", "p": c0, "t": 0.0, "life": 0.2, "r": r * 1.15, "rot": randf() * TAU})
	for i in 6:
		var a: float = TAU * i / 6.0 + randf() * 0.5
		var dv: Vector2 = Vector2(cos(a), sin(a) * 0.6)
		fx.append({"kind": "flame", "p": c0 + dv * r * 0.15, "v": dv * r * 1.3, "t": 0.03, "life": randf_range(0.3, 0.42), "r": r * randf_range(0.34, 0.46)})
	for i in 7:
		var a2: float = TAU * i / 7.0 + randf() * 0.6
		var dv2: Vector2 = Vector2(cos(a2), sin(a2) * 0.5)
		fx.append({"kind": "smoke", "p": c0 + dv2 * r * 0.3, "v": dv2 * r * 0.55 + Vector2(0, -r * 0.8), "t": -0.12 - 0.02 * i, "life": randf_range(0.9, 1.3), "r": r * randf_range(0.3, 0.42)})
	fx.append({"kind": "ring", "p": at, "t": 0.0, "life": 0.35, "r": r * 1.2, "col": Color("fff1c9")})
	chips(at, Color("5a4030"), int(r / 6.0), r * 4.2)
	chips(at, Color("f3e6c8"), int(r / 9.0), r * 3.2)
	decals.append({"p": at, "r": r * 0.95, "t": 0.0, "life": 7.0, "scorch": true, "seed": randf() * TAU})


func cannon_land(at: Vector2) -> void:
	var r: float = 135.0 * M["cannon_r"] * ES
	var dmg: float = 70.0 + 18.0 * wave
	for e in foes:
		if not e["dead"] and e["pos"].distance_to(at) <= r:
			hurt(e, dmg, true, 14.0)
			if M["cannon_burn"] > 0.0 and not e["dead"]:
				e["burn_t"] = 4.0
	if kitchen:
		boom(at, r * 0.75)
		for i in 3:
			boom(at + Vector2(randf_range(-r, r) * 0.55, randf_range(-r, r) * 0.3), r * 0.35)
		texts.append({"p": at + Vector2(0, -80), "s": "轰隆!", "t": 0.0, "col": Color("ffe04a"), "sz": 64, "rot": randf_range(-0.2, 0.2)})
		shake = maxf(shake, 0.32)
		return
	fx.append({"kind": "seq", "p": at + Vector2(0, -30), "t": 0.0, "life": 0.55, "ids": [54, 55, 56, 57, 58], "size": r * 2.7})
	for i in 4:
		fx.append({"kind": "seq", "p": at + Vector2(randf_range(-r, r) * 0.6, randf_range(-r, r) * 0.35), "t": -0.06 * (i + 1), "life": 0.4, "ids": [54, 55, 56, 57, 58], "size": r * 1.3})
	fx.append({"kind": "ring", "p": at, "t": 0.0, "life": 0.45, "r": r * 1.25, "col": Color("fff1c9")})
	fx.append({"kind": "ring", "p": at, "t": -0.08, "life": 0.5, "r": r * 0.9, "col": Color("ffb347")})
	chips(at, Color("8a5a36"), 26, 420.0)
	chips(at, Color("d9b074"), 14, 320.0)
	decals.append({"p": at, "r": r * 0.8, "t": 0.0, "life": 6.0})
	texts.append({"p": at + Vector2(0, -80), "s": "轰隆!", "t": 0.0, "col": Color("ffe04a"), "sz": 64, "rot": randf_range(-0.2, 0.2)})
	shake = maxf(shake, 0.32)


func to_world(p: Vector2) -> Vector2:
	return p / zoom + cam


func clamp_cam() -> void:
	zoom = clampf(zoom, maxf(VW / MW, VH / MH), 1.25)
	cam.x = clampf(cam.x, 0.0, maxf(0.0, MW - VW / zoom))
	cam.y = clampf(cam.y, 0.0, maxf(0.0, MH - VH / zoom))
	position = -cam * zoom
	scale = Vector2(zoom, zoom)


func zoom_at(screen: Vector2, z: float) -> void:
	var w: Vector2 = to_world(screen)
	zoom = clampf(z, maxf(VW / MW, VH / MH), 1.25)
	cam = w - screen / zoom
	clamp_cam()


func wave_flags() -> Array:
	# where the next wave will come from, a little way in from each entrance
	var out: Array = []
	if not kitchen or state != "build" or wave >= WAVES.size():
		return out
	var lanes: Array = [wave % 2] if wave < 2 else [0, 1]
	for li in lanes:
		out.append(pos_at(li, 150.0))
	return out


func kface(si: int) -> float:
	# a tower is built facing the road and never turns afterwards
	if _kface.has(si):
		return _kface[si]
	var best: float = 1e9
	var side: float = 1.0
	for wp in paths:
		for q in wp:
			var d: float = q.distance_to(spots[si])
			if d < best:
				best = d
				side = 1.0 if q.x >= spots[si].x else -1.0
	_kface[si] = side
	return side


func kturret(k: String):
	# two-layer towers: tb_<kind> is the fixed base, tt_<kind> the swivelling top drawn pointing right
	if not K_TT.has(k):
		return null
	return kimg("tt_" + k)


func back_out(x: float) -> float:
	# ease that overshoots a little and settles: the "springy" feel
	var y: float = clampf(x, 0.0, 1.0) - 1.0
	return 1.0 + 2.70158 * y * y * y + 1.70158 * y * y


func kpop(t: Dictionary) -> float:
	# towers spring up when built and swell briefly when upgraded
	var k: float = 1.0
	if t["born"] < 0.34:
		k = 0.25 + 0.75 * back_out(t["born"] / 0.34)
	if t["pop"] > 0.0:
		k *= 1.0 + 0.14 * sin(t["pop"] / 0.35 * PI)
	return k


func kth(t: Dictionary) -> float:
	return K_TOWERS[t["k"]][4] * K_TW * (1.0 + 0.1 * (t["lvl"] - 1)) * kpop(t)


func kang(t: Dictionary) -> float:
	# where the barrel points: at rest it sits the way it was drawn
	return t.get("ang", K_TT[t["k"]][4])


func ktt_local(t: Dictionary, frac: Vector2) -> Vector2:
	# a point of the barrel art, in world offset from the pivot, for the barrel's current aim
	var d: Array = K_TT[t["k"]]
	var top = kimg("tt_" + t["k"])
	var tl: float = d[0] * kth(t)
	var thh: float = tl * top.get_height() / float(top.get_width())
	var a: float = kang(t)
	var loc: Vector2 = Vector2((frac.x - d[1].x) * tl, (frac.y - d[1].y) * thh)
	if cos(a) < 0.0:
		loc.y = -loc.y
	return loc.rotated(a)


func kpivot(t: Dictionary) -> Vector2:
	var d: Array = K_TT[t["k"]]
	var img = kimg(K_TOWERS[t["k"]][2])
	var th: float = kth(t)
	var tw2: float = th * img.get_width() / float(img.get_height())
	return spots[t["spot"]] + Vector2((d[3].x - 0.5) * tw2, 16.0 - (1.0 - d[3].y) * th)


func kmuzzle(t: Dictionary) -> Vector2:
	if kturret(t["k"]) != null:
		return kpivot(t) + ktt_local(t, K_TT[t["k"]][2])
	var kd: Array = K_TOWERS[t["k"]]
	var img = kimg(kd[2])
	var th: float = kd[4] * K_TW * (1.0 + 0.1 * (t["lvl"] - 1))
	if kwalk(kd[2].replace("tw_", "tf_")).size() >= 3:
		return spots[t["spot"]] + Vector2(kface(t["spot"]) * kd[3] * th * 0.34, 16.0 - th * 1.15 * 0.88)
	var tw2: float = th * (img.get_width() / float(img.get_height()) if img != null else 1.0)
	var dirx: float = 1.0 if kd[3] == 0 else kface(t["spot"]) * kd[3]
	return spots[t["spot"]] + Vector2((kd[5].x - 0.5) * tw2 * dirx, 16.0 - (1.0 - kd[5].y) * th)


func ring_items() -> Array:
	# the round menu that opens on the selected spot: [id, world position, cost, affordable]
	var out: Array = []
	if not kitchen or sel < 0:
		return out
	var c: Vector2 = spots[sel] + Vector2(0, -18)
	var rr: float = 104.0 / maxf(zoom, 0.6) * 0.8
	var t: Variant = tower_at(sel)
	if t == null:
		for i in ORDER.size():
			var a: float = -PI * 0.5 + TAU * i / ORDER.size()
			var cost: int = cost_of(ORDER[i], 0)
			out.append([ORDER[i], c + Vector2(cos(a), sin(a)) * rr, cost, gold >= cost, i])
	else:
		if t["lvl"] < 3:
			var uc: int = cost_of(t["k"], t["lvl"])
			out.append(["up", c + Vector2(0, -rr), uc, gold >= uc, 0])
		else:
			out.append(["max", c + Vector2(0, -rr), 0, false, 0])
		out.append(["sell", c + Vector2(0, rr), sell_value(t), true, 1])
		if t["k"] != "cat" and chef_spot != sel:
			out.append(["chef", c + Vector2(-rr, 0), 0, true, 2])
	return out


func ring_r() -> float:
	return 40.0 / maxf(zoom, 0.6) * 0.8


func tap(p: Vector2) -> void:
	if kitchen and (state == "wave" or state == "build"):
		for ci in hand.size():
			if card_rect(ci).has_point(p):
				if hand_cd[ci] > 0.0 or state != "wave":
					return
				if card_row(hand[ci])[3] == "now":
					card_use(ci, Vector2.ZERO)
				else:
					armed = -1 if armed == ci else ci
				return
		if armed >= 0:
			if card_use(armed, to_world(p)):
				armed = -1
			return
		var hw8: Vector2 = to_world(p)
		if kh_sel:
			kh_sel = false
			hero_goal = hw8
			chef_spot = -1
			chef_at = -1
			sfx("up", -12.0)
			return
		if hero_down <= 0.0 and hw8.distance_to(chef_pos + Vector2(0, -45)) < 58.0:
			kh_sel = true
			sel = -1
			sfx("up", -10.0)
			return
	if kitchen and state == "build" and not offers.is_empty():
		if offer_pick >= 0 and not offer_open:
			if Rect2(10, 58, 176, 104).has_point(p):
				offer_open = true
				offer_t = 0.3
				return
		else:
			for oi in offers.size():
				if order_rect(oi).has_point(p):
					offer_pick = oi
					offer_open = false
					sfx("up", -10.0)
					return
	var w: Vector2 = to_world(p)
	for it in ring_items():
		if w.distance_to(it[1]) < ring_r() * 1.15:
			fx.append({"kind": "ring", "p": it[1], "t": 0.0, "life": 0.22, "r": ring_r() * 1.5, "col": Color("fff1c9")})
			if it[0] == "up":
				if not it[3]:
					sfx("leak", -14.0)
				elif ring_pick != "up":
					ring_pick = "up"
				else:
					upgrade(tower_at(sel))
					ring_pick = ""
			elif it[0] == "sell":
				_on_sell()
				return
			elif it[0] == "chef":
				chef_spot = sel
				chef_at = -1
				sel = -1
				sfx("up", -8.0)
			elif it[0] != "max" and it[3]:
				if ring_pick != it[0]:
					ring_pick = it[0]
					sfx("tap", -10.0)
				else:
					build(sel, it[0])
					sel = -1
			elif it[0] != "max":
				sfx("leak", -14.0)
			_refresh()
			return
	for fp in wave_flags():
		if w.distance_to(fp) < 60.0:
			start_wave()
			return
	if w.distance_to(hero["pos"] + Vector2(0, -44)) < 62.0:
		hero_sel = not hero_sel
		sel = -1
		_refresh()
		return
	var best: int = -1
	var bd: float = 78.0 * ES
	for i in spots.size():
		var d: float = w.distance_to(spots[i] + Vector2(0, -22))
		if d < bd:
			bd = d
			best = i
	if best < 0 and hero_sel:
		hero["to"] = Vector2(clampf(w.x, 40, MW - 40), clampf(w.y, 60, MH - 30))
		hero_sel = false
		fx.append({"kind": "ring", "p": hero["to"], "t": 0.0, "life": 0.4, "r": 40.0, "col": Color("8dff8a")})
		_refresh()
		return
	hero_sel = false
	sel = best
	_refresh()


func _unhandled_input(ev: InputEvent) -> void:
	if demo or modal.visible:
		return
	if ev is InputEventScreenTouch:
		if ev.pressed:
			touches[ev.index] = ev.position
			if touches.size() == 1:
				press_pos = ev.position
				moved = 0.0
			elif touches.size() == 2:
				var ks: Array = touches.keys()
				pinch0 = touches[ks[0]].distance_to(touches[ks[1]]) / zoom
				moved = 999.0
		else:
			touches.erase(ev.index)
			if touches.is_empty() and moved < 14.0 and state != "over":
				tap(ev.position)
	elif ev is InputEventScreenDrag:
		touches[ev.index] = ev.position
		if touches.size() == 1:
			moved += ev.relative.length()
			if moved >= 14.0:
				cam -= ev.relative / zoom
				clamp_cam()
		elif touches.size() >= 2 and pinch0 > 0.0:
			var k2: Array = touches.keys()
			var mid: Vector2 = (touches[k2[0]] + touches[k2[1]]) * 0.5
			zoom_at(mid, touches[k2[0]].distance_to(touches[k2[1]]) / pinch0)
	elif ev is InputEventMouseButton and ev.pressed:
		if ev.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom_at(ev.position, zoom * 1.1)
		elif ev.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom_at(ev.position, zoom / 1.1)


# ---------- battle ----------
func start_wave() -> void:
	if state != "build":
		return
	wave += 1
	state = "wave"
	queue.clear()
	var t: float = 0.4
	var sc: float = (1.0 + 0.2 * (wave - 1)) * (1.2 if kitchen else 1.0) * (k_l2 if level == 2 else 1.0)
	var lane: int = (wave - 1) % paths.size()
	var nl: int = paths.size()
	for g in WAVES[wave - 1]:
		for i in (int(ceil(g[1] * 1.5 * (1.0 if g[0] == "boss" else K_HORDE))) if kitchen else g[1]):
			queue.append([t, g[0], sc * (1.0 if g[0] == "boss" or not kitchen else 1.0 / K_HORDE), lane if wave < 3 else (i + lane) % nl])
			t += g[2] * (1.7 / K_HORDE if kitchen else 1.0)
		t += 0.8
	if demo and kitchen and not sim:
		# preview reel: show the newest characters early
		for i in 3:
			queue.append([2.0 + i * 3.0, "tank", sc * 0.5, i % 2])
			queue.append([3.5 + i * 2.0, "ghoul", sc * 0.6, (i + 1) % 2])
			# three tough ones so the reel shows rats and cats actually fighting
			queue.append([0.6 + i * 1.6, ["grunt", "knight", "ghoul"][i], sc * 6.0, i % 2])
	if walktest:
		queue = []
		for i in 18:
			queue.append([0.3 + i * 1.3, "grunt", 60.0, i % 2])
	queue.sort_custom(func(a, b): return a[0] < b[0])
	if kitchen:
		order_new()
	spawn_t = 0.0
	banner.text = ("第 %d 波  首领来袭" % wave) if wave == 10 else ("第 %d 波" % wave)
	banner_t = 2.2
	sfx("gong", -7.0)
	_refresh()


func puff(p: Vector2, col: Color, n: int) -> void:
	for i in n:
		var a: float = randf() * TAU
		var s: float = randf_range(30, 170)
		fx.append({"kind": "dot", "p": p, "v": Vector2(cos(a), sin(a)) * s, "t": 0.0, "life": randf_range(0.25, 0.55), "col": col, "r": randf_range(2.5, 6.0)})


func hurt(e: Dictionary, dmg: float, show: bool = false, kb: float = 0.0) -> void:
	if e["dead"]:
		return
	if e["slow_t"] > 0.0:
		dmg *= 1.0 + M["shatter"]
	var crit: bool = show and randf() < M["crit"]
	if crit:
		dmg *= 2.0
	var head: Vector2 = e["pos"] + Vector2(randf_range(-10, 10), -FOES[e["k"]]["h"])
	if kitchen:
		kb = 0.0
	elif crit:
		texts.append({"p": head, "s": "%d!" % int(dmg), "t": 0.0, "col": Color("ffd23a"), "sz": 34})
	elif show:
		texts.append({"p": head, "s": "%d" % int(maxf(1.0, dmg)), "t": 0.0, "col": Color("ffffff"), "sz": 20})
	e["hp"] -= dmg
	if show:
		# one flinch per second at most: a stream of fire must not make the rat shake non-stop
		if not kitchen or time >= e.get("fl_cd", 0.0):
			e["hit"] = 0.14
			e["fl_cd"] = time + 1.0
		if e["k"] != "boss":
			e["kb"] = minf(14.0, e["kb"] + kb)
	if e["hp"] <= 0.0:
		e["dead"] = true
		e["die_t"] = 0.0
		if kitchen:
			decals.append({"p": e["pos"] + Vector2(randf_range(-6, 6), 4), "r": randf_range(11.0, 17.0), "t": 0.0, "life": 9.0, "blood": true, "seed": randf() * TAU})
		var pay: float = FOES[e["k"]]["pay"] * M["gold"] * (k_pay / (1.0 if e["k"] == "boss" else K_HORDE) if kitchen else 1.0)
		if kitchen:
			kills += 1
			order_kill(e)
		gold += pay
		if false:
			texts.append({"p": e["pos"] + Vector2(0, -FOES[e["k"]]["h"] - 30), "s": "奶酪保住了!", "t": 0.0, "col": Color("b6ff8a"), "sz": 28})
			fx.append({"kind": "ring", "p": e["pos"], "t": 0.0, "life": 0.4, "r": 46.0, "col": Color("ffe04a")})
		if kitchen and K_FOES[e["k"]][0] == "r5":
			boom(e["pos"], 46.0)
			# the bomb goes off: gadgets close by are covered in soot and stop for a while
			for t8 in towers:
				if t8["k"] != "cat" and spots[t8["spot"]].distance_to(e["pos"]) < 125.0:
					t8["stun"] = 3.0
					texts.append({"p": spots[t8["spot"]] + Vector2(0, -90), "s": "熏黑了!", "t": 0.0, "col": Color("d8d2c8"), "sz": 24})
		if kitchen:
			sfx("die%d" % (1 + randi() % 3), -11.0, 0.09, 0.2)
			sfx("coin", -14.0, 0.2)
			for ci in clampi(int(pay / 6.0), 1, 5):
				fx.append({"kind": "coin", "p": e["pos"], "p0": e["pos"] + Vector2(0, -FOES[e["k"]]["h"] * 0.5), "side": randf_range(-46.0, 46.0), "t": -0.07 * ci, "life": 1.0})
			for di in 5:
				fx.append({"kind": "smoke", "p": e["pos"] + Vector2(randf_range(-14, 14), -6), "v": Vector2(randf_range(-40, 40), randf_range(-50, -10)), "t": 0.0, "life": randf_range(0.5, 0.8), "r": randf_range(10.0, 16.0), "col": Color(0.96, 0.92, 0.82, 0.6)})
		else:
			texts.append({"p": e["pos"] + Vector2(0, -FOES[e["k"]]["h"] - 14), "s": "+%d" % int(round(pay)), "t": -0.12, "col": Color("ffd76a"), "sz": 24})
			puff(e["pos"] + Vector2(0, -FOES[e["k"]]["h"] * 0.4), Color("ffffff"), 7)
		if e["k"] == "boss":
			shake = 0.6
			for i in 5:
				fx.append({"kind": "seq", "p": e["pos"] + Vector2(randf_range(-60, 60), randf_range(-120, 0)), "t": -0.08 * i, "life": 0.45, "ids": [54, 55, 56, 57, 58], "size": 170.0})
		_refresh()


func cheese_pos() -> Vector2:
	return pos_at(0, totals[0] - K_CHEESE_BACK) + Vector2(14, 4)


func urgency(e: Dictionary) -> float:
	# lower = shoot first: a rat running off with cheese beats any rat still on its way in
	return totals[e["pi"]] - e["d"]


func target_in(c: Vector2, rng: float):
	var best: Variant = null
	for e in foes:
		if e["dead"]:
			continue
		if e["pos"].distance_to(c) <= rng and (best == null or urgency(e) < urgency(best)):
			best = e
	return best


func sfx(n: String, db: float = 0.0, gap: float = 0.05, pitch: float = 0.08) -> void:
	# play a short sound; the same sound will not retrigger within `gap` seconds
	if not kitchen or _players.is_empty():
		return
	if not _snd.has(n):
		var st: Variant = null
		for ext in [".ogg", ".wav", ".mp3"]:
			var path: String = "res://assets/dl/ksfx/" + n + ext
			if ResourceLoader.exists(path):
				st = load(path)
				break
		_snd[n] = st
	if _snd[n] == null:
		return
	if time - _snd_last.get(n, -9.0) < gap:
		return
	_snd_last[n] = time
	var pl: AudioStreamPlayer = _players[_pl_i]
	_pl_i = (_pl_i + 1) % _players.size()
	pl.stream = _snd[n]
	pl.volume_db = db
	pl.pitch_scale = 1.0 + randf_range(-pitch, pitch)
	pl.play()


func snd_setup() -> void:
	for i in 14:
		var pl := AudioStreamPlayer.new()
		add_child(pl)
		_players.append(pl)
	for ext in [".mp3", ".ogg"]:
		var mp: String = "res://assets/dl/ksfx/music" + ext
		if ResourceLoader.exists(mp):
			var ms = load(mp)
			ms.loop = true
			var mpl := AudioStreamPlayer.new()
			mpl.stream = ms
			mpl.volume_db = -16.0
			add_child(mpl)
			mpl.play()
			break


func kcats(dt: float) -> void:
	for c in cats:
		var home: Vector2 = spots[c["t"]["spot"]]
		if c["dead"]:
			c["resp"] -= dt
			if c["resp"] <= 0.0:
				c["dead"] = false
				c["hp"] = c["max"]
				c["pos"] = home
			continue
		c["atk"] = maxf(0.0, c["atk"] - dt)
		c["fs"] = move_toward(c.get("fs", c["face"]), c["face"], dt * 8.0)
		c["wk"] = move_toward(c.get("wk", 0.0), 1.0 if c.get("moving", false) else 0.0, dt * 6.0)
		c["cd"] -= dt
		var tg = c["tg"]
		if tg != null and (tg["dead"] or tg.has("gone") or tg["pos"].distance_to(c["post"]) > 150.0):
			if is_same(tg.get("blk"), c):
				tg["blk"] = null
			tg = null
			c["tg"] = null
		if tg == null:
			var bd: float = 96.0
			for e in foes:
				if e["dead"] or e.get("blk") != null:
					continue
				var de: float = e["pos"].distance_to(c["post"])
				if de < bd:
					bd = de
					tg = e
			if tg != null:
				c["tg"] = tg
				tg["blk"] = c
		var goal: Vector2 = c["post"]
		if tg != null:
			var side: float = 1.0 if c["pos"].x >= tg["pos"].x else -1.0
			goal = tg["pos"] + Vector2(side * 30.0, 2.0)
		var dv: Vector2 = goal - c["pos"]
		c["moving"] = dv.length() > 5.0
		if c["moving"]:
			var stp: float = minf(dv.length(), 120.0 * dt)
			c["pos"] += dv.normalized() * stp
			c["d"] += stp
			if absf(dv.x) > 2.0:
				c["face"] = signf(dv.x)
			var dn: Vector2 = dv.normalized()
			c["view"] = "f" if dn.y > 0.8 else ("b" if dn.y < -0.8 else "s")
		if tg != null and dv.length() <= 12.0:
			c["face"] = 1.0 if tg["pos"].x >= c["pos"].x else -1.0
			if c["cd"] <= 0.0:
				c["cd"] = TOWERS["cat"]["rate"]
				c["atk"] = 0.75
				c["hit_t"] = 0.29
		if c.get("hit_t", 0.0) > 0.0:
			c["hit_t"] -= dt
			if c["hit_t"] <= 0.0 and tg != null and not tg["dead"]:
				var hp2: Vector2 = tg["pos"] + Vector2(0, -FOES[tg["k"]]["h"] * 0.5)
				hurt(tg, TOWERS["cat"]["dmg"] * pow(1.6, c["t"]["lvl"] - 1) * (3.0 if garlic_t > 0.0 else 1.0), true)
				if has_cb(c["t"], "铁板烧") and not tg["dead"]:
					tg["burn_t"] = maxf(tg["burn_t"], 2.0)
				sfx("hit%d" % (1 + randi() % 3), -9.0, 0.06)
				fx.append({"kind": "burst", "p": hp2, "t": 0.0, "life": 0.14, "r": 16.0, "rot": randf() * TAU})
				if randf() < 0.12:
					texts.append({"p": hp2 + Vector2(0, -20), "s": ["砰!", "啪!", "梆!"][randi() % 3], "t": 0.0, "col": Color("fff1c9"), "sz": 26, "rot": randf_range(-0.3, 0.3)})
		elif tg == null and not c["moving"] and c["hp"] < c["max"]:
			c["hp"] = minf(c["max"], c["hp"] + 6.0 * dt)


func klife(dt: float) -> void:
	kcats(dt)
	if challenge and state == "wave":
		run_t += dt
		rec_t -= dt
		if rec_name != "" and rec_t <= 0.0:
			rec_t = 0.5
			rec.append(snap())
	chef_cd = maxf(0.0, chef_cd - dt)
	shout_t = maxf(0.0, shout_t - dt)
	garlic_t = maxf(0.0, garlic_t - dt)
	if garlic_t > 0.0:
		for c8 in cats:
			if not c8["dead"] and randf() < dt * 6.0:
				fx.append({"kind": "smoke", "p": c8["pos"] + Vector2(randf_range(-10, 10), -40), "v": Vector2(randf_range(-12, 12), -40), "t": 0.0, "life": 0.6, "r": randf_range(6.0, 10.0), "col": Color(0.6, 0.85, 0.3, 0.6)})
	for hi in hand_cd.size():
		hand_cd[hi] = maxf(0.0, hand_cd[hi] - dt)
	for bi in range(blocks.size() - 1, -1, -1):
		blocks[bi]["t"] -= dt
		if blocks[bi]["t"] <= 0.0:
			puff(blocks[bi]["p"], Color("d9a066"), 10)
			blocks.remove_at(bi)
	for bl in blocks:
		for e in foes:
			if not e["dead"] and e["pos"].distance_to(bl["p"]) < 62.0 and e["k"] != "boss":
				e["slow_t"] = maxf(e["slow_t"], 0.15)
				e["slow_f"] = 0.99
	if chef_spot >= 0 and tower_at(chef_spot) == null:
		chef_spot = -1
		chef_at = -1
	var cgoal: Vector2 = K_CANNON + Vector2(-130, -10)
	if chef_spot >= 0:
		cgoal = spots[chef_spot] + Vector2(-62, 6)
	elif hero_goal != null:
		cgoal = hero_goal
	hero_atk = maxf(0.0, hero_atk - dt)
	hero_cd = maxf(0.0, hero_cd - dt)
	if hero_down > 0.0:
		# knocked out: back on his feet by the cannon after a rest
		hero_down -= dt
		if hero_down <= 0.0:
			hero_hp = K_HERO_HP
			chef_pos = K_CANNON + Vector2(-130, -10)
			hero_goal = null
		return
	# fight: hold and hit the nearest rat within reach; held rats bite back
	var foe9: Variant = null
	var fd9: float = 78.0
	for e in foes:
		if e["dead"]:
			continue
		var d9: float = e["pos"].distance_to(chef_pos)
		if d9 < 78.0 and e["k"] != "boss":
			hero_hp -= 2.0 * dt
		if d9 < fd9:
			fd9 = d9
			foe9 = e
	if foe9 != null:
		if foe9["k"] != "boss":
			foe9["slow_t"] = maxf(foe9["slow_t"], 0.2)
			foe9["slow_f"] = 0.98
			foe9["held"] = time + 0.3
			hero_hp -= 6.0 * dt
		hero_face = 1.0 if foe9["pos"].x >= chef_pos.x else -1.0
		if hero_cd <= 0.0:
			hero_cd = 0.8
			hero_atk = 0.45
			hurt(foe9, 26.0 + wave * 3.0, true, 4.0)
			hero_hits += 1
			sfx("hit%d" % (1 + randi() % 3), -9.0, 0.05)
	if hero_hp <= 0.0:
		hero_down = 12.0
		hero_falls += 1
		chef_spot = -1
		chef_at = -1
		puff(chef_pos, Color("e9dcc0"), 10)
		texts.append({"p": chef_pos + Vector2(-40, -90), "s": "倒下了 12 秒后回来", "t": 0.0, "col": Color("ffb3a0"), "sz": 20})
		return
	if foe9 == null and hero_hp < K_HERO_HP:
		hero_hp = minf(K_HERO_HP, hero_hp + 14.0 * dt)
	if foe9 == null and chef_spot < 0:
		# nothing in reach: step out to meet the nearest rat that comes near his post, like a guard
		var near9: Variant = null
		var nd9: float = 190.0
		for e in foes:
			if not e["dead"] and e["pos"].distance_to(cgoal) < nd9:
				nd9 = e["pos"].distance_to(cgoal)
				near9 = e
		if near9 != null:
			cgoal = near9["pos"] + (chef_pos - near9["pos"]).normalized() * 46.0
	var cdv: Vector2 = cgoal - chef_pos
	hero_moving = cdv.length() > 4.0 and foe9 == null
	if hero_moving:
		var st9: float = minf(cdv.length(), 190.0 * dt)
		chef_pos += cdv.normalized() * st9
		hero_walk += st9
		hero_face = 1.0 if cdv.x >= 0.0 else -1.0
		chef_at = -1
	elif cdv.length() > 4.0:
		pass
	elif chef_spot >= 0 and chef_at != chef_spot:
		chef_at = chef_spot
		sfx("up", -6.0)
		fx.append({"kind": "ring", "p": spots[chef_spot] + Vector2(0, -20), "t": 0.0, "life": 0.5, "r": 90.0, "col": Color("ffd23a")})
		texts.append({"p": spots[chef_spot] + Vector2(-70, -120), "s": "掌勺: " + K_CHEF_BOOST[chef_id()], "t": 0.0, "col": Color("ffe58a"), "sz": 26})
	link_cd -= dt
	if link_cd <= 0.0:
		link_cd = 0.25
		recipes_update()
		if chef_cd > 0.0 or (btn_chef != null and btn_chef.disabled):
			_refresh()
	if level == 2 and state == "wave":
		# level gimmick: the big burner flares up now and then and scorches every rat on the ring road around it
		var bc: Vector2 = K_BURNER * (1920.0 / 1672.0)
		burner_t -= dt
		burner_fx = maxf(0.0, burner_fx - dt)
		if burner_t <= 0.0:
			burner_t = 11.0
			burner_fx = 1.2
			sfx("boom", -10.0, 0.1, 0.3)
			texts.append({"p": bc + Vector2(0, -120), "s": "炉火喷发!", "t": 0.0, "col": Color("8fd0ff"), "sz": 30})
			for e in foes:
				if not e["dead"] and e["pos"].distance_to(bc) < 250.0:
					e["burn_t"] = 4.0
					hurt(e, 30.0 + wave * 6.0, true)
		if burner_fx > 0.0 and randf() < dt * 60.0:
			var ba: float = randf() * TAU
			fx.append({"kind": "dot", "p": bc + Vector2(cos(ba), sin(ba) * 0.8) * randf_range(60.0, 215.0), "v": Vector2(0, -150), "t": 0.0, "life": 0.45, "col": Color("5fb4ff") if randf() < 0.6 else Color("ffd27a"), "r": randf_range(5.0, 10.0)})
	# small signs of life so the kitchen never sits perfectly still
	var ks: float = 1920.0 / 1672.0
	for e in foes:
		if not e["dead"] and randf() < dt * 2.4:
			fx.append({"kind": "smoke", "p": e["pos"] + Vector2(-e["face"] * 10.0, 6.0), "v": Vector2(-e["face"] * 18.0, -14.0), "t": 0.0, "life": randf_range(0.35, 0.6), "r": randf_range(5.0, 9.0), "col": Color(0.98, 0.95, 0.86, 0.5)})
	for t in towers:
		if t["born"] < 0.4:
			continue
		if t["k"] == "chain" and randf() < dt * 3.0:
			fx.append({"kind": "smoke", "p": kmuzzle(t) + Vector2(randf_range(-4, 4), 0), "v": Vector2(randf_range(-10, 10), -46.0), "t": 0.0, "life": randf_range(0.6, 1.0), "r": randf_range(5.0, 9.0), "col": Color(1, 1, 1, 0.55)})
		elif t["k"] == "fire" and randf() < dt * 14.0:
			fx.append({"kind": "flame", "p": kmuzzle(t), "v": Vector2(randf_range(-6, 6), -22.0), "t": 0.0, "life": 0.16, "r": randf_range(2.5, 4.0)})
	if randf() < dt * 3.5:
		fx.append({"kind": "smoke", "p": Vector2(randf_range(60, 120), randf_range(590, 620)) * ks, "v": Vector2(randf_range(-8, 14), -40.0), "t": 0.0, "life": randf_range(1.2, 1.9), "r": randf_range(12.0, 20.0), "col": Color(1, 1, 1, 0.35)})


func step(dt: float) -> void:
	if kitchen:
		klife(dt)
	time += dt
	if cannon_cd > 0.0:
		var before: int = int(ceil(cannon_cd))
		cannon_cd = maxf(0.0, cannon_cd - dt)
		if int(ceil(cannon_cd)) != before:
			_refresh()
	for hm in foes:
		if hm["k"] == "mage" and not hm["dead"]:
			for o in foes:
				if not o["dead"] and o["hp"] < o["max"] and o["pos"].distance_to(hm["pos"]) < 125.0:
					o["hp"] = minf(o["max"], o["hp"] + 9.0 * dt)
					if randf() < dt * 3.0:
						fx.append({"kind": "star", "p": o["pos"] + Vector2(randf_range(-14, 14), -FOES[o["k"]]["h"] * 0.6), "v": Vector2(0, -60), "t": 0.0, "life": 0.5, "col": Color("8dff8a"), "r": 5.0})
	if state == "wave":
		spawn_t += dt
		while queue.size() > 0 and queue[0][0] <= spawn_t:
			var q: Array = queue.pop_front()
			var f: Dictionary = FOES[q[1]]
			foes.append({"k": q[1], "d": 0.0, "hp": f["hp"] * q[2] * (k_hpx if kitchen else 1.0), "max": f["hp"] * q[2] * (k_hpx if kitchen else 1.0), "slow_t": 0.0, "slow_f": 0.0, "burn_t": 0.0, "hit": 0.0, "pi": q[3], "pos": paths[q[3]][0], "face": 1.0, "dead": false, "die_t": 0.0, "ph": randf() * 10.0, "lat": randf_range(-19.0, 19.0) if kitchen else randf_range(-25.0, 25.0), "spv": randf_range(0.9, 1.1), "nrm": Vector2.DOWN, "kb": 0.0, "born": 0.0})
	var i: int = foes.size() - 1
	while i >= 0:
		var e: Dictionary = foes[i]
		if e["dead"]:
			e["die_t"] += dt
			if e["die_t"] > 0.6:
				foes.remove_at(i)
			i -= 1
			continue
		var sp: float = FOES[e["k"]]["sp"] * e["spv"] * SPD
		e["born"] += dt
		e["kb"] = maxf(0.0, e["kb"] - 60.0 * dt)
		if e["slow_t"] > 0.0:
			e["slow_t"] -= dt
			sp *= 1.0 - e["slow_f"]
		if e["burn_t"] > 0.0:
			e["burn_t"] -= dt
			hurt(e, 4.0 * M["burn"] * dt)
			if randf() < dt * 9.0:
				fx.append({"kind": "dot", "p": e["pos"] + Vector2(randf_range(-12, 12), -FOES[e["k"]]["h"] * randf_range(0.2, 0.8)), "v": Vector2(randf_range(-10, 10), -70), "t": 0.0, "life": 0.4, "col": Color("ff8a2a"), "r": randf_range(3.0, 6.0)})
		e["hit"] = maxf(0.0, e["hit"] - dt)
		var blk = e.get("blk")
		if blk != null:
			if blk["dead"] or not is_same(blk["tg"], e):
				e["blk"] = null
			elif blk["pos"].distance_to(e["pos"]) < 44.0:
				sp = 0.0
				e["face"] = 1.0 if blk["pos"].x >= e["pos"].x else -1.0
				e["bcd"] = e.get("bcd", 0.6) - dt
				if e["bcd"] <= 0.0:
					e["bcd"] = 1.0
					e["lunge"] = 0.2
					e["atk_t"] = 0.6
					blk["hp"] -= 3.0 + e["max"] * 0.035
					if blk["hp"] <= 0.0:
						blk["dead"] = true
						blk["resp"] = 9.0
						blk["tg"] = null
						e["blk"] = null
						for di2 in 5:
							fx.append({"kind": "smoke", "p": blk["pos"] + Vector2(randf_range(-12, 12), -8), "v": Vector2(randf_range(-40, 40), randf_range(-50, -10)), "t": 0.0, "life": randf_range(0.5, 0.8), "r": randf_range(9.0, 14.0), "col": Color(0.96, 0.92, 0.82, 0.6)})
			else:
				sp *= 0.4
		e["lunge"] = maxf(0.0, e.get("lunge", 0.0) - dt)
		e["atk_t"] = maxf(0.0, e.get("atk_t", 0.0) - dt)
		e["wk"] = move_toward(e.get("wk", 1.0), 0.0 if sp == 0.0 else 1.0, dt * 6.0)
		var dr: Vector2
		if kitchen and not e.has("ate") and e["d"] >= totals[e["pi"]] - K_CHEESE_BACK - 34.0:
			# at the cheese: stop, chomp, and only then move on
			if not e.has("eat"):
				e["eat"] = 0.75
				e["blk"] = null
			e["eat"] -= dt
			e["wk"] = move_toward(e.get("wk", 1.0), 0.0, dt * 6.0)
			e["face"] = 1.0
			if e["eat"] < 0.4 and not e.has("bit"):
				e["bit"] = true
				e["lunge"] = 0.2
				var nb: int = K_BITE.get(e["k"], 1)
				lives -= nb
				var cpos: Vector2 = cheese_pos()
				sfx("hit%d" % (1 + randi() % 3), -6.0, 0.03)
				sfx("leak", -12.0, 0.2)
				chips(cpos + Vector2(-30, -30), Color("ffcf3a"), 6 + 3 * nb, 260.0)
				texts.append({"p": cpos + Vector2(-20, -80), "s": "-%d" % nb, "t": 0.0, "col": Color("ff6a4a"), "sz": 30 + 4 * nb})
				cheese_hit = 0.3
				shake = maxf(shake, 0.05 + 0.03 * nb)
				flash_t = maxf(flash_t, 0.4)
				_refresh()
				if lives <= 0:
					_show_end(false)
					return
			if e["eat"] <= 0.0:
				e["ate"] = true
				e["carry"] = true
		else:
			if kitchen and sp > 0.0 and not e.has("ate"):
				# keep a little room behind the rat in front so the pack does not pile into one blob
				var room: float = 1.0
				for o in foes:
					if is_same(o, e) or o["dead"] or o["pi"] != e["pi"] or o.get("blk") != null or o.has("ate"):
						continue
					var gap: float = o["d"] - e["d"]
					if gap > 0.0 and gap < 58.0 and absf(o["lat"] - e["lat"]) < 17.0 and o.get("held", 0.0) < time:
						room = minf(room, clampf((gap - 22.0) / 36.0, 0.3, 1.0))
				sp *= room
			e["d"] += sp * (1.5 if e.has("ate") else 1.0) * dt
		dr = dir_at(e["pi"], e["d"])
		e["nrm"] = e["nrm"].lerp(dr.orthogonal(), minf(1.0, 5.0 * dt))
		# which way the rat is seen: side on, coming toward the camera, or walking away
		var vw: String = e.get("view", "s")
		if vw == "s":
			if dr.y > 0.78:
				vw = "f"
			elif dr.y < -0.78:
				vw = "b"
		elif absf(dr.y) < 0.55:
			vw = "s"
		e["view"] = vw
		e["pos"] = pos_at(e["pi"], e["d"] - e["kb"]) + e["nrm"] * e["lat"]
		if absf(dr.x) > 0.5:
			e["face"] = signf(dr.x)
		# turning takes a moment: the body narrows, flips and widens again instead of snapping round
		e["fs"] = move_toward(e.get("fs", e["face"]), e["face"], dt * 8.0)
		if kitchen and e["d"] >= totals[e["pi"]] and not e["dead"]:
			# full of cheese, it scurries off the board
			e["gone"] = true
			foes.remove_at(i)
		elif not kitchen and e["d"] >= totals[e["pi"]] and not e["dead"]:
			e["gone"] = true
			foes.remove_at(i)
			lives -= 10 if e["k"] == "boss" else 1
			shake = maxf(shake, 0.3)
			flash_t = 1.0
			_refresh()
			if lives <= 0:
				_show_end(false)
				return
		i -= 1
	if kitchen:
		hero["to"] = hero["pos"]
	hero["cd"] -= dt
	hero["atk"] = maxf(0.0, hero["atk"] - dt)
	var hv: Vector2 = hero["to"] - hero["pos"]
	hero["walk"] = hv.length() > 5.0
	if hero["walk"]:
		hero["pos"] += hv.normalized() * minf(hv.length(), 165.0 * dt)
		if absf(hv.x) > 2.0:
			hero["face"] = signf(hv.x)
	else:
		var ht: Variant = target_in(hero["pos"], 225.0 * ES)
		if ht != null:
			if absf(ht["pos"].x - hero["pos"].x) > 4.0:
				hero["face"] = signf(ht["pos"].x - hero["pos"].x)
			if hero["cd"] <= 0.0:
				hero["cd"] = 0.7
				hero["atk"] = 0.32
				shots.append({"kind": "arrow", "p": hero["pos"] + Vector2(hero["face"] * 18.0, -58), "tg": ht, "dmg": 14.0 + wave * 1.8})
	for t in towers:
		var s: Dictionary = stat(t)
		t["cd"] -= dt
		t["flash"] = maxf(0.0, t["flash"] - dt)
		t["anim"] = maxf(0.0, t["anim"] - dt)
		t["pop"] = maxf(0.0, t["pop"] - dt)
		t["born"] += dt
		if t.get("chili", 0.0) > 0.0:
			t["chili"] -= dt
			if randf() < dt * 8.0:
				fx.append({"kind": "dot", "p": spots[t["spot"]] + Vector2(randf_range(-22, 22), -50 - randf() * 30), "v": Vector2(0, -70), "t": 0.0, "life": 0.4, "col": Color("ff6a3a"), "r": randf_range(4.0, 7.0)})
		if t.get("bt", 0.0) > 0.0:
			# under construction: hammering, dust, no shooting yet
			t["bt"] -= dt
			if randf() < dt * 14.0:
				fx.append({"kind": "smoke", "p": spots[t["spot"]] + Vector2(randf_range(-30, 30), randf_range(-6, 10)), "v": Vector2(randf_range(-50, 50), randf_range(-45, -10)), "t": 0.0, "life": randf_range(0.35, 0.55), "r": randf_range(8.0, 13.0), "col": Color(0.98, 0.95, 0.86, 0.65)})
			if int((t["bt"] + dt) / 0.22) != int(t["bt"] / 0.22):
				sfx("hit%d" % (1 + randi() % 3), -13.0, 0.05)
				chips(spots[t["spot"]] + Vector2(randf_range(-20, 20), -30), Color("c9a064"), 3, 160.0)
			if t["bt"] <= 0.0:
				t.erase("bt")
				t["born"] = 0.0
				sfx("up", -8.0)
				_built_fx(t["spot"])
			continue
		if t.get("stun", 0.0) > 0.0:
			t["stun"] -= dt
			if randf() < dt * 5.0:
				fx.append({"kind": "smoke", "p": spots[t["spot"]] + Vector2(randf_range(-14, 14), -50), "v": Vector2(randf_range(-10, 10), -40), "t": 0.0, "life": 0.7, "r": randf_range(8.0, 12.0), "col": Color(0.2, 0.18, 0.18, 0.6)})
			continue
		if not kitchen and t["k"] == "fire" and randf() < dt * 7.0:
			fx.append({"kind": "dot", "p": spots[t["spot"]] + Vector2(randf_range(-10, 10), -58), "v": Vector2(randf_range(-8, 8), -55), "t": 0.0, "life": 0.5, "col": Color("ffb03a"), "r": randf_range(2.5, 5.0)})
		if t["k"] == "cat":
			continue
		var c: Vector2 = spots[t["spot"]] + Vector2(0, -24)
		var tg = target_in(c, s["range"])
		var lined_up: bool = true
		if kitchen and kturret(t["k"]) != null and tg != null:
			# the top of the tower swivels to follow its target and only fires once it points at it
			var want: float = (tg["pos"] + Vector2(0, -FOES[tg["k"]]["h"] * 0.4) - kpivot(t)).angle()
			t["ang"] = lerp_angle(kang(t), want, minf(1.0, dt * 9.0))
			lined_up = absf(angle_difference(t["ang"], want)) < 0.2
		if t["cd"] > 0.0 or t["born"] < 0.4:
			continue
		if tg == null or not lined_up:
			continue
		t["cd"] = s["rate"]
		t["side"] = 1.0 if tg["pos"].x >= spots[t["spot"]].x else -1.0
		t["flash"] = 0.12
		t["shot_t"] = time
		t["anim"] = 0.45 if kitchen else 0.26
		var top: Vector2 = spots[t["spot"]] + Vector2(0, -92 * ES)
		if kitchen:
			top = kmuzzle(t)
		if kitchen and t["k"] == "fire":
			# a jet of flame from the nozzle to the rat, not a ball that flies on its own
			var aim2: Vector2 = tg["pos"] + Vector2(0, -FOES[tg["k"]]["h"] * 0.45)
			var jd: Vector2 = aim2 - top
			var jl: float = maxf(1.0, jd.length())
			for fi in 6:
				var jv: Vector2 = (jd / jl).rotated(randf_range(-0.13, 0.13)) * (jl / 0.3) * randf_range(0.8, 1.05)
				fx.append({"kind": "flame", "p": top, "v": jv, "t": -0.035 * fi, "life": 0.32, "r": randf_range(11.0, 16.0), "free": true})
			tg["burn_t"] = 2.0
			hurt(tg, s["dmg"], true)
			sfx("fire", -15.0, 0.45)
		elif kitchen and t["k"] == "spike":
			shots.append({"kind": "arrow", "p": top, "tg": tg, "dmg": s["dmg"], "pep": true})
			sfx("shot", -9.0)
			fx.append({"kind": "ring", "p": top, "t": 0.0, "life": 0.12, "r": 20.0, "col": Color("fff1c9")})
			for si2 in 4:
				fx.append({"kind": "dot", "p": top, "v": Vector2(randf_range(-40, 40), randf_range(-70, -20)), "t": 0.0, "life": randf_range(0.4, 0.7), "col": Color(0.85, 0.82, 0.78, 0.7), "r": randf_range(5.0, 9.0)})
		elif kitchen and t["k"] == "chain":
			land({"k": "chain", "to": spots[t["spot"]], "dmg": s["dmg"], "lvl": t["lvl"], "tg": tg})
			sfx("steam", -10.0, 0.2)
			for si3 in 6:
				fx.append({"kind": "dot", "p": top, "v": Vector2(randf_range(-30, 30), randf_range(-150, -80)), "t": 0.0, "life": randf_range(0.5, 0.9), "col": Color(1, 1, 1, 0.8), "r": randf_range(6.0, 11.0)})
		elif kitchen and t["k"] == "rock":
			var kdur: float = clampf(top.distance_to(tg["pos"]) / 240.0, 0.75, 1.15)
			var klead: Vector2 = pos_at(tg["pi"], tg["d"] + FOES[tg["k"]]["sp"] * tg["spv"] * SPD * (1.0 - tg["slow_f"] if tg["slow_t"] > 0.0 else 1.0) * kdur)
			sfx("spring", -8.0)
			shots.append({"kind": "lob", "k": "rock", "from": top, "to": klead, "p": 0.0, "dur": kdur, "dmg": s["dmg"], "tg": tg, "lvl": t["lvl"], "rot": randf() * TAU, "cb_fire": has_cb(t, "麻辣蒸汽"), "cb_sneeze": has_cb(t, "胡椒肉丸")})
		elif t["k"] == "fire":
			shots.append({"kind": "fire", "p": top + Vector2(0, 30 if not kitchen else 0), "tg": tg, "dmg": s["dmg"]})
		else:
			var lead: Vector2 = pos_at(tg["pi"], tg["d"] + FOES[tg["k"]]["sp"] * (1.0 - tg["slow_f"] if tg["slow_t"] > 0.0 else 1.0) * 0.45)
			var dist: float = top.distance_to(lead)
			shots.append({"kind": "lob", "k": t["k"], "from": top, "to": lead, "p": 0.0, "dur": clampf(dist / 430.0, 0.3, 0.6), "dmg": s["dmg"], "tg": tg, "lvl": t["lvl"], "rot": randf() * TAU, "cb_fire": has_cb(t, "麻辣蒸汽"), "cb_sneeze": has_cb(t, "胡椒肉丸")})
			puff(top, Color("e9dcc0"), 5)
	i = shots.size() - 1
	while i >= 0:
		var b: Dictionary = shots[i]
		if b["kind"] == "fire" or b["kind"] == "arrow":
			var tgt: Dictionary = b["tg"]
			if tgt["dead"]:
				shots.remove_at(i)
			else:
				var aim: Vector2 = tgt["pos"] + Vector2(0, -FOES[tgt["k"]]["h"] * 0.45)
				var dv: Vector2 = aim - b["p"]
				var st: float = 640.0 * dt
				b["dir"] = dv.normalized()
				if b["kind"] == "arrow":
					st = 900.0 * dt
				else:
					fx.append({"kind": "dot", "p": b["p"] + Vector2(randf_range(-3, 3), randf_range(-3, 3)), "v": Vector2.ZERO, "t": 0.0, "life": 0.22, "col": Color("ff9a2a"), "r": 6.0})
				if dv.length() <= st + 6.0:
					if b["kind"] == "fire":
						tgt["burn_t"] = 2.0
					hurt(tgt, b["dmg"], true, 3.0 if b["kind"] == "arrow" else 0.0)
					if b["kind"] == "fire":
						puff(aim, Color("ffb347"), 6)
						fx.append({"kind": "ring", "p": aim, "t": 0.0, "life": 0.2, "r": 22.0, "col": Color("ffd98a")})
					elif b.has("pep"):
						fx.append({"kind": "flash", "p": aim, "t": 0.0, "life": 0.08, "r": 18.0})
						for ci in 3:
							fx.append({"kind": "cloud", "p": aim, "v": Vector2(randf_range(-70, 70), randf_range(-80, -10)), "t": 0.0, "life": randf_range(0.3, 0.45), "r": randf_range(9.0, 14.0), "col": Color("cfc6b8")})
						chips(aim, Color("4a3a30"), 5, 190.0)
					else:
						puff(aim, Color("ffffff"), 4)
					shots.remove_at(i)
				else:
					b["p"] += dv.normalized() * st
		else:
			b["p"] += dt / b["dur"]
			if b["kind"] == "cannon":
				var cp: float = clampf(b["p"], 0.0, 1.0)
				fx.append({"kind": "dot", "p": b["from"].lerp(b["to"], cp) - Vector2(0, sin(cp * PI) * 300.0), "v": Vector2(randf_range(-20, 20), randf_range(-20, 20)), "t": 0.0, "life": 0.5, "col": Color("d8d2c6"), "r": randf_range(6.0, 12.0)})
			if b["p"] >= 1.0:
				if b["kind"] == "cannon":
					cannon_land(b["to"])
				else:
					land(b)
				shots.remove_at(i)
		i -= 1
	i = fx.size() - 1
	while i >= 0:
		var x: Dictionary = fx[i]
		x["t"] += dt
		if x["t"] > x["life"]:
			fx.remove_at(i)
		elif (x["kind"] == "dot" or x["kind"] == "star" or x["kind"] == "chip" or x["kind"] == "cloud" or x["kind"] == "flame" or x["kind"] == "smoke") and x["t"] > 0.0:
			x["p"] += x["v"] * dt
			if x["kind"] == "chip":
				x["v"].y += 620.0 * dt
			elif not x.has("free"):
				x["v"] *= 0.92
		i -= 1
	i = texts.size() - 1
	while i >= 0:
		texts[i]["t"] += dt
		if texts[i]["t"] > 0.7:
			texts.remove_at(i)
		i -= 1
	i = decals.size() - 1
	while i >= 0:
		decals[i]["t"] += dt
		if decals[i]["t"] > decals[i]["life"]:
			decals.remove_at(i)
		i -= 1
	shake = maxf(0.0, shake - dt * 1.5)
	if state == "wave" and queue.is_empty() and foes.is_empty():
		gold += 20 + wave * 4
		if kitchen and not order.is_empty() and not order["done"] and order["k"] == "clean" and lives >= order["lives"]:
			order_done()
		elif kitchen and not order.is_empty() and not order["done"]:
			order["fail"] = true
			order["t"] = 0.0
		if sim:
			var mx: int = 0
			for t9 in towers:
				if t9["lvl"] >= 3:
					mx += 1
			print("SIM wave=%d lives=%d gold=%d towers=%d/%d maxed=%d" % [wave, lives, int(gold), towers.size(), spots.size(), mx])
		if wave >= 10:
			_show_end(true)
		else:
			state = "perk"
			_refresh()
			_show_perks()
			perk_wait = 0.0


func chips(at: Vector2, col: Color, n: int, power: float) -> void:
	for i in n:
		var a: float = randf_range(-PI, 0.0)
		fx.append({"kind": "chip", "p": at, "v": Vector2(cos(a), sin(a)) * randf_range(0.4, 1.0) * power, "t": 0.0, "life": randf_range(0.35, 0.7), "col": col, "r": randf_range(3.0, 6.5)})


func land(b: Dictionary) -> void:
	var at: Vector2 = b["to"]
	var d: Dictionary = TOWERS[b["k"]]
	if b["k"] == "spike":
		var tg: Dictionary = b["tg"]
		if not tg["dead"] and tg["pos"].distance_to(at) < 80.0:
			hurt(tg, b["dmg"], true, 12.0)
		else:
			var alt = target_in(at, 52.0)
			if alt != null:
				hurt(alt, b["dmg"], true, 12.0)
		fx.append({"kind": "seq", "p": at, "t": 0.0, "life": 0.3, "ids": [41, 42, 43, 44], "size": 120.0})
		fx.append({"kind": "ring", "p": at, "t": 0.0, "life": 0.25, "r": 46.0, "col": Color("ffffff")})
		chips(at, Color("8d949c"), 9, 260.0)
		decals.append({"p": at, "r": 26.0, "t": 0.0, "life": 3.0})
		if randf() < 0.6:
			texts.append({"p": at + Vector2(randf_range(-20, 20), -50), "s": "砰!", "t": 0.0, "col": Color("ffffff"), "sz": 40, "rot": randf_range(-0.3, 0.3)})
		shake = maxf(shake, 0.06)
		return
	var sr: float = d["splash"] * (1.0 + 0.12 * (b["lvl"] - 1)) * ES
	if b["k"] == "rock":
		sr *= M["splash"]
	for e in foes:
		if not e["dead"] and e["pos"].distance_to(at) <= sr:
			hurt(e, b["dmg"], true, 7.0 if b["k"] == "rock" else 0.0)
			if b["k"] == "chain" and b.get("cb_fire", false):
				e["burn_t"] = maxf(e["burn_t"], 3.0)
			if b["k"] == "rock" and b.get("cb_sneeze", false) and e["k"] != "boss":
				e["slow_t"] = maxf(e["slow_t"], 0.9)
				e["slow_f"] = maxf(e["slow_f"], 0.9)
			if b["k"] == "chain":
				e["slow_t"] = 1.8 + M["slow_t"] + 0.3 * (b["lvl"] - 1)
				e["slow_f"] = minf(0.78, 0.42 + M["slow"] + 0.06 * (b["lvl"] - 1))
	if b["k"] == "rock" and kitchen:
		boom(at, sr * 0.8)
		if randf() < 0.5:
			texts.append({"p": at + Vector2(randf_range(-20, 20), -60), "s": "轰!", "t": 0.0, "col": Color("ffe04a"), "sz": 44, "rot": randf_range(-0.3, 0.3)})
		shake = maxf(shake, 0.1)
	elif b["k"] == "rock":
		fx.append({"kind": "seq", "p": at + Vector2(0, -14), "t": 0.0, "life": 0.42, "ids": [54, 55, 56, 57, 58], "size": sr * 2.5})
		fx.append({"kind": "ring", "p": at, "t": 0.0, "life": 0.3, "r": sr * 1.15, "col": Color("fff1c9")})
		chips(at, Color("8a5a36"), 12, 300.0)
		chips(at, Color("d9b074"), 6, 220.0)
		decals.append({"p": at, "r": sr * 0.7, "t": 0.0, "life": 4.0})
		texts.append({"p": at + Vector2(randf_range(-20, 20), -50), "s": "轰!", "t": 0.0, "col": Color("ffe04a"), "sz": 46, "rot": randf_range(-0.3, 0.3)})
		shake = maxf(shake, 0.1)
	elif kitchen:
		fx.append({"kind": "ring", "p": at, "t": 0.0, "life": 0.7, "r": sr, "col": Color(1, 1, 1, 0.7)})
		for i in 14:
			var sa: float = randf() * TAU
			fx.append({"kind": "dot", "p": at + Vector2(0, -60) + Vector2(cos(sa), sin(sa) * 0.6) * 20.0, "v": Vector2(cos(sa), sin(sa) * 0.6) * randf_range(120.0, 260.0), "t": 0.0, "life": randf_range(0.5, 0.9), "col": Color(1, 1, 1, 0.75), "r": randf_range(8.0, 15.0)})
	else:
		fx.append({"kind": "ring", "p": at, "t": 0.0, "life": 0.45, "r": sr, "col": Color("9fd8ff")})
		fx.append({"kind": "ring", "p": at, "t": -0.08, "life": 0.45, "r": sr * 0.7, "col": Color("e3f4ff")})
		fx.append({"kind": "seq", "p": at, "t": 0.0, "life": 0.35, "ids": [59, 60, 61], "size": sr * 2.0})
		chips(at, Color("cfe9ff"), 10, 240.0)
		shake = maxf(shake, 0.05)


# ---------- demo driver (preview renders) ----------
func _demo(dt: float) -> void:
	demo_t += dt
	if walktest:
		# walk check reel: no towers, no chef, just grunts on the road
		gold = 0
		hero_down = 99.0
		if state == "build" and frame > 30:
			start_wave()
		return
	build_t = build_t + dt if state == "build" else 0.0
	if kitchen and not sim and state == "build" and build_t > 1.2 and offer_pick < 0 and not offers.is_empty():
		offer_pick = 0
		offer_open = false
	if state == "perk":
		perk_wait += dt
		if perk_wait > (0.05 if sim else 1.6):
			pick_perk(0)
		return
	if state == "over":
		return
	if demo_t > (0.05 if sim else (0.7 if kitchen else 0.25)):
		demo_t = 0.0
		var prio: Array = demo_prio
		var acted: bool = false
		for s in prio:
			if tower_at(s) == null:
				var k: String = ORDER[ai_i % ORDER.size()]
				if kitchen and not sim and gold >= cost_of(k, 0) and sel != s:
					sel = s
				elif kitchen and not sim and gold >= cost_of(k, 0) and ring_pick != k:
					ring_pick = k
				elif build(s, k):
					ai_i += 1
					sel = -1
				else:
					sel = -1
				acted = true
				break
		if towers.size() >= 5 and (not acted or not kitchen) and sim_strat != "fill":
			for t in towers:
				if t["lvl"] < 3 and gold >= cost_of(t["k"], t["lvl"]) + 60:
					if kitchen and not sim and sel != t["spot"]:
						sel = t["spot"]
					elif kitchen and not sim and ring_pick != "up":
						ring_pick = "up"
					else:
						upgrade(t)
						sel = -1
					break
		_refresh()
	if state == "wave" and frame % 150 == 0:
		var hl: Variant = null
		for e in foes:
			if not e["dead"] and e["d"] > 400.0 and (hl == null or totals[e["pi"]] - e["d"] < totals[hl["pi"]] - hl["d"]):
				hl = e
		if hl != null:
			hero["to"] = pos_at(hl["pi"], hl["d"] + 260.0) + Vector2(70, 80)
	if kitchen and not sim and state == "wave" and hand.size() >= 3:
		var ld: Variant = chef_lead()
		if frame == 500 and level == 2:
			card_use(0, Vector2.ZERO)
		elif frame == 500 and towers.size() > 0:
			for t8 in towers:
				if t8["k"] != "cat":
					card_use(0, spots[t8["spot"]] + Vector2(0, -30))
					break
		if frame == 590 and ld != null:
			card_use(1, pos_at(ld["pi"], maxf(60.0, minf(ld["d"], totals[ld["pi"]] - 520.0))))
		if frame == 700 and ld != null:
			card_use(2, pos_at(ld["pi"], maxf(60.0, minf(ld["d"], totals[ld["pi"]] - 520.0))))
	if kitchen and not sim and state == "wave" and (frame == 540 or frame == 900):
		var hl: Variant = chef_lead()
		if hl != null:
			hero_goal = pos_at(hl["pi"], minf(totals[hl["pi"]] - 40.0, hl["d"] + 120.0))
			chef_spot = -1
			chef_at = -1
	if kitchen and not sim and state == "wave" and frame == 640:
		# proof shot: a tough rat is put on the road right beside the hero
		var bp7: Array = [0, 0.0]
		var bm7: float = 1e9
		for pi7 in paths.size():
			var d7: float = 0.0
			while d7 < totals[pi7]:
				var q7: float = pos_at(pi7, d7).distance_to(chef_pos)
				if q7 < bm7:
					bm7 = q7
					bp7 = [pi7, d7]
				d7 += 12.0
		for e7 in foes:
			if not e7["dead"] and e7.get("blk") == null and K_FOES[e7["k"]][0] != "r2":
				e7["pi"] = bp7[0]
				e7["d"] = maxf(0.0, bp7[1] - 60.0)
				e7["hp"] = e7["max"] * 8.0
				e7["max"] = e7["hp"]
				break
	if kitchen and not sim and (frame == 430):
		var seen9: int = 0
		for t9 in towers:
			if t9["k"] != "cat":
				seen9 += 1
				if frame == 430 and seen9 == 1:
					chef_spot = t9["spot"]
					chef_at = -1
	if kitchen and not sim and state == "wave" and chef_cd <= 0.0 and frame > 520 and foes.size() > 6:
		chef_skill()
	if state == "wave" and cannon_cd <= 0.0:
		var lead: Variant = null
		for e in foes:
			if not e["dead"] and e["d"] > 1300.0 and (lead == null or totals[e["pi"]] - e["d"] < totals[lead["pi"]] - lead["d"]):
				lead = e
		if lead != null:
			fire_cannon(pos_at(lead["pi"], lead["d"] + 60.0))
	if state == "build" and (towers.size() >= mini((99 if sim else 6) if kitchen else 10, spots.size()) or gold < 60 or (sim and build_t > 3.0) or (challenge and build_t > 7.0)):
		start_wave()


func _process(dt: float) -> void:
	frame += 1
	if sel != ring_sel:
		ring_sel = sel
		ring_t = 0.0
		ring_pick = ""
	ring_t += dt
	if kitchen and order_ui != null:
		if state == "build" and offers.is_empty() and modal != null and not modal.visible:
			order_offers()
		offer_t += dt
		if not order.is_empty():
			order["t"] += dt
		order_ui.visible = modal == null or not modal.visible
		order_ui.queue_redraw()
	if kitchen and absf(gold_show - gold) > 0.5:
		if gold > gold_show:
			gold_pulse = 0.25
		gold_show = move_toward(gold_show, gold, maxf(40.0, absf(gold - gold_show) * 6.0) * dt)
		lbl_gold.text = "%d" % int(round(gold_show))
	if kitchen:
		gold_pulse = maxf(0.0, gold_pulse - dt)
		lbl_gold.pivot_offset = lbl_gold.size * 0.5
		lbl_gold.scale = Vector2.ONE * (1.0 + 0.25 * sin(gold_pulse / 0.25 * PI))
	if demo:
		_demo(dt)
	if state == "wave" or state == "build":
		for n in speed:
			step(dt)
	else:
		time += dt
	if demo:
		# scripted camera: overview, then a slow push-in on the junction, then follow the gate road
		var ft: float = frame / 30.0
		var zmin: float = maxf(VW / MW, VH / MH)
		if ft < 3.0:
			zoom = zmin
			cam = Vector2(0, 0)
		else:
			# follow the thick of the fight
			var sum := Vector2.ZERO
			var cnt: float = 0.0
			for e in foes:
				if not e["dead"] and e["d"] > 250.0:
					var wgt: float = 1.0 + e["d"] / 600.0
					sum += e["pos"] * wgt
					cnt += wgt
			var focus: Vector2 = Vector2(960, 480) if kitchen else Vector2(1500, 700)
			if cnt > 0.0:
				focus = sum / cnt
			zoom = lerpf(zoom, 0.78 if kitchen else 0.82, minf(1.0, dt * 1.2))
			if kitchen and frame > 640:
				focus = cheese_pos() + Vector2(-240, -150)
			if walktest:
				# stay close on the leading rat so the footwork can be judged
				zoom = lerpf(zoom, 1.25, minf(1.0, dt * 2.5))
				var ld9: Variant = null
				for e in foes:
					if not e["dead"] and (ld9 == null or e["d"] > ld9["d"]):
						ld9 = e
				focus = ld9["pos"] if ld9 != null else Vector2(300, 300)
			cam = cam.lerp(focus - Vector2(VW, VH) * 0.5 / zoom, minf(1.0, dt * 1.6))
	flash_t = maxf(0.0, flash_t - dt * 2.4)
	flash_rect.color.a = flash_t * 0.32
	if banner_t > 0.0:
		banner_t -= dt
		var bu: float = 1.0 - banner_t / 2.2
		banner.modulate.a = clampf(minf(bu * 6.0, (1.0 - bu) * 4.0), 0.0, 1.0)
		banner.position.x = (1.0 - smoothstep(0.0, 0.2, bu)) * -120.0 + smoothstep(0.75, 1.0, bu) * 120.0
	else:
		banner.modulate.a = 0.0
	clamp_cam()
	queue_redraw()
	if demo and not sim:
		var mark: int = [80, 520, 900].find(frame)
		if mark >= 0:
			_save("shot_%d.png" % (mark + 1))
		# interface check shots near the end of the demo reel
		if kitchen and frame == 1100:
			_show_perks()
		if kitchen and frame == 1130:
			_save("shot_ui_perk.png")
		if kitchen and (frame == 330 or frame == 450) and cats.size() > 0:
			# put a tough rat right in front of a cat squad so the reel shows a real fight
			var cpost: Vector2 = cats[0 if frame == 330 else cats.size() - 1]["post"]
			var bpi: int = 0
			var bd9: float = 0.0
			var best9: float = 1e9
			for pi9 in paths.size():
				var d9: float = 0.0
				while d9 < totals[pi9]:
					var dd9: float = pos_at(pi9, d9).distance_to(cpost)
					if dd9 < best9:
						best9 = dd9
						bpi = pi9
						bd9 = d9
					d9 += 12.0
			var pick9: Variant = null
			for e9 in foes:
				if not e9["dead"] and e9.get("blk") == null and K_FOES[e9["k"]][0] != "r2":
					if pick9 == null or (frame == 450 and e9["k"] == "ghoul" and pick9["k"] != "ghoul"):
						pick9 = e9
			for e9 in ([pick9] if pick9 != null else []):
				if true:
					e9["pi"] = bpi
					e9["d"] = maxf(0.0, bd9 - 70.0)
					e9["hp"] = e9["max"] * 12.0
					e9["max"] = e9["hp"]
					break
		if kitchen and level == 2 and frame == 600:
			# a bomber is dropped next to a gadget with almost no health, to show the soot knock-out
			for t7 in towers:
				if t7["k"] == "cat" or t7.has("bt"):
					continue
				var tp7: Vector2 = spots[t7["spot"]]
				var b7: Array = [0, 0.0]
				var m7: float = 1e9
				for pi7 in paths.size():
					var d7: float = 0.0
					while d7 < totals[pi7]:
						var q7: float = pos_at(pi7, d7).distance_to(tp7)
						if q7 < m7:
							m7 = q7
							b7 = [pi7, d7]
						d7 += 12.0
				for e7 in foes:
					if not e7["dead"] and e7["k"] == "ghoul":
						e7["pi"] = b7[0]
						e7["d"] = b7[1]
						e7["hp"] = 1.0
						e7["blk"] = null
						break
				break
		if kitchen and (frame == 560 or frame == 640 or frame == 720 or frame == 800):
			var lead2: Variant = null
			for e2 in foes:
				if not e2["dead"] and (lead2 == null or e2["d"] > lead2["d"]):
					lead2 = e2
			if lead2 != null:
				lead2["d"] = totals[lead2["pi"]] - 520.0
				lead2["hp"] = lead2["max"] * 14.0
				lead2["max"] = lead2["hp"]
		if kitchen and frame == 1140:
			modal.visible = false
			for si9 in spots.size():
				if tower_at(si9) == null:
					sel = si9
					break
			_refresh()
		if kitchen and frame == 1155:
			ring_pick = "spike"
		if kitchen and frame == 1160 and level == 1:
			_show_crate()
		if kitchen and frame == 1176 and level == 1:
			_save("shot_ui_crate.png")
		if kitchen and frame == 1182 and level == 1:
			_show_intro()
		if kitchen and frame == 1198 and level == 1:
			_save("shot_ui_intro.png")
		if kitchen and frame == 1215 and level == 1:
			save["best"] = {"1": 3}
			_show_shop()
		if kitchen and frame == 1245 and level == 1:
			_save("shot_ui_shop.png")
		if kitchen and frame == 1170:
			_save("shot_ui_build.png")
		if kitchen and frame == 1176:
			sel = towers[0]["spot"]
			_refresh()
		if kitchen and frame % 150 == 0:
			print("DEMO f=%d ghosts=%d run_t=%.1f score=%d st=%s foes=%d hero_hits=%d falls=%d hp=%d pos=%s order=%s %s/%s done=%s orders_ok=%d views=%s" % [frame, ghosts.size(), run_t, score_now(), state, foes.size(), hero_hits, hero_falls, int(hero_hp), str(chef_pos.round()), str(order.get("k", "-")), str(order.get("got", 0)), str(order.get("n", 0)), str(order.get("done", false)), orders_ok, str([foes.filter(func(x): return x.get("view", "s") == "s").size(), foes.filter(func(x): return x.get("view", "s") == "f").size(), foes.filter(func(x): return x.get("view", "s") == "b").size()])])
		if kitchen and frame == 1200:
			_save("shot_ui_tower.png")
		if state == "perk" and not perk_shot and perk_wait > 0.8:
			perk_shot = true
			_save("shot_perk.png")


func _save(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir + "/" + name)


# ---------- drawing ----------
func ell(p: Vector2, rx: float, ry: float, col: Color) -> void:
	draw_set_transform(_off + p, 0.0, Vector2(1.0, ry / rx))
	draw_circle(Vector2.ZERO, rx, col)
	draw_set_transform(_off, 0.0, Vector2.ONE)


func strip(pts: Array, width: float, col: Color) -> void:
	draw_polyline(PackedVector2Array(pts), col, width, true)
	for i in range(1, pts.size() - 1):
		draw_circle(pts[i], width * 0.5, col)


func road(width: float, col: Color) -> void:
	for wp in paths:
		draw_polyline(PackedVector2Array(wp), col, width, true)


func outlined(pts: Array, fill: Color, ol: Color) -> void:
	var c := Vector2.ZERO
	for q in pts:
		c += q
	c /= pts.size()
	var big: Array = []
	for q in pts:
		big.append(q + (q - c).normalized() * 4.0)
	draw_colored_polygon(PackedVector2Array(big), ol)
	draw_colored_polygon(PackedVector2Array(pts), fill)


func prop(q: Vector2, kind: int, z: float) -> void:
	var ol := Color("3a2a16")
	match kind:
		0:  # tent
			ell(q + Vector2(6, 6) * z, 56 * z, 14 * z, Color(0, 0, 0, 0.2))
			outlined([q + Vector2(-50, 0) * z, q + Vector2(0, -78) * z, q + Vector2(50, 0) * z], Color("e9e2cc"), ol)
			draw_colored_polygon(PackedVector2Array([q + Vector2(-50, 0) * z, q + Vector2(0, -78) * z, q + Vector2(-18, 0) * z]), Color("3f6fb0"))
			draw_colored_polygon(PackedVector2Array([q + Vector2(22, 0) * z, q + Vector2(0, -78) * z, q + Vector2(50, 0) * z]), Color("c9c2ac"))
			draw_colored_polygon(PackedVector2Array([q + Vector2(-12, 0) * z, q + Vector2(0, -40) * z, q + Vector2(12, 0) * z]), Color("2b2018"))
			draw_line(q + Vector2(0, -78) * z, q + Vector2(0, -98) * z, ol, 4.0)
			draw_colored_polygon(PackedVector2Array([q + Vector2(2, -98) * z, q + Vector2(24, -90) * z, q + Vector2(2, -82) * z]), Color("d9483b"))
		1:  # barrels
			for o in [Vector2(-16, 0), Vector2(16, -4)]:
				var b: Vector2 = q + o * z
				ell(b + Vector2(3, 4) * z, 17 * z, 6 * z, Color(0, 0, 0, 0.2))
				draw_rect(Rect2(b.x - 15 * z, b.y - 36 * z, 30 * z, 38 * z), ol)
				draw_rect(Rect2(b.x - 12 * z, b.y - 33 * z, 24 * z, 32 * z), Color("9a6233"))
				draw_rect(Rect2(b.x - 12 * z, b.y - 33 * z, 9 * z, 32 * z), Color("b47a44"))
				draw_rect(Rect2(b.x - 13 * z, b.y - 27 * z, 26 * z, 4 * z), Color("5a5f66"))
				draw_rect(Rect2(b.x - 13 * z, b.y - 11 * z, 26 * z, 4 * z), Color("5a5f66"))
		2:  # log pile
			ell(q + Vector2(4, 6) * z, 44 * z, 10 * z, Color(0, 0, 0, 0.2))
			for o in [Vector2(-20, 0), Vector2(8, 0), Vector2(-6, -18)]:
				var c: Vector2 = q + o * z
				draw_rect(Rect2(c.x - 2 * z, c.y - 24 * z, 40 * z, 24 * z), ol)
				draw_rect(Rect2(c.x, c.y - 21 * z, 35 * z, 18 * z), Color("8a5a36"))
				draw_circle(c + Vector2(0, -12) * z, 13 * z, ol)
				draw_circle(c + Vector2(0, -12) * z, 10 * z, Color("e2bf8a"))
				draw_circle(c + Vector2(0, -12) * z, 4 * z, Color("c79a5f"))
		3:  # signpost
			ell(q + Vector2(2, 3) * z, 14 * z, 5 * z, Color(0, 0, 0, 0.2))
			draw_rect(Rect2(q.x - 5 * z, q.y - 52 * z, 10 * z, 54 * z), ol)
			draw_rect(Rect2(q.x - 2.5 * z, q.y - 50 * z, 5 * z, 50 * z), Color("8a5a36"))
			outlined([q + Vector2(-24, -58) * z, q + Vector2(20, -58) * z, q + Vector2(30, -46) * z, q + Vector2(20, -34) * z, q + Vector2(-24, -34) * z], Color("e2bf8a"), ol)
		4:  # fence
			for i in 4:
				var fx2: float = q.x + (-45 + i * 30) * z
				draw_rect(Rect2(fx2 - 5 * z, q.y - 34 * z, 10 * z, 36 * z), ol)
				draw_rect(Rect2(fx2 - 2.5 * z, q.y - 31 * z, 5 * z, 31 * z), Color("b47a44"))
			for ry in [-24.0, -11.0]:
				draw_line(q + Vector2(-50, ry) * z, q + Vector2(50, ry) * z, ol, 9.0 * z)
				draw_line(q + Vector2(-48, ry) * z, q + Vector2(48, ry) * z, Color("c98f52"), 4.5 * z)
		5:  # hay
			ell(q + Vector2(4, 6) * z, 40 * z, 10 * z, Color(0, 0, 0, 0.2))
			for o in [Vector2(-16, 0), Vector2(18, 2), Vector2(0, -16)]:
				draw_circle(q + (o + Vector2(0, -14)) * z, 25 * z, ol)
			for o in [Vector2(-16, 0), Vector2(18, 2), Vector2(0, -16)]:
				draw_circle(q + (o + Vector2(0, -14)) * z, 21.5 * z, Color("e3b947"))
				draw_circle(q + (o + Vector2(-6, -21)) * z, 9 * z, Color("f2d36a"))
		6:  # stump
			ell(q + Vector2(3, 3) * z, 24 * z, 8 * z, Color(0, 0, 0, 0.2))
			draw_rect(Rect2(q.x - 19 * z, q.y - 22 * z, 38 * z, 24 * z), ol)
			draw_rect(Rect2(q.x - 16 * z, q.y - 20 * z, 32 * z, 20 * z), Color("7a4f2a"))
			ell(q + Vector2(0, -21) * z, 19 * z, 9 * z, ol)
			ell(q + Vector2(0, -21) * z, 16 * z, 7 * z, Color("e2bf8a"))
			ell(q + Vector2(0, -21) * z, 8 * z, 3.5 * z, Color("c79a5f"))
		_:  # boulder from the art pack
			ell(q + Vector2(0, 20 * z), 34 * z, 10 * z, Color(0, 0, 0, 0.2))
			centered(tw(50 if int(q.x) % 2 == 0 else 45), q + Vector2(0, -10) * z, 70.0 * z)


func tree(q: Vector2, r: float, tone: int) -> void:
	var base: Color = [Color("4f9a3a"), Color("458f34"), Color("58a540")][tone]
	draw_circle(q + Vector2(0, 3), r + 3.5, Color("2a5320"))
	draw_circle(q, r, base)
	draw_circle(q + Vector2(r * 0.12, r * 0.3), r * 0.66, base.darkened(0.16))
	draw_circle(q + Vector2(-r * 0.32, -r * 0.28), r * 0.56, base.lightened(0.16))
	draw_circle(q + Vector2(r * 0.34, -r * 0.34), r * 0.38, base.lightened(0.1))
	draw_circle(q + Vector2(-r * 0.4, -r * 0.44), r * 0.2, base.lightened(0.34))


func house(q: Vector2, z: float, kind: int) -> void:
	var ink := Color("2b1a0e")
	var wall: Color = [Color("f1e3c2"), Color("e8d2a6"), Color("f4ead6")][kind]
	var roof: Color = [Color("c9553c"), Color("3f7fb8"), Color("8a5a36")][kind]
	ell(q + Vector2(6, 6) * z, 62 * z, 16 * z, Color(0, 0, 0, 0.2))
	draw_rect(Rect2(q.x - 46 * z, q.y - 58 * z, 92 * z, 62 * z), ink)
	draw_rect(Rect2(q.x - 41 * z, q.y - 53 * z, 82 * z, 52 * z), wall)
	draw_rect(Rect2(q.x - 41 * z, q.y - 14 * z, 82 * z, 13 * z), wall.darkened(0.12))
	draw_colored_polygon(PackedVector2Array([q + Vector2(-58, -52) * z, q + Vector2(0, -108) * z, q + Vector2(58, -52) * z]), ink)
	draw_colored_polygon(PackedVector2Array([q + Vector2(-48, -56) * z, q + Vector2(0, -100) * z, q + Vector2(48, -56) * z]), roof)
	draw_colored_polygon(PackedVector2Array([q + Vector2(-48, -56) * z, q + Vector2(0, -100) * z, q + Vector2(0, -56) * z]), roof.lightened(0.14))
	draw_rect(Rect2(q.x - 10 * z, q.y - 34 * z, 20 * z, 34 * z), ink)
	draw_rect(Rect2(q.x - 6 * z, q.y - 30 * z, 12 * z, 29 * z), Color("7a4f2a"))
	for wx in [-30.0, 22.0]:
		draw_rect(Rect2(q.x + (wx - 2) * z, q.y - 44 * z, 16 * z, 16 * z), ink)
		draw_rect(Rect2(q.x + (wx + 1) * z, q.y - 41 * z, 10 * z, 10 * z), Color("a9dcf2"))
	draw_rect(Rect2(q.x + 22 * z, q.y - 104 * z, 16 * z, 30 * z), ink)
	draw_rect(Rect2(q.x + 25 * z, q.y - 101 * z, 10 * z, 26 * z), Color("9a8f86"))


func castle(gp: Vector2) -> void:
	var ink := Color("2b1a0e")
	var st := Color("a9aeb5")
	var st2 := Color("8d9299")
	ell(gp + Vector2(100, 150), 150, 34, Color(0, 0, 0, 0.22))
	# wall
	draw_rect(Rect2(gp.x - 6, gp.y - 170, 62, 340), ink)
	draw_rect(Rect2(gp.x, gp.y - 164, 50, 328), st)
	for j in 9:
		draw_line(Vector2(gp.x, gp.y - 130 + j * 36), Vector2(gp.x + 50, gp.y - 130 + j * 36), st2, 3.0)
	# gate house
	draw_rect(Rect2(gp.x - 28, gp.y - 96, 150, 176), ink)
	draw_rect(Rect2(gp.x - 22, gp.y - 90, 138, 164), st)
	for gx in 4:
		draw_rect(Rect2(gp.x - 28 + gx * 40, gp.y - 122, 30, 30), ink)
		draw_rect(Rect2(gp.x - 23 + gx * 40, gp.y - 117, 20, 26), st)
	draw_rect(Rect2(gp.x - 26, gp.y - 46, 62, 92), ink)
	draw_rect(Rect2(gp.x - 20, gp.y - 40, 50, 86), Color("5b3a21"))
	draw_circle(Vector2(gp.x + 5, gp.y - 40), 31, ink)
	draw_circle(Vector2(gp.x + 5, gp.y - 40), 25, Color("5b3a21"))
	for k in 3:
		draw_line(Vector2(gp.x - 10 + k * 15, gp.y - 60), Vector2(gp.x - 10 + k * 15, gp.y + 44), Color("3a2414"), 3.0)
	# towers with roofs and flags
	for ty in [-190.0, 190.0]:
		var c: Vector2 = Vector2(gp.x + 26, gp.y + ty)
		draw_rect(Rect2(c.x - 46, c.y - 70, 92, 130), ink)
		draw_rect(Rect2(c.x - 40, c.y - 64, 80, 118), st)
		draw_rect(Rect2(c.x - 40, c.y + 20, 80, 34), st2)
		draw_colored_polygon(PackedVector2Array([c + Vector2(-58, -64), c + Vector2(0, -150), c + Vector2(58, -64)]), ink)
		draw_colored_polygon(PackedVector2Array([c + Vector2(-48, -68), c + Vector2(0, -140), c + Vector2(48, -68)]), Color("c9553c"))
		draw_colored_polygon(PackedVector2Array([c + Vector2(-48, -68), c + Vector2(0, -140), c + Vector2(0, -68)]), Color("de6a4c"))
		draw_line(c + Vector2(0, -140), c + Vector2(0, -186), ink, 5.0)
		var wv: float = sin(time * 4.0 + ty) * 5.0
		draw_colored_polygon(PackedVector2Array([c + Vector2(2, -186), c + Vector2(40, -176 + wv), c + Vector2(2, -164)]), Color("ffd76a"))
		draw_rect(Rect2(c.x - 9, c.y - 30, 18, 30), ink)
		draw_rect(Rect2(c.x - 5, c.y - 26, 10, 22), Color("3a2414"))


func sprite(t, foot: Vector2, h: float, flip: bool = false, mod: Color = Color.WHITE) -> void:
	if t == null:
		return
	var w: float = h * t.get_width() / float(t.get_height())
	if flip:
		draw_texture_rect(t, Rect2(foot.x + w * 0.5, foot.y - h, -w, h), false, mod)
	else:
		draw_texture_rect(t, Rect2(foot.x - w * 0.5, foot.y - h, w, h), false, mod)


func centered(t, c: Vector2, size: float, rot: float = 0.0, mod: Color = Color.WHITE) -> void:
	if t == null:
		return
	var sc: float = size / maxf(t.get_width(), t.get_height())
	draw_set_transform(_off + c, rot, Vector2(sc, sc))
	draw_texture(t, -Vector2(t.get_width(), t.get_height()) * 0.5, mod)
	draw_set_transform(_off, 0.0, Vector2.ONE)


func _draw() -> void:
	var off := Vector2.ZERO
	if shake > 0.0:
		off = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake * (4.0 if kitchen else 16.0)
	_off = off
	draw_set_transform(off, 0.0, Vector2.ONE)
	var ink := Color("2b1a0e")
	if use_bg:
		draw_texture_rect(bg_tex, Rect2(0, 0, MW, MH), false)
	else:
		_draw_env()
	for dc2 in decals:
		var da: float = 0.3 * (1.0 - dc2["t"] / dc2["life"])
		if dc2.has("blood"):
			# small dark stain where a rat fell
			var fb: float = clampf((dc2["life"] - dc2["t"]) / 3.0, 0.0, 1.0)
			ell(dc2["p"], dc2["r"], dc2["r"] * 0.45, Color(0.33, 0.05, 0.05, 0.5 * fb))
			for bk in 3:
				var bq: float = dc2["seed"] + bk * 2.1
				ell(dc2["p"] + Vector2(cos(bq) * dc2["r"] * 1.1, sin(bq) * dc2["r"] * 0.5), dc2["r"] * 0.3, dc2["r"] * 0.15, Color(0.33, 0.05, 0.05, 0.45 * fb))
			continue
		if dc2.has("scorch"):
			# burnt patch left by a blast: dark core, sooty rim, fading slowly
			var fa: float = clampf((dc2["life"] - dc2["t"]) / 2.5, 0.0, 1.0)
			var sr2: float = dc2["r"]
			for bi in 6:
				var ba: float = dc2["seed"] + bi * 1.05
				ell(dc2["p"] + Vector2(cos(ba) * sr2 * 0.42, sin(ba) * sr2 * 0.2), sr2 * 0.62, sr2 * 0.3, Color(0.3, 0.2, 0.12, 0.06 * fa))
			ell(dc2["p"], sr2 * 0.74, sr2 * 0.36, Color(0.24, 0.15, 0.09, 0.12 * fa))
			ell(dc2["p"] + Vector2(0, -2), sr2 * 0.42, sr2 * 0.2, Color(0.16, 0.1, 0.07, 0.13 * fa))
			continue
		ell(dc2["p"] + Vector2(0, 6), dc2["r"], dc2["r"] * 0.45, Color(0.16, 0.1, 0.05, da))
	# build spots
	for i in spots.size():
		var sp: Vector2 = spots[i]
		if tower_at(i) == null:
			if not use_bg:
				ell(sp + Vector2(0, 4), 50, 24, ink)
				ell(sp, 46, 21, Color("9aa0a8"))
				ell(sp + Vector2(0, -3), 38, 15, Color("b9bec6"))
			if state != "over":
				var pulse: float = 0.5 + 0.5 * sin(time * 3.0 + i)
				draw_line(sp + Vector2(-10, -3), sp + Vector2(10, -3), Color(0.17, 0.1, 0.05, 0.35 + 0.3 * pulse), 4.0)
				draw_line(sp + Vector2(0, -10), sp + Vector2(0, 4), Color(0.17, 0.1, 0.05, 0.35 + 0.3 * pulse), 4.0)
		if i == sel:
			var rr: float = 60.0
			var tsel = tower_at(i)
			if tsel != null:
				rr = stat(tsel)["range"]
				draw_circle(sp + Vector2(0, -24), rr, Color(1, 1, 1, 0.10))
				draw_arc(sp + Vector2(0, -24), rr, 0.0, TAU, 72, Color(1, 1, 1, 0.7), 3.0, true)
			else:
				draw_arc(sp, 56.0, 0.0, TAU, 40, Color("ffd76a"), 5.0, true)
	if kitchen:
		# flies circling the vegetables
		var ks2: float = 1920.0 / 1672.0
		for fi2 in 3:
			var fc: Vector2 = [Vector2(70, 85), Vector2(36, 372), Vector2(215, 880)][fi2] * ks2
			var ft: float = time * (1.7 + 0.3 * fi2) + fi2 * 2.1
			var fp2: Vector2 = fc + Vector2(cos(ft) * 46.0 + cos(ft * 2.7) * 14.0, sin(ft * 1.3) * 26.0 + sin(ft * 3.1) * 9.0)
			var wing: float = 4.0 + 2.0 * sin(time * 60.0 + fi2)
			draw_circle(fp2 + Vector2(-3, -3), wing * 0.7, Color(1, 1, 1, 0.5))
			draw_circle(fp2 + Vector2(3, -3), wing * 0.7, Color(1, 1, 1, 0.5))
			draw_circle(fp2, 2.6, Color(0.12, 0.1, 0.1))
	for fp in wave_flags():
		var pu: float = 1.0 + 0.08 * sin(time * 5.0)
		draw_circle(fp + Vector2(0, 4), 36.0 * pu, Color(0, 0, 0, 0.3))
		draw_circle(fp, 36.0 * pu, ink)
		draw_circle(fp, 31.0 * pu, Color("c0392b"))
		draw_arc(fp, 26.0 * pu, -PI * 0.5, -PI * 0.5 + TAU * fposmod(time * 0.25, 1.0), 40, Color("ffd76a"), 4.0, true)
		draw_circle(fp + Vector2(0, -3), 13.0, Color("fff3df"))
		draw_rect(Rect2(fp.x - 8, fp.y + 5, 16, 9), Color("fff3df"))
		draw_circle(fp + Vector2(-5, -4), 3.6, ink)
		draw_circle(fp + Vector2(5, -4), 3.6, ink)
		for tk in 3:
			draw_line(fp + Vector2(-4 + tk * 4, 7), fp + Vector2(-4 + tk * 4, 14), ink, 1.5)
	# towers and monsters, sorted by depth
	var items: Array = []
	for t2 in towers:
		items.append([spots[t2["spot"]].y + 6.0, 0, t2])
	for e in foes:
		items.append([e["pos"].y, 1, e])
	if not kitchen:
		items.append([hero["pos"].y, 2, hero])
	else:
		items.append([K_CANNON.y, 3, null])
		items.append([cheese_pos().y + 30.0, 5, null])
		for c4 in cats:
			if not c4["dead"]:
				items.append([c4["pos"].y, 4, c4])
	items.sort_custom(func(a, b): return a[0] < b[0])
	for it in items:
		if it[1] == 0:
			_draw_tower(it[2])
		elif it[1] == 2:
			_draw_hero()
		elif it[1] == 3:
			_draw_cannon()
		elif it[1] == 4:
			_draw_kcat(it[2])
		elif it[1] == 5:
			_draw_cheese()
		else:
			_draw_foe(it[2])
	# projectiles
	for b2 in shots:
		if b2["kind"] == "fire":
			draw_circle(b2["p"], 9.0, Color("ff7a1a"))
			draw_circle(b2["p"], 5.0, Color("ffe08a"))
		elif b2["kind"] == "arrow" and b2.has("pep"):
			draw_circle(b2["p"], 7.0, ink)
			draw_circle(b2["p"], 5.0, Color("4a3a30"))
		elif b2["kind"] == "arrow":
			var ad: Vector2 = b2.get("dir", Vector2.LEFT)
			draw_line(b2["p"] - ad * 26.0, b2["p"], Color("2b1a0e"), 7.0)
			draw_line(b2["p"] - ad * 24.0, b2["p"], Color("e9dcc0"), 3.5)
			draw_circle(b2["p"], 4.5, Color("c9ced6"))
		elif b2["kind"] == "cannon":
			var cq: float = clampf(b2["p"], 0.0, 1.0)
			var cg: Vector2 = b2["from"].lerp(b2["to"], cq)
			ell(cg, 30.0 * (0.5 + 0.5 * cq), 12.0 * (0.5 + 0.5 * cq), Color(0, 0, 0, 0.3))
			var cimg = tw(50)
			if kitchen:
				var cc2: Vector2 = cg - Vector2(0, sin(cq * PI) * 300.0)
				for pk in 7:
					var po: Vector2 = Vector2(cos(pk * 0.9 + time * 5.0), sin(pk * 1.7 + time * 4.0)) * (10.0 + 4.0 * (pk % 3))
					draw_circle(cc2 + po, 13.0, ink)
					draw_circle(cc2 + po, 10.0, Color("fff3cf"))
					draw_circle(cc2 + po + Vector2(-3, -3), 4.0, Color("ffffff"))
			elif cimg != null:
				centered(cimg, cg - Vector2(0, sin(cq * PI) * 300.0), 82.0, b2["rot"] + time * 7.0)
			else:
				draw_circle(cg - Vector2(0, sin(cq * PI) * 300.0), 26.0, ink)
		else:
			var pp: float = clampf(b2["p"], 0.0, 1.0)
			var g2: Vector2 = b2["from"].lerp(b2["to"], pp)
			var lift: float = sin(pp * PI) * (190.0 if kitchen else 110.0)
			ell(b2["from"].lerp(b2["to"], pp) + Vector2(0, 6) * pp, 14, 6, Color(0, 0, 0, 0.22))
			var img = tw(TOWERS[b2["k"]]["proj"])
			var sz: float = 34.0 if b2["k"] == "rock" else (40.0 if b2["k"] == "spike" else 44.0)
			if kitchen:
				var q2: Vector2 = g2 - Vector2(0, lift * (0.35 if b2["k"] == "spike" else 1.0))
				if b2["k"] == "rock":
					draw_circle(q2, 15.0, ink)
					draw_circle(q2, 12.0, Color("8a4a2a"))
					draw_circle(q2 + Vector2(-4, -4), 4.0, Color("b0683c"))
				elif b2["k"] == "spike":
					for pk in 3:
						var po2: Vector2 = Vector2(cos(pk * 2.1 + b2["rot"]), sin(pk * 2.1 + b2["rot"])) * 7.0
						draw_circle(q2 + po2, 7.0, ink)
						draw_circle(q2 + po2, 5.0, Color("4a3a30"))
				else:
					draw_circle(q2, 17.0, Color(1, 1, 1, 0.55))
					draw_circle(q2 + Vector2(8, -5), 12.0, Color(1, 1, 1, 0.5))
					draw_circle(q2 + Vector2(-9, 3), 11.0, Color(0.9, 0.95, 1, 0.5))
			elif img != null:
				centered(img, g2 - Vector2(0, lift), sz, b2["rot"] + time * 6.0)
			else:
				draw_circle(g2 - Vector2(0, lift), 10.0, ink)
	# effects
	for x in fx:
		var u: float = x["t"] / x["life"]
		if x["t"] < 0.0:
			continue
		if x["kind"] == "dot":
			var dc: Color = x["col"]
			dc.a = 1.0 - u
			draw_circle(x["p"], x["r"] * (1.0 + u * 0.8), dc)
		elif x["kind"] == "chip":
			draw_circle(x["p"], x["r"] + 2.0, Color(0.17, 0.1, 0.05, 1.0 - u))
			var cc: Color = x["col"]
			cc.a = 1.0 - u * u
			draw_circle(x["p"], x["r"], cc)
		elif x["kind"] == "cloud":
			# cartoon smoke/fire puff: inked blob that swells, drifts and thins out
			var cr: float = x["r"] * (0.45 + 0.55 * (1.0 - (1.0 - u) * (1.0 - u)))
			var ca: float = 1.0 if u < 0.55 else 1.0 - (u - 0.55) / 0.45
			var cf: Color = x["col"]
			cf.a = ca
			draw_circle(x["p"], cr + 3.0, Color(0.17, 0.1, 0.05, ca))
			draw_circle(x["p"], cr, cf)
			var ch: Color = x["col"].lightened(0.28)
			ch.a = ca
			draw_circle(x["p"] + Vector2(-cr * 0.28, -cr * 0.3), cr * 0.45, ch)
		elif x["kind"] == "kseq":
			var kf: Array = kwalk("ex")
			var ki = kf[mini(kf.size() - 1, int(u * kf.size()))]
			var kh: float = x["size"]
			var kw2: float = kh * ki.get_width() / float(ki.get_height())
			draw_texture_rect(ki, Rect2(x["p"].x - kw2 * 0.5, x["p"].y - kh, kw2, kh), false, Color(1, 1, 1, 1.0 if u < 0.8 else (1.0 - u) / 0.2))
		elif x["kind"] == "flame":
			# soft fire blob: swells as it travels, cools from yellow to red, then thins out
			var fr: float = x["r"] * (0.5 + 0.9 * u)
			var fa: float = 1.0 if u < 0.6 else 1.0 - (u - 0.6) / 0.4
			draw_circle(x["p"], fr, Color(0.93, 0.3 + 0.12 * (1.0 - u), 0.12, 0.85 * fa))
			draw_circle(x["p"], fr * 0.68, Color(1.0, 0.62, 0.16, 0.95 * fa))
			draw_circle(x["p"], fr * 0.38 * (1.0 - u * 0.6), Color(1.0, 0.93, 0.6, fa))
		elif x["kind"] == "smoke":
			var sr3: float = x["r"] * (0.55 + 0.75 * u)
			var sa3: float = 0.5 * (1.0 - u)
			if x.has("col"):
				var sc3: Color = x["col"]
				sc3.a *= 1.0 - u
				draw_circle(x["p"], sr3, sc3)
			else:
				draw_circle(x["p"], sr3, Color(0.33, 0.3, 0.28, sa3))
				draw_circle(x["p"] + Vector2(-sr3 * 0.22, -sr3 * 0.25), sr3 * 0.62, Color(0.55, 0.52, 0.5, sa3))
		elif x["kind"] == "coin":
			var ct = ktex("coin")
			if ct != null:
				# hop out sideways, then sail to the gold counter on the HUD
				var a0: Vector2 = x["p0"] + Vector2(x["side"], 0.0) * minf(1.0, u / 0.35) + Vector2(0, -70.0 * sin(minf(1.0, u / 0.35) * PI))
				var cp: Vector2 = a0
				var cs: float = 26.0
				if u > 0.45:
					var fl: float = (u - 0.45) / 0.55
					fl = fl * fl * (3.0 - 2.0 * fl)
					cp = a0.lerp(to_world(Vector2(128, 29)), fl)
					cs = lerpf(26.0, 30.0 / zoom, fl)
				draw_texture_rect(ct, Rect2(cp.x - cs * 0.5, cp.y - cs * 0.5, cs, cs), false)
		elif x["kind"] == "burst":
			# comic starburst at the instant of impact
			var bs: float = x["r"] * (0.55 + 0.45 * minf(1.0, u * 3.0))
			var ba2: float = 1.0 if u < 0.5 else 1.0 - (u - 0.5) / 0.5
			for layer in 3:
				var pts := PackedVector2Array()
				var k2: float = [1.0, 0.82, 0.5][layer]
				for i2 in 20:
					var rr2: float = bs * k2 * (1.0 if i2 % 2 == 0 else 0.6)
					var an: float = x["rot"] + TAU * i2 / 20.0
					pts.append(x["p"] + Vector2(cos(an), sin(an) * 0.8) * rr2)
				draw_colored_polygon(pts, [Color(0.17, 0.1, 0.05, ba2), Color(1.0, 0.6, 0.15, ba2), Color(1.0, 0.95, 0.6, ba2)][layer])
		elif x["kind"] == "flash":
			draw_circle(x["p"], x["r"] * (1.0 - 0.4 * u), Color(1.0, 0.97, 0.8, 1.0 - u))
		elif x["kind"] == "star":
			var sc2: Color = x["col"]
			sc2.a = 1.0 - u
			var rs: float = x["r"] * (1.0 - u * 0.5)
			draw_line(x["p"] - Vector2(rs * 1.6, 0), x["p"] + Vector2(rs * 1.6, 0), sc2, 3.0)
			draw_line(x["p"] - Vector2(0, rs * 1.6), x["p"] + Vector2(0, rs * 1.6), sc2, 3.0)
			draw_circle(x["p"], rs * 0.6, sc2)
		elif x["kind"] == "ring":
			var rc: Color = x["col"]
			rc.a = (1.0 - u) * 0.9
			var eu: float = 1.0 - (1.0 - u) * (1.0 - u)
			draw_set_transform(_off + x["p"], 0.0, Vector2(1.0, 0.55))
			draw_arc(Vector2.ZERO, x["r"] * (0.25 + 0.75 * eu), 0.0, TAU, 48, rc, 7.0 * (1.0 - u) + 2.0, true)
			draw_set_transform(_off, 0.0, Vector2.ONE)
		else:
			var ids: Array = x["ids"]
			var im = tw(ids[mini(ids.size() - 1, int(u * ids.size()))])
			if im != null:
				centered(im, x["p"], x["size"] * (0.75 + 0.35 * u), 0.0, Color(1, 1, 1, 1.0 - u * u * 0.6))
			else:
				draw_circle(x["p"], x["size"] * 0.3 * u, Color(1, 0.6, 0.2, 1.0 - u))
	if aiming:
		var ar: float = 135.0 * M["cannon_r"] * ES
		var af: Vector2 = cannon_from()
		for k in 24:
			var u2: float = (k + fposmod(time * 2.0, 1.0)) / 24.0
			draw_circle(af.lerp(aim_pos, u2) - Vector2(0, sin(u2 * PI) * 300.0), 6.0, Color(1, 1, 1, 0.85))
		draw_set_transform(_off + aim_pos, 0.0, Vector2(1.0, 0.6))
		draw_circle(Vector2.ZERO, ar, Color(1.0, 0.35, 0.2, 0.22))
		draw_arc(Vector2.ZERO, ar, 0.0, TAU, 64, Color(1.0, 0.9, 0.5, 0.95), 6.0, true)
		draw_arc(Vector2.ZERO, ar * 0.5, 0.0, TAU, 40, Color(1.0, 0.9, 0.5, 0.6), 3.0, true)
		draw_set_transform(_off, 0.0, Vector2.ONE)
	for bl2 in blocks:
		var bp: Vector2 = bl2["p"]
		var bs: float = 1.0 + 0.04 * sin(time * 5.0)
		ell(bp + Vector2(0, 14), 50.0, 16.0, Color(0, 0, 0, 0.35))
		var tk = kimg("card_turkey")
		if tk != null:
			var land: float = clampf((bl2["max"] - bl2["t"]) / 0.18, 0.0, 1.0)
			var tw9: float = 150.0 * bs
			var th9: float = tw9 * tk.get_height() / float(tk.get_width()) * (0.8 + 0.2 * land)
			draw_texture_rect(tk, Rect2(bp.x - tw9 * 0.5, bp.y + 22.0 - th9 - 260.0 * (1.0 - land), tw9, th9), false)
		else:
			draw_circle(bp + Vector2(0, -14), 44.0 * bs, Color("b5703a"))
		draw_rect(Rect2(bp.x - 30, bp.y - 118, 60, 8), Color("2b1a0e"))
		draw_rect(Rect2(bp.x - 28, bp.y - 116, 56.0 * bl2["t"] / bl2["max"], 4), Color("ffd23a"))
	if kitchen:
		# the chef on the floor: a round badge with his face; the gadget in his hands glows
		if chef_at >= 0:
			var gp: Vector2 = spots[chef_at] + Vector2(0, 2)
			draw_set_transform(_off + gp, 0.0, Vector2(1.0, 0.45))
			draw_arc(Vector2.ZERO, 74.0 + 4.0 * sin(time * 6.0), 0, TAU, 48, Color(1.0, 0.82, 0.2, 0.9), 6.0, true)
			draw_arc(Vector2.ZERO, 88.0 + 4.0 * sin(time * 6.0 + 1.0), 0, TAU, 48, Color(1.0, 0.9, 0.5, 0.4), 3.0, true)
			draw_set_transform(_off, 0.0, Vector2.ONE)
		var hero = kimg("k3_hero") if (kimg("k3_hero") != null and chef_id() == "cat") else kimg(K_HERO_ART[chef_id()])
		if hero != null:
			if hero_down <= 0.0:
				var hh: float = 94.0 if hero == kimg("k3_hero") else 96.0
				var hw9: Array = kwalk("herov")
				var ha9: Array = kwalk("heroa")
				var him = hero
				if hero_atk > 0.0 and ha9.size() > 0:
					him = ha9[mini(ha9.size() - 1, int((1.0 - hero_atk / 0.45) * ha9.size()))]
				elif hero_moving and hw9.size() > 0:
					him = hw9[int(hero_walk / (hh * 0.45) * hw9.size()) % hw9.size()]
				elif hw9.size() > 0:
					him = hw9[0]
				var hw: float = hh * him.get_width() / float(him.get_height())
				var sw9: float = sin(clampf(1.0 - hero_atk / 0.45, 0.0, 1.0) * PI) if hero_atk > 0.0 else 0.0
				var bob8: float = absf(sin(hero_walk * 0.09)) * 5.0 if (hero_moving and hw9.size() == 0) else 0.0
				ell(chef_pos + Vector2(0, 4), 26.0, 9.0, Color(0, 0, 0, 0.35))
				if kh_sel:
					draw_set_transform(_off + chef_pos + Vector2(0, 4), 0.0, Vector2(1.0, 0.45))
					draw_arc(Vector2.ZERO, 44.0 + 3.0 * sin(time * 7.0), 0, TAU, 40, Color(0.5, 1.0, 0.5, 0.95), 5.0, true)
					draw_set_transform(_off, 0.0, Vector2.ONE)
				var lean9: float = 0.0 if ha9.size() > 0 else 0.3 * sw9
				draw_set_transform(_off + chef_pos + Vector2(hero_face * 10.0 * (0.0 if ha9.size() > 0 else sw9), 6.0 - bob8), hero_face * lean9, Vector2(hero_face, 1.0))
				draw_texture_rect(him, Rect2(-hw * 0.5, -hh, hw, hh), false)
				draw_set_transform(_off, 0.0, Vector2.ONE)
				if hero_hp < K_HERO_HP:
					var hb9: Dictionary = hero_bar
					hb9["hp"] = hero_hp
					_hpbar(hb9, chef_pos.x, chef_pos.y - hh - 4.0, 46.0, true)
			if hero_goal != null and hero_moving:
				draw_set_transform(_off + hero_goal, 0.0, Vector2(1.0, 0.45))
				draw_arc(Vector2.ZERO, 16.0, 0, TAU, 24, Color(0.5, 1.0, 0.5, 0.8), 3.0, true)
				draw_set_transform(_off, 0.0, Vector2.ONE)
		var cfi = null
		if cfi != null:
			var moving9: bool = chef_at < 0 and chef_spot >= 0
			var bob9: float = absf(sin(time * (12.0 if moving9 else 2.5))) * (7.0 if moving9 else 2.0)
			var cp9: Vector2 = chef_pos + Vector2(0, -34 - bob9)
			ell(chef_pos + Vector2(0, 6), 26.0, 9.0, Color(0, 0, 0, 0.3))
			draw_circle(cp9, 37.0, Color("2b1a0e"))
			draw_circle(cp9, 33.0, Color("ffd23a") if chef_at >= 0 else Color("e9dcc0"))
			draw_circle(cp9, 29.0, Color("7a4a25"))
			draw_texture_rect(cfi, Rect2(cp9.x - 28, cp9.y - 28, 56, 56), false)
	for lk in links:
		var la: Vector2 = spots[lk[0]] + Vector2(0, 4)
		var lb: Vector2 = spots[lk[1]] + Vector2(0, 4)
		var ln: int = int(la.distance_to(lb) / 16.0)
		for li in range(3, ln - 2):
			var lu: float = (li + fposmod(time * 1.5, 1.0)) / float(ln)
			draw_circle(la.lerp(lb, lu), 5.5, Color(0.17, 0.1, 0.05, 0.8))
			draw_circle(la.lerp(lb, lu), 3.6, Color(1.0, 0.9, 0.5, 1.0))
		var lm: Vector2 = (la + lb) * 0.5
		var lw: float = 15.0 * K_RECIPES[lk[2]][2].length() + 12.0
		draw_rect(Rect2(lm.x - lw * 0.5, lm.y - 10, lw, 20), Color(0.17, 0.1, 0.05, 0.7))
		draw_string(font, Vector2(lm.x - lw * 0.5, lm.y + 5), K_RECIPES[lk[2]][2], HORIZONTAL_ALIGNMENT_CENTER, lw, 14, Color("ffe58a"))
	_draw_ring()
	for tt in texts:
		if tt["t"] < 0.0:
			continue
		var tu: float = tt["t"] / 0.7
		var ta: float = 1.0 - tu * tu
		var szf: int = int((minf(tt["sz"], 20.0) if kitchen else tt["sz"]) * (1.0 + (0.0 if kitchen else 0.35) * maxf(0.0, 1.0 - tu * 6.0)))
		var tp: Vector2 = tt["p"] + Vector2(0, -60.0 * (1.0 - (1.0 - tu) * (1.0 - tu)))
		var tc: Color = tt["col"]
		tc.a = ta
		var half: float = szf * 0.3 * tt["s"].length()
		draw_set_transform(_off + tp, tt.get("rot", 0.0), Vector2.ONE)
		draw_string_outline(font, Vector2(-half, 0), tt["s"], HORIZONTAL_ALIGNMENT_LEFT, -1, szf, 9 if tt.has("rot") else 7, Color(0.17, 0.1, 0.05, ta))
		draw_string(font, Vector2(-half, 0), tt["s"], HORIZONTAL_ALIGNMENT_LEFT, -1, szf, tc)
		draw_set_transform(_off, 0.0, Vector2.ONE)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_cheese() -> void:
	# the prize at the end of the road: every bite a rat takes stays bitten
	var st: Array = kwalk("chz")
	if st.is_empty():
		return
	var stage: int = clampi(int(round((1.0 - clampf(lives / 20.0, 0.0, 1.0)) * (st.size() - 1))), 0, st.size() - 1)
	if lives < 20 and stage == 0:
		stage = 1
	var img = st[stage]
	var c: Vector2 = cheese_pos()
	var w: float = 112.0
	var h: float = w * img.get_height() / float(img.get_width())
	cheese_hit = maxf(0.0, cheese_hit - get_process_delta_time())
	var jig: float = sin(cheese_hit * 60.0) * 5.0 * (cheese_hit / 0.3)
	var sq: float = 1.0 - 0.08 * sin(clampf(cheese_hit / 0.3, 0.0, 1.0) * PI)
	ell(c + Vector2(4, 12), w * 0.46, 13.0, Color(0, 0, 0, 0.3))
	draw_set_transform(_off + c + Vector2(jig, 14.0), 0.0, Vector2(2.0 - sq, sq))
	draw_texture_rect(img, Rect2(-w * 0.5, -h, w, h), false)
	draw_set_transform(_off, 0.0, Vector2.ONE)


func _draw_ring() -> void:
	var items: Array = ring_items()
	if items.is_empty():
		return
	var c: Vector2 = spots[sel] + Vector2(0, -18)
	var rr: float = items[0][1].distance_to(c)
	var r: float = ring_r()
	var t: Variant = tower_at(sel)
	if t != null and t["k"] != "cat":
		# reach of the selected tower
		var rg: float = stat(t)["range"]
		draw_circle(spots[sel] + Vector2(0, -24), rg, Color(1, 1, 1, 0.07))
		draw_arc(spots[sel] + Vector2(0, -24), rg, 0, TAU, 72, Color(1, 1, 1, 0.55), 2.5, true)
	var open: float = back_out(ring_t / 0.22)
	var fade: float = clampf(ring_t / 0.12, 0.0, 1.0)
	draw_arc(c, rr * open, 0, TAU, 64, Color(0.17, 0.1, 0.05, 0.55 * fade), 7.0, true)
	draw_arc(c, rr * open, 0, TAU, 64, Color(0.95, 0.85, 0.6, 0.8 * fade), 3.0, true)
	var coin = ktex("coin")
	var r_full: float = r
	for it in items:
		# buttons fly out from the spot one after another and spring into place
		var grow2: float = back_out((ring_t - 0.04 * it[4]) / 0.22)
		if grow2 <= 0.02:
			continue
		var q: Vector2 = c + (it[1] - c) * grow2
		r = r_full * (0.4 + 0.6 * grow2)
		var ok: bool = it[3] or it[0] == "sell"
		var dim: Color = Color.WHITE if ok else Color(0.55, 0.55, 0.55)
		var picked: bool = ring_pick == it[0] and (t == null or it[0] == "up")
		if picked:
			r *= 1.12 + 0.04 * sin(time * 9.0)
			draw_circle(q, r + 8.0, Color(1.0, 0.95, 0.6, 0.55))
		draw_circle(q + Vector2(0, 4), r + 3.0, Color(0, 0, 0, 0.3))
		# riveted metal rim around a wooden plate
		draw_circle(q, r + 3.0, Color("2b1a0e"))
		draw_circle(q, r, Color("9a948e") * dim)
		draw_circle(q, r - r * 0.16, Color("2b1a0e"))
		draw_circle(q, r - r * 0.2, Color("d9a05a") * dim)
		draw_circle(q + Vector2(0, r * 0.1), r - r * 0.3, Color("c98a4b") * dim)
		for rv in 6:
			var ra: float = TAU * rv / 6.0 + 0.5
			draw_circle(q + Vector2(cos(ra), sin(ra)) * (r - r * 0.08), r * 0.06, Color("5e5a56"))
		var label: String = str(it[2])
		if it[0] == "up" and not picked:
			# green up arrow
			var ar := PackedVector2Array([q + Vector2(0, -r * 0.55), q + Vector2(r * 0.5, -r * 0.02), q + Vector2(r * 0.2, -r * 0.02), q + Vector2(r * 0.2, r * 0.5), q + Vector2(-r * 0.2, r * 0.5), q + Vector2(-r * 0.2, -r * 0.02), q + Vector2(-r * 0.5, -r * 0.02)])
			var ar2 := PackedVector2Array()
			for v in ar:
				ar2.append(q + (v - q) * 1.22)
			draw_colored_polygon(ar2, Color("2b1a0e"))
			draw_colored_polygon(ar, Color("7ed957") * dim)
		elif it[0] == "max":
			label = "满级"
			draw_string_outline(font, q + Vector2(-r, r * 0.25), "★", HORIZONTAL_ALIGNMENT_CENTER, r * 2, int(r * 1.1), 6, Color("2b1a0e"))
			draw_string(font, q + Vector2(-r, r * 0.25), "★", HORIZONTAL_ALIGNMENT_CENTER, r * 2, int(r * 1.1), Color("ffd76a"))
		elif it[0] == "chef":
			var cf = kimg("chefi_" + chef_id())
			if cf != null:
				draw_texture_rect(cf, Rect2(q.x - r * 0.8, q.y - r * 0.8, r * 1.6, r * 1.6), false)
			label = "掌勺"
		elif it[0] == "sell":
			if coin != null:
				draw_texture_rect(coin, Rect2(q.x - r * 0.55, q.y - r * 0.55, r * 1.1, r * 1.1), false)
			label = "卖 +%d" % it[2]
		elif picked:
			# confirm tick
			draw_circle(q, r - r * 0.2, Color("4fae3a"))
			var tk := PackedVector2Array([q + Vector2(-r * 0.42, 0.0), q + Vector2(-r * 0.1, r * 0.32), q + Vector2(r * 0.46, -r * 0.34)])
			draw_polyline(tk, Color("1d3d14"), r * 0.34, true)
			draw_polyline(tk, Color.WHITE, r * 0.2, true)
		else:
			var ic = kimg("tf_rock_w0") if it[0] == "rock" else kimg(K_TOWERS[it[0]][2])
			if ic != null:
				var ih: float = r * 1.25
				var iw: float = ih * ic.get_width() / float(ic.get_height())
				if iw > r * 1.3:
					iw = r * 1.3
					ih = iw * ic.get_height() / float(ic.get_width())
				draw_texture_rect(ic, Rect2(q.x - iw * 0.5, q.y - ih * 0.5, iw, ih), false, dim)
		# price tag under the button
		var fs: int = int(r * 0.52)
		var tw3: float = r * 1.9
		var ty: float = q.y + r + fs * 0.25
		draw_rect(Rect2(q.x - tw3 * 0.5, ty - fs * 0.15, tw3, fs * 1.25), Color(0.17, 0.1, 0.05, 0.88))
		draw_string(font, Vector2(q.x - tw3 * 0.5, ty + fs * 0.85), label, HORIZONTAL_ALIGNMENT_CENTER, tw3, fs, Color("ffd76a") if ok else Color("ff8f7a"))
	if t == null:
		if ring_pick != "" and K_TOWERS.has(ring_pick):
			# preview of the picked gadget: a see-through copy on the pan, its reach, its name and what it does
			var gi = kimg("tf_rock_w0") if ring_pick == "rock" else kimg(K_TOWERS[ring_pick][2])
			var sp9: Vector2 = spots[sel]
			if ring_pick != "cat":
				var rg9: float = TOWERS[ring_pick]["range"] * ES
				draw_circle(sp9 + Vector2(0, -24), rg9, Color(1, 1, 1, 0.07))
				draw_arc(sp9 + Vector2(0, -24), rg9, 0, TAU, 72, Color(1, 1, 1, 0.55), 2.5, true)
			if gi != null:
				var gh: float = K_TOWERS[ring_pick][4] * K_TW
				var gw: float = gh * gi.get_width() / float(gi.get_height())
				draw_texture_rect(gi, Rect2(sp9.x - gw * 0.5, sp9.y + 50.0 - gh, gw, gh), false, Color(1, 1, 1, 0.6 + 0.12 * sin(time * 6.0)))
			var pair9: String = ""
			for t9 in towers:
				var ri9: int = recipe_of(ring_pick, t9["k"])
				if ri9 >= 0 and spots[t9["spot"]].distance_to(sp9) <= K_NEAR and pair9.find(K_RECIPES[ri9][2]) < 0:
					pair9 += ("、" if pair9 != "" else "") + K_RECIPES[ri9][2]
					draw_line(sp9 + Vector2(0, 4), spots[t9["spot"]] + Vector2(0, 4), Color(1.0, 0.9, 0.5, 0.8), 4.0, true)
			var fs9: int = int(r_full * 0.6)
			var ty9: float = c.y - rr - r_full - fs9 * 1.7
			draw_string_outline(font, Vector2(c.x - 260, ty9), K_TOWERS[ring_pick][0], HORIZONTAL_ALIGNMENT_CENTER, 520, fs9, 8, Color("2b1a0e"))
			draw_string(font, Vector2(c.x - 260, ty9), K_TOWERS[ring_pick][0], HORIZONTAL_ALIGNMENT_CENTER, 520, fs9, Color("fff6dc"))
			draw_string_outline(font, Vector2(c.x - 260, ty9 + fs9 * 1.05), K_TOWERS[ring_pick][1] + "  再点一次确认", HORIZONTAL_ALIGNMENT_CENTER, 520, int(fs9 * 0.7), 6, Color("2b1a0e"))
			draw_string(font, Vector2(c.x - 260, ty9 + fs9 * 1.05), K_TOWERS[ring_pick][1] + "  再点一次确认", HORIZONTAL_ALIGNMENT_CENTER, 520, int(fs9 * 0.7), Color("ffd76a"))
			if pair9 != "":
				draw_string_outline(font, Vector2(c.x - 260, ty9 - fs9 * 1.0), "可搭配: " + pair9, HORIZONTAL_ALIGNMENT_CENTER, 520, int(fs9 * 0.75), 6, Color("2b1a0e"))
				draw_string(font, Vector2(c.x - 260, ty9 - fs9 * 1.0), "可搭配: " + pair9, HORIZONTAL_ALIGNMENT_CENTER, 520, int(fs9 * 0.75), Color("9dff8a"))
	else:
		var nm: String = "%s  %d级" % [TOWERS[t["k"]]["name"], t["lvl"]]
		if ring_pick == "up":
			nm = "%s  %d级 → %d级  再点一次确认" % [TOWERS[t["k"]]["name"], t["lvl"], t["lvl"] + 1]
		var fs2: int = int(r * 0.6)
		draw_string_outline(font, c + Vector2(-200, -rr - r - fs2 * 0.6), nm, HORIZONTAL_ALIGNMENT_CENTER, 400, fs2, 8, Color("2b1a0e"))
		draw_string(font, c + Vector2(-200, -rr - r - fs2 * 0.6), nm, HORIZONTAL_ALIGNMENT_CENTER, 400, fs2, Color("fff6dc"))


func _draw_cannon() -> void:
	var img = kimg("pop")
	if img == null:
		return
	var kick: float = 0.0
	if cannon_cd > 0.0:
		kick = maxf(0.0, 1.0 - (12.0 * M["cannon_cd"] - cannon_cd) / 0.3)
	ell(K_CANNON + Vector2(6, 6), 66, 20, Color(0, 0, 0, 0.25))
	var h: float = 140.0 * (1.0 - 0.06 * kick)
	var w: float = 140.0 * img.get_width() / float(img.get_height()) * (1.0 + 0.1 * kick)
	draw_texture_rect(img, Rect2(K_CANNON.x - w * 0.5, K_CANNON.y - h + 10.0, w, h), false)


func _draw_rig(at: Vector2, sc: Vector2, ph: float, walk: float, lunge: float, mod: Color) -> void:
	# every part hangs off a joint and swings on its own, so the walk is continuous instead of a few stills
	var R: Dictionary = K_RIG
	var s1: float = sin(ph) * walk
	var s2: float = sin(ph * 2.0) * walk
	var breathe: float = sin(time * 3.0) * (1.0 - walk)
	var bob: float = -absf(s1) * R["bob"] + breathe * 1.5
	var T: Dictionary = {}
	var tor: Transform2D = Transform2D(R["torso_rot"] + R["torso_sway"] * s2 + breathe * 0.015, Vector2(0, -R["hip"] + bob))
	T["torso"] = tor
	T["head"] = tor * Transform2D(R["head_rot"] + R["head_sway"] * sin(ph * 2.0 + 0.8) * walk - breathe * 0.02, R["neck"])
	var arm: float = R["arm_rot"] + R["arm_swing"] * sin(ph + PI) * walk - lunge * 0.3
	T["arm_f"] = tor * Transform2D(arm, R["sh_f"])
	T["arm_b"] = tor * Transform2D(arm, R["sh_b"])
	T["spear"] = T["arm_f"] * Transform2D(lunge * 0.3, R["hand"] + Vector2(lunge * 26.0, 0))
	T["tail"] = tor * Transform2D(R["tail_rot"] + R["tail_wag"] * sin(ph - 1.0) * walk + 0.1 * sin(time * 2.2) * (1.0 - walk), R["tail_at"])
	T["leg_f"] = Transform2D(-R["leg_swing"] * s1, Vector2(R["leg_f_dx"], -R["hip"] + bob * 0.4 - maxf(0.0, cos(ph)) * walk * R["leg_lift"]))
	T["leg_b"] = Transform2D(R["leg_swing"] * s1, Vector2(R["leg_b_dx"], -R["hip"] + bob * 0.4 - maxf(0.0, -cos(ph)) * walk * R["leg_lift"]))
	var root: Transform2D = Transform2D(0.0, sc, 0.0, _off + at)
	for n in K_RIG_ORDER:
		var tex = kimg("rig1_" + n)
		if tex == null:
			continue
		var pv: Vector2 = K_RIG_PIVOT[n]
		draw_set_transform_matrix(root * T[n])
		draw_texture_rect(tex, Rect2(-pv.x * tex.get_width(), -pv.y * tex.get_height(), tex.get_width(), tex.get_height()), false, mod)
	draw_set_transform(_off, 0.0, Vector2.ONE)


const K_R2_H: float = 440.0
const K_R2: Dictionary = {"hip": 140.0, "neck": Vector2(47, -157), "sh_f": Vector2(24, -125), "sh_b": Vector2(34, -128), "hand": Vector2(-10, 110), "tail_at": Vector2(-31, -11), "leg_f_dx": 6.0, "leg_b_dx": -14.0}
const K_R2_PIVOT: Dictionary = {"torso": Vector2(0.40, 0.79), "head": Vector2(0.37, 0.91), "arm_f": Vector2(0.78, 0.10), "arm_b": Vector2(0.79, 0.12), "tail": Vector2(0.09, 0.2), "leg_f": Vector2(0.45, 0.13), "leg_b": Vector2(0.36, 0.13), "spear": Vector2(0.4, 0.5)}


func _draw_rig2(at: Vector2, sc: Vector2, ph: float, walk: float, lunge: float, mod: Color, fall: float, seed: float) -> void:
	# the scruffy grunt: a limping shuffle. The body drops hard on one foot, the head nods late, the arms dangle.
	var R: Dictionary = K_R2
	var s1: float = sin(ph + 0.3 * sin(ph * 2.0)) * walk
	sc *= Vector2(1.0 + 0.025 * absf(cos(ph)) * walk, 1.0 - 0.035 * absf(cos(ph)) * walk)
	var tt: float = time + seed
	var br: float = sin(tt * 2.5) * (1.0 - walk)
	var dip: float = maxf(0.0, sin(ph)) * walk
	var bob: float = dip * 10.0 - absf(s1) * 4.0 + br * 2.0
	var T: Dictionary = {}
	var tor: Transform2D = Transform2D(0.12 + 0.11 * s1 + 0.12 * dip + br * 0.015 - lunge * 0.1, Vector2(0, -R["hip"] + bob))
	T["torso"] = tor
	T["head"] = tor * Transform2D(-0.08 + 0.22 * sin(ph - 0.9) * walk + 0.12 * dip - br * 0.03 + lunge * 0.15 + 0.2 * _flinch, R["neck"])
	T["arm_f"] = tor * Transform2D(-0.5 + 0.3 * sin(ph + 2.6) * walk - lunge * 0.7, R["sh_f"])
	T["arm_b"] = tor * Transform2D(-0.3 - 0.45 * sin(ph + 2.6) * walk - lunge * 0.6, R["sh_b"])
	T["spear"] = T["arm_f"] * Transform2D(-0.4 + lunge * 0.75, R["hand"] + Vector2(lunge * 30.0, 0))
	T["tail"] = tor * Transform2D(0.25 + 0.38 * sin(ph - 1.6) * walk + 0.08 * sin(tt * 2.0), Vector2(-1, 1), 0.0, R["tail_at"])
	T["leg_f"] = Transform2D(-0.42 * s1, Vector2(R["leg_f_dx"], -R["hip"] + bob * 0.3 - maxf(0.0, cos(ph)) * walk * 10.0))
	T["leg_b"] = Transform2D(0.28 * s1, Vector2(R["leg_b_dx"], -R["hip"] + bob * 0.3 - maxf(0.0, -cos(ph)) * walk * 4.0))
	# knocked flat on its back when it dies
	var root: Transform2D = Transform2D((-1.5 * fall - 0.08 * _flinch) * signf(sc.x), sc, 0.0, _off + at + Vector2(-signf(sc.x) * 4.0 * _flinch, -absf(sc.y) * 60.0 * sin(fall * PI)))
	var split: bool = kimg("rig2_leg_f_t") != null
	for n in K_RIG_ORDER:
		if split and (n == "leg_f" or n == "leg_b"):
			_draw_leg2(root, n, ph, walk, bob, mod)
			continue
		var tex = kimg("rig2_" + n)
		if tex == null:
			continue
		var pv: Vector2 = K_R2_PIVOT[n]
		draw_set_transform_matrix(root * T[n])
		draw_texture_rect(tex, Rect2(-pv.x * (tex.get_width() - 16.0) - 8.0, -pv.y * (tex.get_height() - 16.0) - 8.0, tex.get_width(), tex.get_height()), false, mod)
	draw_set_transform(_off, 0.0, Vector2.ONE)


# hip, knee, ankle of each split grunt leg, in the pixels of the leg image
const K_R2_LEG: Dictionary = {"leg_f": [Vector2(57, 30), Vector2(80, 75), Vector2(30, 148), 6.0, 0.05], "leg_b": [Vector2(41, 28), Vector2(62, 65), Vector2(22, 140), -14.0, 0.55]}
const K_R2_STRIDE: float = 124.0
const K_R2_STANCE: float = 0.6


func _draw_leg2(root: Transform2D, n: String, ph: float, walk: float, bob: float, mod: Color) -> void:
	# two-bone leg: the foot is planted while the body travels over it, then lifts and swings forward; the knee follows
	var L: Array = K_R2_LEG[n]
	var H: Vector2 = L[0]
	var K: Vector2 = L[1]
	var A: Vector2 = L[2]
	var l1: float = H.distance_to(K)
	var l2: float = K.distance_to(A)
	var rest: Vector2 = A - H
	var hip: Vector2 = Vector2(L[3], -K_R2["hip"] + bob * 0.6)
	var gy: float = -K_R2["hip"] + rest.y
	var c: float = fposmod(ph / TAU + L[4], 1.0)
	var ank: Vector2
	var fa: float = 0.0
	if c < K_R2_STANCE:
		var u: float = c / K_R2_STANCE
		ank = Vector2(L[3] + rest.x + K_R2_STRIDE * (0.5 - u), gy)
		if u > 0.8:
			var k: float = (u - 0.8) / 0.2
			fa = 0.35 * k
			ank.y -= 8.0 * k
	else:
		var u2: float = (c - K_R2_STANCE) / (1.0 - K_R2_STANCE)
		var ez: float = u2 * u2 * (3.0 - 2.0 * u2)
		ank = Vector2(L[3] + rest.x + K_R2_STRIDE * (ez - 0.5), gy - 8.0 * (1.0 - u2) - 32.0 * sin(PI * u2))
		fa = 0.35 * (1.0 - u2) - 0.3 * sin(PI * u2) * u2
	var home: Vector2 = Vector2(L[3] + rest.x, gy)
	ank = home.lerp(ank, walk)
	fa *= walk
	var dv: Vector2 = ank - hip
	var d: float = clampf(dv.length(), absf(l1 - l2) + 1.0, l1 + l2 - 0.5)
	var ka: float = dv.angle() - acos(clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0))
	var knee: Vector2 = hip + Vector2(cos(ka), sin(ka)) * l1
	var parts: Array = [["_t", H, hip, (knee - hip).angle() - (K - H).angle()], ["_s", K, knee, (ank - knee).angle() - (A - K).angle()], ["_p", A, ank, fa]]
	for q in parts:
		var tex = kimg("rig2_" + n + q[0])
		if tex == null:
			continue
		draw_set_transform_matrix(root * Transform2D(q[3], q[2]))
		draw_texture_rect(tex, Rect2(-q[1].x, -q[1].y, tex.get_width(), tex.get_height()), false, mod)


const K_R3_H: float = 431.0
const K_R3: Dictionary = {"hip": 134.0, "neck": Vector2(30, -145), "sh_f": Vector2(8, -109), "sh_b": Vector2(22, -106), "hand_f": Vector2(-13, 108), "hand_b": Vector2(-15, 105), "tail_at": Vector2(-52, -4), "leg_f_dx": 8.0, "leg_b_dx": -14.0}
const K_R3_PIVOT: Dictionary = {"torso": Vector2(0.57, 0.75), "head": Vector2(0.41, 0.94), "arm_f": Vector2(0.78, 0.13), "arm_b": Vector2(0.74, 0.13), "tail": Vector2(0.91, 0.27), "leg_f": Vector2(0.51, 0.13), "leg_b": Vector2(0.48, 0.14), "knife": Vector2(0.13, 0.58), "board": Vector2(0.5, 0.5)}
const K_R3_ORDER: Array = ["tail", "leg_b", "leg_f", "arm_b", "torso", "head", "knife", "arm_f", "board"]


func _draw_rig3(at: Vector2, sc: Vector2, ph: float, walk: float, lunge: float, mod: Color, fall: float, seed: float) -> void:
	# the shield rat: a heavy stomping march behind its chopping board; it chops with the knife when blocked
	var R: Dictionary = K_R3
	var s1: float = sin(ph + 0.3 * sin(ph * 2.0)) * walk
	sc *= Vector2(1.0 + 0.03 * absf(cos(ph)) * walk, 1.0 - 0.04 * absf(cos(ph)) * walk)
	var tt: float = time + seed
	var br: float = sin(tt * 2.5) * (1.0 - walk)
	var bob: float = absf(s1) * 10.0 + br * 2.0
	var T: Dictionary = {}
	var tor: Transform2D = Transform2D(0.14 + 0.09 * s1 + br * 0.012 + lunge * 0.18, Vector2(0, -R["hip"] + bob))
	T["torso"] = tor
	T["head"] = tor * Transform2D(-0.05 + 0.16 * sin(ph * 2.0 - 0.7) * walk - br * 0.03 + 0.2 * _flinch, R["neck"])
	T["arm_f"] = tor * Transform2D(-0.35 + 0.28 * sin(ph + PI) * walk - 1.5 * maxf(0.0, lunge - 0.5) * 2.0 + 1.3 * minf(lunge, 0.5) * 2.0 - 1.3 * lunge, R["sh_f"])
	T["knife"] = T["arm_f"] * Transform2D(0.1 + 0.6 * lunge, R["hand_f"])
	var ab: float = -0.85 + 0.05 * s1
	T["arm_b"] = tor * Transform2D(ab, R["sh_b"])
	T["board"] = T["arm_b"] * Transform2D(-(0.10 + ab) + 0.06 * s1, Vector2(0.72, 1.0), 0.0, R["hand_b"])
	T["tail"] = tor * Transform2D(0.16 * sin(ph - 1.4) * walk + 0.08 * sin(tt * 2.0), R["tail_at"])
	T["leg_f"] = Transform2D(-0.38 * s1, Vector2(R["leg_f_dx"], -R["hip"] + bob * 0.3 - maxf(0.0, cos(ph)) * walk * 12.0))
	T["leg_b"] = Transform2D(0.38 * s1, Vector2(R["leg_b_dx"], -R["hip"] + bob * 0.3 - maxf(0.0, -cos(ph)) * walk * 12.0))
	var root: Transform2D = Transform2D((-1.5 * fall - 0.08 * _flinch) * signf(sc.x), sc, 0.0, _off + at + Vector2(-signf(sc.x) * 4.0 * _flinch, -absf(sc.y) * 60.0 * sin(fall * PI)))
	for n in K_R3_ORDER:
		var tex = kimg("rig3_" + n)
		if tex == null:
			continue
		var pv: Vector2 = K_R3_PIVOT[n]
		draw_set_transform_matrix(root * T[n])
		draw_texture_rect(tex, Rect2(-pv.x * (tex.get_width() - 16.0) - 8.0, -pv.y * (tex.get_height() - 16.0) - 8.0, tex.get_width(), tex.get_height()), false, mod)
	draw_set_transform(_off, 0.0, Vector2.ONE)


const K_R4_H: float = 360.0
const K_R4: Dictionary = {"hip": 72.0, "neck": Vector2(36, -150), "sh_f": Vector2(-53, -122), "sh_b": Vector2(70, -100), "hand": Vector2(-6, 100), "tail_at": Vector2(-100, -18), "leg_f_dx": -34.0, "leg_b_dx": 40.0}
const K_R4_PIVOT: Dictionary = {"torso": Vector2(0.5, 0.85), "head": Vector2(0.445, 0.878), "arm_f": Vector2(0.6, 0.15), "arm_b": Vector2(0.6, 0.15), "tail": Vector2(0.04, 0.35), "leg_f": Vector2(0.5, 0.12), "leg_b": Vector2(0.5, 0.12), "pan": Vector2(0.12, 0.5)}
const K_R4_ORDER: Array = ["tail", "leg_b", "leg_f", "arm_b", "pan", "torso", "head", "arm_f"]


func _draw_rig4(at: Vector2, sc: Vector2, ph: float, walk: float, lunge: float, mod: Color, fall: float, seed: float) -> void:
	# the fat cook: a heavy waddle that rocks from side to side, head lolling, frying pan held out; swings the pan when blocked
	var R: Dictionary = K_R4
	var s1: float = sin(ph) * walk
	var tt: float = time + seed
	var br: float = sin(tt * 4.0) * (1.0 - walk)
	var bob: float = absf(s1) * 12.0 + br * 3.0
	sc *= Vector2(1.0 + 0.04 * absf(cos(ph)) * walk, 1.0 - 0.05 * absf(cos(ph)) * walk)
	var T: Dictionary = {}
	var tor: Transform2D = Transform2D(0.14 * s1 + br * 0.01 + lunge * 0.15, Vector2(0, -R["hip"] + bob))
	T["torso"] = tor
	T["head"] = tor * Transform2D(-0.09 * s1 + 0.10 * sin(ph * 2.0 - 0.8) * walk - br * 0.04 + 0.18 * _flinch, R["neck"])
	T["arm_f"] = tor * Transform2D(0.15 + 0.45 * sin(ph + PI) * walk, R["sh_f"])
	T["arm_b"] = tor * Transform2D(-0.9 + 0.1 * s1 - 1.4 * lunge, R["sh_b"])
	T["pan"] = T["arm_b"] * Transform2D(0.75 + 0.5 * lunge, R["hand"])
	T["tail"] = tor * Transform2D(0.1 + 0.15 * sin(ph - 1.4) * walk + 0.06 * sin(tt * 2.0), Vector2(-1, 1), 0.0, R["tail_at"])
	T["leg_f"] = Transform2D(-0.3 * s1, Vector2(R["leg_f_dx"], -R["hip"] + bob * 0.3 - maxf(0.0, cos(ph)) * walk * 8.0))
	T["leg_b"] = Transform2D(0.3 * s1, Vector2(R["leg_b_dx"], -R["hip"] + bob * 0.3 - maxf(0.0, -cos(ph)) * walk * 8.0))
	var root: Transform2D = Transform2D((-1.5 * fall - 0.12 * _flinch) * signf(sc.x), sc, 0.0, _off + at + Vector2(0, -absf(sc.y) * 50.0 * sin(fall * PI)))
	for n in K_R4_ORDER:
		var tex = kimg("rig4_" + n)
		if n == "head" and _face != "":
			var ft = kimg("rig4_head" + _face)
			if ft != null:
				tex = ft
		if tex == null:
			continue
		var pv: Vector2 = K_R4_PIVOT[n]
		draw_set_transform_matrix(root * T[n])
		draw_texture_rect(tex, Rect2(-pv.x * tex.get_width(), -pv.y * tex.get_height(), tex.get_width(), tex.get_height()), false, mod)
	draw_set_transform(_off, 0.0, Vector2.ONE)


const K_R5_H: float = 350.0
const K_R5: Dictionary = {"hip": 55.0, "neck": Vector2(8, -160), "sh_f": Vector2(-52, -132), "sh_b": Vector2(72, -125), "bomb_at": Vector2(-85, -185), "tail_at": Vector2(-88, -17), "leg_f_dx": -30.0, "leg_b_dx": 38.0}
const K_R5_PIVOT: Dictionary = {"torso": Vector2(0.5, 0.88), "head": Vector2(0.4, 0.839), "arm_f": Vector2(0.6, 0.15), "arm_b": Vector2(0.6, 0.15), "tail": Vector2(0.05, 0.3), "leg_f": Vector2(0.5, 0.12), "leg_b": Vector2(0.5, 0.12), "bomb": Vector2(0.45, 0.55)}
const K_R5_ORDER: Array = ["tail", "bomb", "leg_b", "leg_f", "arm_b", "torso", "head", "arm_f"]


func _draw_rig5(at: Vector2, sc: Vector2, ph: float, walk: float, lunge: float, mod: Color, fall: float, seed: float) -> void:
	# the bomber: a frantic hunched scurry, arms pumping, the lit bomb bouncing on its back a beat behind
	var R: Dictionary = K_R5
	var s1: float = sin(ph + 0.3 * sin(ph * 2.0)) * walk
	var tt: float = time + seed
	var br: float = sin(tt * 6.0) * (1.0 - walk)
	var bob: float = absf(s1) * 10.0 + br * 2.0
	var T: Dictionary = {}
	var tor: Transform2D = Transform2D(0.22 + 0.05 * s1 + br * 0.01 + lunge * 0.2, Vector2(0, -R["hip"] + bob))
	T["torso"] = tor
	T["head"] = tor * Transform2D(-0.15 + 0.12 * sin(ph * 2.0 - 0.8) * walk + 0.18 * _flinch, R["neck"])
	T["arm_f"] = tor * Transform2D(-0.3 + 0.7 * sin(ph + PI) * walk - lunge, R["sh_f"])
	T["arm_b"] = tor * Transform2D(-0.3 - 0.7 * sin(ph + PI) * walk - lunge, R["sh_b"])
	T["bomb"] = tor * Transform2D(-0.22 + 0.10 * sin(ph * 2.0 - 1.2) * walk + 0.04 * sin(tt * 9.0), R["bomb_at"] + Vector2(0, -absf(sin(ph - 0.6)) * 8.0 * walk))
	T["tail"] = tor * Transform2D(0.1 + 0.2 * sin(ph - 1.4) * walk, Vector2(-1, 1), 0.0, R["tail_at"])
	T["leg_f"] = Transform2D(-0.5 * s1, Vector2(R["leg_f_dx"], -R["hip"] + bob * 0.3 - maxf(0.0, cos(ph)) * walk * 10.0))
	T["leg_b"] = Transform2D(0.5 * s1, Vector2(R["leg_b_dx"], -R["hip"] + bob * 0.3 - maxf(0.0, -cos(ph)) * walk * 10.0))
	var root: Transform2D = Transform2D((-1.5 * fall - 0.15 * _flinch) * signf(sc.x), sc, 0.0, _off + at + Vector2(0, -absf(sc.y) * 50.0 * sin(fall * PI)))
	for n in K_R5_ORDER:
		var tex = kimg("rig5_" + n)
		if n == "head" and _face != "":
			var ft = kimg("rig5_head" + _face)
			if ft != null:
				tex = ft
		if tex == null:
			continue
		var pv: Vector2 = K_R5_PIVOT[n]
		draw_set_transform_matrix(root * T[n])
		draw_texture_rect(tex, Rect2(-pv.x * tex.get_width(), -pv.y * tex.get_height(), tex.get_width(), tex.get_height()), false, mod)
	draw_set_transform(_off, 0.0, Vector2.ONE)


func _draw_cat_rig(at: Vector2, sc: Vector2, ph: float, walk: float, u: float, seed: float) -> void:
	# samurai cook: low guard with the rolling pin held upright, a flourish now and then, and a strike with
	# a crouch, a dash, a held pose and a wobbly recovery. Squash and stretch carry the weight.
	var R: Dictionary = K_CRIG
	var idle: float = 1.0 - walk
	var s1: float = sin(ph + 0.3 * sin(ph * 2.0)) * walk
	var tt: float = time + seed
	var br: float = sin(tt * 3.0) * idle
	var lean: float = lerpf(0.16, 0.30, walk)
	var armf: float = lerpf(-0.95, -0.55, walk)
	var pin: float = lerpf(-0.55, -0.15, walk)
	var armb: float = lerpf(-0.9, -0.7, walk)
	var legf: float = -0.25 * idle
	var legb: float = 0.25 * idle
	var drop: float = 6.0 * idle
	var sq: Vector2 = Vector2.ONE
	var fwd: float = 0.0
	var head: float = 0.0
	var fl: float = fmod(tt, 4.5) / 0.55
	if idle > 0.9 and u <= 0.0 and fl < 1.0:
		pin += TAU * smoothstep(0.0, 1.0, fl)
		head += 0.12 * sin(fl * PI)
	if u > 0.0:
		if u < 0.30:
			var k: float = smoothstep(0.0, 1.0, u / 0.30)
			lean = lerpf(lean, -0.22, k)
			armf = lerpf(armf, -2.3, k)
			pin = lerpf(pin, 0.3, k)
			sq = Vector2(lerpf(1.0, 1.08, k), lerpf(1.0, 0.86, k))
			head = 0.12 * k
			legf = lerpf(legf, -0.1, k)
		elif u < 0.42:
			var k2: float = smoothstep(0.0, 1.0, (u - 0.30) / 0.12)
			lean = lerpf(-0.22, 0.42, k2)
			armf = lerpf(-2.3, -1.3, k2)
			pin = lerpf(0.3, 1.13, k2)
			sq = Vector2(lerpf(1.08, 0.94, k2), lerpf(0.86, 1.1, k2))
			fwd = 22.0 * k2
			head = lerpf(0.12, -0.25, k2)
			legf = lerpf(-0.1, -0.55, k2)
			legb = lerpf(0.25, 0.5, k2)
		elif u < 0.70:
			var hk: float = (u - 0.42) / 0.28
			lean = 0.42 + sin(hk * 25.0) * 0.012
			armf = -1.3
			pin = 1.13
			sq = Vector2(0.98, 1.04)
			fwd = 22.0
			head = -0.25 + 0.1 * sin(hk * TAU) * (1.0 - hk)
			legf = -0.55
			legb = 0.5
		else:
			var k3: float = (u - 0.70) / 0.30
			var e3: float = smoothstep(0.0, 1.0, k3)
			var wob: float = 0.16 * sin(k3 * 16.0) * (1.0 - k3)
			lean = lerpf(0.42, 0.16, e3) + wob
			armf = lerpf(-1.3, -0.95, e3)
			pin = lerpf(1.13, -0.55, e3)
			fwd = 22.0 * (1.0 - e3)
			head = -wob * 1.4
			legf = lerpf(-0.55, -0.25, e3)
			legb = lerpf(0.5, 0.25, e3)
			sq = Vector2(1.0, 1.0 + 0.04 * sin(k3 * 16.0) * (1.0 - k3))
	var bob: float = -absf(s1) * R["bob"] + br * 1.5 + drop
	var T: Dictionary = {}
	var tor: Transform2D = Transform2D(lean + br * 0.012, Vector2(fwd, -R["hip"] + bob))
	T["torso"] = tor
	T["head"] = tor * Transform2D(R["head_rot"] - lean * 0.6 + head + 0.05 * sin(ph * 2.0 + 0.8) * walk - br * 0.02, R["neck"])
	T["arm_f"] = tor * Transform2D(armf + 0.12 * sin(ph + PI) * walk + br * 0.03, R["sh_f"])
	T["pin"] = T["arm_f"] * Transform2D(pin + br * 0.05, R["hand_f"])
	T["arm_b"] = tor * Transform2D(armb + 0.06 * s1, R["sh_b"])
	T["lid"] = T["arm_b"] * Transform2D(-(lean + armb), Vector2(R["lid_sx"], 1.0), 0.0, R["hand_b"])
	T["tail"] = tor * Transform2D(0.2 * sin(ph - 1.0) * walk + 0.14 * sin(tt * 2.2) * idle - lean * 0.5, R["tail_at"])
	T["leg_f"] = Transform2D(-0.6 * s1 + legf, Vector2(R["leg_f_dx"] + fwd * 0.9, -R["hip"] + bob * 0.4 + drop * 0.6 - maxf(0.0, cos(ph)) * walk * 8.0))
	T["leg_b"] = Transform2D(0.6 * s1 + legb, Vector2(R["leg_b_dx"] + fwd * 0.3, -R["hip"] + bob * 0.4 + drop * 0.6 - maxf(0.0, -cos(ph)) * walk * 8.0))
	var root: Transform2D = Transform2D(0.0, sc * sq, 0.0, _off + at)
	for n in K_CRIG_ORDER:
		var tex = kimg("rigd_" + n)
		if tex == null:
			continue
		var pv: Vector2 = K_CRIG_PIVOT[n]
		draw_set_transform_matrix(root * T[n])
		draw_texture_rect(tex, Rect2(-pv.x * (tex.get_width() - 16.0) - 8.0, -pv.y * (tex.get_height() - 16.0) - 8.0, tex.get_width(), tex.get_height()), false)
	draw_set_transform(_off, 0.0, Vector2.ONE)
	if u > 0.30 and u < 0.58:
		# the cut: a white crescent that flashes in front of the cat and fades
		var ca: float = 1.0 - (u - 0.30) / 0.28
		var cc: Vector2 = at + Vector2(sc.x * 150.0, -sc.y * 190.0)
		var a0: float = -1.5 if sc.x > 0.0 else PI + 1.5
		var a1: float = 0.9 if sc.x > 0.0 else PI - 0.9
		draw_arc(cc, absf(sc.y) * 200.0, a0, a1, 18, Color(1, 1, 1, 0.85 * ca), 7.0 * ca + 1.0, true)
		draw_arc(cc, absf(sc.y) * 170.0, a0 * 0.8 + a1 * 0.2, a1, 14, Color(1.0, 0.95, 0.7, 0.6 * ca), 4.0 * ca + 1.0, true)


func _draw_kcat(c: Dictionary) -> void:
	if kimg("rigd_head") != null and (c.get("view", "s") == "s" or not c["moving"] or c["atk"] > 0.0):
		var p0: Vector2 = c["pos"]
		var rs: float = 100.0 * K_UNIT / K_CRIG_H
		ell(p0 + Vector2(0, 8), 18.0, 8.0, Color(0, 0, 0, 0.4))
		var fc0: float = c.get("fs", c["face"])
		fc0 = -1.0 if c["face"] < 0.0 else 1.0
		var cv: Array = kwalk("catv")
		if cv.size() > 0:
			# drawn walk frames; standing frame at the post, a short lunge with a lean when striking
			var ch: float = 100.0 * K_UNIT
			if kimg("k3_cat") != null:
				cv = [kimg("k3_cat")]
				ch = 46.0
			var ci2 = cv[0]
			if c["moving"]:
				ci2 = cv[int(c["d"] / (ch * 0.45) * cv.size()) % cv.size()]
			var ap: float = sin(clampf(1.0 - c["atk"] / 0.75, 0.0, 1.0) * PI) if c["atk"] > 0.0 else 0.0
			var ca2: Array = [] if kimg("k3_cat") != null else kwalk("cata")
			if ca2.size() > 0 and c["atk"] > 0.0:
				ci2 = ca2[mini(ca2.size() - 1, int((1.0 - c["atk"] / 0.75) * ca2.size()))]
				ch = ch * ci2.get_height() / float(cv[0].get_height())
				ap = 0.0
			var cw2: float = ch * ci2.get_width() / float(ci2.get_height())
			draw_set_transform(_off + p0 + Vector2(fc0 * 12.0 * ap, 10.0), fc0 * 0.22 * ap, Vector2(fc0, 1.0))
			draw_texture_rect(ci2, Rect2(-cw2 * 0.5, -ch, cw2, ch), false, Color(0.75, 1.0, 0.6) if garlic_t > 0.0 else Color.WHITE)
			draw_set_transform(_off, 0.0, Vector2.ONE)
		else:
			_draw_cat_rig(p0 + Vector2(0, 10.0), Vector2(fc0 * rs, rs), c["d"] / (100.0 * K_UNIT * 0.6) * TAU, c.get("wk", 0.0), (1.0 - c["atk"] / 0.75) if c["atk"] > 0.0 else 0.0, c["post"].x * 0.37)
		if c["hp"] < c["max"]:
			var bw0: float = 26.0
			var y0: float = p0.y - 86.0 * K_UNIT - 4.0
			_hpbar(c, p0.x, y0, bw0 + 6.0, true)
		return
	var wk: Array = kwalk("cat")
	var at: Array = kwalk("cata")
	if wk.is_empty():
		return
	var img = wk[0]
	var flipx: float = c["face"]
	var h: float = 82.0 * K_UNIT
	if c["atk"] > 0.0 and at.size() > 0:
		img = at[mini(at.size() - 1, int((1.0 - c["atk"] / 0.75) * at.size()))]
		h *= 1.16
	elif c["moving"]:
		var cv: Array = kwalk("cat" + c.get("view", "s")) if c.get("view", "s") != "s" else []
		if cv.size() > 0:
			wk = cv
			flipx = 1.0
		img = wk[int(c["d"] / (h * 0.9) * wk.size()) % wk.size()]
	var w: float = h * img.get_width() / float(img.get_height())
	var p: Vector2 = c["pos"]
	ell(p + Vector2(0, 8), w * 0.34, 7.0, Color(0, 0, 0, 0.28))
	draw_set_transform(_off + p + Vector2(0, 10.0), 0.0, Vector2(flipx, 1.0))
	draw_texture_rect(img, Rect2(-w * 0.5, -h, w, h), false)
	draw_set_transform(_off, 0.0, Vector2.ONE)
	if c["hp"] < c["max"]:
		var bw: float = 26.0
		var y: float = p.y - 82.0 * K_UNIT - 4.0
		draw_rect(Rect2(p.x - bw * 0.5 - 1, y - 1, bw + 2, 6), Color("2b1a0e"))
		draw_rect(Rect2(p.x - bw * 0.5, y, bw, 4), Color("7a1f1a"))
		draw_rect(Rect2(p.x - bw * 0.5, y, bw * clampf(c["hp"] / c["max"], 0.0, 1.0), 4), Color("6fd13f"))


func _draw_ktower(t: Dictionary) -> void:
	var sp: Vector2 = spots[t["spot"]]
	var sm: Color = Color(0.4, 0.38, 0.4) if t.get("stun", 0.0) > 0.0 else Color(1, 1, 1)
	var kd: Array = K_TOWERS[t["k"]]
	var img = kimg(kd[2])
	if img == null:
		return
	if t.get("bt", 0.0) > 0.0:
		# rises out of the pan from the bottom up, with a progress bar over it
		var pr: float = 1.0 - t["bt"] / K_BUILD_T
		var ci9 = kimg("tf_rock_w0") if t["k"] == "rock" else img
		var bh: float = K_TOWERS[t["k"]][4] * K_TW
		var bw: float = bh * ci9.get_width() / float(ci9.get_height())
		var wob: float = sin(time * 40.0) * 1.5
		draw_texture_rect(ci9, Rect2(sp.x - bw * 0.5 + wob, sp.y + 50.0 - bh, bw, bh), false, Color(0.12, 0.08, 0.05, 0.3))
		draw_texture_rect_region(ci9, Rect2(sp.x - bw * 0.5 + wob, sp.y + 50.0 - bh * pr, bw, bh * pr), Rect2(0, ci9.get_height() * (1.0 - pr), ci9.get_width(), ci9.get_height() * pr))
		var by: float = sp.y - bh - 4.0
		draw_rect(Rect2(sp.x - 34, by - 2, 68, 12), Color("2b1a0e"))
		draw_rect(Rect2(sp.x - 31, by + 1, 62.0 * pr, 6), Color("ffd23a"))
		return
	var top = kturret(t["k"])
	if top != null:
		var td: Array = K_TT[t["k"]]
		var th0: float = kth(t)
		var tw0: float = th0 * img.get_width() / float(img.get_height())
		var base = kimg("tb_" + t["k"])
		var a: float = kang(t)
		var tl: float = td[0] * th0
		var thh: float = tl * top.get_height() / float(top.get_width())
		# only the barrel moves: it swivels after its target and kicks back along its own axis when it fires
		var rec: float = sin(clampf((t["anim"] - 0.33) / 0.12, 0.0, 1.0) * PI) * 7.0
		var mir: Vector2 = Vector2(1, -1) if cos(a) < 0.0 else Vector2.ONE
		var pv: Vector2 = kpivot(t)
		var rc: Rect2 = Rect2(-td[1].x * tl - rec, -td[1].y * thh, tl, thh)
		var brect: Rect2 = Rect2(sp.x - tw0 * 0.5, sp.y + 16.0 - th0, tw0, th0)
		ell(sp + Vector2(5, 12), tw0 * 0.46, 14, Color(0, 0, 0, 0.28))
		if not td[5] and base != null:
			draw_texture_rect(base, brect, false, sm)
		draw_set_transform(_off + pv, a, mir)
		draw_texture_rect(top, rc, false, sm)
		draw_set_transform(_off, 0.0, Vector2.ONE)
		if td[5] and base != null:
			draw_texture_rect(base, brect, false, sm)
		for l in t["lvl"]:
			var c2 := sp + Vector2(-12 * (t["lvl"] - 1) * 0.5 + 12 * l, 36)
			draw_circle(c2, 6.0, Color("2b1a0e"))
			draw_circle(c2, 4.0, Color("ffd76a"))
		return
	var th: float = kd[4] * K_TW * (1.0 + 0.1 * (t["lvl"] - 1))
	var sx: float = kpop(t)
	var sy: float = sx
	var drop: float = 0.0
	# towers are buildings: they never slide, squash or mirror. Shots and smoke carry the action.
	var kick: float = 0.0
	var dirx: float = 1.0 if kd[3] == 0 else kface(t["spot"]) * kd[3]
	var ff: Array = kwalk(kd[2].replace("tw_", "tf_"))
	if ff.size() >= 3:
		# loaded -> arm up as the shot leaves -> empty spoon while it reloads -> loaded again
		var since: float = time - t.get("shot_t", -99.0)
		var rate2: float = TOWERS[t["k"]]["rate"]
		img = ff[1] if since < 0.14 else (ff[2] if since < rate2 * 0.55 else ff[0])
		th *= 1.15
	var tw2: float = th * img.get_width() / float(img.get_height())
	ell(sp + Vector2(5, 12), tw2 * 0.46, 14, Color(0, 0, 0, 0.28))
	draw_set_transform(_off + sp + Vector2(-kick * t.get("side", 1.0), 50.0 + drop), 0.0, Vector2(sx * dirx, sy))
	draw_texture_rect(img, Rect2(-tw2 * 0.5, -th, tw2, th), false, sm)
	draw_set_transform(_off, 0.0, Vector2.ONE)
	for l in t["lvl"]:
		var c := sp + Vector2(-12 * (t["lvl"] - 1) * 0.5 + 12 * l, 58)
		draw_circle(c, 6.0, Color("2b1a0e"))
		draw_circle(c, 4.0, Color("ffd76a"))


func _draw_kfoe(e: Dictionary) -> void:
	var kd: Array = K_FOES[e["k"]]
	var img = kimg(kd[0])
	if img == null:
		return
	var p: Vector2 = e["pos"]
	var h: float = kd[1] * K_UNIT
	var w: float = h * img.get_width() / float(img.get_height())
	var dirx: float = -1.0 if e["face"] < 0.0 else 1.0
	var mod: Color = kd[2]
	var wk: Array = kwalk(kd[0])
	var vw2: String = e.get("view", "s")
	# hand-animated walk frames (cut from a generated clip) replace the parts rig when present
	var k3 = kimg("k3_" + kd[0])
	var vid: bool = k3 != null or kwalk(kd[0] + "v").size() > 0
	if vid:
		wk = [k3] if k3 != null else kwalk(kd[0] + "v")
		if k3 != null and kwalk("k3_" + kd[0]).size() > 0:
			wk = kwalk("k3_" + kd[0])
			# walking toward or away from the camera uses its own drawn cycle; fighting rats stay side on
			var dv3: Array = kwalk("k3_" + kd[0] + vw2) if vw2 != "s" else []
			if dv3.size() > 0 and not e["dead"] and e.get("blk") == null and not e.has("eat"):
				wk = dv3
				dirx = 1.0
		vw2 = "s"
	var rig2: bool = kd[0] == "r1" and not vid and kimg("rig2_head") != null
	var rig3: bool = kd[0] == "r3" and not vid and kimg("rig3_head") != null
	var rig4: bool = kd[0] == "r4" and not vid and kimg("rig4_head") != null
	var rig5: bool = kd[0] == "r5" and not vid and kimg("rig5_head") != null
	if rig3 or rig4 or rig5:
		vw2 = "s"
		var du3: float = clampf(e["die_t"] / 0.45, 0.0, 1.0) if e["dead"] else 0.0
		var g3: float = 1.0 if e["dead"] or e["born"] >= 0.25 else 0.4 + 0.6 * (e["born"] / 0.25)
		var m3: Color = kd[2]
		if e["dead"]:
			m3.a = 1.0 - du3 * du3 * du3
		elif e["slow_t"] > 0.0:
			m3 = m3 * Color(0.7, 0.88, 1.0)
		elif e["burn_t"] > 0.0:
			m3 = m3 * Color(1.0, 0.72, 0.6)
		var rs4: float = kd[1] * K_UNIT * 1.3 / (K_R4_H if rig4 else (K_R5_H if rig5 else K_R3_H)) * g3
		if not e["dead"]:
			ell(p + Vector2(0, 8), kd[1] * K_UNIT * (0.6 if rig4 else 0.4), 9.0 if rig4 else 7.0, Color(0, 0, 0, 0.36))
		var f3: float = e.get("fs", dirx)
		f3 = dirx
		_flinch = 0.0 if e["dead"] else sin(clampf(e["hit"] / 0.14, 0.0, 1.0) * PI)
		if e["hit"] > 0.0:
			e["face_hit"] = time + 0.32
		_face = ""
		if e["dead"] or time < e.get("face_hit", 0.0):
			_face = "_hit"
		elif (e.has("eat") and not e.has("ate")) or e.get("lunge", 0.0) > 0.0:
			_face = "_bite"
		if rig5:
			if not e["dead"]:
				_draw_rig5(p + Vector2(0, 10.0), Vector2(f3 * rs4, rs4), e["d"] / (kd[1] * K_UNIT * 0.45) * TAU + e["ph"], e.get("wk", 1.0), sin(clampf(e.get("lunge", 0.0) / 0.2, 0.0, 1.0) * PI), m3, 0.0, e["ph"])
		elif rig4:
			_draw_rig4(p + Vector2(0, 10.0), Vector2(f3 * rs4, rs4), e["d"] / (kd[1] * K_UNIT * 0.5) * TAU + e["ph"], 0.0 if e["dead"] else e.get("wk", 1.0), sin(clampf(e.get("lunge", 0.0) / 0.2, 0.0, 1.0) * PI), m3, minf(1.0, du3 * 1.6), e["ph"])
		else:
			_draw_rig3(p + Vector2(0, 10.0), Vector2(f3 * rs4, rs4), e["d"] / (kd[1] * K_UNIT * 0.62) * TAU + e["ph"], 0.0 if e["dead"] else e.get("wk", 1.0), sin(clampf(e.get("lunge", 0.0) / 0.2, 0.0, 1.0) * PI), m3, minf(1.0, du3 * 1.6), e["ph"])
		if e["dead"]:
			return
		var hh3: float = kd[1] * K_UNIT * 1.3
		if e.has("carry") and kimg("cheese") != null:
			var cs3: float = clampf(hh3 * 0.6, 26.0, 52.0)
			draw_texture_rect(kimg("cheese"), Rect2(p.x - cs3 * 0.5, p.y - hh3 - cs3 * 0.5, cs3, cs3), false)
		if e["hp"] < e["max"]:
			var bw3: float = clampf(hh3 * 0.45, 18.0, 56.0)
			var y3: float = p.y - hh3 - 2.0
			_hpbar(e, p.x, y3, bw3 + 8.0, false)
		return
	if rig2:
		vw2 = "s"
		if e["dead"]:
			var du2: float = clampf(e["die_t"] / 0.45, 0.0, 1.0)
			mod.a = 1.0 - du2 * du2 * du2
			var rs2: float = kd[1] * K_UNIT * 1.35 / K_R2_H
			_flinch = 0.0
			_draw_rig2(p + Vector2(0, 10.0), Vector2(dirx * rs2, rs2), e["d"] / (kd[1] * K_UNIT * 0.634) * TAU + e["ph"], 0.0, 0.0, mod, minf(1.0, du2 * 1.6), e["ph"])
			return
	if vw2 != "s" and not e["dead"]:
		var dw: Array = kwalk(kd[0] + vw2)
		if dw.size() > 0:
			wk = dw
			dirx = 1.0
	if wk.size() > 0:
		img = wk[0]
		h *= 1.06
		if vid:
			h = kd[1] * K_UNIT * (1.38 if kd[0] == "r1" else 1.32)
			if k3 != null:
				h = K3_H[kd[0]][0] * kd[1] / K3_H[kd[0]][1] * wk[0].get_height() / float(k3.get_height())
		w = h * img.get_width() / float(img.get_height())
	if e["dead"]:
		if vid and kd[0] == "r5":
			return
		var du: float = clampf(e["die_t"] / 0.45, 0.0, 1.0)
		mod.a = 1.0 - du * du
		draw_set_transform(_off + p + Vector2(0, 10.0), dirx * -1.45 * minf(1.0, du * 2.2), Vector2(dirx, 1.0))
		draw_texture_rect(img, Rect2(-w * 0.5, -h, w, h), false, mod)
		draw_set_transform(_off, 0.0, Vector2.ONE)
		return
	var grow: float = 1.0
	if e["born"] < 0.25:
		grow = 0.4 + 0.6 * (e["born"] / 0.25)
	if e["slow_t"] > 0.0:
		ell(p + Vector2(0, 8), w * 0.5, h * 0.14, Color(0.8, 0.92, 1.0, 0.55))
	ell(p + Vector2(0, 8), w * 0.36, maxf(6.0, h * 0.09), Color(0, 0, 0, 0.28))
	# one walk cycle per 1.2 body heights travelled, so feet never slide
	var cyc: float = e["d"] / (h * 0.95) + e["ph"]
	var ph: float = cyc * TAU
	var hop: float = absf(sin(ph)) * h * 0.035
	var tilt: float = sin(ph) * 0.03
	var sx: float = 1.0
	var sy: float = 1.0
	if e["k"] == "runner" or e["k"] == "swarm":
		cyc = e["d"] / (h * 2.6) + e["ph"]
		ph = cyc * TAU
		tilt = sin(ph) * 0.07
		sx = 1.0 + 0.07 * sin(ph)
		hop = absf(sin(ph)) * h * 0.14
	# rats keep their shape when hit; the impact effect shows the hit
	if e["slow_t"] > 0.0:
		mod = mod * Color(0.7, 0.88, 1.0)
	elif e["burn_t"] > 0.0:
		mod = mod * Color(1.0, 0.72, 0.6)
	if wk.size() > 0:
		# drawn walk cycle: the legs do the work, so only a hint of extra motion
		img = wk[int(cyc * wk.size()) % wk.size()]
		# weight shift on top of the drawn frames: dip and squash on each footfall, a slight sway
		hop = absf(sin(cyc * TAU)) * h * 0.045
		tilt = sin(cyc * TAU) * 0.035
		sx = 1.0 + 0.025 * cos(cyc * TAU * 2.0)
		sy = 1.0 - 0.025 * cos(cyc * TAU * 2.0)
		if vid:
			# the drawn frames carry all the motion; one loop per 0.8 body heights keeps the feet from sliding
			cyc = e["d"] / (h * (0.8 if kd[0] == "r1" else 0.45)) + floor(e["ph"])
			if k3 != null:
				# one gallop cycle carries the rat about two and a half body heights
				# small-step walk: one cycle of the drawn frames covers about half a body length, so feet stay put on the floor
				cyc = e["d"] / (K3_H[kd[0]][0] * kd[1] / K3_H[kd[0]][1] * 0.9) + e["ph"]
			img = wk[int(cyc * wk.size()) % wk.size()]
			if e.get("blk") != null or (e.has("eat") and not e.has("ate")):
				img = wk[0]
			# drawn attack frames, when this rat has them
			var ak: Array = [] if k3 != null else kwalk(kd[0] + "a")
			if ak.size() > 0 and e.get("atk_t", 0.0) > 0.0:
				img = ak[mini(ak.size() - 1, int((1.0 - e["atk_t"] / 0.6) * ak.size()))]
				h = h * img.get_height() / float(wk[0].get_height())
				w = h * img.get_width() / float(img.get_height())
			hop = 0.0
			tilt = 0.0
			sx = 1.0
			sy = 1.0
			if k3 != null and wk.size() == 1 and e.get("blk") == null and not e.has("eat"):
				hop = absf(sin(cyc * TAU)) * h * 0.07
				tilt = sin(cyc * TAU) * 0.05
	var lg: float = sin(clampf(e.get("lunge", 0.0) / 0.2, 0.0, 1.0) * PI) * 9.0 * dirx
	if vid and k3 == null and kwalk(kd[0] + "a").size() > 0:
		lg = 0.0
	if rig2:
		var rs3: float = kd[1] * K_UNIT * 1.35 / K_R2_H * grow
		var f2: float = e.get("fs", dirx)
		f2 = dirx
		_flinch = sin(clampf(e["hit"] / 0.14, 0.0, 1.0) * PI)
		_draw_rig2(p + Vector2(0, 10.0), Vector2(f2 * rs3, rs3), e["d"] / (kd[1] * K_UNIT * 0.634) * TAU + e["ph"], e.get("wk", 1.0), sin(clampf(e.get("lunge", 0.0) / 0.2, 0.0, 1.0) * PI), mod, 0.0, e["ph"])
	elif kd[0] == "r1" and not vid and vw2 == "s" and kimg("rig1_head") != null:
		var rs: float = h / K_RIG_H * grow
		_draw_rig(p + Vector2(0, 10.0), Vector2(dirx * rs, rs), cyc * TAU, e.get("wk", 1.0), sin(clampf(e.get("lunge", 0.0) / 0.2, 0.0, 1.0) * PI), mod)
	else:
		draw_set_transform(_off + p + Vector2(lg, 10.0 - hop), tilt * dirx, Vector2(sx * dirx * grow, sy * grow))
		draw_texture_rect(img, Rect2(-w * 0.5, -h, w, h), false, mod)
		draw_set_transform(_off, 0.0, Vector2.ONE)
	var chz = kimg("cheese")
	if e.has("carry") and chz != null:
		var cs2: float = clampf(h * 0.75, 26.0, 52.0)
		var cp2: Vector2 = p + Vector2(-dirx * h * 0.1, -h * 1.02 - hop + 2.0 * sin(cyc * TAU * 2.0))
		draw_texture_rect(chz, Rect2(cp2.x - cs2 * 0.5, cp2.y - cs2 * 0.6, cs2, cs2), false)
	elif e.has("carry"):
		var cz: float = clampf(h * 0.42, 16.0, 34.0)
		var cc: Vector2 = p + Vector2(-dirx * h * 0.12, -h * 0.98 - cz * 0.3 - hop + 2.0 * sin(cyc * TAU * 2.0))
		var wedge := PackedVector2Array([cc + Vector2(-cz, cz * 0.45), cc + Vector2(cz, cz * 0.45), cc + Vector2(cz, -cz * 0.1), cc + Vector2(-cz * 0.2, -cz * 0.7)])
		var rim := PackedVector2Array()
		for q2 in wedge:
			rim.append(cc + (q2 - cc) * 1.18)
		draw_colored_polygon(rim, Color("2b1a0e"))
		draw_colored_polygon(wedge, Color("ffcf3a"))
		draw_colored_polygon(PackedVector2Array([wedge[0], wedge[1], cc + Vector2(cz, cz * 0.18), cc + Vector2(-cz, cz * 0.18)]), Color("f0a826"))
		draw_circle(cc + Vector2(cz * 0.3, cz * 0.02), cz * 0.14, Color("d98c1a"))
		draw_circle(cc + Vector2(-cz * 0.25, cz * 0.1), cz * 0.1, Color("d98c1a"))
	if e["hp"] < e["max"]:
		var bw: float = clampf(h * 0.5, 18.0, 56.0)
		var y: float = p.y - h - 2.0
		_hpbar(e, p.x, y, bw + 8.0, false)


func _pill(x: float, y: float, w: float, h: float, col: Color) -> void:
	# a bar with round ends
	if w <= 0.5:
		return
	var r: float = h * 0.5
	if w <= h:
		draw_circle(Vector2(x + w * 0.5, y + r), w * 0.5, col)
		return
	draw_rect(Rect2(x + r, y, w - h, h), col)
	draw_circle(Vector2(x + r, y + r), r, col)
	draw_circle(Vector2(x + w - r, y + r), r, col)


func _hpbar(o: Dictionary, cx: float, y: float, w: float, friendly: bool) -> void:
	# round health bar: colour runs green -> yellow -> red, the part just lost stays white for a moment and drains,
	# the bar gives a little jump when hit and fades away when nothing has happened for a while
	var r: float = clampf(o["hp"] / o["max"], 0.0, 1.0)
	var lag: float = o.get("hp_s", 1.0)
	if r < o.get("hp_r", 1.0) - 0.001:
		o["hp_hit"] = time
	o["hp_r"] = r
	lag = maxf(r, lag - get_process_delta_time() * 0.55) if time - o.get("hp_hit", -9.0) > 0.25 else maxf(r, lag)
	o["hp_s"] = lag
	var since: float = time - o.get("hp_hit", -9.0)
	var a: float = clampf(1.0 - (since - 3.0) / 0.6, 0.0, 1.0)
	if a <= 0.0:
		return
	var jump: float = maxf(0.0, 1.0 - since / 0.15)
	var h: float = 7.0 + 2.0 * jump
	w *= 1.0 + 0.12 * jump
	var x: float = cx - w * 0.5
	y -= 2.0 + 3.0 * jump
	_pill(x - 2.0, y - 2.0, w + 4.0, h + 4.0, Color(0.13, 0.07, 0.04, 0.95 * a))
	_pill(x, y, w, h, Color(0.32, 0.12, 0.1, a))
	_pill(x, y, w * lag, h, Color(1.0, 0.97, 0.85, a))
	var col: Color = Color("5fd1ff") if friendly else (Color("79d93f").lerp(Color("ffd23a"), clampf((1.0 - r) / 0.5, 0.0, 1.0)) if r > 0.5 else Color("ffd23a").lerp(Color("f0503a"), clampf((0.5 - r) / 0.35, 0.0, 1.0)))
	col.a = a
	_pill(x, y, w * r, h, col)
	if w * r > h:
		draw_rect(Rect2(x + h * 0.5, y + 1.0, w * r - h, 2.0), Color(1, 1, 1, 0.45 * a))


func _draw_tower(t: Dictionary) -> void:
	if kitchen:
		_draw_ktower(t)
		return
	var sp: Vector2 = spots[t["spot"]]
	var d: Dictionary = TOWERS[t["k"]]
	var img = tw(d["imgs"][t["lvl"] - 1])
	ell(sp + Vector2(4, 8) * ES, 54 * ES, 20 * ES, Color(0, 0, 0, 0.25))
	if img != null:
		var th: float = minf(122.0, 116.0 * img.get_height() / float(img.get_width())) * ES
		var sq: float = sin(t["anim"] / 0.26 * PI)
		var sx: float = 1.0 + 0.08 * sq
		var sy: float = 1.0 - 0.12 * sq
		var drop: float = 0.0
		if t["born"] < 0.22:
			drop = -260.0 * (1.0 - t["born"] / 0.22)
		elif t["born"] < 0.42:
			var bb: float = sin((t["born"] - 0.22) / 0.2 * PI)
			sx *= 1.0 + 0.16 * bb
			sy *= 1.0 - 0.2 * bb
		if t["pop"] > 0.0:
			var pp2: float = sin(t["pop"] / 0.35 * PI)
			sx *= 1.0 + 0.14 * pp2
			sy *= 1.0 + 0.18 * pp2
		var tw2: float = th * img.get_width() / float(img.get_height()) * sx
		var foot: Vector2 = sp + Vector2(0, 26 * ES + drop)
		draw_texture_rect(img, Rect2(foot.x - tw2 * 0.5, foot.y - th * sy, tw2, th * sy), false)
	else:
		draw_rect(Rect2(sp.x - 34, sp.y - 80, 68, 100), Color("2b1a0e"))
		draw_rect(Rect2(sp.x - 29, sp.y - 75, 58, 90), Color("b9bec6"))
	for l in t["lvl"]:
		var c := sp + Vector2(-12 * (t["lvl"] - 1) * 0.5 + 12 * l - 0.0, 34 * ES)
		draw_circle(c, 6.0, Color("2b1a0e"))
		draw_circle(c, 4.0, Color("ffd76a"))


func _draw_foe(e: Dictionary) -> void:
	if kitchen:
		_draw_kfoe(e)
		return
	var f: Dictionary = FOES[e["k"]]
	var p: Vector2 = e["pos"]
	var h: float = f["h"] * ES
	var flip: bool = e["face"] < 0.0
	if e["dead"]:
		var dfr: Array = frames(f["mon"], "die")
		var a: float = clampf(1.2 - e["die_t"] / 0.5, 0.0, 1.0)
		if dfr.size() > 0:
			sprite(dfr[mini(dfr.size() - 1, int(e["die_t"] / 0.45 * dfr.size()))], p + Vector2(0, 14), h, flip, Color(1, 1, 1, a))
		return
	if e["born"] < 0.25:
		h *= 0.4 + 0.6 * (e["born"] / 0.25)
	if e["slow_t"] > 0.0:
		ell(p + Vector2(0, 12), h * 0.46, h * 0.16, Color(0.62, 0.86, 1.0, 0.6))
	ell(p + Vector2(0, 12), h * 0.34, h * 0.11, Color(0, 0, 0, 0.25))
	var wf: Array = frames(f["mon"], "walk")
	var mod := Color.WHITE
	if e["hit"] > 0.0:
		mod = Color(1.0, 0.5, 0.45)
		h *= 1.0 - 0.1 * sin(e["hit"] / 0.14 * PI)
	elif e["slow_t"] > 0.0:
		mod = Color(0.65, 0.85, 1.25)
	elif e["burn_t"] > 0.0:
		mod = Color(1.25, 0.85, 0.7)
	if wf.size() > 0:
		var fps: float = 11.0 * (FOES[e["k"]]["sp"] / 78.0) * e["spv"] * (0.5 if e["slow_t"] > 0.0 else 1.0)
		sprite(wf[int((time + e["ph"]) * fps) % wf.size()], p + Vector2(0, 14), h, flip, mod)
	else:
		draw_circle(p + Vector2(0, -h * 0.4), h * 0.4, Color("2b1a0e"))
		draw_circle(p + Vector2(0, -h * 0.4), h * 0.4 - 4.0, Color("e2574c") * mod)
	if e["hp"] < e["max"]:
		var w: float = maxf(40.0, h * 0.7)
		var y: float = p.y - h + 2.0
		draw_rect(Rect2(p.x - w * 0.5 - 2, y - 2, w + 4, 11), Color("2b1a0e"))
		var r: float = clampf(e["hp"] / e["max"], 0.0, 1.0)
		draw_rect(Rect2(p.x - w * 0.5, y, w * r, 7), Color("7ed957") if r > 0.4 else Color("f0624a"))


func _draw_hero() -> void:
	var p: Vector2 = hero["pos"]
	var h: float = 104.0 * ES
	if hero_sel:
		draw_set_transform(_off + p + Vector2(0, 10), 0.0, Vector2(1.0, 0.5))
		draw_arc(Vector2.ZERO, 54.0 + 4.0 * sin(time * 6.0), 0.0, TAU, 48, Color("8dff8a"), 6.0, true)
		draw_set_transform(_off, 0.0, Vector2.ONE)
	ell(p + Vector2(0, 10), 36, 12, Color(0, 0, 0, 0.28))
	var fr: Array = frames_h("idle")
	var idx: int = int(time * 12.0)
	if hero["walk"] and frames_h("walk").size() > 0:
		fr = frames_h("walk")
		idx = int(time * 16.0)
	elif hero["atk"] > 0.0 and frames_h("attack").size() > 0:
		fr = frames_h("attack")
		idx = int((1.0 - hero["atk"] / 0.32) * fr.size())
	if fr.size() > 0:
		var ht2 = fr[clampi(idx % fr.size() if hero["atk"] <= 0.0 or hero["walk"] else idx, 0, fr.size() - 1)]
		var hw: float = h * ht2.get_width() / float(ht2.get_height())
		var shift: float = (0.5 - hero_cx) * hw * (-1.0 if hero["face"] < 0.0 else 1.0)
		sprite(ht2, p + Vector2(shift, 14), h, hero["face"] < 0.0)
	else:
		draw_circle(p + Vector2(0, -44), 30.0, Color("2b1a0e"))
		draw_circle(p + Vector2(0, -44), 26.0, Color("57b36a"))
	# marker so the hero is easy to find in a crowd
	var my: float = p.y - h - 14.0 + sin(time * 4.0) * 3.0
	draw_colored_polygon(PackedVector2Array([Vector2(p.x - 13, my - 13), Vector2(p.x + 13, my - 13), Vector2(p.x, my + 5)]), Color("2b1a0e"))
	draw_colored_polygon(PackedVector2Array([Vector2(p.x - 8, my - 10), Vector2(p.x + 8, my - 10), Vector2(p.x, my + 1)]), Color("ffd76a"))


func frames_h(anim: String) -> Array:
	var key: String = "hero" + anim
	if _fc.has(key):
		return _fc[key]
	var arr: Array = []
	for i in 40:
		var t = tx("hero/E3/%s_%d.png" % [anim, i])
		if t == null:
			break
		arr.append(t)
	_fc[key] = arr
	return arr


func _draw_env() -> void:
	var off: Vector2 = _off
	var ink := Color("2b1a0e")
	draw_rect(Rect2(-40, -40, MW + 80, MH + 80), Color("7cb24a"))
	for b in blobs:
		var c: Color = Color("86bd50") if b[2] > 0.0 else Color("6fa441")
		c.a = 0.55
		draw_set_transform(off + b[0], 0.0, Vector2(1.0, 0.6))
		draw_circle(Vector2.ZERO, b[1], c)
	draw_set_transform(off, 0.0, Vector2.ONE)
	# wheat fields by the village
	for fr in [Rect2(1920, 120, 190, 150), Rect2(2000, 1150, 210, 150)]:
		draw_rect(fr.grow(5), ink)
		draw_rect(fr, Color("e8c65a"))
		for j in int(fr.size.y / 18):
			draw_line(fr.position + Vector2(6, 12 + j * 18), fr.position + Vector2(fr.size.x - 6, 12 + j * 18), Color("c9a23e"), 4.0)
	# river
	draw_polyline(PackedVector2Array(river), Color("4d8a36"), 168.0, true)
	draw_polyline(PackedVector2Array(river), Color("d9c68a"), 144.0, true)
	draw_polyline(PackedVector2Array(river), Color("3a8fcf"), 122.0, true)
	draw_polyline(PackedVector2Array(river), Color("4fa8e3"), 96.0, true)
	draw_polyline(PackedVector2Array(river), Color("6cbdf0"), 46.0, true)
	for i in 30:
		var ri: float = fposmod(i * 2.37 + time * 0.9, float(river.size() - 2))
		var rp: Vector2 = river[int(ri)].lerp(river[int(ri) + 1], ri - int(ri)) + Vector2(sin(i * 2.4) * 40.0, 0)
		draw_line(rp + Vector2(-13, 0), rp + Vector2(13, 0), Color(1, 1, 1, 0.55), 3.0)
	for t in tufts:
		var p: Vector2 = t[0]
		var s: float = t[1]
		if t[2] == 0:
			draw_circle(p, 5.0 * s, Color("fff3c4"))
			draw_circle(p, 2.2 * s, Color("f2a93b"))
		elif t[2] == 1:
			draw_circle(p, 4.5 * s, Color("f6c1d8"))
			draw_circle(p, 2.0 * s, Color("d96a9a"))
		elif t[2] == 2:
			draw_circle(p + Vector2(0, 2), 7.5 * s, Color("5d646c"))
			draw_circle(p, 6.0 * s, Color("a7adb5"))
			draw_circle(p + Vector2(-2, -2) * s, 2.5 * s, Color("c9ced6"))
		else:
			var g := Color("4f8a34")
			draw_line(p, p + Vector2(-4, -9) * s, g, 2.5)
			draw_line(p, p + Vector2(0, -12) * s, g, 2.5)
			draw_line(p, p + Vector2(4, -9) * s, g, 2.5)
	# sandy road: soft dark-grass rim, sand, lighter worn centre, ragged grass edge
	road(ROAD * 2.0 + 34.0, Color("5f9c3a"))
	road(ROAD * 2.0 + 12.0, Color("b99555"))
	road(ROAD * 2.0, Color("dfc07a"))
	for pt in patches:
		draw_circle(pt[0], pt[1], Color("e9cf8e"))
	for fg in fringe:
		draw_circle(fg[0], fg[1], Color("6aa83e"))
	for pb in pebbles:
		draw_circle(pb[0], pb[1], Color("c3a062") if pb[2] > 0.5 else Color("f0dba4"))
	# bridge over the river
	draw_set_transform(_off + Vector2(0, 12), 0.0, Vector2.ONE)
	draw_rect(Rect2(1708, 700 - ROAD - 16, 184, ROAD * 2 + 32), ink)
	draw_rect(Rect2(1714, 700 - ROAD - 10, 172, ROAD * 2 + 20), Color("a8733f"))
	for bx in 9:
		draw_line(Vector2(1724 + bx * 19, 700 - ROAD - 10), Vector2(1724 + bx * 19, 700 + ROAD + 10), Color("7a4f2a"), 3.0)
	for by in [700 - ROAD - 13, 700 + ROAD + 13]:
		draw_line(Vector2(1704, by), Vector2(1896, by), ink, 12.0)
		draw_line(Vector2(1708, by), Vector2(1892, by), Color("c98f52"), 6.0)
	draw_set_transform(_off, 0.0, Vector2.ONE)
	for hs in houses:
		house(hs[0], hs[1], hs[2])
	castle(GATE)
	for pr in props:
		prop(pr[0], pr[1], pr[2])
	for tr in trees:
		ell(tr[0] + Vector2(10, tr[1] * 0.62), tr[1] * 0.95, tr[1] * 0.36, Color(0, 0, 0, 0.16))
	for tr in trees:
		tree(tr[0], tr[1], tr[2])
