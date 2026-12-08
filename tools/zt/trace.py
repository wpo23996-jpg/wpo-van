"""Finds a walking route along the painted road of each map: road pixels by colour near a sample point, then the cheapest path start -> vias -> end."""
import sys, json, glob, heapq, numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as ndi
SPEC=json.load(open(sys.argv[1])); OUT={}
fs={f.split('/')[-1][:2]:f for f in glob.glob('/home/claude/pkg2/04_2D_Maps_13Stages/*.jpg')}
yy,xx=np.mgrid[-28:29,-28:29]; DISK=(xx*xx+yy*yy)<=28*28
def route(cost,a,b):
    H,W=cost.shape; dist=np.full((H,W),1e18); prev={}; dist[a]=0; pq=[(0.0,a)]
    while pq:
        d,(y,x)=heapq.heappop(pq)
        if (y,x)==b: break
        if d>dist[y,x]: continue
        for dy,dx in ((1,0),(-1,0),(0,1),(0,-1),(1,1),(1,-1),(-1,1),(-1,-1)):
            ny,nx=y+dy,x+dx
            if 0<=ny<H and 0<=nx<W:
                nd=d+cost[ny,nx]*(1.414 if dy and dx else 1.0)
                if nd<dist[ny,nx]: dist[ny,nx]=nd; prev[(ny,nx)]=(y,x); heapq.heappush(pq,(nd,(ny,nx)))
    p=[b]
    while p[-1]!=a: p.append(prev[p[-1]])
    return p[::-1]
sheets=[]
for key in sorted(SPEC):
    sp=SPEC[key]; im=Image.open(fs[key]).convert('RGB'); a=np.asarray(im).astype(float); mask=np.zeros(a.shape[:2],bool)
    for sx,sy in sp['sample']:
        col=np.median(a[sy-5:sy+6,sx-5:sx+6].reshape(-1,3),0); mask|=np.linalg.norm(a-col,axis=2)<sp.get('tol',40)
    raw=mask.mean(); er=ndi.binary_erosion(mask,iterations=5); lab,n=ndi.label(er)
    if n: sz=ndi.sum(er,lab,range(1,n+1)); er=np.isin(lab,1+np.nonzero(sz>sp.get('area',5000))[0])
    mask=ndi.binary_dilation(er,iterations=5); print(key,'raw %.3f kept %.3f'%(raw,mask.mean())); small=mask[::4,::4]; dt=ndi.distance_transform_edt(small)
    cost=np.where(small,1.0+12.0/(dt+1.0),sp.get('off',80.0))
    # where towers may stand: flat, lit floor (few edges), not road, inside the arena
    g=np.asarray(im.convert('L')).astype(float); gm=np.maximum(np.abs(np.diff(g,axis=1,prepend=g[:,:1])),np.abs(np.diff(g,axis=0,prepend=g[:1])))>22
    dens=ndi.uniform_filter(gm.astype(float),size=56); bright=ndi.uniform_filter(g,size=40)
    okb=(dens<sp.get('dens',0.15))&(bright>sp.get('bright',70))&~ndi.binary_dilation(mask,iterations=10)
    okb=ndi.binary_opening(okb,iterations=6); grid=okb[8::16,8::16]; rows=[''.join('1' if v else '0' for v in r) for r in grid]
    ov=im.copy(); ov.paste(Image.new('RGB',im.size,(0,255,255)),(0,0),Image.fromarray((mask*110).astype(np.uint8))); ov.paste(Image.new('RGB',im.size,(60,255,60)),(0,0),Image.fromarray((okb*90).astype(np.uint8))); d=ImageDraw.Draw(ov)
    routes=[]; offs=[]
    for ri,rt in enumerate(sp.get('routes',[])):
        pts=[rt['start']]+rt.get('via',[])+[rt['end']]; cells=[]
        for x,y in pts:
            c=(min(y//4,small.shape[0]-1),min(x//4,small.shape[1]-1))
            if not small[c] and small.any() and (x,y) not in (tuple(rt['start']),tuple(rt['end'])):
                ys,xs=np.nonzero(small); k=np.argmin((ys-c[0])**2+(xs-c[1])**2)
                if (ys[k]-c[0])**2+(xs[k]-c[1])**2<30**2: c=(int(ys[k]),int(xs[k]))
            cells.append(c)
        path=[]
        for u,v in zip(cells[:-1],cells[1:]): path+=route(cost,u,v)[(1 if path else 0):]
        P=np.array([(x*4+2,y*4+2) for y,x in path],float)
        for _ in range(3): P[1:-1]=(P[:-2]+P[1:-1]*2+P[2:])/4
        keep=list(range(0,len(P),7)); keep=keep if keep[-1]==len(P)-1 else keep+[len(P)-1]; P=P[keep]
        offs.append(float((~small[tuple(np.array(path).T)]).mean())); routes.append([[int(x),int(y)] for x,y in P])
        d.line([tuple(q) for q in P],fill=((255,0,0),(255,0,255),(255,140,0))[ri%3],width=7)
        for x,y in pts: d.ellipse([x-12,y-12,x+12,y+12],outline=(255,255,0),width=4)
    OUT[key]={'routes':routes,'mask':rows}; sheets.append(ov.resize((688,384))); print(key,'routes',len(routes),'off-road',['%.0f%%'%(o*100) for o in offs],'buildable %.0f%%'%(grid.mean()*100))
json.dump(OUT,open(sys.argv[2],'w'))
for i in range(0,len(sheets),4):
    s=Image.new('RGB',(1376,768))
    for k,o in enumerate(sheets[i:i+4]): s.paste(o,((k%2)*688,(k//2)*384))
    s.save('paths/sheet_%d.jpg'%(i//4),quality=85)
