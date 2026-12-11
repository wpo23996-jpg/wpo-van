# split.py -- src outdir name flip(0/1) [neckfrac]
import bpy,sys,math,bmesh
from mathutils import Vector
a=sys.argv[sys.argv.index('--')+1:]
src,od,name,flip=a[0],a[1],a[2],int(a[3]); nf=float(a[4]) if len(a)>4 else None
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
o=[o for o in bpy.context.scene.objects if o.type=='MESH'][0]
for ob in bpy.context.scene.objects: ob.select_set(False)
o.select_set(True); bpy.context.view_layer.objects.active=o
if o.parent: 
  m=o.matrix_world.copy(); o.parent=None; o.matrix_world=m
if flip: o.rotation_euler[2]+=math.pi
bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
me=o.data
zs=[v.co.z for v in me.vertices]; zmin,zmax=min(zs),max(zs); H=zmax-zmin
s=1.7/H
for v in me.vertices: v.co=Vector(((v.co.x)*s,(v.co.y)*s,(v.co.z-zmin)*s))
xs=[v.co.x for v in me.vertices]; ys=[v.co.y for v in me.vertices]; cx=(max(xs)+min(xs))/2; cy=(max(ys)+min(ys))/2
for v in me.vertices: v.co.x-=cx; v.co.y-=cy
bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.mesh.remove_doubles(threshold=0.0008*1.7); bpy.ops.object.mode_set(mode='OBJECT')
# find neck: narrowest x-width of central slices between 0.35 and 0.7 of height (ignore arms by |x|<0.25*1.7)
if nf is None:
  best=None
  for k in range(35,70):
    f0=k/100*1.7; f1=f0+0.017
    sl=[v.co for v in me.vertices if f0<=v.co.z<f1 and abs(v.co.x)<0.3]
    if len(sl)<6: continue
    w=max(p.x for p in sl)-min(p.x for p in sl)
    if best is None or w<best[0]: best=(w,k/100)
  nf=best[1]+0.005
zc=nf*1.7
print('NECK',name,round(nf,3))
bpy.ops.object.mode_set(mode='EDIT'); bm=bmesh.from_edit_mesh(me)
for f in bm.faces: f.select=f.calc_center_median().z>zc
bmesh.update_edit_mesh(me); bpy.ops.mesh.separate(type='SELECTED'); bpy.ops.object.mode_set(mode='OBJECT')
objs=[ob for ob in bpy.context.scene.objects if ob.type=='MESH']
head=[ob for ob in objs if ob!=o][0]; body=o; head.name=name+'_head'; body.name=name+'_body'
img=[n for n in body.data.materials[0].node_tree.nodes if n.type=='TEX_IMAGE'][0].image
img.filepath_raw=od+'/'+name+'_tex.png'; img.file_format='PNG'; img.save()
def sel(lst):
  for ob in bpy.context.scene.objects: ob.select_set(ob in lst)
  bpy.context.view_layer.objects.active=lst[0]
# drop tiny loose islands from body
sel([body]); bpy.ops.object.mode_set(mode='EDIT'); bm=bmesh.from_edit_mesh(body.data)
seen=set(); isles=[]
for v in bm.verts:
  if v.index in seen: continue
  st=[v]; cur=[]
  while st:
    x=st.pop()
    if x.index in seen: continue
    seen.add(x.index); cur.append(x); st+=[e.other_vert(x) for e in x.link_edges]
  isles.append(cur)
big=max(len(i) for i in isles)
dead=[v for i in isles if len(i)<0.05*big for v in i]
bmesh.ops.delete(bm,geom=dead,context='VERTS'); bmesh.update_edit_mesh(body.data); bpy.ops.object.mode_set(mode='OBJECT')
print('ISLANDS',name,len(isles),'removed',len(dead))
bh=max(v.co.z for v in body.data.vertices); k=1.7/bh
for v in body.data.vertices: v.co*=k
open(od+'/'+name+'_body_scale.txt','w').write('body scaled by %.5f after full=1.7m; neck z(full)=%.4f\n'%(k,zc))
sel([body]); bpy.ops.export_scene.fbx(filepath=od+'/'+name+'_body_mixamo.fbx',use_selection=True,path_mode='COPY',embed_textures=True,axis_forward='-Z',axis_up='Y')
sel([head]); bpy.ops.export_scene.gltf(filepath=od+'/'+name+'_head.glb',use_selection=True)
