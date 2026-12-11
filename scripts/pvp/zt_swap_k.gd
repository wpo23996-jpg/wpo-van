extends RefCounted
# 新玩法 ④「换身汤」的数字：单机（scripts/zt_swap.gd）、联机服务器（scripts/pvp/pvp_swap.gd）共用。
# 规则以图解页为准：地图上偶尔刷出一碗换身汤，捡到的人朝敌人泼，泼中后双方交换控制 8 秒，时间到自动换回。
# 页面只定了「8 秒」，其余数字是我定的（已告诉用户，可改）。

const SWAP_T: float = 8.0       # 换身多久（页面定的）
const FIRST_T: float = 6.0      # 开局几秒后出第一碗
const EVERY: float = 12.0       # 上一碗用掉（泼出去）后几秒再出下一碗
const SPOT_R: float = 5.0       # 汤碗出在中圈附近多远以内
const PICK_R: float = 1.3       # 走到多近算捡到
const SPEED: float = 16.0       # 泼出去的汤飞多快（米/秒）
const RANGE: float = 9.0        # 最远泼多远
const HIT_R: float = 1.15       # 汤碰到人多近算泼中
const BOT_THROW_R: float = 7.0  # 人机：敌人进了这个距离才泼
const BOT_SEEK_R: float = 16.0  # 人机：汤碗在多远以内会去捡（每队只派离得最近的一个）
const AUTO_R: float = 9.0       # 点一下攻击自动瞄准的范围

# 联机事件 EV_SWAP 的 k
const EV_THROW: int = 0   # a 泼出（x, z = 方向 ×100）
const EV_START: int = 1   # a 和 b 换身开始
const EV_END: int = 2     # a 和 b 换回
const EV_MISS: int = 3    # 没泼中（x, z = 落点 ×10）
const EV_PICK: int = 4    # a 捡到汤
