import json,sys; sys.path.insert(0,'/home/claude/tools'); from mkcfg import cfg
MO='/home/claude/-/assets/kitchen/m/mocap/'
CL=[{"name":"attack","bvh":MO+"02_05.bvh","f0":294,"f1":399},{"name":"die","bvh":MO+"90_16.bvh","f0":290,"f1":520}]
def limb(c,sg,kind,a,b,d,tip,r):
    n=('arm','fore','hand') if kind=='arm' else ('leg','shin','foot'); J=c['joints']; S=c['segs']
    J[n[0]+sg][1]=a; J[n[1]+sg][1]=b; J[n[2]+sg][1]=d
    S[n[0]+sg]=[a,b,r]; S[n[1]+sg]=[b,d,r*0.93]; S[n[2]+sg]=[d,tip,r*0.9] if kind=='arm' else [[d[0],0.04,d[2]-0.03],[d[0],0.04,d[2]+0.25],r*0.8]
# ---- small rat: fists up, one foot forward
c=cfg(0.0,hips=0.4,spine=0.55,chest=0.72,neck=0.92,head=1.0,headtop=1.7,sh=[0.3,0.9],el=[0.4,0.85],wr=[0.46,0.8],tip=[0.5,0.72],hip=[0.2,0.38],kn=[0.27,0.23],an=[0.3,0.08],
      R={'torso':0.36,'arm':0.12,'leg':0.15,'head':0.42},tail={'box':[[-0.45,0.22,-1.3],[0.45,1.0,-0.33]],'pts':[[0.1,0.35,-0.3],[0.05,0.27,-0.55],[-0.05,0.4,-0.8],[-0.12,0.6,-0.92],[-0.17,0.8,-0.97]]})
c['joints']['head'][1]=[0,1.0,0.1]
limb(c,'R','arm',[-0.3,0.9,0.0],[-0.4,0.85,-0.05],[-0.46,0.8,-0.1],[-0.5,0.72,-0.12],0.12)
limb(c,'L','arm',[0.25,0.9,0.1],[0.25,0.83,0.35],[0.2,0.82,0.55],[0.15,0.8,0.68],0.12)
limb(c,'R','leg',[-0.2,0.38,-0.05],[-0.27,0.24,-0.15],[-0.3,0.1,-0.25],None,0.15)
limb(c,'L','leg',[0.2,0.38,0.05],[0.28,0.22,0.15],[0.33,0.07,0.22],None,0.15)
c['force']=[{"box":[[-0.9,1.02,-0.6],[0.9,1.8,1.2]],"to":"head"},{"box":[[-0.5,0.9,0.3],[0.6,1.8,1.2]],"to":"head"}]
for k in ('armL','foreL','handL','armR','foreR','handR'): del c['map'][k]
c['extra']={'walk':{'armL':{'axis':'X','keys':[[0,-30],[0.5,28],[1,-30]]},'armR':{'axis':'X','keys':[[0,28],[0.5,-30],[1,28]]}},
            'attack':{'armL':{'axis':'X','keys':[[0,0],[0.3,-40],[0.5,25],[0.7,20],[1,0]]},'armR':{'axis':'Y','keys':[[0,0],[0.5,-25],[1,0]]}}}
c['clips']=CL; json.dump(c,open('rat.json','w'))
# ---- cheese carrier: everything above the waist is one block under the cheese
c=cfg(0.0,hips=0.33,spine=0.45,chest=0.58,neck=0.72,head=0.8,headtop=1.0,sh=[0.25,0.75],el=[0.35,0.9],wr=[0.33,1.05],tip=[0.33,1.15],hip=[0.18,0.3],kn=[0.25,0.17],an=[0.28,0.06],
      R={'torso':0.36,'arm':0.1,'leg':0.14,'head':0.3},tail={'box':[[-0.3,0.0,-1.4],[0.3,1.0,-0.28]],'pts':[[0.0,0.3,-0.26],[0.02,0.24,-0.55],[0.03,0.28,-0.8],[0.04,0.55,-0.95],[0.05,0.82,-1.08]]})
c['cz']=0.22
c['force']=[{"box":[[-2,0.92,-2],[2,2,2]],"to":"chest"},{"box":[[-2,0.6,-2],[2,2,2]],"to":"chest","rgb":[[170,110,0],[255,255,120]]},{"box":[[-0.5,0.62,0.25],[0.5,1.0,1.2]],"to":"chest"}]
for k in ('spine','chest','neck','head','armL','foreL','handL','armR','foreR','handR'): del c['map'][k]
c['clips']=CL; json.dump(c,open('cheese.json','w'))
# ---- king
c=cfg(0.0,hips=0.45,spine=0.62,chest=0.85,neck=1.08,head=1.2,headtop=1.7,sh=[0.6,1.08],el=[0.8,0.85],wr=[0.78,0.65],tip=[0.75,0.5],hip=[0.3,0.4],kn=[0.32,0.22],an=[0.33,0.08],
      R={'torso':0.6,'arm':0.22,'leg':0.22,'head':0.4})
c['cz']=-0.05
c['force']=[{"box":[[-0.3,1.15,-0.6],[0.3,1.8,0.8]],"to":"head"},{"box":[[-0.6,1.38,-0.6],[0.6,1.8,0.8]],"to":"head"}]
for k in ('armL','foreL','handL','armR','foreR','handR'): del c['map'][k]
c['extra']={'walk':{'armL':{'axis':'X','keys':[[0,-9],[0.5,9],[1,-9]]},'armR':{'axis':'X','keys':[[0,9],[0.5,-9],[1,9]]}},
            'attack':{'armR':{'axis':'X','keys':[[0,0],[0.3,-95],[0.45,-105],[0.6,-15],[0.75,-20],[1,0]]},'armL':{'axis':'X','keys':[[0,0],[0.35,-30],[0.6,10],[1,0]]}}}
c['clips']=CL; json.dump(c,open('king.json','w'))
