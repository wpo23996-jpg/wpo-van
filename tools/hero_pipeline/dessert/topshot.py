# topshot.py -- in.glb out.png action frame : battle-like camera (55 deg down, from front-right)
import bpy,sys,math
from mathutils import Vector
A=sys.argv[sys.argv.index('--')+1:]
bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=A[0])
sc=bpy.context.scene; arm=[o for o in sc.objects if o.type=='ARMATURE'][0]
act=bpy.data.actions.get(A[2]); arm.animation_data.action=act
try: arm.animation_data.action_slot=act.slots[0]
except Exception: pass
sc.frame_set(int(A[3]))
w=bpy.data.worlds.new('w'); sc.world=w; w.use_nodes=True; w.node_tree.nodes['Background'].inputs[0].default_value=(0.8,0.75,0.68,1)
sun=bpy.data.objects.new('s',bpy.data.lights.new('s','SUN')); sc.collection.objects.link(sun); sun.rotation_euler=(0.6,0.2,0.4); sun.data.energy=2.5
cam=bpy.data.objects.new('c',bpy.data.cameras.new('c')); sc.collection.objects.link(cam); sc.camera=cam
cam.data.type='ORTHO'; cam.data.ortho_scale=1.6
# character faces -Y; battle camera sits "south" of player looking north-down; character turned to face right (+X) like in game
for r_ in [o for o in sc.objects if o.parent is None]: r_.rotation_mode='XYZ'; r_.rotation_euler.z+=math.radians(float(A[4]) if len(A)>4 else 90)
t=math.radians(float(A[5]) if len(A)>5 else 55); cam.location=Vector((0,-6*math.cos(t),0.4+6*math.sin(t))); cam.rotation_euler=(math.radians(90-55),0,0)
sc.render.engine='CYCLES'; sc.cycles.samples=12; sc.render.resolution_x=500; sc.render.resolution_y=500; sc.render.filepath=A[1]; bpy.ops.render.render(write_still=True)
