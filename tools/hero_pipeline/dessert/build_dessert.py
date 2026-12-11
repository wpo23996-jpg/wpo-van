# build_dessert.py -- name fix(0/1) out.glb : rigged body + head + hawk_hood anims retargeted -> game glb (height 1.0)
import bpy,sys,math
from mathutils import Vector,Matrix,Quaternion
A=sys.argv[sys.argv.index('--')+1:]; name=A[0]; FIX=A[1]=='1'; OUT=A[2]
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
bpy.ops.import_scene.fbx(filepath=f'/tmp/rig/{name}_body_mixamo_rigged.fbx')
arm=[o for o in bpy.context.scene.objects if o.type=='ARMATURE'][0]; arm.name='Rig'
body=[o for o in bpy.context.scene.objects if o.type=='MESH'][0]; body.name=name+'_body'
if arm.animation_data: arm.animation_data.action=None
for a in list(bpy.data.actions): bpy.data.actions.remove(a)
img=bpy.data.images.load(f'/mnt/project-files/zt_dessert/split/{name}_tex.png'); img.pack()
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
# skin the head rigidly to the Head bone and join into the body mesh
mw=head.matrix_world.copy(); bi=body.matrix_world.inverted()
for v in head.data.vertices: v.co=bi@(mw@v.co)
head.matrix_world=body.matrix_world.copy()
g=head.vertex_groups.new(name=P+'Head'); g.add(list(range(len(head.data.vertices))),1.0,'REPLACE')
for o in bpy.context.scene.objects: o.select_set(False)
head.select_set(True); body.select_set(True); bpy.context.view_layer.objects.active=body
bpy.ops.object.join(); head=body
# ---- source anims
before=set(bpy.data.objects); acts_before=set(bpy.data.actions)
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
names=[b.name for b in arm.data.bones if b.name in src.data.bones]
order=[b.name for b in arm.data.bones]  # bones listed parents-first
# rest world rotations
src.data.pose_position='REST'; bpy.context.view_layer.update()
qSr={n:qSW@rotq(src.data.bones[n].matrix_local) for n in names}
qTr={n:qTW@rotq(arm.data.bones[n].matrix_local) for n in names}
dS={n:(qSW@rotq(src.data.bones[n].matrix_local))@Vector((0,1,0)) for n in names}
dT={n:(qTW@rotq(arm.data.bones[n].matrix_local))@Vector((0,1,0)) for n in names}
Ralign={n:dT[n].rotation_difference(dS[n]) for n in names}
src.data.pose_position='POSE'
sh=(SW@src.data.bones[P+'Hips'].head_local); th=(TW@arm.data.bones[P+'Hips'].head_local)
sgz=min((SW@b.head_local).z for b in src.data.bones); tgz=min((TW@b.head_local).z for b in arm.data.bones)
ratio=(th.z-tgz)/(sh.z-sgz)
print('RATIO',round(ratio,3))
for pb in arm.pose.bones: pb.rotation_mode='QUATERNION'
TB=arm.data.bones
for sa in SA:
  f0,f1=[int(x) for x in sa.frame_range]
  ta=bpy.data.actions.new(sa.name); ta.use_fake_user=True
  arm.animation_data_create(); arm.animation_data.action=ta
  for f in range(f0,f1+1):
    use(src,sa,f); bpy.context.view_layer.update()
    M={}
    for n in order:
      b=TB[n]; pb=arm.pose.bones[n]
      if n in names:
        spb=src.pose.bones[n]
        qsp=qSW@rotq(spb.matrix)
        qt=qsp@qSr[n].inverted()@Ralign[n]@qTr[n]
        qa=qTW.inverted()@qt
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
        sp=SW@(src.pose.bones[n].matrix.to_translation())
        d=(sp-sh)*ratio
        pos=TW.inverted()@(th+d); Mb=Matrix.LocRotScale(pos,Mb.to_quaternion(),Vector((1,1,1)))
      M[n]=Mb
      basis=base.inverted()@Mb if b.parent else b.matrix_local.inverted()@Mb
      pb.matrix_basis=basis
      pb.keyframe_insert('rotation_quaternion',frame=f)
      if n==P+'Hips': pb.keyframe_insert('location',frame=f)
  print('ACT',ta.name,f0,f1)
for o in new: bpy.data.objects.remove(o)
for a in SA: bpy.data.actions.remove(a)
for a in bpy.data.actions:
  if a.name.endswith('.001'): a.name=a.name[:-4]
# scale to height 1.0 (rest)
arm.animation_data.action=None
for pb in arm.pose.bones: pb.matrix_basis=Matrix.Identity(4)
bpy.context.view_layer.update()
lo,hi=bbox([body]); kk=1.0/(hi.z-lo.z); arm.scale=arm.scale*kk; bpy.context.view_layer.update()
print('H',hi.z-lo.z,'->1.0')
bpy.ops.wm.save_as_mainfile(filepath=OUT.replace('.glb','.blend'))
for o in bpy.context.scene.objects: o.select_set(True)
bpy.ops.export_scene.gltf(filepath=OUT,export_animation_mode='ACTIONS',export_force_sampling=True,export_image_format='AUTO')
