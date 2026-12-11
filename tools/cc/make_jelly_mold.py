# 生成捏角色用的果冻模具头（临时：等用户用 Gemini+TRELLIS 出正式果冻头后替换）
# 形状照果冻模具：8 道圆棱、底边微微外翻、顶部圆鼓；平滑着色，颜色由 cc_jelly_head.gdshader 上。
#   /tmp/bvenv/bin/python -I tools/cc/make_jelly_mold.py out.glb
import bpy, bmesh, math, sys
out = sys.argv[-1]
bpy.ops.wm.read_factory_settings(use_empty=True)
A, V = 64, 40          # 一圈 64 段，竖着 40 段
H = 1.0
def radius(t):         # t: 0 底 -> 1 顶
    r = 0.50 - 0.10 * t            # 往上略收
    r += 0.035 * math.exp(-((t - 0.04) / 0.05) ** 2)   # 底边一圈外翻
    if t > 0.78:                    # 顶部圆鼓收口
        k = (t - 0.78) / 0.22
        r *= math.sqrt(max(0.0, 1.0 - k ** 2.2))
    return r
bm = bmesh.new()
rings = []
for j in range(V + 1):
    t = j / V
    y = H * t
    ring = []
    for i in range(A):
        a = 2 * math.pi * i / A
        flute = 1.0 + 0.075 * math.cos(8 * a) * (1.0 - max(0.0, t - 0.7) / 0.3 if t > 0.7 else 1.0)
        r = radius(t) * flute
        ring.append(bm.verts.new((r * math.cos(a), r * math.sin(a), y)))
    rings.append(ring)
for j in range(V):
    for i in range(A):
        a, b = rings[j][i], rings[j][(i + 1) % A]
        c, d = rings[j + 1][(i + 1) % A], rings[j + 1][i]
        bm.faces.new((a, b, c, d))
# 顶点封口、底面封口
top = bm.verts.new((0, 0, H))
for i in range(A):
    bm.faces.new((rings[V][i], rings[V][(i + 1) % A], top))
bot = bm.verts.new((0, 0, 0))
for i in range(A):
    bm.faces.new((rings[0][(i + 1) % A], rings[0][i], bot))
bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
me = bpy.data.meshes.new("JellyMold")
bm.to_mesh(me)
for p in me.polygons:
    p.use_smooth = True
ob = bpy.data.objects.new("JellyMold", me)
bpy.context.scene.collection.objects.link(ob)

bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', export_yup=True)
print("ok", out)
