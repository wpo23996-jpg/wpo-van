#!/usr/bin/env python3
"""在导出后的资源包（未加密的 .pck）里核对：脚本和场景里写到的资源路径是不是都真的进了包。

用法：python3 tools/ios/check_refs.py <工程目录> <未加密的 .pck>
- 读 pck 目录（Godot 4 格式 2）得到包里所有文件。
- 扫 scripts/ 和根目录、assets/ 下的 .gd/.tscn/.tres/.json，收集
  1) 完整的 "res://..." 字符串；
  2) 以图片/模型/音频/字体结尾的相对路径字符串（如 A + "ui/opt_up.png"），只要包里有任何文件以它结尾就算在。
- 工程里本来就没有的文件不算缺（那是代码里的可选素材，有就用、没有就回退）。
- 资源在包里可能是原路径、原路径.import（导入后的贴图/模型）或 .remap。
输出缺的清单，有缺返回 1。
"""
import os
import re
import struct
import sys

EXT = (".png", ".jpg", ".jpeg", ".webp", ".glb", ".gltf", ".ogg", ".wav", ".mp3", ".ttf", ".otf", ".tscn", ".tres", ".json", ".gdshader", ".svg", ".dat")


def pck_files(path):
    f = open(path, "rb")
    if f.read(4) != b"GDPC":
        raise SystemExit("不是 pck 文件")
    ver, _ma, _mi, _pa = struct.unpack("<4I", f.read(16))
    flags = 0
    if ver >= 2:
        flags, _base = struct.unpack("<IQ", f.read(12))
    if flags & 1:
        raise SystemExit("资源包目录是加密的，请对未加密包运行")
    f.read(16 * 4)
    n = struct.unpack("<I", f.read(4))[0]
    out = set()
    for _ in range(n):
        ln = struct.unpack("<I", f.read(4))[0]
        p = f.read(ln).rstrip(b"\0").decode("utf-8")
        f.read(8 + 8 + 16 + (4 if ver >= 2 else 0))
        out.add(p)
    return out


def main():
    root, pck = sys.argv[1], sys.argv[2]
    files = pck_files(pck)
    norm = set()
    for p in files:
        q = p[6:] if p.startswith("res://") else p
        for suf in (".import", ".remap"):
            if q.endswith(suf):
                q = q[: -len(suf)]
        norm.add(q)
    full_re = re.compile(r'"res://([^"\n]+)"')
    rel_re = re.compile(r'"([A-Za-z0-9_\-./]+(?:' + "|".join(re.escape(e) for e in EXT) + r'))"')
    missing = {}
    checked = 0
    scan_dirs = ["scripts", "assets", "."]
    seen_files = set()
    for d in scan_dirs:
        top = os.path.join(root, d)
        for dp, dns, fns in os.walk(top):
            rel_dp = os.path.relpath(dp, root)
            if d == "." and rel_dp != ".":
                dns[:] = []
                continue
            dns[:] = [x for x in dns if not x.startswith(".")]
            for fn in fns:
                if not fn.endswith((".gd", ".tscn", ".tres", ".json")):
                    continue
                src = os.path.normpath(os.path.join(rel_dp, fn))
                if src in seen_files:
                    continue
                seen_files.add(src)
                if src not in norm and src + ".import" not in norm:
                    continue   # 这个文件自己不进包（被排除的工具/预览），它引用的东西不算
                txt = open(os.path.join(root, src), encoding="utf-8", errors="ignore").read()
                for m in full_re.finditer(txt):
                    p = m.group(1).split("::")[0]
                    if any(c in p for c in "%{}*") or p.endswith("/"):
                        continue
                    if not os.path.exists(os.path.join(root, p)):
                        continue
                    checked += 1
                    if p not in norm:
                        missing.setdefault(p, set()).add(src)
                for m in rel_re.finditer(txt):
                    p = m.group(1)
                    if p.startswith("res://") or "/" not in p:
                        continue
                    # 工程里得有以它结尾的文件，才算代码真要用
                    cands = [x for x in project_files(root) if x.endswith("/" + p) or x == p]
                    if not cands:
                        continue
                    checked += 1
                    if not any(x.endswith("/" + p) or x == p for x in norm):
                        missing.setdefault(p + "（相对路径，工程里有：" + cands[0] + "）", set()).add(src)
    print("包里文件 %d 个；核对引用 %d 处；缺 %d 个" % (len(files), checked, len(missing)))
    for p, srcs in sorted(missing.items()):
        print("缺:", p, " <- ", ", ".join(sorted(srcs))[:200])
    return 1 if missing else 0


_PF = None


def project_files(root):
    global _PF
    if _PF is None:
        _PF = []
        for dp, dns, fns in os.walk(root):
            dns[:] = [x for x in dns if not x.startswith(".")]
            for fn in fns:
                if fn.endswith(EXT):
                    _PF.append(os.path.relpath(os.path.join(dp, fn), root))
    return _PF


if __name__ == "__main__":
    sys.exit(main())
