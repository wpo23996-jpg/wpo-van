"""Draws the battle HUD pieces at twice their on-screen size: turret cards (art cut from the pack's workshop screen), pan button, heart, cheese."""
import math, numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont
F='/usr/share/fonts/opentype/noto/NotoSansCJK-Black.ttc'; INK=(21,22,29,255); CREAM=(246,231,186,255); SS=3
def grad(w,h,top,bot):
    t=np.linspace(0,1,h)[:,None,None]; a=np.array(top,float)*(1-t)+np.array(bot,float)*t; return Image.fromarray(np.broadcast_to(a,(h,w,len(top))).astype(np.uint8),'RGBA' if len(top)==4 else 'RGB')
def rr(size,box,r,fill): m=Image.new('L',size,0); ImageDraw.Draw(m).rounded_rectangle(box,r,fill=fill); return m
def shadow(mask,blur,off,alpha):
    s=Image.new('RGBA',mask.size,(0,0,0,0)); sh=Image.new('RGBA',mask.size,(8,6,10,alpha)); m=Image.new('L',mask.size,0); m.paste(mask,off); s.paste(sh,(0,0),m.filter(ImageFilter.GaussianBlur(blur))); return s
def cheese(sz):
    S=sz*SS; im=Image.new('RGBA',(S,S),(0,0,0,0)); d=ImageDraw.Draw(im); p=lambda pts:[(x*S/100,y*S/100) for x,y in pts]
    body=p([(6,58),(60,12),(94,38),(94,82),(8,90)]); d.polygon(body,fill=INK); d.line(body+[body[0]],fill=INK,width=int(S*0.11),joint='curve')
    d.polygon(p([(8,60),(94,40),(94,82),(8,90)]),fill=(255,196,42,255)); d.polygon(p([(8,58),(60,14),(94,38),(8,60)]),fill=(255,226,110,255))
    for cx,cy,r in ((30,76,7),(58,66,9),(80,74,5),(50,36,6)): d.ellipse([(cx-r)*S/100,(cy-r*0.8)*S/100,(cx+r)*S/100,(cy+r*0.8)*S/100],fill=(226,150,24,255))
    return im.resize((sz,sz),Image.LANCZOS)
def heart(sz):
    S=sz*SS; t=np.linspace(0,2*math.pi,200); x=16*np.sin(t)**3; y=13*np.cos(t)-5*np.cos(2*t)-2*np.cos(3*t)-np.cos(4*t)
    pts=[(S/2+a*S*0.026,S*0.47-b*S*0.026) for a,b in zip(x,y)]; im=Image.new('RGBA',(S,S),(0,0,0,0)); d=ImageDraw.Draw(im)
    d.polygon(pts,fill=INK); d.line(pts+[pts[0]],fill=INK,width=int(S*0.11),joint='curve')
    m=Image.new('L',(S,S),0); ImageDraw.Draw(m).polygon(pts,fill=255); im.paste(grad(S,S,(255,104,122,255),(196,26,58,255)),(0,0),m)
    hl=Image.new('RGBA',(S,S),(0,0,0,0)); ImageDraw.Draw(hl).ellipse([S*0.2,S*0.2,S*0.4,S*0.36],fill=(255,255,255,150)); im.alpha_composite(hl.filter(ImageFilter.GaussianBlur(S*0.012)))
    return im.resize((sz,sz),Image.LANCZOS)
def text(d,xy,s,font,fill,stroke,sw,anchor='mm'): d.text(xy,s,font=font,fill=fill,stroke_width=sw,stroke_fill=stroke,anchor=anchor)
def card(art,price,out,glow=(255,174,61)):
    W,H=300,360; S=SS; im=Image.new('RGBA',(W*S,H*S),(0,0,0,0)); box=[14*S,10*S,(W-14)*S,282*S]; body=rr(im.size,box,48*S,255)
    im.alpha_composite(shadow(body,10*S,(0,10*S),150)); im.paste(Image.new('RGBA',im.size,INK),(0,0),body)
    inner=rr(im.size,[box[0]+9*S,box[1]+9*S,box[2]-9*S,box[3]-9*S],40*S,255); im.paste(grad(im.size[0],im.size[1],(98,104,134,255),(40,43,58,255)),(0,0),inner)
    fr=Image.new('RGBA',im.size,(0,0,0,0)); ImageDraw.Draw(fr).rounded_rectangle([box[0]+24*S,box[1]+24*S,box[2]-24*S,box[3]-24*S],28*S,outline=glow+(255,),width=6*S)
    im.alpha_composite(fr.filter(ImageFilter.GaussianBlur(7*S))); im.alpha_composite(fr)
    gl=Image.new('RGBA',im.size,(0,0,0,0)); ImageDraw.Draw(gl).ellipse([box[0]-40*S,box[1]-120*S,box[2]+40*S,box[1]+110*S],fill=(255,255,255,26)); g2=Image.new('RGBA',im.size,(0,0,0,0)); g2.paste(gl,(0,0),inner); im.alpha_composite(g2)
    a=art.copy(); k=min(214*S/a.size[0],186*S/a.size[1]); a=a.resize((int(a.size[0]*k),int(a.size[1]*k)),Image.LANCZOS); ax=(W*S-a.size[0])//2; ay=box[1]+(box[3]-box[1]-a.size[1])//2-6*S
    im.alpha_composite(shadow(a.split()[3],6*S,(0,8*S),140).crop((0,0,a.size[0],a.size[1])).resize(a.size),(ax,ay)) if False else None
    sh=Image.new('RGBA',im.size,(0,0,0,0)); sh.paste(Image.new('RGBA',a.size,(8,6,10,150)),(ax,ay+8*S),a.split()[3]); im.alpha_composite(sh.filter(ImageFilter.GaussianBlur(6*S))); im.alpha_composite(a,(ax,ay))
    pb=[72*S,250*S,(W-72)*S,318*S]; pm=rr(im.size,pb,34*S,255); im.alpha_composite(shadow(pm,6*S,(0,6*S),150)); im.paste(Image.new('RGBA',im.size,INK),(0,0),pm)
    im.paste(grad(im.size[0],im.size[1],(52,55,72,255),(34,36,48,255)),(0,0),rr(im.size,[pb[0]+7*S,pb[1]+7*S,pb[2]-7*S,pb[3]-7*S],27*S,255))
    c=cheese(46*S); im.alpha_composite(c,(pb[0]+16*S,pb[1]+11*S)); text(ImageDraw.Draw(im),(pb[0]+104*S,pb[1]+31*S),str(price),ImageFont.truetype(F,40*S),CREAM,INK,4*S)
    im.resize((W,H),Image.LANCZOS).save(out)
def ring(out):
    W=300; H=360; S=SS; im=Image.new('RGBA',(W*S,H*S),(0,0,0,0)); ImageDraw.Draw(im).rounded_rectangle([6*S,2*S,(W-6)*S,290*S],54*S,outline=(255,236,120,255),width=9*S)
    o=im.filter(ImageFilter.GaussianBlur(9*S)); o.alpha_composite(im); o.resize((W,H),Image.LANCZOS).save(out)
def pan(out):
    W=380; S=SS; N=W*S; c=N/2; R=N*0.40; im=Image.new('RGBA',(N,N),(0,0,0,0))
    gm=Image.new('L',(N,N),0); ImageDraw.Draw(gm).ellipse([c-R*1.04,c-R*1.04,c+R*1.04,c+R*1.04],fill=255); gl=Image.new('RGBA',(N,N),(0,0,0,0)); gl.paste(Image.new('RGBA',(N,N),(255,150,40,170)),(0,0),gm.filter(ImageFilter.GaussianBlur(9*S))); im.alpha_composite(gl); im.alpha_composite(shadow(gm,6*S,(0,8*S),130))
    d=ImageDraw.Draw(im); d.ellipse([c-R,c-R,c+R,c+R],fill=INK)
    yy,xx=np.mgrid[0:N,0:N]; rad=np.hypot(xx-c,yy-c)/R; t=np.clip((rad-0.55)/0.4,0,1)[...,None]; col=np.array([255,226,96])*(1-t)+np.array([255,84,26])*t
    g=Image.fromarray(np.concatenate([col,np.full((N,N,1),255.0)],2).astype(np.uint8),'RGBA'); m=Image.new('L',(N,N),0); ImageDraw.Draw(m).ellipse([c-R*0.94,c-R*0.94,c+R*0.94,c+R*0.94],fill=255); im.paste(g,(0,0),m)
    d=ImageDraw.Draw(im); r1=R*0.74; d.ellipse([c-r1,c-r1,c+r1,c+r1],fill=INK); r1*=0.93; m=Image.new('L',(N,N),0); ImageDraw.Draw(m).ellipse([c-r1,c-r1,c+r1,c+r1],fill=255); im.paste(grad(N,N,(74,56,62,255),(38,30,40,255)),(0,0),m)
    # the pan: handle to the lower left
    p=Image.new('RGBA',(N,N),(0,0,0,0)); d=ImageDraw.Draw(p); pr=R*0.4; px,py=c+R*0.1,c-R*0.1
    h=Image.new('RGBA',(N,N),(0,0,0,0)); dh=ImageDraw.Draw(h); dh.rounded_rectangle([px-R*0.11,py+pr*0.8,px+R*0.11,py+pr*0.8+R*0.62],R*0.1,fill=INK); dh.rounded_rectangle([px-R*0.065,py+pr*0.8,px+R*0.065,py+pr*0.8+R*0.57],R*0.06,fill=(92,96,110,255)); dh.ellipse([px-R*0.035,py+pr*0.8+R*0.42,px+R*0.035,py+pr*0.8+R*0.49],fill=INK)
    p.alpha_composite(h.rotate(-42,center=(px,py),resample=Image.BICUBIC))
    d.ellipse([px-pr-R*0.05,py-pr-R*0.05,px+pr+R*0.05,py+pr+R*0.05],fill=INK); d.ellipse([px-pr,py-pr,px+pr,py+pr],fill=(112,116,132,255)); d.ellipse([px-pr*0.82,py-pr*0.82,px+pr*0.82,py+pr*0.82],fill=(58,60,72,255)); d.ellipse([px-pr*0.74,py-pr*0.7,px+pr*0.74,py+pr*0.78],fill=(72,75,90,255))
    d.arc([px-pr*0.6,py-pr*0.6,px+pr*0.6,py+pr*0.6],200,260,fill=(190,194,210,255),width=int(R*0.03))
    sh=Image.new('RGBA',(N,N),(0,0,0,0)); sh.paste(Image.new('RGBA',(N,N),(0,0,0,150)),(0,int(6*S)),p.split()[3]); im.alpha_composite(sh.filter(ImageFilter.GaussianBlur(5*S))); im.alpha_composite(p)
    im.resize((W,W),Image.LANCZOS).save(out)
if __name__=='__main__':
    card(Image.open('ui/art_chili.png'),70,'ui/card_chili.png',(255,140,60)); card(Image.open('ui/art_honey.png'),80,'ui/card_honey.png',(255,196,61)); ring('ui/card_sel.png'); pan('ui/pan.png'); heart(132).save('ui/heart.png'); cheese(120).save('ui/cheese.png')
    s=Image.new('RGBA',(1500,400),(96,150,150,255)); x=10
    for n in ('card_chili','card_honey','card_sel','pan','heart','cheese'): i=Image.open('ui/%s.png'%n); s.alpha_composite(i,(x,10)); x+=i.size[0]+10
    s.convert('RGB').save('ui_sheet.jpg',quality=92)
