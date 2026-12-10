extends RefCounted
# 昵称检查（手机先拦一遍，排位中心和对战服再各查一遍，以服务器为准）。
# 词库 scripts/pvp/name_block.dat 由 tools/rank/build_name_filter.py 生成（来源和授权写在那个脚本里），不是明文。
# 排位中心另外读 <rank-dir>/learned_block.txt：被 5 个不同玩家举报的昵称会自动加进去（同名以后也起不了）。
#
# 检查方法（照常见手游的做法）：
#   1. 长度 2~16 个字，不能有看不见的控制字符、换行
#   2. 归一化：全角转半角、大写转小写、0/1/3/4/5/7/8/@/$ 当成 o/i/e/a/s/t/b/a/s、去掉空格符号表情
#      （“f.u.c.k”“Ｆ ｕ ｃ ｋ”“fvck”这类拆字会被还原；拼音谐音、形近字、故意错别字拦不住，要靠举报和补词库）
#   3. 中日韩泰等不用空格的文字、以及 5 个字母以上的词：归一化后整串里出现就拦
#      4 个字母以内的短词：只在某个单词或整个名字正好等于它时才拦（免得 class 里的 ass、grape 里的 rape、Hello 里的 hell 被误伤）

const DAT: String = "res://scripts/pvp/name_block.dat"
const KEY: String = "zt-name-filter"
const LEET: Dictionary = {"0": "o", "1": "i", "3": "e", "4": "a", "5": "s", "7": "t", "8": "b", "@": "a", "$": "s", "!": "i"}
const MIN_LEN: int = 2
const MAX_LEN: int = 16

static var long_words: PackedStringArray = PackedStringArray()   # 整串里找
static var short_words: Dictionary = {}                          # 整词比较
static var loaded: bool = false


static func load_list(path: String = DAT, extra: PackedStringArray = PackedStringArray()) -> int:
	long_words = PackedStringArray()
	short_words = {}
	var words: PackedStringArray = PackedStringArray()
	var p: String = path
	if not FileAccess.file_exists(p) and FileAccess.file_exists(OS.get_executable_path().get_base_dir() + "/name_block.dat"):
		p = OS.get_executable_path().get_base_dir() + "/name_block.dat"
	if FileAccess.file_exists(p):
		var raw: PackedByteArray = FileAccess.get_file_as_bytes(p)
		var packed: bool = raw.size() > 4 and raw.slice(0, 4).get_string_from_ascii() == "ZTN1"   # 新格式：压缩过的二进制（2026-12-11）
		raw = raw.slice(4) if packed else Marshalls.base64_to_raw(raw.get_string_from_utf8().strip_edges())
		var k: PackedByteArray = KEY.to_utf8_buffer()
		for i in raw.size():
			raw[i] = raw[i] ^ k[i % k.size()]
		if packed:
			raw = raw.decompress_dynamic(8 << 20, FileAccess.COMPRESSION_DEFLATE)
		words = raw.get_string_from_utf8().split("\n", false)
	for w in extra:
		var n: String = norm(w)
		if n.length() >= 2:
			words.append(n)
	for w in words:
		if _spaced_script(w) or w.length() >= 5:
			long_words.append(w)
		else:
			short_words[w] = true
	loaded = true
	return words.size()


# 手机上查完就放掉（词库 6 万多词，常驻内存不划算；服务器一直留着）
static func unload() -> void:
	long_words = PackedStringArray()
	short_words = {}
	loaded = false


# 不用空格分词的文字：中日韩、泰、老挝、缅甸、高棉等
static func _spaced_script(w: String) -> bool:
	for i in w.length():
		var c: int = w.unicode_at(i)
		if c >= 0x2E80 or (c >= 0x0E00 and c <= 0x0EFF) or (c >= 0x1000 and c <= 0x109F) or (c >= 0x1780 and c <= 0x17FF):
			return true
	return false


static func _keep(c: int) -> bool:
	if c >= 0x61 and c <= 0x7A:
		return true
	if c < 0x80:
		return false
	if (c >= 0x2000 and c <= 0x206F) or (c >= 0x3000 and c <= 0x303F) or (c >= 0xFE30 and c <= 0xFE4F) or (c >= 0x2500 and c <= 0x27BF) or c >= 0x1F000 or c == 0xB7 or c == 0xD7:
		return false
	if (c >= 0xFE00 and c <= 0xFE0F) or c == 0x200D:
		return false
	return true


static func _halfwidth(s: String) -> String:
	var out: String = ""
	for i in s.length():
		var c: int = s.unicode_at(i)
		if c >= 0xFF01 and c <= 0xFF5E:
			c -= 0xFEE0
		elif c == 0x3000:
			c = 0x20
		out += char(c)
	return out


static func norm(s: String) -> String:
	var t: String = _halfwidth(s).to_lower()
	var out: String = ""
	for i in t.length():
		var ch: String = t[i]
		ch = String(LEET.get(ch, ch))
		if _keep(ch.unicode_at(0)):
			out += ch
	return out


static func _tokens(s: String) -> PackedStringArray:
	var t: String = _halfwidth(s).to_lower()
	var out: PackedStringArray = PackedStringArray()
	var cur: String = ""
	for i in t.length():
		var ch: String = String(LEET.get(t[i], t[i]))
		if _keep(ch.unicode_at(0)):
			# 拉丁字母和中日韩等文字交界处也断开（“SB玩家”要拆出 sb）
			if cur != "" and _spaced_script(cur.right(1)) != _spaced_script(ch):
				out.append(cur)
				cur = ""
			cur += ch
		elif cur != "":
			out.append(cur)
			cur = ""
	if cur != "":
		out.append(cur)
	return out


# 返回 "" 表示可以用；否则是原因：short / long / chars / bad
static func check(name_: String) -> String:
	if not loaded:
		load_list()
	var s: String = name_.strip_edges()
	if s.length() < MIN_LEN:
		return "short"
	if s.length() > MAX_LEN:
		return "long"
	for i in s.length():
		var c: int = s.unicode_at(i)
		if c < 32 or c == 127 or (c >= 0x200B and c <= 0x200F) or (c >= 0x202A and c <= 0x202E) or (c >= 0x2060 and c <= 0x206F) or c == 0xFEFF:
			return "chars"
	var n: String = norm(s)
	if n.length() < 1:
		return "chars"   # 全是符号、表情或数字
	for w in long_words:
		if n.contains(w):
			return "bad"
	if short_words.has(n):
		return "bad"
	for tk in _tokens(s):
		if short_words.has(tk):
			return "bad"
	return ""


static func reason_text(r: String) -> String:
	match r:
		"short":
			return "昵称至少 2 个字"
		"long":
			return "昵称最多 16 个字"
		"chars":
			return "昵称里有不能用的字符"
		"bad":
			return "昵称含有不文明或敏感的内容，换一个吧"
		"taken":
			return "这个昵称刚被举报封掉了，换一个吧"
		"wait":
			return "改得太频繁了，过一会儿再改"
	return "这个昵称不能用"
