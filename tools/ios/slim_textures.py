#!/usr/bin/env python3
"""出 iOS 包前给大贴图换成高质量有损 WebP（只在打包机上改 .import，仓库里不提交改动）。

规则：
- 只动现在是“无损”(compress/mode=0) 的贴图；显存压缩、法线贴图、已经是有损的都不动。
- 只动长边 >= MIN_SIDE 的大图；小图标保持无损（小图边缘锐利，省不了多少空间）。
- 质量 0.95：实测大图 PSNR 约 41~45 dB，肉眼看不出差别；体积约为无损的 1/4。
- 手机显存里的贴图和原来一样（都解成原尺寸 RGBA），只是安装包里存得更小。
用法：python3 tools/ios/slim_textures.py <项目根目录> [--quality=0.95] [--min-side=1024] [--dry-run]
"""
import os, re, struct, sys

def image_size(path):
    with open(path, 'rb') as f:
        head = f.read(32)
        if head[:8] == b'\x89PNG\r\n\x1a\n':
            return struct.unpack('>II', head[16:24])
        if head[:4] == b'RIFF' and head[8:12] == b'WEBP':
            f.seek(0); data = f.read(64)
            if data[12:16] == b'VP8X':
                w = 1 + int.from_bytes(data[24:27], 'little'); h = 1 + int.from_bytes(data[27:30], 'little'); return w, h
            if data[12:16] == b'VP8 ':
                w, h = struct.unpack('<HH', data[26:30]); return w & 0x3fff, h & 0x3fff
            if data[12:16] == b'VP8L':
                b = data[21:25]; v = int.from_bytes(b, 'little'); return (v & 0x3fff) + 1, ((v >> 14) & 0x3fff) + 1
            return None
        if head[:2] == b'\xff\xd8':
            f.seek(2)
            while True:
                m = f.read(2)
                if len(m) < 2 or m[0] != 0xFF:
                    return None
                while m[1] == 0xFF:
                    m = m[:1] + f.read(1)
                if m[1] in (0xC0, 0xC1, 0xC2):
                    f.read(3); h, w = struct.unpack('>HH', f.read(4)); return w, h
                ln = struct.unpack('>H', f.read(2))[0]; f.seek(ln - 2, 1)
    return None

def main():
    root = sys.argv[1]
    q = 0.95; min_side = 1024; dry = False
    for a in sys.argv[2:]:
        if a.startswith('--quality='): q = float(a.split('=')[1])
        elif a.startswith('--min-side='): min_side = int(a.split('=')[1])
        elif a == '--dry-run': dry = True
    changed = 0; total = 0
    for d, dirs, files in os.walk(root):
        dirs[:] = [x for x in dirs if x not in ('.godot', '.git', 'tools', 'preview')]
        for fn in files:
            if not fn.endswith('.import'):
                continue
            src = os.path.join(d, fn[:-7])
            if not src.lower().endswith(('.png', '.jpg', '.jpeg', '.webp')) or not os.path.exists(src):
                continue
            p = os.path.join(d, fn)
            t = open(p, encoding='utf-8').read()
            if 'importer="texture"' not in t or not re.search(r'^compress/mode=0$', t, re.M):
                continue
            if re.search(r'^compress/normal_map=1$', t, re.M) or 'normal' in fn.lower():
                continue
            total += 1
            sz = image_size(src)
            if not sz or max(sz) < min_side:
                continue
            t2 = re.sub(r'^compress/mode=0$', 'compress/mode=1', t, flags=re.M)
            t2 = re.sub(r'^compress/lossy_quality=.*$', 'compress/lossy_quality=%s' % q, t2, flags=re.M)
            if 'compress/lossy_quality=' not in t2:
                t2 = t2.replace('compress/mode=1', 'compress/mode=1\ncompress/lossy_quality=%s' % q)
            changed += 1
            if not dry:
                open(p, 'w', encoding='utf-8').write(t2)
    print('slim_textures: %d of %d lossless textures switched to lossy WebP q=%s (min side %d)%s' % (changed, total, q, min_side, ' [dry run]' if dry else ''))

main()
