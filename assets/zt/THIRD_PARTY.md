# 第三方素材

- `hero_chef_v3.glb` 里的 idle / walk / run / attack / hit / die / cheer 动作：由 KayKit Adventurers Character Pack 1.0（Kay Lousberg，CC0 公共领域授权，可商用）的 Knight 动作重定向到本项目的机甲主厨骨骼上。模型和贴图仍是本项目自己的。
  来源：https://github.com/KayKit-Game-Assets/KayKit-Character-Pack-Adventures-1.0

- `kk/` 目录下的冰箱、灶台面、锅、盘、砧板、刀、碗、罐：KayKit Restaurant Bits 1.0（Kay Lousberg，CC0，可商用），原样使用。
  来源：https://github.com/KayKit-Game-Assets/KayKit-Restaurant-Bits-1.0

- `sfx/k/` 目录下的打击、脚步、铃声、拨弦、充能音效：Kenney Impact Sounds 1.0、Interface Sounds、Digital Audio（Kenney，CC0，可商用，无需署名），原样使用。
  来源：https://kenney.nl/assets/impact-sounds 、https://kenney.nl/assets/interface-sounds 、https://kenney.nl/assets/digital-audio （经 GitHub 镜像 mge372585-png/kenney-audio-packs 下载，包内 License.txt 为 CC0）

- assets/zt/fx/kp/：Kenney Particle Pack 1.1（Kenney.nl，CC0），取自 github.com/Calinou/kenney-particle-pack，用作发光、光环、闪电等叠加特效贴图。

- assets/zt/hero_flame.glb：烈焰辣椒妹，用户用 TRELLIS.2 生成的静态模型（sample_2026-12-07T212602.820），云端 Blender 减面到 2.2 万面，借用 hero_chef_v4 的骨架和动作（动作来源见上，KayKit CC0 重定向）。脚本 rig_flame.py。

- assets/zt/hero_chef_v5.glb：同 hero_chef_v4，run 动作腿部摆幅放大 1.55 倍（脚本 amp_run.py）。hero_flame.glb 同样处理。
- assets/zt/bots/*.glb：assets/kitchen/m/ 下 8 个角色（cat_walk、chef_walk、zt_chef、king_walk、bomber_walk、shield_walk、fat_walk、zt_king）的副本，保留原有 walk/attack/die，补了从 hero_chef_v5.glb（KayKit CC0 动作）重定向来的 run/idle/hit/cheer。脚本 retarget_bots.py。原文件未改。

- assets/zt/sfx/ui/：界面音效取自 Kenney Interface Sounds 1.0（Kenney.nl，CC0，可商用），经 github.com/Calinou/kenney-interface-sounds 下载；jingle_found.ogg、jingle_go.ogg 取自 Kenney Music Jingles（CC0），经 github.com/Boyquotes/kenney-music-jingles-for-godot 下载（原名 jingles_hit_3、jingles_hit_5）。原样使用。
- assets/fonts/：Lilita One、ZCOOL KuaiLe（SIL OFL 1.1，可商用），取自 github.com/google/fonts，授权文件同目录。
- assets/zt/ui/art/ 下 vs_hero_blue.png、vs_hero_red.png、vs_rays_*.jpg、bg_versus.jpg、loading_art.jpg：用户用 Gemini 生成的本项目原创图。
- assets/zt/music/：背景音乐，作者 Komiku，CC0 公共领域授权（可商用，无需署名）。lobby_komiku_in_the_restaurant.mp3 = 《In the restaurant》，battle_komiku_battle_of_pogs.mp3 = 《Battle of Pogs》。经 github.com/SoundSafari/CC0-1.0-Music（CC0 音乐合集，chosic.com 目录）下载，原样使用。
- assets/zt/heroes/wine_cannon/：酒桶炮手（暂名），角色、酒桶炮、酒瓶模型和三张原画都由用户提供（AI 生成的本项目原创角色）。骨架和动作来自 KayKit Adventurers Character Pack 1.0 的 Rogue（Kay Lousberg，CC0，可商用），经 tools/hero_pipeline/ 的脚本重新摆骨、组合、贴地和加 IK；贴图用用户的正面设定图投影校色。

## heroes/hawk_hood（鹰头兜帽少年，暂名）
- 模型和原画：用户提供（sample 49.glb、IMG_7934）。脸部和正面贴图由原画投影生成。
- 骨架和动作：KayKit Character Pack: Adventures（Rogue），CC0，https://github.com/KayKit-Game-Assets/KayKit-Character-Pack-Adventures-1.0

## 英雄动作（酒桶炮手、鹰头兜帽少年）
- Quaternius Universal Animation Library（免费版），CC0，https://quaternius.itch.io/universal-animation-library （取自 GitHub 镜像 J-Ponzo/gltf-universal-animation-library），用 tools/hero_pipeline/import_ual.py 重定向到英雄骨架。
- Mixamo（Adobe，https://www.mixamo.com）动作：英雄 wine_cannon、hawk_hood 的动作由 Mixamo FBX 经 tools/hero_pipeline/import_mixamo.py 重定向烘焙进 GLB。Mixamo 条款允许在游戏中免费商用、无需署名，但不得分发原始动作文件，所以仓库里不放 FBX。

## 守卫战难度卡（assets/zt/ui/art/diff_1..4.png）
由项目自有的模式横幅 banner_guard.jpg、banner_endless.jpg、banner_boss.jpg 裁切而成，不含第三方素材。

## 捏角色试做（assets/zt/cc/）
- cc_parts.glb、w/*.glb、proj_*.glb：Kay Lousberg 的 KayKit Adventurers 2.0、KayKit Mystery Monthly（第 4–6 期等同骨架 Rig_Medium 的角色）、KayKit Character Animations 1.1，CC0（随包许可文件说整套 Complete KayKit Collection v6 为 CC0，见 assets/zt/cc/LICENSE_KayKit_CC0.txt）。取自 GitHub 第三方镜像，不是 kaylousberg.itch.io 原站。合并、改动作步频、算换色区由 tools/cc/build_cc.py 生成。
- 第三批（2026-12-11）：Mystery Monthly 的 Werewolf（伐木大叔、狼人）、Hoarder（拾荒者）角色零件，以及各期附带道具做的武器、投掷物、盾（CC0，同上来源）。
- w/kitchen_pan_A.glb、kitchen_knife.glb：KayKit Restaurant Bits（CC0），tools/cc/fixpan.py 调了握把位置。
- thumbs/*.png：用上面的模型在本项目里渲染（tools/cc/cc_thumbs.gd），不含其他素材。

## 联机服务器国旗（assets/zt/ui/online/flag_au|sg|jp|us.png）
- 来源：flag-icons（https://github.com/lipis/flag-icons，flags/4x3），MIT 许可，Copyright (c) 2013 Panayiotis Lipiridis。
- 处理：resvg 栅格化为 288×216，加圆角、深色描边、高光和投影做成徽章。

## 标题美术字（assets/fonts/ZCOOLQingKeHuangYou-Regular.ttf）
- 站酷庆科黄油体 ZCOOL QingKe HuangYou，SIL OFL 1.1（可商用），取自 github.com/google/fonts（ofl/zcoolqingkehuangyou），授权文件 assets/fonts/OFL_ZCOOLQingKeHuangYou.txt。用于匹配成功横带、VS 地图名和队名行。

## 果冻音效（sfx/k/jellySquish_*、jellyBoing_*、iceCrack_000、iceShatter_000）
- 均取自 freesound.org，CC0 公共领域授权（可商用，无需署名），用 ffmpeg 截取片段、淡出、统一响度：
  - jellySquish_000：qubodup《Slime Squish》 https://freesound.org/people/qubodup/sounds/442772/
  - jellySquish_001–004：greenlinker《Slime slapping》 https://freesound.org/people/greenlinker/sounds/794272/
  - jellyBoing_000–002：Slanted《SpringBoing.wav》 https://freesound.org/people/Slanted/sounds/510496/
  - iceCrack_000：j_p_higgins《Ice Crack 1》 https://freesound.org/people/j_p_higgins/sounds/262635/
  - iceShatter_000：Aurelon《Break something (ice/glass/...)》 https://freesound.org/people/Aurelon/sounds/422633/

## Kenney Food Kit 2.0 — 布丁（assets/zt/kenney/pudding.glb、kenney/Textures/colormap.png）
- 作者 Kenney（www.kenney.nl），许可 CC0 1.0（License.txt 原文："Creative Commons Zero, CC0 … You can use this content for personal, educational, and commercial purposes."）
- 文件取自 GitHub 上的第三方原样拷贝（Kenney 官网不在本环境网络白名单），SHA-256 c7a6b5f2…71396c 与原包 Git LFS 记录一致
- 用途：果冻大乱炖 / 足球里被打倒变成的布丁（临时，正式模型放 assets/zt/pudding.glb 自动替换）

## 地图果冻主题的临时甜品（assets/zt/tt/，scripts/zt_jelly_map.gd 用）
- Tiny Treats - Baked Goods（Isa Lousberg，CC0）：cake_strawberry、cake_chocolate、cake_birthday、cupcake、donut_pink、donut_chocolate、cinnamon_roll、cake_strawberry_slic、waffle_stacked、cake_birthday_slice（.glb，原文件改名去掉编号）。来源 https://poly.pizza/bundle/Baked-Goods-gzJE55OWCR ，由用户用另一个 AI 逐个下载后转来；poly.pizza 标注 CC0。
- Tiny Treats - Bakery Interior 1.1 FREE（Isa Lousberg，CC0，包内 License.txt 原文见 tt/License_TinyTreats_BakeryInterior_CC0.txt）：macaron_yellow/pink/blue、pastry_stand_A/B_decorated、cookie_jar、cream_puff（.gltf + .bin + tiny_treats_texture_1.png，原样）。来源 https://tinytreats.itch.io/bakery-interior
- 用途：木箱临时换蛋糕（按图换口味）、叠箱顶纸杯蛋糕、糖果争霸拾取物临时用黄马卡龙、守卫战奶酪台临时用甜品展示架、三面台面摆甜品。场中金锅临时用上面的 Kenney 布丁（代码上金色）。用户的正式模型放 assets/zt/jelly_map/<槽位>.glb 后自动替换。

## 捏角色的甜品头（2026-12-12 果冻主题）
- 甜品头直接用上面列出的 Tiny Treats（CC0）和 Kenney Food Kit 布丁（CC0）模型，挂在角色的 head 骨上。
- `cc/jelly_mold.glb`：果冻模具头，本项目自己用 Blender 脚本生成（tools/cc/make_jelly_mold.py），颜色由 cc/cc_jelly_head.gdshader 上。临时用，等正式果冻头模型替换。
- `cc/x/`（果冻头、头饰、背饰）和 `cc/w/whisk|piping_bag|candy_bomb.glb`：用户自己用 Gemini 出图、TRELLIS.2 生成（2026-12-12，IMG_8104–8118），本项目原创资产；tools/cc/prep_trellis.py 做减面、朝向、缩放和贴图导出。J_* 果冻头已改用 cc/x/head_cherry_jelly.glb，jelly_mold.glb 留作备用。
