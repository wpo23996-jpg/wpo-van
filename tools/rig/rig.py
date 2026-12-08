import numpy as np, json, struct, sys
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
src,out=sys.argv[1],sys.argv[2]
d=np.load(src+'/dec.npz'); P=d['P'].copy(); C=d['C']; T=d['T']; n=len(P)
lo=P[P[:,1]<0.1,0]; cx=(lo.min()+lo.max())/2; P[:,0]-=cx; print('cx',cx)
# pink parts as connected pieces: tail, ears, hands, feet
R,G,B=C[:,0],C[:,1],C[:,2]; pink=(R>170)&(G<165)&(B<175)&(R-G>50)
C=C.copy(); C[~pink]=255*(C[~pink]/255.0)**0.72
mx=C.max(1,keepdims=True); C[~pink]=np.clip(mx+(C-mx)*1.22,0,255)[~pink]
e=np.concatenate([T[:,[0,1]],T[:,[1,2]],T[:,[2,0]]]); e=e[pink[e[:,0]]&pink[e[:,1]]]
ncomp,lab=connected_components(coo_matrix((np.ones(len(e)),(e[:,0],e[:,1])),shape=(n,n)),directed=False)
lab[~pink]=-1; ids,cnts=np.unique(lab[lab>=0],return_counts=True)
big=[(c,i) for c,i in zip(cnts,ids) if c>150]; info=[]
for c,i in sorted(big,reverse=True): m=lab==i; info.append((i,c,P[m].mean(0),P[m].min(0),P[m].max(0))); print(i,c,P[m].mean(0).round(2),P[m].min(0).round(2),P[m].max(0).round(2))
tail_id=max(info,key=lambda r:r[2][2] if 0.2<r[2][1]<0.8 else -9)[0]; tail=lab==tail_id
hands=[r for r in info if r[0]!=tail_id and 0.12<r[2][1]<0.45 and abs(r[2][0])>0.2]
print('tail',tail_id,'hands',[(h[2].round(2)) for h in hands])
hl=min(hands,key=lambda r:r[2][0])[2]; hr=max(hands,key=lambda r:r[2][0])[2]
tp=P[tail]; root_t=tp[np.argmin(np.linalg.norm(tp-np.array([0,0.3,0.1]),axis=1))]
# rat muzzle: pull the front of the face forward into a pointed snout
hm=(P[:,1]>0.6)&(P[:,1]<0.82)&(P[:,2]<-0.07)&~tail
if hm.any():
    tip=P[hm][np.argmin(P[hm][:,2])]; mc=np.array([0.0,tip[1]])
    dxy=np.linalg.norm(P[:,:2]-mc,axis=1); fall=np.clip(1-dxy/0.15,0,1)**1.5; depth=np.clip((-P[:,2]-0.07)/0.13,0,1)
    w=fall*depth*hm; P[:,2]-=0.12*w; P[:,0]*=1-0.35*w; P[:,1]=P[:,1]+(mc[1]-0.015-P[:,1])*0.3*w
    print('snout tip',tip.round(2),'moved',int((w>0.05).sum()))
# drop the fat tail (keep its stub) and grow a thin one straight out the back
tl0=np.linalg.norm(P-root_t,axis=1); kill=tail&(tl0>0.07)
keepv=~kill; remap=np.cumsum(keepv)-1
T=T[keepv[T].all(1)]; T=remap[T]; P=P[keepv]; C=C[keepv]; tail=tail[keepv]; lab=lab[keepv]; pink=pink[keepv]
nseg,nside=14,7; base=np.array([0.0,root_t[1]-0.02,root_t[2]-0.02]); ring=[]
for i in range(nseg+1):
    u=i/nseg; cen=base+np.array([0.05*np.sin(u*2.4),0.10*np.sin(u*2.6)-0.16*u*u+0.02,0.5*u]); rad=0.026*(1-u)**0.8+0.004
    for k in range(nside):
        a=2*np.pi*k/nside; ring.append(cen+rad*np.array([np.cos(a),np.sin(a),0]))
n0=len(P); P=np.concatenate([P,np.array(ring)]); C=np.concatenate([C,np.tile([[226,128,132]],(len(ring),1))])
tt_=[]
for i in range(nseg):
    for k in range(nside):
        a=n0+i*nside+k; b=n0+i*nside+(k+1)%nside; c2=a+nside; d2=b+nside; tt_+=[[a,c2,b],[b,c2,d2]]
T=np.concatenate([T,np.array(tt_)]); newtail=np.zeros(len(P),bool); newtail[n0:]=True
tail=np.concatenate([tail,np.zeros(len(ring),bool)])|newtail; lab=np.concatenate([lab,np.full(len(ring),-1)]); n=len(P)
root_t=base.copy(); tp=P[newtail]
far=tp[np.argmax(np.linalg.norm(tp-root_t,axis=1))]; tmid=root_t+(far-root_t)*0.45
J={ 'hips':(None,[0,0.25,0.0]), 'spine':('hips',[0,0.38,0.0]), 'head':('spine',[0,0.58,0.0]),
 'armL':('spine',[-0.17,0.54,0.0]), 'armR':('spine',[0.17,0.54,0.0]),
 'legL':('hips',[-0.085,0.23,0.0]), 'legR':('hips',[0.085,0.23,0.0]),
 'tail1':('hips',list(root_t)), 'tail2':('tail1',list(tmid)),
 'shinL':('legL',[-0.09,0.115,-0.01]), 'shinR':('legR',[0.09,0.115,-0.01]),
 'foreL':('armL',list((np.array([-0.17,0.54,0.0])+hl)/2)), 'foreR':('armR',list((np.array([0.17,0.54,0.0])+hr)/2)) }
names=list(J); idx={k:i for i,k in enumerate(names)}; pos={k:np.array(v[1],float) for k,v in J.items()}
seg={'hips':(pos['hips']-[0,0.05,0],pos['spine'],0.17),'spine':(pos['spine'],pos['head']-[0,0.02,0],0.19),
 'head':(pos['head']+[0,0.06,0],np.array([0,0.85,0.0]),0.33),
 'armL':(pos['armL'],pos['foreL'],0.085),'armR':(pos['armR'],pos['foreR'],0.085),
 'foreL':(pos['foreL'],hl,0.085),'foreR':(pos['foreR'],hr,0.085),
 'legL':(pos['legL']-[0,0.03,0],pos['shinL'],0.105),'legR':(pos['legR']-[0,0.03,0],pos['shinR'],0.105),
 'shinL':(pos['shinL'],np.array([-0.09,0.0,-0.03]),0.105),'shinR':(pos['shinR'],np.array([0.09,0.0,-0.03]),0.105)}
def dseg(p,a,b):
    ab=b-a; t=np.clip(((p-a)@ab)/(ab@ab),0,1); return np.linalg.norm(p-(a+t[:,None]*ab),axis=1)
W=np.zeros((len(P),len(names))); n=len(P)
for k,(a,b,r) in seg.items(): W[:,idx[k]]=1.0/np.maximum(dseg(P,np.array(a,float),np.array(b,float))/r,0.05)**6
# tail: blend hips -> tail1 -> tail2 along its length
tl=np.clip(P[tail][:,2]-root_t[2],0,None); L=tl.max(); u=tl/L
W[tail]=0; W[tail,idx['hips']]=np.clip(1-u/0.12,0,1); W[tail,idx['tail2']]=np.clip((u-0.3)/0.4,0,1); W[tail,idx['tail1']]=1-W[tail,idx['hips']]-W[tail,idx['tail2']]
# hands follow their arm fully, ears the head
for h,k in ((min(hands,key=lambda r:r[2][0]),'foreL'),(max(hands,key=lambda r:r[2][0]),'foreR')):
    m=lab==h[0]; W[m]=0; W[m,idx[k]]=1
m=(P[:,1]>0.63)&~tail; W[m]=0; W[m,idx['head']]=1
W[W<0.02*W.max(1,keepdims=True)]=0
top=np.argsort(-W,1)[:,:4]; w4=np.take_along_axis(W,top,1); w4/=w4.sum(1,keepdims=True)
print('dominant counts',{names[i]:int(c) for i,c in zip(*np.unique(top[:,0],return_counts=True))})
# normals
fn=np.cross(P[T[:,1]]-P[T[:,0]],P[T[:,2]]-P[T[:,0]]); N=np.zeros_like(P)
for i in range(3): np.add.at(N,T[:,i],fn)
N/=np.maximum(np.linalg.norm(N,axis=1,keepdims=True),1e-9)
ee=np.concatenate([T[:,[0,1]],T[:,[1,2]],T[:,[2,0]]])
for _ in range(3):
    S=N.copy()
    for a_,b_ in ((0,1),(1,0)): np.add.at(S,ee[:,a_],N[ee[:,b_]])
    N=S/np.maximum(np.linalg.norm(S,axis=1,keepdims=True),1e-9)
# animation
K=17; tt=np.linspace(0,0.8,K); ph=tt/0.8*2*np.pi
def qx(a): return np.stack([np.sin(a/2),0*a,0*a,np.cos(a/2)],1)
def qy(a): return np.stack([0*a,np.sin(a/2),0*a,np.cos(a/2)],1)
def qz(a): return np.stack([0*a,0*a,np.sin(a/2),np.cos(a/2)],1)
def qm(a,b):
    x1,y1,z1,w1=a.T; x2,y2,z2,w2=b.T
    return np.stack([w1*x2+x1*w2+y1*z2-z1*y2, w1*y2-x1*z2+y1*w2+z1*x2, w1*z2+x1*y2-y1*x2+z1*w2, w1*w2-x1*x2-y1*y2-z1*z2],1)
s=np.sin(ph); c=np.cos(ph)
cp=np.maximum(0,c); cn=np.maximum(0,-c)
rot={'legL':qm(qz(-0.07+0*s),qx(0.62*s+0.08)),'legR':qm(qz(0.07+0*s),qx(-0.62*s+0.08)),'shinL':qx(-1.15*cp-0.1),'shinR':qx(-1.15*cn-0.1),
 'armL':qm(qz(-0.28+0.1*s),qx(-0.75*s)),'armR':qm(qz(0.28+0.1*s),qx(0.75*s)),'foreL':qx(0.7-0.35*s),'foreR':qx(0.7+0.35*s),
 'spine':qm(qm(qy(0.3*s),qz(-0.11*s)),qx(-0.05+0.04*np.cos(2*ph))),'head':qm(qm(qy(-0.2*s),qz(0.06*s)),qx(0.26+0.06*np.cos(2*ph+0.6))),'hips':qm(qz(0.15*s),qy(-0.16*s)),
 'tail1':qy(0.3*np.sin(ph-0.7)),'tail2':qm(qy(0.45*np.sin(ph-1.6)),qx(0.12*np.cos(2*ph)))}
def local(k): p=J[k][0]; return pos[k]-(pos[p] if p else 0)
trs={'hips':local('hips')+np.stack([0.03*s,0.034*np.cos(2*ph+0.4)-0.02,0*s],1)}
blobs=[]; views=[]; acc=[]
def add(arr,ct,ty,target=None,mm=False):
    b=arr.tobytes(); off=sum(len(x) for x in blobs); blobs.append(b+b'\0'*((4-len(b)%4)%4))
    v={"buffer":0,"byteOffset":off,"byteLength":len(b)}
    if target: v["target"]=target
    views.append(v); a={"bufferView":len(views)-1,"componentType":ct,"count":len(arr),"type":ty}
    if mm: a["min"]=arr.min(0).tolist() if arr.ndim>1 else [float(arr.min())]; a["max"]=arr.max(0).tolist() if arr.ndim>1 else [float(arr.max())]
    acc.append(a); return len(acc)-1
aP=add(P.astype('<f4'),5126,"VEC3",34962,True); aN=add(N.astype('<f4'),5126,"VEC3",34962)
aC=add(np.concatenate([C/255.0,np.ones((n,1))],1).astype('<f4'),5126,"VEC4",34962)
aJ=add(top.astype('<u2'),5123,"VEC4",34962); aW=add(w4.astype('<f4'),5126,"VEC4",34962)
aI=add(T.astype('<u4').reshape(-1),5125,"SCALAR",34963)
ibm=np.tile(np.eye(4,dtype='<f4'),(len(names),1,1))
for k in names: ibm[idx[k],3,:3]=-pos[k]
aM=add(ibm.reshape(-1,16),5126,"MAT4")
aT=add(tt.astype('<f4'),5126,"SCALAR",None,True)
nodes=[{"name":"rat","mesh":0,"skin":0}]
for k in names: nodes.append({"name":k,"translation":local(k).tolist(),"children":[idx[c]+1 for c in names if J[c][0]==k]})
for nd in nodes:
    if nd.get("children")==[]: del nd["children"]
samp=[];chan=[]
for k,q in rot.items(): samp.append({"input":aT,"output":add(q.astype('<f4'),5126,"VEC4"),"interpolation":"LINEAR"}); chan.append({"sampler":len(samp)-1,"target":{"node":idx[k]+1,"path":"rotation"}})
for k,tr in trs.items(): samp.append({"input":aT,"output":add(tr.astype('<f4'),5126,"VEC3"),"interpolation":"LINEAR"}); chan.append({"sampler":len(samp)-1,"target":{"node":idx[k]+1,"path":"translation"}})
j={"asset":{"version":"2.0"},"scene":0,"scenes":[{"nodes":[0,idx['hips']+1]}],"nodes":nodes,
 "meshes":[{"primitives":[{"attributes":{"POSITION":aP,"NORMAL":aN,"COLOR_0":aC,"JOINTS_0":aJ,"WEIGHTS_0":aW},"indices":aI}]}],
 "skins":[{"joints":[idx[k]+1 for k in names],"inverseBindMatrices":aM,"skeleton":idx['hips']+1}],
 "animations":[{"name":"walk","samplers":samp,"channels":chan}],"accessors":acc,"bufferViews":views,"buffers":[{"byteLength":sum(len(b) for b in blobs)}]}
js=json.dumps(j).encode(); js+=b' '*((4-len(js)%4)%4); bn=b''.join(blobs)
open(out,'wb').write(b'glTF'+struct.pack('<II',2,28+len(js)+len(bn))+struct.pack('<I4s',len(js),b'JSON')+js+struct.pack('<I4s',len(bn),b'BIN\0')+bn)
np.savez(src+'/rig.npz',P=P,C=C,T=T,top=top,w4=w4,pos=np.array([pos[k] for k in names]),par=np.array([idx[J[k][0]] if J[k][0] else -1 for k in names]),rot=np.array([rot.get(k,qx(0*s)) for k in names]),tr=np.array([trs.get(k,np.tile(local(k),(K,1))) for k in names]))
print('wrote',out)
