# 新英雄制作流程（每个英雄照做一遍）

第一个英雄：酒桶炮手（暂名），成品在 `assets/zt/heroes/wine_cannon/`。

## 一、需要用户提供的东西（每个英雄）

| 必须 | 文件 | 要求 |
|---|---|---|
| ✅ | 正面设定图（PNG/JPG） | 白底，正面，A 字站姿（双臂向下斜伸开、离身体有空隙），双腿分开，空手，全身入画，不要阴影和地面。**就是 IMG_7932 那种。** 这张会被直接投影到模型贴图上，脸和衣服的颜色细节都取自它 |
| ✅ | 角色 GLB | 用上面那张正面图在 TRELLIS.2 生成。姿势必须和正面图一致（投影要对齐）。带不带骨骼都行，我会重绑 |
| ✅ | 武器 GLB（若有） | 单独一个文件；或者像这次一样和角色在同一个 GLB 里但用单独的材质。武器握把处最好和设定图里手握的位置一致 |
| ✅ | 弹道/投掷物 GLB（若是远程） | 单独文件，如 wine_bottle.glb |
| ⭕ | 招牌姿势图 | 角色拿着武器摆招牌动作（像 IMG_7929），用来定持枪姿势、大厅专属动作和展示角度 |
| ⭕ | 道具设定图 | 武器、弹道道具的单独设定图（像 IMG_7933），用来给武器校色 |
| ⭕ | 一句话人设 | 名字、性格、攻击方式（近战/远程/投掷/范围），决定动作风格和大厅专属动作 |
| ⭕ | 特效图 | 命中、拖尾、爆开的序列帧或单张特效贴图（例如酒花飞溅）。不能用代码画，没有就先用现有 Kenney 特效 |

上传 GLB 后先查完整性（文件头声明长度=实际长度），之前出现过截断。

## 二、制作步骤（云端 Blender 5.3 bpy + Godot 4.3）

环境：`python3 -m venv /tmp/bvenv && /tmp/bvenv/bin/pip install bpy`；动作源 `git clone https://github.com/KayKit-Game-Assets/KayKit-Character-Pack-Adventures-1.0`（CC0，Rogue.glb 带 76 段动作，含双手远程 2H_Ranged_*）。

1. **看模型**：`sheet.gd` 渲染转台图；`silhouette_grid.py` 出带网格的正面/侧面剪影，读出各关节坐标（glTF 坐标，Y 向上，+Z 朝前，+X 是角色左手）。
2. **写关节表** `<英雄>_joints.json`（参考 wine_cannon_joints.json）：hips/spine/chest/head、两臂 upperarm→lowerarm→wrist→hand→handslot、两腿 upperleg→lowerleg→foot→toes；`weapon_material` 填武器材质名，`grip_hint` 圈出原模型里握武器那只手。
3. **绑骨** `rig_hero.py`：借 KayKit 骨架，骨骼朝向和 roll 保持 KayKit 原样（这样 KayKit 动作数值能直接套用），按关节表摆位置；网格先合并重复顶点再做自动权重（骨骼热量），头部以上全给 head；手臂转成 KayKit 的 T 字静止姿势后定为静止姿势；武器按材质拆出来。
0. **规范化**（模型是 TRELLIS 原样输出、原点在身体中间时）：`normalize.py` 把脚底放到 y=0、身高缩放到 1。
4. **原画投影校色**：
   - 用 `look.gd --mode=unlit_body --ortho=1.1 --bg=0,1,0` 渲染模型正交正面（无光照、隐藏武器、绿底）
   - `align_art.py` 把正面设定图和渲染图按轮廓对齐
   - 模型的表情和原画不一样（比如第二个英雄：模型眼睛是白块、嘴型不同）时，加环境变量 `GUIDE=regions FLOW_BLUR=10`：按大色块（兜帽、头发、脸、衣服）对齐而不是按五官对齐，否则光流会把原画五官扭成模型的样子
   - `project_art.py` 用稠密光流细对齐，把原画颜色投影到贴图上：朝向镜头且没被遮挡的部分直接用原画，其余部分用拟合出的颜色矩阵校色，交界处羽化
5. **组合动作** `compose.py` + `<英雄>_clips.json`：每段动作由若干层组成（整身层、只换手臂的持枪层、叠加层、关键帧微调 proc），可以拼接成长段（大厅专属动作）；可放大摆腿（amp）；逐帧算网格最低点贴地（pin/nosink）；武器按持枪姿势放进右手（刚性绑 handslot.r），左手用 IK 托住武器（ik_clips）；加 `muzzle`（炮口）和 `lgrip` 骨骼；贴图替换和限尺寸。
   - 必须有的动作名：idle、walk、run、attack、hit、die、cheer、lobby_idle（大厅专属）。战斗和大厅代码按这些名字找动作。
6. **道具** `prop.py`：弹道道具原点放中心、贴图 1024。
6b. **表情（眨眼、眯一只眼）**：原画只有一种表情时，从原画本身补出其他表情（例如 `wine_cannon_face_variants.py`：把睁着的那只眼镜像到眨着的那只眼，得到"两眼睁开"和"两眼闭上"两张原画），再用 `ART_VARIANTS=变体.png:输出.png,...` 跑 `project_art.py`，得到只有五官不同的几张贴图。脸部加 `FLOW_ZERO_BOX`（脸部不用光流，免得五官被扭）和 `FULL_W_BOX`（脸部侧面也全用原画）。默认脸用 compose 的 `tex_replace` 烘进 GLB，其他脸放英雄目录，在 hero.json 写 `faces`、`face_events`、`blink_every`，`ZtHero.spawn()` 会自动挂 `zt_hero_face.gd` 切换。
   - 原地走路动作加 `"even": true`：按着地脚后蹬距离重新分配时间，脚速度不均匀度从 71% 降到 25%（跑步别加，会把腾空段拉长）。
7. **写 hero.json**（参考 assets/zt/heroes/wine_cannon/hero.json）：动作名、发射时刻、炮口骨骼、弹道参数、大厅展示朝向、着色参数。
   - 英雄页字段（每个英雄都要带）：`"price"`（宝石，0 = 免费直接拥有）、`"rarity"`（0 精良 / 1 史诗 / 2 传说）、`"about"`（一句介绍）、`"attack_label"`（展示录像里普攻的名字）。
   - 近战英雄不写 `projectile`，写 `"style": "melee"`。
   - 交付后把 hero.json 路径交给菜单线程，由它加进 scripts/zt_menu.gd 的 HERO_DEFS；战斗线程读 Engine meta `zt_hero_json`。
8. **自查**：
   - `godot --path . --write-movie x.avi --fixed-fps 30 --script res://tools/zt_hero_show.gd -- --hero=res://assets/zt/heroes/<id>/hero.json`，转 mp4 时保留声音：`ffmpeg -i x.avi -c:v libx264 -pix_fmt yuv420p -crf 20 -c:a aac -b:a 128k x.mp4`
   - 脚底打滑：项目文件 zt_cheese_r7/tools/zt_stride.gd（seek 后要加 `sk.force_update_all_bone_transforms()`）看 walk/run 的不均匀度，跑步应在 30% 以内
   - 原画、改前、改后并排对比图

## 三、游戏里怎么用

`assets/zt/heroes/zt_hero.gd`（class_name ZtHero）：`load_def(hero.json)`、`spawn(def)`（自动换上 hero_toon 着色）、`muzzle(inst, def)` 取炮口世界坐标、`set_flash(inst, v)` 受击闪白。

着色 `assets/zt/heroes/hero_toon.gdshader`：贴图里已有原画明暗，只加柔和主光、顶光和轮廓光，不吃场景投影（不然帽子会把脸挡黑）。

## 动作库：Mixamo（2026-12-10 起）

- 用户在 mixamo.com 用默认 X Bot 下载 FBX（30 帧，走跑勾 In Place），打包上传。Mixamo 做游戏可免费商用，但**原始 FBX 不能分发**，所以不进仓库（放 /tmp/mx 或项目文件）。
- `import_mixamo.py rig.blend <fbx目录> out.blend`：重定向成动作 `mx:<文件名>`，方法同 import_ual.py。Walking/Fast_Run/Running/两个 Idle 当循环并去掉漂移。
- 端武器的英雄：手臂和上身取 `mx:Firing_Rifle` 第 0 帧，叠在 Walking/Fast_Run 的下半身上；待机 = 端枪姿势 + Breathing_Idle 叠加层（`"add": true`）。
- 随动骨：`add_jiggle.py rig.blend out.blend <网格> jig.top head z0 z1` 把帽子/羽冠分给新骨，hero.json `"jiggle"` 由 zt_hero_jiggle.gd 做弹簧（阻尼按相对速度，匀速跑不会一直后倒）。
- 手：`add_fingers.py rig.blend out.blend` 给每只手加 fing.l/fing.r（指关节以外的顶点），clips 顶层 `"grip": {"fing.r": 70}` 握拳。端武器的动作要加 `{"rest": ["wrist.l","hand.l","wrist.r","hand.r"]}` 层，手腕不跟动捕乱拧（weapon.pose 也要加同样的层）。
- 大头身：clips 顶层 `"tame": {"spine":0.6,"chest":0.6,"head":0.5}` 把躯干和头的转动往直立收；Happy_Idle 会整个人后仰，别用。端炮走跑用"端枪姿势为底 + Walking/Fast_Run 下半身叠加层（add）"，不要直接把端枪上身盖在走路上（会弯腰低头）。

## Mixamo 自动绑骨的英雄（build_mixamo_hero.py，2026-12-10 起两英雄都用这条路）

1. 上传 Mixamo 前的 FBX 必须先焊点（remove_doubles 0.0008）并放大到约 1.7 米：按 UV 接缝拆开的网格 Mixamo 会处理约 50 秒后静默失败。
2. 在 Mixamo 网页上用自己的模型自动绑骨（65 骨含手指），下载动作 FBX（With Skin，走跑选 In Place）。原始 FBX 不入库（Mixamo 条款禁止分发原文件）。
3. 写一个 spec JSON（键：dir、skin、names、out、height、weapon、jiggle、lower_arms、tame、relax、lobby），运行：
   `python -I tools/hero_pipeline/build_mixamo_hero.py spec.json`
   - weapon：从旧 blend 取武器，按握点贴到 mixamorig:RightHand，加 muzzle 骨。
   - lower_arms：{动作: 度数}，端枪动作把双臂往下压，大头身才不挡脸。
   - tame：{动作: {骨: 保留比例}}，躯干前后倾收直。
   - relax：空手手指弯曲（可选；模型手是连指手套形状时作用很小）。
   - lobby：[[动作, 起帧, 止帧, 时间倍数?], ...] 用 NLA 交叉淡入后烘成 lobby_idle。
4. Godot 导入后骨骼名里的冒号会变成下划线：mixamorig_RightHand、mixamorig_LeftFoot。hero.json 里写骨骼名要用下划线版本。
