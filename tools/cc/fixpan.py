import bpy, sys, math
from mathutils import Matrix
a = sys.argv[sys.argv.index('--')+1:]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=a[0])
for o in bpy.data.objects:
    if o.type != 'MESH': continue
    m = Matrix.Translation((0, 0, 0.82)) @ Matrix.Rotation(math.radians(90), 4, 'X') @ Matrix.Scale(0.9, 4)
    o.data.transform(m)
bpy.ops.export_scene.gltf(filepath=a[1], export_format='GLB')
