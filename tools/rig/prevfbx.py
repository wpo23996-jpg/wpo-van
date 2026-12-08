import numpy as np, glob, sys
from PIL import Image
src=sys.argv[1]
d=np.load(src+'/mesh.npz'); v=d['v'].reshape(-1,3); pi=d['pi'].copy(); uv=d['uv'].reshape(-1,2); uvi=d['uvi']; pi[pi<0]=-pi[pi<0]-1
tex=np.asarray(Image.open(sorted([p for p in glob.glob(src+'/*_fbx/*.png') if not any(s in p for s in ('normal','metallic','roughness'))])[0]).convert('RGB').resize((2048,2048)))
u=uv[uvi]; col=tex[np.clip(((1-u[:,1])*2047).astype(int),0,2047),np.clip((u[:,0]*2047).astype(int),0,2047)]
print('bbox',v.min(0).round(2),v.max(0).round(2),'tris',len(pi)//3)
T=pi.reshape(-1,3); reps=max(1,min(40,int(1500000/len(T))))
a,b,c=v[T[:,0]],v[T[:,1]],v[T[:,2]]; ca,cb,cc=col[0::3].astype(float),col[1::3].astype(float),col[2::3].astype(float)
r=np.random.RandomState(1).dirichlet([1,1,1],(reps,len(T)))
P=np.concatenate([a*r[i][:,0:1]+b*r[i][:,1:2]+c*r[i][:,2:3] for i in range(reps)]); C=np.concatenate([ca*r[i][:,0:1]+cb*r[i][:,1:2]+cc*r[i][:,2:3] for i in range(reps)]).astype(np.uint8)
P=P-v.mean(0); P=np.stack([P[:,0],P[:,2],-P[:,1]],1); s=np.abs(P).max(); S=600
def ry(a): return np.array([[np.cos(a),0,np.sin(a)],[0,1,0],[-np.sin(a),0,np.cos(a)]])
sh=Image.new('RGB',(1800,600))
for k,a_ in enumerate((0,np.pi/2,np.pi)):
    Q=P@ry(a_).T; x=((Q[:,0]/s*0.48+0.5)*S).astype(int); y=((-Q[:,1]/s*0.48+0.5)*S).astype(int); o=np.argsort(Q[:,2])
    img=np.full((S,S,3),(150,95,55),np.uint8)
    for dx in (0,1,2):
        for dy in (0,1,2): img[np.clip(y+dy,0,S-1)[o],np.clip(x+dx,0,S-1)[o]]=C[o]
    sh.paste(Image.fromarray(img),(k*600,0))
sh.save(src+'/prev.jpg')
