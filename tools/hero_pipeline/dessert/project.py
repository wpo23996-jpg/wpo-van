import bpy, sys, math, mathutils, numpy as np
argv=sys.argv[sys.argv.index('--')+1:]
src,ref,out,refbox=argv[0],argv[1],argv[2],[float(v) for v in argv[3].split(',')]  # refbox: x0,y0,x1,y1 in pixels
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
o=[o for o in bpy.context.scene.objects if o.type=='MESH'][0]
bpy.context.view_layer.objects.active=o
me=o.data
W=o.matrix_world
vs=[W@v.co for v in me.vertices]
xs=[v.x for v in vs]; zs=[v.z for v in vs]
xmin,xmax,zmin,zmax=min(xs),max(xs),min(zs),max(zs)
rimg=bpy.data.images.load(ref); RW,RH=rimg.size
x0,y0,x1,y1=refbox
uv=me.uv_layers.new(name='proj')
for poly in me.polygons:
  for li in poly.loop_indices:
    v=vs[me.loops[li].vertex_index]
    # camera at +Y looking -Y: image right = -X
    sc_=(y1-y0)/(zmax-zmin); cxm=(xmax+xmin)/2; cxr=(x0+x1)/2
    px=cxr+(cxm-v.x)*sc_; py=y1-(v.z-zmin)*sc_
    uv.data[li].uv=(px/RW, 1-py/RH)
zcut=float(argv[4]) if len(argv)>4 else -1
ca=me.color_attributes.new('pm','FLOAT_COLOR','POINT')
for i,v in enumerate(vs):
  f=(v.z-zmin)/(zmax-zmin); k=1.0 if zcut<0 else min(1,max(0,(f-zcut)/0.03))
  ca.data[i].color=(k,k,k,1)
mat=o.material_slots[0].material; nt=mat.node_tree; N=nt.nodes; Lk=nt.links
orig_tex=[n for n in N if n.type=='TEX_IMAGE'][0]
uvn=N.new('ShaderNodeUVMap'); uvn.uv_map='proj'
rt=N.new('ShaderNodeTexImage'); rt.image=rimg; rt.extension='EXTEND'; Lk.new(uvn.outputs[0],rt.inputs[0])
geo=N.new('ShaderNodeNewGeometry'); sep=N.new('ShaderNodeSeparateXYZ'); Lk.new(geo.outputs['Normal'],sep.inputs[0])
mr=N.new('ShaderNodeMapRange'); mr.inputs[1].default_value=0.2; mr.inputs[2].default_value=0.5; Lk.new(sep.outputs[1],mr.inputs[0])
mix=N.new('ShaderNodeMix'); mix.data_type='RGBA'; an=N.new('ShaderNodeVertexColor'); an.layer_name='pm'
mul=N.new('ShaderNodeMath'); mul.operation='MULTIPLY'; Lk.new(mr.outputs[0],mul.inputs[0]); Lk.new(an.outputs[0],mul.inputs[1])
Lk.new(mul.outputs[0],mix.inputs[0]); Lk.new(orig_tex.outputs[0],mix.inputs[6]); Lk.new(rt.outputs[0],mix.inputs[7])
last=mix.outputs[2]
if 'noproj' in argv: last=orig_tex.outputs[0]
if len(argv)>5:
  kind,vals=argv[5].split(':'); c=[float(t) for t in vals.split(',')]
  inv=N.new('ShaderNodeMath'); inv.operation='SUBTRACT'; inv.inputs[0].default_value=1; Lk.new(mr.outputs[0],inv.inputs[1])
  mz=N.new('ShaderNodeMapRange'); mz.inputs[1].default_value=0.45; mz.inputs[2].default_value=0.75; mz.inputs[3].default_value=1; mz.inputs[4].default_value=0; Lk.new(sep.outputs[2],mz.inputs[0])
  m1=N.new('ShaderNodeMath'); m1.operation='MULTIPLY'; Lk.new(inv.outputs[0],m1.inputs[0]); Lk.new(an.outputs[0],m1.inputs[1])
  m2=N.new('ShaderNodeMath'); m2.operation='MULTIPLY'; Lk.new(m1.outputs[0],m2.inputs[0]); Lk.new(mz.outputs[0],m2.inputs[1])
  mx2=N.new('ShaderNodeMix'); mx2.data_type='RGBA'; Lk.new(m2.outputs[0],mx2.inputs[0]); Lk.new(last,mx2.inputs[6])
  if kind=='col':
    mx2.inputs[7].default_value=(c[0],c[1],c[2],1)
  else:
    mm=N.new('ShaderNodeMix'); mm.data_type='RGBA'; mm.blend_type='MULTIPLY'; mm.inputs[0].default_value=1
    Lk.new(last,mm.inputs[6]); mm.inputs[7].default_value=(c[0],c[1],c[2],1); Lk.new(mm.outputs[2],mx2.inputs[7])
  last=mx2.outputs[2]
em=N.new('ShaderNodeEmission'); Lk.new(last,em.inputs[0])
outn=[n for n in N if n.type=='OUTPUT_MATERIAL'][0]
bsdf_link=outn.inputs[0].links[0].from_socket
Lk.new(em.outputs[0],outn.inputs[0])
newimg=bpy.data.images.new('baked',2048,2048)
bt=N.new('ShaderNodeTexImage'); bt.image=newimg; N.active=bt
me.uv_layers.active=me.uv_layers[0]
sc=bpy.context.scene; sc.render.engine='CYCLES'; sc.cycles.samples=4; sc.cycles.device='CPU'
sc.render.bake.margin=8
for ob in bpy.context.scene.objects: ob.select_set(False)
o.select_set(True)
bpy.ops.object.bake(type='EMIT')
newimg.filepath_raw=out+'_tex.png'; newimg.file_format='PNG'; newimg.save()
# restore BSDF with new texture
Lk.new(bsdf_link,outn.inputs[0]); orig_tex.image=newimg
bpy.ops.export_scene.gltf(filepath=out+'.glb')
