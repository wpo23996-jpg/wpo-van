# 把 TRELLIS 出的静态模型规范化：脚底贴地（y=0）、水平居中、身高缩放到 1.0，面朝 +Z 不变
import bpy, sys
from mathutils import Vector
SRC, OUT = sys.argv[-2], sys.argv[-1]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=SRC)
ms = [o for o in bpy.data.objects if o.type == 'MESH']
for o in ms:
    mw = o.matrix_world.copy(); o.parent = None; o.matrix_world = mw
for x in list(bpy.data.objects):
    if x not in ms: bpy.data.objects.remove(x)
bpy.ops.object.select_all(action='DESELECT')
for o in ms: o.select_set(True)
bpy.context.view_layer.objects.active = ms[0]
if len(ms) > 1: bpy.ops.object.join()
o = bpy.context.view_layer.objects.active
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
P = [v.co.copy() for v in o.data.vertices]
mn = Vector((min(p.x for p in P), min(p.y for p in P), min(p.z for p in P))); mx = Vector((max(p.x for p in P), max(p.y for p in P), max(p.z for p in P)))
s = 1.0 / (mx.z - mn.z); c = Vector(((mn.x + mx.x) / 2, (mn.y + mx.y) / 2, mn.z))
for v in o.data.vertices: v.co = (v.co - c) * s
for m in o.data.materials:
    if m: m.name = 'HeroBodyMat'
o.name = 'hero'
print('NORM scale', round(s, 3), 'size', [round((mx - mn)[i] * s, 3) for i in range(3)])
bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', export_yup=True, export_image_format='AUTO')
