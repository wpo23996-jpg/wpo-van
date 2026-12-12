# 把用户 TRELLIS 出的捏角色零件整理成游戏能直接挂的 GLB：
# 合并网格、面数多的减面、转到统一朝向（正面朝前）、按用途放原点（头/头饰=底部中心，武器=握把，其他=中心）、统一大小、贴图 JPEG。
#   /tmp/bvenv/bin/python -I tools/cc/prep_trellis.py <输入目录> <输出目录>
import bpy, sys, math, os
from mathutils import Vector, Matrix
src, dst = sys.argv[-2], sys.argv[-1]
# 名字: (源文件, 先转的角度 XYZ 度, 大小 (轴, 长度), 原点 (方式, 参数))
SPEC = {
	"head_cherry_jelly": ("IMG_8104_种子2.glb", (0, 0, 180), ("z", 1.0), ("bottom", 0)),
	"head_rainbow_jelly": ("IMG_8105_种子2.glb", (0, 0, 180), ("z", 1.0), ("bottom", 0)),
	"head_lemon_cube": ("IMG_8106_种子1.glb", (0, 0, 180), ("z", 1.0), ("bottom", 0)),
	"head_heart_jelly": ("IMG_8107_种子2.glb", (0, 0, 180), ("z", 1.0), ("bottom", 0)),
	"hat_cream": ("IMG_8109_种子2.glb", (0, 0, 180), ("z", 1.0), ("bottom", 0)),
	"hat_candy_clip": ("IMG_8110_种子1.glb", (0, 0, 180), ("x", 1.0), ("bottom", 0)),
	"hat_choco_antenna": ("IMG_8111_种子2.glb", (0, 0, 180), ("z", 1.0), ("bottom", 0)),
	"hat_umbrella": ("IMG_8112_种子2.glb", (0, 0, 180), ("z", 1.0), ("bottom", 0)),
	"hat_leaf": ("IMG_8113_种子1.glb", (0, 0, 180), ("x", 1.0), ("bottom", 0)),
	"back_lollipop": ("IMG_8114_种子2.glb", (-90, 0, 180), ("z", 1.0), ("center", 0)),
	"back_donut_ring": ("IMG_8115_种子1.glb", (0, 0, 0), ("x", 1.0), ("center", 0)),
	"whisk": ("IMG_8116_种子1.glb", (0, 0, 0), ("z", 1.5), ("grip", 0.2)),
	"piping_bag": ("IMG_8117_种子1.glb", (0, 0, 180), ("y", 1.0), ("center", 0)),
	"candy_bomb": ("IMG_8118_种子1.glb", (0, 0, 0), ("z", 0.6), ("center", 0)),
}
only = os.environ.get("ONLY", "")
for name, (f, rot, size, org) in SPEC.items():
	if only and name not in only.split(","):
		continue
	bpy.ops.wm.read_factory_settings(use_empty=True)
	bpy.ops.import_scene.gltf(filepath=os.path.join(src, f))
	ms = [o for o in bpy.data.objects if o.type == 'MESH']
	bpy.ops.object.select_all(action='DESELECT')
	for o in ms:
		o.select_set(True)
	bpy.context.view_layer.objects.active = ms[0]
	if len(ms) > 1:
		bpy.ops.object.join()
	ob = bpy.context.view_layer.objects.active
	for o in list(bpy.data.objects):
		if o != ob:
			bpy.data.objects.remove(o)
	bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
	if len(ob.data.polygons) > 20000:
		m = ob.modifiers.new("dec", 'DECIMATE')
		m.ratio = 14000 / len(ob.data.polygons)
		bpy.ops.object.modifier_apply(modifier="dec")
	ob.data.transform(Matrix.Rotation(math.radians(rot[0]), 4, 'X') @ Matrix.Rotation(math.radians(rot[1]), 4, 'Y') @ Matrix.Rotation(math.radians(rot[2]), 4, 'Z'))
	vs = [v.co for v in ob.data.vertices]
	mn = Vector([min(v[i] for v in vs) for i in range(3)])
	mx = Vector([max(v[i] for v in vs) for i in range(3)])
	ax = "xyz".index(size[0])
	k = size[1] / (mx[ax] - mn[ax])
	ob.data.transform(Matrix.Scale(k, 4))
	mn *= k
	mx *= k
	c = (mn + mx) / 2
	if org[0] == "bottom":
		o = Vector((c.x, c.y, mn.z))
	elif org[0] == "grip":
		o = Vector((c.x, c.y, mn.z + (mx.z - mn.z) * org[1]))
	else:
		o = c
	ob.data.transform(Matrix.Translation(-o))
	for p in ob.data.polygons:
		p.use_smooth = True
	ob.name = name
	ob.data.name = name
	for img in bpy.data.images:
		if img.size[0] > 1024:
			img.scale(1024, 1024)
	bpy.ops.export_scene.gltf(filepath=os.path.join(dst, name + ".glb"), export_format='GLB', export_image_format='JPEG', export_jpeg_quality=88, use_selection=False)
	print("PREP", name, len(ob.data.polygons), [round(x, 3) for x in (mx - mn)])
