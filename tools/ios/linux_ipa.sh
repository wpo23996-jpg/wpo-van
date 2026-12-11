#!/bin/bash
# 苹果打包机排不到时的备用路线：在 Linux 上把 Godot 导出的 Xcode 工程直接链接成未签名 IPA（不用 Xcode）。
# 用法：tools/ios/linux_ipa.sh <导出目录(含 zaotai.xcodeproj)> <iPhoneOS.sdk> <输出.ipa> <内部版本号> [自己编译的 libgodot.a]
# 第 5 个参数：加密包要用带同一密钥编译的引擎库（见 tools/ios/linux_template.md 的做法）。
# 需要 clang/lld 18+（ld64.lld）。SDK 可用 theos/sdks 的 iPhoneOS16.5.sdk。
# 和 Xcode 出的包的区别：没有编译好的启动 storyboard（用 UILaunchScreen 黑底代替，随后就是游戏自己的开机图），
# 图标用 CFBundleIconFiles 方式放 PNG（没有 Assets.car）。最低系统 iOS 14。
set -euo pipefail
X="$1"; SDK="$2"; OUT="$3"; BUILD="${4:-1}"
NAME=zaotai
LIB="${5:-$X/$NAME.xcframework/ios-arm64/libgodot.a}"
T=arm64-apple-ios14.0
W=$(mktemp -d)
cat > "$W/shim.c" <<'C'
// Xcode 的编译器运行库里的版本检查函数（Linux 上的 clang 没带 iOS 版运行库），用 NSProcessInfo 实现
#include <objc/runtime.h>
#include <objc/message.h>
typedef struct { long major, minor, patch; } OSVer;
int32_t __isPlatformVersionAtLeast(uint32_t platform, uint32_t major, uint32_t minor, uint32_t sub) {
    id pi = ((id(*)(Class, SEL))objc_msgSend)(objc_getClass("NSProcessInfo"), sel_registerName("processInfo"));
    OSVer v = {(long)major, (long)minor, (long)sub};
    return ((BOOL(*)(id, SEL, OSVer))objc_msgSend)(pi, sel_registerName("isOperatingSystemAtLeastVersion:"), v) ? 1 : 0;
}
int32_t __isOSVersionAtLeast(int32_t major, int32_t minor, int32_t sub) {
    return __isPlatformVersionAtLeast(2, major, minor, sub);
}
C
clang++ -target $T -isysroot "$SDK" -O2 -c "$X/$NAME/dummy.cpp" -o "$W/dummy.o"
clang -target $T -isysroot "$SDK" -O2 -c "$W/shim.c" -o "$W/shim.o"
APP="$W/Payload/$NAME.app"
mkdir -p "$APP"
# 导出时启用的原生插件（ios/plugins/*/*.gdip，如系统分享 ZtShare）：Godot 把 .a 拷到 $NAME/ios/plugins/ 下，dummy.cpp 里调它的初始化函数
PLUG=()
while IFS= read -r f; do PLUG+=("$f"); done < <(find "$X/$NAME" -path "*/ios/plugins/*" -name "*.a" 2>/dev/null | sort)
clang++ -target $T -isysroot "$SDK" -fuse-ld=lld -o "$APP/$NAME" "$W/dummy.o" "$W/shim.o" \
  ${PLUG[@]+"${PLUG[@]}"} "$LIB" "$X/MoltenVK.xcframework/ios-arm64/libMoltenVK.a" \
  -lc++ -lz -lobjc \
  -framework UIKit -framework CoreText -framework QuartzCore -framework OpenGLES -framework Metal \
  -framework IOSurface -framework Foundation -framework CoreFoundation -framework CoreGraphics \
  -framework GameController -framework AVFoundation -framework AudioToolbox -framework CoreMotion \
  -framework CoreAudio -framework CoreVideo -framework CoreMedia -weak_framework CoreHaptics -Wl,-dead_strip -Wl,-x 2>&1 | grep -v "warning" || true
test -s "$APP/$NAME"
cp "$X/$NAME.pck" "$APP/"
cp "$X/PrivacyInfo.xcprivacy" "$APP/" 2>/dev/null || true
mkdir -p "$APP/en.lproj" && cp "$X/$NAME/en.lproj/InfoPlist.strings" "$APP/en.lproj/"
# 桌面图标下的名字：默认 Jelly Rumble（en.lproj 由 Godot 按 config/name 生成），中文系统显示中文名
for L in "zh-Hans:果冻大乱斗" "zh-Hant:果凍大亂鬥"; do
  mkdir -p "$APP/${L%%:*}.lproj"
  printf '/* Localized versions of Info.plist keys */\n\nCFBundleDisplayName = "%s";\n' "${L#*:}" > "$APP/${L%%:*}.lproj/InfoPlist.strings"
done
printf 'APPL????' > "$APP/PkgInfo"
IC="$X/$NAME/Images.xcassets/AppIcon.appiconset"
cp "$IC/Icon-120.png" "$APP/AppIcon60x60@2x.png"
cp "$IC/Icon-180.png" "$APP/AppIcon60x60@3x.png"
cp "$IC/Icon-152.png" "$APP/AppIcon76x76@2x~ipad.png"
cp "$IC/Icon-167.png" "$APP/AppIcon83.5x83.5@2x~ipad.png"
# Info.plist：照导出的模板填变量，启动 storyboard 换成 UILaunchScreen
P="$APP/Info.plist"
sed -e "s/\$(INFOPLIST_KEY_CFBundleDisplayName)/Jelly Rumble/" -e "s/\$(EXECUTABLE_NAME)/$NAME/" \
    -e "s/\$(PRODUCT_BUNDLE_IDENTIFIER)/com.wpo.zaotaibrawl/" -e "s/\$(PRODUCT_NAME)/$NAME/" \
    -e "s/\$(MARKETING_VERSION)/1.0/" -e "s/\$(CURRENT_PROJECT_VERSION)/$BUILD/" "$X/$NAME/$NAME-Info.plist" > "$P"
python3 - "$P" <<'PY'
import plistlib, sys, re
p = sys.argv[1]
raw = open(p, 'rb').read()
d = plistlib.loads(raw)
d.pop('UILaunchStoryboardName', None)
d['UILaunchScreen'] = {}
d['UIUserInterfaceStyle'] = 'Dark'
d['CFBundleIcons'] = {'CFBundlePrimaryIcon': {'CFBundleIconFiles': ['AppIcon60x60']}}
d['CFBundleIcons~ipad'] = {'CFBundlePrimaryIcon': {'CFBundleIconFiles': ['AppIcon60x60', 'AppIcon76x76', 'AppIcon83.5x83.5']}}
d['MinimumOSVersion'] = '14.0'
d['UIDeviceFamily'] = [1, 2]
d['CFBundleSupportedPlatforms'] = ['iPhoneOS']
d['DTPlatformName'] = 'iphoneos'
d['DTSDKName'] = 'iphoneos16.5'
d['DTPlatformVersion'] = '16.5'
d['UIRequiredDeviceCapabilities'] = ['arm64', 'metal']
# 画质设置里的 120 帧：ProMotion iPhone 要这个键才允许超过 60 帧（scripts/zt_gfx.gd）
d['CADisableMinimumFrameDurationOnPhone'] = True
for k in ('NSCameraUsageDescription', 'NSPhotoLibraryUsageDescription', 'NSMicrophoneUsageDescription'):
    if not d.get(k):
        d.pop(k, None)
open(p, 'wb').write(plistlib.dumps(d, fmt=plistlib.FMT_BINARY))
PY
(cd "$W" && rm -f "$OUT" && zip -qr -X "$OUT" Payload)
echo "IPA: $OUT  ($(du -h "$OUT" | cut -f1))"
rm -rf "$W"
