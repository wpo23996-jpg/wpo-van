# 捏角色零件模型（第二版）：KayKit 冒险者 2.0 + 神秘月度角色（都是 CC0、同一副 Rig_Medium 骨架）
# 所有零件合到一副骨架上，帽子/眼镜这类头饰改成刚体挂 head 骨，走跑按着地脚重新配时间，导出 GLB + 零件清单 cc_meta.json
import bpy, sys, os, json, collections, colorsys
argv = sys.argv[sys.argv.index('--')+1:]
K = argv[0]; OUT = argv[1]; META = argv[2]
AN = K + '/character-animations-1.1/Animations/gltf/Rig_Medium/'
A2 = K + '/adventurers-2.0/Characters/gltf/'
M4 = K + '/mystery-monthly-series-4/'; M5 = K + '/mystery-monthly-series-5/'; M6 = K + '/mystery-monthly-series-6/'
CHARS = [A2 + c + '.glb' for c in ['Knight','Barbarian','Druid','Engineer','Mage','Ranger','Rogue','Rogue_Hooded']] + [
 M4 + '10 - April 2024 - Paladin/characters/gltf/Paladin_with_Helmet.glb',
 M4 + '10 - April 2024 - Paladin/characters/gltf/Paladin.glb',
 M4 + '11 - May 2024 - Clown/characters/Clown.glb',
 M4 + '12 - June 2024 - Robot/characters/Robot_One.glb',
 M4 + '12 - June 2024 - Robot/characters/Robot_Two.glb',
 M4 + '2 - August 2023 - Driver/character/gltf/Driver.glb',
 M4 + '3 - September 2023 - Monster Costume/character/gltf/MonsterCostume.glb',
 M4 + '3 - September 2023 - Monster Costume/character/gltf/Monster.glb',
 M4 + '6 - December 2023 - Action Figure/character/gltf/ActionFigure.glb',
 M4 + '7 - January 2024 - Space Ranger/character/SpaceRanger_FlightMode.glb',
 M4 + '8 - February 2024 - Ninja/character/Ninja.glb',
 M4 + '9 - March 2024 - Survivalist/character/Survivalist.glb',
 M5 + '10 - April 2025 - Protagonists/characters/Protagonist_A.glb',
 M5 + '10 - April 2025 - Protagonists/characters/Protagonist_B.glb',
 M5 + '11 - May 2025 - Hiker/characters/Hiker.glb',
 M5 + '12 - June 2025 - Tiefling/characters/Tiefling.glb',
 M5 + '2 - August 2024 - Superhero/characters/Superhero.glb',
 M5 + '4 - October 2024 - Vampire/characters/Vampire.glb',
 M5 + '5 - November 2024 - Witch/characters/Witch.glb',
 M5 + '6 - December 2024 - Helpers/characters/Helper_A.glb',
 M5 + '6 - December 2024 - Helpers/characters/Helper_B.glb',
 M5 + '8 - February 2025 - Caveman/characters/Caveman.glb',
 M6 + '1 - July 2025 - Lorekeeper/characters/Lorekeeper.glb',
 M6 + '10 - April 2026 - Marksman/characters/Marksman.glb',
 M6 + '11 - May 2026 - Magical Girl/characters/MagicalGirl.glb',
 M6 + '12 - June 2026 - Farmers/characters/Farmer_A.glb',
 M6 + '12 - June 2026 - Farmers/characters/Farmer_B.glb',
 M6 + '3 - September 2025 - Cleric/characters/Cleric.glb',
 M6 + '5 - November 2025 - Plant Warrior/characters/PlantWarrior.glb',
 M6 + '6 - December 2025 - Toy Soldier/characters/ToySoldier.glb',
 M6 + '9 - March 2026 - Avian Swordsman/characters/AvianSwordsman.glb',
 # 第三版（2026-12-11 用户要素材多很多）：同一副 Rig_Medium 的其余角色（机甲兵 CombatMech 头盔像知名机器人动画，不收；BlackKnight、FrostGolem、Clanker、OrcBrute、Monstrosity、4GTN 是别的骨架；OrcRaider 没贴图；Animatronic 像别家恐怖游戏）
 M4 + '4 - October 2023 - Werewolf/characters/gltf/Werewolf_Man.glb',
 M4 + '4 - October 2023 - Werewolf/characters/gltf/Werewolf_Wolf.glb',
 M6 + '8 - February 2026 - Hoarder/characters/Hoarder.glb',
]
SKIP = {'Marksman_Body_GhillieSuit','Marksman_Head_GhillieSuit','Marksman_FaceNet','ActionFigure_Cigar','Cleric_HolyWater','Lorekeeper_Backpack'}
HEADWEAR = ('Hat','Helmet','Visor','Glasses','Sunglasses','Goggles','Headband','Mask','NightvisionGoggles','BearHat','FaceMask')
bpy.ops.wm.read_factory_settings(use_empty=True)

def imp(p):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=p)
    return [o for o in bpy.data.objects if o not in before]

master = None
rest = {}
seen = set()
for path in CHARS:
    objs = imp(path)
    arm = [o for o in objs if o.type == 'ARMATURE'][0]
    if master is None:
        master = arm; master.name = 'Rig_Medium'
        rest = {b.name: b.head_local.copy() for b in master.data.bones}
    else:
        diff = max((b.head_local - rest[b.name]).length for b in arm.data.bones if b.name in rest)
        if diff > 0.01:
            print('RESTDIFF', os.path.basename(path), round(diff, 3))
    for o in objs:
        if o.type == 'MESH' and o.parent is arm and o.name not in SKIP and o.name.split('.')[0] not in seen:
            seen.add(o.name)
            mw = o.matrix_world.copy(); o.parent = master; o.matrix_world = mw
            for m in o.modifiers:
                if m.type == 'ARMATURE': m.object = master
    names = [o.name for o in objs]
    for nm in names:
        o = bpy.data.objects.get(nm)
        if o is None or o is master or o is arm: continue
        if o.parent is not master:
            bpy.data.objects.remove(o, do_unlink=True)
    if arm is not master:
        bpy.data.objects.remove(arm, do_unlink=True)
for o in list(bpy.data.objects):
    if o.type == 'MESH' and ('.' in o.name or o.parent is not master):
        bpy.data.objects.remove(o, do_unlink=True)

meshes = {o.name: o for o in bpy.data.objects if o.type == 'MESH'}
# ---- 零件分类
def suffix_of(n):
    for s in ('ArmLeft','ArmRight','LegLeft','LegRight','Body','Chest','Head'):
        if n.endswith('_' + s): return s, n[:-len(s)-1]
    return None, n
meta = {'heads': [], 'bodies': [], 'legs': [], 'headwear': [], 'back': [], 'masks': {}}
for n in sorted(meshes):
    s, pre = suffix_of(n)
    if s == 'Head': meta['heads'].append({'id': pre, 'mesh': n})
    elif s in ('Body', 'Chest'):
        arms = [pre + '_ArmLeft', pre + '_ArmRight']
        if all(a in meshes for a in arms): meta['bodies'].append({'id': pre, 'meshes': [n] + arms})
    elif s == 'LegLeft' and pre + '_LegRight' in meshes:
        meta['legs'].append({'id': pre, 'meshes': [n, pre + '_LegRight']})
# 头饰（刚体挂头）和背饰
hb = master.data.bones['head']
used = set(x['mesh'] for x in meta['heads'])
for b in meta['bodies'] + meta['legs']: used |= set(b['meshes'])
groups = collections.OrderedDict()
for n in sorted(meshes):
    if n in used: continue
    o = meshes[n]
    vg = {g.index: g.name for g in o.vertex_groups}
    names = set()
    for v in o.data.vertices:
        for g in v.groups:
            if g.weight > 0.01: names.add(vg[g.group])
    is_hw = any(n.endswith(h) or ('_' + h + '_') in n for h in HEADWEAR) and names <= {'head'}
    if is_hw:
        for m in list(o.modifiers):
            if m.type == 'ARMATURE': o.modifiers.remove(m)
        o.vertex_groups.clear()
        mw = o.matrix_world.copy()
        bm = master.matrix_world @ hb.matrix_local
        o.parent = master; o.parent_type = 'BONE'; o.parent_bone = 'head'
        o.data.transform(bm.inverted() @ mw)
        o.matrix_world = bm
        key = n.replace('_HelmetVisor', '_Helmet').replace('_Helmet_Visor', '_Helmet')
        groups.setdefault(('hw', key), []).append(n)
    else:
        pre = n.split('_')[0]
        key = n
        for w in ('WingLeft', 'WingRight', 'JetPack_WingLeft', 'JetPack_WingRight'):
            if n.endswith('_' + w):
                key = n[:-len(w) - 1] + ('_Jetpack' if 'JetPack' in w else '_Wings')
        groups.setdefault(('bk', key), []).append(n)
for (kind, key), ms in groups.items():
    meta['headwear' if kind == 'hw' else 'back'].append({'id': key, 'meshes': ms})

# ---- 换色用的格子：皮肤、头发、衣服主色（按每个网格实际用到的色块面积量）
def cells_of(o):
    me = o.data; uv = me.uv_layers.active
    if uv is None or not me.materials or me.materials[0] is None: return {}, None
    tn = [n for n in me.materials[0].node_tree.nodes if n.type == 'TEX_IMAGE'] if me.materials[0].node_tree else []
    if not tn: print('NOTEX', o.name); return {}, None
    img = tn[0].image
    cnt = collections.Counter()
    for poly in me.polygons:
        u = sum(uv.data[li].uv.x for li in poly.loop_indices) / poly.loop_total
        v = sum(uv.data[li].uv.y for li in poly.loop_indices) / poly.loop_total
        cnt[min(7, int(u * 8)) + 8 * min(3, int((1 - v) * 4))] += poly.area
    tot = sum(cnt.values()) or 1
    return {c: a / tot for c, a in cnt.items()}, img
pixcache = {}
def cell_rgb(img, c):
    if img.name not in pixcache: pixcache[img.name] = (img.size[0], img.size[1], list(img.pixels[:]))
    W, H, px = pixcache[img.name]
    x = int((c % 8 + 0.5) / 8 * W); y = H - 1 - int((c // 8 + 0.5) / 4 * H)
    i = (y * W + x) * 4
    return tuple(px[i + k] ** (1 / 2.2) for k in range(3))
def skinlike(rgb):
    r, g, b = rgb
    h, l, s = colorsys.rgb_to_hls(r, g, b)
    return r > g > b and 0.02 <= h <= 0.11 and l > 0.45 and 0.25 < s < 0.95 and r > 0.75
def sat(rgb):
    return colorsys.rgb_to_hls(*rgb)[2] if max(rgb) - min(rgb) > 0.08 else 0.0
for n, o in meshes.items():
    cw, img = cells_of(o)
    if img is None: continue
    skin = [c for c in cw if skinlike(cell_rgb(img, c))]
    s, pre = suffix_of(n)
    hair = []; outfit = []
    if s == 'Head':
        cand = [(a, c) for c, a in cw.items() if c not in skin and sum(cell_rgb(img, c)) > 0.25]
        cand.sort(reverse=True)
        if cand: hair = [cand[0][1]]
    cand = [(a, c) for c, a in cw.items() if c not in skin and c not in hair and a > 0.10 and sat(cell_rgb(img, c)) > 0.12]
    cand.sort(reverse=True)
    outfit = [c for a, c in cand[:2]]
    meta['masks'][n] = {'skin': sum(1 << c for c in skin), 'hair': sum(1 << c for c in hair), 'outfit': sum(1 << c for c in outfit)}

# ---- 动作
keep = {
 'idle':'Idle_A', 'idle_b':'Idle_B', 'walk':'Walking_A', 'walk_b':'Walking_B', 'walk_c':'Walking_C',
 'run':'Running_A', 'run_b':'Running_B', 'hit':'Hit_A', 'hit_b':'Hit_B', 'die':'Death_A', 'cheer':'Cheering', 'wave':'Waving',
 'atk_1h':'Melee_1H_Attack_Slice_Diagonal', 'atk_1h_chop':'Melee_1H_Attack_Chop', 'atk_1h_stab':'Melee_1H_Attack_Stab',
 'atk_2h':'Melee_2H_Attack_Slice', 'atk_2h_chop':'Melee_2H_Attack_Chop', 'atk_punch':'Melee_Unarmed_Attack_Punch_A',
 'atk_shoot1h':'Ranged_1H_Shoot', 'atk_shoot2h':'Ranged_2H_Shoot', 'atk_magic':'Ranged_Magic_Shoot', 'atk_throw':'Throw',
 'idle_2h':'Melee_2H_Idle', 'idle_unarmed':'Melee_Unarmed_Idle', 'idle_aim2h':'Ranged_2H_Aiming',
 'run_rifle':'Running_HoldingRifle', 'jump':'Jump_Full_Short', 'spawn':'Spawn_Ground', 'interact':'Interact',
}
srcmap = {}
for f in sorted(os.listdir(AN)):
    if not f.endswith('.glb'): continue
    before = set(bpy.data.actions)
    objs = imp(AN + f)
    for a in bpy.data.actions:
        if a not in before: srcmap[a.name] = a; a.use_fake_user = True
    for o in objs: bpy.data.objects.remove(o, do_unlink=True)
final = []
for dst, src in keep.items():
    a = srcmap.get(src)
    if a is None: print('MISSING', src); continue
    a.name = dst; final.append(a)
for a in list(bpy.data.actions):
    if a not in final: bpy.data.actions.remove(a)
master.animation_data_create()
exec(open(os.path.join(os.path.dirname(__file__), 'retime_part.py')).read())
for i, a in enumerate(list(final)):
    if a.name in ('walk', 'run', 'walk_b', 'run_b'):
        final[i] = retime(a)
master.animation_data.action = None
for b in master.pose.bones:
    b.location = (0, 0, 0); b.rotation_quaternion = (1, 0, 0, 0); b.scale = (1, 1, 1)
for a in final:
    tr = master.animation_data.nla_tracks.new(); tr.name = a.name
    tr.strips.new(a.name, int(a.frame_range[0]), a); tr.mute = True
master.animation_data.action = None
json.dump(meta, open(META, 'w'), ensure_ascii=False, indent=1)
print('COUNTS', {k: len(v) for k, v in meta.items()})
bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', export_animation_mode='NLA_TRACKS', export_force_sampling=True, export_optimize_animation_size=False)
