#!/usr/bin/env python3
"""检查导出的 .pck：大小、目录是否加密、里面还能不能直接搜到明文文件名和图片/声音文件头。
用法：python3 tools/ios/check_pck.py build/ios/zaotai.pck"""
import os, struct, sys
p = sys.argv[1]
size = os.path.getsize(p)
with open(p, 'rb') as f:
    head = f.read(24)
    assert head[:4] == b'GDPC', 'not a Godot pack'
    ver, ma, mi, pa, flags = struct.unpack('<5I', head[4:24])
    enc_dir = bool(flags & 1)
    f.seek(0)
    hits = {b'res://': 0, b'RIFF': 0, b'\x89PNG': 0, b'GST2': 0, b'RSRC': 0, b'GDSC': 0}
    tail = b''
    while True:
        blk = f.read(8 << 20)
        if not blk:
            break
        data = tail + blk
        for k in hits:
            hits[k] += data.count(k)
        tail = blk[-8:]
print('pck size MB: %.1f' % (size / 1e6))
print('pack format %d, engine %d.%d.%d' % (ver, ma, mi, pa))
print('directory encrypted: %s' % ('yes' if enc_dir else 'NO'))
print('plain markers found (file paths / webp / png / textures / resources / scripts): %s' % ', '.join('%s=%d' % (k.decode('latin1').strip('\x89'), v) for k, v in hits.items()))
plain = hits[b'res://'] + hits[b'GST2'] + hits[b'RSRC'] + hits[b'GDSC']
print('verdict: %s' % ('ENCRYPTED (no readable file names or resource headers)' if enc_dir and plain < 5 else 'NOT encrypted - assets can be unpacked with common tools'))
