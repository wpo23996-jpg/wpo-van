import numpy as np, sys
src=sys.argv[1]; g=float(sys.argv[2])
d=np.load(src+'/mesh.npz'); v=d['v'].reshape(-1,3); pi=d['pi'].copy(); pi[pi<0]=-pi[pi<0]-1; tri=pi.reshape(-1,3)
vc=np.load(src+'/vc.npz')['vc'].astype(np.float64)
P=np.stack([-v[:,0],v[:,2],v[:,1]],1); P[:,1]-=P[:,1].min(); P/=P[:,1].max(); P[:,0]-=0.0
q=np.floor(P/g).astype(np.int64); key=(q[:,0]+500)*1000000+(q[:,1]+500)*1000+(q[:,2]+500)
u,inv=np.unique(key,return_inverse=True); n=len(u); cnt=np.bincount(inv,minlength=n)[:,None]
NP=np.stack([np.bincount(inv,P[:,i],n) for i in range(3)],1)/cnt
NC=np.stack([np.bincount(inv,vc[:,i],n) for i in range(3)],1)/cnt
t=inv[tri]; ok=(t[:,0]!=t[:,1])&(t[:,1]!=t[:,2])&(t[:,0]!=t[:,2]); t=t[ok]
ts=np.sort(t,1); _,ui=np.unique(ts,axis=0,return_index=True); t=t[ui][:,[0,2,1]]
np.savez(src+'/dec.npz',P=NP,C=NC,T=t); print('verts',n,'tris',len(t))
