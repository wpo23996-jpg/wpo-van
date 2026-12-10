# 在 Linux 上编译带加密密钥的 iOS 引擎（苹果打包机排不到时用）

2026-12-11 实测可用（Godot 4.3-stable 源码 + clang 18 + theos/sdks 的 iPhoneOS16.5.sdk，-j3 约 20 分钟）。

1. 工具链包装：/tmp/iostc/usr/bin/arm64-apple-ios-clang(++)，内容是 `clang(++) -target arm64-apple-ios12.0`，
   并且**去掉 -fmodules/-fcxx-modules**（Linux clang 读不了 SDK 的模块），clang++ 另加
   `-nostdinc++ -isystem <SDK>/usr/include/c++/v1`，对 .mm 文件加 `-include GameController/GameController.h`
   （不用模块时 GameController 的泛型参数 Key 和 Godot 的 Key 枚举撞名）。ar/ranlib 链到 llvm-ar/llvm-ranlib。
2. `OSXCROSS_IOS=1 SCRIPT_AES256_ENCRYPTION_KEY=<64位十六进制> scons platform=ios target=template_release arch=arm64
   ios_simulator=no production=yes lto=none IOS_TOOLCHAIN_PATH=/tmp/iostc IOS_SDK_PATH=<SDK> ios_triple=arm64-apple-ios- -j3`
3. 最后一步合库要 libtool，Linux 没有：用 llvm-ar 的 MRI 脚本把日志里 combine_libs 列的 53 个 .a 合成
   bin/libgodot.ios.template_release.arm64.a。
4. 导出加密包：预设 encrypt_pck/encrypt_directory=true、encryption_include_filters="*"，
   导出时环境变量 GODOT_SCRIPT_ENCRYPTION_KEY=同一密钥。tools/ios/check_pck.py 应显示 ENCRYPTED。
5. `tools/ios/linux_ipa.sh <导出目录> <SDK> <输出.ipa> <版本号> bin/libgodot.ios.template_release.arm64.a`
   （不用模块就没有自动链接，脚本里手动列了系统框架）。
