# 多语言（21 种）怎么接

游戏里的字照旧**直接写中文**，不用包 tr()。自动加载 `ZtLang`（scripts/zt_lang.gd）会在显示时翻译：

- `Label` / `Button` / `Label3D` / `RichTextLabel` / `LineEdit` 的占位字：自动翻译，不用改代码。
- 自己 `draw_string` 画的字：写成 `ZtLang.t("中文")`（或 Node 的 `tr("中文")`）。
- 带数字/名字的字：用 `"第 %d 波" % n` 这种格式化写法最好；拼接也行（`"难度：" + 名字`），
  但要在 keys.json 里加一条模板（`难度：%s`）。`%s` 拿到的中文会再翻译一次。
- 字体：用 `ZtLang.font()`（当前语言的字体链）。不要自己 load 站酷快乐体，否则外语缺字。
- 繁中、日、韩字体是裁剪过的（只留译文用字和常用字）。加完译文跑 `python3 tools/i18n/subset_fonts.py --check`，报缺字就按脚本说明用原版字体重新裁剪。
- 不想被翻译的字（玩家名字、语言名）：`node.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED`。
- 外语一般比中文长：ZtLang 会自动把放不下的 Label/Button 缩小字号（最小 55%），排版请按中文排，别把字框卡得太死。

## 加新文案后

1. `python3 tools/i18n/build.py --scan` 列出代码里还没收录的中文。
2. 把它们追加到 `tools/i18n/keys.json` 末尾（顺序不能改，只能往后加），
   在 `tools/i18n/tr/<语言>.txt` 各加一行 `序号|译文`（`%d %s` 写成 `{0} {1}`，换行写 `\n`）。
3. 再跑一次 build.py，生成 `assets/i18n/<语言>.json`（游戏读这个）。缺译文的条目在游戏里会显示中文，不会崩。
4. 实机查漏：`godot ... -- --lang=en --i18n-rec=/tmp/miss.txt`，所有没译到的中文会记进 miss.txt。

语言选择存在 `user://zt_lang.cfg`；手机首次跟随系统语言，电脑/云端测试默认简体中文（`--lang=xx` 可指定）。
