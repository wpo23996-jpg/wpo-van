#!/bin/bash
# 在打包机上把 Godot 4.3 的安卓 Gradle 模板装进 res://android/build，并放入分享插件（ZtShareNative）。
# 用法：bash tools/android/gradle_setup.sh <android_source.zip> [加密版 libgodot_android.so 所在目录]
# 第二个参数给了时，把模板里 godot-lib 的引擎换成加密版（arm64 和 x86_64）。只在打包机上改，不提交。
set -e
SRC="$1"; ENC="${2:-}"
rm -rf android && mkdir -p android/build
unzip -q "$SRC" -d android/build
printf '4.3.stable' > android/.build_version
touch android/build/.gdignore
mkdir -p android/build/src/com/wpo/zaotai
cp tools/android/share_plugin/com/wpo/zaotai/ZtShareNative.java android/build/src/com/wpo/zaotai/
python3 - <<'PY'
p = 'android/build/AndroidManifest.xml'
s = open(p, encoding='utf-8').read()
tag = '<meta-data android:name="org.godotengine.plugin.v2.ZtShareNative" android:value="com.wpo.zaotai.ZtShareNative" />'
assert '</application>' in s
if 'ZtShareNative' not in s:
    s = s.replace('</application>', '        ' + tag + '\n    </application>', 1)
open(p, 'w', encoding='utf-8').write(s)
print('manifest: plugin registered')
PY
if [ -n "$ENC" ]; then
  python3 - "$ENC" <<'PY'
import sys, zipfile, glob, os
enc = sys.argv[1]
aars = glob.glob('android/build/libs/release/*.aar')
assert aars, 'no release godot-lib aar'
for aar in aars:
    tmp = aar + '.tmp'
    zin = zipfile.ZipFile(aar); zout = zipfile.ZipFile(tmp, 'w', zipfile.ZIP_DEFLATED)
    done = []
    for info in zin.infolist():
        data = zin.read(info.filename)
        for abi, arch in (('arm64-v8a', 'arm64'), ('x86_64', 'x86_64')):
            if info.filename == 'jni/%s/libgodot_android.so' % abi:
                data = open(os.path.join(enc, 'libgodot_android_%s.so' % arch), 'rb').read(); done.append(abi)
        zi = zipfile.ZipInfo(info.filename, info.date_time); zi.compress_type = info.compress_type; zi.external_attr = info.external_attr
        zout.writestr(zi, data)
    zout.close(); os.replace(tmp, aar)
    print(aar, 'engine replaced:', done)
    assert len(done) == 2
PY
fi
ls android/build | head -30
