extends RefCounted
# 新玩法 ①「把对手下锅」的数字：单机 zt_stew.gd、联机服务器 pvp_match.gd、手机预测 pvp_rules.gd 共用一份，
# 改这里两边一起变（联机服务器精简包也要下载本文件，见 tools/pvp_server/install.sh）。
# 数字是我定的（图解页没写数字），交付时已告诉用户。

const WIN: int = 5                 # 先到 5 分
const TIME: float = 180.0          # 一局 3 分钟
const DUMP_T: float = 5.0          # 汤圆 5 秒没人扛就原地复活
const REVIVE_HP: float = 0.4       # 原地复活 / 挣脱时回 40% 血
const LIFT_T: float = 0.5          # 扛起来要 0.5 秒（单机按住攻击键；联机点一下攻击键开始扛，站在旁边 0.5 秒）
const LIFT_R: float = 1.7          # 离汤圆 1.7 米内才扛得起来
const CARRY_SPD: float = 0.6       # 扛着人走速 ×0.6
const ESC_TAPS: int = 40           # 被扛的人点 40 下挣脱（手指狂点 6~7 下/秒约 6 秒，和扛回锅的路程差不多，拼手速）
const BOT_TAP_RATE: float = 5.0    # 人机被扛时每秒点几下（约 8 秒挣脱）
const DROP_DMG: float = 0.3        # 扛人的人被打掉自己 30% 的血就把人掉下
const DROP_DUMP_T: float = 3.0     # 掉下来的汤圆再躺 3 秒
const COOK_R: float = 2.3          # 离自家锅中心 2.3 米内就扔进锅
const COOK_DOWN: float = 4.0       # 被煮的人 4 秒后在自家出生点回场
const POT_CELLS: Array = [Vector2i(3, 6), Vector2i(20, 6)]   # 蓝队锅、红队锅（各在自家出生点前 3 格；上下两格是草丛的 (2,6)(21,6) 会被草挡住）
