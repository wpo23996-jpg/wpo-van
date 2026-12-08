import sys, json, struct, io, numpy as np
from PIL import Image
b=open(sys.argv[1],'rb').read(); jl=struct.unpack('<I',b[12:16])[0]; J=json.loads(b[20:20+jl]); BIN=b[20+jl+8:]
CT={5120:'i1',5121:'u1',5122:'<i2',5123:'<u2',5125:'<u4',5126:'<f4'}; NC={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}
def acc(i):
    a=J['accessors'][i]; v=J['bufferViews'][a['bufferView']]; o=v.get('byteOffset',0)+a.get('byteOffset',0); n=NC[a['type']]
    st=v.get('byteStride'); dt=np.dtype(CT[a['componentType']])
    if st and st!=dt.itemsize*n:
        raw=np.frombuffer(BIN,np.uint8,st*a['count'],o).reshape(a['count'],st)[:,:dt.itemsize*n].copy(); return raw.view(dt).reshape(a['count'],n)
    return np.frombuffer(BIN,dt,a['count']*n,o).reshape(a['count'],n)
def qmat(q):
    x,y,z,w=q; return np.array([[1-2*(y*y+z*z),2*(x*y-z*w),2*(x*z+y*w)],[2*(x*y+z*w),1-2*(x*x+z*z),2*(y*z-x*w)],[2*(x*z-y*w),2*(y*z+x*w),1-2*(x*x+y*y)]])
N=J['nodes']; par={}
for i,n in enumerate(N):
    for c in n.get('children',[]): par[c]=i
p=J['meshes'][0]['primitives'][0]; P=acc(p['attributes']['POSITION']).astype(float); UV=acc(p['attributes']['TEXCOORD_0']).astype(float); JN=acc(p['attributes']['JOINTS_0']).astype(int); WT=acc(p['attributes']['WEIGHTS_0']).astype(float); IDX=acc(p['indices']).reshape(-1,3)
if WT.max()>1.5: WT=WT/WT.max()
WT=WT/WT.sum(1,keepdims=True)
sk=J['skins'][0]; IBM=acc(sk['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1); joints=sk['joints']
mat=J['materials'][0]; ti=J['textures'][mat['pbrMetallicRoughness']['baseColorTexture']['index']]['source']; v=J['bufferViews'][J['images'][ti]['bufferView']]
tex=np.asarray(Image.open(io.BytesIO(BIN[v['byteOffset']:v['byteOffset']+v['byteLength']])).convert('RGB')); th,tw=tex.shape[:2]
C=tex[np.clip((UV[:,1]%1*th).astype(int),0,th-1),np.clip((UV[:,0]%1*tw).astype(int),0,tw-1)]
an=J['animations'][int(sys.argv[4]) if len(sys.argv)>4 else 0] if J.get('animations') else None; ch={}
if an:
    for c in an['channels']: sm=an['samplers'][c['sampler']]; ch[(c['target']['node'],c['target']['path'])]=acc(sm['output'])
    K=len(acc(an['samplers'][0]['input']))
def pose(k):
    W={}
    def w(i):
        if i not in W:
            L=np.eye(4); q=ch[(i,'rotation')][k] if (i,'rotation') in ch and k is not None else N[i].get('rotation',[0,0,0,1]); t=ch[(i,'translation')][k] if (i,'translation') in ch and k is not None else N[i].get('translation',[0,0,0])
            L[:3,:3]=qmat(q)*np.array(N[i].get('scale',[1,1,1])); L[:3,3]=t; W[i]=(w(par[i]) if i in par else np.eye(4))@L
        return W[i]
    out=np.zeros_like(P); Ph=np.concatenate([P,np.ones((len(P),1))],1)
    A=np.stack([w(j)@IBM[n] for n,j in enumerate(joints)])
    for c in range(4):
        M=A[JN[:,c]]; out+=np.einsum('nij,nj->ni',M[:,:3,:],Ph)*WT[:,c:c+1]
    return out
def ry(a): return np.array([[np.cos(a),0,np.sin(a)],[0,1,0],[-np.sin(a),0,np.cos(a)]])
def rx(a): return np.array([[1,0,0],[0,np.cos(a),-np.sin(a)],[0,np.sin(a),np.cos(a)]])
S=420; ks=[None]+[min(K-1,int(K*f)) for f in (0,0.15,0.3,0.45,0.6,0.8,0.99)] if an else [None]
sh=Image.new('RGB',(S*len(ks),S*2),(150,95,55))
for fi,k in enumerate(ks):
    V=pose(k); a,b_,c=V[IDX[:,0]],V[IDX[:,1]],V[IDX[:,2]]
    r=np.random.RandomState(1).dirichlet([1,1,1],(6,len(IDX)))
    pts=np.concatenate([V]+[a*r[i][:,0:1]+b_*r[i][:,1:2]+c*r[i][:,2:3] for i in range(6)])
    ca,cb,cc=C[IDX[:,0]].astype(float),C[IDX[:,1]].astype(float),C[IDX[:,2]].astype(float)
    cols=np.concatenate([C]+[(ca*r[i][:,0:1]+cb*r[i][:,1:2]+cc*r[i][:,2:3]) for i in range(6)]).astype(np.uint8)
    for vi,(yaw,pit) in enumerate(((-0.6,0.45),(-np.pi/2,0.3))):
        Q=(pts-[float(sys.argv[3]) if len(sys.argv)>3 else 0.115,0.8,0])@(rx(pit)@ry(yaw)).T; x=((Q[:,0]*0.5+0.5)*S).astype(int); y=((-Q[:,1]*0.5+0.5)*S).astype(int); o=np.argsort(Q[:,2])
        img=np.full((S,S,3),(150,95,55),np.uint8)
        for dx in (0,1,2):
            for dy in (0,1,2): img[np.clip(y+dy,0,S-1)[o],np.clip(x+dx,0,S-1)[o]]=cols[o]
        sh.paste(Image.fromarray(img),(fi*S,vi*S))
sh.save(sys.argv[2],quality=86); print('saved')
