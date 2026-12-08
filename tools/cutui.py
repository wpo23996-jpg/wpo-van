import sys, numpy as np
from PIL import Image, ImageFilter
from scipy import ndimage
src,pre,minarea=sys.argv[1],sys.argv[2],int(sys.argv[3])
a=np.asarray(Image.open(src).convert('RGB')).astype(np.float32); r,g,b=a[...,0],a[...,1],a[...,2]
k=g-np.maximum(r,b); alpha=np.clip(1.0-(k-25)/55.0,0,1)
m=alpha>0.5; m=ndimage.binary_closing(m,iterations=2); lab,n=ndimage.label(m); sl=ndimage.find_objects(lab); out=[]
for i,s in enumerate(sl):
    area=(lab[s]==i+1).sum()
    if area<minarea: continue
    y0,y1,x0,x1=max(0,s[0].start-3),s[0].stop+3,max(0,s[1].start-3),s[1].stop+3
    al=alpha[y0:y1,x0:x1]*ndimage.binary_dilation(lab[y0:y1,x0:x1]==i+1,iterations=3)
    rgb=np.stack([r[y0:y1,x0:x1],np.minimum(g[y0:y1,x0:x1],np.maximum(r[y0:y1,x0:x1],b[y0:y1,x0:x1])+8),b[y0:y1,x0:x1]],-1)
    im=Image.fromarray(np.concatenate([rgb,al[...,None]*255],-1).astype(np.uint8),'RGBA'); out.append((y0//120,x0,im))
out.sort(key=lambda t:(t[0],t[1]))
for i,(_,_,im) in enumerate(out): im.save('%s_%d.png'%(pre,i)); print(pre,i,im.size)
