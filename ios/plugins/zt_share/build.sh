#!/bin/bash
# 编译 ZtShare iOS 插件静态库 zt_share.a（Godot 4.3-stable、template_release 的编译开关，和官方模板/自编加密模板都能链接）
# 用法：ios/plugins/zt_share/build.sh <godot 4.3-stable 源码目录(已 scons 编过一次，有生成的头文件)> <iPhoneOS.sdk>
set -euo pipefail
D=$(cd "$(dirname "$0")" && pwd); GS="$1"; SDK="$2"; W=$(mktemp -d)
clang++ -target arm64-apple-ios14.0 -isysroot "$SDK" -nostdinc++ -isystem "$SDK/usr/include/c++/v1" \
  -std=gnu++17 -O2 -fobjc-arc -fno-exceptions -include GameController/GameController.h \
  -DIOS_ENABLED -DUNIX_ENABLED -DCOREAUDIO_ENABLED -DVULKAN_ENABLED -DRD_ENABLED -DGLES3_ENABLED -DGLES_SILENCE_DEPRECATION -DNDEBUG -DTHREADS_ENABLED -DMINIZIP_ENABLED -DBROTLI_ENABLED \
  -I"$GS" -I"$GS/platform/ios" -c "$D/src/zt_share.mm" -o "$W/zt_share.o"
rm -f "$D/zt_share.a"; llvm-ar rcs "$D/zt_share.a" "$W/zt_share.o"
echo "OK $D/zt_share.a"
