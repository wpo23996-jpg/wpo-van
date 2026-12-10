class_name ZtShare
extends RefCounted
# 分享游戏：有系统分享面板插件就弹系统面板，没有就把分享文字复制到剪贴板。
# Godot 4.3 本身没有“系统分享”接口：iOS 要一个原生插件（单例名 ZtShareNative，方法 share(text)），
# 插件由出包那边加；在那之前走剪贴板。点了就算分享（不检查是否真发出去，苹果审核规定不能强制分享）。

const NATIVE: String = "ZtShareNative"


static func text_for(tag: String) -> String:
	var t: String = "我在玩《灶台乱斗》，一起来灶台大乱斗！"
	if tag != "":
		t += "进游戏在「捏角色 → 精选套装」填我的邀请码 #%s，打完第一局我们俩都送星际英雄套装。" % tag
	return t


# 返回 "sheet"（弹了系统分享面板）或 "copied"（复制到剪贴板）
static func share(text: String) -> String:
	if Engine.has_singleton(NATIVE):
		Engine.get_singleton(NATIVE).call("share", text)
		return "sheet"
	DisplayServer.clipboard_set(text)
	return "copied"
