extends Node3D
# 后厨保卫战 on a real 3D stage: the painted map is the table, characters and towers are textured
# models with skeletons and motion-capture clips. One full level: build on the copper bases,
# ten waves, cheese to defend, ingredient cards, the chef and the hand-fired cannon.
const G = preload("res://scripts/game.gd")
const Save = preload("res://scripts/save.gd")
const M: String = "res://assets/kitchen/m/"
# model, world scale, ground per walk cycle (model units), x offset of the feet, pace, body radius, health, hit strength, gold, cheese bitten
const KINDS: Dictionary = {
	"grunt": ["zt_rat.glb", 0.4, 1.021, 0.0, 0.55, 0.2, 16.0, 1.0, 6, 1],
	"shield": ["shield_walk.glb", 0.40, 0.922, 0.0, 0.42, 0.24, 38.0, 1.5, 10, 1],
	"fat": ["zt_cheese.glb", 0.5, 0.353, 0.0, 0.27, 0.36, 80.0, 3.0, 16, 2],
	"bomber": ["bomber_walk.glb", 0.3, 0.916, 0.0, 0.68, 0.17, 11.0, 1.0, 8, 1],
	"king": ["zt_king.glb", 0.62, 0.481, 0.0, 0.22, 0.42, 620.0, 8.0, 120, 10],
	"cat": ["cat_walk.glb", 0.365, 0.627, 0.0, 0.5, 0.18, 45.0, 2.4, 0, 0],
	"chef": ["zt_chef.glb", 0.47, 0.5, 0.0, 0.6, 0.22, 150.0, 5.0, 0, 0],
}
# model, scale, range, seconds between shots, shot colour, turns to aim, damage, splash radius, cost, name
const TOWERS: Dictionary = {
	"chili": ["tw_chili.glb", 0.95, 2.7, 0.3, Color(1.0, 0.55, 0.15), true, 1.0, 0.0, 70, "辣椒喷枪"],
	"meat": ["tw_meat.glb", 0.95, 3.6, 1.9, Color(0.55, 0.25, 0.15), true, 7.0, 0.75, 110, "肉丸投石机"],
	"cook": ["tw_cook.glb", 0.9, 2.2, 1.7, Color(0.95, 0.97, 1.0), false, 1.5, 2.2, 90, "高压锅"],
	"pepper": ["tw_pepper.glb", 0.95, 4.0, 1.4, Color(0.2, 0.18, 0.16), true, 11.0, 0.0, 120, "胡椒炮"],
	"house": ["tw_house.glb", 1.0, 0.0, 0.0, Color(1, 1, 1), false, 0.0, 0.0, 100, "猫厨师营"],
}
# overall size of characters, towers and on-screen controls against the map
const US: float = 0.8
const TS: float = 0.96
const HS: float = 0.78
# rat health per level ("hp") is set from self-play runs, because a shorter road is harder at the same health
# every level: its painting (1672 x 941), the roads rats follow, furniture nobody can build on,
# where the hand-fired cannon stands, road width in world units, and build points for self-play
const LEVELS: Array = [
	{"map": "map_k2.png", "tint": Color(1.0, 0.97, 0.9), "air": "dust", "fx": [["steam", 835, 55, 0], ["steam", 935, 60, 0], ["glow", 1610, 470, 260]], "hp": 1.7, "road": 0.86, "cannon": Vector2(1385, 530),
		"lanes": [[Vector2(160, 240), Vector2(173, 267), Vector2(190, 300), Vector2(220, 350), Vector2(248, 367), Vector2(280, 375), Vector2(311, 367), Vector2(340, 350), Vector2(366, 326), Vector2(390, 300), Vector2(413, 278), Vector2(440, 260), Vector2(477, 250), Vector2(520, 245), Vector2(552, 242), Vector2(586, 240), Vector2(620, 240), Vector2(654, 243), Vector2(689, 248), Vector2(720, 255), Vector2(758, 270), Vector2(790, 290), Vector2(816, 313), Vector2(835, 340), Vector2(846, 369), Vector2(850, 400), Vector2(848, 431), Vector2(840, 460), Vector2(824, 487), Vector2(800, 510), Vector2(768, 529), Vector2(730, 545), Vector2(690, 558), Vector2(650, 570), Vector2(613, 584), Vector2(580, 600), Vector2(551, 619), Vector2(530, 640), Vector2(525, 690), Vector2(560, 735), Vector2(592, 748), Vector2(630, 755), Vector2(670, 754), Vector2(710, 745), Vector2(747, 726), Vector2(780, 700), Vector2(807, 672), Vector2(830, 640), Vector2(850, 606), Vector2(870, 570), Vector2(894, 533), Vector2(920, 500), Vector2(948, 477), Vector2(980, 460), Vector2(1019, 449), Vector2(1060, 445), Vector2(1101, 447), Vector2(1140, 455), Vector2(1172, 470), Vector2(1200, 490), Vector2(1222, 514), Vector2(1240, 540), Vector2(1270, 590), Vector2(1310, 630), Vector2(1339, 641), Vector2(1370, 645), Vector2(1400, 638), Vector2(1430, 625), Vector2(1460, 606), Vector2(1490, 585), Vector2(1519, 567), Vector2(1550, 550), Vector2(1589, 535), Vector2(1620, 525)]],
		"blocks": [Rect2(0, 0, 1672, 215), Rect2(0, 0, 140, 330), Rect2(0, 330, 80, 300), Rect2(390, 275, 310, 245), Rect2(965, 205, 280, 190), Rect2(1340, 350, 140, 125), Rect2(1500, 215, 172, 400), Rect2(975, 505, 205, 200), Rect2(185, 575, 225, 190), Rect2(40, 385, 130, 215), Rect2(1160, 725, 90, 65)],
		"demo": [Vector2(300, 460), Vector2(770, 410), Vector2(600, 660), Vector2(690, 650), Vector2(910, 660), Vector2(1330, 720), Vector2(450, 640), Vector2(880, 250)]},
	{"map": "map_k3.png", "tint": Color(0.86, 0.93, 1.02), "air": "snow", "fx": [["glow", 1590, 240, 220]], "hp": 1.42, "road": 0.8, "cannon": Vector2(1330, 400),
		"lanes": [[Vector2(110, 290), Vector2(126, 312), Vector2(150, 340), Vector2(178, 365), Vector2(210, 385), Vector2(245, 394), Vector2(280, 395), Vector2(311, 386), Vector2(340, 370), Vector2(366, 346), Vector2(390, 320), Vector2(414, 298), Vector2(440, 280), Vector2(469, 268), Vector2(500, 262), Vector2(535, 263), Vector2(570, 270), Vector2(600, 282), Vector2(625, 300), Vector2(655, 350), Vector2(656, 380), Vector2(650, 410), Vector2(620, 460), Vector2(602, 485), Vector2(585, 510), Vector2(570, 560), Vector2(590, 610), Vector2(640, 640), Vector2(670, 644), Vector2(700, 640), Vector2(725, 624), Vector2(745, 600), Vector2(759, 572), Vector2(770, 540), Vector2(780, 506), Vector2(790, 470), Vector2(799, 434), Vector2(810, 400), Vector2(823, 370), Vector2(840, 345), Vector2(890, 315), Vector2(924, 308), Vector2(960, 305), Vector2(996, 308), Vector2(1030, 315), Vector2(1080, 345), Vector2(1100, 368), Vector2(1115, 395), Vector2(1125, 450), Vector2(1121, 480), Vector2(1115, 510), Vector2(1110, 560), Vector2(1130, 600), Vector2(1180, 620), Vector2(1209, 616), Vector2(1240, 605), Vector2(1271, 590), Vector2(1300, 570), Vector2(1326, 545), Vector2(1350, 520), Vector2(1374, 498), Vector2(1400, 480), Vector2(1429, 470), Vector2(1460, 465), Vector2(1491, 465), Vector2(1520, 470), Vector2(1570, 490)]],
		"blocks": [Rect2(0, 0, 1672, 235), Rect2(0, 0, 230, 250), Rect2(0, 340, 80, 420), Rect2(40, 590, 260, 270), Rect2(330, 355, 250, 190), Rect2(855, 355, 200, 180), Rect2(915, 570, 200, 220), Rect2(1500, 215, 172, 400), Rect2(1600, 600, 72, 341)],
		"demo": [Vector2(420, 640), Vector2(690, 500), Vector2(1220, 480), Vector2(1200, 700), Vector2(250, 500), Vector2(640, 740), Vector2(740, 330), Vector2(840, 650)]},
	{"map": "map_k4.png", "tint": Color(1.04, 0.94, 0.82), "air": "dust", "fx": [["glow", 790, 95, 340], ["glow", 1650, 420, 260]], "hp": 1.5, "road": 0.8, "cannon": Vector2(1450, 620),
		"lanes": [[Vector2(85, 185), Vector2(114, 192), Vector2(150, 205), Vector2(176, 226), Vector2(200, 250), Vector2(224, 272), Vector2(250, 290), Vector2(279, 299), Vector2(310, 300), Vector2(341, 288), Vector2(370, 270), Vector2(395, 247), Vector2(420, 225), Vector2(449, 213), Vector2(480, 210), Vector2(511, 217), Vector2(540, 230), Vector2(565, 250), Vector2(590, 270), Vector2(619, 285), Vector2(650, 295), Vector2(684, 295), Vector2(720, 290), Vector2(755, 279), Vector2(790, 270), Vector2(826, 269), Vector2(860, 275), Vector2(890, 290), Vector2(915, 310), Vector2(940, 360), Vector2(915, 400), Vector2(887, 408), Vector2(850, 410), Vector2(822, 407), Vector2(792, 401), Vector2(760, 395), Vector2(727, 391), Vector2(693, 387), Vector2(660, 385), Vector2(629, 386), Vector2(598, 389), Vector2(570, 395), Vector2(532, 409), Vector2(500, 430), Vector2(476, 458), Vector2(460, 490), Vector2(453, 521), Vector2(455, 550), Vector2(480, 600), Vector2(502, 621), Vector2(530, 640), Vector2(563, 656), Vector2(600, 670), Vector2(639, 682), Vector2(680, 690), Vector2(719, 693), Vector2(760, 690), Vector2(790, 683), Vector2(822, 673), Vector2(850, 660), Vector2(884, 637), Vector2(910, 610), Vector2(928, 581), Vector2(940, 550), Vector2(949, 519), Vector2(960, 490), Vector2(1000, 450), Vector2(1028, 438), Vector2(1060, 430), Vector2(1094, 424), Vector2(1130, 420), Vector2(1165, 415), Vector2(1200, 410), Vector2(1240, 398), Vector2(1270, 395), Vector2(1266, 423), Vector2(1255, 460), Vector2(1256, 492), Vector2(1265, 520), Vector2(1289, 540), Vector2(1320, 550), Vector2(1356, 547), Vector2(1390, 535), Vector2(1414, 514), Vector2(1435, 490), Vector2(1455, 466), Vector2(1480, 445), Vector2(1523, 432), Vector2(1560, 425)], [Vector2(60, 770), Vector2(91, 768), Vector2(130, 760), Vector2(161, 742), Vector2(190, 720), Vector2(215, 694), Vector2(240, 670), Vector2(269, 652), Vector2(300, 640), Vector2(331, 638), Vector2(360, 645), Vector2(387, 660), Vector2(410, 680), Vector2(440, 730), Vector2(458, 756), Vector2(480, 780), Vector2(508, 799), Vector2(540, 810), Vector2(576, 809), Vector2(610, 800), Vector2(637, 782), Vector2(660, 760), Vector2(679, 737), Vector2(700, 715), Vector2(727, 702), Vector2(760, 690), Vector2(789, 681), Vector2(821, 672), Vector2(850, 660), Vector2(884, 637), Vector2(910, 610), Vector2(928, 581), Vector2(940, 550), Vector2(949, 519), Vector2(960, 490), Vector2(1000, 450), Vector2(1028, 438), Vector2(1060, 430), Vector2(1094, 424), Vector2(1130, 420), Vector2(1165, 415), Vector2(1200, 410), Vector2(1240, 398), Vector2(1270, 395), Vector2(1266, 423), Vector2(1255, 460), Vector2(1256, 492), Vector2(1265, 520), Vector2(1289, 540), Vector2(1320, 550), Vector2(1356, 547), Vector2(1390, 535), Vector2(1414, 514), Vector2(1435, 490), Vector2(1455, 466), Vector2(1480, 445), Vector2(1523, 432), Vector2(1560, 425)]],
		"blocks": [Rect2(0, 0, 1672, 200), Rect2(0, 0, 40, 941), Rect2(185, 335, 220, 195), Rect2(560, 420, 310, 190), Rect2(1000, 225, 210, 155), Rect2(1055, 530, 180, 230), Rect2(1560, 240, 112, 330), Rect2(1640, 0, 32, 941)],
		"demo": [Vector2(450, 330), Vector2(560, 720), Vector2(330, 740), Vector2(900, 720), Vector2(1060, 498), Vector2(1380, 420), Vector2(1340, 640), Vector2(380, 560)]},
	{"map": "map_k5.png", "tint": Color(0.98, 0.87, 0.74), "air": "fireflies", "fx": [["glow", 1280, 245, 300], ["smoke", 1310, 150, 0], ["glow", 465, 20, 110], ["glow", 520, 40, 110], ["glow", 600, 40, 110], ["glow", 1020, 20, 110], ["glow", 1090, 20, 110], ["glow", 1150, 35, 110], ["glow", 1495, 110, 110], ["glow", 1545, 150, 110], ["glow", 1595, 165, 110], ["glow", 1645, 255, 110], ["glow", 365, 300, 170], ["glow", 95, 600, 170], ["glow", 1220, 635, 170], ["glow", 60, 760, 260]], "hp": 2.1, "road": 0.8, "cannon": Vector2(330, 590), "covers": [Rect2(665, 385, 285, 180)],
		"lanes": [[Vector2(790, 100), Vector2(810, 150), Vector2(790, 190), Vector2(759, 199), Vector2(720, 205), Vector2(690, 208), Vector2(659, 211), Vector2(630, 215), Vector2(596, 225), Vector2(570, 240), Vector2(545, 285), Vector2(570, 325), Vector2(602, 335), Vector2(640, 340), Vector2(679, 340), Vector2(720, 335), Vector2(761, 324), Vector2(800, 310), Vector2(835, 297), Vector2(870, 285), Vector2(909, 278), Vector2(950, 275), Vector2(992, 279), Vector2(1030, 290), Vector2(1059, 308), Vector2(1080, 330), Vector2(1090, 385), Vector2(1076, 410), Vector2(1050, 430), Vector2(1024, 440), Vector2(993, 446), Vector2(960, 450), Vector2(927, 449), Vector2(894, 445), Vector2(860, 440), Vector2(826, 435), Vector2(792, 429), Vector2(760, 425), Vector2(719, 423), Vector2(680, 425), Vector2(639, 428), Vector2(600, 435), Vector2(562, 450), Vector2(530, 470), Vector2(505, 520), Vector2(520, 575), Vector2(546, 597), Vector2(580, 615), Vector2(619, 627), Vector2(660, 635), Vector2(701, 640), Vector2(740, 645), Vector2(773, 653), Vector2(800, 665), Vector2(835, 710), Vector2(810, 760), Vector2(779, 782), Vector2(740, 800), Vector2(711, 807), Vector2(681, 810), Vector2(650, 810), Vector2(619, 807), Vector2(589, 800), Vector2(560, 790), Vector2(524, 766), Vector2(490, 740), Vector2(456, 718), Vector2(420, 700), Vector2(381, 689), Vector2(340, 685), Vector2(299, 687), Vector2(260, 695), Vector2(229, 710), Vector2(200, 730), Vector2(166, 755), Vector2(140, 775)]],
		"blocks": [Rect2(0, 0, 1672, 130), Rect2(130, 0, 340, 270), Rect2(0, 0, 130, 500), Rect2(0, 500, 60, 441), Rect2(30, 650, 110, 220), Rect2(200, 255, 290, 215), Rect2(970, 50, 170, 130), Rect2(1145, 170, 310, 215), Rect2(1525, 350, 100, 150), Rect2(655, 370, 300, 215), Rect2(1085, 590, 320, 245), Rect2(215, 790, 190, 151), Rect2(0, 895, 1672, 46), Rect2(1630, 0, 42, 941), Rect2(1420, 740, 252, 201)],
		"demo": [Vector2(690, 270), Vector2(940, 355), Vector2(420, 560), Vector2(640, 720), Vector2(990, 540), Vector2(500, 400), Vector2(880, 780), Vector2(400, 770)]},
	{"map": "map_k6.png", "tint": Color(1.0, 0.9, 0.8), "air": "dust", "fx": [["glow", 245, 45, 120], ["glow", 510, 45, 120], ["glow", 1160, 45, 120], ["glow", 1430, 45, 120], ["glow", 35, 270, 120], ["glow", 1635, 255, 120], ["glow", 595, 750, 120], ["glow", 1085, 750, 120], ["glow", 330, 355, 120], ["glow", 1330, 345, 120], ["glow", 320, 615, 120], ["glow", 1350, 625, 120], ["glow", 840, 300, 200], ["glow", 840, 690, 150], ["glow", 60, 490, 260], ["glow", 1620, 480, 260]], "hp": 0.78, "road": 0.8, "cannon": Vector2(845, 235),
		"lanes": [[Vector2(110, 500), Vector2(139, 490), Vector2(180, 476), Vector2(210, 460), Vector2(221, 431), Vector2(215, 400), Vector2(197, 374), Vector2(180, 350), Vector2(190, 310), Vector2(214, 298), Vector2(250, 290), Vector2(281, 287), Vector2(317, 287), Vector2(350, 290), Vector2(393, 302), Vector2(430, 320), Vector2(457, 345), Vector2(480, 370), Vector2(530, 400), Vector2(566, 404), Vector2(600, 400), Vector2(635, 365), Vector2(620, 320), Vector2(593, 308), Vector2(560, 300), Vector2(529, 296), Vector2(500, 290), Vector2(455, 260), Vector2(460, 225), Vector2(510, 210), Vector2(537, 207), Vector2(568, 206), Vector2(600, 205), Vector2(634, 205), Vector2(669, 206), Vector2(700, 205), Vector2(734, 197), Vector2(760, 185), Vector2(800, 150), Vector2(815, 125)], [Vector2(1570, 500), Vector2(1545, 499), Vector2(1510, 496), Vector2(1480, 490), Vector2(1440, 450), Vector2(1450, 400), Vector2(1471, 375), Vector2(1490, 350), Vector2(1490, 300), Vector2(1440, 270), Vector2(1402, 265), Vector2(1360, 265), Vector2(1319, 270), Vector2(1280, 280), Vector2(1248, 298), Vector2(1220, 320), Vector2(1195, 346), Vector2(1170, 370), Vector2(1141, 386), Vector2(1110, 395), Vector2(1078, 394), Vector2(1050, 385), Vector2(1020, 350), Vector2(1040, 315), Vector2(1068, 307), Vector2(1100, 300), Vector2(1150, 275), Vector2(1165, 240), Vector2(1130, 215), Vector2(1098, 209), Vector2(1060, 205), Vector2(1019, 203), Vector2(980, 200), Vector2(947, 192), Vector2(920, 180), Vector2(885, 150), Vector2(875, 125)]],
		"blocks": [Rect2(0, 0, 1672, 130), Rect2(250, 60, 240, 160), Rect2(1160, 90, 310, 130), Rect2(580, 120, 160, 70), Rect2(950, 120, 160, 70), Rect2(705, 290, 270, 150), Rect2(625, 270, 80, 95), Rect2(490, 320, 90, 70), Rect2(1085, 305, 85, 60), Rect2(255, 330, 160, 125), Rect2(1250, 320, 160, 125), Rect2(400, 440, 135, 130), Rect2(1170, 435, 145, 120), Rect2(235, 590, 170, 135), Rect2(1270, 600, 170, 135), Rect2(715, 680, 255, 115), Rect2(570, 740, 60, 150), Rect2(1060, 740, 60, 150), Rect2(485, 770, 90, 120), Rect2(1110, 770, 90, 120), Rect2(80, 770, 110, 140), Rect2(1490, 770, 110, 140), Rect2(0, 0, 100, 941), Rect2(1580, 0, 92, 941), Rect2(95, 300, 70, 120), Rect2(1510, 300, 70, 120)],
		"demo": [Vector2(730, 275), Vector2(940, 275), Vector2(385, 232), Vector2(1300, 235), Vector2(300, 480), Vector2(1380, 480), Vector2(565, 460), Vector2(1110, 460)]},
]
static var cur_level: int = 1
# "story": ten waves in one room. "endless": waves never stop. "challenge": six waves for points against three rivals.
static var mode: String = "story"
const ORDERS: Array = [["这一波一口奶酪都不丢", "nolose", 20], ["这一波里造或升级 1 座炮台", "build", 12], ["这一波里用 2 张食材卡", "cards", 15]]
var last_wave: int = 10
var order: Array = []
var w_lost: int = 0
var w_build: int = 0
var w_cards: int = 0
var all_cards: int = 0
var chef_moved: bool = false
var gun_used: bool = false
var tut: int = -1
var tut_t: float = 0.0
var rivals: Array = []
var rival_t: float = 0.0
# "raid": the player sends rats at a kitchen the computer defends. "versus": both sides defend and send rats, the
# rival's kitchen shows in a small window. "solo": no towers, only the chef, the cards and the cannon.
const RATS: Array = [["grunt", "杂兵鼠", 10], ["shield", "盾牌鼠", 22], ["bomber", "炸弹鼠", 16], ["fat", "胖鼠", 40], ["king", "鼠王", 160]]
var role: String = "player"
var peer: Variant = null
var bot: bool = false
var duel: bool = false
var coins: int = 60
var inc_t: float = 0.0
var send_t: float = 3.0
var time_left: float = 240.0
var aura_t: float = 0.0
# things that keep the painted room alive: flickering light, rising steam and smoke, drifting specks in the air
var motes: Array = []
var fx_t: float = 0.0
var air_t: float = 0.0
var front: Vector3 = Vector3.ZERO
var lv: Dictionary = {}
var road_w: float = 0.86
const BUILD_ORDER: Array = ["chili", "meat", "cook", "pepper", "house"]
const CARDS: Array = [["chili", "card_bronze", "ic_chili", 14.0], ["ice", "card_silver", "ic_ice", 18.0], ["butter", "card_gold", "ic_butter", 24.0]]
var elev: float = deg_to_rad(52.0)
var s: float = 19.2 / 1672.0
var zs: float = 1.0
var lean: float = 38.0
var lanes: Array = []
var lane_tot: Array = []
var spots: Array = []
var foes: Array = []
var allies: Array = []
var towers: Array = []
var shots: Array = []
var puffs: Array = []
var prints: Array = []
var cam: Camera3D
var frame: int = 0
var clock: float = 0.0
var csize: float = 10.8
var tgt: Vector3
var toon: Shader
var bar_sh: Shader
var puff_mesh: SphereMesh
var bar_mesh: QuadMesh
var ink: Shader
var kills: int = 0
# level state
var state: String = "build"
var gold: int = 210
var cheese: int = 20
var wave: int = 0
var wave_wait: float = 6.0
var queue: Array = []
var spawn_clock: float = 0.0
var wave_end: float = 0.0
# each later level is tougher than the one before: more health per rat and less starting gold
var level: int = 1
var hard: float = 1.0
var sel: int = -1
var armed: String = ""
var chef: Variant = null
var chef_sel: bool = false
var cannon: Variant = null
var cannon_cd: float = 0.0
var skill_cd: float = 0.0
var rally: float = 0.0
var card_cd: Array = [0.0, 0.0, 0.0]
var zones: Array = []
# interface
var hud: Dictionary = {}
var ui: Control
var ring: Control
var font: Font
var vw: float = 1280.0
var mark: MeshInstance3D
# self-play for recorded checks
var demo: bool = false
var demo_t: float = 0.0
var demo_plan: Array = [[0, "chili"], [2, "meat"], [1, "house"], [3, "cook"], [6, "pepper"], [5, "chili"], [4, "meat"], [7, "pepper"]]


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--level="):
			cur_level = clampi(a.substr(8).to_int(), 1, LEVELS.size())
		elif a.begins_with("--mode="):
			mode = a.substr(7)
	level = cur_level
	lv = LEVELS[level - 1]
	road_w = lv["road"]
	gold = 210 - 10 * (level - 1)
	last_wave = 10
	if mode == "menu":
		# the main menu plays this room by itself behind the buttons
		demo = true
		last_wave = 999999
		wave_wait = 1.0
	if mode == "endless":
		last_wave = 999999
	elif mode == "solo":
		last_wave = 8
	duel = mode == "raid" or mode == "versus"
	if duel:
		last_wave = 999999
	elif mode == "challenge":
		last_wave = 6
		for rv in [["Remy_88", 1640.0], ["ChefKat", 1880.0], ["GoudaLord", 2060.0]]:
			rivals.append({"name": rv[0], "final": rv[1] + randf_range(-60.0, 60.0), "now": 1000.0})
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--hard="):
			hard = a.substr(7).to_float()
		if a == "--demo":
			demo = true
		elif a.begins_with("--fast="):
			Engine.time_scale = a.substr(7).to_float()
	zs = 1.0 / sin(elev)
	for ln in lv["lanes"]:
		var pts: Array = []
		var tot: float = 0.0
		for p in ln:
			var q := Vector3(p.x * s, 0.0, p.y * s * zs)
			if pts.size() > 0:
				tot += pts[pts.size() - 1].distance_to(q)
			pts.append(q)
		lanes.append(pts)
		lane_tot.append(tot)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.55, 0.6, 0.45)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.9, 0.95, 1.0)
	env.ambient_light_energy = 0.36
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	add_child(sun)
	sun.position = Vector3(-7, 10, -5)
	sun.look_at(Vector3.ZERO, Vector3.UP)
	sun.light_color = Color(1.0, 0.97, 0.93)
	sun.light_energy = 1.0
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 50.0
	sun.shadow_blur = 1.5
	# the painted map keeps its own colours; the sun only adds shadows on top
	var gs := Shader.new()
	gs.code = """shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform vec2 uv_off = vec2(0.0);
uniform vec2 uv_scale = vec2(1.0);
void fragment() { vec3 c = texture(tex, UV * uv_scale + uv_off).rgb; ALBEDO = c; EMISSION = c * 0.5; ROUGHNESS = 1.0; }
void light() { DIFFUSE_LIGHT += vec3(0.36) * ATTENUATION; }
"""
	var gm := ShaderMaterial.new()
	gm.shader = gs
	gm.set_shader_parameter("tex", load("res://assets/kitchen/" + lv["map"]))
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(19.2, 10.8 * zs)
	ground.mesh = pm
	ground.material_override = gm
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ground.position = Vector3(9.6, 0.0, 5.4 * zs)
	add_child(ground)
	front = Vector3(0.0, sin(elev), cos(elev)) * 3.2
	var gl := Shader.new()
	gl.code = """shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
uniform vec3 col = vec3(1.0, 0.7, 0.3);
uniform float seed = 0.0;
void fragment() {
	float d = clamp(1.0 - length(UV - 0.5) * 2.0, 0.0, 1.0);
	float f = 0.72 + 0.16 * sin(TIME * 7.0 + seed) + 0.12 * sin(TIME * 12.7 + seed * 2.3);
	ALBEDO = col;
	ALPHA = d * d * f * 0.5;
}
"""
	for f in lv.get("fx", []):
		if f[0] != "glow":
			continue
		var gmm := ShaderMaterial.new()
		gmm.shader = gl
		gmm.set_shader_parameter("seed", randf() * 20.0)
		var gp := PlaneMesh.new()
		gp.size = Vector2(f[3] * s, f[3] * s * zs)
		var gn := MeshInstance3D.new()
		gn.mesh = gp
		gn.material_override = gmm
		gn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gn.position = Vector3(f[1] * s, 0.0, f[2] * s * zs) + front
		add_child(gn)
	# things painted in front of the road (a planter the rats pass behind): the same piece of the painting again,
	# moved straight toward the camera so it lands on the same spot of the screen but in front of the rats
	for cv in lv.get("covers", []):
		var cm := ShaderMaterial.new()
		cm.shader = gs
		cm.set_shader_parameter("tex", load("res://assets/kitchen/" + lv["map"]))
		cm.set_shader_parameter("uv_off", Vector2(cv.position.x / 1672.0, cv.position.y / 941.0))
		cm.set_shader_parameter("uv_scale", Vector2(cv.size.x / 1672.0, cv.size.y / 941.0))
		var cpm := PlaneMesh.new()
		cpm.size = Vector2(cv.size.x * s, cv.size.y * s * zs)
		var cn := MeshInstance3D.new()
		cn.mesh = cpm
		cn.material_override = cm
		cn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var cc: Vector2 = cv.get_center()
		cn.position = Vector3(cc.x * s, 0.0, cc.y * s * zs) + Vector3(0.0, sin(elev), cos(elev)) * 3.0
		add_child(cn)
	# characters and towers: soft cartoon light with a fill from the camera side so faces always read
	toon = Shader.new()
	toon.code = """shader_type spatial;
render_mode specular_disabled;
uniform vec3 tint = vec3(1.0);
uniform float flash = 0.0;
uniform vec3 room = vec3(1.0);
uniform sampler2D tex : source_color, filter_linear_mipmap;
void fragment() {
	vec3 c = texture(tex, UV).rgb * 1.12 * tint;
	// pull the colours toward the muted, inked look of the painted rooms
	float lum = dot(c, vec3(0.3, 0.59, 0.11));
	c = mix(vec3(lum), c, 0.72) * room;
	ALBEDO = c;
	ROUGHNESS = 1.0;
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	EMISSION = c * (0.36 + 0.14 * step(0.45, ndv)) + vec3(flash);
}
void light() {
	float band = smoothstep(0.08, 0.2, dot(NORMAL, LIGHT));
	DIFFUSE_LIGHT += vec3(0.36, 0.345, 0.32) * band * mix(0.4, 1.0, ATTENUATION);
}
"""
	ink = Shader.new()
	ink.code = """shader_type spatial;
render_mode unshaded, cull_front;
uniform float width = 0.02;
void vertex() { VERTEX += NORMAL * width; }
void fragment() { ALBEDO = vec3(0.17, 0.11, 0.08); }
"""
	bar_sh = Shader.new()
	bar_sh.code = """shader_type spatial;
render_mode unshaded, depth_test_disabled, cull_disabled;
uniform float frac = 1.0;
uniform vec3 col = vec3(0.3, 0.85, 0.3);
void vertex() { MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]); }
void fragment() {
	float edge = step(0.06, UV.x) * step(UV.x, 0.94) * step(0.2, UV.y) * step(UV.y, 0.8);
	vec3 c = mix(vec3(0.08, 0.06, 0.05), UV.x < 0.06 + 0.88 * frac ? col : vec3(0.25, 0.2, 0.18), edge);
	ALBEDO = c;
}
"""
	puff_mesh = SphereMesh.new()
	puff_mesh.radius = 0.03
	puff_mesh.height = 0.06
	puff_mesh.radial_segments = 8
	puff_mesh.rings = 4
	bar_mesh = QuadMesh.new()
	bar_mesh.size = Vector2(0.34, 0.055)
	bot = demo or role == "ai" or mode == "raid" or mode == "menu"
	if bot:
		for sp in lv["demo"]:
			spots.append({"pos": Vector3(sp.x * s, 0.0, sp.y * s * zs), "tower": null})
	# selection marker: a bright ring on the chosen base
	var tm := TorusMesh.new()
	tm.inner_radius = 0.5
	tm.outer_radius = 0.58
	var mm := StandardMaterial3D.new()
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mm.albedo_color = Color(1.0, 0.92, 0.5)
	mark = MeshInstance3D.new()
	mark.mesh = tm
	mark.material_override = mm
	mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mark.visible = false
	add_child(mark)
	# the hand-fired popcorn cannon by the cheese, and the chef on the road
	var kc: Vector2 = lv["cannon"]
	cannon = _make_tower("pop", ["tw_pop.glb", 1.0, 30.0, 0.0, Color(1.0, 0.95, 0.7), true, 14.0, 1.2, 0, "主炮"], Vector3(kc.x * s, 0.0, kc.y * s * zs))
	if cannon != null:
		cannon["grow"] = 1.0
	chef = _add_ally("chef", at(0, lane_tot[0] * 0.62))
	if mode == "solo" and chef != null:
		chef["pow"] = 3.0
		chef["max"] *= 6.0
		chef["hp"] = chef["max"]
		chef["spd"] *= 1.9
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = csize
	cam.far = 200.0
	add_child(cam)
	tgt = Vector3(9.6, 0.0, 5.4 * zs)
	cam.position = tgt + Vector3(0.0, sin(elev), cos(elev)) * 25.0
	cam.look_at(tgt, Vector3.UP)
	cam.make_current()
	_build_hud()
	print("GAME3D ready lanes=%d spots=%d demo=%s" % [lanes.size(), spots.size(), str(demo)])


# dictionaries here point at each other (a rat knows who holds it, the holder knows the rat),
# so they are always matched by identity, never by value
func drop(arr: Array, item: Variant) -> void:
	for i in arr.size():
		if is_same(arr[i], item):
			arr.remove_at(i)
			return


# ---------- models
func skin(inst: Node3D, shade: Vector3 = Vector3.ONE, world_scale: float = 0.4) -> ShaderMaterial:
	var vm := ShaderMaterial.new()
	vm.shader = toon
	vm.set_shader_parameter("tint", shade)
	var rc: Color = lv.get("tint", Color(1, 1, 1))
	vm.set_shader_parameter("room", Vector3(rc.r, rc.g, rc.b))
	# a dark ink line around every figure, like the outlines in the painting
	var om := ShaderMaterial.new()
	om.shader = ink
	om.set_shader_parameter("width", 0.016 / maxf(world_scale, 0.05))
	vm.next_pass = om
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		var m0 = mi.mesh.surface_get_material(0) if mi.mesh != null and mi.mesh.get_surface_count() > 0 else null
		if m0 is BaseMaterial3D and m0.albedo_texture != null:
			vm.set_shader_parameter("tex", m0.albedo_texture)
		mi.material_override = vm
	return vm


func _make_tower(k: String, td: Array, pos: Vector3) -> Variant:
	if not ResourceLoader.exists(M + td[0]):
		return null
	var tilt := Node3D.new()
	add_child(tilt)
	tilt.position = pos
	tilt.rotation.x = -deg_to_rad(lean * 0.55)
	var root := Node3D.new()
	tilt.add_child(root)
	var inst: Node3D = load(M + td[0]).instantiate()
	root.add_child(inst)
	inst.scale = Vector3.ONE * td[1] * TS * 0.2
	skin(inst, Vector3.ONE, td[1] * TS)
	return {"k": k, "tilt": tilt, "root": root, "inst": inst, "td": td, "yaw": PI * 0.75, "cd": 0.3, "kick": 0.0, "lvl": 1, "grow": 0.2, "cats": [], "spot": -1}


func _unit(k: String) -> Dictionary:
	var kd: Array = KINDS[k]
	# characters lean back from the camera so their front and sides show, not just the top of the head
	var tilt := Node3D.new()
	add_child(tilt)
	tilt.rotation.x = -deg_to_rad(lean)
	var root := Node3D.new()
	tilt.add_child(root)
	var inst: Node3D = load(M + kd[0]).instantiate()
	root.add_child(inst)
	var sz: float = (randf_range(0.92, 1.1) if k == "grunt" else 1.0) * US
	var shade: float = randf_range(0.86, 1.1) if k == "grunt" else 1.0
	var vm: ShaderMaterial = skin(inst, Vector3(shade, shade, shade), kd[1] * sz)
	# the models face +Z; turn them to face -Z over their own feet
	inst.rotation.y = PI
	inst.scale = Vector3.ONE * kd[1] * sz
	inst.position = Vector3(kd[3] * kd[1] * sz, 0.0, 0.0)
	var anim: AnimationPlayer = inst.find_child("AnimationPlayer", true, false)
	var lens: Dictionary = {}
	if anim != null:
		for an in anim.get_animation_list():
			lens[an] = anim.get_animation(an).length
			anim.get_animation(an).loop_mode = Animation.LOOP_NONE if an == "die" else Animation.LOOP_LINEAR
	var bm := ShaderMaterial.new()
	bm.shader = bar_sh
	var bar := MeshInstance3D.new()
	bar.mesh = bar_mesh
	bar.material_override = bm
	bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bar.position = Vector3(0, 1.7 * kd[1] * sz + 0.12, 0)
	bar.visible = false
	tilt.add_child(bar)
	var u: Dictionary = {"k": k, "tilt": tilt, "root": root, "inst": inst, "anim": anim, "lens": lens, "an": "", "mat": vm, "bar": bar, "barm": bm,
		"hp": kd[6], "max": kd[6], "rad": kd[5] * sz, "spd": kd[4], "cur": kd[4], "stride": kd[2] * kd[1] * sz, "yaw": 0.0, "pos": Vector3.ZERO, "dir": Vector3(0, 0, 1),
		"state": "walk", "t": 0.0, "lastph": 0.0, "hit": 0.0, "slow": 0.0, "burn": 0.0, "frozen": 0.0, "swing": false, "foe": null, "held": null}
	play(u, "walk")
	if anim != null and lens.has("walk"):
		anim.seek(randf() * lens["walk"], true)
	return u


func play(u: Dictionary, an: String) -> void:
	if u["anim"] == null or not u["lens"].has(an) or u["an"] == an:
		return
	u["anim"].play(an, 0.12)
	u["anim"].speed_scale = 1.0
	u["an"] = an


func _add_foe(k: String, lane: int, hpx: float) -> void:
	if not ResourceLoader.exists(M + KINDS[k][0]):
		return
	var u: Dictionary = _unit(k)
	u["lane"] = lane
	u["d"] = 0.0
	u["lat"] = randf_range(-0.22, 0.22)
	u["spd"] = KINDS[k][4] * 1.2 * randf_range(0.92, 1.08)
	u["hp"] = KINDS[k][6] * hpx
	u["max"] = u["hp"]
	u["tilt"].position = at(lane, 0.0)
	u["pos"] = u["tilt"].position
	foes.append(u)


func _add_ally(k: String, post: Vector3) -> Variant:
	if not ResourceLoader.exists(M + KINDS[k][0]):
		return null
	var u: Dictionary = _unit(k)
	u["post"] = post
	u["pos"] = post
	u["tilt"].position = post
	u["state"] = "idle"
	u["barm"].set_shader_parameter("col", Vector3(0.3, 0.6, 1.0))
	allies.append(u)
	return u


# ---------- road helpers
func _ribbon(pts: Array, width: float, y: float, col: Color, sh: Shader) -> void:
	# a flat strip along the lane, rounded at the bends by fans of triangles
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h: float = width * 0.5
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var d: Vector3 = b - a
		if d.length() < 0.0001:
			continue
		var n: Vector3 = Vector3(-d.z, 0.0, d.x).normalized() * h
		var up := Vector3(0, y, 0)
		for v in [a - n, a + n, b + n, a - n, b + n, b - n]:
			st.add_vertex(v + up)
		for j in 12:
			var a0: float = TAU * j / 12.0
			var a1: float = TAU * (j + 1) / 12.0
			st.add_vertex(b + up)
			st.add_vertex(b + up + Vector3(cos(a0), 0.0, sin(a0)) * h)
			st.add_vertex(b + up + Vector3(cos(a1), 0.0, sin(a1)) * h)
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("col", Vector3(col.r, col.g, col.b))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func can_place(p: Vector3) -> bool:
	if p.x < 0.6 or p.x > 18.6 or p.z < 0.7 * zs or p.z > 10.1 * zs:
		return false
	if road_gap(p) < road_w * 0.5 + 0.3:
		return false
	var px := Vector2(p.x / s, p.z / (s * zs))
	for r in lv["blocks"]:
		if r.grow(6.0).has_point(px):
			return false
	for t in towers:
		if t["tilt"].position.distance_to(p) < 0.95:
			return false
	if cannon != null and cannon["tilt"].position.distance_to(p) < 0.95:
		return false
	return true


func road_gap(p: Vector3) -> float:
	var best: float = 1e9
	for pts in lanes:
		for i in pts.size() - 1:
			var a: Vector3 = pts[i]
			var ab: Vector3 = pts[i + 1] - a
			var u: float = clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
			best = minf(best, (a + ab * u).distance_to(p))
	return best


func at(lane: int, d: float) -> Vector3:
	var pts: Array = lanes[lane]
	var acc: float = 0.0
	for i in pts.size() - 1:
		var seg: float = pts[i].distance_to(pts[i + 1])
		if acc + seg >= d:
			return pts[i].lerp(pts[i + 1], (d - acc) / maxf(seg, 0.0001))
		acc += seg
	return pts[pts.size() - 1]


func nearest_road(p: Vector3) -> Array:
	# [lane, distance along it, gap to the point]
	var best: Array = [0, 0.0, 1e9]
	for l in lanes.size():
		var d: float = 1.0
		while d < lane_tot[l] - 0.5:
			var gap: float = at(l, d).distance_to(p)
			if gap < best[2]:
				best = [l, d, gap]
			d += 0.25
	return best


# ---------- fighting
func hurt(u: Dictionary, dmg: float) -> void:
	# a shot can land after its target has already run off the map
	if u["state"] == "die" or not is_instance_valid(u["tilt"]):
		return
	u["hp"] -= dmg
	u["hit"] = 1.0
	u["bar"].visible = true
	u["barm"].set_shader_parameter("frac", clampf(u["hp"] / u["max"], 0.0, 1.0))
	if u["hp"] <= 0.0:
		u["state"] = "die"
		u["t"] = 0.0
		u["bar"].visible = false
		play(u, "die")
		var bounty: int = KINDS[u["k"]][8]
		if bounty > 0:
			kills += 1
			if mode != "raid":
				gold += bounty


func face(u: Dictionary, dir: Vector3, dt: float) -> void:
	if dir.length() < 0.001:
		return
	# never a flat profile: sideways walkers turn their face and chest part-way to the camera
	var fd: Vector3 = (dir + Vector3(0, 0, 0.2) * absf(dir.x)).normalized()
	u["yaw"] = lerp_angle(u["yaw"], atan2(-fd.x, -fd.z), minf(1.0, dt * 7.0))
	u["root"].rotation.y = u["yaw"]


func walk_anim(u: Dictionary, speed: float) -> void:
	play(u, "walk")
	if u["anim"] == null or not u["lens"].has("walk"):
		return
	# short legs would need a frantic cadence to cover the ground; cap it and accept a little glide
	u["anim"].speed_scale = clampf(speed / u["stride"] * u["lens"]["walk"], 0.0, 1.6)
	var ap: float = u["anim"].current_animation_position / u["lens"]["walk"]
	var side: Vector3 = Vector3(-u["dir"].z, 0, u["dir"].x)
	for st in [[0.15, -1.0], [0.65, 1.0]]:
		if u["lastph"] < st[0] and ap >= st[0] and speed > 0.05:
			_footfall(u["pos"] + side * st[1] * 0.055 + u["dir"] * 0.05, u["yaw"], 3)
	u["lastph"] = ap


func swing(u: Dictionary, target: Dictionary) -> void:
	# one punch per pass of the attack clip, landing a little past half way
	play(u, "attack")
	if u["anim"] == null or not u["lens"].has("attack"):
		return
	var ap: float = u["anim"].current_animation_position / u["lens"]["attack"]
	if ap > 0.5 and not u["swing"]:
		u["swing"] = true
		hurt(target, KINDS[u["k"]][7] * float(u.get("pow", 1.0)))
		_footfall(target["pos"] + Vector3(0, 0.25, 0), 0.0, 2)
	elif ap < 0.3:
		u["swing"] = false


# ---------- waves
func _solo(dt: float) -> void:
	# the chef fights alone: he cannot be knocked out, and his ladle sweeps everything next to him
	chef["hp"] = chef["max"]
	aura_t -= dt
	if aura_t > 0.0:
		return
	aura_t = 0.7
	var any: bool = false
	for e in foes.duplicate():
		if e["state"] != "die" and e["pos"].distance_to(chef["pos"]) < 1.25:
			hurt(e, 5.0 + wave * 0.8)
			any = true
	if any:
		for j in 8:
			var ang: float = TAU * j / 8.0
			_puff(chef["pos"] + Vector3(0, 0.3, 0), Vector3(cos(ang), 0.2, sin(ang)) * 1.3, 0.35, 1.4, Color(1, 1, 0.9))


# ---------- rats bought one at a time: by the player in a raid, by both sides in a versus match
func incoming(kind: String) -> void:
	# bought rats toughen as the match goes on, so no kitchen can hold out for ever
	var grow: float = pow(1.7, clock / 60.0) * 1.3 if mode == "raid" else pow(1.6, clock / 60.0)
	var hpx: float = float(lv["hp"]) * (0.6 if kind == "king" else 0.8) * grow
	_add_foe(kind, randi() % lanes.size(), hpx)


func _send(i: int) -> void:
	if state == "won" or state == "lost":
		return
	var cost: int = RATS[i][2]
	if mode == "raid":
		if coins >= cost:
			coins -= cost
			incoming(RATS[i][0])
	elif peer != null and gold >= cost:
		gold -= cost
		peer.incoming(RATS[i][0])


func _duel(dt: float) -> void:
	state = "wave"
	inc_t += dt
	if inc_t >= 1.0:
		inc_t -= 1.0
		# a raided kitchen earns slowly and gets nothing for kills, or the rats could never get through
		gold += 2 if mode == "raid" else 5
		coins += 10
	if mode == "raid":
		time_left -= dt
		if time_left <= 0.0:
			time_left = 0.0
			state = "won"
			_end_screen(true)
			print("GAME3D RAIDOVER cheese=%d kills=%d" % [cheese, kills])
	# whoever plays by itself here also buys rats now and then
	if (role == "ai" or demo) and (peer != null or mode == "raid"):
		send_t -= dt
		if send_t <= 0.0:
			send_t = randf_range(1.2, 3.5)
			var purse: int = coins if mode == "raid" else gold - 90
			var pick: int = -1
			for i in RATS.size():
				if RATS[i][2] <= purse and randf() < 0.55:
					pick = i
			if pick >= 0:
				if mode == "raid":
					_send(pick)
				elif towers.size() >= 2:
					gold -= RATS[pick][2]
					peer.incoming(RATS[pick][0])


func rival_done(player_won: bool) -> void:
	if state == "won" or state == "lost":
		return
	state = "won" if player_won else "lost"
	_end_screen(player_won)
	print("GAME3D VERSUS player_won=%s cheese=%d" % [str(player_won), cheese])


func score() -> int:
	return kills * 10 + cheese * 50


func _order_close() -> void:
	# pay out the ticket of the wave that just ended
	if order.is_empty():
		return
	var ok: bool = (order[1] == "nolose" and w_lost == 0) or (order[1] == "build" and w_build >= 1) or (order[1] == "cards" and w_cards >= 2)
	if ok:
		gold += order[2]
		_toast("订单完成  +%d 金币" % order[2])
	order = []


func _combos() -> void:
	# neighbouring towers that make a dish together both hit harder
	for t in towers:
		var was: float = t.get("combo", 1.0)
		t["combo"] = 1.0
		for o in towers:
			if is_same(o, t) or o["tilt"].position.distance_to(t["tilt"].position) > 1.9:
				continue
			var pair: Array = [t["k"], o["k"]]
			if ("chili" in pair and "cook" in pair) or ("meat" in pair and "pepper" in pair):
				t["combo"] = 1.25
		if t["combo"] > was and state != "won" and state != "lost":
			_toast("搭配成功：%s  伤害 +25%%" % ("麻辣锅" if t["k"] in ["chili", "cook"] else "黑椒肉丸"))


func start_wave() -> void:
	_order_close()
	wave += 1
	if mode == "menu":
		wave = mini(wave, 4)
	w_lost = 0
	w_build = 0
	w_cards = 0
	order = ORDERS[randi() % ORDERS.size()]
	state = "wave"
	queue = []
	spawn_clock = 0.0
	# never more than a phone can draw: past that size the rats get tougher instead of more numerous
	var n: int = mini(8 + wave * 3, 38)
	var t: float = 0.5
	var hpx: float = (1.0 + 0.36 * (wave - 1)) * float(lv["hp"]) * hard * (pow(1.11, float(wave - 10)) if wave > 10 else 1.0) * (0.5 if mode == "solo" else 1.0)
	for i in n:
		var k: String = "grunt"
		if wave >= 4 and i % 6 == 5:
			k = "fat"
		elif wave >= 3 and i % 5 == 3:
			k = "bomber"
		elif wave >= 2 and i % 4 == 2:
			k = "shield"
		queue.append([t, k, i % lanes.size(), hpx])
		t += maxf(0.75, 1.25 - wave * 0.04)
	if wave % 5 == 0 and mode != "challenge":
		queue.append([t + 1.0, "king", 0, (1.0 if wave % 10 == 0 else 0.4) * (1.0 + 0.5 * float(wave / 10 - 1) if wave > 10 else 1.0)])
	wave_end = t
	if wave < last_wave:
		_toast("第 %d 波" % wave)
	else:
		_toast("最后一波  鼠王来了" if mode == "story" else "最后一波")


func build(i: int, k: String) -> bool:
	if mode == "solo":
		return false
	var td: Array = TOWERS[k]
	if spots[i]["tower"] != null or gold < td[8]:
		return false
	var t: Variant = _make_tower(k, td, spots[i]["pos"])
	if t == null:
		return false
	gold -= td[8]
	t["spot"] = i
	spots[i]["tower"] = t
	towers.append(t)
	w_build += 1
	_footfall(spots[i]["pos"] + Vector3(0, 0.1, 0), 0.0, 12)
	if k == "house":
		# three cats take up posts on the nearest stretch of road
		var nr: Array = nearest_road(spots[i]["pos"])
		for j in 3:
			var c: Variant = _add_ally("cat", at(nr[0], clampf(nr[1] + (j - 1) * 0.45, 0.5, lane_tot[nr[0]] - 0.5)))
			if c != null:
				t["cats"].append(c)
	_combos()
	return true


func up_cost(t: Dictionary) -> int:
	return int(t["td"][8] * 0.8 * t["lvl"])


func upgrade(t: Dictionary) -> bool:
	if t["lvl"] >= 3 or gold < up_cost(t):
		return false
	gold -= up_cost(t)
	w_build += 1
	t["lvl"] += 1
	t["grow"] = 0.7
	_footfall(t["tilt"].position + Vector3(0, 0.3, 0), 0.0, 10)
	for c in t["cats"]:
		c["max"] *= 1.5
		c["hp"] = c["max"]
	return true


func sell(t: Dictionary) -> void:
	gold += int(t["td"][8] * 0.6 * t["lvl"])
	for c in t["cats"]:
		c["tilt"].queue_free()
		drop(allies, c)
	spots[t["spot"]]["tower"] = null
	t["tilt"].queue_free()
	drop(towers, t)
	_combos()


func tower_dmg(t: Dictionary) -> float:
	return t["td"][6] * (1.0 + 0.55 * (t["lvl"] - 1)) * float(t.get("combo", 1.0))


func lead_foe() -> Variant:
	var best: Variant = null
	for e in foes:
		if e["state"] != "die" and (best == null or lane_tot[e["lane"]] - e["d"] < lane_tot[best["lane"]] - best["d"]):
			best = e
	return best


func zone_col(k: String) -> Color:
	if k == "chili":
		return Color(1.0, 0.45, 0.15)
	if k == "ice":
		return Color(0.7, 0.9, 1.0)
	return Color(1.0, 0.9, 0.4)


func cast(i: int, pos: Vector3) -> void:
	if card_cd[i] > 0.0:
		return
	card_cd[i] = CARDS[i][3] * (0.5 if mode == "solo" else 1.0)
	w_cards += 1
	all_cards += 1
	var k: String = CARDS[i][0]
	zones.append({"k": k, "pos": pos, "t": 0.0, "life": 5.0 if k == "chili" else (4.0 if k == "ice" else 7.0), "r": 1.5})
	for j in 16:
		var ang: float = TAU * j / 16.0
		_puff(pos + Vector3(0, 0.1, 0), Vector3(cos(ang), 0.5, sin(ang)) * 1.2, 0.7, 1.8, zone_col(k))


func fire_cannon() -> void:
	var e: Variant = lead_foe()
	if cannon == null or cannon_cd > 0.0 or e == null:
		return
	cannon_cd = 4.0 if mode == "solo" else 9.0
	gun_used = true
	cannon["kick"] = 1.0
	_shoot(cannon, e, 14.0)


func use_skill() -> void:
	if skill_cd > 0.0:
		return
	gun_used = true
	if mode == "solo" and chef != null:
		# the chef's stomp: everything close to him takes a heavy hit
		skill_cd = 10.0
		_toast("震锅")
		for e in foes.duplicate():
			if e["pos"].distance_to(chef["pos"]) < 2.6:
				hurt(e, 26.0)
		for j in 20:
			var ang: float = TAU * j / 20.0
			_puff(chef["pos"] + Vector3(0, 0.15, 0), Vector3(cos(ang), 0.3, sin(ang)) * 2.4, 0.6, 2.2, Color(1.0, 0.85, 0.5))
		return
	skill_cd = 30.0
	rally = 7.0
	_toast("全员开工")
	if chef != null:
		_footfall(chef["pos"] + Vector3(0, 0.4, 0), 0.0, 14)


func _mote(pos: Vector3, vel: Vector3, life: float, sz: float, col: Color, grow: float) -> void:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(col.r, col.g, col.b, 0.0)
	var n := MeshInstance3D.new()
	n.mesh = puff_mesh
	n.material_override = m
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.position = pos
	add_child(n)
	motes.append({"n": n, "m": m, "t": 0.0, "life": life, "v": vel, "sz": sz, "c": col, "grow": grow, "ph": randf() * TAU})


func _ambient(dt: float) -> void:
	fx_t -= dt
	if fx_t <= 0.0:
		fx_t = 0.22
		for f in lv.get("fx", []):
			var at_p: Vector3 = Vector3(f[1] * s, 0.0, f[2] * s * zs) + front
			if f[0] == "steam":
				_mote(at_p + Vector3(randf_range(-0.12, 0.12), 0, 0), Vector3(randf_range(-0.05, 0.05), 0.42, 0), 2.4, 3.2, Color(1, 1, 1, 0.34), 2.2)
			elif f[0] == "smoke":
				_mote(at_p + Vector3(randf_range(-0.15, 0.15), 0, 0), Vector3(randf_range(0.02, 0.14), 0.5, 0), 3.0, 4.0, Color(0.75, 0.73, 0.7, 0.3), 2.6)
	air_t -= dt
	var air: String = lv.get("air", "")
	if air != "" and air_t <= 0.0:
		var spot: Vector3 = Vector3(randf_range(0.5, 18.7), 0.0, randf_range(0.5, 10.3) * zs) + front
		if air == "snow":
			air_t = 0.07
			_mote(spot, Vector3(randf_range(-0.1, 0.1), -0.32, 0), 3.5, 0.8, Color(0.92, 0.97, 1.0, 0.75), 0.0)
		elif air == "fireflies":
			air_t = 0.3
			_mote(spot, Vector3(randf_range(-0.25, 0.25), randf_range(-0.1, 0.2), 0), 4.0, 1.0, Color(0.95, 1.0, 0.45, 0.95), 0.0)
		else:
			air_t = 0.14
			_mote(spot, Vector3(randf_range(0.03, 0.12), randf_range(0.02, 0.1), 0), 5.0, 0.6, Color(1.0, 0.95, 0.8, 0.5), 0.0)
	for i in range(motes.size() - 1, -1, -1):
		var mo: Dictionary = motes[i]
		mo["t"] += dt
		var uu: float = mo["t"] / mo["life"]
		if uu >= 1.0:
			mo["n"].queue_free()
			motes.remove_at(i)
			continue
		mo["n"].position += (mo["v"] + Vector3(sin(mo["t"] * 1.7 + mo["ph"]) * 0.06, 0, 0)) * dt
		mo["n"].scale = Vector3.ONE * mo["sz"] * (1.0 + uu * mo["grow"])
		var mc: Color = mo["c"]
		mc.a = mo["c"].a * sin(uu * PI)
		mo["m"].albedo_color = mc


# ---------- first-time guide on level 1: one instruction at a time, each waits until the player has done it
func _tutorial(dt: float) -> void:
	if tut < 0 or not hud.has("tut"):
		return
	var lines: Array = ["点一下地板上的空地，造第一座炮台", "点左下角的食材卡，再点面粉路，砸到老鼠脚下", "点一下主厨，再点路上的位置，让他去拦老鼠", "右下角：主炮手动开火，拳头是主厨技能，试一个", "点炮台可以升级或卖掉。守住储藏室里的奶酪！"]
	tut_t += dt
	var done: bool = false
	if tut == 0:
		# the first wave waits for the first tower
		if wave == 0:
			wave_wait = maxf(wave_wait, 2.0)
		done = towers.size() >= 1
	elif tut == 1:
		done = all_cards >= 1
	elif tut == 2:
		done = chef_moved
	elif tut == 3:
		done = gun_used
	else:
		done = tut_t > 6.0
	if done:
		tut += 1
		tut_t = 0.0
	if tut >= lines.size():
		tut = -1
		hud["tut"].text = ""
		hud["tutbg"].visible = false
		Save.put("tutorial", true)
		return
	hud["tut"].text = "%d/%d  %s" % [tut + 1, lines.size(), lines[tut]]
	hud["tutbg"].visible = true


# ---------- challenge: three rivals score alongside, wave for wave
func _rivals(dt: float) -> void:
	if rivals.is_empty() or not hud.has("rank0"):
		return
	rival_t -= dt
	if rival_t > 0.0:
		return
	rival_t = 0.3
	var u: float = 0.0
	if wave > 0:
		u = clampf((float(wave - 1) + clampf(spawn_clock / maxf(wave_end + 12.0, 1.0), 0.0, 1.0)) / float(last_wave), 0.0, 1.0)
	if state == "won" or state == "lost":
		u = 1.0
	var rows: Array = [["你", float(score()), true]]
	for rv in rivals:
		rv["now"] = 1000.0 + (rv["final"] - 1000.0) * pow(u, 1.15)
		rows.append([rv["name"], rv["now"], false])
	rows.sort_custom(func(a, b): return a[1] > b[1])
	for i in rows.size():
		var lb: Label = hud["rank%d" % i]
		lb.text = "%d  %s   %d" % [i + 1, rows[i][0], int(rows[i][1])]
		lb.add_theme_color_override("font_color", Color(1.0, 0.86, 0.3) if rows[i][2] else Color(1.0, 0.95, 0.85))


func my_rank() -> int:
	var r: int = 1
	for rv in rivals:
		if rv["final"] > float(score()):
			r += 1
	return r


func _process(dt: float) -> void:
	frame += 1
	clock += dt
	if mode == "menu":
		cheese = 20
	if mode == "menu" or role == "ai":
		ui.visible = false
	if mode == "solo" and chef != null:
		_solo(dt)
	_ambient(dt)
	_tutorial(dt)
	_rivals(dt)
	if state == "won" or state == "lost":
		_sync_hud()
		return
	if bot:
		_demo(dt)
	cannon_cd = maxf(0.0, cannon_cd - dt)
	skill_cd = maxf(0.0, skill_cd - dt)
	rally = maxf(0.0, rally - dt)
	for i in 3:
		card_cd[i] = maxf(0.0, card_cd[i] - dt)
	# ---- waves
	if duel:
		_duel(dt)
	elif state == "build":
		wave_wait -= dt
		if wave_wait <= 0.0:
			start_wave()
	elif state == "wave":
		spawn_clock += dt
		while queue.size() > 0 and queue[0][0] <= spawn_clock:
			var q: Array = queue.pop_front()
			_add_foe(q[1], q[2], q[3])
		if queue.is_empty() and foes.is_empty():
			if wave >= last_wave:
				_order_close()
				state = "won"
				_end_screen(true)
				print("GAME3D WON clock=%.0f cheese=%d gold=%d towers=%d kills=%d" % [clock, cheese, gold, towers.size(), kills])
				return
			state = "build"
			wave_wait = 5.0
			gold += 20 + wave * 4
		elif queue.is_empty() and wave < last_wave and spawn_clock > wave_end + 12.0 and foes.size() < 45:
			# the next wave does not wait for stragglers
			gold += 20 + wave * 4
			start_wave()
	# ---- ingredient zones on the road
	for i in range(zones.size() - 1, -1, -1):
		var z: Dictionary = zones[i]
		z["t"] += dt
		if z["t"] >= z["life"]:
			zones.remove_at(i)
			continue
		if frame % 6 == 0:
			var a2: float = randf() * TAU
			_puff(z["pos"] + Vector3(cos(a2), 0.0, sin(a2)) * randf() * z["r"] + Vector3(0, 0.05, 0), Vector3(0, 0.5, 0), 0.6, 1.4, zone_col(z["k"]))
		for e in foes:
			if e["state"] != "die" and e["pos"].distance_to(z["pos"]) < z["r"]:
				if z["k"] == "chili":
					e["burn"] = 0.5
				elif z["k"] == "ice":
					e["slow"] = 0.4
					e["frozen"] = 0.3
				else:
					e["slow"] = 1.5
	# ---- allies: step out to the nearest rat near their post, fight it, walk back
	for a in allies:
		a["hit"] = maxf(0.0, a["hit"] - dt * 5.0)
		a["mat"].set_shader_parameter("flash", a["hit"] * 0.5)
		if a["state"] == "die":
			# knocked out: back on their feet after a rest
			a["t"] += dt
			a["foe"] = null
			if a["t"] > 8.0:
				a["hp"] = a["max"]
				a["state"] = "idle"
				a["an"] = ""
				a["bar"].visible = false
				play(a, "walk")
			continue
		if a["foe"] == null and a["hp"] < a["max"]:
			a["hp"] = minf(a["max"], a["hp"] + dt * 3.0)
			a["barm"].set_shader_parameter("frac", a["hp"] / a["max"])
		var best: Variant = a["foe"]
		if best != null and (best["state"] == "die" or best["pos"].distance_to(a["post"]) > 1.7):
			best = null
		if best == null:
			for e in foes:
				if e["state"] != "die" and e["held"] == null and e["pos"].distance_to(a["post"]) < 1.3 and (best == null or e["pos"].distance_to(a["pos"]) < best["pos"].distance_to(a["pos"])):
					best = e
		a["foe"] = best
		var goal: Vector3 = a["post"] if best == null else best["pos"]
		var to: Vector3 = goal - a["pos"]
		var reach: float = (a["rad"] + best["rad"] + 0.12) if best != null else 0.06
		if to.length() > reach:
			a["dir"] = to.normalized()
			a["pos"] += a["dir"] * minf(a["spd"] * dt, to.length() - reach)
			face(a, a["dir"], dt)
			walk_anim(a, a["spd"])
		elif best != null:
			a["dir"] = to.normalized()
			face(a, a["dir"], dt)
			best["held"] = a
			swing(a, best)
		else:
			walk_anim(a, 0.0)
		a["tilt"].position = a["pos"]
	# ---- rats
	for i in range(foes.size() - 1, -1, -1):
		var e: Dictionary = foes[i]
		e["hit"] = maxf(0.0, e["hit"] - dt * 5.0)
		e["slow"] = maxf(0.0, e["slow"] - dt)
		e["mat"].set_shader_parameter("flash", e["hit"] * 0.5)
		if e["state"] == "die":
			e["t"] += dt
			var dl: float = e["lens"].get("die", 1.0)
			if e["t"] > dl + 0.5:
				# sink into the flour and go
				e["tilt"].position.y -= dt * 0.5
				if e["t"] > dl + 1.3:
					e["tilt"].queue_free()
					foes.remove_at(i)
			continue
		if e["burn"] > 0.0:
			e["burn"] -= dt
			hurt(e, 5.0 * dt)
			if e["state"] == "die":
				continue
		var holder: Variant = e["held"]
		if holder != null and (holder["state"] == "die" or not is_same(holder["foe"], e) or holder["pos"].distance_to(e["pos"]) > holder["rad"] + e["rad"] + 0.3):
			holder = null
			e["held"] = null
		if holder != null:
			# stopped by a defender: square up and trade blows
			e["dir"] = (holder["pos"] - e["pos"]).normalized()
			face(e, e["dir"], dt)
			swing(e, holder)
			continue
		if e["frozen"] > 0.0:
			e["frozen"] -= dt
			walk_anim(e, 0.0)
			continue
		# keep a body's distance: slow down behind whoever is just ahead, on this road or one merging in
		var room: float = 1.0
		for o in foes:
			# rats pinned by a defender do not hold up the rest: the others run past
			if is_same(o, e) or o["state"] == "die" or o["held"] != null:
				continue
			var gap: Vector3 = o["pos"] - e["pos"]
			var gl: float = gap.length()
			var need: float = e["rad"] + o["rad"]
			if gl < need * 1.6 and gap.dot(e["dir"]) > 0.0 and o["cur"] <= e["spd"]:
				room = minf(room, clampf((gl - need * 0.85) / (need * 0.75), 0.0, 1.0))
		var want: float = e["spd"] * room * (0.5 if e["slow"] > 0.0 else 1.0)
		e["cur"] = lerpf(e["cur"], want, minf(1.0, dt * 6.0))
		e["d"] += e["cur"] * dt
		var p: Vector3 = at(e["lane"], e["d"])
		var dir: Vector3 = at(e["lane"], e["d"] + 0.25) - p
		if dir.length() > 0.001:
			e["dir"] = dir.normalized()
		var side: Vector3 = Vector3(-e["dir"].z, 0, e["dir"].x)
		e["pos"] = p + side * e["lat"]
		e["tilt"].position = e["pos"]
		face(e, e["dir"], dt)
		walk_anim(e, e["cur"])
		if e["d"] >= lane_tot[e["lane"]] - 0.9:
			# at the cheese: take a bite and scurry off
			cheese -= KINDS[e["k"]][9]
			w_lost += 1
			_footfall(e["pos"] + Vector3(0, 0.2, 0), 0.0, 8)
			e["tilt"].queue_free()
			foes.remove_at(i)
			if cheese <= 0:
				cheese = 0
				state = "lost"
				_end_screen(false)
				print("GAME3D LOST wave=%d clock=%.0f gold=%d towers=%d kills=%d" % [wave, clock, gold, towers.size(), kills])
				return
	# ---- towers turn to the rat furthest along in range and fire
	var all_t: Array = towers.duplicate()
	if cannon != null:
		all_t.append(cannon)
	for t in all_t:
		var td: Array = t["td"]
		t["kick"] = maxf(0.0, t["kick"] - dt * 5.0)
		t["grow"] = minf(1.0, t["grow"] + dt * 1.6)
		var sc: float = td[1] * TS * (1.0 + 0.09 * (t["lvl"] - 1)) * (0.2 + 0.8 * ease(t["grow"], 0.4))
		t["inst"].scale = Vector3(1.0 + t["kick"] * 0.06, 1.0 - t["kick"] * 0.08, 1.0 + t["kick"] * 0.06) * sc
		var best: Variant = null
		if td[2] > 0.0 and t["grow"] >= 1.0:
			for e in foes:
				if e["state"] == "die":
					continue
				var dd: float = t["tilt"].position.distance_to(e["pos"])
				if dd < td[2] and (best == null or lane_tot[e["lane"]] - e["d"] < lane_tot[best["lane"]] - best["d"]):
					best = e
		if best != null:
			var to: Vector3 = best["pos"] - t["tilt"].position
			if td[5]:
				t["yaw"] = lerp_angle(t["yaw"], atan2(-to.x, -to.z), minf(1.0, dt * 6.0))
			if t["k"] != "pop":
				t["cd"] -= dt * (1.8 if rally > 0.0 else 1.0)
				if t["cd"] <= 0.0:
					t["cd"] = td[3]
					t["kick"] = 1.0
					if t["k"] == "cook":
						# a burst of steam slows everything around the cooker
						for e in foes:
							if e["state"] != "die" and e["pos"].distance_to(t["tilt"].position) < td[7]:
								e["slow"] = 2.0
								hurt(e, tower_dmg(t))
						for j in 14:
							var ang: float = TAU * j / 14.0
							_puff(t["tilt"].position + Vector3(0, 0.5, 0), Vector3(cos(ang), 0.25, sin(ang)) * 1.6, 0.8, 2.2, Color(1.0, 0.97, 0.9))
					else:
						_shoot(t, best, tower_dmg(t))
		t["root"].rotation.y = t["yaw"]
	for i in range(shots.size() - 1, -1, -1):
		var sh: Dictionary = shots[i]
		sh["t"] += dt / sh["life"]
		if sh["target"] != null and sh["target"]["state"] != "die":
			sh["to"] = sh["target"]["pos"] + Vector3(0, 0.2, 0)
		if sh["t"] >= 1.0:
			if sh["splash"] > 0.0:
				for e in foes:
					if e["pos"].distance_to(sh["to"]) < sh["splash"]:
						hurt(e, sh["dmg"])
				_footfall(sh["to"], 0.0, 10)
			elif sh["target"] != null:
				hurt(sh["target"], sh["dmg"])
				_footfall(sh["to"], 0.0, 2)
			sh["n"].queue_free()
			shots.remove_at(i)
			continue
		var pp: Vector3 = sh["from"].lerp(sh["to"], sh["t"])
		pp.y += sin(sh["t"] * PI) * sh["arc"]
		sh["n"].position = pp
	for i in range(puffs.size() - 1, -1, -1):
		var pf: Dictionary = puffs[i]
		pf["t"] += dt
		var uu: float = pf["t"] / pf["life"]
		if uu >= 1.0:
			pf["n"].queue_free()
			puffs.remove_at(i)
			continue
		pf["n"].position += pf["v"] * dt
		pf["v"] *= 1.0 - minf(1.0, dt * 3.0)
		pf["n"].scale = Vector3.ONE * (0.8 + uu * 2.6) * pf["sz"]
		var pc: Color = pf["c"]
		pc.a = 0.75 * (1.0 - uu)
		pf["m"].albedo_color = pc
	for i in range(prints.size() - 1, -1, -1):
		var pr: Dictionary = prints[i]
		pr["t"] += dt
		if pr["t"] >= 6.0:
			pr["n"].queue_free()
			prints.remove_at(i)
			continue
		pr["m"].albedo_color = Color(0.5, 0.37, 0.27, 0.55 * (1.0 - pr["t"] / 6.0))
	_sync_hud()
	if frame % 150 == 0:
		print("GAME3D f=%d t=%.0f state=%s wave=%d foes=%d gold=%d cheese=%d towers=%d kills=%d" % [frame, clock, state, wave, foes.size(), gold, cheese, towers.size(), kills])


func _shoot(t: Dictionary, target: Dictionary, dmg: float) -> void:
	var td: Array = t["td"]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = td[4]
	var n := MeshInstance3D.new()
	n.mesh = puff_mesh
	n.material_override = m
	n.scale = Vector3.ONE * (3.4 if t["k"] == "pop" else (2.4 if td[3] > 1.0 else 1.3))
	add_child(n)
	var from: Vector3 = t["tilt"].position + Vector3(0, 0.75 * td[1] * TS, 0)
	var to: Vector3 = target["pos"] + Vector3(0, 0.2, 0)
	var lob: bool = t["k"] == "meat" or t["k"] == "pop"
	var keep: Variant = null
	if td[7] <= 0.0:
		keep = target
	shots.append({"n": n, "from": from, "to": to, "t": 0.0, "life": clampf(from.distance_to(to) / (4.5 if lob else 7.0), 0.12, 1.2), "arc": 1.1 if lob else 0.05,
		"target": keep, "dmg": dmg, "splash": td[7]})


func _puff(pos: Vector3, vel: Vector3, life: float, sz: float, col: Color) -> void:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(col.r, col.g, col.b, 0.75)
	var n := MeshInstance3D.new()
	n.mesh = puff_mesh
	n.material_override = m
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.position = pos
	add_child(n)
	puffs.append({"n": n, "m": m, "t": 0.0, "life": life, "v": vel, "sz": sz, "c": col})


func _footfall(pos: Vector3, yaw: float, count: int) -> void:
	for i in count:
		_puff(pos + Vector3(randf_range(-0.03, 0.03), 0.02, randf_range(-0.03, 0.03)), Vector3(randf_range(-0.22, 0.22), randf_range(0.15, 0.38), randf_range(-0.22, 0.22)), randf_range(0.5, 0.9), 1.0, Color(1.0, 0.97, 0.9))
	if count != 3 or prints.size() > 160:
		return
	var pm := StandardMaterial3D.new()
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pm.albedo_color = Color(0.5, 0.37, 0.27, 0.55)
	var pn := MeshInstance3D.new()
	pn.mesh = puff_mesh
	pn.material_override = pm
	pn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pn.position = Vector3(pos.x, 0.004, pos.z)
	pn.rotation = Vector3(0.0, yaw, 0.0)
	pn.scale = Vector3(1.15, 0.04, 1.9)
	add_child(pn)
	prints.append({"n": pn, "m": pm, "t": 0.0})


# ---------- touch
func ground_at(screen: Vector2) -> Vector3:
	# the camera works in the same stretched coordinates as touches and the interface
	var o: Vector3 = cam.project_ray_origin(screen)
	var d: Vector3 = cam.project_ray_normal(screen)
	if absf(d.y) < 0.0001:
		return Vector3.ZERO
	return o + d * (-o.y / d.y)


func to_screen(world: Vector3) -> Vector2:
	return cam.unproject_position(world)


func _unhandled_input(ev: InputEvent) -> void:
	if not (ev is InputEventMouseButton):
		return
	var mb: InputEventMouseButton = ev
	if not mb.pressed or mb.button_index != MOUSE_BUTTON_LEFT or mode == "menu" or mode == "raid" or role == "ai":
		return
	if state == "won" or state == "lost":
		return
	var g: Vector3 = ground_at(mb.position)
	if armed != "":
		var ci: int = 0
		for i in 3:
			if CARDS[i][0] == armed:
				ci = i
		cast(ci, g)
		armed = ""
		return
	if mode == "solo" and armed == "" and chef != null:
		var nr0: Array = nearest_road(g)
		chef["post"] = at(nr0[0], nr0[1])
		chef_moved = true
		mark.visible = true
		mark.position = chef["post"] + Vector3(0, 0.03, 0)
		return
	if chef_sel and chef != null:
		var nr: Array = nearest_road(g)
		if nr[2] < 1.2:
			chef["post"] = at(nr[0], nr[1])
			chef_moved = true
		chef_sel = false
		_close_ring()
		return
	if chef != null and chef["pos"].distance_to(g) < 0.55:
		_close_ring()
		chef_sel = true
		mark.visible = true
		mark.position = chef["pos"] + Vector3(0, 0.03, 0)
		return
	# a tap on a tower opens its menu; a tap on free floor offers to build there
	var hit: int = -1
	var free: int = -1
	for i in spots.size():
		if spots[i]["tower"] == null:
			free = i
		elif spots[i]["pos"].distance_to(g) < 0.6:
			hit = i
	if hit >= 0:
		if hit != sel:
			_open_ring(hit)
		else:
			_close_ring()
		return
	if sel >= 0:
		_close_ring()
		return
	if not can_place(g):
		_toast("这里放不了")
		return
	if free < 0:
		spots.append({"pos": g, "tower": null})
		free = spots.size() - 1
	spots[free]["pos"] = g
	_open_ring(free)


# ---------- interface drawn from the new art
func _tex(n: String) -> Texture2D:
	var path: String = "res://assets/kitchen/ui3/%s.png" % n
	if ResourceLoader.exists(path):
		return load(path)
	return null


func _img(parent: Control, n: String, rect: Rect2) -> TextureRect:
	var t := TextureRect.new()
	t.texture = _tex(n)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.position = rect.position
	t.size = rect.size
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(t)
	return t


func _num(parent: Control, txt: String, rect: Rect2, size: int, col: Color = Color(1.0, 0.95, 0.8)) -> Label:
	var l := Label.new()
	l.text = txt
	l.position = rect.position
	l.size = rect.size
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.2, 0.1, 0.04))
	l.add_theme_constant_override("outline_size", 8)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _btn(parent: Control, n: String, rect: Rect2, cb: Callable) -> TextureButton:
	var b := TextureButton.new()
	b.texture_normal = _tex(n)
	b.ignore_texture_size = true
	b.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	b.position = rect.position
	b.size = rect.size
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


func _build_hud() -> void:
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray(["PingFang SC", "Noto Sans CJK SC", "Microsoft YaHei", "sans-serif"])
	sf.font_weight = 700
	font = sf
	var layer := CanvasLayer.new()
	add_child(layer)
	ui = Control.new()
	ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(ui)
	vw = get_viewport().get_visible_rect().size.x
	var full: Control = ui
	var tr: Control = _corner(Vector2(vw, 0.0))
	var bl: Control = _corner(Vector2(0.0, 720.0))
	var br: Control = _corner(Vector2(vw, 720.0))
	# status plank: cheese left, gold, wave
	ui = tr
	var bx: float = vw - 394.0
	_img(ui, "bar", Rect2(bx, 6, 380, 127))
	var slots: Array = [["ic_cheese", "life"], ["ic_coin", "coin"], ["ic_skull", "wave"]]
	for i in slots.size():
		var cx: float = bx + 380.0 * (0.262 + i * 0.238)
		_img(ui, slots[i][0], Rect2(cx - 28, 18, 56, 56))
		hud[slots[i][1]] = _num(ui, "", Rect2(cx - 50, 72, 100, 36), 23)
	# ingredient cards: tap a card, then tap the road
	ui = bl
	for i in CARDS.size():
		var x: float = 12.0 + i * 102.0
		_btn(ui, CARDS[i][1], Rect2(x, 572, 96, 142), _on_card.bind(i))
		_img(ui, CARDS[i][2], Rect2(x + 20, 600, 56, 56))
		hud["card%d" % i] = _num(ui, "", Rect2(x + 8, 660, 80, 34), 22, Color(0.35, 0.2, 0.1))
	# chef skill and the hand-fired cannon
	ui = br
	_btn(ui, "skill", Rect2(vw - 140, 575, 126, 130), use_skill)
	hud["skill"] = _num(ui, "", Rect2(vw - 140, 620, 126, 40), 30)
	_btn(ui, "btn_yellow", Rect2(vw - 320, 640, 170, 68), fire_cannon)
	hud["cannon"] = _num(ui, "主炮", Rect2(vw - 320, 640, 170, 64), 26, Color(0.35, 0.2, 0.05))
	ui = full
	_btn(ui, "btn_yellow", Rect2(12, 10, 104, 46), _on_speed)
	hud["speed"] = _num(ui, "x1", Rect2(12, 10, 104, 42), 22)
	_btn(ui, "btn_yellow", Rect2(122, 10, 96, 46), _to_menu)
	_num(ui, "菜单", Rect2(122, 10, 96, 42), 20, Color(0.35, 0.2, 0.05))
	hud["next"] = _num(ui, "", Rect2(226, 12, 220, 40), 22)
	# the order ticket for this wave
	hud["ticket"] = _img(ui, "ticket", Rect2(6, 140, 170, 300))
	hud["order"] = _num(ui, "", Rect2(30, 215, 122, 110), 16, Color(0.3, 0.17, 0.06))
	hud["order"].autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	hud["order"].remove_theme_constant_override("outline_size")
	hud["order2"] = _num(ui, "", Rect2(26, 335, 130, 30), 16, Color(0.6, 0.25, 0.05))
	hud["order2"].remove_theme_constant_override("outline_size")
	var tb := ColorRect.new()
	tb.color = Color(0.1, 0.05, 0.02, 0.72)
	tb.position = Vector2(vw * 0.5 - 380, 78)
	tb.size = Vector2(760, 56)
	tb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tb.visible = false
	ui.add_child(tb)
	hud["tutbg"] = tb
	hud["tut"] = _num(ui, "", Rect2(vw * 0.5 - 380, 78, 760, 54), 24)
	if mode == "story" and level == 1 and not demo and not bool(Save.take("tutorial")):
		tut = 0
	if mode == "raid":
		# the defending kitchen plays itself: its cards and cannon are not the player's to press
		bl.visible = false
		br.visible = false
		_toast("派老鼠去偷奶酪，4 分钟内偷光算赢")
	if mode == "solo":
		_toast("不能造塔：点路面让主厨过去，他身边的老鼠都会挨打")
	if duel and role == "player":
		for i in RATS.size():
			var rx: float = vw * 0.5 - 235.0 + i * 96.0
			var rb: TextureButton = _btn(ui, "ring_btn", Rect2(rx, 622, 90, 90), _send.bind(i))
			_num(rb, RATS[i][1], Rect2(-15, 18, 120, 26), 15)
			_num(rb, str(RATS[i][2]), Rect2(-5, 44, 100, 26), 18, Color(1.0, 0.85, 0.3))
			hud["rat%d" % i] = rb
		_num(ui, "派老鼠进攻", Rect2(vw * 0.5 - 200, 592, 400, 30), 18)
	if mode == "versus" and role == "player":
		# the rival's kitchen, live, in a small framed window
		var frame := ColorRect.new()
		frame.color = Color(0.2, 0.1, 0.04)
		frame.position = Vector2(vw - 724, 6)
		frame.size = Vector2(316, 182)
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ui.add_child(frame)
		var svc := SubViewportContainer.new()
		svc.stretch = true
		svc.position = Vector2(vw - 720, 10)
		svc.size = Vector2(308, 174)
		svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ui.add_child(svc)
		var sv := SubViewport.new()
		sv.own_world_3d = true
		sv.gui_disable_input = true
		sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		svc.add_child(sv)
		var other: Variant = load("res://kitchen3d.tscn").instantiate()
		other.role = "ai"
		other.peer = self
		sv.add_child(other)
		peer = other
		hud["foe"] = _num(ui, "", Rect2(vw - 720, 150, 308, 30), 18)
		_toast("造塔守家，派老鼠攻对面，谁的奶酪先光谁输")
	if mode == "challenge":
		var rb := ColorRect.new()
		rb.color = Color(0.1, 0.05, 0.02, 0.6)
		rb.position = Vector2(vw - 262, 150)
		rb.size = Vector2(250, 156)
		rb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ui.add_child(rb)
		for i in 4:
			hud["rank%d" % i] = _num(ui, "", Rect2(vw - 258, 156 + i * 36, 242, 34), 20)
	hud["toast"] = _num(ui, "", Rect2(vw * 0.5 - 300, 150, 600, 60), 38)
	hud["toast"].modulate = Color(1, 1, 1, 0)
	hud["hint"] = _num(ui, "", Rect2(vw * 0.5 - 300, 640, 600, 36), 20)
	ring = Control.new()
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(ring)


func _corner(at: Vector2) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.scale = Vector2(HS, HS)
	c.position = at * (1.0 - HS)
	ui.add_child(c)
	return c


func _on_speed() -> void:
	Engine.time_scale = 2.0 if Engine.time_scale < 1.5 else 1.0
	hud["speed"].text = "x2" if Engine.time_scale > 1.5 else "x1"


func _toast(txt: String) -> void:
	if not hud.has("toast"):
		return
	var lb: Label = hud["toast"]
	lb.text = txt
	lb.modulate = Color(1, 1, 1, 1)
	var tw := create_tween()
	tw.tween_interval(1.6)
	tw.tween_property(lb, "modulate", Color(1, 1, 1, 0), 0.6)


func _sync_hud() -> void:
	if not hud.has("coin"):
		return
	hud["life"].text = str(cheese)
	hud["coin"].text = str(coins if mode == "raid" else gold)
	hud["wave"].text = ("%d/%d" % [wave, last_wave]) if mode != "endless" else str(wave)
	if mode == "raid":
		hud["wave"].text = "%d:%02d" % [int(time_left) / 60, int(time_left) % 60]
	elif mode == "versus":
		hud["wave"].text = "对决"
		if peer != null and hud.has("foe"):
			hud["foe"].text = "对手奶酪 %d" % peer.cheese
	for i in RATS.size():
		if hud.has("rat%d" % i):
			var can: bool = (coins if mode == "raid" else gold) >= RATS[i][2]
			hud["rat%d" % i].modulate = Color(1, 1, 1) if can else Color(0.55, 0.55, 0.55)
	for i in 3:
		hud["card%d" % i].text = "" if card_cd[i] <= 0.0 else str(int(ceil(card_cd[i])))
	hud["skill"].text = "" if skill_cd <= 0.0 else str(int(ceil(skill_cd)))
	hud["cannon"].text = "主炮" if cannon_cd <= 0.0 else "%d 秒" % int(ceil(cannon_cd))
	hud["next"].text = ("下一波 %d 秒" % int(ceil(wave_wait))) if state == "build" and not duel else ""
	hud["ticket"].visible = not order.is_empty()
	hud["order"].text = order[0] if not order.is_empty() else ""
	hud["order2"].text = ("奖 %d 金币" % order[2]) if not order.is_empty() else ""
	var hint: String = ""
	if armed != "":
		hint = "点一下道路放下食材"
	elif chef_sel:
		hint = "点道路让主厨过去"
	hud["hint"].text = hint
	if chef_sel and chef != null:
		mark.position = chef["pos"] + Vector3(0, 0.03, 0)


func _on_card(i: int) -> void:
	if card_cd[i] > 0.0:
		return
	armed = "" if armed == CARDS[i][0] else CARDS[i][0]
	chef_sel = false
	_close_ring()


func _close_ring() -> void:
	sel = -1
	chef_sel = false
	mark.visible = false
	for c in ring.get_children():
		c.queue_free()


func _open_ring(i: int) -> void:
	_close_ring()
	sel = i
	mark.visible = true
	mark.position = spots[i]["pos"] + Vector3(0, 0.03, 0)
	var c: Vector2 = to_screen(spots[i]["pos"] + Vector3(0, 0.3, 0))
	c.x = clampf(c.x, 150.0, vw - 150.0)
	c.y = clampf(c.y, 150.0, 570.0)
	var t: Variant = spots[i]["tower"]
	var items: Array = []
	if t == null:
		for k in BUILD_ORDER:
			items.append([TOWERS[k][9], str(TOWERS[k][8]), gold >= TOWERS[k][8], _on_build.bind(i, k)])
	else:
		if t["lvl"] < 3:
			items.append(["升级", str(up_cost(t)), gold >= up_cost(t), _on_upgrade.bind(i)])
		items.append(["卖掉", "+%d" % int(t["td"][8] * 0.6 * t["lvl"]), true, _on_sell.bind(i)])
	for j in items.size():
		var ang: float = PI if j == 0 else 0.0
		if items.size() > 2:
			ang = -PI * 0.5 + TAU * j / float(items.size())
		var p: Vector2 = c + Vector2(cos(ang), sin(ang)) * 104.0
		var b: TextureButton = _btn(ring, "ring_btn", Rect2(p.x - 42, p.y - 42, 84, 84), items[j][3])
		b.modulate = Color(1, 1, 1) if items[j][2] else Color(0.55, 0.55, 0.55)
		_num(b, items[j][0], Rect2(-28, 14, 140, 26), 15)
		_num(b, items[j][1], Rect2(-8, 40, 100, 26), 17, Color(1.0, 0.85, 0.3))


func _on_build(i: int, k: String) -> void:
	if build(i, k):
		_close_ring()


func _on_upgrade(i: int) -> void:
	var t: Variant = spots[i]["tower"]
	if t != null and upgrade(t):
		_close_ring()


func _on_sell(i: int) -> void:
	var t: Variant = spots[i]["tower"]
	if t != null:
		sell(t)
	_close_ring()


func _end_screen(won: bool) -> void:
	if role == "ai":
		# the rival's kitchen fell (or held): tell the player's side
		if peer != null:
			peer.rival_done(not won)
		return
	if mode == "raid":
		won = not won
	if mode == "versus" and peer != null:
		peer.state = "won"
	_close_ring()
	Engine.time_scale = 1.0
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.55)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.add_child(shade)
	_img(ui, "panel", Rect2(vw * 0.5 - 230, 150, 460, 480))
	_img(ui, "ribbon", Rect2(vw * 0.5 - 250, 110, 500, 150))
	var stars: int = 0
	if won:
		stars = 3 if cheese >= 18 else (2 if cheese >= 10 else 1)
	var head: String = "守住了" if won else "奶酪被偷光了"
	var line: String = "打倒 %d 只老鼠" % kills
	if mode == "endless":
		head = "撑到第 %d 波" % wave
		if wave > int(Save.take("endless")):
			Save.put("endless", wave)
			line += "  新纪录"
		stars = 0
	elif mode == "challenge":
		head = "第 %d 名  %d 分" % [my_rank(), score()]
		stars = 4 - my_rank()
		if score() > int(Save.take("challenge")):
			Save.put("challenge", score())
			line += "  新纪录"
	elif mode == "raid":
		head = "奶酪到手" if won else "被赶出厨房了"
		line = "偷走 %d 口奶酪" % (20 - cheese)
		stars = 0
	elif mode == "versus":
		head = "你赢了" if won else "你输了"
		stars = 0
	elif mode == "solo":
		head = "一个人守住了" if won else "奶酪被偷光了"
	elif won and not demo:
		var st: Array = Save.take("stars")
		if stars > int(st[level - 1]):
			st[level - 1] = stars
			Save.put("stars", st)
		if level + 1 > int(Save.take("unlocked")) and level < LEVELS.size():
			Save.put("unlocked", level + 1)
	_num(ui, head, Rect2(vw * 0.5 - 250, 138, 500, 70), 38)
	for i in 3:
		_img(ui, "ic_star" if i < stars else "ic_star_off", Rect2(vw * 0.5 - 135 + i * 95, 290, 80, 80))
	_num(ui, line, Rect2(vw * 0.5 - 200, 390, 400, 50), 28, Color(0.35, 0.2, 0.1))
	var onward: bool = mode == "story" and won and level < LEVELS.size()
	_btn(ui, "btn_yellow", Rect2(vw * 0.5 - 205, 480, 200, 82), _next_level if onward else _restart)
	_num(ui, "下一关" if onward else "再来一局", Rect2(vw * 0.5 - 205, 480, 200, 76), 26, Color(0.1, 0.25, 0.05))
	_btn(ui, "btn_yellow", Rect2(vw * 0.5 + 5, 480, 200, 82), _to_menu)
	_num(ui, "回菜单", Rect2(vw * 0.5 + 5, 480, 200, 76), 26, Color(0.35, 0.2, 0.05))


func _to_menu() -> void:
	Engine.time_scale = 1.0
	get_tree().change_scene_to_file("res://front.tscn")


func _next_level() -> void:
	cur_level = level + 1
	get_tree().reload_current_scene()


func _restart() -> void:
	get_tree().reload_current_scene()


# ---------- self-play: builds, upgrades, uses cards and the cannon, to prove the level runs end to end
func _demo(dt: float) -> void:
	# show the build menu once at the start so the recording proves it opens on a base
	if demo and mode == "story" and role == "player" and clock > 1.0 and clock < 1.2 and sel < 0:
		_open_ring(2)
		var back: Vector3 = ground_at(to_screen(spots[2]["pos"]))
		print("GAME3D tapcheck spot=%s back=%s err=%.3f" % [str(spots[2]["pos"]), str(back), back.distance_to(spots[2]["pos"])])
	if clock < 3.2:
		return
	if clock < 3.4 and sel >= 0:
		_close_ring()
	demo_t += dt
	if demo_t < 0.6:
		return
	demo_t = 0.0
	for pl in demo_plan:
		if spots[pl[0]]["tower"] == null:
			build(pl[0], pl[1])
			return
	for t in towers:
		if t["lvl"] < 3 and gold >= up_cost(t) + 40:
			upgrade(t)
			return
	var e: Variant = lead_foe()
	if e == null:
		return
	fire_cannon()
	if foes.size() > 6:
		use_skill()
		for i in 3:
			if card_cd[i] <= 0.0:
				cast(i, at(e["lane"], maxf(1.0, e["d"] - 0.8)))
				return
