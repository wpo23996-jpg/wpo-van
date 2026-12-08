"""Remeshed, textured, unrigged Meshy model (parsed by fbx.py) -> skinned GLB with a motion-capture walk.
usage: autorig.py <dir with mesh.npz + *_fbx/*.png> <config.json> <walk.bvh> <out.glb>"""
import sys, json, struct, io, glob, numpy as np
from PIL import Image
sys.path.insert(0,__import__('os').path.dirname(__import__('os').path.abspath(__file__))); import mocap
src,cfgp,bvh,out=sys.argv[1:5]; cfg=json.load(open(cfgp))
d=np.load(src+'/mesh.npz'); v=d['v'].reshape(-1,3); pi=d['pi'].copy(); uv=d['uv'].reshape(-1,2); uvi=d['uvi']; pi[pi<0]=-pi[pi<0]-1
key=pi.astype(np.int64)*10000000+uvi; uq,first,inv=np.unique(key,return_index=True,return_inverse=True)
P=v[pi[first]]; UV=uv[uvi[first]].copy(); UV[:,1]=1-UV[:,1]; T=inv.reshape(-1,3)
P=np.stack([P[:,0],P[:,2],-P[:,1]],1); P[:,1]-=P[:,1].min(); P*=1.7/P[:,1].max()
lo=P[P[:,1]<0.15,0]; P[:,0]-=(lo.min()+lo.max())/2+cfg.get('cx',0.0); n=len(P)
P[:,2]-=cfg.get('cz',0.0)
tex=Image.open(sorted([p for p in glob.glob(src+'/*_fbx/*.png') if not any(s in p for s in ('normal','metallic','roughness'))])[0]).convert('RGB')
ta=np.asarray(tex.resize((1024,1024))); C=ta[np.clip((UV[:,1]%1*1023).astype(int),0,1023),np.clip((UV[:,0]%1*1023).astype(int),0,1023)].astype(float)
# skeleton: name -> (parent, position); sides: L = +x (model faces +Z)
J=cfg['joints']; names=list(J); idx={k:i for i,k in enumerate(names)}; pos={k:np.array(J[k][1],float) for k in names}; par={k:J[k][0] for k in names}
def dseg(p,a,b):
    ab=b-a; t=np.clip(((p-a)@ab)/max(ab@ab,1e-9),0,1); return np.linalg.norm(p-(a+t[:,None]*ab),axis=1)
W=np.zeros((n,len(names)))
for k,(a,b,r) in cfg['segs'].items(): W[:,idx[k]]=1.0/np.maximum(dseg(P,np.array(a,float),np.array(b,float))/r,0.05)**cfg.get('pow',6)
# tail: pink-ish verts in the tail box follow the tail chain
tb=cfg.get('tail')
if tb:
    lo_,hi_=np.array(tb['box'][0]),np.array(tb['box'][1]); R,G,B=C[:,0],C[:,1],C[:,2]
    tm=np.all((P>=lo_)&(P<=hi_),1)&(R>150)&(R-G>35)
    chain=[k for k in names if k.startswith('tail')]; pts=np.array([pos[k] for k in chain]+[tb['tip']])
    Q=P[tm]; best=np.full(len(Q),1e9); u=np.zeros(len(Q))
    for s_ in range(len(pts)-1):
        a_,b_=pts[s_],pts[s_+1]; ab=b_-a_; t_=np.clip(((Q-a_)@ab)/(ab@ab),0,1); d_=np.linalg.norm(Q-(a_+t_[:,None]*ab),axis=1); m_=d_<best; best[m_]=d_[m_]; u[m_]=s_+t_[m_]
    W[tm]=0
    for s_,k in enumerate(chain): W[np.where(tm)[0],idx[k]]=np.clip(1-np.abs(u-(s_+0.5)),0,1)
    W[np.where(tm)[0],idx[par[chain[0]]]]+=np.clip(0.5-u,0,1)
    print('tail verts',int(tm.sum()))
for rule in cfg.get('force',[]):   # {"box":[[lo],[hi]],"to":"head"}
    m=np.all((P>=np.array(rule['box'][0]))&(P<=np.array(rule['box'][1])),1)
    if 'rgb' in rule: m&=np.all((C>=np.array(rule['rgb'][0]))&(C<=np.array(rule['rgb'][1])),1)
    print('force',rule['to'],int(m.sum())); W[m]=0; W[m,idx[rule['to']]]=1
W[W<0.03*W.max(1,keepdims=True)]=0
top=np.argsort(-W,1)[:,:4]; w4=np.take_along_axis(W,top,1); w4/=w4.sum(1,keepdims=True)
print('verts',n,'tris',len(T),'dominant',{names[i]:int(c) for i,c in zip(*np.unique(top[:,0],return_counts=True))})
fn=np.cross(P[T[:,1]]-P[T[:,0]],P[T[:,2]]-P[T[:,0]]); Nn=np.zeros_like(P)
for i in range(3): np.add.at(Nn,T[:,i],fn)
# weld normals across uv seams
pk=pi[first]; acc_=np.zeros((pi.max()+1,3)); np.add.at(acc_,pk,Nn); Nn=acc_[pk]; Nn/=np.maximum(np.linalg.norm(Nn,axis=1,keepdims=True),1e-9)
if (fn*(P[T[:,0]]-P.mean(0))).sum()<0: T=T[:,[0,2,1]]; Nn=-Nn; print('flipped winding')
# ---------- motion
mc=mocap.load_cycle(bvh,0.0); fw=np.mean(mc['delta']('Hips')@np.array([0,0,1.0]),0); auto=float(np.degrees(np.arctan2(fw[0],fw[2])))
mc=mocap.load_cycle(bvh,auto+cfg.get('yaw_extra',0.0)); fw=np.mean(mc['delta']('Hips')@np.array([0,0,1.0]),0); print('heading fix deg',round(auto,1),'forward now',fw.round(2)); K=mc['K']; dur=mc['dur']
MAP=cfg['map']; chain=[k for k in names if k.startswith('tail')]
def dep(k):
    d_=0
    while par[k]: k=par[k]; d_+=1
    return d_
def build(mc, loop, nm='walk'):
    K=mc['K']; dur=mc['dur']; D={}; EX=cfg.get('extra',{}).get(nm,{})
    for b,(sj,sc,tc) in MAP.items():
        dl=mc['delta'](sj)
        if sc: dl=dl@mocap.align(pos[tc]-pos[b],mc['restdir'](sj,sc))
        D[b]=dl
    AW={}; LQ={}; ph=np.arange(K)/K*2*np.pi
    for k in sorted(names,key=dep):
        pw=AW[par[k]] if par[k] else np.tile(np.eye(3),(K,1,1))
        if k in D: AW[k]=D[k]; L=np.einsum('kji,kjl->kil',pw,D[k]); LQ[k]=np.stack([mocap.mquat(L[i]) for i in range(K)])
        elif k in chain:
            n_=chain.index(k); L=np.stack([mocap.rot('Y',0.14*np.sin(ph[i]-0.7*n_))@mocap.rot('X',0.05*np.sin(2*ph[i]-0.5*n_)) for i in range(K)]); AW[k]=pw@L; LQ[k]=np.stack([mocap.mquat(L[i]) for i in range(K)])
        elif k in EX:
            kt=np.array(EX[k]['keys'],float); ang=np.radians(np.interp(np.arange(K)/max(K-1,1),kt[:,0],kt[:,1]))
            L=np.stack([mocap.rot(EX[k]['axis'],x) for x in ang]); AW[k]=pw@L; LQ[k]=np.stack([mocap.mquat(L[i]) for i in range(K)])
        else: AW[k]=pw
    for a in LQ.values():
        for i in range(1,K):
            if a[i]@a[i-1]<0: a[i]*=-1
    scale=pos['hips'][1]/mc['hiph']; hipT=pos['hips']+mc['hipmove']*scale; hipT[:,1]=np.maximum(hipT[:,1],cfg.get('floor',0.12))
    if loop:
        nb=max(2,K//8); LQ={k:mocap.looped(a,True,nb) for k,a in LQ.items()}; hipT=mocap.looped(hipT,False,nb); times=np.arange(K+1)/K*dur
    else: times=np.arange(K)/max(K-1,1)*dur
    return LQ,hipT,times,mc['stride']*scale
ANIMS=[('walk',)+build(mc,True)]
print('cycle s',round(dur,3),'stride (model units)',round(ANIMS[0][4],3))
for c in cfg.get('clips',[]):
    ANIMS.append((c['name'],)+build(mocap.load_clip(c['bvh'],c['f0'],c['f1']),False,c['name'])); print('clip',c['name'],round(float(ANIMS[-1][3][-1]),2),'s')
for pc in cfg.get('proc',[]):   # hand-keyed loops (idle): every joint gets a track so nothing is left over from the previous clip
    K2=int(pc['dur']*30)+1; u=np.arange(K2)/(K2-1); LQ2={}
    for k in names:
        if k=='hips' and False: continue
        if k in pc.get('joints',{}):
            kt=np.array(pc['joints'][k]['keys'],float); L=[mocap.rot(pc['joints'][k]['axis'],x) for x in np.radians(np.interp(u,kt[:,0],kt[:,1]))]; LQ2[k]=np.stack([mocap.mquat(m_) for m_ in L])
        else: LQ2[k]=np.tile(np.array([0,0,0,1.0]),(K2,1))
    hk=np.array(pc.get('hipy',[[0,0],[1,0]]),float); hT=np.tile(pos['hips'],(K2,1)); hT[:,1]+=np.interp(u,hk[:,0],hk[:,1])
    ANIMS.append((pc['name'],LQ2,hT,u*pc['dur'],0.0)); print('proc',pc['name'],pc['dur'])
# ---------- glb
blobs=[];views=[];acc=[]
def add(arr,ct,ty,target=None,mm=False):
    b=arr.tobytes(); off=sum(len(x) for x in blobs); blobs.append(b+b'\0'*((4-len(b)%4)%4)); v_={"buffer":0,"byteOffset":off,"byteLength":len(b)}
    if target: v_["target"]=target
    views.append(v_); a={"bufferView":len(views)-1,"componentType":ct,"count":len(arr),"type":ty}
    if mm: a["min"]=arr.min(0).tolist() if arr.ndim>1 else [float(arr.min())]; a["max"]=arr.max(0).tolist() if arr.ndim>1 else [float(arr.max())]
    acc.append(a); return len(acc)-1
aP=add(P.astype('<f4'),5126,"VEC3",34962,True); aN=add(Nn.astype('<f4'),5126,"VEC3",34962); aU=add(UV.astype('<f4'),5126,"VEC2",34962)
aJ=add(top.astype('<u2'),5123,"VEC4",34962); aW=add(w4.astype('<f4'),5126,"VEC4",34962); aI=add(T.astype('<u4').reshape(-1),5125,"SCALAR",34963)
ibm=np.tile(np.eye(4,dtype='<f4'),(len(names),1,1))
for k in names: ibm[idx[k],3,:3]=-pos[k]
aM=add(ibm.reshape(-1,16),5126,"MAT4")
def local(k): return pos[k]-(pos[par[k]] if par[k] else 0)
nodes=[{"name":"body","mesh":0,"skin":0}]
for k in names:
    nd={"name":k,"translation":local(k).tolist()}; ch=[idx[c]+1 for c in names if par[c]==k]
    if ch: nd["children"]=ch
    nodes.append(nd)
GA=[]
for nm,LQ,hipT,times,_ in ANIMS:
    aT=add(times.astype('<f4'),5126,"SCALAR",None,True); samp=[];chan=[]
    for k,q in LQ.items(): samp.append({"input":aT,"output":add(q.astype('<f4'),5126,"VEC4"),"interpolation":"LINEAR"}); chan.append({"sampler":len(samp)-1,"target":{"node":idx[k]+1,"path":"rotation"}})
    samp.append({"input":aT,"output":add(hipT.astype('<f4'),5126,"VEC3"),"interpolation":"LINEAR"}); chan.append({"sampler":len(samp)-1,"target":{"node":idx['hips']+1,"path":"translation"}})
    GA.append({"name":nm,"samplers":samp,"channels":chan})
img=tex.copy(); img.thumbnail((1024,1024),Image.LANCZOS); bio=io.BytesIO(); img.save(bio,'JPEG',quality=88); ib=bio.getvalue(); off=sum(len(x) for x in blobs); blobs.append(ib+b'\0'*((4-len(ib)%4)%4)); views.append({"buffer":0,"byteOffset":off,"byteLength":len(ib)})
G={"asset":{"version":"2.0"},"scene":0,"scenes":[{"nodes":[0,idx['hips']+1]}],"nodes":nodes,
 "meshes":[{"primitives":[{"attributes":{"POSITION":aP,"NORMAL":aN,"TEXCOORD_0":aU,"JOINTS_0":aJ,"WEIGHTS_0":aW},"indices":aI,"material":0}]}],
 "materials":[{"name":"skin","pbrMetallicRoughness":{"baseColorTexture":{"index":0},"metallicFactor":0.0,"roughnessFactor":0.9}}],
 "textures":[{"source":0,"sampler":0}],"samplers":[{"magFilter":9729,"minFilter":9987}],"images":[{"bufferView":len(views)-1,"mimeType":"image/jpeg"}],
 "skins":[{"joints":[idx[k]+1 for k in names],"inverseBindMatrices":aM,"skeleton":idx['hips']+1}],
 "animations":GA,"accessors":acc,"bufferViews":views,"buffers":[{"byteLength":sum(len(b) for b in blobs)}]}
js=json.dumps(G).encode(); js+=b' '*((4-len(js)%4)%4); bn=b''.join(blobs)
open(out,'wb').write(b'glTF'+struct.pack('<II',2,28+len(js)+len(bn))+struct.pack('<I4s',len(js),b'JSON')+js+struct.pack('<I4s',len(bn),b'BIN\0')+bn); print('wrote',out,28+len(js)+len(bn))
