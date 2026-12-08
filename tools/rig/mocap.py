import numpy as np
def rot(axis,a):
    c,s=np.cos(a),np.sin(a)
    return {'X':np.array([[1,0,0],[0,c,-s],[0,s,c]]),'Y':np.array([[c,0,s],[0,1,0],[-s,0,c]]),'Z':np.array([[c,-s,0],[s,c,0],[0,0,1]])}[axis]
def align(a,b):
    a=a/np.linalg.norm(a); b=b/np.linalg.norm(b); v=np.cross(a,b); c=a@b; s=np.linalg.norm(v)
    if s<1e-8: return np.eye(3)
    K=np.array([[0,-v[2],v[1]],[v[2],0,-v[0]],[-v[1],v[0],0]]); return np.eye(3)+K+K@K*((1-c)/(s*s))
def mquat(M):
    t=np.trace(M)
    if t>0: s=np.sqrt(t+1)*2; q=[(M[2,1]-M[1,2])/s,(M[0,2]-M[2,0])/s,(M[1,0]-M[0,1])/s,0.25*s]
    elif M[0,0]>M[1,1] and M[0,0]>M[2,2]: s=np.sqrt(1+M[0,0]-M[1,1]-M[2,2])*2; q=[0.25*s,(M[0,1]+M[1,0])/s,(M[0,2]+M[2,0])/s,(M[2,1]-M[1,2])/s]
    elif M[1,1]>M[2,2]: s=np.sqrt(1+M[1,1]-M[0,0]-M[2,2])*2; q=[(M[0,1]+M[1,0])/s,0.25*s,(M[1,2]+M[2,1])/s,(M[0,2]-M[2,0])/s]
    else: s=np.sqrt(1+M[2,2]-M[0,0]-M[1,1])*2; q=[(M[0,2]+M[2,0])/s,(M[1,2]+M[2,1])/s,0.25*s,(M[1,0]-M[0,1])/s]
    q=np.array(q); return q/np.linalg.norm(q)
def parse(path):
    tok=open(path).read().split(); i=0; names=[]; parent=[]; offs=[]; chans=[]; stack=[]
    while tok[i]!='MOTION':
        t=tok[i]
        if t in('ROOT','JOINT'): names.append(tok[i+1]); parent.append(stack[-1] if stack else -1); stack.append(len(names)-1); i+=2
        elif t=='End': names.append('End_'+names[stack[-1]]); parent.append(stack[-1]); stack.append(len(names)-1); chans.append([]); i+=2
        elif t=='OFFSET': offs.append([float(x) for x in tok[i+1:i+4]]); i+=4
        elif t=='CHANNELS': n=int(tok[i+1]); chans.append(tok[i+2:i+2+n]); i+=2+n
        elif t=='}': stack.pop(); i+=1
        else: i+=1
    nf=int(tok[i+2]); ft=float(tok[i+5]); data=np.array(tok[i+6:],float).reshape(nf,-1); offs=np.array(offs); S=len(names)
    SR=np.zeros((nf,S,3,3)); SP=np.zeros((nf,S,3)); c0=0; cols=[]
    for k in range(S): cols.append(c0); c0+=len(chans[k])
    for k in range(S):
        L=np.tile(np.eye(3),(nf,1,1)); T=np.tile(offs[k],(nf,1)).astype(float)
        for ci,ch in enumerate(chans[k]):
            v=data[:,cols[k]+ci]
            if ch.endswith('position'):
                if parent[k]<0: T[:,'XYZ'.index(ch[0])]=v
            else: L=L@np.stack([rot(ch[0],x) for x in np.radians(v)])
        if parent[k]<0: SR[:,k]=L; SP[:,k]=T
        else: SR[:,k]=SR[:,parent[k]]@L; SP[:,k]=SP[:,parent[k]]+np.einsum('fij,fj->fi',SR[:,parent[k]],T)
    sid={n:k for k,n in enumerate(names)}
    return SR,SP,sid,ft,nf

def load_cycle(path, yaw_fix=0.0, fps=30):
    SR,SP,sid,ft,nf=parse(path)
    hip=SP[:,sid['Hips']]; lf=SP[:,sid['LeftFoot']]; rf=SP[:,sid['RightFoot']]
    w_=min(60,nf//10); vel=np.zeros_like(hip); vel[w_:-w_]=hip[2*w_:]-hip[:-2*w_]; vel[:,1]=0; sp=np.linalg.norm(vel,axis=1); vn=vel/np.maximum(sp[:,None],1e-6)
    rel=np.einsum('fi,fi->f',lf-rf,vn); a0,a1=w_+3,nf-w_-3
    zc=[f for f in range(a0,a1) if rel[f-1]<0<=rel[f] and sp[f]>0.6*np.median(sp[a0:a1])]; best=None
    for u_,v_ in zip(zc[:-1],zc[1:]):
        if v_-u_>400 or v_-u_<50: continue
        turn=np.degrees(np.arccos(np.clip(vn[u_]@vn[v_],-1,1)))
        if best is None or turn<best[0]: best=(turn,u_,v_)
    f0,f1=best[1],best[2]; trav=hip[f1]-hip[f0]; head=np.arctan2(trav[0],trav[2])+np.radians(yaw_fix); Yc=rot('Y',-head)
    step=max(1,int(round((1/ft)/fps))); fr=np.arange(f0,f1,step); K=len(fr); dur=(f1-f0)*ft
    R0=SR[0]
    def delta(name): k=sid[name]; return np.stack([Yc@SR[f,k]@R0[k].T for f in fr])
    def restdir(a,b): return SP[0,sid[b]]-SP[0,sid[a]]
    h=np.stack([Yc@(hip[f]-hip[f0]) for f in fr]); h[:,2]=0
    h[:,0]-=np.linspace(0,(Yc@(hip[f1]-hip[f0]))[0],K); h[:,1]-=np.linspace(0,(hip[f1]-hip[f0])[1],K)
    return dict(K=K,dur=dur,delta=delta,restdir=restdir,hipmove=h,hiph=float(np.median(hip[:,1])),stride=float(np.linalg.norm(trav[[0,2]])))
def looped(a,isq,nb):
    K=len(a); first=a[0].copy()
    if isq and first@a[-1]<0: first=-first
    err=first-(a[-1]+(a[-1]-a[-2])); out=np.concatenate([a,[first]])
    for k in range(nb):
        w=(k+1)/(nb+1); idx=K-nb+k; out[idx]=a[idx]+err*w*w
    if isq: out/=np.linalg.norm(out,axis=1,keepdims=True)
    return out

def load_clip(path, f0, f1, fps=30):
    """a one-shot action between two frames, turned to face +Z at its start, hips kept over the start point horizontally"""
    SR,SP,sid,ft,nf=parse(path); R0=SR[0]; k=sid['Hips']
    fw=SR[f0,k]@R0[k].T@np.array([0,0,1.0]); Yc=rot('Y',-np.arctan2(fw[0],fw[2]))
    step=max(1,int(round((1/ft)/fps))); fr=np.arange(f0,f1,step); K=len(fr)
    def delta(name): j=sid[name]; return np.stack([Yc@SR[f,j]@R0[j].T for f in fr])
    def restdir(a,b): return SP[0,sid[b]]-SP[0,sid[a]]
    hip=SP[:,k]; h=np.stack([Yc@(hip[f]-hip[f0]) for f in fr]); stand=float(np.median(hip[:,1][hip[:,1]>0.8*hip[:,1].max()]))
    h[:,1]=hip[fr,1]-stand
    return dict(K=K,dur=(f1-f0)*ft,delta=delta,restdir=restdir,hipmove=h,hiph=stand,stride=0.0)
