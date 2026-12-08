import sys, json, struct, io, numpy as np
from PIL import Image
src_glb, bvh_path, out_glb, out_npz = sys.argv[1:5]
# ---------- math
def qmat(q):
    x,y,z,w=q; return np.array([[1-2*(y*y+z*z),2*(x*y-z*w),2*(x*z+y*w)],[2*(x*y+z*w),1-2*(x*x+z*z),2*(y*z-x*w)],[2*(x*z-y*w),2*(y*z+x*w),1-2*(x*x+y*y)]])
def mquat(M):
    t=np.trace(M)
    if t>0: s=np.sqrt(t+1)*2; q=[(M[2,1]-M[1,2])/s,(M[0,2]-M[2,0])/s,(M[1,0]-M[0,1])/s,0.25*s]
    elif M[0,0]>M[1,1] and M[0,0]>M[2,2]: s=np.sqrt(1+M[0,0]-M[1,1]-M[2,2])*2; q=[0.25*s,(M[0,1]+M[1,0])/s,(M[0,2]+M[2,0])/s,(M[2,1]-M[1,2])/s]
    elif M[1,1]>M[2,2]: s=np.sqrt(1+M[1,1]-M[0,0]-M[2,2])*2; q=[(M[0,1]+M[1,0])/s,0.25*s,(M[1,2]+M[2,1])/s,(M[0,2]-M[2,0])/s]
    else: s=np.sqrt(1+M[2,2]-M[0,0]-M[1,1])*2; q=[(M[0,2]+M[2,0])/s,(M[1,2]+M[2,1])/s,0.25*s,(M[1,0]-M[0,1])/s]
    q=np.array(q); return q/np.linalg.norm(q)
def rot(axis,a):
    c,s=np.cos(a),np.sin(a)
    return {'X':np.array([[1,0,0],[0,c,-s],[0,s,c]]),'Y':np.array([[c,0,s],[0,1,0],[-s,0,c]]),'Z':np.array([[c,-s,0],[s,c,0],[0,0,1]])}[axis]
def align(a,b):  # minimal rotation taking unit a to unit b
    a=a/np.linalg.norm(a); b=b/np.linalg.norm(b); v=np.cross(a,b); c=a@b; s=np.linalg.norm(v)
    if s<1e-8: return np.eye(3)
    K=np.array([[0,-v[2],v[1]],[v[2],0,-v[0]],[-v[1],v[0],0]]); return np.eye(3)+K+K@K*((1-c)/(s*s))
# ---------- BVH
tok=open(bvh_path).read().split(); i=0; names=[]; parent=[]; offs=[]; chans=[]; stack=[]
while tok[i]!='MOTION':
    t=tok[i]
    if t in('ROOT','JOINT'):
        names.append(tok[i+1]); parent.append(stack[-1] if stack else -1); stack.append(len(names)-1); i+=2
    elif t=='End': names.append('End_'+names[stack[-1]]); parent.append(stack[-1]); stack.append(len(names)-1); chans.append([]); i+=2
    elif t=='OFFSET': offs.append([float(x) for x in tok[i+1:i+4]]); i+=4
    elif t=='CHANNELS': n=int(tok[i+1]); chans.append(tok[i+2:i+2+n]); i+=2+n
    elif t=='}': stack.pop(); i+=1
    else: i+=1
nf=int(tok[i+2]); ft=float(tok[i+5]); data=np.array(tok[i+6:],float).reshape(nf,-1); offs=np.array(offs); S=len(names)
print('bvh joints',S,'frames',nf,'fps',round(1/ft))
SR=np.zeros((nf,S,3,3)); SP=np.zeros((nf,S,3)); c0=0; cols=[]
for k in range(S): cols.append(c0); c0+=len(chans[k])
for k in range(S):
    L=np.tile(np.eye(3),(nf,1,1)); T=np.tile(offs[k],(nf,1)).astype(float)
    for ci,ch in enumerate(chans[k]):
        v=data[:,cols[k]+ci]
        if ch.endswith('position'): T[:,'XYZ'.index(ch[0])]=v if parent[k]<0 else T[:,'XYZ'.index(ch[0])]
        else:
            a=np.radians(v); R=np.stack([rot(ch[0],x) for x in a]); L=L@R
    if parent[k]<0: SR[:,k]=L; SP[:,k]=T
    else: SR[:,k]=SR[:,parent[k]]@L; SP[:,k]=SP[:,parent[k]]+np.einsum('fij,fj->fi',SR[:,parent[k]],T)
sid={n:k for k,n in enumerate(names)}
# ---------- pick one walk cycle and make it loop, walking toward +Z
hip=SP[:,sid['Hips']]; lf=SP[:,sid['LeftFoot']]; rf=SP[:,sid['RightFoot']]
w_=min(60,nf//10); vel=np.zeros_like(hip); vel[w_:-w_]=hip[2*w_:]-hip[:-2*w_]; vel[:,1]=0; sp=np.linalg.norm(vel,axis=1); vn=vel/np.maximum(sp[:,None],1e-6)
rel=np.einsum('fi,fi->f',lf-rf,vn); a0,a1=w_+3,nf-w_-3
zc=[f for f in range(a0,a1) if rel[f-1]<0<=rel[f] and sp[f]>0.6*np.median(sp[a0:a1])]
# use the straightest pair of consecutive crossings
best=None
for u_,v_ in zip(zc[:-1],zc[1:]):
    if v_-u_>400 or v_-u_<50: continue
    turn=np.degrees(np.arccos(np.clip(vn[u_]@vn[v_],-1,1)))
    if best is None or turn<best[0]: best=(turn,u_,v_)
print('crossings',zc,'best',best)
f0,f1=best[1],best[2]; trav=hip[f1]-hip[f0]; head=np.arctan2(trav[0],trav[2])+np.radians(float(sys.argv[5]) if len(sys.argv)>5 else 0.0); Yc=rot('Y',-head)
print('heading deg',round(np.degrees(head)))
step=max(1,int(round((1/ft)/30))); fr=np.arange(f0,f1,step); K=len(fr); dur=(f1-f0)*ft
print('cycle frames',f0,f1,'len s',round(dur,3),'keys',K)
R0=SR[0]
def delta(name):
    k=sid[name]; return np.stack([Yc@SR[f,k]@R0[k].T for f in fr])
# ---------- target glb
b=open(src_glb,'rb').read(); jl=struct.unpack('<I',b[12:16])[0]; J=json.loads(b[20:20+jl]); BIN=b[20+jl+8:]
N=J['nodes']; par={}
for i_,n in enumerate(N):
    for c in n.get('children',[]): par[c]=i_
nid={n.get('name'):i_ for i_,n in enumerate(N)}
def locR(i_): return qmat(N[i_].get('rotation',[0,0,0,1]))
def locT(i_): return np.array(N[i_].get('translation',[0,0,0]),float)
WR={};WP={}
def world(i_):
    if i_ not in WR:
        if i_ in par: pr,pp=world(par[i_]); WR[i_]=pr@locR(i_); WP[i_]=pp+pr@locT(i_)
        else: WR[i_]=locR(i_); WP[i_]=locT(i_)
    return WR[i_],WP[i_]
for i_ in range(len(N)): world(i_)
B=lambda s:nid['Bone_%03d'%s]
# target bone <- (source joint, source child for direction, target child for direction)
M={ 0:('Hips',None,None), 4:('LowerBack',None,None), 3:('Spine',None,None), 2:('Spine1',None,None), 31:('Neck',None,None), 30:('Neck1',None,None), 29:('Head',None,None),
 43:('LeftArm','LeftForeArm',42), 42:('LeftForeArm','LeftHand',41), 41:('LeftHand',None,None),
 37:('RightArm','RightForeArm',36), 36:('RightForeArm','RightHand',35), 35:('RightHand',None,None),
 14:('LeftUpLeg','LeftLeg',13), 13:('LeftLeg','LeftFoot',11), 11:('LeftFoot','LeftToeBase',10),
 9:('RightUpLeg','RightLeg',8), 8:('RightLeg','RightFoot',6), 6:('RightFoot','RightToeBase',5) }
D={}
for tb,(sj,sc,tc) in M.items():
    d=delta(sj)
    if sc is not None:
        ds=SP[0,sid[sc]]-SP[0,sid[sj]]; dt=WP[B(tc)]-WP[B(tb)]; A=align(dt,ds); d=d@A
    D[B(tb)]=d
# soften: this is a short stocky character, so tone down spine twist a little and keep feet flat-ish
def dep(i_):
    d_=0
    while i_ in par: i_=par[i_]; d_+=1
    return d_
order=sorted(range(len(N)),key=dep)
LQ={}; AW={}
tailb=[B(s) for s in (22,21,20,19,18,17,16)]
ph=np.arange(K)/K*2*np.pi
for i_ in order:
    pw=AW[par[i_]] if i_ in par else np.tile(np.eye(3),(K,1,1))
    if i_ in D:
        Wt=D[i_]@WR[i_]; L=np.einsum('kji,kjl->kil',pw,Wt); AW[i_]=Wt; LQ[i_]=np.stack([mquat(L[k]) for k in range(K)])
    elif i_ in tailb:
        n_=tailb.index(i_); L=np.stack([locR(i_)@rot('Y',0.10*np.sin(ph[k]-0.6*n_))@rot('X',0.04*np.sin(2*ph[k]-0.5*n_)) for k in range(K)]); AW[i_]=pw@L; LQ[i_]=np.stack([mquat(L[k]) for k in range(K)])
    else: AW[i_]=pw@locR(i_)
# hips translation: sway and bounce only, scaled to this character's leg length, in place
h=np.stack([Yc@(hip[f]-hip[f0]) for f in fr]); t_=np.arange(K)/(K)
h[:,2]=0; h[:,0]-=np.linspace(h[0,0],h[0,0]+(Yc@(hip[f1]-hip[f0]))[0],K)-h[0,0]; h[:,1]-=np.linspace(0,(hip[f1]-hip[f0])[1],K)
scale=WP[B(0)][1]/np.median(hip[:,1]); hipT=locT(B(0))+np.einsum('ij,kj->ki',WR[par[B(0)]].T,h*scale)
print('stride per cycle (model units)',round(float(np.linalg.norm(trav[[0,2]])*scale),3)); print('scale',round(scale,4),'hip bounce range',np.ptp(h[:,1]*scale).round(3),'sway',np.ptp(h[:,0]*scale).round(3))
# close the loop: blend the last keys toward the first
for arr in list(LQ.values()):
    for k in range(K):
        if arr[k]@arr[max(k-1,0)]<0: arr[k]*=-1
nb=max(2,K//8)
def closeloop(a):
    a=np.concatenate([a,a[:1]*0+a[0:1]]) ; gap=a[-1]-a[-2-0]; 
    return a
times=np.arange(K+1)/K*dur
def looped(a,isq):
    first=a[0].copy(); last_next=a[-1]+(a[-1]-a[-2])  # where the motion would be one step after the end
    err=first-last_next if not isq else (first if first@a[-1]>=0 else -first)-last_next
    out=np.concatenate([a,[first if not isq or first@a[-1]>=0 else -first]])
    for k in range(nb):
        w=(k+1)/(nb+1); idx=K-nb+k; out[idx]=a[idx]+err*w*w
    if isq: out/=np.linalg.norm(out,axis=1,keepdims=True)
    return out
LQ={k:looped(v,True) for k,v in LQ.items()}; hipT=looped(hipT,False)
EXTRA=[]
sys.path.insert(0,__import__('os').path.dirname(__import__('os').path.abspath(__file__))); import mocap as _mc
for cname,cpath,c0,c1 in (('attack','/tmp/mocap/cmu/data/002/02_05.bvh',294,399),('die','/tmp/mocap/cmu/data/090/90_16.bvh',290,520)):
    m_=_mc.load_clip(cpath,c0,c1); K2=m_['K']; D2={}
    for tb,(sj,sc,tc) in M.items():
        d=m_['delta'](sj)
        if sc is not None: d=d@align(WP[B(tc)]-WP[B(tb)],m_['restdir'](sj,sc))
        D2[B(tb)]=d
    LQ2={}; AW2={}
    for i_ in order:
        pw=AW2[par[i_]] if i_ in par else np.tile(np.eye(3),(K2,1,1))
        if i_ in D2: Wt=D2[i_]@WR[i_]; L=np.einsum('kji,kjl->kil',pw,Wt); AW2[i_]=Wt; LQ2[i_]=np.stack([mquat(L[k]) for k in range(K2)])
        else: AW2[i_]=pw@locR(i_)
    for arr in LQ2.values():
        for k in range(1,K2):
            if arr[k]@arr[k-1]<0: arr[k]*=-1
    sc2=WP[B(0)][1]/m_['hiph']; hw=WP[B(0)]+m_['hipmove']*sc2; hw[:,1]=np.maximum(hw[:,1],0.14)
    hT2=locT(B(0))+np.einsum('ij,kj->ki',WR[par[B(0)]].T,hw-WP[B(0)])
    EXTRA.append((cname,LQ2,hT2,np.arange(K2)/max(K2-1,1)*m_['dur'])); print('clip',cname,round(m_['dur'],2))
# ---------- rebuild glb: smaller textures + animation
views=[bytearray(BIN[v.get('byteOffset',0):v.get('byteOffset',0)+v['byteLength']]) for v in J['bufferViews']]
# ---------- reshape: pointed rat muzzle, slimmer tail (positions only; skinning untouched)
pr=J['meshes'][0]['primitives'][0]; pa=J['accessors'][pr['attributes']['POSITION']]; pv=pa['bufferView']
P=np.frombuffer(bytes(views[pv]),'<f4').reshape(-1,3).astype(np.float64).copy()
ja=J['accessors'][pr['attributes']['JOINTS_0']]; JN=np.frombuffer(bytes(views[ja['bufferView']]),{5121:'u1',5123:'<u2'}[ja['componentType']]).reshape(-1,4)
wa=J['accessors'][pr['attributes']['WEIGHTS_0']]; WTs=np.frombuffer(bytes(views[wa['bufferView']]),{5126:'<f4',5121:'u1',5123:'<u2'}[wa['componentType']]).reshape(-1,4).astype(float)
skj=J['skins'][0]['joints']; dom=np.array(skj)[JN[np.arange(len(P)),WTs.argmax(1)]]
cx=WP[B(29)][0]; hm=(P[:,1]>1.10)&(P[:,1]<1.42)&(P[:,2]>0.16)&(np.abs(P[:,0]-cx)<0.25)
tip=P[hm][np.argmax(P[hm][:,2])]; dxy=np.hypot(P[:,0]-cx,P[:,1]-tip[1]); fall=np.clip(1-dxy/0.24,0,1)**1.5; dep=np.clip((P[:,2]-0.16)/0.2,0,1); w=fall*dep*hm
P[:,2]+=0.2*w; P[:,0]=cx+(P[:,0]-cx)*(1-0.35*w); P[:,1]+=(tip[1]-0.03-P[:,1])*0.3*w
print('muzzle tip',tip.round(2),'verts moved',int((w>0.05).sum()))
tb=[B(s_) for s_ in (22,21,20,19,18,17,16,15)]; tm=np.isin(dom,tb[1:]); chain=np.array([WP[t] for t in tb])
if tm.any():
    Q=P[tm]; best=np.full(len(Q),1e9); near=np.zeros_like(Q); tpar=np.zeros(len(Q))
    for s_ in range(len(chain)-1):
        a_,b_=chain[s_],chain[s_+1]; ab=b_-a_; t_=np.clip(((Q-a_)@ab)/(ab@ab),0,1); c_=a_+t_[:,None]*ab; d_=np.linalg.norm(Q-c_,axis=1); m_=d_<best; best[m_]=d_[m_]; near[m_]=c_[m_]; tpar[m_]=(s_+t_[m_])/(len(chain)-1)
    k_=0.62-0.3*tpar; P[tm]=near+(Q-near)*k_[:,None]; print('tail verts slimmed',int(tm.sum()))
views[pv]=bytearray(P.astype('<f4').tobytes()); pa['min']=P.min(0).tolist(); pa['max']=P.max(0).tolist()
for im in J.get('images',[]):
    img=Image.open(io.BytesIO(bytes(views[im['bufferView']]))); print('image',img.size,img.mode)
    img=img.convert('RGB'); img.thumbnail((1024,1024),Image.LANCZOS); bio=io.BytesIO(); img.save(bio,'JPEG',quality=88); views[im['bufferView']]=bytearray(bio.getvalue()); im['mimeType']='image/jpeg'
def addacc(arr,ty,mm=False):
    views.append(bytearray(arr.astype('<f4').tobytes())); J['bufferViews'].append({"buffer":0})
    a={"bufferView":len(views)-1,"componentType":5126,"count":len(arr),"type":ty}
    if mm: a["min"]=[float(arr.min())]; a["max"]=[float(arr.max())]
    J['accessors'].append(a); return len(J['accessors'])-1
at=addacc(times,"SCALAR",True); samp=[]; chan=[]
for i_,q in LQ.items(): samp.append({"input":at,"output":addacc(q,"VEC4"),"interpolation":"LINEAR"}); chan.append({"sampler":len(samp)-1,"target":{"node":i_,"path":"rotation"}})
samp.append({"input":at,"output":addacc(hipT,"VEC3"),"interpolation":"LINEAR"}); chan.append({"sampler":len(samp)-1,"target":{"node":B(0),"path":"translation"}})
J['animations']=[{"name":"walk","samplers":samp,"channels":chan}]
for cname,LQ2,hT2,tm2 in EXTRA:
    at2=addacc(tm2,"SCALAR",True); samp=[]; chan=[]
    for i_,q in LQ2.items(): samp.append({"input":at2,"output":addacc(q,"VEC4"),"interpolation":"LINEAR"}); chan.append({"sampler":len(samp)-1,"target":{"node":i_,"path":"rotation"}})
    samp.append({"input":at2,"output":addacc(hT2,"VEC3"),"interpolation":"LINEAR"}); chan.append({"sampler":len(samp)-1,"target":{"node":B(0),"path":"translation"}})
    J['animations'].append({"name":cname,"samplers":samp,"channels":chan})
off=0; blob=bytearray()
for v,data_ in zip(J['bufferViews'],views):
    v['byteOffset']=off; v['byteLength']=len(data_); blob+=data_; pad=(4-len(blob)%4)%4; blob+=b'\0'*pad; off=len(blob)
J['buffers']=[{"byteLength":len(blob)}]
js=json.dumps(J).encode(); js+=b' '*((4-len(js)%4)%4)
open(out_glb,'wb').write(b'glTF'+struct.pack('<II',2,28+len(js)+len(blob))+struct.pack('<I4s',len(js),b'JSON')+js+struct.pack('<I4s',len(blob),b'BIN\0')+bytes(blob))
print('wrote',out_glb,28+len(js)+len(blob),'bytes; dur',round(dur,3))
fw=np.mean([AW[B(0)][k]@WR[B(0)].T@np.array([0,0,1.0]) for k in range(K)],0); print('animated hips forward',fw.round(2))
np.savez(out_npz,AW=np.array([AW[i_] for i_ in range(len(N))]),K=K,dur=dur,hipT=hipT[:K])
