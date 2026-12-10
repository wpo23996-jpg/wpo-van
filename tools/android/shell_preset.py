#!/usr/bin/env python3
"""把 Android 预设改成“加密版外壳”：安装包里只放加密资源包 zt.cfb（.cfb 结尾的文件安卓导出不压缩，能直接随机读），
引擎换成用同一把密钥编译的版本，启动参数 --main-pack res://zt.cfb。只在打包机上改，不提交。
用法：python3 tools/android/shell_preset.py export_presets.cfg <加密版模板 apk>"""
import re, sys
p, tpl = sys.argv[1], sys.argv[2]
s = open(p, encoding='utf-8').read()
a = s.index('[preset.1]'); b = s.find('[preset.2]'); b = len(s) if b < 0 else b
sec = s[a:b]
def put(sec, key, val):
    pat = re.compile(r'^' + re.escape(key) + r'=.*$', re.M)
    assert pat.search(sec), key
    return pat.sub(lambda m: key + '=' + val, sec, count=1)
sec = put(sec, 'export_filter', '"resources"')
sec = put(sec, 'include_filter', '"zt.cfb"')
sec = put(sec, 'exclude_filter', '""')
sec = put(sec, 'encrypt_pck', 'false')
sec = put(sec, 'encrypt_directory', 'false')
sec = put(sec, 'custom_template/release', '"%s"' % tpl)
sec = put(sec, 'command_line/extra_args', '"--main-pack res://zt.cfb"')
if 'export_files=' not in sec:
    sec = sec.replace('export_filter="resources"', 'export_filter="resources"\nexport_files=PackedStringArray()', 1)
s = s[:a] + sec + s[b:]
open(p, 'w', encoding='utf-8').write(s)
print(sec[:900])
