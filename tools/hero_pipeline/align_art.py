# 原画正面图和模型正交正面渲染（无光照、绿底）按轮廓对齐，输出缩放和平移
# 用法：python -I align_art.py render_unlit_ortho.png art.jpg out_align.json
import sys
import numpy as np, json
from PIL import Image
from scipy import ndimage as nd
R=np.array(Image.open(sys.argv[1]).convert('RGB')).astype(float)
rm=~((R[:,:,1]>200)&(R[:,:,0]<60)&(R[:,:,2]<60))
A=np.array(Image.open(sys.argv[2]).convert('RGB')).astype(float)
am=(A.min(2)<235); am=nd.binary_opening(am,iterations=2); lab,nl=nd.label(am); sz=nd.sum(am,lab,range(1,nl+1)); am=lab==(1+np.argmax(sz)); am=nd.binary_fill_holes(am)
def bbox(m):
  ys,xs=np.nonzero(m); return xs.min(),xs.max(),ys.min(),ys.max()
rb=bbox(rm); ab=bbox(am); print('render',rb,'art',ab)
# 映射：render像素 -> art像素   a = s*r + t
best=None
s0=(ab[3]-ab[2])/(rb[3]-rb[2])
ry,rx=np.nonzero(rm)
for s in s0*np.linspace(0.94,1.06,13):
  for dx in np.linspace(-40,40,17):
    for dy in np.linspace(-40,40,17):
      tx=(ab[0]+ab[1])/2 - s*(rb[0]+rb[1])/2 + dx; ty=ab[3]-s*rb[3]+dy
      ax=(rx*s+tx).astype(int); ay=(ry*s+ty).astype(int)
      ok=(ax>=0)&(ax<2048)&(ay>=0)&(ay<2048)
      inter=am[ay[ok],ax[ok]].sum(); iou=inter/(len(rx)+am.sum()/(s*s)-inter)
      if best is None or iou>best[0]: best=(iou,s,tx,ty)
print('best',best)
json.dump({'s':best[1],'tx':best[2],'ty':best[3]},open(sys.argv[3],'w'))
iou,s,tx,ty=best
# overlay
H=np.zeros((1024,1024,3),np.uint8)
yy,xx=np.mgrid[0:1024,0:1024]; ax=np.clip((xx*s+tx).astype(int),0,2047); ay=np.clip((yy*s+ty).astype(int),0,2047)
warp=A[ay,ax]
Image.fromarray(warp.astype(np.uint8)).save(sys.argv[3].replace('.json','_art_warp.png'))
ov=(0.5*warp+0.5*np.where(rm[...,None],R,255)).astype(np.uint8)
Image.fromarray(ov).save(sys.argv[3].replace('.json','_overlay.png'))
