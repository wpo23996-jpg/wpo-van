import sys, json, struct, io, os, numpy as np
from PIL import Image
src,out=sys.argv[1],sys.argv[2]; os.makedirs(out+'/x_fbx',exist_ok=True)
b=open(src,'rb').read(); jl=struct.unpack('<I',b[12:16])[0]; J=json.loads(b[20:20+jl]); BIN=b[20+jl+8:]
CT={5120:'i1',5121:'u1',5122:'<i2',5123:'<u2',5125:'<u4',5126:'<f4'}; NC={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}
def acc(i):
    a=J['accessors'][i]; v=J['bufferViews'][a['bufferView']]; o=v.get('byteOffset',0)+a.get('byteOffset',0); n=NC[a['type']]; dt=np.dtype(CT[a['componentType']]); st=v.get('byteStride')
    if st and st!=dt.itemsize*n: return np.frombuffer(BIN,np.uint8,st*a['count'],o).reshape(a['count'],st)[:,:dt.itemsize*n].copy().view(dt).reshape(a['count'],n)
    return np.frombuffer(BIN,dt,a['count']*n,o).reshape(a['count'],n)
print({k:(len(v) if isinstance(v,list) else '') for k,v in J.items()}, 'skins' in J, 'animations' in J)
Ps=[];UVs=[];Is=[];base=0
def qmat(q):
    x,y,z,w=q; return np.array([[1-2*(y*y+z*z),2*(x*y-z*w),2*(x*z+y*w)],[2*(x*y+z*w),1-2*(x*x+z*z),2*(y*z-x*w)],[2*(x*z-y*w),2*(y*z+x*w),1-2*(x*x+y*y)]])
par={}
for i,n in enumerate(J['nodes']):
    for c in n.get('children',[]): par[c]=i
def world(i):
    n=J['nodes'][i]; M=np.eye(4)
    if 'matrix' in n: M=np.array(n['matrix']).reshape(4,4).T
    else: M[:3,:3]=qmat(n.get('rotation',[0,0,0,1]))*np.array(n.get('scale',[1,1,1])); M[:3,3]=n.get('translation',[0,0,0])
    return (world(par[i]) if i in par else np.eye(4))@M
for ni,n in enumerate(J['nodes']):
    if 'mesh' not in n: continue
    W=world(ni)
    for p in J['meshes'][n['mesh']]['primitives']:
        P=acc(p['attributes']['POSITION']).astype(float); P=P@W[:3,:3].T+W[:3,3]; U=acc(p['attributes']['TEXCOORD_0']).astype(float); I=acc(p['indices']).astype(np.int64).reshape(-1)
        Ps.append(P);UVs.append(U);Is.append(I+base);base+=len(P); mat=p.get('material')
P=np.concatenate(Ps);U=np.concatenate(UVs);I=np.concatenate(Is)
# store in the FBX-style layout the rig tools expect (Z up, v from the bottom)
v=np.stack([P[:,0],-P[:,2],P[:,1]],1); uv=np.stack([U[:,0],1-U[:,1]],1); pi=I.copy(); pi[2::3]=-(pi[2::3]+1)
np.savez(out+'/mesh.npz',v=v.reshape(-1),pi=pi.astype(np.int32),uv=uv.reshape(-1),uvi=I.astype(np.int32))
m=J['materials'][mat if mat is not None else 0]; tx=J['textures'][m['pbrMetallicRoughness']['baseColorTexture']['index']]; ti=tx['source'] if 'source' in tx else tx['extensions']['EXT_texture_webp']['source']; bv=J['bufferViews'][J['images'][ti]['bufferView']]
img=Image.open(io.BytesIO(BIN[bv.get('byteOffset',0):bv.get('byteOffset',0)+bv['byteLength']])).convert('RGB'); img.save(out+'/x_fbx/a_base.png'); print('verts',len(P),'tris',len(I)//3,'tex',img.size,'bbox',P.min(0).round(2),P.max(0).round(2))
