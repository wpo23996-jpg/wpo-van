extends Node
# 多语言（自动加载 ZtLang）。
# - 代码里的界面字照旧写中文；Label/Button/Label3D 等会自动经过 TranslationServer 翻译，
#   所以大多数地方不用改代码。自己 draw_string 画的字要用 ZtLang.t("中文")。
# - 译文在 assets/i18n/<语言>.json：{"name": "English", "t": {"中文原文": "译文"}}。
#   原文里带 %d / %s / %02d / %.1f 的是模板：游戏里拼出来的字（如「第 3 关」）会按模板匹配，
#   译文用 {0} {1} … 按顺序（也可以调换顺序）放回这些值；%s 取到的中文会再翻译一遍。
# - 语言存在 user://zt_lang.cfg。没选过时：手机跟随系统语言（不支持的语言用英语）；
#   电脑/云端测试默认简体中文，命令行 --lang=en 可以临时指定。
# - 字体：每种语言用一套开源可商用（SIL OFL）字体，见 assets/fonts/，ZtLang.font() 取当前语言的字体链。
# - 录未翻译的字：命令行加 --i18n-rec=/tmp/miss.txt，所有没有译文的中文会被记下来。

signal changed

const CFG: String = "user://zt_lang.cfg"
const DIR: String = "res://assets/i18n/"
const FONT_DIR: String = "res://assets/fonts/"

# 代码、本地名字（设置里按这个顺序显示）、是否从右往左
const LANGS: Array = [
	["zh_CN", "简体中文", false],
	["zh_TW", "繁體中文", false],
	["en", "English", false],
	["ja", "日本語", false],
	["ko", "한국어", false],
	["fr", "Français", false],
	["de", "Deutsch", false],
	["es", "Español", false],
	["pt", "Português", false],
	["it", "Italiano", false],
	["nl", "Nederlands", false],
	["fi", "Suomi", false],
	["nb", "Norsk bokmål", false],
	["tr", "Türkçe", false],
	["ru", "Русский", false],
	["id", "Bahasa Indonesia", false],
	["ms", "Bahasa Melayu", false],
	["vi", "Tiếng Việt", false],
	["th", "ไทย", false],
	["ar", "العربية", true],
	["he", "עברית", true],
]

var locale: String = "zh_CN"
var _tr: ZtTranslation = null
var _fonts: Dictionary = {}
var _rec_path: String = ""


class ZtTranslation extends Translation:
	var exact: Dictionary = {}
	var tpls: Array = []        # [regex, 每个占位符是否 %s, 译文, 最长的固定片段]
	var cache: Dictionary = {}
	var rec: Dictionary = {}
	var rec_path: String = ""

	func setup(loc: String, table: Dictionary) -> void:
		locale = loc
		exact = table
		for k in table.keys():
			var src: String = String(k)
			if src.find("%") < 0:
				continue
			var pat := ""
			var kinds: Array = []
			var longest := ""
			var lit := ""
			var nlit := 0
			var i := 0
			while i < src.length():
				var c := src[i]
				if c == "%" and i + 1 < src.length():
					var j := i + 1
					while j < src.length() and "0123456789.-+".find(src[j]) >= 0:
						j += 1
					if j < src.length() and "dsfi%".find(src[j]) >= 0:
						var ty := src[j]
						if ty == "%":
							lit += "%"
							pat += "%"
						else:
							if lit.length() > longest.length():
								longest = lit
							lit = ""
							if ty == "s":
								pat += "(.+?)"
								kinds.append(true)
							else:
								pat += "(-?[0-9]+(?:\\.[0-9]+)?)"
								kinds.append(false)
						i = j + 1
						continue
				lit += c
				nlit += 1
				pat += _esc(c)
				i += 1
			if lit.length() > longest.length():
				longest = lit
			if kinds.is_empty():
				# 只有 %% 的字，按把 %% 换成 % 之后的原样再存一份
				exact[src.replace("%%", "%")] = table[k]
				continue
			var re := RegEx.new()
			if re.compile("^" + pat + "$") == OK:
				tpls.append([re, kinds, String(table[k]), longest, nlit])
		# 固定片段越长越先试，避免「%s」这种太宽的模板抢先
		# 一样长时固定字总数多的先试（「武器：%s · %s」要比「%s · %s」先）
		tpls.sort_custom(func(a, b): return String(a[3]).length() > String(b[3]).length() or (String(a[3]).length() == String(b[3]).length() and int(a[4]) > int(b[4])))

	static func _esc(c: String) -> String:
		if "\\^$.|?*+()[]{}".find(c) >= 0:
			return "\\" + c
		return c

	func _get_message(src_message: StringName, _context: StringName) -> StringName:
		var s: String = String(src_message)
		if s.is_empty() or not ZtTranslation.has_cjk(s):
			return src_message
		if exact.has(s):
			return StringName(String(exact[s]))
		if cache.has(s):
			return cache[s]
		var out: String = look(s, 0)
		if cache.size() > 4000:
			cache.clear()
		cache[s] = StringName(out)
		return cache[s]

	func look(s: String, depth: int) -> String:
		if exact.has(s):
			return String(exact[s])
		# 前后的空格不算
		var st := s.strip_edges()
		if st != s and st != "" and exact.has(st):
			return s.replace(st, String(exact[st]))
		for t in tpls:
			if String(t[3]) != "" and s.find(String(t[3])) < 0:
				continue
			var m: RegExMatch = (t[0] as RegEx).search(s)
			if m == null:
				continue
			var res: String = String(t[2])
			var kinds: Array = t[1]
			for gi in kinds.size():
				var v: String = m.get_string(gi + 1)
				if kinds[gi] and depth < 3 and ZtTranslation.has_cjk(v):
					v = look(v, depth + 1)
				res = res.replace("{%d}" % gi, v)
			return res
		# 多行字：整段没有模板对得上，再一行一行翻（先试整段，带换行的模板才对得上）
		if s.find("\n") >= 0 and depth < 3:
			var parts: PackedStringArray = s.split("\n")
			var outp: PackedStringArray = []
			for p in parts:
				outp.append(look(p, depth + 1) if ZtTranslation.has_cjk(p) else p)
			return "\n".join(outp)
		if depth == 0:
			_record(s)
		return s

	func _record(s: String) -> void:
		if rec_path == "" or rec.has(s):
			return
		rec[s] = true
		var f := FileAccess.open(rec_path, FileAccess.READ_WRITE if FileAccess.file_exists(rec_path) else FileAccess.WRITE)
		if f != null:
			f.seek_end()
			f.store_line(s.c_escape())
			f.close()

	static func has_cjk(s: String) -> bool:
		for i in s.length():
			var u := s.unicode_at(i)
			if (u >= 0x3000 and u <= 0x9fff) or (u >= 0xff00 and u <= 0xffef):
				return true
		return false


# ---- 自动缩字：界面是按中文排的，外语往往更长。每 0.2 秒检查一次有字的 Label/Button，
# 译文比「原来中文占的宽度」和它所在面板的空间都宽时，把这一个控件的字号缩小（最小到 55%），不溢出也不改排版。
var _fit: Array = []
var _fit_t: float = 0.0


func _on_node_added(n: Node) -> void:
	if locale == "zh_CN":
		return
	if n is Label or n is Button:
		_fit.append(weakref(n))
		# 换行的 Label：记下界面代码给的高度（进树前还没被译文撑高）
		# （换父节点时会再进一次，保留第一次记下的值）
		if n is Label and (n as Label).autowrap_mode != TextServer.AUTOWRAP_OFF and (n as Label).size.y > 0.0:
			if not n.has_meta("zl_h0"):
				n.set_meta("zl_h0", (n as Label).size.y)


func _process(dt: float) -> void:
	_fit_t -= dt
	if _fit_t > 0.0 or locale == "zh_CN":
		return
	_fit_t = 0.2
	var keep: Array = []
	for w in _fit:
		var c: Control = (w as WeakRef).get_ref()
		if c == null:
			continue
		keep.append(w)
		if c.is_visible_in_tree():
			_fit_one(c)
	_fit = keep


func _fit_one(c: Control) -> void:
	var src: String = String(c.get("text"))
	if src == "" or not ZtTranslation.has_cjk(src) or c.auto_translate_mode == Node.AUTO_TRANSLATE_MODE_DISABLED:
		return
	if c is Label and (c as Label).autowrap_mode != TextServer.AUTOWRAP_OFF:
		_fit_wrap(c as Label, src)
		return
	# 界面代码标了设计宽度的 Label 不让最小尺寸撑宽（字已经缩到放得下，不会出省略号）
	if c is Label and c.has_meta("zl_w0") and not c.has_meta("zl_auto") and (c as Label).text_overrun_behavior == TextServer.OVERRUN_NO_TRIMMING:
		(c as Label).text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	# 缩过字的 Label 收回设计宽度（字号刚改的那一帧最小尺寸还没更新，所以每轮都看一下）
	if c.has_meta("zl_w0") and c.has_meta("zl_fs") and c.size.x > float(c.get_meta("zl_w0")) + 1.0:
		c.size = Vector2(float(c.get_meta("zl_w0")), c.size.y)
	var fs_now: int = c.get_theme_font_size("font_size")
	var stamp := "%s|%d|%d|%d" % [src, int(c.size.x), fs_now, int(c.custom_minimum_size.x)]
	if c.get_meta("zl_stamp", "") == stamp:
		return
	# 字号基准：我们没动过就是代码给的字号；代码后来自己改了字号就以新的为准
	var base: int = fs_now
	if c.has_meta("zl_fs") and int(c.get_meta("zl_fs")) == fs_now:
		base = int(c.get_meta("zl_fs0"))
	var shown := String(TranslationServer.translate(src))
	var f: Font = c.get_theme_font("font")
	var w := _text_w(f, shown, base)
	var w0 := _text_w(font_for("zh_CN"), src, base)
	# 能用的宽度：按钮看它设计的宽度；Label 默认允许比中文原来宽 3 个字，但不超出所在面板
	var room: float = w0 + 3.0 * float(base)
	var par := c.get_parent() as Control
	if c.has_meta("zl_maxw"):
		# 界面代码指明了这段字最多能占多宽（例如右边紧挨着按钮）
		room = float(c.get_meta("zl_maxw"))
	elif c is Button and c.custom_minimum_size.x > 0.0:
		room = c.custom_minimum_size.x - 24.0
	elif c.has_meta("zl_w0"):
		# 界面代码用 zl_w0 标明的设计宽度（Label 进树时已被译文撑宽，量不到原宽度，只能由界面代码给）
		room = maxf(float(c.get_meta("zl_w0")), w0)
	elif c is Label and (c as Label).horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER and par != null and not (par is Container) and par.size.x - 2.0 * c.position.x > 0.0 and c.position.x >= 0.0 and par.size.x - 2.0 * c.position.x < c.size.x - 1.0:
		# 居中在卡片里的字（左右留白对称）：按卡片里的宽度缩，缩完收回原宽度
		room = maxf(par.size.x - 2.0 * c.position.x, w0)
		c.set_meta("zl_w0", par.size.x - 2.0 * c.position.x)
		c.set_meta("zl_auto", true)   # 自动量出来的宽度不加省略号（描边会让字比量的宽一点，加了会被误截）
	elif c.size.x > w + 2.0:
		room = c.size.x
	elif par != null and not (par is Container) and par.size.x > 0.0 and par.size.x < get_viewport().get_visible_rect().size.x * 0.9:
		var free_w: float = par.size.x - maxf(c.position.x, 0.0) - 6.0
		room = maxf(minf(room, free_w), w0)
	# 界面代码让它裁掉超出部分的 Label（clip_text / 省略号），宽度就是它自己的宽度
	if c is Label and ((c as Label).clip_text or (c as Label).text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING) and c.size.x > 4.0 and not c.has_meta("zl_maxw"):
		room = minf(room, c.size.x)
	var want: int = base
	if w > room and w > 0.0:
		want = maxi(int(floor(float(base) * maxf(float(c.get_meta("zl_minf", 0.55)), room / w))), 8)
	if want != fs_now:
		c.add_theme_font_size_override("font_size", want)
	# 缩字后把被译文撑宽的 Label 收回设计宽度，居中 / 靠右的字才会回到原位
	if c.has_meta("zl_w0") and c.size.x > float(c.get_meta("zl_w0")) + 1.0:
		c.size = Vector2(float(c.get_meta("zl_w0")), c.size.y)
	c.set_meta("zl_fs0", base)
	c.set_meta("zl_fs", want)
	c.set_meta("zl_stamp", "%s|%d|%d|%d" % [src, int(c.size.x), want, int(c.custom_minimum_size.x)])


# 换行的 Label：译文折行后比原来设计的高度（和中文原文占的高度）更高，就缩字，最多缩到 60%
func _fit_wrap(c: Label, src: String) -> void:
	if not c.has_meta("zl_h0"):
		return
	var fs_now: int = c.get_theme_font_size("font_size")
	var stamp := "%s|%d|%d" % [src, int(c.size.x), fs_now]
	if c.get_meta("zl_stamp", "") == stamp:
		return
	var base: int = fs_now
	if c.has_meta("zl_fs") and int(c.get_meta("zl_fs")) == fs_now:
		base = int(c.get_meta("zl_fs0"))
	var wid: float = c.size.x
	if wid <= 4.0:
		return
	var f: Font = c.get_theme_font("font")
	var shown := String(TranslationServer.translate(src))
	var gap: float = float(c.get_theme_constant("line_spacing"))
	var room: float = maxf(float(c.get_meta("zl_h0")), _wrap_h(font_for("zh_CN"), src, wid, base, gap))
	var want: int = base
	var lo: int = maxi(8, int(ceil(float(base) * 0.6)))
	while want > lo and _wrap_h(f, shown, wid, want, gap) > room + 2.0:
		want -= 1
	if want != fs_now:
		c.add_theme_font_size_override("font_size", want)
	c.set_meta("zl_fs0", base)
	c.set_meta("zl_fs", want)
	c.set_meta("zl_stamp", "%s|%d|%d" % [src, int(c.size.x), want])


func _wrap_h(f: Font, s: String, wid: float, fs: int, gap: float) -> float:
	if f == null:
		return 0.0
	var tp := TextParagraph.new()
	tp.width = wid
	tp.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	tp.add_string(s, f, fs, locale)
	var n: int = tp.get_line_count()
	var h := 0.0
	for i in n:
		h += tp.get_line_size(i).y + gap
	return h


func _text_w(f: Font, s: String, fs: int) -> float:
	if f == null:
		return 0.0
	var best := 0.0
	for line in s.split("\n"):
		best = maxf(best, f.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
	return best


func _enter_tree() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # VS 开场会暂停整棵树，缩字也要照常跑
	get_tree().node_added.connect(_on_node_added)
	var want := ""
	for a in OS.get_cmdline_user_args() + OS.get_cmdline_args():
		if a.begins_with("--lang="):
			want = a.substr(7)
		elif a.begins_with("--i18n-rec="):
			_rec_path = a.substr(11)
	if want == "":
		var cf := ConfigFile.new()
		if cf.load(CFG) == OK:
			want = String(cf.get_value("lang", "locale", ""))
	if want == "":
		if OS.has_feature("mobile"):
			want = system_locale()
		else:
			want = "zh_CN"
	_apply(normalize(want))


func system_locale() -> String:
	return normalize(OS.get_locale())


# 把系统给的各种写法（zh-Hans-CN、zh_HK、nn_NO、iw…）归到我们支持的代码，不支持的给英语
func normalize(raw: String) -> String:
	var l := raw.replace("-", "_")
	var lo := l.to_lower()
	if lo.begins_with("zh"):
		if lo.find("hant") >= 0 or lo.ends_with("_tw") or lo.ends_with("_hk") or lo.ends_with("_mo"):
			return "zh_TW"
		return "zh_CN"
	var base := lo.split("_")[0]
	match base:
		"no", "nn", "nb":
			return "nb"
		"iw":
			return "he"
		"in":
			return "id"
	for e in LANGS:
		if String(e[0]) == base:
			return base
	return "en"


func set_locale(code: String) -> void:
	code = normalize(code)
	var cf := ConfigFile.new()
	cf.load(CFG)
	cf.set_value("lang", "locale", code)
	cf.save(CFG)
	if code != locale:
		_apply(code)
		changed.emit()


func is_rtl() -> bool:
	for e in LANGS:
		if String(e[0]) == locale:
			return bool(e[2])
	return false


func native_name(code: String) -> String:
	for e in LANGS:
		if String(e[0]) == code:
			return String(e[1])
	return code


# 自己画的字用这个翻
func t(s: String) -> String:
	return String(TranslationServer.translate(s))


func _apply(code: String) -> void:
	if _tr != null:
		TranslationServer.remove_translation(_tr)
		_tr = null
	locale = code
	var table: Dictionary = {}
	if true:   # 简体中文也读：zh_CN.json 只有改了显示的几条（模式果冻主题新名），其余照原文
		var path := DIR + code + ".json"
		if FileAccess.file_exists(path):
			var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
			if d is Dictionary and d.get("t") is Dictionary:
				table = d["t"]
	if code != "zh_CN" or _rec_path != "" or not table.is_empty():
		_tr = ZtTranslation.new()
		_tr.rec_path = _rec_path
		_tr.setup(_srv_locale(code), table)
		TranslationServer.add_translation(_tr)
	TranslationServer.set_locale(_srv_locale(code))
	ThemeDB.fallback_font = font()


# 阿拉伯语/希伯来语：Godot 4.3 里还没进场景树的控件会按引擎语言判断左右方向，
# 是从右到左就把代码给的坐标整个镜像（界面全是按坐标摆的，会整片错位，进树后也不会改回来）。
# 所以交给引擎的语言代码换成同地区的英语（en_SA / en_IL），译文表照样用阿拉伯语/希伯来语，
# 文字本身仍按内容自动从右往左排；只是界面布局不左右镜像。
func _srv_locale(code: String) -> String:
	if TextServerManager.get_primary_interface().is_locale_right_to_left(code):
		return "en_SA" if code == "ar" else "en_IL"
	return code


func _ff(file: String) -> Font:
	var p := FONT_DIR + file
	if not ResourceLoader.exists(p):
		return null
	return load(p)


func _weight(f: Font, w: int, embolden: float = 0.0) -> Font:
	if f == null:
		return null
	var v := FontVariation.new()
	v.base_font = f
	if w > 0:
		v.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): w}
	if embolden > 0.0:
		v.variation_embolden = embolden
	return v


# 当前语言的美术字：数字和英文尽量统一用 Lilita One，其它文字用这门语言自己的字体，
# 最后退回站酷快乐体和系统字体（只有极少数字会用到）。
func font() -> Font:
	return font_for(locale)


func font_for(loc: String) -> Font:
	if _fonts.has(loc):
		return _fonts[loc]
	# 2026-12-12 果冻改版（协调者替用户定，用户可再改）：拉丁文换 DynaPuff（圆鼓鼓、像果冻的字形，wght 700 最粗），
	# 越南语 Grandstander Black，俄语 M PLUS Rounded 1c Black，日语 Mochiy Pop One；中文仍站酷快乐体但加粗一点更“果断”。
	# 新字体文件缺了就退回原来的 Lilita One / Baloo 2，不会出现方块字。
	var lilita := _ff("LilitaOne-Regular.ttf")
	var puff := _weight(_ff("DynaPuff.ttf"), 700)
	var latin: Font = puff if puff != null else lilita
	var kuaile := _ff("ZCOOLKuaiLe-Regular.ttf")
	var kuaile_b := _weight(kuaile, 0, 0.35)
	var chain: Array = []
	match loc:
		"zh_CN":
			chain = [latin, kuaile_b]
		"zh_TW":
			chain = [latin, _weight(_ff("Huninn-Regular.ttf"), 0, 0.7)]
		"ja":
			chain = [latin, _ff("MochiyPopOne-Regular.ttf"), _ff("MPLUSRounded1c-ExtraBold.ttf")]
		"ko":
			chain = [latin, _ff("Jua-Regular.ttf")]
		"th":
			chain = [latin, _ff("Mitr-SemiBold.ttf")]
		"ru":
			chain = [latin, _ff("MPLUSRounded1c-Black-Cyr.ttf"), _weight(_ff("Rubik.ttf"), 800)]
		"he":
			chain = [latin, _weight(_ff("Rubik.ttf"), 800)]
		"ar":
			chain = [latin, _weight(_ff("BalooBhaijaan2.ttf"), 800)]
		"vi":
			# 越南文的声调字母 DynaPuff 没有，整句用 Grandstander，免得一个词里两种字体
			var gs := _weight(_ff("Grandstander.ttf"), 900)
			chain = [gs if gs != null else _weight(_ff("Baloo2.ttf"), 800)]
		_:
			# 土耳其语的 ğ ş ı İ DynaPuff 都有
			chain = [latin, _weight(_ff("Baloo2.ttf"), 800)]
	# 繁中、日文字体缺的简体字（例如人机玩家的中文名）再用站酷快乐体补
	if loc != "zh_CN":
		chain.append(kuaile_b)
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray(["PingFang SC", "Noto Sans CJK SC", "Microsoft YaHei", "sans-serif"])
	sf.font_weight = 900
	chain.append(sf)
	var clean: Array[Font] = []
	for f in chain:
		if f != null:
			clean.append(f)
	# 第一个字体本身是 FontVariation（带粗细）时直接用它当外层，再包一层会把粗细设置盖掉
	var mix: FontVariation
	if clean[0] is FontVariation:
		mix = (clean[0] as FontVariation).duplicate()
	else:
		mix = FontVariation.new()
		mix.base_font = clean[0]
	var rest: Array[Font] = []
	for i in range(1, clean.size()):
		rest.append(clean[i])
	mix.fallbacks = rest
	_fonts[loc] = mix
	return mix
