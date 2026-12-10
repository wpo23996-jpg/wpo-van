import mathutils
def foot_pts():
    out = []
    for side in ('l', 'r'):
        f = master.pose.bones['foot.' + side]; t = master.pose.bones['toes.' + side]
        pf = f.head; pt = t.head
        out.append((pf + pt) * 0.5)
    return [p.copy() for p in out]
def use(a):
    master.animation_data.action = a
    try:
        if a.slots and master.animation_data.action_slot is None:
            master.animation_data.action_slot = a.slots[0]
    except AttributeError:
        pass
def retime(a, floor_k=0.3, strength=1.0):
    use(a)
    f0, f1 = a.frame_range
    N = 240
    pts = []
    for i in range(N + 1):
        fr = f0 + (f1 - f0) * i / N
        bpy.context.scene.frame_set(int(fr), subframe=fr - int(fr))
        pts.append(foot_pts())
    # 前后方向：两只脚 y 坐标变化幅度大的那根轴就是前后轴（KayKit 角色面朝 -Y）
    back = []
    for i in range(N):
        best = 0.0
        for k in range(2):
            low = pts[i][k].z <= pts[i][1 - k].z + 0.02
            d = pts[i + 1][k].y - pts[i][k].y   # 向后 = +y
            if low and d > best: best = d
        back.append(best)
    mean = sum(back) / N
    back = [min(b, 3.0 * mean) for b in back]
    mean = sum(back) / N
    w = [strength * max(b, floor_k * mean) + (1 - strength) * mean for b in back]
    cum = [0.0]
    for x in w: cum.append(cum[-1] + x)
    tot = cum[-1]
    # 采样所有骨骼在原时间轴上的局部姿势
    bones = master.pose.bones
    M = 600
    samp = []
    for i in range(M + 1):
        fr = f0 + (f1 - f0) * i / M
        bpy.context.scene.frame_set(int(fr), subframe=fr - int(fr))
        samp.append({b.name: (b.location.copy(), b.rotation_quaternion.copy(), b.scale.copy()) for b in bones})
    na = bpy.data.actions.new(a.name + '_rt')
    master.animation_data.action = na
    nfr = int(round(f1 - f0))
    for j in range(nfr + 1):
        target = tot * j / nfr
        # 找原时间 u 使 cum(u) = target
        lo = 0
        while lo < N - 1 and cum[lo + 1] < target: lo += 1
        seg = cum[lo + 1] - cum[lo]
        u = (lo + ((target - cum[lo]) / seg if seg > 1e-9 else 0.0)) / N
        x = u * M; i0 = min(M - 1, int(x)); fa = x - i0
        for b in bones:
            l0, q0, s0 = samp[i0][b.name]; l1, q1, s1 = samp[i0 + 1][b.name]
            b.location = l0.lerp(l1, fa); b.rotation_quaternion = q0.slerp(q1, fa); b.scale = s0.lerp(s1, fa)
            for path in ('location', 'rotation_quaternion', 'scale'):
                b.keyframe_insert(path, frame=f0 + j)
    print('RETIME', a.name, 'footy', round(min(p[0].y for p in pts),3), round(max(p[0].y for p in pts),3), 'back min/mean/max %.4f %.4f %.4f' % (min(back), mean, max(back)))
    nm = a.name
    bpy.data.actions.remove(a)
    na.name = nm
    return na
