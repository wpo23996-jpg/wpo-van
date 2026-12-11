# texfix.py -- in.blend out.png : rest-pose rules recolour the shared texture (Brulee: white feet, beige back dress)
import bpy,sys
A=sys.argv[sys.argv.index('--')+1:]
bpy.ops.wm.open_mainfile(filepath=A[0])
arm=[o for o in bpy.data.objects if o.type=='ARMATURE' and o.name=='Rig'][0]; arm.data.pose_position='REST'
o=[x for x in bpy.data.objects if x.type=='MESH' and x.parent==arm][0]
for x in bpy.data.objects:
  if x.type=='MESH' and x!=o: x.hide_render=True
bpy.context.view_layer.update()
dg=bpy.context.evaluated_depsgraph_get(); oe=o.evaluated_get(dg); me_e=oe.to_mesh()
W=o.matrix_world; R=W.to_3x3()
P=[W@v.co for v in me_e.vertices]; Nn=[(R@v.normal).normalized() for v in me_e.vertices]
zs=[p.z for p in P]; z0,z1=min(zs),max(zs); H=z1-z0; cx=sum(p.x for p in P)/len(P)
me=o.data
m1=me.color_attributes.new('feet','FLOAT_COLOR','POINT'); m2=me.color_attributes.new('back','FLOAT_COLOR','POINT'); m3=me.color_attributes.new('hb','FLOAT_COLOR','POINT')
for i,(p,n) in enumerate(zip(P,Nn)):
  f=(p.z-z0)/H
  a=1.0 if f<0.075 else 0.0
  b=1.0 if (n.y>0.2 and 0.06<f<0.47 and abs(p.x-cx)<0.17*H) else 0.0
  c=1.0 if (n.y>0.15 and f>0.52) else 0.0; m3.data[i].color=(c,c,c,1)
  m1.data[i].color=(a,a,a,1); m2.data[i].color=(b,b,b,1)
oe.to_mesh_clear()
MODE=A[2] if len(A)>2 else 'brulee'
if MODE.startswith('mulback'):
  fac,zf=map(float,MODE.split(':')[1].split(','))
  for i,(p,n) in enumerate(zip(P,Nn)):
    f=(p.z-z0)/H; c=max(0,min(1,(n.y+0.1)/0.5)) if f>zf else 0.0; m3.data[i].color=(c,c,c,1)
mats=[s.material for s in o.material_slots]
img=None
for mt in mats:
  nt=mt.node_tree; N=nt.nodes; L=nt.links
  ot=[n for n in N if n.type=='TEX_IMAGE'][0]
  if img is None: img=bpy.data.images.new('baked',*ot.image.size)
  hsv=N.new('ShaderNodeSeparateColor'); hsv.mode='HSV'; L.new(ot.outputs[0],hsv.inputs[0])
  def cmp(op,sock,val):
    m=N.new('ShaderNodeMath'); m.operation=op; m.inputs[1].default_value=val; L.new(sock,m.inputs[0]); return m.outputs[0]
  def mul(a,b):
    m=N.new('ShaderNodeMath'); m.operation='MULTIPLY'; L.new(a,m.inputs[0]); L.new(b,m.inputs[1]); return m.outputs[0]
  v1=N.new('ShaderNodeVertexColor'); v1.layer_name='feet'; v2=N.new('ShaderNodeVertexColor'); v2.layer_name='back'
  k1=mul(cmp('LESS_THAN',hsv.outputs[2],0.5),v1.outputs[0])
  k2=mul(mul(cmp('LESS_THAN',hsv.outputs[1],0.2),cmp('GREATER_THAN',hsv.outputs[2],0.66)),v2.outputs[0])
  mx=N.new('ShaderNodeMix'); mx.data_type='RGBA'; L.new(k1,mx.inputs[0]); L.new(ot.outputs[0],mx.inputs[6]); mx.inputs[7].default_value=(0.93,0.92,0.89,1)
  my=N.new('ShaderNodeMix'); my.data_type='RGBA'; L.new(k2,my.inputs[0]); L.new(mx.outputs[2],my.inputs[6]); my.inputs[7].default_value=(0.96,0.90,0.72,1)
  v3=N.new('ShaderNodeVertexColor'); v3.layer_name='hb'
  k3=mul(cmp('LESS_THAN',hsv.outputs[2],0.8),v3.outputs[0])
  mz=N.new('ShaderNodeMix'); mz.data_type='RGBA'; L.new(k3,mz.inputs[0]); L.new(my.outputs[2],mz.inputs[6]); mz.inputs[7].default_value=(0.95,0.94,0.92,1)
  if MODE.startswith('mulback'):
    br=N.new('ShaderNodeMix'); br.data_type='RGBA'; br.blend_type='MULTIPLY'; br.inputs[0].default_value=1; L.new(ot.outputs[0],br.inputs[6]); br.inputs[7].default_value=(fac,fac,fac,1)
    mz=N.new('ShaderNodeMix'); mz.data_type='RGBA'; L.new(v3.outputs[0],mz.inputs[0]); L.new(ot.outputs[0],mz.inputs[6]); L.new(br.outputs[2],mz.inputs[7])
  em=N.new('ShaderNodeEmission'); L.new(mz.outputs[2],em.inputs[0])
  out=[n for n in N if n.type=='OUTPUT_MATERIAL'][0]; L.new(em.outputs[0],out.inputs[0])
  bt=N.new('ShaderNodeTexImage'); bt.image=img; N.active=bt
sc=bpy.context.scene; sc.render.engine='CYCLES'; sc.cycles.samples=4; sc.cycles.device='CPU'; sc.render.bake.margin=8
for x in bpy.context.view_layer.objects: x.select_set(False)
o.select_set(True); bpy.context.view_layer.objects.active=o
bpy.ops.object.bake(type='EMIT')
img.filepath_raw=A[1]; img.file_format='PNG'; img.save(); print('BAKED',A[1])
