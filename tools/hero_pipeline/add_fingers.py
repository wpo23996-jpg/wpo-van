"""Give each hand a 'fing.l'/'fing.r' bone so the fingers can curl into a grip.
TRELLIS meshes have open mitten hands and no finger bones; without this, a hand holding a weapon looks splayed and broken.
usage: python add_fingers.py rig.blend out.blend [knuckle_frac=0.45]
Vertices of the hand past the knuckle line (along the hand direction) move to the finger bone with a smooth ramp.
compose.py curls them with the clip/top-level option "grip": {"fing.r": deg, "fing.l": deg}.
"""
import bpy, sys
from mathutils import Vector
a = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else sys.argv[-2:]
RIG, OUT = a[0], a[1]; KF = float(a[2]) if len(a) > 2 else 0.45
bpy.ops.wm.open_mainfile(filepath=RIG)
arm = bpy.data.objects['Rig']
me = [o for o in bpy.data.objects if o.type == 'MESH' and o.parent == arm and o.vertex_groups.get('hand.l')][0]
def ss(t):
    t = max(0.0, min(1.0, t)); return t * t * (3 - 2 * t)
for s in 'lr':
    hb = arm.data.bones['hand.' + s]
    h0 = hb.head_local.copy(); d = (hb.tail_local - hb.head_local).normalized()
    hg = me.vertex_groups['hand.' + s]; wg = me.vertex_groups.get('wrist.' + s)
    pts = []
    for v in me.data.vertices:
        w = sum(g.weight for g in v.groups if g.group == hg.index)
        if w > 0.3: pts.append((v, w, (v.co - h0).dot(d)))
    tip = max(p for _, _, p in pts)
    k = tip * KF; ramp = tip * 0.15
    bpy.context.view_layer.objects.active = arm; bpy.ops.object.mode_set(mode='EDIT')
    eb = arm.data.edit_bones.new('fing.' + s)
    eb.head = h0 + d * k; eb.tail = h0 + d * tip; eb.roll = arm.data.edit_bones['hand.' + s].roll
    eb.parent = arm.data.edit_bones['hand.' + s]; eb.use_deform = True
    bpy.ops.object.mode_set(mode='OBJECT')
    fg = me.vertex_groups.get('fing.' + s) or me.vertex_groups.new(name='fing.' + s)
    n = 0
    for v in me.data.vertices:
        hw = sum(g.weight for g in v.groups if g.group == hg.index)
        if hw <= 0: continue
        t = ss(((v.co - h0).dot(d) - k) / ramp)
        if t <= 0: continue
        for g in v.groups:
            if g.group == hg.index: g.weight = hw * (1 - t)
        fg.add([v.index], hw * t, 'REPLACE'); n += 1
    print('FING', s, 'verts', n, 'tip', round(tip, 3), 'knuckle', round(k, 3))
for act in bpy.data.actions: act.use_fake_user = True
bpy.ops.wm.save_as_mainfile(filepath=OUT)
