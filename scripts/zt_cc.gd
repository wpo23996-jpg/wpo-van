class_name ZtCC
extends RefCounted
# 捏角色（试做）：所有零件都在同一个模型 assets/zt/cc/cc_parts.glb 里，共用一副骨架（KayKit Rig_Medium，CC0）和一套动作。
# 零件清单在 assets/zt/cc/cc_meta.json（由 tools/cc/build_cc.py 生成）：头、上衣（含两只手臂）、裤鞋、头饰、背饰，以及每个网格换色用的色块。
# 玩家选的零件留下，其余删掉；武器和盾另外挂到手上的 handslot 骨头；再按选的颜色给衣服、头发、皮肤换色。
# 选好的角色存成一份 hero.json（user://zt_cc_hero.json），战斗和大厅照常用 ZtHero.spawn 读它，
# ZtHero.spawn 看到 "cc" 字段就调这里的 dress()。

const MODEL: String = "res://assets/zt/cc/cc_parts.glb"
const META: String = "res://assets/zt/cc/cc_meta.json"
const SHADER: String = "res://assets/zt/cc/cc_toon.gdshader"
const SAVE_PATH: String = "user://zt_cc_hero.json"
const WEAPON_DIR: String = "res://assets/zt/cc/w/"

# 零件显示名（id 来自 cc_meta.json；没写的用 id）
const NAMES: Dictionary = {
	"ActionFigure": "红头带硬汉", "AvianSwordsman": "小鸟剑士", "Barbarian": "光头灰胡", "Caveman": "野人", "Cleric": "牧师",
	"Clown": "小丑", "Driver": "司机", "Druid": "鹿角兜帽", "Engineer": "红胡子大叔", "Farmer_A": "农夫大叔", "Farmer_B": "农夫小哥",
	"Farmer": "背带裤", "Helper_A": "金发精灵", "Helper_B": "橙发精灵", "Hiker": "登山客", "Knight": "骑士", "Lorekeeper": "白胡子爷爷",
	"Mage": "法师", "MagicalGirl": "魔法少女", "Marksman": "兜帽狙击手", "MonsterCostume": "恐龙服小孩", "Monster": "恐龙", "Ninja": "忍者",
	"Paladin": "圣骑士", "PlantWarrior": "草叶战士", "Protagonist_A": "鸭舌帽女孩", "Protagonist_B": "反戴帽男孩", "Ranger": "游侠",
	"Robot_One": "机器人甲", "Robot_Two": "机器人乙", "RogueHooded": "绿兜帽", "Rogue": "棕发女侠", "SpaceRanger": "太空员",
	"Superhero": "超级英雄", "Survivalist": "老兵", "Tiefling": "小恶魔", "ToySoldier": "玩具兵", "Vampire": "吸血鬼", "Witch": "红发姑娘",
	"ActionFigure_Headband": "红头带", "Barbarian_BearHat": "熊头帽", "Clown_Hat": "小丑帽", "Driver_Sunglasses": "墨镜",
	"Engineer_Goggles": "护目镜", "Farmer_A_Hat": "草帽", "Farmer_B_Hat": "草帽（宽）", "Helper_A_Hat": "精灵帽", "Helper_B_Hat": "精灵帽（花）",
	"Hiker_Hat": "棒球帽", "Knight_Helmet": "骑士头盔", "Lorekeeper_Glasses": "圆眼镜", "Mage_Hat": "巫师帽",
	"Marksman_NightvisionGoggles": "夜视镜", "Ninja_Headband": "忍者头巾", "Ninja_Mask": "忍者面罩", "Paladin_Helmet": "圣骑士头盔",
	"Protagonist_A_Glasses": "大框眼镜", "RogueHooded_Mask": "蒙面巾", "SpaceRanger_Helmet": "太空头盔", "ToySoldier_Hat": "高筒军帽",
	"Witch_Glasses": "小圆镜", "Witch_Hat": "尖顶帽",
	"CombatMech": "机甲兵", "Hoarder": "拾荒者", "Werewolf_Man": "伐木大叔", "Werewolf_Wolf": "狼人",
	"Hoarder_FaceMask": "防尘面罩", "CombatMech_Wings": "机甲推进翼", "Hoarder_Backpack": "大背篓", "Hoarder_CollarArmor": "铁护领",
	"Hoarder_FrontPouch": "胸前小包", "Hoarder_FrontPouch_Sword": "插刀胸包",
	"AvianSwordsman_Cloak": "羽毛斗篷", "AvianSwordsman_Tail": "鸟尾巴", "Druid_Backpack": "草药包", "Engineer_Backpack": "工具背包",
	"Hiker_Backpack": "登山包", "Knight_Cape": "红披风", "Mage_Cape": "紫披风", "Paladin_Cape": "圣骑士披风", "PlantWarrior_Cloak": "叶子斗篷",
	"Protagonist_A_Backpack": "书包", "Protagonist_B_Backpack": "运动背包", "Ranger_Cape": "蓝披风", "Ranger_Quiver": "箭筒",
	"RogueHooded_Cape": "绿斗篷", "Rogue_Cape": "绿披风", "SpaceRanger_Jetpack": "喷气背包", "Superhero_Cape": "英雄披风",
	"Tiefling_Tail": "恶魔尾巴", "ToySoldier_WindupKey": "发条钥匙", "Vampire_Wings": "蝙蝠翅膀",
}
# 眼镜、面罩类可以和帽子同时戴；其余头饰算“帽子”，只能戴一顶
const FACE_WEAR: Array = ["Driver_Sunglasses", "Engineer_Goggles", "Lorekeeper_Glasses", "Marksman_NightvisionGoggles", "Ninja_Mask", "Protagonist_A_Glasses", "RogueHooded_Mask", "Witch_Glasses", "Hoarder_FaceMask"]
# 自带头巾、兜帽、头盔或特殊头型的头，戴帽子会穿模：这些头不能再戴帽子（眼镜可以）
const NO_HAT_HEADS: Array = ["Druid", "RogueHooded", "Monster", "MonsterCostume", "Robot_One", "Robot_Two", "SpaceRanger", "PlantWarrior", "AvianSwordsman", "Cleric", "Ninja", "Tiefling", "Marksman", "Protagonist_A", "Protagonist_B", "Superhero", "CombatMech", "Werewolf_Wolf"]

# 武器决定打法：[id, 显示名, 文件, attack 用哪段动作, 近战/远程, 出手时刻（秒）, 双手]
const WEAPONS: Array = [
	["none", "空手", "", "atk_punch", "melee", 0.30, false],
	["pan", "平底锅", "kitchen_pan_A", "atk_1h_chop", "melee", 0.40, false],
	["knife", "菜刀", "kitchen_knife", "atk_1h", "melee", 0.36, false],
	["sword", "单手剑", "sword_1handed", "atk_1h", "melee", 0.36, false],
	["axe", "斧头", "axe_1handed", "atk_1h_chop", "melee", 0.40, false],
	["dagger", "匕首", "dagger", "atk_1h_stab", "melee", 0.30, false],
	["wrench", "大扳手", "engineer_Wrench", "atk_1h_chop", "melee", 0.40, false],
	["mug", "大酒杯", "mug_full", "atk_1h", "melee", 0.36, false],
	["clown_hammer", "玩具锤", "clown_hammer", "atk_1h_chop", "melee", 0.40, false],
	["paladin_hammer", "战锤", "paladin_hammer", "atk_1h_chop", "melee", 0.40, false],
	["hammer", "木工锤", "Hammer", "atk_1h_chop", "melee", 0.40, false],
	["katana", "武士刀", "Ninja_Katana", "atk_1h", "melee", 0.36, false],
	["space_blade", "光剑", "SpaceRanger_Blade", "atk_1h", "melee", 0.36, false],
	["tiefling_sword", "弯刀", "Tiefling_Sword", "atk_1h", "melee", 0.36, false],
	["vampire_sword", "细剑", "Vampire_Sword", "atk_1h_stab", "melee", 0.30, false],
	["bird_sword", "羽毛剑", "AvianSwordsman_Sword", "atk_1h", "melee", 0.36, false],
	["candycane", "拐杖糖", "Candycane", "atk_1h", "melee", 0.36, false],
	["club", "狼牙棒", "Caveman_Club", "atk_1h_chop", "melee", 0.40, false],
	["pestle", "捣药杵", "Pestle", "atk_1h_chop", "melee", 0.40, false],
	["sword2", "双手巨剑", "sword_2handed", "atk_2h", "melee", 0.46, true],
	["axe2", "双手巨斧", "axe_2handed", "atk_2h_chop", "melee", 0.50, true],
	["spear", "长矛", "Caveman_Spear", "atk_2h", "melee", 0.46, true],
	["pitchfork", "草叉", "pitchfork", "atk_2h", "melee", 0.46, true],
	["broom", "扫帚", "Broom", "atk_2h", "melee", 0.46, true],
	["staff", "法杖", "staff", "atk_magic", "ranged", 0.40, false],
	["lore_staff", "长老杖", "Lorekeeper_Staff", "atk_magic", "ranged", 0.40, false],
	["wand", "魔杖", "wand", "atk_magic", "ranged", 0.40, false],
	["girl_wand", "星星棒", "MagicalGirl_Wand", "atk_magic", "ranged", 0.40, false],
	["crossbow", "手弩", "crossbow_1handed", "atk_shoot1h", "ranged", 0.12, false],
	["pistol", "手枪", "Gun", "atk_shoot1h", "ranged", 0.12, false],
	["shotgun", "喷子", "shotgun", "atk_shoot2h", "ranged", 0.12, true],
	["space_rifle", "激光枪", "SpaceRanger_Rifle", "atk_shoot2h", "ranged", 0.12, true],
	["rifle", "狙击枪", "Marksman_Rifle", "atk_shoot2h", "ranged", 0.12, true],
	["toy_rifle", "玩具枪", "ToySoldier_Rifle", "atk_shoot2h", "ranged", 0.12, true],
	# 投掷类：手里拿着的东西就是扔出去的东西（高抛落地范围伤害，盘子是平飞）
	["honey_jar", "果酱罐", "kitchen_honey_jar", "atk_throw", "throw", 0.72, false],
	["pot_throw", "飞汤锅", "kitchen_pot_throw", "atk_throw", "throw", 0.72, false],
	["plate", "飞盘子", "kitchen_plate", "atk_throw", "throw", 0.72, false],
	["potion_red", "辣椒药水", "potion_red", "atk_throw", "throw", 0.72, false],
	["potion_green", "酸黄瓜药水", "potion_green", "atk_throw", "throw", 0.72, false],
	["clown_bomb", "小丑炸弹", "clown_bomb", "atk_throw", "throw", 0.72, false],
	["smokebomb", "烟雾弹", "smokebomb", "atk_throw", "throw", 0.72, false],
	# 第三批（2026-12-11）：KayKit 其余月度角色的武器和道具
	["mace", "钉头锤", "Cleric_Mace", "atk_1h_chop", "melee", 0.40, false],
	["bk_sword", "黑铁剑", "BlackKnight_Sword", "atk_1h", "melee", 0.36, false],
	["orc_axe", "大板斧", "Orc_Axe", "atk_1h_chop", "melee", 0.40, false],
	["hoarder_sword", "拾荒刀", "Hoarder_Sword", "atk_1h", "melee", 0.36, false],
	["robot_katana", "机器人刀", "4GTN_Katana", "atk_1h", "melee", 0.36, false],
	["stone_axe", "石斧", "Caveman_Axe", "atk_1h_chop", "melee", 0.40, false],
	["wood_axe", "伐木斧", "axe", "atk_1h_chop", "melee", 0.40, false],
	["trumpet", "小号", "ToySoldier_Trumpet", "atk_1h", "melee", 0.36, false],
	["carrot", "大胡萝卜", "carrot", "atk_1h", "melee", 0.36, false],
	["guitar", "吉他", "Guitar", "atk_2h_chop", "melee", 0.50, true],
	["mech_axe", "机甲巨斧", "CombatMech_Axe", "atk_2h_chop", "melee", 0.50, true],
	["monster_fork", "大铁叉", "Monstrosity_Pitchfork", "atk_2h", "melee", 0.46, true],
	["vine_spear", "藤蔓长矛", "PlantWarrior_Spear", "atk_2h", "melee", 0.46, true],
	["minigun", "加特林", "CombatMech_Minigun", "atk_shoot2h", "ranged", 0.12, true],
	["bow", "长弓", "bow_withString", "atk_shoot1h", "ranged", 0.14, false],
	["leaf_bow", "叶子弓", "PlantWarrior_Bow_withString", "atk_shoot1h", "ranged", 0.14, false],
	["crossbow2", "重弩", "crossbow_2handed", "atk_shoot2h", "ranged", 0.12, true],
	["druid_staff", "鹿角杖", "druid_staff", "atk_magic", "ranged", 0.40, false],
	["spellbook", "魔法书", "spellbook_open", "atk_magic", "ranged", 0.40, false],
	["holy_book", "金边书", "paladin_book", "atk_magic", "ranged", 0.40, false],
	["shuriken", "飞镖", "Ninja_Shuriken", "atk_throw", "throw", 0.72, false],
	["grenade", "手雷", "Grenade", "atk_throw", "throw", 0.72, false],
	["juggle_pin", "杂耍瓶", "juggling_pin_red", "atk_throw", "throw", 0.72, false],
	["clown_ball", "杂技球", "clown_ball", "atk_throw", "throw", 0.72, false],
	["lettuce", "生菜球", "lettuce", "atk_throw", "throw", 0.72, false],
	["goblet", "金酒杯", "Vampire_Goblet", "atk_throw", "throw", 0.72, false],
	["waterbottle", "水壶", "Waterbottle", "atk_throw", "throw", 0.72, false],
	["mushroom", "毒蘑菇", "Mushroom", "atk_throw", "throw", 0.72, false],
	["gem", "宝石", "Gem_Small", "atk_throw", "throw", 0.72, false],
	["potion_blue", "冰霜药水", "potion_medium_blue", "atk_throw", "throw", 0.72, false],
	["potion_orange", "南瓜药水", "potion_medium_orange", "atk_throw", "throw", 0.72, false],
]
# 每种远程武器的手感不一样：射程（米）、弹速、伤害、弹体大小；lob = 高抛，blast = 落地爆炸半径
const RANGED_DMG_K: float = 0.75
const SHOTS: Dictionary = {
	"staff": {"range": 7.5, "speed": 12.0, "dmg": 28.0}, "lore_staff": {"range": 8.0, "speed": 11.0, "dmg": 30.0},
	"wand": {"range": 7.0, "speed": 14.0, "dmg": 24.0}, "girl_wand": {"range": 7.0, "speed": 14.0, "dmg": 24.0},
	"crossbow": {"range": 9.0, "speed": 19.0, "dmg": 26.0}, "pistol": {"range": 7.5, "speed": 18.0, "dmg": 22.0},
	"shotgun": {"range": 5.0, "speed": 17.0, "dmg": 36.0}, "space_rifle": {"range": 8.5, "speed": 22.0, "dmg": 24.0},
	"rifle": {"range": 10.5, "speed": 26.0, "dmg": 32.0}, "toy_rifle": {"range": 8.0, "speed": 18.0, "dmg": 22.0},
	"honey_jar": {"lob": true, "range": 7.5, "dmg": 30.0, "blast": 1.7, "flight": 0.75, "apex": 3.4, "size_m": 0.45},
	"pot_throw": {"lob": true, "range": 6.5, "dmg": 38.0, "blast": 2.1, "flight": 0.85, "apex": 3.8, "size_m": 0.55},
	"plate": {"range": 8.5, "speed": 16.0, "dmg": 22.0, "size_m": 0.6, "spin": 1080.0},
	"potion_red": {"lob": true, "range": 8.0, "dmg": 30.0, "blast": 1.6, "flight": 0.75, "apex": 3.6, "size_m": 0.42},
	"potion_green": {"lob": true, "range": 7.5, "dmg": 26.0, "blast": 2.0, "flight": 0.8, "apex": 3.6, "size_m": 0.42},
	"clown_bomb": {"lob": true, "range": 7.0, "dmg": 42.0, "blast": 2.3, "flight": 0.95, "apex": 4.4, "size_m": 0.5},
	"smokebomb": {"lob": true, "range": 7.0, "dmg": 28.0, "blast": 2.0, "flight": 0.8, "apex": 3.6, "size_m": 0.4},
	"minigun": {"range": 7.0, "speed": 22.0, "dmg": 16.0}, "bow": {"range": 10.0, "speed": 20.0, "dmg": 28.0},
	"leaf_bow": {"range": 9.5, "speed": 19.0, "dmg": 26.0}, "crossbow2": {"range": 9.5, "speed": 21.0, "dmg": 32.0},
	"druid_staff": {"range": 7.5, "speed": 12.0, "dmg": 28.0}, "spellbook": {"range": 7.0, "speed": 13.0, "dmg": 26.0},
	"holy_book": {"range": 7.0, "speed": 13.0, "dmg": 26.0},
	"shuriken": {"range": 8.5, "speed": 20.0, "dmg": 22.0, "size_m": 0.4, "spin": 1440.0},
	"gem": {"range": 8.0, "speed": 17.0, "dmg": 24.0, "size_m": 0.35, "spin": 900.0},
	"juggle_pin": {"range": 8.0, "speed": 16.0, "dmg": 24.0, "size_m": 0.5, "spin": 1080.0},
	"grenade": {"lob": true, "range": 7.5, "dmg": 40.0, "blast": 2.3, "flight": 0.9, "apex": 4.0, "size_m": 0.4},
	"clown_ball": {"lob": true, "range": 7.0, "dmg": 30.0, "blast": 1.9, "flight": 0.8, "apex": 3.8, "size_m": 0.55},
	"lettuce": {"lob": true, "range": 7.5, "dmg": 26.0, "blast": 1.8, "flight": 0.75, "apex": 3.4, "size_m": 0.5},
	"goblet": {"lob": true, "range": 8.0, "dmg": 28.0, "blast": 1.6, "flight": 0.75, "apex": 3.6, "size_m": 0.4},
	"waterbottle": {"lob": true, "range": 8.0, "dmg": 26.0, "blast": 1.8, "flight": 0.8, "apex": 3.6, "size_m": 0.45},
	"mushroom": {"lob": true, "range": 7.0, "dmg": 30.0, "blast": 2.0, "flight": 0.8, "apex": 3.6, "size_m": 0.45},
	"potion_blue": {"lob": true, "range": 8.0, "dmg": 28.0, "blast": 1.8, "flight": 0.75, "apex": 3.6, "size_m": 0.42},
	"potion_orange": {"lob": true, "range": 7.5, "dmg": 30.0, "blast": 1.9, "flight": 0.8, "apex": 3.6, "size_m": 0.42},
}
const OFFHANDS: Array = [
	["none", "不拿", ""],
	["shield_round", "圆盾", "shield_round"],
	["shield_badge", "纹章盾", "shield_badge"],
	["shield_square", "方盾", "shield_square"],
	["shield_spikes", "尖刺盾", "shield_spikes"],
	["paladin_shield", "圣骑士盾", "paladin_shield"],
	["cleric_shield", "十字盾", "Cleric_Shield"],
	["leaf_shield", "叶子盾", "PlantWarrior_Shield"],
	["knight_shield", "黑铁盾", "BlackKnight_Shield"],
	["riot_shield", "防暴盾", "ballistic_shield_A"],
	["riot_shield2", "透明防暴盾", "ballistic_shield_B"],
	["barndoor", "木门盾", "Monstrosity_BarndoorShield"],
	["round_color", "彩色圆盾", "shield_round_color"],
	["square_color", "彩色方盾", "shield_square_color"],
	["spikes_color", "彩色尖刺盾", "shield_spikes_color"],
	["badge_color", "彩色纹章盾", "shield_badge_color"],
	["viking_shield", "维京圆盾", "shield_round_barbarian"],
]
# 可选颜色（衣服主色 / 发色 / 肤色）。第 0 个 = 保持原色
const OUTFIT_COLORS: Array = [null, Color("#e8463c"), Color("#ff9a1f"), Color("#f5d03a"), Color("#9bd24a"), Color("#4cc46a"), Color("#2fb3c9"), Color("#3a7de8"), Color("#8c5ae0"), Color("#ec5fa8"), Color("#8b5a3c"), Color("#3c3f4a"), Color("#f2efe6"), Color("#7fe0c8"), Color("#23366e"), Color("#8e2a3a"), Color("#d9a520"), Color("#c3a8f0"), Color("#ffb08a"), Color("#1f7a6e"), Color("#c6e83a")]
const HAIR_COLORS: Array = [null, Color("#2b2320"), Color("#6b3f24"), Color("#c9772f"), Color("#f2cf68"), Color("#e8e3da"), Color("#e2483f"), Color("#3f8ce8"), Color("#4cc46a"), Color("#e36bb6"), Color("#9a6ae0"), Color("#9fc4e8"), Color("#7fe0b8"), Color("#ff6a2a"), Color("#23366e"), Color("#f7c6dc"), Color("#22a3a3")]
const SKIN_COLORS: Array = [null, Color("#ffe3cc"), Color("#f1c39c"), Color("#d39a6c"), Color("#a86c45"), Color("#6e4329"), Color("#9fd27a"), Color("#8fc7ee"), Color("#c9a7f0"), Color("#f5a3a3")]
const TOON: Dictionary = {"shadow_level": 0.80, "lit_level": 1.04, "wrap_soft": 0.55, "rim_strength": 0.22, "saturation": 0.95}

# 预设角色：捏脸页的起点
const PRESETS: Array = [
	["锅铲少女", {"head": "Rogue", "body": "Rogue", "legs": "Rogue", "hat": "none", "face": "none", "back": "Rogue_Cape", "weapon": "pan", "offhand": "none", "outfit": 1, "hair": 0, "skin": 0}],
	["扳手大叔", {"head": "Engineer", "body": "Engineer", "legs": "Engineer", "hat": "none", "face": "Engineer_Goggles", "back": "Engineer_Backpack", "weapon": "wrench", "offhand": "none", "outfit": 0, "hair": 0, "skin": 0}],
	["紫袍法师", {"head": "Mage", "body": "Mage", "legs": "Mage", "hat": "Mage_Hat", "face": "none", "back": "Mage_Cape", "weapon": "staff", "offhand": "none", "outfit": 0, "hair": 0, "skin": 0}],
	["铁甲骑士", {"head": "Knight", "body": "Knight", "legs": "Knight", "hat": "Knight_Helmet", "face": "none", "back": "Knight_Cape", "weapon": "sword", "offhand": "shield_round", "outfit": 0, "hair": 0, "skin": 0}],
	["魔法少女", {"head": "MagicalGirl", "body": "MagicalGirl", "legs": "MagicalGirl", "hat": "none", "face": "none", "back": "none", "weapon": "girl_wand", "offhand": "none", "outfit": 0, "hair": 0, "skin": 0}],
	["墨镜司机", {"head": "Driver", "body": "Driver", "legs": "Driver", "hat": "none", "face": "Driver_Sunglasses", "back": "none", "weapon": "pistol", "offhand": "none", "outfit": 0, "hair": 0, "skin": 0}],
	["炸弹小丑", {"head": "Clown", "body": "Clown", "legs": "Clown", "hat": "Clown_Hat", "face": "none", "back": "none", "weapon": "clown_bomb", "offhand": "none", "outfit": 0, "hair": 0, "skin": 0}],
	["恐龙仔", {"head": "MonsterCostume", "body": "MonsterCostume", "legs": "MonsterCostume", "hat": "none", "face": "none", "back": "none", "weapon": "knife", "offhand": "none", "outfit": 0, "hair": 0, "skin": 0}],
	["忍者", {"head": "Ninja", "body": "Ninja", "legs": "Ninja", "hat": "none", "face": "Ninja_Mask", "back": "none", "weapon": "katana", "offhand": "none", "outfit": 0, "hair": 0, "skin": 0}],
	["太空员", {"head": "SpaceRanger", "body": "SpaceRanger", "legs": "SpaceRanger", "hat": "none", "face": "none", "back": "SpaceRanger_Jetpack", "weapon": "space_rifle", "offhand": "none", "outfit": 0, "hair": 0, "skin": 0}],
	["精灵小子", {"head": "Helper_A", "body": "Helper_A", "legs": "Helper_A", "hat": "Helper_A_Hat", "face": "none", "back": "none", "weapon": "candycane", "offhand": "none", "outfit": 0, "hair": 0, "skin": 0}],
	["熊帽猛男", {"head": "Barbarian", "body": "Barbarian", "legs": "Barbarian", "hat": "Barbarian_BearHat", "face": "none", "back": "none", "weapon": "axe2", "offhand": "none", "outfit": 0, "hair": 0, "skin": 3}],
	["药水女巫", {"head": "Witch", "body": "Witch", "legs": "Witch", "hat": "Witch_Hat", "face": "none", "back": "none", "weapon": "potion_red", "offhand": "none", "outfit": 0, "hair": 0, "skin": 0}],
	["飞盘厨娘", {"head": "Protagonist_A", "body": "Farmer", "legs": "Farmer", "hat": "none", "face": "none", "back": "none", "weapon": "plate", "offhand": "none", "outfit": 2, "hair": 4, "skin": 0}],
	["狼人吉他手", {"head": "Werewolf_Wolf", "body": "Werewolf_Wolf", "legs": "Werewolf_Wolf", "hat": "none", "face": "none", "back": "none", "weapon": "guitar", "offhand": "none", "outfit": 0, "hair": 0, "skin": 0}],
	["拾荒者", {"head": "Hoarder", "body": "Hoarder", "legs": "Hoarder", "hat": "none", "face": "Hoarder_FaceMask", "back": "Hoarder_Backpack", "weapon": "grenade", "offhand": "none", "outfit": 0, "hair": 0, "skin": 0}],
	["伐木大叔", {"head": "Werewolf_Man", "body": "Werewolf_Man", "legs": "Werewolf_Man", "hat": "none", "face": "none", "back": "none", "weapon": "wood_axe", "offhand": "barndoor", "outfit": 0, "hair": 0, "skin": 0}],
	# 精选套装（BUNDLES）里的推荐搭配：没解锁时格子上挂锁
	["暗夜伯爵", {"head": "Vampire", "body": "Vampire", "legs": "Vampire", "hat": "none", "face": "none", "back": "Vampire_Wings", "weapon": "vampire_sword", "offhand": "none", "outfit": 0, "hair": 0, "skin": 0}],
	["夜视狙击手", {"head": "Marksman", "body": "Marksman", "legs": "Marksman", "hat": "none", "face": "Marksman_NightvisionGoggles", "back": "none", "weapon": "rifle", "offhand": "none", "outfit": 0, "hair": 0, "skin": 0}],
	["超级英雄", {"head": "Superhero", "body": "Superhero", "legs": "Superhero", "hat": "none", "face": "none", "back": "Superhero_Cape", "weapon": "minigun", "offhand": "none", "outfit": 0, "hair": 0, "skin": 0}],
]

# 精选套装（用户 2026-12-11）：比较酷、比较帅的零件先不免费给。
# share：点“分享游戏”就送（不检查真的发出去没有，苹果审核规定不能强制分享）。
# invite：好友填你的邀请码（= 排位中心的玩家标签）并打完第一局联机，排位中心确认后两人都得。以后卖不卖再定。
const SAVE_UNLOCK: String = "user://zt_save.cfg"
const BUNDLES: Dictionary = {
	"share": {"name": "暗夜猎手套装", "how": "分享游戏就送",
		"parts": ["Vampire", "Vampire_Wings", "vampire_sword", "Marksman", "Marksman_NightvisionGoggles", "rifle"]},
	"invite": {"name": "星际英雄套装", "how": "好友填你的邀请码并打完第一局联机，你们俩都送",
		"parts": ["SpaceRanger", "SpaceRanger_Helmet", "SpaceRanger_Jetpack", "space_blade", "space_rifle", "Superhero", "Superhero_Cape", "minigun"]},
}
const CFG_KEYS: Array = ["head", "body", "legs", "hat", "face", "back", "weapon", "offhand"]

static var _meta: Dictionary = {}


static func meta() -> Dictionary:
	if _meta.is_empty():
		var f := FileAccess.open(META, FileAccess.READ)
		if f != null:
			var d = JSON.parse_string(f.get_as_text())
			if d is Dictionary:
				_meta = d
	return _meta


static func label(id: String) -> String:
	return String(NAMES.get(id, id))


# 各类别可选项：[[id, 显示名], …]；帽子、眼镜、背饰第一项是“不戴”
static func options(cat: String) -> Array:
	var out: Array = []
	var m: Dictionary = meta()
	match cat:
		"head":
			for x in m.get("heads", []):
				if not HIDE_PARTS.has(String(x["id"])): out.append([String(x["id"]), label(String(x["id"]))])
		"body":
			for x in m.get("bodies", []):
				if not HIDE_PARTS.has(String(x["id"])): out.append([String(x["id"]), label(String(x["id"]))])
		"legs":
			for x in m.get("legs", []):
				if not HIDE_PARTS.has(String(x["id"])): out.append([String(x["id"]), label(String(x["id"]))])
		"hat", "face":
			out.append(["none", "不戴"])
			for x in m.get("headwear", []):
				var face: bool = FACE_WEAR.has(String(x["id"]))
				if face == (cat == "face"):
					out.append([String(x["id"]), label(String(x["id"]))])
		"back":
			out.append(["none", "不背"])
			for x in m.get("back", []):
				if not HIDE_PARTS.has(String(x["id"])):
					out.append([String(x["id"]), label(String(x["id"]))])
		"weapon":
			for w in WEAPONS: out.append([String(w[0]), String(w[1])])
		"offhand":
			for w in OFFHANDS: out.append([String(w[0]), String(w[1])])
	return out


static func default_cfg() -> Dictionary:
	return (PRESETS[0][1] as Dictionary).duplicate()


static func _row(list: Array, id: String) -> Array:
	for r in list:
		if String(r[0]) == id:
			return r
	return list[0]


static func _meshes(cat: String, id: String) -> Array:
	for x in meta().get(cat, []):
		if String(x["id"]) == id:
			return x["meshes"] if x.has("meshes") else [x["mesh"]]
	return []


static func weapon_row(cfg: Dictionary) -> Array:
	return _row(WEAPONS, String(cfg.get("weapon", "none")))


# 只配自己那颗头的帽子（小丑帽是架在小丑的大爆炸头上的，别的头戴会悬空）
const HAT_ONLY: Dictionary = {"Clown_Hat": ["Clown"]}
# 和别的身体搭不上的背饰（斗篷是按原角色的身形做的，换了身体会整片藏进身体里），先不放出来
# 机甲兵整套不放出来：头盔的 V 字角太像知名机器人动画的造型（版权红线）；战旗、书台带骷髅已删
const HIDE_PARTS: Array = ["CombatMech", "CombatMech_Wings", "AvianSwordsman_Cloak", "PlantWarrior_Cloak", "CombatMech_ShoulderLeft", "CombatMech_ShoulderRight", "Hoarder_HipPouch_Left", "Hoarder_HipPouch_Right"]
# 选这件上衣时自动带上的零件（机甲的护肩是单独的网格，不带上身体会缺一块）
const BODY_EXTRAS: Dictionary = {"CombatMech": ["CombatMech_ShoulderLeft", "CombatMech_ShoulderRight"]}


static func hat_ok(head: String, hat: String) -> bool:
	if hat == "none":
		return true
	if HAT_ONLY.has(hat):
		return (HAT_ONLY[hat] as Array).has(head)
	return not NO_HAT_HEADS.has(head)


static func offhand_ok(cfg: Dictionary) -> bool:
	return not bool(weapon_row(cfg)[6])


# 由选择生成一份 hero.json 的内容（ZtHero.spawn / 战斗 / 大厅都认）
static func make_def(cfg: Dictionary, cname: String = "我的角色") -> Dictionary:
	var w: Array = weapon_row(cfg)
	var ranged: bool = String(w[4]) == "ranged" or String(w[4]) == "throw"
	var d: Dictionary = {
		"id": "cc_player",
		"name": cname,
		"model": MODEL,
		"height_m": 2.2,
		"anims": {"idle": "idle", "walk": "walk", "run": "run", "attack": "attack", "hit": "hit", "die": "die", "cheer": "cheer", "lobby": "lobby_idle"},
		"attack_fire_s": float(w[5]),
		"style": "ranged" if ranged else "melee",
		"lobby_yaw_deg": -35.0,
		# 大头身玩具比例：同样身高下比其他英雄显得大很多，战斗里和大厅里都缩小
		"fit_k": 0.72,
		"lobby_k": 0.8,
		"attack_label": String(w[1]),
		"price": 0,
		"rarity": 1,
		"about": "自己捏的角色（试做）",
		"muzzle_bone": "handslot.r",
		"cc": cfg.duplicate(),
	}
	if ranged:
		var magic: bool = String(w[3]) == "atk_magic"
		var arrow: bool = String(w[0]) == "crossbow"
		d["projectile"] = {"model": "res://assets/zt/cc/proj_" + ("orb" if magic else ("arrow" if arrow else "pellet")) + ".glb",
			"size_m": 0.55, "speed": 15.0, "range": 7.0, "arc_h": 0.35 if magic else 0.12, "spin_deg": 0.0 if arrow else 540.0}
		var st: Dictionary = SHOTS.get(String(w[0]), {})
		if String(w[4]) == "throw":
			# 扔出去的就是手里那件东西
			d["projectile"]["model"] = WEAPON_DIR + String(w[2]) + ".glb"
			d["projectile"]["arc_h"] = 0.2
			d["projectile"]["spin_deg"] = float(st.get("spin", 720.0))
			d["style"] = "throw"
		for k in ["range", "speed", "dmg", "size_m", "lob", "blast", "flight", "apex"]:
			if st.has(k):
				d["projectile"][k] = st[k]
		# 用户定的规矩（2026-12-11）：近战伤害永远比远程高。近战一下 34（zt_arena _swing_lands），远程和投掷统一打 75 折，最高 31.5
		d["projectile"]["dmg"] = float(st.get("dmg", 26.0)) * RANGED_DMG_K
	return d


static func save_def(cfg: Dictionary, cname: String = "我的角色") -> String:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return ""
	f.store_string(JSON.stringify(make_def(cfg, cname), "  "))
	f.close()
	return SAVE_PATH


static func has_saved() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


static func load_cfg() -> Dictionary:
	var d: Dictionary = ZtHero.load_def(SAVE_PATH)
	var c = d.get("cc", null)
	return sanitize((c as Dictionary).duplicate() if c is Dictionary else default_cfg())


# ---------- 精选套装解锁

static func unlocked() -> Array:
	var c := ConfigFile.new()
	c.load(SAVE_UNLOCK)
	return c.get_value("cc", "unlocked", [])


static func unlock(bundle: String) -> bool:
	if not BUNDLES.has(bundle):
		return false
	var c := ConfigFile.new()
	c.load(SAVE_UNLOCK)   # 先读再写：大厅也在用这个存档
	var u: Array = c.get_value("cc", "unlocked", [])
	if u.has(bundle):
		return false
	u.append(bundle)
	c.set_value("cc", "unlocked", u)
	c.save(SAVE_UNLOCK)
	return true


# 这个零件属于哪个还没解锁的套装（"" = 能用）
static func lock_of(id: String) -> String:
	var u: Array = unlocked()
	for k in BUNDLES:
		if not u.has(k) and (BUNDLES[k]["parts"] as Array).has(id):
			return String(k)
	return ""


static func cfg_lock(cfg: Dictionary) -> String:
	for k in CFG_KEYS:
		var b: String = lock_of(String(cfg.get(k, "")))
		if b != "":
			return b
	return ""


# 存档里有没解锁的零件（比如套装上线前就选了）：换回第一个推荐搭配里同类的零件
static func sanitize(cfg: Dictionary) -> Dictionary:
	var base: Dictionary = default_cfg()
	for k in CFG_KEYS:
		if lock_of(String(cfg.get(k, ""))) != "":
			cfg[k] = base[k]
	if not hat_ok(String(cfg.get("head", "")), String(cfg.get("hat", "none"))):
		cfg["hat"] = "none"
	if not offhand_ok(cfg):
		cfg["offhand"] = "none"
	return cfg


static func spawn_cfg(cfg: Dictionary) -> Node3D:
	return ZtHero.spawn(make_def(cfg))


# 留下选中的零件，删掉其余零件（只隐藏的话包围盒还算它们，归一化身高会错）；换颜色；按武器换 attack 动作
static func dress(inst: Node3D, def: Dictionary) -> void:
	var cfg: Dictionary = def.get("cc", {})
	var keep: Dictionary = {}
	var head: String = String(cfg.get("head", ""))
	for m in _meshes("heads", head): keep[String(m)] = "head"
	for m in _meshes("bodies", String(cfg.get("body", ""))): keep[String(m)] = "body"
	for ex in BODY_EXTRAS.get(String(cfg.get("body", "")), []):
		for m in _meshes("back", String(ex)): keep[String(m)] = "body"
	for m in _meshes("legs", String(cfg.get("legs", ""))): keep[String(m)] = "legs"
	var hat: String = String(cfg.get("hat", "none"))
	if hat_ok(head, hat):
		for m in _meshes("headwear", hat): keep[String(m)] = "hat"
	for m in _meshes("headwear", String(cfg.get("face", "none"))): keep[String(m)] = "hat"
	for m in _meshes("back", String(cfg.get("back", "none"))): keep[String(m)] = "back"
	var w: Array = weapon_row(cfg)
	var oh: String = String(_row(OFFHANDS, String(cfg.get("offhand", "none")))[2]) if offhand_ok(cfg) else ""
	var sh: Shader = load(SHADER)
	var oc = _pick(OUTFIT_COLORS, int(cfg.get("outfit", 0)))
	var hc = _pick(HAIR_COLORS, int(cfg.get("hair", 0)))
	var sc = _pick(SKIN_COLORS, int(cfg.get("skin", 0)))
	var masks: Dictionary = meta().get("masks", {})
	for mn in inst.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = mn
		var nm: String = String(mi.name)
		if not keep.has(nm):
			# 头饰挂在 BoneAttachment3D 下面，连挂点一起删
			var p: Node = mi.get_parent()
			p.remove_child(mi)
			mi.free()
			if p is BoneAttachment3D and p.get_child_count() == 0:
				p.get_parent().remove_child(p)
				p.free()
			continue
		_toon(mi, sh, nm, masks.get(nm, {}), oc, hc if String(keep[nm]) == "head" else null, sc)
	# 武器、盾挂在手上的 handslot 骨头（KayKit 的武器原点就是握把，挂上去不用再调位置）
	var sk: Skeleton3D = inst.find_child("Skeleton3D", true, false)
	if sk != null:
		_hold(sk, "handslot.r", String(w[2]), sh)
		_hold(sk, "handslot.l", oh, sh)
	var an: AnimationPlayer = inst.find_child("AnimationPlayer", true, false)
	if an != null:
		var lib: AnimationLibrary = an.get_animation_library("")
		if lib != null:
			# 动作库是所有实例共用的资源，先复制一份再改，不然换装时会改到别的实例正在播的动作（会崩）
			lib = lib.duplicate()
			an.remove_animation_library("")
			an.add_animation_library("", lib)
		var atk: String = String(w[3])
		if lib != null and lib.has_animation(atk):
			if lib.has_animation("attack"):
				lib.remove_animation("attack")
			lib.add_animation("attack", lib.get_animation(atk))
		# 大厅待机：双手近战武器用持武器待机，其余用普通待机
		var lob: String = "idle_2h" if bool(w[6]) and String(w[4]) == "melee" else "idle"
		if lib != null and lib.has_animation(lob):
			if lib.has_animation("lobby_idle"):
				lib.remove_animation("lobby_idle")
			var la: Animation = lib.get_animation(lob).duplicate()
			la.loop_mode = Animation.LOOP_LINEAR
			lib.add_animation("lobby_idle", la)


const HOLD_SCALE: Dictionary = {"kitchen_pan_A": 0.75, "kitchen_knife": 0.75, "kitchen_honey_jar": 0.6, "kitchen_plate": 0.5, "kitchen_pot_throw": 0.42}


static func _hold(sk: Skeleton3D, bone: String, file: String, sh: Shader) -> void:
	if file == "" or sk.find_bone(bone) < 0 or not ResourceLoader.exists(WEAPON_DIR + file + ".glb"):
		return
	var ps: PackedScene = load(WEAPON_DIR + file + ".glb")
	if ps == null:
		return
	var ba := BoneAttachment3D.new()
	ba.name = "Hold_" + bone.replace(".", "_")
	ba.bone_name = bone
	sk.add_child(ba)
	var wi: Node3D = ps.instantiate()
	# 网格直接挂在挂点下面：大厅和战斗量身高时会跳过挂点下的网格，武器不算进身高
	for mn in wi.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = mn
		var xf: Transform3D = Transform3D.IDENTITY
		var nd: Node = mi
		while nd != null and nd != wi:
			xf = (nd as Node3D).transform * xf
			nd = nd.get_parent()
		mi.owner = null
		mi.get_parent().remove_child(mi)
		mi.transform = xf
		if HOLD_SCALE.has(file):
			# 厨房道具比 KayKit 武器做得大，按握把为中心缩小，和角色比例对上
			mi.transform = Transform3D(Basis().scaled(Vector3.ONE * float(HOLD_SCALE[file])), Vector3.ZERO) * xf
		mi.name = "Weapon_" + file
		ba.add_child(mi)
		_toon(mi, sh, String(mi.name), {}, null, null, null)
	wi.free()


static var _sh2: Shader = null
static func _two_sided(sh: Shader) -> Shader:
	if _sh2 == null:
		_sh2 = Shader.new()
		_sh2.code = sh.code.replace("cull_back", "cull_disabled")
	return _sh2


static func _pick(list: Array, i: int):
	return list[i] if i > 0 and i < list.size() else null


static func _toon(mi: MeshInstance3D, sh: Shader, nm: String, mk: Dictionary, oc, hc, sc) -> void:
	if mi.mesh == null or sh == null:
		return
	for si in mi.mesh.get_surface_count():
		var m0: Material = mi.mesh.surface_get_material(si)
		if not (m0 is StandardMaterial3D) or (m0 as StandardMaterial3D).albedo_texture == null:
			continue
		var m := ShaderMaterial.new()
		# 披风、斗篷、翅膀是单层面片，背面也要画，不然从某些角度看会消失
		m.shader = _two_sided(sh) if (nm.contains("Cape") or nm.contains("Cloak") or nm.contains("Wing")) else sh
		m.resource_name = m0.resource_name
		m.set_shader_parameter("tex", (m0 as StandardMaterial3D).albedo_texture)
		for k in TOON:
			m.set_shader_parameter(k, TOON[k])
		if oc != null and int(mk.get("outfit", 0)) != 0:
			m.set_shader_parameter("dye_mask", int(mk["outfit"]))
			m.set_shader_parameter("dye_color", oc)
		if hc != null and int(mk.get("hair", 0)) != 0:
			m.set_shader_parameter("hair_mask", int(mk["hair"]))
			m.set_shader_parameter("hair_color", hc)
		if sc != null and int(mk.get("skin", 0)) != 0:
			m.set_shader_parameter("skin_mask", int(mk["skin"]))
			m.set_shader_parameter("skin_color", sc)
		mi.set_surface_override_material(si, m)
