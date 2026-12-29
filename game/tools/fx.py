"""Paints the battle effects: explosions, puffs, dust, smoke, muzzle flash, shell, rocket, and the rock spires. Ink outlines, flat painted shades."""
import os, json, math, random
import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter, distance_transform_edt, binary_dilation
import formats as F
HERE=os.path.dirname(os.path.dirname(os.path.abspath(__file__))); S=4       # files hold 2x the game's pixels; S = supersampling on top of game pixels
FIRE=[(255,250,214),(255,214,92),(248,140,36),(196,62,24),(96,38,30)]; SMOKE=[(150,122,104),(120,94,82),(88,68,62),(60,46,46)]; SAND=[(240,206,150),(218,172,112),(184,132,82)]; INK=(34,20,22)
def shade(field,cols,cuts):
    """Colour by height of a soft field, inked where it ends."""
    h,w=field.shape; o=np.zeros((h,w,4)); on=field>0; o[on]=(*cols[-1],255)
    for c,t in zip(cols[::-1][1:],cuts[::-1]): o[field>t]=(*c,255)
    e=binary_dilation(on,iterations=S//2+1)&~on; o[e]=(*INK,255); return o
def balls(w,h,bs):
    y,x=np.mgrid[0:h*S,0:w*S]; f=np.full((h*S,w*S),-1.)
    for bx,by,r in bs:
        if r>.3: f=np.maximum(f,1-np.hypot(x-(bx-.18*r)*S,y-(by-.22*r)*S)/(r*S)-np.clip(np.hypot(x-bx*S,y-by*S)-r*S,0,1)*9)
    return f
def down(o): im=Image.fromarray(o.clip(0,255).astype(np.uint8),'RGBA'); a=np.asarray(im.resize((im.width*2//S,im.height*2//S),Image.LANCZOS)).copy(); a[...,3]=np.where(a[...,3]>=128,255,0); return a
def boom(w,h,n,seed):
    g=random.Random(seed); R=w*.27; p=[(g.uniform(0,6.28),g.uniform(.15,1),g.uniform(.45,1),g.uniform(0,.18)) for _ in range(13)]; sp=[(g.uniform(-2.9,-.2),g.uniform(.7,1.25)) for _ in range(9)]; o=[]
    for i in range(n):
        t=(i+.5)/n; b=[]
        for a,d,s,l in p:
            q=max(0,t-l); grow=min(1,q*5)**.6; fade=max(0,1-max(0,q-.42)/.5); b.append((w/2+math.cos(a)*d*R*(.35+.9*grow),h*.62+math.sin(a)*d*R*.6*(.35+.9*grow)-q*h*.22,R*.62*s*grow*fade))
        heat=max(0,1-t*2.1); f=balls(w,h,b)
        if t<.42: k=heat; im=shade(f,FIRE,[.72-.45*k,.5-.38*k,.28-.24*k,.1])
        else: im=shade(f,[FIRE[3]]+SMOKE[1:] if t<.55 else SMOKE,[.7,.42,.16])
        d=ImageDraw.Draw(I:=Image.fromarray(im.astype(np.uint8),'RGBA'))
        for a,v in sp:                    # glowing splinters
            if .06<t<.6: x=w/2+math.cos(a)*v*w*.62*t; y=h*.6+math.sin(a)*v*h*.75*t+h*.55*t*t; r=1.5*(1-t)*S; d.ellipse([x*S-r-S*.6,y*S-r-S*.6,x*S+r+S*.6,y*S+r+S*.6],fill=INK+(255,)); d.ellipse([x*S-r,y*S-r,x*S+r,y*S+r],fill=FIRE[1 if t<.35 else 2]+(255,))
        o.append(down(np.asarray(I).astype(float)))
    return o
def puff(w,h,n,seed,cols,rise=.2,k=6,size=.2):
    g=random.Random(seed); p=[(g.uniform(0,6.28),g.uniform(.2,1),g.uniform(.6,1)) for _ in range(k)]; o=[]
    for i in range(n):
        t=(i+.5)/n; o.append(down(shade(balls(w,h,[(w/2+math.cos(a)*d*w*(.08+.2*t),h*.68+math.sin(a)*d*h*.14-t*h*rise,w*size*s*min(1,t*4)**.5*(1-t)**.6) for a,d,s in p]),cols,[.55,.25,.1][:len(cols)-1])))
    return o
def smoke(w,h,n):
    o=[]
    for i in range(n):
        b=[]
        for j in range(6):
            u=((i/n)+j/6)%1; b.append((w*.42+math.sin(u*4+j)*2.2+u*w*.16,h*.92-u*h*.75,(2.2+u*6)*(1-max(0,u-.55)/.45)))
        o.append(down(shade(balls(w,h,b),SMOKE,[.55,.3,.1])))
    return o
def flash(w,h,n):
    o=[]
    for i in range(n):
        r=[.42,.48,.34,.2][i]*w; y,x=np.mgrid[0:h*S,0:w*S]; dx,dy=x/S-w/2,y/S-h/2; a=np.arctan2(dy,dx)+i*.5; f=1-np.hypot(dx,dy)/(r*(.55+.45*np.abs(np.cos(a*2.5)))); o.append(down(shade(np.where(f>0,f,-1),FIRE[:4],[.5,.3,.12])))
    return o
def shell(w=8,h=8): return [down(shade(balls(w,h,[(w/2,h/2,2.4)]),FIRE[:3],[.55,.25]))]
def rocket(w=24,h=20):
    o=[]
    for i in range(32):
        a=-math.pi/2-i*math.pi/16                    # frame 0 looks straight up the screen, then turns left
        ux,uy=math.cos(a),math.sin(a); wx,wy=ux,uy*.62; im=Image.new('RGBA',(w*S,h*S)); d=ImageDraw.Draw(im); c=lambda k: ((w/2+wx*k)*S,(h/2+wy*k)*S)
        d.line([c(-6),c(6)],fill=INK+(255,),width=int(4.4*S)); d.line([c(-5.5),c(4)],fill=(222,206,178,255),width=int(2.6*S)); d.line([c(3),c(6.4)],fill=(176,52,34,255),width=int(2.4*S)); x,y=c(-7.2); r=1.9*S; d.ellipse([x-r,y-r,x+r,y+r],fill=FIRE[1]+(255,)); o.append(down(np.asarray(im).astype(float)))
    return o
def spire(seed,w=64,h=92):
    """A weathered rock needle standing in the middle of its cell."""
    g=np.random.default_rng(seed); im=Image.new('RGBA',(w*S,h*S)); d=ImageDraw.Draw(im); cx,gy=w/2,h/2+5; cols=[(214,126,78),(178,86,52),(128,56,40)]
    parts=[(g.uniform(-3,3),0,13,g.uniform(38,46)),(-12,2,8,g.uniform(16,24)),(12,3,8,g.uniform(12,20)),(2,6,9,g.uniform(8,13))]
    for ox,oy,r,H in parts:
        x,y=cx+ox,gy+oy; k=6; L=[(x-r*(1-.62*(j/k)**1.3)+g.uniform(-1.2,1.2),y-H*j/k) for j in range(k+1)]; Rr=[(x+r*(1-.62*(j/k)**1.3)+g.uniform(-1.2,1.2),y+1-H*j/k) for j in range(k+1)]; M=[(x+r*.18+g.uniform(-1.4,1.4),y+r*.42-(H-1)*j/k) for j in range(k+1)]
        P=lambda q:[(a*S,b*S) for a,b in q]; d.line(P(L+[M[-1]]+Rr[::-1]+[M[0],L[0]]),fill=INK+(255,),width=int(2.4*S),joint='curve'); d.polygon(P(L+M[::-1]),fill=cols[1]+(255,)); d.polygon(P(M+Rr[::-1]),fill=cols[2]+(255,)); d.polygon(P([L[-1],M[-1],Rr[-1],(x,y-H-2.5)]),fill=cols[0]+(255,))
        for j in range(1,k): a=.3+.5*g.random(); d.line(P([L[j],(L[j][0]*(1-a)+M[j][0]*a,L[j][1]*(1-a)+M[j][1]*a+.8)]),fill=(110,48,36,255),width=S//2); d.line(P([(L[j][0]+1,L[j][1]-1.4),(L[j][0]*.6+M[j][0]*.4,L[j][1]-1.1)]),fill=cols[0]+(255,),width=int(S*.8))
    sh=np.zeros((h*2,w*2,4),np.uint8); y,x=np.mgrid[0:h*2,0:w*2]/2.; sh[((x-cx-10)/19)**2+((y-gy-3)/8)**2<1]=(0,0,0,255); return [down(np.asarray(im).astype(float)),sh]
def build():
    out=os.path.join(HERE,'art','sprites'); m={}
    def put(n,w,h,f): F.apng(f,os.path.join(out,n.lower()+'.png')); m[n]=[w,h,len(f)]
    put('BOOMS',56,56,boom(56,56,14,4)); put('BOOML',116,108,boom(116,108,20,9)); put('PUFF',22,22,puff(22,22,8,2,SAND)); put('DUST',44,32,puff(44,32,10,5,SAND,.15,8,.16)); put('SMOKE',36,56,smoke(36,56,16)); put('FLASH',26,26,flash(26,26,4)); put('SHELL',8,8,shell()); put('ROCKET',24,20,rocket())
    for i in range(3): put(f'SPIRE{i+1:02d}',64,92,spire(20+i))
    json.dump(m,open(os.path.join(out,'sprites_fx.json'),'w'))
if __name__=='__main__': build()
