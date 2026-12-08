"""Remeshed textured model (mesh.npz + texture) -> static GLB: base on the ground, centred, facing -Z.
usage: static.py <dir> <out.glb> <height> <yaw degrees that turns the model's front to -Z>"""
import sys, json, struct, io, glob, numpy as np
from PIL import Image
src,out,H,yaw=sys.argv[1],sys.argv[2],float(sys.argv[3]),np.radians(float(sys.argv[4]))
d=np.load(src+'/mesh.npz'); v=d['v'].reshape(-1,3); pi=d['pi'].copy(); uv=d['uv'].reshape(-1,2); uvi=d['uvi']; pi[pi<0]=-pi[pi<0]-1
key=pi.astype(np.int64)*10000000+uvi; uq,first,inv=np.unique(key,return_index=True,return_inverse=True)
P=v[pi[first]]; UV=uv[uvi[first]].copy(); UV[:,1]=1-UV[:,1]; T=inv.reshape(-1,3)
P=np.stack([P[:,0],P[:,2],-P[:,1]],1); c,s=np.cos(yaw),np.sin(yaw); P=P@np.array([[c,0,s],[0,1,0],[-s,0,c]]).T
P[:,1]-=P[:,1].min(); P*=H/P[:,1].max(); lo=P[P[:,1]<0.25*H]; P[:,0]-=(lo[:,0].min()+lo[:,0].max())/2; P[:,2]-=(lo[:,2].min()+lo[:,2].max())/2
fn=np.cross(P[T[:,1]]-P[T[:,0]],P[T[:,2]]-P[T[:,0]]); N=np.zeros_like(P)
for i in range(3): np.add.at(N,T[:,i],fn)
pk=pi[first]; a_=np.zeros((pi.max()+1,3)); np.add.at(a_,pk,N); N=a_[pk]; N/=np.maximum(np.linalg.norm(N,axis=1,keepdims=True),1e-9)
if (fn*(P[T[:,0]]-P.mean(0))).sum()<0: T=T[:,[0,2,1]]; N=-N
tex=Image.open(sorted([p for p in glob.glob(src+'/*_fbx/*.png') if not any(k in p for k in ('normal','metallic','roughness'))])[0]).convert('RGB'); tex.thumbnail((1024,1024),Image.LANCZOS); bio=io.BytesIO(); tex.save(bio,'JPEG',quality=88)
blobs=[];views=[];acc=[]
def add(arr,ct,ty,target=None,mm=False):
    b=arr.tobytes(); off=sum(len(x) for x in blobs); blobs.append(b+b'\0'*((4-len(b)%4)%4)); v_={"buffer":0,"byteOffset":off,"byteLength":len(b)}
    if target: v_["target"]=target
    views.append(v_); a={"bufferView":len(views)-1,"componentType":ct,"count":len(arr),"type":ty}
    if mm: a["min"]=arr.min(0).tolist(); a["max"]=arr.max(0).tolist()
    acc.append(a); return len(acc)-1
aP=add(P.astype('<f4'),5126,"VEC3",34962,True); aN=add(N.astype('<f4'),5126,"VEC3",34962); aU=add(UV.astype('<f4'),5126,"VEC2",34962); aI=add(T.astype('<u4').reshape(-1),5125,"SCALAR",34963)
ib=bio.getvalue(); off=sum(len(x) for x in blobs); blobs.append(ib+b'\0'*((4-len(ib)%4)%4)); views.append({"buffer":0,"byteOffset":off,"byteLength":len(ib)})
G={"asset":{"version":"2.0"},"scene":0,"scenes":[{"nodes":[0]}],"nodes":[{"name":"model","mesh":0}],
 "meshes":[{"primitives":[{"attributes":{"POSITION":aP,"NORMAL":aN,"TEXCOORD_0":aU},"indices":aI,"material":0}]}],
 "materials":[{"pbrMetallicRoughness":{"baseColorTexture":{"index":0},"metallicFactor":0.0,"roughnessFactor":0.9}}],
 "textures":[{"source":0,"sampler":0}],"samplers":[{"magFilter":9729,"minFilter":9987}],"images":[{"bufferView":len(views)-1,"mimeType":"image/jpeg"}],
 "accessors":acc,"bufferViews":views,"buffers":[{"byteLength":sum(len(b) for b in blobs)}]}
js=json.dumps(G).encode(); js+=b' '*((4-len(js)%4)%4); bn=b''.join(blobs)
open(out,'wb').write(b'glTF'+struct.pack('<II',2,28+len(js)+len(bn))+struct.pack('<I4s',len(js),b'JSON')+js+struct.pack('<I4s',len(bn),b'BIN\0')+bn); print('wrote',out,len(bn),'size',(P.max(0)-P.min(0)).round(2))
