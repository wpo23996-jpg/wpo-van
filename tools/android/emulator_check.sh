#!/bin/bash
# 在安卓模拟器里装上测试包、启动、隔一段时间截图、在屏幕上点几下，并保存日志。
# 用法：bash tools/android/emulator_check.sh <apk> <输出目录>
APK="$1"; OUT="$2"; EXTRA="${3:-0}"; PKG=com.wpo.zaotaibrawl
mkdir -p "$OUT"
adb wait-for-device
adb shell getprop ro.build.version.release > "$OUT/android_version.txt"
adb shell wm size > "$OUT/screen.txt"
adb install --no-incremental -r "$APK" > "$OUT/install.txt" 2>&1; cat "$OUT/install.txt"
sleep 20  # 等安装在后台收尾，没装完就启动会被系统关掉
sleep 20  # 等安装后台收尾（大包流式安装没装完就启动，会被系统关掉重开）
adb shell settings put secure immersive_mode_confirmations confirmed
adb logcat -c
adb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 > /dev/null 2>&1
shot() { adb exec-out screencap -p > "$OUT/$1.png"; echo "shot $1 $(stat -c %s "$OUT/$1.png")"; }
# 模拟器是软件渲染，很慢：开机画面和加载要一两分钟
for t in 010 030 060 090 120 150 180; do
  sleep_for=$(( 10#$t - ${last:-0} )); last=$(( 10#$t )); sleep $sleep_for; shot "t${t}s"
done
# 加密版读包要解密，模拟器上更慢：再多等一会儿
if [ "$EXTRA" -gt 0 ]; then sleep "$EXTRA"; shot "t_extra"; fi
adb shell dumpsys window | grep -E "mCurrentRotation|mDisplayCutout|cutout" | head -5 > "$OUT/window.txt"
# 点屏幕几个位置（横屏坐标），每次之后截图
adb shell wm size | tail -1
for p in "1700 900" "1200 540" "2200 950" "300 120"; do
  adb shell input tap $p; sleep 12; shot "tap_${p/ /_}"
done
adb shell pidof $PKG > "$OUT/pid.txt" || echo "app not running" > "$OUT/pid.txt"
adb logcat -d -v time > "$OUT/logcat_all.txt"
grep -E "ZtShareNative|godot|Godot|AndroidRuntime|FATAL|vulkan|Vulkan|SCRIPT ERROR|ERROR" "$OUT/logcat_all.txt" | head -400 > "$OUT/logcat_godot.txt"
exit 0
