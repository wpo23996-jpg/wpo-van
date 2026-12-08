"""Draws the tap-a-spot build wheel: ring, round option buttons (turret art from the pack), upgrade, sell, max, price pill, name plate."""
import sys, math, numpy as np
sys.path.insert(0,'/home/claude/tools')
from PIL import Image, ImageDraw, ImageFilter, ImageFont
from mkui import grad, shadow, cheese, text, INK, CREAM, F, SS
GOLD=(246,196,84,255)
def circ(N,c,r,fill): m=Image.new('L',(N,N),0); ImageDraw.Draw(m).ellipse([c-r,c-r,c+r,c+r],fill=fill); return m
def wheel(out,W=340):
    # a thin, light ring that just frames the spot, the way tap-to-build wheels are usually drawn
    S=SS; N=W*S; c=N/2; r=N*0.445; im=Image.new('RGBA',(N,N),(0,0,0,0)); d=ImageDraw.Draw(im)
    d.ellipse([c-r,c-r,c+r,c+r],fill=(255,244,214,26))
    d.ellipse([c-r,c-r,c+r,c+r],outline=(21,22,29,150),width=11*S); d.ellipse([c-r+3*S,c-r+3*S,c+r-3*S,c+r-3*S],outline=(255,240,200,235),width=5*S)
    sh=shadow(im.split()[3].point(lambda v:255 if v>100 else 0),5*S,(0,4*S),90); sh.alpha_composite(im); sh.resize((W,W),Image.LANCZOS).save(out)
def disc(out,inner_top,inner_bot,paint,W=160,rim=GOLD):
    S=SS; N=W*S; c=N/2; R=N*0.44; im=Image.new('RGBA',(N,N),(0,0,0,0))
    im.alpha_composite(shadow(circ(N,c,R,255),R*0.08,(0,int(R*0.1)),150)); im.paste(Image.new('RGBA',(N,N),INK),(0,0),circ(N,c,R,255))
    im.paste(grad(N,N,(255,232,150,255),(204,138,48,255)) if rim==GOLD else grad(N,N,(190,194,206,255),(110,114,128,255)),(0,0),circ(N,c,R*0.91,255))
    im.paste(Image.new('RGBA',(N,N),INK),(0,0),circ(N,c,R*0.79,255)); inner=circ(N,c,R*0.73,255); im.paste(grad(N,N,inner_top,inner_bot),(0,0),inner)
    gl=Image.new('RGBA',(N,N),(0,0,0,0)); ImageDraw.Draw(gl).ellipse([c-R,c-R*1.5,c+R,c-R*0.1],fill=(255,255,255,30)); g2=Image.new('RGBA',(N,N),(0,0,0,0)); g2.paste(gl,(0,0),inner); im.alpha_composite(g2)
    layer=Image.new('RGBA',(N,N),(0,0,0,0)); paint(layer,N,c,R*0.92,S)
    sh=Image.new('RGBA',(N,N),(0,0,0,0)); sh.paste(Image.new('RGBA',(N,N),(0,0,0,150)),(0,4*S),layer.split()[3]); im.alpha_composite(sh.filter(ImageFilter.GaussianBlur(3*S))); im.alpha_composite(layer)
    im.resize((W,W),Image.LANCZOS).save(out)
def check(layer,N,c,R,S):
    d=ImageDraw.Draw(layer); P=[(c-R*0.5,c+R*0.02),(c-R*0.14,c+R*0.4),(c+R*0.54,c-R*0.36)]
    d.line(P,fill=INK,width=int(R*0.42),joint='curve'); [d.ellipse([x-R*0.21,y-R*0.21,x+R*0.21,y+R*0.21],fill=INK) for x,y in P]
    d.line(P,fill=(255,255,255,255),width=int(R*0.22),joint='curve'); [d.ellipse([x-R*0.11,y-R*0.11,x+R*0.11,y+R*0.11],fill=(255,255,255,255)) for x,y in P]
def tag(out,W=116,H=46):
    S=SS; im=Image.new('RGBA',(W*S,H*S),(0,0,0,0)); m=Image.new('L',im.size,0); ImageDraw.Draw(m).rounded_rectangle([5*S,3*S,(W-5)*S,(H-8)*S],16*S,fill=255)
    im.alpha_composite(shadow(m,4*S,(0,4*S),150)); im.paste(Image.new('RGBA',im.size,INK),(0,0),m); m2=Image.new('L',im.size,0); ImageDraw.Draw(m2).rounded_rectangle([10*S,8*S,(W-10)*S,(H-13)*S],11*S,fill=255); im.paste(grad(im.size[0],im.size[1],(60,50,44,255),(36,30,30,255)),(0,0),m2)
    im.resize((W,H),Image.LANCZOS).save(out)
def art_painter(path):
    def p(layer,N,c,R,S):
        a=Image.open(path); k=min(R*1.5/a.size[0],R*1.36/a.size[1]); a=a.resize((int(a.size[0]*k),int(a.size[1]*k)),Image.LANCZOS); layer.alpha_composite(a,(int(c-a.size[0]/2),int(c-a.size[1]/2)))
    return p
def arrow(layer,N,c,R,S):
    d=ImageDraw.Draw(layer); pts=[(0,-0.62),(0.58,0.02),(0.24,0.02),(0.24,0.6),(-0.24,0.6),(-0.24,0.02),(-0.58,0.02)]; P=[(c+x*R*0.82,c+y*R*0.82) for x,y in pts]
    d.polygon(P,fill=INK); d.line(P+[P[0]],fill=INK,width=int(16*S),joint='curve'); d.polygon(P,fill=(255,255,255,255))
def sell(layer,N,c,R,S):
    ch=cheese(int(R*1.15)); layer.alpha_composite(ch,(int(c-ch.size[0]/2-R*0.1),int(c-ch.size[1]/2-R*0.02)))
    d=ImageDraw.Draw(layer); text(d,(c+R*0.42,c+R*0.34),'+',ImageFont.truetype(F,int(R*0.7)),(255,255,255,255),INK,int(6*S))
def mx(layer,N,c,R,S): text(ImageDraw.Draw(layer),(c,c-R*0.04),'MAX',ImageFont.truetype(F,int(R*0.5)),CREAM,INK,int(6*S))
def pill(out,W=176,H=64):
    S=SS; im=Image.new('RGBA',(W*S,H*S),(0,0,0,0)); m=Image.new('L',im.size,0); ImageDraw.Draw(m).rounded_rectangle([6*S,4*S,(W-6)*S,(H-10)*S],25*S,fill=255)
    im.alpha_composite(shadow(m,5*S,(0,5*S),150)); im.paste(Image.new('RGBA',im.size,INK),(0,0),m); m2=Image.new('L',im.size,0); ImageDraw.Draw(m2).rounded_rectangle([12*S,10*S,(W-12)*S,(H-16)*S],19*S,fill=255); im.paste(grad(im.size[0],im.size[1],(58,61,80,255),(34,36,48,255)),(0,0),m2)
    ch=cheese(36*S); im.alpha_composite(ch,(18*S,9*S)); im.resize((W,H),Image.LANCZOS).save(out)
def plate(out,W=360,H=76):
    S=SS; im=Image.new('RGBA',(W*S,H*S),(0,0,0,0)); m=Image.new('L',im.size,0); ImageDraw.Draw(m).rounded_rectangle([6*S,4*S,(W-6)*S,(H-10)*S],22*S,fill=255)
    im.alpha_composite(shadow(m,5*S,(0,5*S),150)); im.paste(Image.new('RGBA',im.size,INK),(0,0),m); m2=Image.new('L',im.size,0); ImageDraw.Draw(m2).rounded_rectangle([13*S,11*S,(W-13)*S,(H-17)*S],16*S,fill=255); im.paste(grad(im.size[0],im.size[1],(252,240,202,255),(236,212,160,255)),(0,0),m2)
    im.resize((W,H),Image.LANCZOS).save(out)
if __name__=='__main__':
    wheel('ui/wheel.png'); SL=((96,102,134,255),(40,43,60,255))
    disc('ui/opt_chili.png',*SL,art_painter('ui/art_chili.png')); disc('ui/opt_honey.png',*SL,art_painter('ui/art_honey.png'))
    disc('ui/opt_up.png',(140,224,84,255),(40,140,48,255),arrow); disc('ui/opt_sell.png',(236,120,80,255),(150,48,36,255),sell); disc('ui/opt_max.png',(120,124,138,255),(66,68,80,255),mx,rim=None)
    disc('ui/opt_ok.png',(120,226,96,255),(30,150,60,255),check); tag('ui/tag.png')
    s=Image.new('RGBA',(1300,400),(120,170,160,255)); s.alpha_composite(Image.open('ui/wheel.png'),(20,30))
    for n,(x,y) in (('opt_chili',(-10,0)),('opt_honey',(230,0))): s.alpha_composite(Image.open('ui/%s.png'%n),(x+20,y+30)); s.alpha_composite(Image.open('ui/tag.png'),(x+42,y+150))
    x=420
    for n in ('opt_up','opt_sell','opt_max','opt_ok','tag'): i=Image.open('ui/%s.png'%n); s.alpha_composite(i,(x,60)); x+=i.size[0]+14
    s.alpha_composite(Image.open('ui/pan.png'),(900,10)); s.convert('RGB').save('menu_sheet.jpg',quality=92)
