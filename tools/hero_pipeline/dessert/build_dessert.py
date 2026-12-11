# build_dessert.py -- name fix(0/1) out.glb : rigged body + head + hawk_hood anims retargeted -> game glb (height 1.0)
import bpy,sys,math
from mathutils import Vector,Matrix,Quaternion
A=sys.argv[sys.argv.index('--')+1:]; name=A[0]; FIX=A[1]=='1'; OUT=A[2]; RIGDIR=A[3] if len(A)>3 else '/tmp/rig'; REW='rew' in A[4:]; ROT='rot' in A[4:]
SRC='/home/user/wpo-van/assets/zt/heroes/hawk_hood/hawk_hood.glb'
P='mixamorig:'
k=float(open(f'/mnt/project-files/zt_dessert/split/{name}_body_scale.txt').read().split()[3])
def bbox(objs):
  pts=[o.matrix_world@v.co for o in objs for v in o.data.vertices]
  return Vector((min(p.x for p in pts),min(p.y for p in pts),min(p.z for p in pts))),Vector((max(p.x for p in pts),max(p.y for p in pts),max(p.z for p in pts)))
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=f'/mnt/project-files/zt_dessert/mixamo_upload/{name}_body_mixamo.fbx')
up=[o for o in bpy.context.scene.objects if o.type=='MESH']; a0,a1=bbox(up)
for o in list(bpy.context.scene.objects): bpy.data.objects.remove(o)
for a in list(bpy.data.actions): bpy.data.actions.remove(a)
bpy.ops.import_scene.fbx(filepath=f'{RIGDIR}/{name}_body_mixamo_rigged.fbx')
arm=[o for o in bpy.context.scene.objects if o.type=='ARMATURE'][0]; arm.name='Rig'
body=[o for o in bpy.context.scene.objects if o.type=='MESH'][0]; body.name=name+'_body'
if arm.animation_data: arm.animation_data.action=None
if REW:
  body.vertex_groups.clear()
  for md in list(body.modifiers): body.modifiers.remove(md)
  mw_=body.matrix_world.copy(); body.parent=None; body.matrix_world=mw_
  for o in bpy.context.scene.objects: o.select_set(False)
  body.select_set(True); arm.select_set(True); bpy.context.view_layer.objects.active=arm
  bpy.ops.object.parent_set(type='ARMATURE_AUTO')
  print('REWEIGHTED',len(body.vertex_groups))
for a in list(bpy.data.actions): bpy.data.actions.remove(a)
import os
_tp=f'/mnt/project-files/zt_dessert/split/{name}_tex_v2.png'
img=bpy.data.images.load(_tp if os.path.exists(_tp) else f'/mnt/project-files/zt_dessert/split/{name}_tex.png'); img.pack()
mt=bpy.data.materials.new(name+'_mat'); mt.use_nodes=True; nt=mt.node_tree; tx=nt.nodes.new('ShaderNodeTexImage'); tx.image=img
bs=nt.nodes['Principled BSDF']; nt.links.new(tx.outputs[0],bs.inputs[0]); bs.inputs['Roughness'].default_value=0.6
body.data.materials.clear(); body.data.materials.append(mt)
b0,b1=bbox([body]); s=(b1.z-b0.z)/(a1.z-a0.z)
bpy.ops.import_scene.gltf(filepath=f'/mnt/project-files/zt_dessert/split/{name}_head.glb')
head=[o for o in bpy.context.scene.objects if o.type=='MESH' and o!=body][0]; head.name=name+'_head'
hm=bpy.data.materials.new(name+'_head_mat'); hm.use_nodes=True; n2=hm.node_tree; t2=n2.nodes.new('ShaderNodeTexImage'); t2.image=img
b2=n2.nodes['Principled BSDF']; n2.links.new(t2.outputs[0],b2.inputs[0]); b2.inputs['Roughness'].default_value=0.5
head.data.materials.clear(); head.data.materials.append(hm)
for v in head.data.vertices:
  p=(head.matrix_world@v.co)*k
  v.co=Vector((b0.x+(p.x-a0.x)*s, b0.y+(p.y-a0.y)*s, b0.z+(p.z-a0.z)*s))
for o in list(bpy.context.scene.objects):
  if o.type=='EMPTY': bpy.data.objects.remove(o)
head.parent=None; head.matrix_world=Matrix.Identity(4)
if 'smoothback' in A[4:]:
  import bmesh
  head.data.update(); hz=[v.co.z for v in head.data.vertices]; hz0_,hz1_=min(hz),max(hz)
  bk=-1 if not FIX else 1
  bm=bmesh.new(); bm.from_mesh(head.data); bmesh.ops.remove_doubles(bm,verts=bm.verts,dist=0.0015); bm.normal_update()
  sel=[v for v in bm.verts if v.normal.y*bk>0.35 and 0.12<(v.co.z-hz0_)/(hz1_-hz0_)<0.78]
  sel=[v for v in sel if not v.is_boundary and all(not e.is_boundary for e in v.link_edges)]
  for _ in range(12): bmesh.ops.smooth_vert(bm,verts=sel,factor=0.5,use_axis_x=True,use_axis_y=True,use_axis_z=True)
  bm.to_mesh(head.data); bm.free(); print('SMOOTHBACK',len(sel))
if FIX:
  hp=arm.matrix_world@arm.data.bones[P+'Hips'].head_local
  for ob in (body,head):
    Mi=ob.matrix_world.inverted()
    for v in ob.data.vertices:
      w=ob.matrix_world@v.co; v.co=Mi@Vector((2*hp.x-w.x,2*hp.y-w.y,w.z))
  for t in (('Left','TMPL'),('Right','Left'),('TMPL','Right')):
    for g in body.vertex_groups:
      if t[0] in g.name: g.name=g.name.replace(t[0],t[1])
  body.data.update(); head.data.update()
bpy.context.view_layer.update()
# seal the neck seam: body verts in the jagged cut zone move rigidly with the head, blend below
hz0=min((head.matrix_world@v.co).z for v in head.data.vertices); BH=bbox([body]); band=0.07*(BH[1].z-BH[0].z)
HG=body.vertex_groups.get(P+'Head') or body.vertex_groups.new(name=P+'Head'); nseal=0
for v in body.data.vertices:
  z=(body.matrix_world@v.co).z
  if z<=hz0-band: continue
  t=min(1.0,(z-(hz0-band))/band); t=t*t*(3-2*t)
  for ge in v.groups:
    if ge.group!=HG.index: ge.weight*=(1-t)
  cur=next((ge.weight for ge in v.groups if ge.group==HG.index),0.0)
  HG.add([v.index],cur*(1-t)+t,'REPLACE'); nseal+=1
print('SEALED',nseal,'hz0',hz0)
_sk=next((x[6:] for x in A[4:] if x.startswith('skirt=')),None)
if _sk:
  # skirt: hand most thigh weight to the hips inside the skirt band so the hem doesn't shred when legs swing
  z0f,z1f,fr=[float(x) for x in _sk.split(',')]
  HZ=body.vertex_groups.get(P+'Hips'); LG=[g.index for g in body.vertex_groups if any(k in g.name for k in ('UpperLeg','UpLeg','Thigh'))]
  BZ0,BZ1=BH[0].z,BH[1].z; nsk=0
  for v in body.data.vertices:
    zf=((body.matrix_world@v.co).z-BZ0)/(BZ1-BZ0)
    if zf<z0f-0.06 or zf>z1f: continue
    t=min(1.0,max(0.0,(zf-(z0f-0.06))/0.06))*fr
    mv=0.0
    for ge in v.groups:
      if ge.group in LG: mv+=ge.weight*t; ge.weight*=(1-t)
    if mv>0:
      cur=next((ge.weight for ge in v.groups if ge.group==HZ.index),0.0); HZ.add([v.index],cur+mv,'REPLACE'); nsk+=1
  print('SKIRT',nsk)
# skin the head rigidly to the Head bone and join into the body mesh
mw=head.matrix_world.copy(); bi=body.matrix_world.inverted()
for v in head.data.vertices: v.co=bi@(mw@v.co)
head.matrix_world=body.matrix_world.copy()
g=head.vertex_groups.new(name=P+'Head'); g.add(list(range(len(head.data.vertices))),1.0,'REPLACE')
for o in bpy.context.scene.objects: o.select_set(False)
head.select_set(True); body.select_set(True); bpy.context.view_layer.objects.active=body
bpy.ops.object.join(); head=body
if ROT:
  arm.matrix_world=Matrix.Rotation(math.pi,4,'Z')@arm.matrix_world; bpy.context.view_layer.update()
# jelly punch: disconnect bones so the punching arm can stretch (location keys)
for o in bpy.context.scene.objects: o.select_set(False)
arm.select_set(True); bpy.context.view_layer.objects.active=arm
bpy.ops.object.mode_set(mode='EDIT')
for eb in arm.data.edit_bones: eb.use_connect=False
bpy.ops.object.mode_set(mode='OBJECT')
# ---- source anims
before=set(bpy.data.objects); acts_before=set(bpy.data.actions)
MX='mx' in A[4:]
EXT=next((x[4:] for x in A[4:] if x.startswith('src=')),None)
KKD='/tmp/anpk/16_KayKit-CharacterAnimations/KayKit_Character_Animations_1.1/Animations/gltf/Rig_Medium/'
UAD='/tmp/anpk/18_Quaternius-UniversalAnimationLibrary/Universal Animation Library[Standard]/Unreal-Godot/UAL1_Standard.glb'
EXTSET={'kk':[('idle',KKD+'Rig_Medium_CombatMelee.glb','Melee_Unarmed_Idle'),('lobby_idle',KKD+'Rig_Medium_General.glb','Idle_A'),('walk',KKD+'Rig_Medium_MovementBasic.glb','Walking_A'),('run',KKD+'Rig_Medium_MovementBasic.glb','Running_A'),('attack',KKD+'Rig_Medium_CombatMelee.glb','Melee_Unarmed_Attack_Punch_A'),('hit',KKD+'Rig_Medium_General.glb','Hit_A'),('die',KKD+'Rig_Medium_General.glb','Death_A')],
 'ual':[('idle',UAD,'Idle_Loop'),('lobby_idle',UAD,'Idle_Talking_Loop'),('walk',UAD,'Walk_Loop'),('run',UAD,'Jog_Fwd_Loop'),('attack',UAD,'Punch_Cross'),('hit',UAD,'Hit_Chest'),('die',UAD,'Death01')]}
SMAP={}
if EXT=='kk':
  SMAP={'Hips':'hips','Spine':'spine','Spine1':'chest','Head':'head'}
  for S_,x in (('Left','l'),('Right','r')):
    SMAP.update({S_+'Arm':'upperarm.'+x,S_+'ForeArm':'lowerarm.'+x,S_+'Hand':'wrist.'+x,S_+'UpLeg':'upperleg.'+x,S_+'Leg':'lowerleg.'+x,S_+'Foot':'foot.'+x,S_+'ToeBase':'toes.'+x})
elif EXT=='ual':
  SMAP={'Hips':'pelvis','Spine':'spine_01','Spine1':'spine_02','Spine2':'spine_03','Neck':'neck_01','Head':'Head'}
  for S_,x in (('Left','l'),('Right','r')):
    SMAP.update({S_+'Shoulder':'clavicle_'+x,S_+'Arm':'upperarm_'+x,S_+'ForeArm':'lowerarm_'+x,S_+'Hand':'hand_'+x,S_+'UpLeg':'thigh_'+x,S_+'Leg':'calf_'+x,S_+'Foot':'foot_'+x,S_+'ToeBase':'ball_'+x})
MXSET=[('idle','Bouncing_Fight_Idle'),('lobby_idle','Happy_Idle'),('walk','Happy_Walk'),('run','Fast_Run'),('run_goofy','Goofy_Running'),
  ('attack','Cross_Punch'),('attack2','Hook_Punch'),('hit','Hit_Reaction'),('die','Dying'),('cheer','Cheering'),('victory','Victory'),('dance','Silly_Dancing')]
if EXT:
  SA=[]; src=None; new=[]
  for gn,fp,an in EXTSET[EXT]:
    b4=set(bpy.data.objects); a4=set(bpy.data.actions)
    bpy.ops.import_scene.gltf(filepath=fp)
    nn=[o for o in bpy.data.objects if o not in b4]; na={a.name:a for a in bpy.data.actions if a not in a4}
    if src is None:
      new=nn; src=[o for o in nn if o.type=='ARMATURE'][0]
    else:
      for o in nn: bpy.data.objects.remove(o)
    act=na.get(an) or next(a for a in bpy.data.actions if a.name==an or a.name.startswith(an+'.'))
    c=act.copy(); c.name=gn+'.001'; SA.append(c)
  src.animation_data.action=None
  for o in new:
    if o.type=='MESH': o.hide_render=True
elif MX:
  SA=[]
  for k,(gn,fn) in enumerate(MXSET):
    b4=set(bpy.data.objects); a4=set(bpy.data.actions)
    bpy.ops.import_scene.fbx(filepath=f'/tmp/mxa/{fn}.fbx')
    nn=[o for o in bpy.data.objects if o not in b4]; na=[a for a in bpy.data.actions if a not in a4]
    act=na[0]; act.name=gn+'.001'; SA.append(act)
    if k==0:
      new=nn; src=[o for o in nn if o.type=='ARMATURE'][0]
    else:
      for o in nn: bpy.data.objects.remove(o)
  src.animation_data.action=None
else:
  bpy.ops.import_scene.gltf(filepath=SRC)
  new=[o for o in bpy.data.objects if o not in before]
  src=[o for o in new if o.type=='ARMATURE'][0]
  SA=[a for a in bpy.data.actions if a not in acts_before]
for o in new:
  if o.type=='MESH': o.hide_render=True; o.hide_viewport=True
def use(ob,act,f):
  if ob.animation_data is None: ob.animation_data_create()
  ob.animation_data.action=act
  try: ob.animation_data.action_slot=act.slots[0]
  except Exception: pass
  bpy.context.scene.frame_set(int(f))
def rotq(M): return M.to_3x3().normalized().to_quaternion()
SW=src.matrix_world; TW=arm.matrix_world
qSW=rotq(SW); qTW=rotq(TW)
MAP={}
for side,S_ in ((('L','Right'),('R','Left')) if ROT else (('L','Left'),('R','Right'))):
  MAP.update({f'Shoulder.{side}':f'{S_}Shoulder',f'UpperArm.{side}':f'{S_}Arm',f'ForeArm.{side}':f'{S_}ForeArm',f'Hand.{side}':f'{S_}Hand',
    f'UpperLeg.{side}':f'{S_}UpLeg',f'LowerLeg.{side}':f'{S_}Leg',f'Foot.{side}':f'{S_}Foot',f'ToeBase.{side}':f'{S_}ToeBase'})
  for fn in ('Index','Middle','Ring','Pinky','Thumb'):
    for i in (1,2,3): MAP[f'{fn}{i}.{side}']=f'{S_}Hand{fn}{i}'
def sname(n):
  bn=n.replace(P,''); m=P+MAP.get(bn,bn)
  if EXT: return SMAP.get(m.replace(P,''),'__none__')
  return m
names=[b.name for b in arm.data.bones if sname(b.name) in src.data.bones]
order=[b.name for b in arm.data.bones]  # bones listed parents-first
# rest world rotations
src.data.pose_position='REST'; bpy.context.view_layer.update()
qSr={n:qSW@rotq(src.data.bones[sname(n)].matrix_local) for n in names}
qTr={n:qTW@rotq(arm.data.bones[n].matrix_local) for n in names}
dS={n:(qSW@rotq(src.data.bones[sname(n)].matrix_local))@Vector((0,1,0)) for n in names}
dT={n:(qTW@rotq(arm.data.bones[n].matrix_local))@Vector((0,1,0)) for n in names}
Ralign={n:dT[n].rotation_difference(dS[n]) for n in names}
src.data.pose_position='POSE'
sh=(SW@src.data.bones[sname(P+'Hips')].head_local); th=(TW@arm.data.bones[P+'Hips'].head_local)
sgz=min((SW@b.head_local).z for b in src.data.bones); tgz=min((TW@b.head_local).z for b in arm.data.bones)
ratio=(th.z-tgz)/(sh.z-sgz)
print('RATIO',round(ratio,3))
for pb in arm.pose.bones: pb.rotation_mode='QUATERNION'
# big-head bodies: keep torso and head near upright so mocap sway doesn't read as wobbly/uncanny
ABD={'LeftArm':-18,'RightArm':18}
TAME={'Spine':0.55,'Spine1':0.55,'Spine2':0.55,'Neck':0.35,'Head':0.35}
if MX or EXT:
  _ab=float(next((x[4:] for x in A[4:] if x.startswith('abd=')),10)); ABD={'LeftArm':-_ab,'RightArm':_ab}; TAME={'Hips':0.8,'Spine':0.7,'Spine1':0.7,'Spine2':0.7,'Neck':0.4,'Head':0.35}
TB=arm.data.bones
LEGT={'lobby_idle':0.35,'idle':0.5}
for x in A[4:]:
  if x.startswith('legt='): v=float(x[5:]); LEGT={'lobby_idle':v,'idle':v+0.15}
LEGB=('LeftUpLeg','RightUpLeg','LeftLeg','RightLeg','LeftFoot','RightFoot')
FEET=[n for n in order if MAP.get(n.replace(P,''),n.replace(P,'')) in ('LeftFoot','RightFoot') or n.replace(P,'') in ('LeftFoot','RightFoot')]
restFZ=min((TW@TB[n].head_local).z for n in FEET)
print('FEET',FEET)
AKIMBO='akimbo' in A[4:]
AK={}
if AKIMBO:
  up=Vector((0,0,1))
  for side in ('Left','Right'):
    nu=next(n for n in names if MAP.get(n.replace(P,''),n.replace(P,''))==side+'Arm')
    Ls=dT[nu].normalized(); fwd=(dT[next(n for n in names if MAP.get(n.replace(P,''),n.replace(P,''))=='LeftArm')].normalized()).cross(up)
    du=(-0.72*up+0.66*Ls-0.10*fwd).normalized(); dfo=(-0.35*up+0.50*Ls+0.70*fwd).normalized()
    for part,dv in (('Arm',du),('ForeArm',dfo),('Hand',dfo)):
      n=next(x for x in names if MAP.get(x.replace(P,''),x.replace(P,''))==side+part)
      AK[n]=dT[n].rotation_difference(dv)@qTr[n]
  print('AKIMBO',list(AK))
# big heads: keep raised arms out of the head (clamp elevation, push outward); swing arms wider when walking
NOCLAMP='noclamp' in A[4:]
_up=Vector((0,0,1)); OUTV={}; ARMPART={}
for n in names:
  mn=MAP.get(n.replace(P,''),n.replace(P,''))
  for side in ('Left','Right'):
    if mn in (side+'Arm',side+'ForeArm',side+'Hand'): ARMPART[n]=(side,mn[len(side):])
for side in ('Left','Right'):
  nu=next((n for n,v in ARMPART.items() if v==(side,'Arm')),None)
  if nu: v=dT[nu].copy(); v.z=0; OUTV[side]=v.normalized()
ZMAX={'Arm':math.sin(math.radians(2)),'ForeArm':math.sin(math.radians(12)),'Hand':math.sin(math.radians(18))}
WALKABD=float(next((x[8:] for x in A[4:] if x.startswith('walkabd=')),16))
ABDX={'walk':WALKABD,'run':WALKABD,'run_goofy':WALKABD,'hit':WALKABD}
def clampq(n,qt,an):
  if NOCLAMP or n not in ARMPART: return qt
  side,part=ARMPART[n]; d=(qt@Vector((0,1,0))).normalized(); o=OUTV[side]
  if part=='Arm' and ABDX.get(an):
    ax=o.cross(_up).normalized(); g=math.radians(ABDX[an])  # rotate the arm outward about the forward axis
    qt=Quaternion(ax,-g)@qt if (Quaternion(ax,-g)@d).dot(o)>(Quaternion(ax,g)@d).dot(o) else Quaternion(ax,g)@qt
    d=(qt@Vector((0,1,0))).normalized()
  zm=ZMAX[part]
  if an not in ('cheer','victory','dance') or d.z<=zm: return qt
  h=d-_up*d.z
  if h.length<1e-4: h=o.copy()
  h=h.normalized()
  # make sure the horizontal part leans outward at least a bit so the fist clears the head
  if h.dot(o)<0.75: h=(h+o*(0.75-h.dot(o))*2.5).normalized()
  nd=(h*math.sqrt(1-zm*zm)+_up*zm).normalized()
  return d.rotation_difference(nd)@qt
for sa in SA:
  f0,f1=[int(x) for x in sa.frame_range]
  MXWIN={'attack':(28,44),'attack2':(30,46),'die':(30,84)}
  if MX and sa.name.split('.')[0] in MXWIN: f0,f1=MXWIN[sa.name.split('.')[0]]
  ta=bpy.data.actions.new(sa.name); ta.use_fake_user=True
  arm.animation_data_create(); arm.animation_data.action=ta
  for f in range(f0,f1+1):
    use(src,sa,f); bpy.context.view_layer.update()
    M={}
    for n in order:
      b=TB[n]; pb=arm.pose.bones[n]
      if n in names:
        spb=src.pose.bones[sname(n)]
        qsp=qSW@rotq(spb.matrix)
        qt=qsp@qSr[n].inverted()@Ralign[n]@qTr[n]
        _akim=AKIMBO and sa.name.split('.')[0]=='lobby_idle' and n in AK
        if _akim: qt=AK[n]
        else: qt=clampq(n,qt,sa.name.split('.')[0])
        _bn=n.replace(P,''); ab=None if _akim else ABD.get(MAP.get(_bn,_bn))
        if ab: qt=Quaternion((0,1,0),math.radians(ab))@qt
        qa=qTW.inverted()@qt
        bn_=n.replace(P,'')
        tk=0.0 if any(k in bn_ for k in ('Index','Middle','Ring','Pinky','Thumb')) else TAME.get(bn_)
        _lt=LEGT.get(sa.name.split('.')[0]) if sa.name.split('.')[0]!='die' else 0.55
        if _lt is not None and MAP.get(bn_,bn_) in LEGB: tk=_lt
        if tk is not None and not _akim:
          qr=rotq(b.matrix_local); qa=qr.slerp(qa,tk)
      else:
        qa=None
      if b.parent:
        Mp=M[b.parent.name]; rel=b.parent.matrix_local.inverted()@b.matrix_local
        base=Mp@rel
      else:
        base=b.matrix_local.copy()
      if qa is None: Mb=base
      else:
        Mb=Matrix.LocRotScale(base.to_translation(),qa,Vector((1,1,1)))
      if n==P+'Hips':
        sp=SW@(src.pose.bones[sname(n)].matrix.to_translation())
        d=(sp-sh)*ratio
        pos=TW.inverted()@(th+d); Mb=Matrix.LocRotScale(pos,Mb.to_quaternion(),Vector((1,1,1)))
      M[n]=Mb
      basis=base.inverted()@Mb if b.parent else b.matrix_local.inverted()@Mb
      pb.matrix_basis=basis
      pb.keyframe_insert('rotation_quaternion',frame=f-f0+1)
      if n==P+'Hips' and sa.name.split('.')[0] not in LEGT: pb.keyframe_insert('location',frame=f-f0+1)
    if sa.name.split('.')[0] in LEGT:
      # straightened legs: lift hips so the lower foot stays on the floor
      fz=min((TW@M[n].to_translation()).z for n in FEET)
      dz=restFZ-fz
      hn=P+'Hips'; hb=TB[hn]; Mh=M[hn].copy()
      Mh.translation=Mh.translation+TW.inverted().to_3x3()@Vector((0,0,dz))
      arm.pose.bones[hn].matrix_basis=hb.matrix_local.inverted()@Mh
      arm.pose.bones[hn].keyframe_insert('location',frame=f-f0+1)
  print('ACT',ta.name,f0,f1)
for o in new: bpy.data.objects.remove(o)
for a in SA: bpy.data.actions.remove(a)
STRETCH='nostretch' not in A[4:]
ENV={-4:0,-3:0.15,-2:0.45,-1:0.8,0:1.0,1:1.12,2:1.0,3:0.7,4:0.35,5:0.05,6:-0.08,7:-0.03,8:0}
def tname(mx):
  for b in arm.data.bones:
    bn=b.name.replace(P,'')
    if MAP.get(bn,bn)==mx: return b.name
if STRETCH and (MX or EXT):
  for an,c in (('attack',7),('attack2',7)):
    act=next((a for a in bpy.data.actions if a.name.split('.')[0]==an and a.users>=0 and a.name!=an+'.001' or a.name==an+'.002'),None)
    act=[a for a in bpy.data.actions if a.name.split('.')[0]==an and a.use_fake_user]
    if not act: continue
    act=act[0]; arm.animation_data.action=act
    try: arm.animation_data.action_slot=act.slots[0]
    except Exception: pass
    fe=tname('RightForeArm'); hd=tname('RightHand'); ua=tname('RightArm')
    k1=arm.data.bones[ua].length*1.0; k2=arm.data.bones[fe].length*0.8
    f0,f1=[int(x) for x in act.frame_range]
    for f in range(f0,f1+1):
      e=ENV.get(f-f0-c,0.0) if -4<=f-f0-c<=8 else 0.0
      for bn_,kk in ((fe,k1),(hd,k2)):
        pb=arm.pose.bones[bn_]; pb.location=(0,kk*e,0); pb.keyframe_insert('location',frame=f)
    print('STRETCH',an,fe,hd,round(k1,3),round(k2,3))
for a in bpy.data.actions:
  if MX or EXT: a.name=a.name.split('.')[0]
  elif a.name.endswith('.001'): a.name=a.name[:-4]
# scale to height 1.0 (rest)
arm.animation_data.action=None
for pb in arm.pose.bones: pb.matrix_basis=Matrix.Identity(4)
bpy.context.view_layer.update()
lo,hi=bbox([body]); kk=1.0/(hi.z-lo.z); arm.scale=arm.scale*kk; bpy.context.view_layer.update()

print('H',hi.z-lo.z,'->1.0')
bpy.ops.wm.save_as_mainfile(filepath=OUT.replace('.glb','.blend'))
for o in bpy.context.scene.objects: o.select_set(True)
bpy.ops.export_scene.gltf(filepath=OUT,export_animation_mode='ACTIONS',export_force_sampling=True,export_image_format='AUTO')
