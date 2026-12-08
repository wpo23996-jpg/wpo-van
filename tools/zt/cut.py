import sys, numpy as np
from PIL import Image, ImageFilter
from scipy import ndimage as ndi
def cut(im, box, thr=14, grow=2):
    c=im.crop(box).convert('RGB'); a=np.asarray(c).astype(float)
    sm=np.asarray(c.filter(ImageFilter.GaussianBlur(1))).astype(float)
    gx=np.abs(np.diff(sm,axis=1,prepend=sm[:,:1])).max(2); gy=np.abs(np.diff(sm,axis=0,prepend=sm[:1])).max(2); edge=np.maximum(gx,gy)>thr
    lab,n=ndi.label(~edge); border=np.unique(np.concatenate([lab[0],lab[-1],lab[:,0],lab[:,-1]])); bg=np.isin(lab,border[border>0])
    bg=ndi.binary_dilation(bg,iterations=grow); fg=~bg; fg=ndi.binary_fill_holes(fg)
    l2,n2=ndi.label(fg); 
    if n2>1:
        sz=ndi.sum(fg,l2,range(1,n2+1)); fg=l2==(1+int(np.argmax(sz)))
    fg=ndi.binary_fill_holes(fg)
    al=Image.fromarray((fg*255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(0.8))
    o=c.convert('RGBA'); o.putalpha(al); bb=o.getbbox(); return o.crop(bb)
if __name__=='__main__':
    im=Image.open('/home/claude/pkg2/02_UI_Screens/02_炮塔工坊与升级界面.jpg')
    a=cut(im,(555,140,1000,535)); a.save('ui/art_chili.png'); b=cut(im,(68,538,246,700)); b.save('ui/art_honey.png'); c=cut(im,(68,345,246,497)); c.save('ui/art_meat.png')
    s=Image.new('RGBA',(1100,420),(40,150,60,255)); s.alpha_composite(a,(10,10)); s.alpha_composite(b.resize((b.size[0]*2,b.size[1]*2)),(470,10)); s.alpha_composite(c.resize((c.size[0]*2,c.size[1]*2)),(790,10)); s.convert('RGB').save('cut_sheet.jpg'); print(a.size,b.size,c.size)
