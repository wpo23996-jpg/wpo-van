# 把 Quaternius Universal Animation Library（CC0，比 KayKit 自然得多的动作）重定向到英雄骨架，存成 "ual:<动作名>" 供 compose.py 使用
# 用法：python -I import_ual.py rig.blend AnimationLibrary_Godot_Standard.gltf out_rig.blend
# 方法：逐帧取源骨骼的世界朝向变化量（相对它自己的静止姿势），按静止时骨骼方向的差校正后，套到目标骨骼的静止姿势上；
# 根骨位移按胯高比例缩放。源骨架 T 字静止、面朝 -Y，和 KayKit 一样。
import bpy, sys
from mathutils import Matrix, Vector, Quaternion
RIG, GL, OUT = sys.argv[-3:]
bpy.ops.wm.open_mainfile(filepath=RIG)
arm = bpy.data.objects['Rig']; ad = arm.data
before = set(bpy.data.actions.keys())
bpy.ops.import_scene.gltf(filepath=GL)
src = [o for o in bpy.context.selected_objects if o.type == 'ARMATURE'][0]
for o in list(bpy.context.selected_objects):
    if o.type == 'MESH': bpy.data.objects.remove(o)
new_acts = [a for a in bpy.data.actions if a.name not in before]
MAP = {'hips': 'DEF-hips', 'spine': 'DEF-spine.001', 'chest': 'DEF-spine.003', 'head': 'DEF-head',
       'upperarm.l': 'DEF-upper_arm.L', 'lowerarm.l': 'DEF-forearm.L', 'wrist.l': 'DEF-hand.L', 'hand.l': 'DEF-hand.L',
       'upperarm.r': 'DEF-upper_arm.R', 'lowerarm.r': 'DEF-forearm.R', 'wrist.r': 'DEF-hand.R', 'hand.r': 'DEF-hand.R',
       'upperleg.l': 'DEF-thigh.L', 'lowerleg.l': 'DEF-shin.L', 'foot.l': 'DEF-foot.L', 'toes.l': 'DEF-toe.L',
       'upperleg.r': 'DEF-thigh.R', 'lowerleg.r': 'DEF-shin.R', 'foot.r': 'DEF-foot.R', 'toes.r': 'DEF-toe.R'}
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
src_hips_h = (src.matrix_world @ src.data.bones['DEF-hips'].head_local).z
tgt_hips_h = (arm.matrix_world @ ad.bones['hips'].head_local).z
K = arm['hero_hips_h'] / arm['kk_hips_h']
SC = tgt_hips_h / src_hips_h
hips_rest_world = arm.matrix_world @ ad.bones['hips'].head_local
for pb in arm.pose.bones: pb.rotation_mode = 'QUATERNION'
if src.animation_data is None: src.animation_data_create()
made = 0
for act in new_acts:
    nm = 'ual:' + act.name.split('.')[0].replace('_Loop', '')
    src.animation_data.action = act
    try: src.animation_data.action_slot = act.slots[0]
    except Exception: pass
    f0, f1 = int(act.frame_range[0]), int(act.frame_range[1])
    out = bpy.data.actions.new(nm); out.use_fake_user = True
    if arm.animation_data is None: arm.animation_data_create()
    arm.animation_data.action = out
    try:
        sl = out.slots.new(id_type='OBJECT', name=nm); arm.animation_data.action_slot = sl
    except Exception: pass
    hs0 = src.matrix_world @ src.data.bones['DEF-hips'].head_local
    LOOP = act.name.endswith('_Loop')
    bpy.context.scene.frame_set(f0); a0 = src.matrix_world @ src.pose.bones['DEF-hips'].head
    bpy.context.scene.frame_set(f1); a1 = src.matrix_world @ src.pose.bones['DEF-hips'].head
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
        hp = src.matrix_world @ src.pose.bones['DEF-hips'].head
        dw = (hp - hs0) * SC     # 世界空间位移（目标尺寸）
        if LOOP:
            # 循环动作：去掉水平方向的整体漂移（原地循环），只留身体的晃动
            dw = dw - DRIFT * ((f - f0) / max(1, f1 - f0))
        # 换到 hips 骨的局部（静止）空间；compose 会乘 K，这里先除掉
        loc = (arm.matrix_world.to_3x3() @ ad.bones['hips'].matrix_local.to_3x3()).inverted() @ dw / K
        arm.pose.bones['hips'].location = loc; arm.pose.bones['hips'].keyframe_insert('location', frame=f - f0)
    arm.animation_data.action = None
    made += 1
    print('UAL', nm, f1 - f0)
bpy.data.objects.remove(src)
for a in new_acts: bpy.data.actions.remove(a)
bpy.ops.wm.save_as_mainfile(filepath=OUT)
print('UAL done', made)
