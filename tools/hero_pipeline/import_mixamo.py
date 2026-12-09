# 把 Mixamo 动作（用户在 mixamo.com 用 X Bot 下载的 FBX，30 帧）重定向到英雄骨架，存成 "mx:<文件名>" 供 compose.py 使用
# 用法：python -I import_mixamo.py rig.blend mixamo_fbx_dir out_rig.blend
# 方法同 import_ual.py（世界朝向变化量 + 静止方向校正）。Mixamo 授权：做游戏可免费商用，但不能分发原始 FBX，所以 FBX 不进仓库。
# 方法：逐帧取源骨骼的世界朝向变化量（相对它自己的静止姿势），按静止时骨骼方向的差校正后，套到目标骨骼的静止姿势上；
# 根骨位移按胯高比例缩放。源骨架 T 字静止、面朝 -Y，和 KayKit 一样。
import bpy, sys
from mathutils import Matrix, Vector, Quaternion
import os
RIG, DIR, OUT = sys.argv[-3:]
bpy.ops.wm.open_mainfile(filepath=RIG)
arm = bpy.data.objects['Rig']; ad = arm.data
LOOPS = {'Walking', 'Fast_Run', 'Running', 'Breathing_Idle', 'Happy_Idle'}
P = 'mixamorig:'
MAP = {'hips': P + 'Hips', 'spine': P + 'Spine', 'chest': P + 'Spine2', 'head': P + 'Head',
       'upperarm.l': P + 'LeftArm', 'lowerarm.l': P + 'LeftForeArm', 'wrist.l': P + 'LeftHand', 'hand.l': P + 'LeftHand',
       'upperarm.r': P + 'RightArm', 'lowerarm.r': P + 'RightForeArm', 'wrist.r': P + 'RightHand', 'hand.r': P + 'RightHand',
       'upperleg.l': P + 'LeftUpLeg', 'lowerleg.l': P + 'LeftLeg', 'foot.l': P + 'LeftFoot', 'toes.l': P + 'LeftToeBase',
       'upperleg.r': P + 'RightUpLeg', 'lowerleg.r': P + 'RightLeg', 'foot.r': P + 'RightFoot', 'toes.r': P + 'RightToeBase'}
JOBS = []
for fn in sorted(os.listdir(DIR)):
    if not fn.lower().endswith('.fbx'): continue
    before = set(bpy.data.objects.keys())
    bpy.ops.import_scene.fbx(filepath=os.path.join(DIR, fn), automatic_bone_orientation=False)
    objs = [bpy.data.objects[n] for n in set(bpy.data.objects.keys()) - before]
    a = [o for o in objs if o.type == 'ARMATURE'][0]
    for o in objs:
        if o.type != 'ARMATURE': bpy.data.objects.remove(o)
    JOBS.append((fn[:-4], a, a.animation_data.action))
src = JOBS[0][1]

SW = src.matrix_world.to_quaternion(); TW = arm.matrix_world.to_quaternion()
def rest_q(obj, b): return (obj.matrix_world @ obj.data.bones[b].matrix_local).to_quaternion()
def rest_dir(obj, b):
    bn = obj.data.bones[b]; return (obj.matrix_world.to_3x3() @ (bn.tail_local - bn.head_local)).normalized()
C = {}
for t, s in MAP.items():
    ds, dt = rest_dir(src, s), rest_dir(arm, t)
    C[t] = ds.rotation_difference(dt)   # 源静止方向 -> 目标静止方向
SRC_RQ = {s: rest_q(src, s) for s in set(MAP.values())}
TGT_RQ = {b.name: rest_q(arm, b.name) for b in ad.bones}
order = [b.name for b in ad.bones]   # 父在前
src_hips_h = (src.matrix_world @ src.data.bones[P + 'Hips'].head_local).z
print('MX src hips h', round(src_hips_h, 3), 'facing toe dir', tuple(round(v, 2) for v in rest_dir(src, P + 'LeftFoot')))
tgt_hips_h = (arm.matrix_world @ ad.bones['hips'].head_local).z
K = arm['hero_hips_h'] / arm['kk_hips_h']
SC = tgt_hips_h / src_hips_h
hips_rest_world = arm.matrix_world @ ad.bones['hips'].head_local
for pb in arm.pose.bones: pb.rotation_mode = 'QUATERNION'
made = 0
for base, src, act in JOBS:
    nm = 'mx:' + base
    f0, f1 = int(act.frame_range[0]), int(act.frame_range[1])
    out = bpy.data.actions.new(nm); out.use_fake_user = True
    if arm.animation_data is None: arm.animation_data_create()
    arm.animation_data.action = out
    try:
        sl = out.slots.new(id_type='OBJECT', name=nm); arm.animation_data.action_slot = sl
    except Exception: pass
    hs0 = src.matrix_world @ src.data.bones[P + 'Hips'].head_local
    LOOP = base in LOOPS
    bpy.context.scene.frame_set(f0); a0 = src.matrix_world @ src.pose.bones[P + 'Hips'].head
    bpy.context.scene.frame_set(f1); a1 = src.matrix_world @ src.pose.bones[P + 'Hips'].head
    DRIFT = (a1 - a0) * SC; DRIFT.z = 0
    if LOOP and DRIFT.length > 1e-4: print('  drift', act.name, tuple(round(v, 3) for v in DRIFT))
    for f in range(f0, f1 + 1):
        bpy.context.scene.frame_set(f)
        W = {}
        for b in order:
            if b in MAP:
                s = MAP[b]; pq = (src.matrix_world @ src.pose.bones[s].matrix).to_quaternion()
                D = pq @ SRC_RQ[s].inverted()
                W[b] = D @ C[b].inverted() @ TGT_RQ[b]
            else:
                p = ad.bones[b].parent
                W[b] = (W[p.name] @ TGT_RQ[p.name].inverted() @ TGT_RQ[b]) if p else TGT_RQ[b]
        for b in order:
            bn = ad.bones[b]; pb = arm.pose.bones[b]
            if bn.parent:
                q = (W[bn.parent.name] @ TGT_RQ[bn.parent.name].inverted() @ TGT_RQ[b]).inverted() @ W[b]
            else:
                q = TGT_RQ[b].inverted() @ W[b]
            pb.rotation_quaternion = q.normalized(); pb.keyframe_insert('rotation_quaternion', frame=f - f0)
        hp = src.matrix_world @ src.pose.bones[P + 'Hips'].head
        dw = (hp - hs0) * SC     # 世界空间位移（目标尺寸）
        if LOOP:
            # 循环动作：去掉水平方向的整体漂移（原地循环），只留身体的晃动
            dw = dw - DRIFT * ((f - f0) / max(1, f1 - f0))
        # 换到 hips 骨的局部（静止）空间；compose 会乘 K，这里先除掉
        loc = (arm.matrix_world.to_3x3() @ ad.bones['hips'].matrix_local.to_3x3()).inverted() @ dw / K
        arm.pose.bones['hips'].location = loc; arm.pose.bones['hips'].keyframe_insert('location', frame=f - f0)
    arm.animation_data.action = None
    made += 1
    print('MX', nm, f1 - f0, 'drift', tuple(round(v, 2) for v in DRIFT))
for base, src, act in JOBS:
    bpy.data.objects.remove(src); bpy.data.actions.remove(act)
bpy.ops.wm.save_as_mainfile(filepath=OUT)
print('MX done', made)
