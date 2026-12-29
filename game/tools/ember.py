"""Paints the ember fields: four variants, twelve densities each, shadows in the back half."""
import os, json, math, random
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
import formats as F
HERE=os.path.dirname(os.path.dirname(os.path.abspath(__file__))); W,H=60,48; S=8      # game pixels, supersampling; files are 2x
INK=(58,22,14,255); FACE=[(255,176,62),(236,104,26),(166,54,20)]; HOT=(255,232,150)
def shard(d,x,y,w,h,lean,rng):
    """One leaning crystal: lit left face, dark right face, bright edge, ink outline."""
    tip=(x+lean,y-h); a=(x-w,y-w*.15); b=(x+w*.15,y+w*.42); c=(x+w,y-w*.1); sl=(x-w*.8+lean*.75,y-h*.72); sr=(x+w*.75+lean*.75,y-h*.66); m=(x+w*.1+lean*.8,y-h*.62)
    j=lambda c: tuple(int(max(0,min(255,v*rng.uniform(.92,1.08)))) for v in c)+(255,)
    d.line([a,sl,tip,sr,c,b,a],fill=INK,width=int(S*1.5),joint='curve')
    d.polygon([a,sl,m,b],fill=j(FACE[1])); d.polygon([b,m,sr,c],fill=j(FACE[2])); d.polygon([sl,tip,sr,m],fill=j(FACE[0]))
    d.line([sl,m,b],fill=HOT+(255,),width=max(1,int(S*.45))); d.line([m,sr],fill=HOT+(200,),width=max(1,int(S*.35)))
def variant(k):
    rng=random.Random(100+k); pts=[]
    while len(pts)<26:                                     # spread over the diamond, away from each other
        u,v=rng.uniform(-.92,.92),rng.uniform(-.92,.92)
        if abs(u)+abs(v)>.9 or any(math.hypot(u-a,(v-b)*.8)<.2 for a,b,*_ in pts): 
            if rng.random()<.985: continue
        if abs(u)+abs(v)>.9: continue
        pts.append((u,v,rng.uniform(.75,1.25),rng.uniform(-.28,.28)))
    body=[]; shad=[]
    for n in range(12):
        t=(n+1)/12; im=Image.new('RGBA',(W*S,H*S)); sh=Image.new('L',(W*S,H*S)); g=Image.new('L',(W*S,H*S)); cx,cy=W/2*S,H/2*S
        d=ImageDraw.Draw(im); ds=ImageDraw.Draw(sh); dg=ImageDraw.Draw(g); use=sorted(pts[:round(4+22*t)],key=lambda p:p[1])
        for u,v,s,l in use:                                 # ember dust under every cluster
            x,y,r=cx+u*28*S,cy+v*14*S,(3.5+3.2*t)*s*S; dg.ellipse([x-r*1.5,y-r*.7,x+r*1.5,y+r*.8],fill=int(120+80*t))
        g=g.filter(ImageFilter.GaussianBlur(S*1.1)); dust=np.zeros((H*S,W*S,4),np.uint8); nz=np.random.default_rng(k).uniform(.7,1.15,(H*2,W*2)); nz=np.kron(nz,np.ones((S//2,S//2)))
        a=np.asarray(g)/255; dust[...,:3]=np.clip(np.array([214,92,30])*nz[...,None],0,255); dust[...,3]=np.where(a*nz>.3,np.clip(a*nz*330,0,215),0); im=Image.alpha_composite(Image.fromarray(dust),im); d=ImageDraw.Draw(im)
        for u,v,s,l in use:
            x,y=cx+u*26*S,cy+(v*12+2)*S; h=(4.5+6.5*t)*s*S; w=(1.9+1.3*t)*s*S; ds.polygon([(x-w,y),(x+w*.4,y+w*.5),(x+h*.9,y+h*.28),(x+h*.7,y+h*.1)],fill=255); shard(d,x,y,w,h,l*h,rng)
            if s>.95: shard(d,x+w*1.25,y+w*.35,w*.6,h*.5,h*.18,rng)
        small=im.resize((W*2,H*2),Image.LANCZOS); body.append(np.asarray(small)); q=np.zeros((H*2,W*2,4),np.uint8); q[...,3]=np.asarray(sh.resize((W*2,H*2),Image.LANCZOS)); shad.append(q)
    return body+shad
if __name__=='__main__':
    out=os.path.join(HERE,'art','sprites'); meta={}
    for k in range(4): F.apng(variant(k),os.path.join(out,f'ember{k+1}.png')); meta[f'EMBER{k+1}']=[W,H,24]
    json.dump(meta,open(os.path.join(out,'sprites_ember.json'),'w'))
