import json,struct,sys,numpy as np
from PIL import Image,ImageDraw
d=open(sys.argv[1],'rb').read();L=struct.unpack('<I',d[12:16])[0];j=json.loads(d[20:20+L]);b0=20+L+8
def acc(i):
  a=j['accessors'][i];bv=j['bufferViews'][a['bufferView']];n={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}[a['type']]
  dt={5126:np.float32,5123:np.uint16,5125:np.uint32,5121:np.uint8}[a['componentType']]
  o=b0+bv.get('byteOffset',0)+a.get('byteOffset',0)
  return np.frombuffer(d,dt,a['count']*n,o).reshape(a['count'],n)
S=1000;sc=S*0.9
p=j['meshes'][0]['primitives'][0]
P=acc(p['attributes']['POSITION']);I=acc(p['indices']).reshape(-1,3)
for view,(ax,ay,az) in {'front':(0,1,2),'side':(2,1,0)}.items():
  im=Image.new('RGB',(S,S),'white');dr=ImageDraw.Draw(im)
  order=np.argsort(P[I].mean(1)[:,az])
  for t in I[order]:
    sh=int(120+100*(P[t,az].mean()+.3))
    dr.polygon([(S/2+P[k,ax]*sc, S*0.95-P[k,ay]*sc) for k in t],fill=(sh,sh//2+40,sh//2+60))
  for g in np.arange(-0.5,0.51,0.05):
    x=S/2+g*sc; dr.line([(x,0),(x,S)],fill=(0,160,0) if abs(g*100)%10<1 else (200,230,200)); dr.text((x+2,2),f'{g:.2f}',fill='black')
  for g in np.arange(0,1.01,0.05):
    y=S*0.95-g*sc; dr.line([(0,y),(S,y)],fill=(0,160,0) if abs(g*100)%10<1 else (200,230,200)); dr.text((2,y-10),f'{g:.2f}',fill='black')
  im.save(f'/tmp/view/body_{view}.png')
