"""Build a hero GLB from Mixamo's own auto-rig (the user uploads the welded model to mixamo.com and downloads FBX).
usage: python -I build_mixamo_hero.py spec.json
spec: {"dir": fbx folder, "skin": fbx with skin, "names": {file suffix: anim name}, "out": glb,
       "height": 1.0, "weapon": {"blend": rig.blend, "obj": "wine_weapon", "scale": 1.35, "pose": "idle", "frame": 1},
       "jiggle": {"z0": 0.84, "z1": 0.92}, "lobby": [["idle", 0, 70], ["attack", 0, 9, 2.0], ["idle", 10, 80]]}
Mixamo raw FBX files are not redistributable, so they stay out of the repo; only the baked GLB goes in.
"""
import bpy, sys, os, glob, json
import numpy as np
from mathutils import Vector, Matrix
S = json.load(open(sys.argv[-1]))
P = 'mixamorig:'
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=os.path.join(S['dir'], S['skin']))
arm = [o for o in bpy.data.objects if o.type == 'ARMATURE'][0]; arm.name = 'Rig'
body = [o for o in bpy.data.objects if o.type == 'MESH'][0]
ACTS = {}
def suffix(f):
    b = os.path.basename(f)[:-4]
    for k in S['names']:
        if b.endswith(k): return k
a0 = arm.animation_data.action; a0.name = S['names'][suffix(S['skin'])]; ACTS[a0.name] = a0
for f in sorted(glob.glob(os.path.join(S['dir'], '*.fbx'))):
    if os.path.basename(f) == S['skin'] or suffix(f) is None: continue
    before = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=f)
    new = [o for o in bpy.data.objects if o not in before]
    sa = [o for o in new if o.type == 'ARMATURE'][0]
    act = sa.animation_data.action; act.name = S['names'][suffix(f)]; ACTS[act.name] = act
    for o in new: bpy.data.objects.remove(o)
for a in ACTS.values(): a.use_fake_user = True
print('ACTS', {k: tuple(v.frame_range) for k, v in ACTS.items()})
def use(act, f):
    arm.animation_data.action = act
    try: arm.animation_data.action_slot = act.slots[0]
    except Exception: pass
    bpy.context.scene.frame_set(int(f)); bpy.context.view_layer.update()
# ---- scale whole character to the game height (object scale; glTF keeps it on the root node)
use(ACTS[S['names'][suffix(S['skin'])]], 1)
dg = bpy.context.evaluated_depsgraph_get()
def body_h():
    ev = body.evaluated_get(dg); m = ev.to_mesh(); z = [(body.matrix_world @ v.co).z for v in m.vertices]; ev.to_mesh_clear(); return max(z) - min(z)
arm.data.pose_position = 'REST'; bpy.context.view_layer.update(); h = body_h(); arm.data.pose_position = 'POSE'
k = S.get('height', 1.0) / h
arm.scale = arm.scale * k; bpy.context.view_layer.update()
print('SCALE', round(h, 3), '->', S.get('height', 1.0))
# ---- jiggle bone for hat / crest
def ss(t): t = max(0.0, min(1.0, t)); return t * t * (3 - 2 * t)
if 'jiggle' in S:
    arm.data.pose_position = 'REST'; bpy.context.view_layer.update()
    z0, z1 = S['jiggle']['z0'], S['jiggle']['z1']
    ev = body.evaluated_get(dg); m = ev.to_mesh(); PW = [body.matrix_world @ v.co for v in m.vertices]; ev.to_mesh_clear()
    sel = [p for p in PW if p.z > z0]; cx = sum(p.x for p in sel) / len(sel); cy = sum(p.y for p in sel) / len(sel); top = max(p.z for p in sel)
    bpy.context.view_layer.objects.active = arm; bpy.ops.object.mode_set(mode='EDIT')
    inv = arm.matrix_world.inverted(); eb = arm.data.edit_bones.new('jig.top')
    eb.head = inv @ Vector((cx, cy, z0)); eb.tail = inv @ Vector((cx, cy, top)); eb.parent = arm.data.edit_bones[P + 'Head']
    bpy.ops.object.mode_set(mode='OBJECT')
    vg = body.vertex_groups.new(name='jig.top')
    for v, p in zip(body.data.vertices, PW):
        w = ss((p.z - z0) / (z1 - z0))
        if w <= 0: continue
        for g in v.groups:
            if g.group != vg.index: g.weight *= (1 - w)
        vg.add([v.index], w, 'REPLACE')
    arm.data.pose_position = 'POSE'
    print('JIG', len(sel))
# ---- weapon: place it in the hands at the hold pose, skin it 100% to the right hand, add a muzzle bone
W = S.get('weapon')
if W:
    with bpy.data.libraries.load(W['blend']) as (src, dst): dst.objects = [W['obj']]
    wp = dst.objects[0]; bpy.context.scene.collection.objects.link(wp); wp.name = 'hero_weapon'
    wp.parent = None
    use(ACTS[W['pose']], W.get('frame', 1)); dg.update()
    def bw(b): return arm.matrix_world @ arm.pose.bones[P + b].head
    R = (bw('RightHand') + bw('RightHandMiddle1')) / 2; L = (bw('LeftHand') + bw('LeftHandMiddle1')) / 2
    me = wp.data; n = len(me.vertices); V = np.array([tuple(wp.matrix_world @ v.co) for v in me.vertices])
    grip = np.array(wp['grip_world']); c = V.mean(0); _, _, Vt = np.linalg.svd(V - c); a = Vt[0]
    if ((V - grip) @ a).mean() < 0: a = -a
    pr = (V - c) @ a; rear = V[pr < np.quantile(pr, .25)]; dh = (rear - c) - np.outer((rear - c) @ a, a); u = dh.mean(0); u /= np.linalg.norm(u)
    A = (L - R).normalized() if 'axis' not in W else Vector(W['axis']).normalized()
    Uw = Vector((0, 0, -1)); Uw = (Uw - A * Uw.dot(A)).normalized()
    def frame(x, y):
        x = Vector(x).normalized(); y = Vector(y); y = (y - x * y.dot(x)).normalized(); return Matrix((x, y, x.cross(y))).transposed()
    Rm = frame(A, Uw) @ frame(Vector(a), Vector(u)).inverted()
    s = W.get('scale', 1.0) * S.get('height', 1.0) / W.get('src_height', 1.04)
    Vw = [Rm @ (Vector(v - grip) * s) + R for v in V]
    hb = arm.pose.bones[P + 'RightHand']
    T = (arm.matrix_world @ hb.bone.matrix_local) @ (arm.matrix_world @ hb.matrix).inverted()   # posed world -> rest world
    Vr = [T @ v for v in Vw]
    wp.matrix_world = Matrix.Identity(4)
    me.vertices.foreach_set('co', np.array([tuple(v) for v in Vr]).reshape(-1)); me.update()
    wp.vertex_groups.clear(); g = wp.vertex_groups.new(name=P + 'RightHand'); g.add(list(range(n)), 1.0, 'REPLACE')
    for md in list(wp.modifiers): wp.modifiers.remove(md)
    wp.parent = arm; md = wp.modifiers.new('arm', 'ARMATURE'); md.object = arm
    wp.matrix_parent_inverse = arm.matrix_world.inverted()
    mouth = Vector(grip) + Vector(a) * float(pr.max() - (Vector(grip) - Vector(c)).dot(Vector(a)))
    mw_ = Rm @ ((mouth - Vector(grip)) * s) + R; mr = T @ mw_
    bpy.context.view_layer.objects.active = arm; bpy.ops.object.mode_set(mode='EDIT')
    inv = arm.matrix_world.inverted(); eb = arm.data.edit_bones.new('muzzle')
    eb.head = inv @ mr; eb.tail = inv @ (mr + (T.to_3x3() @ A) * 0.05); eb.parent = arm.data.edit_bones[P + 'RightHand']; eb.use_deform = False
    bpy.ops.object.mode_set(mode='OBJECT')
    print('WEAPON len', round(float(pr.max() - pr.min()) * s, 3), 'grip', [round(x, 3) for x in R], 'mouth', [round(x, 3) for x in mw_])
# ---- lower_arms: {clip: deg} rotate both upper arms down about the shoulders (world lateral axis).
# Mixamo's rifle aim lifts the gun to eye level; with a chibi head a big cannon would cover the face.
from mathutils import Quaternion
for nm, deg in S.get('lower_arms', {}).items():
    act = ACTS[nm]; f0, f1 = int(act.frame_range[0]), int(act.frame_range[1])
    Rw = Quaternion(Vector((1, 0, 0)), np.radians(deg)).to_matrix().to_4x4()
    fcs = None
    for f in range(f0, f1 + 1):
        use(act, f)
        for b in ('LeftArm', 'RightArm'):
            pb = arm.pose.bones[P + b]
            M = arm.matrix_world @ pb.matrix; o = M.translation.copy()
            M2 = Matrix.Translation(o) @ Rw @ Matrix.Translation(-o) @ M
            pb.matrix = arm.matrix_world.inverted() @ M2
            bpy.context.view_layer.update()
            pb.keyframe_insert('rotation_quaternion', frame=f)
    print('LOWER', nm, deg)
# ---- tame: {clip: {bone: keep}} pull spine/head rotations toward upright (adult mocap leans a big-headed body too far)
for nm, bones in S.get('tame', {}).items():
    act = ACTS[nm]; f0, f1 = int(act.frame_range[0]), int(act.frame_range[1])
    for f in range(f0, f1 + 1):
        use(act, f)
        for b, keep in bones.items():
            pb = arm.pose.bones[P + b]; pb.rotation_mode = 'QUATERNION'
            pb.rotation_quaternion = Quaternion().slerp(pb.rotation_quaternion, keep)
            pb.keyframe_insert('rotation_quaternion', frame=f)
    print('TAME', nm)
# ---- relax: {"side": "Left", "curl": [d1, d2, d3], "axis": [1,0,0], "clips": [...]} curl the free hand's four fingers
# (Mixamo's default open hand reads as a stiff pointing hand on a chibi body). Added on top of the mocap, every frame.
if 'relax' in S:
    R_ = S['relax']; ax = Vector(R_.get('axis', [1, 0, 0]))
    for nm in R_.get('clips', list(ACTS)):
        act = ACTS[nm]; f0, f1 = int(act.frame_range[0]), int(act.frame_range[1])
        for f in range(f0, f1 + 1):
            use(act, f)
            for fg in ('Index', 'Middle', 'Ring', 'Pinky'):
                for k, d in enumerate(R_['curl']):
                    bn = P + R_['side'] + 'Hand' + fg + str(k + 1)
                    if bn not in arm.pose.bones: continue
                    pb = arm.pose.bones[bn]; pb.rotation_mode = 'QUATERNION'
                    pb.rotation_quaternion = pb.rotation_quaternion @ Quaternion(ax, np.radians(d * (0.8 + 0.1 * ('IMRP'.index(fg[0])))))
                    pb.keyframe_insert('rotation_quaternion', frame=f)
        print('RELAX', nm)
# ---- lobby: chain clips with NLA crossfades, then bake into one action
if 'lobby' in S:
    ad = arm.animation_data; ad.action = None
    tA = ad.nla_tracks.new(); tB = ad.nla_tracks.new(); t = 1; tracks = [tA, tB]
    for i, seg in enumerate(S['lobby']):
        nm, f0, f1 = seg[0], seg[1], seg[2]; sc = seg[3] if len(seg) > 3 else 1.0
        act = ACTS[nm]; tr = tracks[i % 2]
        st = tr.strips.new(f'{nm}{i}', int(t), act)
        st.action_frame_start = act.frame_range[0] + f0; st.action_frame_end = act.frame_range[0] + f1; st.scale = sc
        st.frame_start = t; st.frame_end = t + (f1 - f0) * sc
        st.extrapolation = 'HOLD_FORWARD' if i == 0 else 'NOTHING'
        if i > 0: st.blend_in = 6
        t = st.frame_end - 6
    end = int(t + 6)
    for b in arm.pose.bones:
        try: b.select = True
        except Exception: b.bone.select = True
    bpy.context.view_layer.objects.active = arm; arm.select_set(True)
    bpy.ops.object.mode_set(mode='POSE')
    bpy.ops.nla.bake(frame_start=1, frame_end=end, only_selected=False, visual_keying=True, use_current_action=False, bake_types={'POSE'})
    bpy.ops.object.mode_set(mode='OBJECT')
    lob = ad.action; lob.name = 'lobby_idle'; lob.use_fake_user = True; ACTS['lobby_idle'] = lob
    for tr in list(ad.nla_tracks): ad.nla_tracks.remove(tr)
    ad.action = None
    print('LOBBY frames', end)
# ---- export: each action as its own NLA track
ad = arm.animation_data; ad.action = None
for nm, act in ACTS.items():
    tr = ad.nla_tracks.new(); tr.name = nm; tr.strips.new(nm, int(act.frame_range[0]), act)
bpy.ops.export_scene.gltf(filepath=S['out'], export_animations=True, export_animation_mode='NLA_TRACKS', export_force_sampling=True)
print('BUILD done', S['out'], sorted(ACTS))
