"""prep2.py <src dir> <dst dir> <yaw deg> [keep-largest]  -> copy of mesh.npz turned about the vertical axis (model front -> +Z), stray pieces dropped"""
import sys, os, shutil, numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
src,dst,yaw=sys.argv[1],sys.argv[2],np.radians(float(sys.argv[3])); os.makedirs(dst+'/x_fbx',exist_ok=True)
d=np.load(src+'/mesh.npz'); v=d['v'].reshape(-1,3).copy(); pi=d['pi'].copy(); uvi=d['uvi'].copy(); neg=pi<0; p=pi.copy(); p[neg]=-p[neg]-1; T=p.reshape(-1,3)
if len(sys.argv)>4:
    _,w=np.unique(np.round(v,4),axis=0,return_inverse=True); w=w.reshape(-1); Tw=w[T]; n=w.max()+1
    e=np.concatenate([Tw[:,[0,1]],Tw[:,[1,2]]]); nc,lab=connected_components(coo_matrix((np.ones(len(e)),(e[:,0],e[:,1])),shape=(n,n)),directed=False)
    tl=lab[Tw[:,0]]; keep=tl==np.argmax(np.bincount(tl)); print('kept tris',int(keep.sum()),'of',len(T))
    k3=np.repeat(keep,3); pi=pi[k3]; uvi=uvi[k3]
# glTF-space P=[v0,v2,-v1]; rotate about Y
P=np.stack([v[:,0],v[:,2],-v[:,1]],1); c,s=np.cos(yaw),np.sin(yaw); P=P@np.array([[c,0,s],[0,1,0],[-s,0,c]]).T
v2=np.stack([P[:,0],-P[:,2],P[:,1]],1)
np.savez(dst+'/mesh.npz',v=v2.reshape(-1),pi=pi,uv=d['uv'],uvi=uvi); shutil.copy(src+'/x_fbx/a_base.png',dst+'/x_fbx/a_base.png')
