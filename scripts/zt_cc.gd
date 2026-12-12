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
	# 果冻主题（用户 Gemini+TRELLIS，2026-12-12）
	["whisk", "打蛋器", "whisk", "atk_1h_chop", "melee", 0.40, false],
	["piping_bag", "裱花袋", "piping_bag", "atk_shoot1h", "ranged", 0.12, false],
	["candy_bomb", "糖果炸弹", "candy_bomb", "atk_throw", "throw", 0.72, false],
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
	"piping_bag": {"range": 8.0, "speed": 15.0, "dmg": 25.0, "size_m": 0.42, "model": "res://assets/zt/cc/x/hat_cream.glb", "spin": 0.0},
	"candy_bomb": {"lob": true, "range": 7.0, "dmg": 42.0, "blast": 2.3, "flight": 0.95, "apex": 4.4, "size_m": 0.5},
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
const SKIN_COLORS: Array = [null, Color("#ffe3cc"), Color("#f1c39c"), Color("#d39a6c"), Color("#a86c45"), Color("#6e4329"), Color("#9fd27a"), Color("#8fc7ee"), Color("#c9a7f0"), Color("#f5a3a3"), Color("#fff6ea"), Color("#ffe27a"), Color("#ff7eb0"), Color("#e8364f"), Color("#3ba7f0"), Color("#7ed957"), Color("#8e5cf0"), Color("#ffb06a")]  # 10 起：果冻主题的糖果色（只往后加）
const TOON: Dictionary = {"shadow_level": 0.80, "lit_level": 1.04, "wrap_soft": 0.55, "rim_strength": 0.22, "saturation": 0.95}

# 预设角色：捏脸页的起点（果冻主题：头全是甜品/果冻）
const PRESETS: Array = [
	["樱桃果冻侠", {"head": "J_cherry", "body": "Rogue", "legs": "Rogue", "hat": "none", "face": "none", "back": "Rogue_Cape", "weapon": "pan", "offhand": "none", "outfit": 0, "hair": 0, "skin": 0}],
	["青柠扳手", {"head": "J_lime", "body": "Engineer", "legs": "Engineer", "hat": "none", "face": "none", "back": "Engineer_Backpack", "weapon": "wrench", "offhand": "none", "outfit": 0, "hair": 0, "skin": 0}],
	["葡萄法师", {"head": "J_grape", "body": "Mage", "legs": "Mage", "hat": "none", "face": "none", "back": "Mage_Cape", "weapon": "staff", "offhand": "none", "outfit": 0, "hair": 0, "skin": 0}],
	["布丁骑士", {"head": "D_pudding", "body": "Knight", "legs": "Knight", "hat": "none", "face": "none", "back": "Knight_Cape", "weapon": "sword", "offhand": "shield_round", "outfit": 0, "hair": 0, "skin": 0}],
	["马卡龙魔法", {"head": "D_macaron_pink", "body": "MagicalGirl", "legs": "MagicalGirl", "hat": "none", "face": "none", "back": "none", "weapon": "girl_wand", "offhand": "none", "outfit": 0, "hair": 0, "skin": 0}],
	["苏打司机", {"head": "J_soda", "body": "Driver", "legs": "Driver", "hat": "none", "face": "none", "back": "none", "weapon": "pistol", "offhand": "none", "outfit": 0, "hair": 0, "skin": 0}],
	["纸杯小丑", {"head": "D_cupcake", "body": "Clown", "legs": "Clown", "hat": "none", "face": "none", "back": "none", "weapon": "clown_bomb", "offhand": "none", "outfit": 0, "hair": 0, "skin": 0}],
	["柠檬忍者", {"head": "J_lemon", "body": "Ninja", "legs": "Ninja", "hat": "none", "face": "none", "back": "none", "weapon": "katana", "offhand": "none", "outfit": 0, "hair": 0, "skin": 0}],
	["泡芙精灵", {"head": "D_cream_puff", "body": "Helper_A", "legs": "Helper_A", "hat": "none", "face": "none", "back": "none", "weapon": "candycane", "offhand": "none", "outfit": 0, "hair": 0, "skin": 0}],
	["甜甜圈猛男", {"head": "D_donut_pink", "body": "Barbarian", "legs": "Barbarian", "hat": "none", "face": "none", "back": "none", "weapon": "axe2", "offhand": "none", "outfit": 0, "hair": 0, "skin": 0}],
	["草莓药水", {"head": "J_berry", "body": "Witch", "legs": "Witch", "hat": "none", "face": "none", "back": "none", "weapon": "potion_red", "offhand": "none", "outfit": 0, "hair": 0, "skin": 0}],
	["飞盘厨娘", {"head": "J_peach", "body": "Farmer", "legs": "Farmer", "hat": "none", "face": "none", "back": "none", "weapon": "plate", "offhand": "none", "outfit": 2, "hair": 0, "skin": 0}],
	["肉桂吉他手", {"head": "D_cinnamon", "body": "Werewolf_Man", "legs": "Werewolf_Man", "hat": "none", "face": "none", "back": "none", "weapon": "guitar", "offhand": "none", "outfit": 0, "hair": 0, "skin": 0}],
	["拾荒薄荷", {"head": "J_mint", "body": "Hoarder", "legs": "Hoarder", "hat": "none", "face": "none", "back": "Hoarder_Backpack", "weapon": "grenade", "offhand": "none", "outfit": 0, "hair": 0, "skin": 0}],
	["蛋糕块伐木工", {"head": "J_peach", "body": "Farmer", "legs": "Farmer", "hat": "none", "face": "none", "back": "none", "weapon": "wood_axe", "offhand": "barndoor", "outfit": 0, "hair": 0, "skin": 0}],
	["柠檬马卡龙", {"head": "D_macaron_yellow", "body": "Protagonist_B", "legs": "Protagonist_B", "hat": "none", "face": "none", "back": "Protagonist_B_Backpack", "weapon": "honey_jar", "offhand": "none", "outfit": 0, "hair": 0, "skin": 0}],
	["巧克力甜甜圈", {"head": "D_donut_choc", "body": "Survivalist", "legs": "Survivalist", "hat": "none", "face": "none", "back": "none", "weapon": "crossbow", "offhand": "none", "outfit": 0, "hair": 0, "skin": 0}],
	["草莓蛋糕", {"head": "D_cake_berry", "body": "Cleric", "legs": "Cleric", "hat": "none", "face": "none", "back": "none", "weapon": "holy_book", "offhand": "none", "outfit": 0, "hair": 0, "skin": 0}],
	["彩虹打蛋侠", {"head": "D_rainbow", "body": "Hiker", "legs": "Hiker", "hat": "H_antenna", "face": "none", "back": "none", "weapon": "whisk", "offhand": "none", "outfit": 0, "hair": 0, "skin": 0}],
	["柠檬裱花师", {"head": "D_lemon_cube", "body": "Protagonist_A", "legs": "Protagonist_A", "hat": "H_clip", "face": "none", "back": "none", "weapon": "piping_bag", "offhand": "none", "outfit": 0, "hair": 0, "skin": 0}],
	["爱心炸弹", {"head": "D_heart", "body": "Rogue", "legs": "Rogue", "hat": "none", "face": "none", "back": "B_lollipop", "weapon": "candy_bomb", "offhand": "none", "outfit": 0, "hair": 0, "skin": 0}],
	["雨伞果冻", {"head": "J_soda", "body": "Farmer", "legs": "Farmer", "hat": "H_umbrella", "face": "none", "back": "B_ring", "weapon": "whisk", "offhand": "none", "outfit": 0, "hair": 0, "skin": 0}],
	["叶子果冻", {"head": "J_lime", "body": "Ranger", "legs": "Ranger", "hat": "H_leaf", "face": "none", "back": "Ranger_Quiver", "weapon": "bow", "offhand": "none", "outfit": 0, "hair": 0, "skin": 0}],
	["奶油果冻", {"head": "J_grape", "body": "Tiefling", "legs": "Tiefling", "hat": "H_cream", "face": "none", "back": "none", "weapon": "piping_bag", "offhand": "none", "outfit": 0, "hair": 0, "skin": 0}],
	# 精选套装（BUNDLES）里的推荐搭配：没解锁时格子上挂锁
	["暗夜伯爵", {"head": "D_cake_choc", "body": "Vampire", "legs": "Vampire", "hat": "none", "face": "none", "back": "Vampire_Wings", "weapon": "vampire_sword", "offhand": "none", "outfit": 0, "hair": 0, "skin": 0}],
	["夜视狙击手", {"head": "J_soda", "body": "Marksman", "legs": "Marksman", "hat": "none", "face": "none", "back": "none", "weapon": "rifle", "offhand": "none", "outfit": 0, "hair": 0, "skin": 0}],
	["星际马卡龙", {"head": "D_macaron_blue", "body": "SpaceRanger", "legs": "SpaceRanger", "hat": "none", "face": "none", "back": "SpaceRanger_Jetpack", "weapon": "space_rifle", "offhand": "none", "outfit": 0, "hair": 0, "skin": 0}],
	["超级英雄", {"head": "J_cherry", "body": "Superhero", "legs": "Superhero", "hat": "none", "face": "none", "back": "Superhero_Cape", "weapon": "minigun", "offhand": "none", "outfit": 0, "hair": 0, "skin": 0}],
]

# 精选套装（用户 2026-12-11）：比较酷、比较帅的零件先不免费给。
# share：点“分享游戏”就送（不检查真的发出去没有，苹果审核规定不能强制分享）。
# invite：好友填你的邀请码（= 排位中心的玩家标签）并打完第一局联机，排位中心确认后两人都得。以后卖不卖再定。
const SAVE_UNLOCK: String = "user://zt_save.cfg"
const BUNDLES: Dictionary = {
	"share": {"name": "暗夜猎手套装", "how": "分享游戏就送",
		"parts": ["D_cake_choc", "Vampire", "Vampire_Wings", "vampire_sword", "Marksman", "rifle"]},
	"invite": {"name": "星际英雄套装", "how": "好友填你的邀请码并打完第一局联机，你们俩都送",
		"parts": ["D_macaron_blue", "SpaceRanger", "SpaceRanger_Jetpack", "space_blade", "space_rifle", "Superhero", "Superhero_Cape", "minigun"]},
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
			# 果冻主题（2026-12-12）：头就是甜品，人头不再给选（见 DESSERT_HEADS）
			for d in DESSERT_HEADS:
				out.append([String(d[0]), String(d[1])])
		"body":
			for x in m.get("bodies", []):
				if not HIDE_PARTS.has(String(x["id"])) and not JELLY_HIDE.has(String(x["id"])): out.append([String(x["id"]), label(String(x["id"]))])
		"legs":
			for x in m.get("legs", []):
				if not HIDE_PARTS.has(String(x["id"])) and not JELLY_HIDE.has(String(x["id"])): out.append([String(x["id"]), label(String(x["id"]))])
		"hat":
			# 果冻主题：只给甜品头饰（照人头做的旧帽子戴不上甜品头）
			out.append(["none", "不戴"])
			for h in HATS:
				out.append([String(h[0]), String(h[1])])
		"face":
			out.append(["none", "不戴"])
			for x in m.get("headwear", []):
				var face: bool = FACE_WEAR.has(String(x["id"]))
				if face == (cat == "face"):
					out.append([String(x["id"]), label(String(x["id"]))])
		"back":
			out.append(["none", "不背"])
			for b in BACKS_X:
				out.append([String(b[0]), String(b[1])])
			for x in m.get("back", []):
				if not HIDE_PARTS.has(String(x["id"])) and not JELLY_HIDE.has(String(x["id"])):
					out.append([String(x["id"]), label(String(x["id"]))])
		"weapon":
			for w in WEAPONS: out.append([String(w[0]), String(w[1])])
		"offhand":
			for w in OFFHANDS: out.append([String(w[0]), String(w[1])])
	return out


# ---------- 果冻主题（用户 2026-12-12：游戏改成果冻甜品主题，捏的角色要融进去）
# 头就是甜品（和 8 个甜品英雄同一条规矩：头是甜品、不露人类肤色），人头全部不再给选。
# 甜品头：[id, 名字, 模型, 旋转（度）, 宽度倍数（相对原来人头）, 眼睛高度（0 底 1 顶）, 眼睛往前推（相对半宽）, 手的颜色, 可选：头饰戴在多高（0–1，顶上有樱桃奶油的头用）]
# 模型来自 Tiny Treats（CC0）和 Kenney Food Kit（CC0），见 THIRD_PARTY.md；正式的果冻头等用户出图后按同样方式加进来。
const DESSERT_HEADS: Array = [
	["J_cherry", "樱桃果冻", "res://assets/zt/cc/x/head_cherry_jelly.glb", Vector3.ZERO, 1.0, 0.36, 1.0, Color("#e8364f"), 0.74],
	["J_lime", "青柠果冻", "res://assets/zt/cc/x/head_cherry_jelly.glb", Vector3.ZERO, 1.0, 0.36, 1.0, Color("#7ed957"), 0.74],
	["J_grape", "葡萄果冻", "res://assets/zt/cc/x/head_cherry_jelly.glb", Vector3.ZERO, 1.0, 0.36, 1.0, Color("#8e5cf0"), 0.74],
	["J_soda", "苏打果冻", "res://assets/zt/cc/x/head_cherry_jelly.glb", Vector3.ZERO, 1.0, 0.36, 1.0, Color("#3ba7f0"), 0.74],
	["J_lemon", "柠檬果冻", "res://assets/zt/cc/x/head_cherry_jelly.glb", Vector3.ZERO, 1.0, 0.36, 1.0, Color("#ffc93c"), 0.74],
	["J_peach", "蜜桃果冻", "res://assets/zt/cc/x/head_cherry_jelly.glb", Vector3.ZERO, 1.0, 0.36, 1.0, Color("#ff9a5a"), 0.74],
	["J_berry", "草莓果冻", "res://assets/zt/cc/x/head_cherry_jelly.glb", Vector3.ZERO, 1.0, 0.36, 1.0, Color("#ff7eb0"), 0.74],
	["J_mint", "薄荷果冻", "res://assets/zt/cc/x/head_cherry_jelly.glb", Vector3.ZERO, 1.0, 0.36, 1.0, Color("#5fe0c8"), 0.74],
	["D_rainbow", "三层果冻", "res://assets/zt/cc/x/head_rainbow_jelly.glb", Vector3.ZERO, 0.9, 0.42, 1.0, Color("#ffb3c7"), 0.8],
	["D_lemon_cube", "柠檬果冻块", "res://assets/zt/cc/x/head_lemon_cube.glb", Vector3.ZERO, 0.95, 0.42, 1.0, Color("#ffc93c")],
	["D_heart", "爱心果冻", "res://assets/zt/cc/x/head_heart_jelly.glb", Vector3.ZERO, 1.0, 0.5, 1.0, Color("#ff8f8f"), 0.84],
	["D_pudding", "焦糖布丁", "res://assets/zt/kenney/pudding.glb", Vector3.ZERO, 1.0, 0.45, 1.0, Color("#ffd27a")],
	["D_cupcake", "纸杯蛋糕", "res://assets/zt/tt/cupcake.glb", Vector3.ZERO, 0.95, 0.28, 1.0, Color("#ff9fc4"), 0.8],
	["D_macaron_pink", "草莓马卡龙", "res://assets/zt/tt/macaron_pink.gltf", Vector3.ZERO, 1.05, 0.5, 1.0, Color("#ff9fc4")],
	["D_macaron_blue", "蓝莓马卡龙", "res://assets/zt/tt/macaron_blue.gltf", Vector3.ZERO, 1.05, 0.5, 1.0, Color("#8fd0ff")],
	["D_macaron_yellow", "柠檬马卡龙", "res://assets/zt/tt/macaron_yellow.gltf", Vector3.ZERO, 1.05, 0.5, 1.0, Color("#ffe27a")],
	["D_cream_puff", "泡芙", "res://assets/zt/tt/cream_puff.gltf", Vector3.ZERO, 1.0, 0.42, 1.0, Color("#ffe6b0")],
	["D_donut_pink", "粉霜甜甜圈", "res://assets/zt/tt/donut_pink.glb", Vector3(90, 0, 0), 1.0, 0.5, 1.0, Color("#ffb06a")],
	["D_donut_choc", "巧克力甜甜圈", "res://assets/zt/tt/donut_chocolate.glb", Vector3(90, 0, 0), 1.0, 0.5, 1.0, Color("#c98a55")],
	["D_cinnamon", "肉桂卷", "res://assets/zt/tt/cinnamon_roll.glb", Vector3(90, 0, 0), 1.0, 0.5, 1.0, Color("#e8b070")],
	["D_cake_choc", "巧克力蛋糕", "res://assets/zt/tt/cake_chocolate.glb", Vector3.ZERO, 1.05, 0.42, 1.0, Color("#8a5232")],
	["D_cake_berry", "草莓蛋糕", "res://assets/zt/tt/cake_strawberry.glb", Vector3.ZERO, 1.05, 0.42, 1.0, Color("#ffd0dc")],
]
# 和果冻甜品主题明显不搭的旧零件先收起（狼人毛身、恐龙、机器人、野人兽皮），id 不删，存档里有的会换掉
const JELLY_HIDE: Array = ["Werewolf_Wolf", "Monster", "MonsterCostume", "Robot_One", "Robot_Two", "Caveman"]
# 人头上的零件（量身高用的隐形参照头：甜品头挂在骨头上不算身高，留一颗人头隐形占位，所有甜品头身高一致）
const REF_HEAD: String = "Rogue"


# 甜品头饰（用户 Gemini 出图 + TRELLIS，2026-12-12）：[id, 名字, 模型, 宽度（相对头宽）, 放哪（top 头顶 / side 头顶偏一边）, 往下压（相对头饰高）, 歪（度）]
const HATS: Array = [
	["H_cream", "奶油顶", "res://assets/zt/cc/x/hat_cream.glb", 0.5, "top", 0.12, 0.0],
	["H_leaf", "叶子帽", "res://assets/zt/cc/x/hat_leaf.glb", 0.95, "top", 0.45, 0.0],
	["H_umbrella", "小纸伞", "res://assets/zt/cc/x/hat_umbrella.glb", 0.55, "top", 0.3, -12.0],
	["H_antenna", "巧克力棒天线", "res://assets/zt/cc/x/hat_choco_antenna.glb", 0.5, "top", 0.15, 0.0],
	["H_clip", "糖果发夹", "res://assets/zt/cc/x/hat_candy_clip.glb", 0.42, "side", 0.25, 18.0],
]
# 甜品背饰：[id, 名字, 模型, 挂哪根骨头, 位置（骨架空间，KayKit 单位）, 大小（模型最长边）, 转（度）]
const BACKS_X: Array = [
	["B_lollipop", "棒棒糖背旗", "res://assets/zt/cc/x/back_lollipop.glb", "chest", Vector3(0.22, 0.95, -0.32), 1.25, Vector3(0, 0, -18)],
	["B_ring", "甜甜圈游泳圈", "res://assets/zt/cc/x/back_donut_ring.glb", "hips", Vector3(0, 0.62, 0.0), 1.05, Vector3.ZERO],
]


static func _xrow(list: Array, id: String) -> Array:
	for r in list:
		if String(r[0]) == id:
			return r
	return []


static func dessert_row(id: String) -> Array:
	for d in DESSERT_HEADS:
		if String(d[0]) == id:
			return d
	return []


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
	if not dessert_row(head).is_empty():
		return not _xrow(HATS, hat).is_empty()   # 只有甜品头饰能戴；照人头做的旧帽子戴在甜品头上会悬空或插进去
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
		if st.has("model"):
			# 裱花袋打出去的是一团奶油
			d["projectile"]["model"] = st["model"]
			d["projectile"]["spin_deg"] = float(st.get("spin", 0.0))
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
		if lock_of(String(cfg.get(k, ""))) != "" or JELLY_HIDE.has(String(cfg.get(k, ""))):
			cfg[k] = base[k]
	if dessert_row(String(cfg.get("head", ""))).is_empty():
		cfg["head"] = base["head"]   # 果冻主题以前存的人头：换成甜品头
	cfg["face"] = "none"   # 眼镜面罩也是照人头做的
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
	var drow: Array = dessert_row(head)
	for m in _meshes("heads", REF_HEAD if not drow.is_empty() else head): keep[String(m)] = "head"
	for m in _meshes("bodies", String(cfg.get("body", ""))): keep[String(m)] = "body"
	for ex in BODY_EXTRAS.get(String(cfg.get("body", "")), []):
		for m in _meshes("back", String(ex)): keep[String(m)] = "body"
	for m in _meshes("legs", String(cfg.get("legs", ""))): keep[String(m)] = "legs"
	var hat: String = String(cfg.get("hat", "none"))
	if hat_ok(head, hat):
		for m in _meshes("headwear", hat): keep[String(m)] = "hat"
	for m in _meshes("headwear", String(cfg.get("face", "none"))): keep[String(m)] = "hat"
	for m in _meshes("back", String(cfg.get("back", "none"))): keep[String(m)] = "back"
	var xback: Array = _xrow(BACKS_X, String(cfg.get("back", "none")))
	var w: Array = weapon_row(cfg)
	var oh: String = String(_row(OFFHANDS, String(cfg.get("offhand", "none")))[2]) if offhand_ok(cfg) else ""
	var sh: Shader = load(SHADER)
	var oc = _pick(OUTFIT_COLORS, int(cfg.get("outfit", 0)))
	var hc = _pick(HAIR_COLORS, int(cfg.get("hair", 0)))
	var sc = _pick(SKIN_COLORS, int(cfg.get("skin", 0)))
	if not drow.is_empty() and (sc == null or int(cfg.get("skin", 0)) <= 5):
		sc = drow[7]   # 甜品头不露人类肤色：手默认跟头一个颜色（选了非人类的颜色就用选的）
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
		if not drow.is_empty() and String(keep[nm]) == "head":
			mi.visible = false   # 隐形参照头：只用来让量身高和以前一致
	# 武器、盾挂在手上的 handslot 骨头（KayKit 的武器原点就是握把，挂上去不用再调位置）
	var sk: Skeleton3D = inst.find_child("Skeleton3D", true, false)
	if sk != null and not drow.is_empty():
		_dessert_head(inst, sk, drow, sh, _xrow(HATS, hat))
	if sk != null and not xback.is_empty():
		_xattach(sk, xback, sh)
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


const HOLD_SCALE: Dictionary = {"whisk": 0.6, "kitchen_pan_A": 0.75, "kitchen_knife": 0.75, "kitchen_honey_jar": 0.6, "kitchen_plate": 0.5, "kitchen_pot_throw": 0.42}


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


# ---------- 甜品头：挂在 head 骨上，大小和位置照隐形参照头量；贴一对竖椭圆黑眼（和甜品英雄同一套脸）

const JELLY_HEAD_SHADER: String = "res://assets/zt/cc/cc_jelly_head.gdshader"


static func _dessert_head(inst: Node3D, sk: Skeleton3D, d: Array, sh: Shader, hat: Array = []) -> void:
	var bi: int = sk.find_bone("head")
	var ps: PackedScene = load(String(d[2])) if ResourceLoader.exists(String(d[2])) else null
	if bi < 0 or ps == null:
		return
	# 参照头在骨架空间里的大小（KayKit 的网格不带自身变换，顶点就是骨架空间）
	var ref := AABB()
	var got := false
	for m in _meshes("heads", REF_HEAD):
		var mi: MeshInstance3D = inst.find_child(String(m), true, false)
		if mi != null and mi.mesh != null:
			ref = mi.mesh.get_aabb() if not got else ref.merge(mi.mesh.get_aabb())
			got = true
	if not got:
		return
	var bone_rest: Transform3D = sk.get_bone_global_rest(bi)
	# 甜品模型拍平：所有网格按累计变换挂到一个节点下，量出包围盒
	var src: Node3D = ps.instantiate()
	var holder := Node3D.new()
	holder.name = "DessertMeshes"
	var rot := Basis.from_euler(Vector3(deg_to_rad(d[3].x), deg_to_rad(d[3].y), deg_to_rad(d[3].z)))
	var box := AABB()
	var first := true
	var meshes: Array = []
	for mn in src.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = mn
		var xf: Transform3D = Transform3D.IDENTITY
		var nd: Node = mi
		while nd != null and nd != src:
			xf = (nd as Node3D).transform * xf
			nd = nd.get_parent()
		xf = Transform3D(rot, Vector3.ZERO) * xf
		mi.owner = null
		mi.get_parent().remove_child(mi)
		mi.transform = xf
		holder.add_child(mi)
		meshes.append(mi)
		var a: AABB = xf * mi.get_aabb()
		box = a if first else box.merge(a)
		first = false
	src.free()
	if first:
		holder.free()
		return
	# 目标：宽度 = 参照头宽度 × 倍数，底边放在参照头底部往上一点（脖子处），前后居中
	var k: float = ref.size.x * float(d[4]) / maxf(box.size.x, 0.0001)
	var neck := Vector3(ref.get_center().x, ref.position.y + ref.size.y * 0.06, ref.get_center().z)
	holder.transform = Transform3D(Basis.from_scale(Vector3.ONE * k), -Vector3(box.get_center().x, box.position.y, box.get_center().z) * k)
	var ba := BoneAttachment3D.new()
	ba.name = "DessertHead"
	ba.bone_name = "head"
	sk.add_child(ba)
	var wob := Node3D.new()
	wob.name = "Wobble"
	wob.set_script(load("res://scripts/zt_cc_wobble.gd"))
	wob.transform = bone_rest.affine_inverse() * Transform3D(Basis.IDENTITY, neck)
	ba.add_child(wob)
	wob.add_child(holder)
	var jelly: bool = String(d[0]).begins_with("J_")
	for mi in meshes:
		mi.name = "Head_" + String(d[0])
		if jelly:
			var jm := ShaderMaterial.new()
			jm.shader = load(JELLY_HEAD_SHADER)
			jm.set_shader_parameter("base", d[7])
			var t0: Material = (mi as MeshInstance3D).mesh.surface_get_material(0)
			if t0 is StandardMaterial3D and (t0 as StandardMaterial3D).albedo_texture != null:
				# 有贴图的果冻头（樱桃果冻模）：浅色果冻部分换成选的颜色，樱桃这类鲜艳的地方保留原色
				jm.set_shader_parameter("tex", (t0 as StandardMaterial3D).albedo_texture)
				jm.set_shader_parameter("use_tex", true)
			jm.set_shader_parameter("bottom_y", box.position.y)
			jm.set_shader_parameter("top_y", box.end.y)
			for si in (mi as MeshInstance3D).mesh.get_surface_count():
				(mi as MeshInstance3D).set_surface_override_material(si, jm)
		else:
			_toon(mi, sh, String(mi.name), {}, null, null, null)
	# 脸：一对竖椭圆黑眼 + 左上白点，贴在正面（前方 = 骨架 +Z）；按模型表面实际位置贴（从正前方打一条线找表面）
	var hw: float = box.size.x * k * 0.5
	var hh: float = box.size.y * k
	var ey: float = hh * float(d[5])
	var tris: PackedVector3Array = _tris(holder, meshes)
	for side in [-1.0, 1.0]:
		var fz: float = _front_z(tris, side * hw * 0.3, ey, box.size.z * k * 0.5) * float(d[6]) - hw * 0.025
		var eye := MeshInstance3D.new()
		var em := SphereMesh.new()
		em.radius = 0.5
		em.height = 1.0
		em.radial_segments = 16
		em.rings = 8
		eye.mesh = em
		eye.material_override = _mat_eye()
		eye.name = "Head_eye"
		eye.transform = Transform3D(Basis.from_scale(Vector3(hw * 0.2, hw * 0.29, hw * 0.08)), Vector3(side * hw * 0.3, ey, fz))
		wob.add_child(eye)
		var dot := MeshInstance3D.new()
		var dm := SphereMesh.new()
		dm.radius = 0.5
		dm.height = 1.0
		dm.radial_segments = 8
		dm.rings = 4
		dot.mesh = dm
		dot.material_override = _mat_white()
		dot.name = "Head_eyedot"
		dot.transform = Transform3D(Basis.from_scale(Vector3.ONE * hw * 0.08), Vector3(side * hw * 0.3 - hw * 0.04, ey + hw * 0.07, fz + hw * 0.035))
		wob.add_child(dot)
	if not hat.is_empty():
		_hat(wob, hat, tris, hw, sh, hh * float(d[8]) if d.size() > 8 else -1.0)


# 头饰挂在头的晃动节点上（跟着头一起晃）；从上往下打线找头顶表面，坐在上面
static func _hat(wob: Node3D, h: Array, tris: PackedVector3Array, hw: float, sh: Shader, d_top: float = -1.0) -> void:
	var ps: PackedScene = load(String(h[2])) if ResourceLoader.exists(String(h[2])) else null
	if ps == null:
		return
	var src: Node3D = ps.instantiate()
	var holder := Node3D.new()
	holder.name = "Hat"
	var box := AABB()
	var first := true
	for mn in src.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = mn
		mi.owner = null
		var xf: Transform3D = mi.global_transform if mi.is_inside_tree() else mi.transform
		mi.get_parent().remove_child(mi)
		mi.transform = xf
		mi.name = "Head_hat"
		holder.add_child(mi)
		var a: AABB = xf * mi.get_aabb()
		box = a if first else box.merge(a)
		first = false
		_toon(mi, sh, "Hat", {}, null, null, null)
	src.free()
	if first:
		holder.free()
		return
	var k: float = hw * 2.0 * float(h[3]) / maxf(box.size.x, 0.0001)
	var side: bool = String(h[4]) == "side"
	var x: float = hw * 0.55 if side else 0.0
	var top: float = _top_y(tris, x, 0.0)
	if d_top >= 0.0:
		top = minf(top, d_top)   # 头顶上本来就有东西（樱桃、奶油）：头饰戴在果冻本体顶上，不顶在樱桃上
	var y: float = top - box.size.y * k * float(h[5])
	holder.transform = Transform3D(Basis(Vector3(0, 0, 1), deg_to_rad(float(h[6]))) * Basis.from_scale(Vector3.ONE * k), Vector3(x, y, 0.0))
	wob.add_child(holder)


# 从正上方沿 -Y 打到 (x, z) 的最高表面
static func _top_y(tris: PackedVector3Array, x: float, z: float) -> float:
	var best: float = -INF
	var p := Vector2(x, z)
	for i in range(0, tris.size() - 2, 3):
		var a: Vector3 = tris[i]
		var b: Vector3 = tris[i + 1]
		var c: Vector3 = tris[i + 2]
		var v0 := Vector2(b.x - a.x, b.z - a.z)
		var v1 := Vector2(c.x - a.x, c.z - a.z)
		var v2 := p - Vector2(a.x, a.z)
		var den: float = v0.x * v1.y - v1.x * v0.y
		if absf(den) < 1e-12:
			continue
		var u: float = (v2.x * v1.y - v1.x * v2.y) / den
		var w: float = (v0.x * v2.y - v2.x * v0.y) / den
		if u < 0.0 or w < 0.0 or u + w > 1.0:
			continue
		best = maxf(best, a.y + u * (b.y - a.y) + w * (c.y - a.y))
	return best if best > -INF else 0.0


# 甜品背饰：挂骨头，位置在骨架空间里给
static func _xattach(sk: Skeleton3D, b: Array, sh: Shader) -> void:
	var bi: int = sk.find_bone(String(b[3]))
	var ps: PackedScene = load(String(b[2])) if ResourceLoader.exists(String(b[2])) else null
	if bi < 0 or ps == null:
		return
	var src: Node3D = ps.instantiate()
	var holder := Node3D.new()
	holder.name = "BackX"
	var box := AABB()
	var first := true
	for mn in src.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = mn
		mi.owner = null
		var xf: Transform3D = mi.transform
		mi.get_parent().remove_child(mi)
		mi.transform = xf
		mi.name = "Back_" + String(b[0])
		holder.add_child(mi)
		var a: AABB = xf * mi.get_aabb()
		box = a if first else box.merge(a)
		first = false
		_toon(mi, sh, "BackX", {}, null, null, null)
	src.free()
	if first:
		holder.free()
		return
	var k: float = float(b[5]) / maxf(box.get_longest_axis_size(), 0.0001)
	var r: Vector3 = b[6]
	var rot := Basis.from_euler(Vector3(deg_to_rad(r.x), deg_to_rad(r.y), deg_to_rad(r.z)))
	holder.transform = Transform3D(rot * Basis.from_scale(Vector3.ONE * k), Vector3.ZERO) * Transform3D(Basis.IDENTITY, -box.get_center())
	var ba := BoneAttachment3D.new()
	ba.name = "BackX_" + String(b[0])
	ba.bone_name = String(b[3])
	sk.add_child(ba)
	var place := Node3D.new()
	place.transform = sk.get_bone_global_rest(bi).affine_inverse() * Transform3D(Basis.IDENTITY, b[4])
	ba.add_child(place)
	place.add_child(holder)


static func _mat_eye() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color("#2b1630")
	return m


static func _mat_white() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1, 1, 1)
	return m


# 甜品头所有三角形（Wobble 节点坐标）
static func _tris(holder: Node3D, meshes: Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for m in meshes:
		var mi: MeshInstance3D = m
		var xf: Transform3D = holder.transform * mi.transform
		for si in mi.mesh.get_surface_count():
			var arr: Array = mi.mesh.surface_get_arrays(si)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			if idx.is_empty():
				for i in v.size():
					out.append(xf * v[i])
			else:
				for i in idx:
					out.append(xf * v[i])
	return out


# 从正前方沿 -Z 打到 (x, y) 的最前面那个表面的 z；打不到就用包围盒前面
static func _front_z(tris: PackedVector3Array, x: float, y: float, fallback: float) -> float:
	var best: float = -INF
	var p := Vector2(x, y)
	for i in range(0, tris.size() - 2, 3):
		var a: Vector3 = tris[i]
		var b: Vector3 = tris[i + 1]
		var c: Vector3 = tris[i + 2]
		var v0 := Vector2(b.x - a.x, b.y - a.y)
		var v1 := Vector2(c.x - a.x, c.y - a.y)
		var v2 := p - Vector2(a.x, a.y)
		var den: float = v0.x * v1.y - v1.x * v0.y
		if absf(den) < 1e-12:
			continue
		var u: float = (v2.x * v1.y - v1.x * v2.y) / den
		var w: float = (v0.x * v2.y - v2.x * v0.y) / den
		if u < 0.0 or w < 0.0 or u + w > 1.0:
			continue
		var z: float = a.z + u * (b.z - a.z) + w * (c.z - a.z)
		best = maxf(best, z)
	return best if best > -INF else fallback
