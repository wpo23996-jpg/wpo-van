import json,sys; sys.path.insert(0,'/home/claude/tools'); from mkcfg import cfg
MO='/home/claude/-/assets/kitchen/m/mocap/'
c=cfg(0.0, hips=0.38, spine=0.52, chest=0.68, neck=0.9, head=0.98, headtop=1.7, sh=[0.42,0.78], el=[0.55,0.6], wr=[0.52,0.46], tip=[0.5,0.34], hip=[0.2,0.34], kn=[0.24,0.2], an=[0.25,0.07],
      R={'torso':0.4,'arm':0.16,'leg':0.17,'head':0.42})
c['cz']=-0.25
# left arm holds the pan out in front
J=c['joints']; S=c['segs']
J['foreL'][1]=[0.5,0.62,0.08]; J['handL'][1]=[0.55,0.52,0.36]
S['armL']=[[0.42,0.78,0],[0.5,0.62,0.08],0.16]; S['foreL']=[[0.5,0.62,0.08],[0.55,0.52,0.36],0.15]; S['handL']=[[0.55,0.52,0.36],[0.56,0.5,0.48],0.14]
c['force']=[{"box":[[-0.6,1.0,-0.6],[0.38,1.8,0.6]],"to":"head"},
            {"box":[[0.38,0.05,0.15],[1.0,1.5,1.0]],"to":"handL"},
            {"box":[[0.3,0.05,0.22],[1.0,1.5,1.0]],"to":"handL","rgb":[[0,0,0],[120,120,120]]}]
for k in ('armL','foreL','handL'): del c['map'][k]
c['extra']={'walk':{'armL':{'axis':'X','keys':[[0,-10],[0.25,10],[0.5,-10],[0.75,10],[1,-10]]}},
            'attack':{'armL':{'axis':'X','keys':[[0,0],[0.25,-45],[0.4,-50],[0.58,65],[0.72,60],[1,0]]}}}
c['proc']=[{'name':'idle','dur':2.0,'hipy':[[0,0],[0.5,-0.012],[1,0]],'joints':{
  'chest':{'axis':'X','keys':[[0,0],[0.5,2.5],[1,0]]},'head':{'axis':'X','keys':[[0,0],[0.5,-2.5],[1,0]]},
  'armL':{'axis':'X','keys':[[0,0],[0.5,5],[1,0]]},'armR':{'axis':'Z','keys':[[0,0],[0.5,-4],[1,0]]}}}]
c['clips']=[{"name":"attack","bvh":MO+"02_05.bvh","f0":294,"f1":399},{"name":"die","bvh":MO+"90_16.bvh","f0":290,"f1":520}]
json.dump(c,open(sys.argv[1],'w'))
