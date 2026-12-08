# CLAUDE.md — 《灶台乱斗》严格防跑偏开发宪章（Godot 4.3）

> 你正在协助开发商业级 3D 手游《灶台乱斗》（Godot 4.3，横屏 1280×720，目标平台 iOS / Android）。
> **修改任何文件前必须先阅读并严格遵守以下红线，违背任何一条均视为严重事故！**
> 本文件已于 2026-12-08 按仓库真实结构同步；文件名、函数名、数值以本文件和现有代码为准。

## 0. 仓库真实结构（改之前先对号入座）
- `scripts/zt_menu.gd`：大厅、选关、30 级双轨厨神通行证、商店盲盒、5 级觉醒炮塔工坊、衣橱。背景着色器是文件内的 `BG_CODE` 常量（挂在 `live_bg` 上），不是独立 `.gdshader` 文件。
- `scripts/zt_arena.gd`：3D 战斗，一个场景三种玩法：`guard` 灶台守卫战（6 关）、`cheese` 奶酪争霸（3 张图）、`soccer` 奶酪足球（2 张图）。
- `scripts/zt_game.gd`、`scripts/zt_skin.gd`、`scripts/zt_show.gd`：主线战役、主厨换装着色器、骨骼动作检查场景。
- 场景入口：`project.godot` 的主场景是 `res://zt_menu.tscn`；大厅进战斗走 `res://zt_arena.tscn`（参数经 `Engine.set_meta("zt_arena_mode" / "zt_arena_stage")` 传入）。
- 本地存档：`user://zt_save.cfg`（`ConfigFile`）。
- 着色器：`shaders/kitchen_floor.gdshader`（战斗地砖）。
- 工作流：`ci_test_and_ios.yml`、`zaotai-clean-preview.yml`、`ios.yml`、`zt-ios.yml`、`preview.yml`、`zt-preview.yml`。

## 1. 严禁乱跑与防破坏红线
1. **禁止覆盖已有玩法**：严禁用无玩法的空壳脚本、占位 UI 或精简版代码覆盖 `zt_menu.gd`、`zt_arena.gd`、`zt_game.gd`、`zt_skin.gd` 中的任何既有功能（大厅、选关、通行证、商店、工坊、三大玩法、本地存档）。
2. **先读后改、最小增量**：修改任何功能前，必须先完整读取目标文件；只改用户明确要求修改的模块，**严禁未经允许重构目录结构、删除文件或重写无关脚本**。
3. **禁止盲目运行命令 / 消耗 CI 额度**：
   - 日常测试与截图**只能**使用 `ubuntu-latest` + Godot 4.3 缓存（1 倍免费额度）：`ci_test_and_ios.yml` 的 `linux_smoke_test` 和手动触发的 `zaotai-clean-preview.yml`。
   - macOS 任务只能手动触发：`ios.yml`、`zt-ios.yml` 必须保持仅 `workflow_dispatch`；`ci_test_and_ios.yml` 的 `ios_export_prepare` 必须保持 `if: github.event_name == 'workflow_dispatch' && inputs.build_ios == 'true'`。**严禁**给它们加 `push` / `pull_request` 触发，或把 Linux 任务改成 macOS。
   - 未经用户明确批准，不得执行 `git reset --hard`、`git push --force`、清空存档、批量删改或批量重命名文件。

## 2. 已锁死的视觉与版权红线（严禁降级）
1. **版权红线**：严禁出现任何骷髅头、别家游戏角色剪影/五官或带人脸的宝箱；所有图标必须为 100% 原创厨房元素（厨师帽、平底锅、火焰、奶酪、汤锅、辣椒、蜂蜜）。
2. **全游戏 UI 统一**：必须保留 `live_bg`（高饱和宝蓝→电光蓝渐变 + 持续斜向匀速滚动的半透明厨房暗纹，着色器为 `zt_menu.gd` 的 `BG_CODE`）、`-4°` 微倾斜粗黑描边卡片、弹性按压回弹（`0.06s -> 0.90`，`0.18s TRANS_BACK`）、`0.22s` 滑动/缩放切屏（**严禁硬切，严禁改回暗棕割裂背景**）。
3. **3D 战斗硬参数（`zt_arena.gd` 的 `_build_world()` 与 `_camera()`，严禁修改）**：
   - 镜头：正前方高角度 3D 俯视（非斜 45°），机位偏移 `Vector3(0.0, 22.0, 14.8)`，俯角约 `56°`，`fov = 34`，带平滑阻尼跟随。
   - 曝光：`glow_enabled = false`，`tonemap_exposure = 0.92`，`tonemap_white = 6.0`（Filmic）。
   - 环境光：通透浅蓝紫色 `Color(0.46, 0.56, 0.88)`，能量 `0.42`；主光能量 `0.82`，阴影不透明度 `0.56`。严禁把地砖或岛台调回惨白过曝。
   - 地图：必须保留四周暖橙台面/浅蓝柜门厨房边墙（带柜门分缝、把手、水槽、燃气灶、右侧蓝色冰箱）+ 3D 地砖 + 圆润积木 + 积木底部接触阴影，严禁地图浮在虚空中。
4. **3D 资产热替换（`res://assets/zt/`）**：
   - 主角、敌人、炮塔和场景道具统一走 `_scene()` 查找 + `_fit()` 按目标高度缩放的逻辑：对应 `.glb` 存在即替换，模型原点在脚底、贴地放置。
   - 无 `.glb` 时保持现有多部件回退模型（圆角岛台、木箱、草丛、汤锅、水槽、燃气灶、冰箱），**严禁改为丑陋单胶囊**，严禁破坏现有 `.glb` 加载。
   - 场景道具约定文件名：`block_island.glb`、`block_crate.glb`、`block_bush.glb`、`block_counter.glb`、`soup_pot.glb`、`cheese_gem.glb`、`prop_sink.glb`、`prop_stove.glb`、`prop_fridge.glb`。

## 3. 每次修改后的必做自检清单
- [ ] 是否引入了 Godot 4.3 语法错误或不存在的节点路径？
- [ ] 是否破坏了 6 关灶台守卫战 / 奶酪争霸 / 奶酪足球三大玩法或本地存档？
- [ ] 是否破坏了双摇杆 HUD、0.12s 输入缓冲、0.035s 顿帧或蜂蜜+辣椒焦糖炙烤暴击？
- [ ] 是否改动了第 2 节第 3 条的任何硬参数？（改完用 `grep` 核对）
- [ ] 改完必须跑 Godot 4.3 实机截图或无头校验并如实汇报；没跑成就说没跑成，严禁写“已完美还原”。
- [ ] 汇报改动时必须列出修改的文件清单与具体改动点，不得隐瞒删除或降级。

## 4. 协作流程
- 每次动手前先用 3~5 行列出计划修改的文件和具体改动，等用户确认后再改。
- 做完一项视觉对齐就出一次 Godot 4.3 截图，用户确认过关再做下一项。
