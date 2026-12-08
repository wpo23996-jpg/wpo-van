import sys, glob, numpy as np
from PIL import Image, ImageDraw
src,out=sys.argv[1],sys.argv[2]
d=np.load(src+'/mesh.npz'); v=d['v'].reshape(-1,3); pi=d['pi'].copy(); uv=d['uv'].reshape(-1,2); uvi=d['uvi']; pi[pi<0]=-pi[pi<0]-1
P=v[pi]; UV=uv[uvi].copy(); UV[:,1]=1-UV[:,1]; P=np.stack([P[:,0],P[:,2],-P[:,1]],1); P[:,1]-=P[:,1].min(); P*=1.7/P[:,1].max()
lo=P[P[:,1]<0.15,0]; P[:,0]-=(lo.min()+lo.max())/2
print(src,'x',P[:,0].min().round(2),P[:,0].max().round(2),'z',P[:,2].min().round(2),P[:,2].max().round(2))
tex=np.asarray(Image.open(glob.glob(src+'/*_fbx/*.png')[0]).convert('RGB')); th,tw=tex.shape[:2]
T=P.reshape(-1,3,3); TU=UV.reshape(-1,3,2); r=np.random.RandomState(1).dirichlet([1,1,1],(16,len(T)))
pts=np.concatenate([np.einsum('nk,nkj->nj',r[i],T) for i in range(16)]); uvs=np.concatenate([np.einsum('nk,nkj->nj',r[i],TU) for i in range(16)])
C=tex[np.clip((uvs[:,1]%1*th).astype(int),0,th-1),np.clip((uvs[:,0]%1*tw).astype(int),0,tw-1)]
S=900; R=2.4; sh=Image.new('RGB',(S*3,S),(90,90,100))
def px(a): return ((a/R+0.5)*S).astype(int) if hasattr(a,'astype') else int((a/R+0.5)*S)
def py(a): return ((-(a-0.9)/R+0.5)*S).astype(int) if hasattr(a,'astype') else int((-(a-0.9)/R+0.5)*S)
# front (from +z: x right), side (from +x: -z right => front of model to the left... use z right, seen from -x), top (x right, z down=front toward viewer)
for i,(X,Y,Z,lab) in enumerate(((pts[:,0],pts[:,1],pts[:,2],'FRONT x->'),(pts[:,2],pts[:,1],-pts[:,0],'SIDE z-> (front at right)'),(pts[:,0],0.9-pts[:,2],pts[:,1],'TOP x->, front(+z) down'))):
    x=px(X); y=py(Y); o=np.argsort(Z); img=np.full((S,S,3),(90,90,100),np.uint8)
    for dx in (0,1):
        for dy in (0,1): img[np.clip(y+dy,0,S-1)[o],np.clip(x+dx,0,S-1)[o]]=C[o]
    im=Image.fromarray(img); dr=ImageDraw.Draw(im)
    for g in np.arange(-1.1,1.11,0.1):
        xx=px(g); dr.line([(xx,0),(xx,S)],fill=(0,255,255) if abs(g)<1e-6 else (60,140,140),width=1); 
        if round(g*10)%2==0: dr.text((xx+2,S-12),'%.1f'%g,fill=(0,255,255))
    for g in np.arange(0,2.01,0.1):
        yy=py(g); dr.line([(0,yy),(S,yy)],fill=(140,140,40),width=1)
        if round(g*10)%2==0: dr.text((2,yy-11),('%.1f'%g) if i<2 else ('z=%.1f'%(0.9-g)),fill=(255,255,0))
    dr.text((S//2-60,4),lab,fill=(255,255,255)); sh.paste(im,(i*S,0))
sh.save(out,quality=88)
