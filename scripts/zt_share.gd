class_name ZtShare
extends RefCounted
# 分享游戏：有系统分享面板插件就弹系统面板，没有就把分享文字复制到剪贴板。
# Godot 4.3 本身没有“系统分享”接口：iOS 要一个原生插件（单例名 ZtShareNative，方法 share(text)），
# 插件由出包那边加；在那之前走剪贴板。点了就算分享（不检查是否真发出去，苹果审核规定不能强制分享）。

const NATIVE: String = "ZtShareNative"


static func text_for(tag: String) -> String:
	# 分享文字不是界面控件，不会自动翻译，要手动按当前语言翻（这里不用 ZtLang：--script 工具里自动加载名字编译时还不存在）
	var t: String = String(TranslationServer.translate("我在玩《果冻大乱斗》，快来一起乱斗！"))
	if tag != "":
		t += ("" if TranslationServer.get_locale().substr(0, 2) in ["zh", "ja", "th"] else " ") + String(TranslationServer.translate("进游戏在「捏角色 → 精选套装」填我的邀请码 #%s，打完第一局我们俩都送星际英雄套装。" % tag))
	return t


# 返回 "sheet"（弹了系统分享面板）或 "copied"（复制到剪贴板）
static func share(text: String) -> String:
	if Engine.has_singleton(NATIVE):
		Engine.get_singleton(NATIVE).call("share", text)
		return "sheet"
	DisplayServer.clipboard_set(text)
	return "copied"
