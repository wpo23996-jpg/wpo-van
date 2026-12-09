# 英雄绑骨通用脚本（第一个：酒桶炮）
# 输入：用户的角色 GLB（可带或不带骨骼；武器可以是同一网格里的另一种材质）、KayKit Rogue.glb（CC0 骨架+76 段动作）、关节表 JSON
# 做法：借 KayKit 骨架，按本角色比例摆骨（骨骼朝向和 roll 保持 KayKit 原样，动作数值可直接套用），
#       自动权重（失败的碎片用距离权重补），手臂转到 KayKit 的 T 字静止姿势后定为静止姿势；武器刚性绑到 handslot.r。
# 用法：python -I rig_hero.py -- hero.glb Rogue.glb joints.json out_rig.blend
import bpy, sys, json, math, numpy as np
from mathutils import Matrix, Vector, Quaternion
HERO, KK, JJ, OUT = sys.argv[-4:]
J = json.load(open(JJ))
def gl2b(p): return Vector((p[0], -p[2], p[1]))
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=KK)
arm = [o for o in bpy.data.objects if o.type == 'ARMATURE'][0]
for o in list(bpy.data.objects):
    if o is not arm: bpy.data.objects.remove(o)
for a in bpy.data.actions: a.use_fake_user = True
arm.name = 'Rig'; ad = arm.data; arm.animation_data.action = None
for t in list(arm.animation_data.nla_tracks): arm.animation_data.nla_tracks.remove(t)
arm.matrix_world = Matrix.Identity(4)
bpy.context.view_layer.objects.active = arm; arm.select_set(True)
bpy.ops.object.mode_set(mode='EDIT')
eb = ad.edit_bones
DEL = [b.name for b in eb if ('IK' in b.name or 'control' in b.name)]
for nm in DEL: eb.remove(eb[nm])
KROT = {b.name: b.matrix.to_3x3().normalized() for b in eb}
KHIP = eb['hips'].head.z
bpy.ops.object.mode_set(mode='OBJECT')
print('RIG bones', [b.name for b in ad.bones], 'kk hips h', round(KHIP, 3))
# ---- 角色网格
before = set(bpy.data.objects)
bpy.ops.import_scene.gltf(filepath=HERO)
new = [o for o in bpy.data.objects if o not in before]
meshes = [o for o in new if o.type == 'MESH']
for o in meshes:
    mw = o.matrix_world.copy(); o.parent = None; o.matrix_world = mw
    for m in list(o.modifiers): o.modifiers.remove(m)
    o.vertex_groups.clear()
for o in new:
    if o.type != 'MESH': bpy.data.objects.remove(o)
bpy.ops.object.select_all(action='DESELECT')
for o in meshes: o.select_set(True)
bpy.context.view_layer.objects.active = meshes[0]
if len(meshes) > 1: bpy.ops.object.join()
mesh = bpy.context.view_layer.objects.active
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
# 按材质拆出武器
weapon = None
wmat = J.get('weapon_material')
if wmat:
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='DESELECT')
    bpy.ops.object.mode_set(mode='OBJECT')
    idx = [i for i, m in enumerate(mesh.data.materials) if m and m.name == wmat][0]
    for p in mesh.data.polygons: p.select = (p.material_index == idx)
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.separate(type='SELECTED'); bpy.ops.object.mode_set(mode='OBJECT')
    weapon = [o for o in bpy.context.selected_objects if o is not mesh][0]
    weapon.name = J['name'] + '_weapon'
    for i in reversed(range(len(mesh.data.materials))):
        if i == idx: mesh.data.materials.pop(index=i)
    for i in reversed(range(len(weapon.data.materials))):
        if weapon.data.materials[i].name != wmat: weapon.data.materials.pop(index=i)
mesh.name = J['name'] + '_body'
me = mesh.data
bpy.ops.object.select_all(action='DESELECT'); bpy.context.view_layer.objects.active = mesh; mesh.select_set(True)
bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.mesh.remove_doubles(threshold=2e-4); bpy.ops.object.mode_set(mode='OBJECT')
for p in me.polygons: p.use_smooth = True
n = len(me.vertices); co = np.empty(n * 3); me.vertices.foreach_get('co', co); P = co.reshape(-1, 3)
print('RIG body verts', n, 'bbox', P.min(0).round(3), P.max(0).round(3))
# ---- 摆骨
JB = {k: gl2b(v) for k, v in J['joints'].items()}
# 肢体的前后（Blender -Y）坐标用网格切片中心修正
for k in list(JB):
    if any(s in k for s in ('arm', 'wrist', 'hand', 'leg', 'foot')) and 'toes' not in k:
        p = JB[k]; sel = (np.abs(P[:, 0] - p.x) < .035) & (np.abs(P[:, 2] - p.z) < .03)
        if sel.sum() > 10: JB[k] = Vector((p.x, float(np.median(P[sel, 1])), p.z))
CHAIN = {'hips': 'spine', 'spine': 'chest', 'chest': 'head'}
for s in 'lr':
    CHAIN.update({f'upperarm.{s}': f'lowerarm.{s}', f'lowerarm.{s}': f'wrist.{s}', f'wrist.{s}': f'hand.{s}', f'hand.{s}': f'handslot.{s}',
                  f'upperleg.{s}': f'lowerleg.{s}', f'lowerleg.{s}': f'foot.{s}', f'foot.{s}': f'toes.{s}'})
ARMB = [f'{b}.{s}' for s in 'lr' for b in ('upperarm', 'lowerarm', 'wrist', 'hand', 'handslot')]
bpy.ops.object.select_all(action='DESELECT'); bpy.context.view_layer.objects.active = arm; arm.select_set(True)
bpy.ops.object.mode_set(mode='EDIT')
eb = ad.edit_bones
for b in eb: b.use_connect = False
for nm, h in JB.items():
    b = eb[nm]
    ln = (JB[CHAIN[nm]] - h).length if nm in CHAIN else {'head': .30, 'toes': .05, 'handslot': .03}.get(nm.split('.')[0], .05)
    if nm in ARMB and nm in CHAIN:
        b.head = h; b.tail = JB[CHAIN[nm]]          # 手臂先按角色自己的 A 字方向
    elif nm in ARMB:
        par = eb[nm].parent; b.head = h; b.tail = h + (par.tail - par.head).normalized() * ln
    else:
        M = KROT[nm].to_4x4(); M.translation = h; b.matrix = M; b.length = ln
eb['root'].head = (0, 0, 0); eb['root'].tail = (0, 0, .1); eb['root'].roll = 0
for b in eb:
    b.use_deform = b.name not in ('root', 'handslot.l', 'handslot.r')
bpy.ops.object.mode_set(mode='OBJECT')
# ---- 权重：自动（骨骼热量），失败处用距离补
bpy.ops.object.select_all(action='DESELECT'); mesh.select_set(True); arm.select_set(True)
bpy.context.view_layer.objects.active = arm
bpy.ops.object.parent_set(type='ARMATURE_AUTO')
def weights():
    W = np.zeros(n)
    for v in me.vertices:
        W[v.index] = sum(g.weight for g in v.groups)
    return W
W = weights(); bad = np.nonzero(W < 0.01)[0]
print('RIG auto-weight unweighted verts', len(bad), 'of', n)
# 距离权重补漏：到各骨段的距离
segs = {b.name: (np.array(b.head_local), np.array(b.tail_local)) for b in ad.bones if b.use_deform}
if len(bad):
    names = list(segs); D = np.zeros((len(bad), len(names)))
    for i, nm in enumerate(names):
        a, b2 = segs[nm]; ab = b2 - a; Q = P[bad]
        t = np.clip(((Q - a) @ ab) / (ab @ ab), 0, 1); D[:, i] = np.linalg.norm(Q - (a + t[:, None] * ab), axis=1)
        if nm.endswith('.l'): D[Q[:, 0] < -.01, i] = 9
        if nm.endswith('.r'): D[Q[:, 0] > .01, i] = 9
    for k, vi in enumerate(bad):
        o = np.argsort(D[k])[:2]; w = 1 / (D[k, o] + 1e-3); w /= w.sum()
        for j2, wj in zip(o, w): mesh.vertex_groups[names[j2]].add([int(vi)], float(wj), 'REPLACE')
# 头部（含帽子、头发）高于下巴线的顶点全给 head，避免大头被胸口拉扯
hz = JB['head'].z + J.get('head_rigid_above', 0.06)
hg = mesh.vertex_groups['head']
for v in me.vertices:
    if v.co.z > hz:
        for g in list(v.groups): mesh.vertex_groups[g.group].remove([v.index])
        hg.add([v.index], 1.0, 'REPLACE')
# ---- 手臂转到 KayKit 静止方向，再定为静止姿势
bpy.ops.object.mode_set(mode='POSE')
for s in 'lr':
    for nm in ('upperarm', 'lowerarm', 'wrist', 'hand'):
        pb = arm.pose.bones[f'{nm}.{s}']; bpy.context.view_layer.update()
        cur = (pb.tail - pb.head).normalized(); want = KROT[f'{nm}.{s}'].col[1].normalized()
        q = cur.rotation_difference(want); M = pb.matrix.copy(); h = pb.head.copy()
        pb.matrix = Matrix.Translation(h) @ q.to_matrix().to_4x4() @ Matrix.Translation(-h) @ M
        bpy.context.view_layer.update()
bpy.ops.object.mode_set(mode='OBJECT')
bpy.ops.object.select_all(action='DESELECT'); bpy.context.view_layer.objects.active = mesh; mesh.select_set(True)
mod = [m for m in mesh.modifiers if m.type == 'ARMATURE'][0]
bpy.ops.object.modifier_apply(modifier=mod.name)
bpy.ops.object.select_all(action='DESELECT'); bpy.context.view_layer.objects.active = arm; arm.select_set(True)
bpy.ops.object.mode_set(mode='POSE'); bpy.ops.pose.armature_apply(); bpy.ops.object.mode_set(mode='EDIT')
eb = ad.edit_bones
for nm in ARMB:
    b = eb[nm]; ln = b.length; M = KROT[nm].to_4x4(); M.translation = b.head.copy(); b.matrix = M; b.length = ln
bpy.ops.object.mode_set(mode='OBJECT')
md = mesh.modifiers.new('arm', 'ARMATURE'); md.object = arm
# 保存武器原始握点（用户模型里右手握的位置）供后面摆放
if weapon:
    grip = P[(P[:, 0] < J['grip_hint'][0]) & (P[:, 2] < J['grip_hint'][1])].mean(0)
    weapon['grip_world'] = list(grip)
arm['kk_hips_h'] = KHIP; arm['hero_hips_h'] = JB['hips'].z
bpy.ops.wm.save_as_mainfile(filepath=OUT)
print('RIG saved', OUT)
