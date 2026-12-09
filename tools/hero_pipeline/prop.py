# 道具/弹道整理：原点移到包围盒中心，贴图限制到 1024，导出
import bpy, sys
from mathutils import Vector
SRC, OUT, LIM = sys.argv[-3], sys.argv[-2], int(sys.argv[-1])
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=SRC)
ms = [o for o in bpy.data.objects if o.type == 'MESH']
for o in ms:
    mw = o.matrix_world.copy(); o.parent = None; o.matrix_world = mw
bpy.ops.object.select_all(action='DESELECT')
for o in ms: o.select_set(True)
bpy.context.view_layer.objects.active = ms[0]
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
o = ms[0]
cs = [o.matrix_world @ Vector(c) for c in o.bound_box]
mn = Vector((min(c.x for c in cs), min(c.y for c in cs), min(c.z for c in cs))); mx = Vector((max(c.x for c in cs), max(c.y for c in cs), max(c.z for c in cs)))
cen = (mn + mx) / 2
for v in o.data.vertices: v.co -= cen
print('PROP size', [round(x, 3) for x in (mx - mn)])
for im in bpy.data.images:
    if im.size[0] > LIM: im.scale(LIM, LIM)
for x in list(bpy.data.objects):
    if x not in ms: bpy.data.objects.remove(x)
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', export_yup=True, export_image_format='AUTO')
