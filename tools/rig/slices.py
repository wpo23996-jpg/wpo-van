import numpy as np, sys
d=np.load(sys.argv[1]+'/mesh.npz'); v=d['v'].reshape(-1,3)
P=np.stack([v[:,0],v[:,2],-v[:,1]],1); P[:,1]-=P[:,1].min(); P*=1.7/P[:,1].max()
lo=P[P[:,1]<0.15,0]; P[:,0]-=(lo.min()+lo.max())/2
print('x',P[:,0].min().round(2),P[:,0].max().round(2),'z',P[:,2].min().round(2),P[:,2].max().round(2))
for y in np.arange(0.04,1.7,0.08):
    m=np.abs(P[:,1]-y)<0.04; X=P[m,0]; Z=P[m,2]
    h,_=np.histogram(X,bins=np.arange(-1.0,1.01,0.05)); hz,_=np.histogram(Z,bins=np.arange(-1.0,1.01,0.05))
    print('%.2f'%y,''.join('#' if c>0 else '.' for c in h),'|',''.join('#' if c>0 else '.' for c in hz))
