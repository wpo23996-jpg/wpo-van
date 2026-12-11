# weapon.py -- name weapon.glb mode length out.glb
import bpy,sys,math
from mathutils import Vector,Matrix
A=sys.argv[sys.argv.index('--')+1:]; name,wf,mode,L,OUT=A[0],A[1],A[2],float(A[3]),A[4]
import os
bpy.ops.wm.open_mainfile(filepath=os.path.join(os.path.dirname(OUT),name+'.blend'))
arm=bpy.data.objects['Rig']; body=[o for o in bpy.data.objects if o.type=='MESH' and o.parent==arm][0]
before=set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=wf)
w=[o for o in bpy.data.objects if o not in before and o.type=='MESH'][0]
for o in [o for o in bpy.data.objects if o not in before and o!=w]: bpy.data.objects.remove(o)
P=[w.matrix_world@v.co for v in w.data.vertices]
lo=Vector([min(p[i] for p in P) for i in range(3)]); hi=Vector([max(p[i] for p in P) for i in range(3)])
ext=hi-lo; c=(lo+hi)/2
ax=max(range(3),key=lambda i:ext[i]); s=L/ext[ax]
HB='mixamorig:RightHand' if 'mixamorig:RightHand' in arm.data.bones else 'mixamorig:Hand.R'
b=arm.data.bones[HB]; W=arm.matrix_world
# place the weapon relative to the hand as posed in idle frame 1, then carry it back to the rest pose
ia=bpy.data.actions.get('idle'); arm.animation_data.action=ia
try: arm.animation_data.action_slot=ia.slots[0]
except Exception: pass
bpy.context.scene.frame_set(1); bpy.context.view_layer.update()
def bonemats(name):
  pb=arm.pose.bones[name]; Mp=W@pb.matrix; Mr=W@arm.data.bones[name].matrix_local
  return Mp,Mr
Mp,Mr=bonemats(HB); T=Mr@Mp.inverted()
pbn=arm.pose.bones[HB]; h0=W@pbn.head; h1=W@pbn.tail; d=(h1-h0).normalized()
GAIN=dict(x.split('=') for x in A[5:] if '=' in x)
mts=[m for m in w.data.materials if m]
if 'bright' in GAIN or 'metal' in GAIN or 'lift' in GAIN:
  import numpy as np
  for m in mts:
    for n in m.node_tree.nodes:
      if n.type=='TEX_IMAGE' and n.image:
        px=np.array(n.image.pixels[:]).reshape(-1,4); px[:,:3]=np.clip(px[:,:3]*float(GAIN.get('bright',1)),0,1); la=float(GAIN.get('lift',0)); px[:,:3]=px[:,:3]*(1-la)+la*np.array([0.86,0.86,0.88]); n.image.pixels=px.ravel().tolist(); n.image.pack()
      if n.type=='BSDF_PRINCIPLED' and 'metal' in GAIN:
        n.inputs['Metallic'].default_value=float(GAIN['metal']); n.inputs['Roughness'].default_value=0.35
if mode in ('glove','glove2'):   # long axis z along hand direction, centered a bit past the wrist
  R=Vector((0,0,1)).rotation_difference(d).to_matrix()@(Matrix.Rotation(math.pi,3,'X') if 'flip' in GAIN else Matrix.Identity(3)); ctr=h0+d*float(GAIN.get('gc',L*0.45)); pivot=c
elif mode=='hold':  # upright object in fist (can)
  R=Matrix.Identity(3); ctr=h1+d*0.01; pivot=c
elif mode=='cane':  # vertical, top 15% at the hand
  fl=min((W@bb.head_local).z for bb in arm.data.bones); s=max(0.05,h1.z-fl)/(ext.z*0.88); print('CANE len',round(s*ext.z,3),'hand',round(h1.z,3),'floor',round(fl,3))
  R=Matrix.Identity(3); pivot=Vector((c.x,c.y,hi.z-ext.z*0.12)); ctr=h1
elif mode in ('wand','scoop','tray'):  # upright, grip near the bottom at the fist
  R0={'wand':Matrix.Identity(3),'scoop':Matrix.Rotation(math.radians(90),3,'X'),'tray':Matrix.Rotation(math.radians(90),3,'Y')}[mode]
  Q=[R0@(p-c) for p in P]; ql=Vector([min(q[i] for q in Q) for i in range(3)]); qh=Vector([max(q[i] for q in Q) for i in range(3)])
  R=Matrix.Rotation(math.radians(float(GAIN.get('tilt',0))),3,'X')@Matrix.Rotation(math.radians(float(GAIN.get('tiltz',0))),3,'Z')@R0; pivot=c+R0.inverted()@Vector(((ql.x+qh.x)/2,(ql.y+qh.y)/2,ql.z+(qh.z-ql.z)*0.14)); ctr=h1
elif mode=='torch': # nozzle forward (-Y), grip at hand
  R=Matrix.Rotation(math.radians(float(GAIN.get('tz',-90))),3,'Z'); pivot=Vector((c.x+ext.x*0.12,c.y,lo.z+ext.z*float(GAIN.get('gz',0.35)))); ctr=h1
Wi=body.matrix_world.inverted()
if mode=='glove2':
  pass
if mode in ('glove','glove2'):
  import bmesh as _bm
  _b=_bm.new(); _b.from_mesh(w.data); _bm.ops.remove_doubles(_b,verts=_b.verts,dist=1e-5)
  _r=_bm.ops.holes_fill(_b,edges=_b.edges,sides=0); _b.to_mesh(w.data); _b.free(); w.data.update(); print('CAPPED',len(_r['faces']))
  P=[w.matrix_world@v.co for v in w.data.vertices]
for v,p in zip(w.data.vertices,P):
  v.co=Wi@(T@(ctr+R@((p-pivot)*s)))
if mode in ('glove','glove2'):
  # shrink the bare hand (and fingers) toward the wrist so it sits inside the glove
  Bi=body.matrix_world.inverted()
  for hn in ([HB,HB.replace('Right','Left').replace('.R','.L')] if mode=='glove2' else [HB]):
    ids=[g.index for g in body.vertex_groups if g.name==hn or (g.name.startswith(hn) and g.name!=hn) or (hn.endswith('Hand') and g.name.startswith(hn))]
    hb_=arm.data.bones[hn]; wr=Bi@(W@hb_.head_local); tp=Bi@(W@hb_.tail_local); cc=wr+(tp-wr)*0.5
    for v in body.data.vertices:
      if sum(g.weight for g in v.groups if g.group in ids)>0.4: v.co=cc+(v.co-cc)*0.45
w.matrix_world=body.matrix_world.copy()
g=w.vertex_groups.new(name=HB); g.add(list(range(len(w.data.vertices))),1.0,'REPLACE')
if mode=='glove2':
  HL=HB.replace('Right','Left').replace('.R','.L'); Mp2,Mr2=bonemats(HL); T2=Mr2@Mp2.inverted(); pl=arm.pose.bones[HL]; l0=W@pl.head; l1=W@pl.tail; dl=(l1-l0).normalized()
  w2=w.copy(); w2.data=w.data.copy(); bpy.context.scene.collection.objects.link(w2)
  Rl=Vector((0,0,1)).rotation_difference(dl).to_matrix()@(Matrix.Rotation(math.pi,3,'X') if 'flip' in GAIN else Matrix.Identity(3)); cl=l0+dl*float(GAIN.get('gc',L*0.45))
  for v,p in zip(w2.data.vertices,P):
    q=(p-pivot)*s; q.x=-q.x; v.co=Wi@(T2@(cl+Rl@q))
  import bmesh; bm=bmesh.new(); bm.from_mesh(w2.data); bmesh.ops.reverse_faces(bm,faces=bm.faces); bm.to_mesh(w2.data); bm.free()
  w2.vertex_groups.clear(); g2=w2.vertex_groups.new(name=HL); g2.add(list(range(len(w2.data.vertices))),1.0,'REPLACE')
for o in bpy.data.objects: o.select_set(False)
if mode=='glove2': w2.select_set(True)
w.select_set(True); body.select_set(True); bpy.context.view_layer.objects.active=body; bpy.ops.object.join()
bpy.context.scene.frame_set(1)
print('WEAPON',name,mode,round(s,3))
bpy.ops.wm.save_as_mainfile(filepath=OUT.replace('.glb','_w.blend'))
for o in bpy.data.objects: o.select_set(o.type in ('MESH','ARMATURE'))
bpy.ops.export_scene.gltf(filepath=OUT,use_selection=True,export_animation_mode='ACTIONS',export_force_sampling=True,export_image_format='JPEG',export_jpeg_quality=90)
