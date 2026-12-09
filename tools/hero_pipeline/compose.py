# 第二步：在绑好骨的 .blend 上组合动作、摆武器、导出 GLB
# 用法：python -I compose.py -- rig.blend clips.json out.glb
import bpy, sys, json, numpy as np
from mathutils import Matrix, Vector, Quaternion
RIG, CL, OUT = sys.argv[-3:]
C = json.load(open(CL))
bpy.ops.wm.open_mainfile(filepath=RIG)
arm = bpy.data.objects['Rig']; ad = arm.data
body = [o for o in bpy.data.objects if o.name.endswith('_body')][0]
weapon = ([o for o in bpy.data.objects if o.name.endswith('_weapon')] or [None])[0]
K = arm['hero_hips_h'] / arm['kk_hips_h']
SRC = {a.name: a for a in bpy.data.actions}
def fcs(act):
    return [fc for l in act.layers for st in l.strips for cb in st.channelbags for fc in cb.fcurves]
CACHE = {}
def curves(name):
    if name not in CACHE:
        d = {}
        for fc in fcs(SRC[name]): d[(fc.data_path, fc.array_index)] = fc
        CACHE[name] = (d, SRC[name].frame_range[0], SRC[name].frame_range[1])
    return CACHE[name]
def length(name):
    _, f0, f1 = curves(name); return f1 - f0
BONES = [b.name for b in ad.bones]
ARMS = [f'{b}.{s}' for s in 'lr' for b in ('upperarm', 'lowerarm', 'wrist', 'hand', 'handslot')]
def sample(name, bone, t):
    d, f0, f1 = curves(name)
    q = [d[(f'pose.bones["{bone}"].rotation_quaternion', i)].evaluate(f0 + t) if (f'pose.bones["{bone}"].rotation_quaternion', i) in d else (1, 0, 0, 0)[i] for i in range(4)]
    l = [d[(f'pose.bones["{bone}"].location', i)].evaluate(f0 + t) if (f'pose.bones["{bone}"].location', i) in d else 0.0 for i in range(3)]
    return Quaternion(q).normalized(), Vector(l)
def pose_at(layers, t):
    """layers: 列表 [源动作, 时间偏移/速度, 骨骼集合('all'|'arms'|'body'|列表), 权重]；后面的层盖在前面上（按权重插值）"""
    out = {}
    for b in BONES: out[b] = (Quaternion(), Vector())
    for L in layers:
        if 'rest' in L:   # 这些骨回到静止朝向（例如托炮的左手腕，不跟动捕乱拧）
            for b in L['rest']: out[b] = (Quaternion(), out[b][1])
            continue
        nm = L['src']; sp = L.get('speed', 1.0); off = L.get('offset', 0.0)
        ln = length(nm)
        if 'fit' in L: sp = ln * L['fit'] / FR[0]
        tt = off + t * sp
        tt = (tt % ln) if L.get('loop', True) else min(tt, ln)
        if 'at' in L: tt = L['at']
        sel = BONES if L.get('bones', 'all') == 'all' else (ARMS if L['bones'] == 'arms' else ([b for b in BONES if b not in ARMS] if L['bones'] == 'body' else L['bones']))
        w = L.get('w', 1.0)
        for b in sel:
            q, l = sample(nm, b, tt)
            if L.get('add'):  # 叠加层：相对源动作首帧的变化量叠到现有姿势上
                q0, l0 = sample(nm, b, 0.0)
                dq = q0.inverted() @ q
                dq = Quaternion().slerp(dq, w)
                out[b] = (out[b][0] @ dq, out[b][1] + (l - l0) * w)
            else:
                out[b] = (out[b][0].slerp(q, w), out[b][1].lerp(l, w))
    return out
def interp(keys, f):
    if f <= keys[0][0]: return keys[0][1]
    for (f0, v0), (f1, v1) in zip(keys, keys[1:]):
        if f <= f1:
            x = (f - f0) / max(1e-6, f1 - f0); x = x * x * (3 - 2 * x)
            return v0 + (v1 - v0) * x
    return keys[-1][1]
def apply_proc(P, procs, f):
    for pr in procs:
        b = pr['bone']; v = interp(pr['keys'], f)
        if pr.get('loc'):
            ax = Vector(pr['axis']); P[b] = (P[b][0], P[b][1] + ax * v)
        else:
            dq = Quaternion(Vector(pr['axis']), np.radians(v))
            P[b] = (P[b][0] @ dq, P[b][1])
    return P
def blend(p1, p2, w):
    return {b: (p1[b][0].slerp(p2[b][0], w), p1[b][1].lerp(p2[b][1], w)) for b in BONES}
def smooth(x): return x * x * (3 - 2 * x)
for pb in arm.pose.bones: pb.rotation_mode = 'QUATERNION'
def do_amp(PS, amp):
    for b, k in (amp or {}).items():
        # 以整段平均姿势为中心放大摆幅（腿迈得更远，脚不打滑）
        qs = [P[b][0] for P in PS]
        mean = Quaternion((sum(q.w for q in qs), sum(q.x for q in qs), sum(q.y for q in qs), sum(q.z for q in qs))).normalized()
        for P in PS:
            q = P[b][0]
            if q.dot(mean) < 0: q = -q
            ax, ang = (mean.inverted() @ q).to_axis_angle()
            P[b] = (mean @ Quaternion(ax, ang * k), P[b][1])
    return PS
FEET = [b for b in ('foot.l', 'foot.r') if b in [x.name for x in ad.bones]]
def feet_xyz(P):
    for b in BONES:
        pb = arm.pose.bones[b]; pb.rotation_quaternion = P[b][0]; pb.location = P[b][1] * K
    bpy.context.view_layer.update()
    return [arm.pose.bones[b].head.copy() for b in FEET]
def even_stride(PSf, frames):
    """按着地脚的后蹬距离重新分配时间：每一输出帧着地脚走过的距离相同（原地走跑动作的脚速度变均匀，配步频不打滑）"""
    F = [feet_xyz(P) for P in PSf]
    s = [0.0]
    for i in range(len(F) - 1):
        a, b = F[i], F[i + 1]
        k = 0 if a[0].z <= a[1].z else 1   # 低的那只脚是着地脚
        d = b[k] - a[k]; s.append(s[-1] + (d.x ** 2 + d.y ** 2) ** 0.5 + 1e-5)
    s = np.array(s); n = len(PSf) - 1; out = []
    for f in range(frames + 1):
        tgt = s[-1] * f / frames; j = int(np.clip(np.searchsorted(s, tgt) - 1, 0, n - 1))
        x = (tgt - s[j]) / max(1e-9, s[j + 1] - s[j]); x = min(1.0, max(0.0, x))
        out.append(blend(PSf[j], PSf[j + 1], x))
    print('EVEN', 'stride path', round(float(s[-1]), 3))
    return out
def tame(PS, tm):
    # 大头身套成人动捕：躯干和头的转动按比例往直立收（tm: 骨 -> 保留比例）
    for P in PS:
        for b, k in (tm or {}).items():
            P[b] = (Quaternion().slerp(P[b][0], k), P[b][1])
    return PS
GRIP_AXIS = Vector(C.get('grip_axis', [1, 0, 0]))
def grip(PS, gr):
    # 手指骨（add_fingers.py 加的 fing.l/fing.r）弯成握拳角度
    for P in PS:
        for b, deg in (gr or {}).items():
            if b in P: P[b] = (Quaternion(GRIP_AXIS, np.radians(deg)), P[b][1])
    return PS
def key_clip(name, frames, fn, amp=None, even=False, tm=None, gr=None):
    act = bpy.data.actions.new(name)
    arm.animation_data.action = act
    try:
        sl = act.slots.new(id_type='OBJECT', name=name); arm.animation_data.action_slot = sl
    except Exception: pass
    if even:
        SUB = 6; PSf = do_amp(tame([fn(f / SUB) for f in range(frames * SUB + 1)], tm), amp)
        PS = grip(even_stride(PSf, frames), gr)
        arm.animation_data.action = act
    else:
        PS = grip(do_amp(tame([fn(float(f)) for f in range(frames + 1)], tm), amp), gr)
    for f, P in enumerate(PS):
        for b in BONES:
            pb = arm.pose.bones[b]; q, l = P[b]
            pb.rotation_quaternion = q; pb.keyframe_insert('rotation_quaternion', frame=f)
            if b == 'hips' or l.length > 1e-6:
                pb.location = l * K; pb.keyframe_insert('location', frame=f)
    arm.animation_data.action = None
    return act
def seq_fn(seq):
    """顺序拼接段落，相邻段用 xf 帧做平滑过渡。seq: [{layers, frames, xf}]"""
    starts = []; t = 0
    for s in seq: starts.append(t); t += s['frames']
    def fn(f):
        for i, s in enumerate(seq):
            if f < starts[i] + s['frames'] or i == len(seq) - 1:
                lf = f - starts[i]; FR[0] = max(1, s['frames']); P = apply_proc(pose_at(s['layers'], lf), s.get('proc', []), lf)
                xf = s.get('xf', 6)
                if lf < xf:
                    pr = seq[i - 1]; FR[0] = max(1, pr['frames'])
                    Pp = apply_proc(pose_at(pr['layers'], pr['frames'] + lf), pr.get('proc', []), pr['frames'] + lf)
                    P = blend(Pp, P, smooth(lf / xf))
                return P
    return fn, t
FR = [1]
made = []
for name, spec in C['clips'].items():
    if 'seq' in spec:
        seq = spec['seq']
        if spec.get('loop_back'): seq = seq + [dict(seq[0], frames=0)]
        fn, tot = seq_fn(seq)
        act = key_clip(name, tot, fn, tm=spec.get('tame', C.get('tame')), gr=spec.get('grip', C.get('grip')))
    else:
        L = spec['layers']; fr = spec.get('frames') or int(round(length(L[0]['src']) / L[0].get('speed', 1.0)))
        FR[0] = fr
        act = key_clip(name, fr, lambda f, L=L, pr=spec.get('proc', []): apply_proc(pose_at(L, f), pr, f), spec.get('amp'), spec.get('even', False), spec.get('tame', C.get('tame')), spec.get('grip', C.get('grip')))
    made.append(act); print('CLIP', name, int(act.frame_range[1]))
# ---- 贴地：逐帧算变形后网格的最低点，pin=最低点始终贴地（走、待机），nosink=只把陷进地面的部分抬起来（跑、跳）
GR = C.get('ground', {})
if GR:
    dg = bpy.context.evaluated_depsgraph_get()
    hr = ad.bones['hips'].matrix_local.to_3x3().inverted()
    for act in made:
        mode_ = GR.get(act.name)
        if not mode_: continue
        arm.animation_data.action = act
        try: arm.animation_data.action_slot = act.slots[0]
        except Exception: pass
        f1 = int(act.frame_range[1]); fix = []
        for f in range(0, f1 + 1):
            bpy.context.scene.frame_set(f); dg.update()
            ev = body.evaluated_get(dg); m = ev.to_mesh(); nv = len(m.vertices)
            co = np.empty(nv * 3); m.vertices.foreach_get('co', co); ev.to_mesh_clear()
            mz = float((body.matrix_world.to_3x3() @ Vector((0, 0, 1))).z) * co.reshape(-1, 3)[:, 2].min() + body.matrix_world.translation.z
            dz = -mz if mode_ == 'pin' else max(0.0, -mz)
            fix.append((f, dz))
        if mode_ in ('nosink', 'pin') and C['clips'].get(act.name, {}).get('frames') and len(fix) > 4:
            # 循环动作：修正量做环形平滑，避免逐帧抖动
            arr = np.array([d for _, d in fix]); m_ = len(arr) - 1; base = arr[:m_]
            ker = np.exp(-0.5 * (np.arange(-4, 5) / 1.6) ** 2); ker /= ker.sum()
            sm = np.array([sum(ker[k + 4] * base[(i + k) % m_] for k in range(-4, 5)) for i in range(m_)])
            if mode_ == 'nosink': sm = sm + max(0.0, float((base - sm).max()))
            sm = np.append(sm, sm[0]); fix = [(f, float(sm[f])) for f, _ in fix]
        if mode_ == 'const':
            mx_ = max(d for _, d in fix); fix = [(f, mx_) for f, _ in fix]
        pb = arm.pose.bones['hips']
        for f, dz in fix:
            bpy.context.scene.frame_set(f)
            pb.location = pb.location + hr @ Vector((0, 0, dz)); pb.keyframe_insert('location', frame=f)
        print('GROUND', act.name, mode_, 'max fix', round(max(abs(d) for _, d in fix), 4))
    arm.animation_data.action = None
# ---- 武器：在持枪姿势下摆到右手，左手托住
if weapon:
    hold = C['weapon']
    FR[0] = 30; P = apply_proc(pose_at(hold['pose'], hold.get('t', 0.0)), hold.get('proc', []), 0)
    for b in BONES:
        arm.pose.bones[b].rotation_quaternion = P[b][0]; arm.pose.bones[b].location = P[b][1] * K
    bpy.context.view_layer.update()
    hs = arm.pose.bones['handslot.r']; R = hs.matrix.translation.copy(); Lh = arm.pose.bones['handslot.l'].matrix.translation.copy()
    me = weapon.data; n = len(me.vertices); co = np.empty(n * 3); me.vertices.foreach_get('co', co); V = co.reshape(-1, 3)
    grip = np.array(weapon['grip_world']) + np.array(hold.get('grip_adjust', [0, 0, 0]))
    c = V.mean(0); U_, S_, Vt = np.linalg.svd(V - c); a = Vt[0]
    if ((V - grip) @ a).mean() < 0: a = -a
    pr = (V - c) @ a; rear = V[pr < np.quantile(pr, .25)]
    dh = (rear - c) - np.outer((rear - c) @ a, a); u = dh.mean(0); u /= np.linalg.norm(u)
    A = Vector(hold['axis']).normalized() if 'axis' in hold else (Lh - R).normalized()
    A = (A + Vector(hold.get('axis_bias', [0, 0, 0]))).normalized()
    Uw = Vector((0, 0, -1)); Uw = (Uw - A * Uw.dot(A)).normalized()
    def frame(x, y):
        x = Vector(x).normalized(); y = Vector(y); y = (y - x * y.dot(x)).normalized(); z = x.cross(y)
        return Matrix((x, y, z)).transposed()
    Rm = frame(A, Uw) @ frame(Vector(a), Vector(u)).inverted()
    scale = hold.get('scale', 1.0)
    Vw = np.array([(Rm @ (Vector(v - grip) * scale)) + R for v in V])
    Mrest = ad.bones['handslot.r'].matrix_local; Mpose = hs.matrix
    T = Mrest @ Mpose.inverted()
    Vr = np.array([T @ Vector(v) for v in Vw]); me.vertices.foreach_set('co', Vr.reshape(-1)); me.update()
    mouth = Vector(grip) + Vector(a) * float(pr.max() - (Vector(grip) - Vector(c)).dot(Vector(a)))
    mouth_w = Rm @ ((mouth - Vector(grip)) * scale) + R
    mouth_r = T @ mouth_w
    fr_ = hold.get('support_at', 0.45); pa = pr.min() + (pr.max() - pr.min()) * fr_
    sec = V[np.abs(pr - pa) < 0.02]; cc = c + a * pa
    rad = float(np.median(np.linalg.norm((sec - cc) - np.outer((sec - cc) @ a, a), axis=1))) if len(sec) else 0.05
    sup = Vector(cc + u * rad * hold.get('support_down', 1.0))
    sup_w = Rm @ ((sup - Vector(grip)) * scale) + R
    SUP_R = T @ sup_w
    weapon.vertex_groups.clear(); g = weapon.vertex_groups.new(name='handslot.r'); g.add(list(range(n)), 1.0, 'REPLACE')
    for m in list(weapon.modifiers): weapon.modifiers.remove(m)
    weapon.parent = arm; md = weapon.modifiers.new('arm', 'ARMATURE'); md.object = arm
    bpy.context.view_layer.objects.active = arm; bpy.ops.object.mode_set(mode='EDIT')
    eb = ad.edit_bones; eb['handslot.r'].use_deform = True
    sp = eb.new('lgrip'); sp.head = SUP_R; sp.tail = SUP_R + Vector((0, 0, .03)); sp.parent = eb['handslot.r']; sp.use_deform = False
    mz = eb.new('muzzle'); mz.head = mouth_r; mz.tail = mouth_r + (T.to_3x3() @ A) * 0.05; mz.parent = eb['handslot.r']; mz.use_deform = False
    bpy.ops.object.mode_set(mode='OBJECT')
    print('WEAPON len', round(float(pr.max() - pr.min()) * scale, 3), 'mouth', [round(x, 3) for x in mouth_w])
IKC = C.get('ik_clips', [])
if weapon and IKC:
    bpy.context.view_layer.objects.active = arm; arm.select_set(True)
    bpy.ops.object.mode_set(mode='POSE')
    pb = arm.pose.bones['lowerarm.l']
    ik = pb.constraints.new('IK'); ik.target = arm; ik.subtarget = 'lgrip'; ik.chain_count = 2
    for act in made:
        if act.name not in IKC: continue
        arm.animation_data.action = act
        try: arm.animation_data.action_slot = act.slots[0]
        except Exception: pass
        f1 = int(act.frame_range[1])
        ik.influence = 1.0
        if ik.id_data.animation_data is None: pass
        kk = C.get('ik_keys', {}).get(act.name)
        if kk:
            for fr_, v_ in kk:
                ik.influence = v_; ik.keyframe_insert('influence', frame=fr_)
        for b in arm.pose.bones:
            try: b.select = True
            except Exception: pass
        bpy.ops.nla.bake(frame_start=0, frame_end=f1, only_selected=False, visual_keying=True, clear_constraints=False, use_current_action=True, bake_types={'POSE'})
        print('IK baked', act.name)
        if kk:
            try:
                for fc in [fc for l in act.layers for st in l.strips for cb in st.channelbags for fc in cb.fcurves if 'constraints' in fc.data_path]:
                    for cb in [cb for l in act.layers for st in l.strips for cb in st.channelbags]:
                        if fc in list(cb.fcurves): cb.fcurves.remove(fc)
            except Exception as e: print('IK fcurve cleanup', e)
    pb.constraints.remove(ik)
    arm.animation_data.action = None
    bpy.ops.object.mode_set(mode='OBJECT')
for pb in arm.pose.bones: pb.rotation_quaternion = Quaternion(); pb.location = Vector()
for mname, path in C.get('tex_replace', {}).items():
    m = bpy.data.materials.get(mname)
    if not m: print('TEX no material', mname); continue
    for nd in m.node_tree.nodes:
        if nd.type == 'TEX_IMAGE':
            img = bpy.data.images.load(path); img.pack(); nd.image = img; print('TEX replaced', mname)
# 贴图缩小
IML = {}
for m in bpy.data.materials:
    if m.node_tree and m.name in C.get('tex_limit', {}):
        for nd in m.node_tree.nodes:
            if nd.type == 'TEX_IMAGE' and nd.image: IML[nd.image.name] = C['tex_limit'][m.name]
for im in bpy.data.images:
    lim = IML.get(im.name, C.get('tex_default', 2048))
    if im.size[0] > lim: im.scale(lim, lim)
for a in list(bpy.data.actions):
    if a not in made: bpy.data.actions.remove(a)
for t in list(arm.animation_data.nla_tracks): arm.animation_data.nla_tracks.remove(t)
for act in made:
    tr = arm.animation_data.nla_tracks.new(); tr.name = act.name
    st = tr.strips.new(act.name, 0, act)
    try: st.action_slot = act.slots[0]
    except Exception: pass
bpy.context.scene.render.fps = 24
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', export_animations=True, export_animation_mode='NLA_TRACKS', export_yup=True, export_apply=False, export_skins=True, export_image_format='AUTO', export_def_bones=False)
print('COMPOSE done', OUT)
