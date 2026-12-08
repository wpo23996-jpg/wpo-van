import json, sys
def cfg(cx, hips, spine, chest, neck, head, headtop, sh, el, wr, tip, hip, kn, an, R, tail=None, force=None, pow_=6):
    """sh/el/wr/tip and hip/kn/an are [x,y] for the +x side; R = dict torso/arm/leg/head radii"""
    J={"hips":[None,[0,hips,0]],"spine":["hips",[0,spine,0]],"chest":["spine",[0,chest,0]],"neck":["chest",[0,neck,0.02]],"head":["neck",[0,head,0.03]]}
    S={"hips":[[0,hips-0.08,0],[0,(hips+spine)/2,0],R['torso']],"spine":[[0,(hips+spine)/2,0],[0,(spine+chest)/2,0],R['torso']],"chest":[[0,(spine+chest)/2,0],[0,neck-0.06,0],R['torso']],
       "neck":[[0,neck-0.03,0.02],[0,head,0.03],R['torso']*0.6],"head":[[0,head+0.06,0.04],[0,headtop-R['head']*0.6,0.04],R['head']]}
    M={"hips":["Hips",None,None],"spine":["LowerBack",None,None],"chest":["Spine1",None,None],"neck":["Neck",None,None],"head":["Head",None,None]}
    for s,sg,nm in ((1,'L','Left'),(-1,'R','Right')):
        J["arm"+sg]=["chest",[s*sh[0],sh[1],0]]; J["fore"+sg]=["arm"+sg,[s*el[0],el[1],0]]; J["hand"+sg]=["fore"+sg,[s*wr[0],wr[1],0.02]]
        J["leg"+sg]=["hips",[s*hip[0],hip[1],0]]; J["shin"+sg]=["leg"+sg,[s*kn[0],kn[1],0.02]]; J["foot"+sg]=["shin"+sg,[s*an[0],an[1],0.02]]
        S["arm"+sg]=[[s*sh[0],sh[1],0],[s*el[0],el[1],0],R['arm']]; S["fore"+sg]=[[s*el[0],el[1],0],[s*wr[0],wr[1],0.02],R['arm']*0.93]; S["hand"+sg]=[[s*wr[0],wr[1],0.02],[s*tip[0],tip[1],0.04],R['arm']*0.9]
        S["leg"+sg]=[[s*hip[0],hip[1],0],[s*kn[0],kn[1],0.02],R['leg']]; S["shin"+sg]=[[s*kn[0],kn[1],0.02],[s*an[0],an[1]+0.01,0.02],R['leg']*0.9]; S["foot"+sg]=[[s*an[0],0.04,0.0],[s*an[0],0.04,0.25],R['leg']*0.8]
        M["arm"+sg]=[nm+"Arm",nm+"ForeArm","fore"+sg]; M["fore"+sg]=[nm+"ForeArm",nm+"Hand","hand"+sg]; M["hand"+sg]=[nm+"Hand",None,None]
        M["leg"+sg]=[nm+"UpLeg",nm+"Leg","shin"+sg]; M["shin"+sg]=[nm+"Leg",nm+"Foot","foot"+sg]; M["foot"+sg]=[nm+"Foot",None,None]
    out={"cx":cx,"pow":pow_,"joints":J,"segs":S,"map":M}
    if tail:
        pts=tail['pts']
        for i,p in enumerate(pts[:-1]): J["tail%d"%(i+1)]=["hips" if i==0 else "tail%d"%i,p]
        out["tail"]={"box":tail['box'],"tip":pts[-1]}
    if force: out["force"]=force
    return out
