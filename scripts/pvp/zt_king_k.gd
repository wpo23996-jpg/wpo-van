extends RefCounted
# 新玩法 ⑤「收买鼠王」的数字：单机 scripts/zt_ratking.gd、联机服务器 scripts/pvp/pvp_king.gd 共用。
# 规则（图解页 https://claude.ai/artifact/9vB1Bh3pX9RoWvfLert23U）：地图中间住着一只大老鼠，两队都能喂奶酪，
# 累计喂得多的一队雇到它，它去咬另一队；对面加价喂得更多它当场倒戈；喂给鼠王的奶酪就不能拿去得分。
# 具体数字是我定的（页面没写），交付时告诉用户。

const NEST: Vector2i = Vector2i(12, 4)  # 没人雇时待在金锅北边这一格
const SIZE: float = 2.4                 # 小老鼠模型放大倍数
const FEED_R: float = 2.8               # 离鼠王这么近才喂得到
const FEED_CD: float = 0.35             # 同一个人两次喂之间至少隔这么久（防连点一下喂光）
const SPEED: float = 4.4                # 鼠王走速（主厨满速 6.2，跑得掉）
const BITE_R: float = 1.9
const BITE_DMG: float = 14.0            # 一口 14（主厨 100 血，约 8 口）
const BITE_CD: float = 1.6
const BITE_KNOCK: float = 7.0
const CHASE_R: float = 40.0             # 被雇后追整张图上最近的对手
