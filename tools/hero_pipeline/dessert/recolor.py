# recolor brownish texels in a z band (fraction) and |x|<xw into a color; args: src out z0 z1 xw r,g,b
import bpy,sys
argv=sys.argv[sys.argv.index('--')+1:]
src,out=argv[0],argv[1]; z0,z1,xw=map(float,argv[2:5]); col=[float(t) for t in argv[5].split(',')]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
o=[o for o in bpy.context.scene.objects if o.type=='MESH'][0]; me=o.data
vs=[o.matrix_world@v.co for v in me.vertices]
zs=[v.z for v in vs]; zmin,zmax=min(zs),max(zs); cx=(max(v.x for v in vs)+min(v.x for v in vs))/2
ca=me.color_attributes.new('nm','FLOAT_COLOR','POINT')
for i,v in enumerate(vs):
  f=(v.z-zmin)/(zmax-zmin); k=1.0 if (z0<=f<=z1 and abs(v.x-cx)<xw) else 0.0
  ca.data[i].color=(k,k,k,1)
mat=me.materials[0]; nt=mat.node_tree; N=nt.nodes; Lk=nt.links
ot=[n for n in N if n.type=='TEX_IMAGE'][0]
hsv=N.new('ShaderNodeSeparateColor'); hsv.mode='HSV'; Lk.new(ot.outputs[0],hsv.inputs[0])
h=N.new('ShaderNodeMath'); h.operation='LESS_THAN'; h.inputs[1].default_value=0.16; Lk.new(hsv.outputs[0],h.inputs[0])
s=N.new('ShaderNodeMath'); s.operation='GREATER_THAN'; s.inputs[1].default_value=0.25; Lk.new(hsv.outputs[1],s.inputs[0])
vc=N.new('ShaderNodeVertexColor'); vc.layer_name='nm'
m1=N.new('ShaderNodeMath'); m1.operation='MULTIPLY'; Lk.new(h.outputs[0],m1.inputs[0]); Lk.new(s.outputs[0],m1.inputs[1])
m2=N.new('ShaderNodeMath'); m2.operation='MULTIPLY'; Lk.new(m1.outputs[0],m2.inputs[0]); Lk.new(vc.outputs[0],m2.inputs[1])
mx=N.new('ShaderNodeMix'); mx.data_type='RGBA'; Lk.new(m2.outputs[0],mx.inputs[0]); Lk.new(ot.outputs[0],mx.inputs[6]); mx.inputs[7].default_value=(col[0],col[1],col[2],1)
em=N.new('ShaderNodeEmission'); Lk.new(mx.outputs[2],em.inputs[0])
outn=[n for n in N if n.type=='OUTPUT_MATERIAL'][0]; bl=outn.inputs[0].links[0].from_socket
Lk.new(em.outputs[0],outn.inputs[0])
img=bpy.data.images.new('baked',*ot.image.size); bt=N.new('ShaderNodeTexImage'); bt.image=img; N.active=bt
sc=bpy.context.scene; sc.render.engine='CYCLES'; sc.cycles.samples=4; sc.cycles.device='CPU'; sc.render.bake.margin=8
for ob in sc.objects: ob.select_set(False)
o.select_set(True); bpy.context.view_layer.objects.active=o
bpy.ops.object.bake(type='EMIT')
Lk.new(bl,outn.inputs[0]); ot.image=img
img.filepath_raw=out+'_tex.png'; img.file_format='PNG'; img.save()
bpy.ops.export_scene.gltf(filepath=out+'.glb')
