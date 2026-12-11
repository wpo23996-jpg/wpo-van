# clipcheck.py -- hero_w.blend : per action/frame, count limb/weapon verts that sink inside head or torso or other leg
import bpy,sys
from mathutils.bvhtree import BVHTree
from mathutils import Vector
A=sys.argv[sys.argv.index('--')+1:]
bpy.ops.wm.open_mainfile(filepath=A[0])
arm=[o for o in bpy.data.objects if o.type=='ARMATURE'][0]
body=max([o for o in bpy.data.objects if o.type=='MESH'],key=lambda o:len(o.data.vertices))
gn={g.index:g.name.replace('mixamorig:','') for g in body.vertex_groups}
def cls(n):
  n2=n
  if n2=='Head' or n2.startswith('HeadTop'): return 'HEAD'
  for s,t in (('Left','L'),('Right','R'),('.L','L'),('.R','R')):
    if s in n2:
      side=t; break
  else: side=None
  if any(k in n2 for k in ('ForeArm','Hand','Index','Middle','Ring','Pinky','Thumb')): return 'LOW_ARM_'+side
  if 'Arm' in n2 or 'Shoulder' in n2: return 'UP_ARM_'+side
  if any(k in n2 for k in ('UpLeg','UpperLeg','Thigh')): return 'THIGH_'+side
  if any(k in n2 for k in ('Leg','Foot','Toe','Shin')): return 'SHIN_'+side
  return 'TORSO'
vc=[]
for v in body.data.vertices:
  if not v.groups: vc.append('TORSO'); continue
  g=max(v.groups,key=lambda e:e.weight); vc.append(cls(gn.get(g.group,'')))
polys=[list(p.vertices) for p in body.data.polygons]
def part_polys(names): return [p for p in polys if all(vc[i] in names for i in p)]
import numpy as np
from scipy.spatial import Delaunay
H=max(v.co.z for v in body.data.vertices)-min(v.co.z for v in body.data.vertices)
SHR={'HEAD':0.92,'TORSO':0.85,'SHIN_L':0.85,'SHIN_R':0.85}
CHECKS=[('LOW_ARM_L','HEAD'),('LOW_ARM_R','HEAD'),('UP_ARM_L','HEAD'),('UP_ARM_R','HEAD'),('LOW_ARM_L','TORSO'),('LOW_ARM_R','TORSO'),('SHIN_L','SHIN_R'),('LOW_ARM_L','SHIN_L'),('LOW_ARM_R','SHIN_R'),('LOW_ARM_L','SHIN_R'),('LOW_ARM_R','SHIN_L'),('SHIN_L','TORSO'),('SHIN_R','TORSO')]
idx={k:np.array([i for i,c in enumerate(vc) if c==k]) for k in set(vc)}
_hz=np.array([body.data.vertices[i].co.z for i in idx['HEAD']]); _cut=np.percentile(_hz,20)
idx['HEAD']=idx['HEAD'][_hz>_cut]
dg=bpy.context.evaluated_depsgraph_get()
res=[]
for act in bpy.data.actions:
  an=act.name.split('.')[0]
  if an not in ('lobby_idle','idle','walk','run','attack','attack2','hit','die','cheer'): continue
  arm.animation_data.action=act
  try: arm.animation_data.action_slot=act.slots[0]
  except Exception: pass
  f0,f1=[int(x) for x in act.frame_range]
  worst={}
  for f in range(f0,f1+1,2):
    bpy.context.scene.frame_set(f); dg.update()
    me=body.evaluated_get(dg).to_mesh(); co=[v.co.copy() for v in me.vertices]; body.evaluated_get(dg).to_mesh_clear()
    co=np.array([tuple(c) for c in co])
    hulls={}
    for b,sh in SHR.items():
      if b in idx and len(idx[b])>10:
        P=co[idx[b]]; c=P.mean(0); hulls[b]=Delaunay(c+(P-c)*sh)
    for a,b in CHECKS:
      if b not in hulls or a not in idx: continue
      ins=hulls[b].find_simplex(co[idx[a]])>=0; n=int(ins.sum())
      if n>=5:
        k=(a,b)
        if k not in worst or n>worst[k][0]: worst[k]=(n,round(n/len(idx[a]),3),f)
  for (a,b),(n,dm,f) in worst.items(): res.append((an,a,b,n,dm,f))
for r in res: print('CLIP',*r)
print('DONE',len(res))
