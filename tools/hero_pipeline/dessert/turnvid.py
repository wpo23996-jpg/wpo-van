# turnvid.py -- in.glb outprefix N : model spins 360 under fixed light, idle plays
import bpy,sys,math
from mathutils import Vector
A=sys.argv[sys.argv.index('--')+1:]; N=int(A[2])
bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=A[0])
sc=bpy.context.scene; arm=[o for o in sc.objects if o.type=='ARMATURE'][0]
act=bpy.data.actions.get('idle'); arm.animation_data.action=act
try: arm.animation_data.action_slot=act.slots[0]
except Exception: pass
f0,f1=act.frame_range
w=bpy.data.worlds.new('w'); sc.world=w; w.use_nodes=True; w.node_tree.nodes['Background'].inputs[0].default_value=(1,1,1,1); w.node_tree.nodes['Background'].inputs[1].default_value=1.0
sun=bpy.data.objects.new('s',bpy.data.lights.new('s','SUN')); sc.collection.objects.link(sun); sun.rotation_euler=(0.75,0.15,-0.35); sun.data.energy=2.0
cam=bpy.data.objects.new('c',bpy.data.cameras.new('c')); sc.collection.objects.link(cam); sc.camera=cam
cam.data.type='ORTHO'; cam.data.ortho_scale=1.25
cam.location=Vector((0,-6,0.5+6*math.tan(math.radians(8)))); cam.rotation_euler=(math.radians(82),0,0)
sc.render.engine='CYCLES'; sc.cycles.samples=10; sc.cycles.use_denoising=True; sc.cycles.device='CPU'; sc.render.resolution_x=520; sc.render.resolution_y=620
sc.view_settings.view_transform='Standard'
R0=arm.rotation_euler.copy() if arm.rotation_mode!='QUATERNION' else None
arm.rotation_mode='XYZ'; base=arm.rotation_euler.z
for i in range(N):
  sc.frame_set(int(f0+(i*1.0)%(f1-f0)))
  arm.rotation_euler.z=base+2*math.pi*i/N
  sc.render.filepath=f'{A[1]}_{i:03d}.png'; bpy.ops.render.render(write_still=True)
