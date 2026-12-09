"""Add a jiggle bone (hat / crest / hair tuft) to a rigged hero blend.

usage: python add_jiggle.py rig.blend out.blend body_mesh bone_name parent z0 z1 [xmin xmax]
Vertices above z1 go fully to the new bone, z0..z1 is a smooth ramp, old weights
are scaled by (1-w). The bone carries no animation keys; zt_hero_jiggle.gd springs it at runtime.
"""
import bpy, sys
a = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else sys.argv[-8:]
RIG, OUT, MESH, BONE, PARENT, z0, z1 = a[:7]
z0, z1 = float(z0), float(z1)
xr = (float(a[7]), float(a[8])) if len(a) > 8 else None
bpy.ops.wm.open_mainfile(filepath=RIG)
arm = next(o for o in bpy.data.objects if o.type == 'ARMATURE')
me = bpy.data.objects[MESH]
mw = me.matrix_world
pts = [mw @ v.co for v in me.data.vertices]
sel = [p for p in pts if p.z > z0 and (xr is None or xr[0] <= p.x <= xr[1])]
cx = sum(p.x for p in sel) / len(sel); cy = sum(p.y for p in sel) / len(sel)
top = max(p.z for p in sel)
bpy.context.view_layer.objects.active = arm
bpy.ops.object.mode_set(mode='EDIT')
eb = arm.data.edit_bones.new(BONE)
inv = arm.matrix_world.inverted()
eb.head = inv @ __import__('mathutils').Vector((cx, cy, z0))
eb.tail = inv @ __import__('mathutils').Vector((cx, cy, top))
eb.parent = arm.data.edit_bones[PARENT]
eb.use_deform = True
bpy.ops.object.mode_set(mode='OBJECT')
vg = me.vertex_groups.get(BONE) or me.vertex_groups.new(name=BONE)
def ss(t):
    t = max(0.0, min(1.0, t)); return t * t * (3 - 2 * t)
n = 0
for v, p in zip(me.data.vertices, pts):
    if xr is not None and not (xr[0] <= p.x <= xr[1]):
        continue
    w = ss((p.z - z0) / max(1e-6, z1 - z0))
    if w <= 0:
        continue
    for g in v.groups:
        if g.group != vg.index:
            g.weight *= (1 - w)
    vg.add([v.index], w, 'REPLACE'); n += 1
for act in bpy.data.actions:
    act.use_fake_user = True
print('JIG', BONE, 'verts', n, 'head', round(z0, 3), 'top', round(top, 3))
bpy.ops.wm.save_as_mainfile(filepath=OUT)
