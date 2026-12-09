import numpy as np, cv2
from PIL import Image
A=np.array(Image.open('/tmp/in/11f9fa8d-IMG_7932.jpeg').convert('RGB')).astype(np.float32)
H,W=A.shape[:2]; yy,xx=np.mgrid[0:H,0:W]
CX=2050; mir=A[yy,np.clip(CX-xx,0,W-1)]
lum=lambda x:x@np.array([.299,.587,.114])
def paste(dst,c,r,soft=0.3,c2=None,r2=None):
    d=((xx-c[0])/r[0])**2+((yy-c[1])/r[1])**2
    m=np.clip((1-d)/soft,0,1)
    if c2:
        d2=((xx-c2[0])/r2[0])**2+((yy-c2[1])/r2[1])**2; m=np.maximum(m,np.clip((1-d2)/soft,0,1))
    m=m[...,None]; return dst*(1-m)+mir*m
def flip_interior(img,*a):
    L=lum(img)
    E=((((xx-943)/21.)**2+((yy-722)/42.)**2)<1)&(L<200)&(yy>=681)
    E=cv2.dilate(E.astype(np.uint8),np.ones((5,5),np.uint8))&(yy>=681)
    img=cv2.inpaint(img.clip(0,255).astype(np.uint8),E.astype(np.uint8),6,cv2.INPAINT_TELEA).astype(np.float32)
    def lb(x):
        col=lum(img[650:720,x]); d=np.nonzero(col<90)[0]
        if len(d)==0: return None
        y=650+d[0]
        while lum(img[y,x])<170 and y<720: y+=1
        return y
    xa,xb=912,972; ya,yb=lb(xa),lb(xb)
    print('liner bottoms',ya,yb)
    orig=img.copy(); M=np.zeros(img.shape[:2],np.float32)
    for x in range(916,963):
        yc=int(round(ya+(yb-ya)*(x-xa)/(xb-xa)))+0
        for y in range(yc,740):
            M[y,x]=1
            d=y-yc; l,r=orig[min(ya+2+d,799),912],orig[min(yb+2+d,799),968]; t=(x-912)/56.
            if lum(l)>180 and lum(r)>lum(l)-15: img[y,x]=l*(1-t)+r*t
            elif lum(l)>180: img[y,x]=l
            else: M[y,x]=0
    img=np.where(M[...,None]>0,cv2.GaussianBlur(img,(0,0),1.6),img); Mb=cv2.GaussianBlur(M,(0,0),2.0)[...,None]; img=orig*(1-Mb)+img*Mb
    LA=lum(A); P=((((xx-1107)/21.)**2+((yy-722)/38.)**2)<1)&(yy>=676)
    al=np.clip((170-LA)/60,0,1)*P
    dx=-227
    al2=np.roll(np.roll(al,dx,axis=1),-6,axis=0)[...,None]; src=np.roll(np.roll(A,dx,axis=1),-6,axis=0)
    return img*(1-al2)+src*al2
o=paste(A.copy(),(900,720),(128,82),0.15,(918,645),(104,58))
o=flip_interior(o,830,985,650,790)
ob=o.clip(0,255).astype(np.uint8); Lo=lum(o); mk=np.zeros(Lo.shape,np.uint8)

mk=cv2.dilate(mk,np.ones((5,5),np.uint8)); o=cv2.inpaint(ob,mk,7,cv2.INPAINT_TELEA).astype(np.float32)
Image.fromarray(o.clip(0,255).astype(np.uint8)).save('art_open.png')
c=paste(A.copy(),(1150,720),(128,82),0.3,(1128,640),(108,64))
Image.fromarray(c.clip(0,255).astype(np.uint8)).save('art_closed.png')
s=np.concatenate([A[620:800,800:1000],o[620:800,800:1000],c[620:800,1050:1250]],0)
Image.fromarray(s.clip(0,255).astype(np.uint8)).resize((600,1620)).save('/tmp/view/w_var.png')
