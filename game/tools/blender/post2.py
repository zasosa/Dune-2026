import numpy as np, sys, os, glob
from PIL import Image
TEAMS={'teal':(.10,.46,.47),'crimson':(.62,.17,.12),'violet':(.40,.27,.58)}
def load(p): return np.asarray(Image.open(p).convert('RGBA')).astype(np.float32)/255
def blur(a,n=1):
    for _ in range(n):
        p=np.pad(a,((1,1),(1,1),(0,0)),'edge'); p=(p[:-2]+2*p[1:-1]+p[2:])/4; a=(p[:,:-2]+2*p[:,1:-1]+p[:,2:])/4
    return a
def grade(raw,team,seed=0):
    a=load(raw+'.png'); m=load(raw+'_m.png'); obj=m[...,3:]; tm=m[...,:1]; rgb=a[...,:3]
    if team: L=rgb.mean(-1,keepdims=True); rgb=rgb*(1-tm)+tm*np.clip((rgb*.35+L*.65)*np.array(TEAMS[team])*1.12+np.clip(L-.60,0,1)*.40,0,1)
    rgb=np.clip(rgb+(rgb-blur(rgb,6))*.55,0,1); rgb=rgb**1.10; rgb=rgb*rgb*(3-2*rgb)*.45+rgb*.55      # contrast
    l=rgb.mean(-1,keepdims=True); rgb=np.clip(l+(rgb-l)*1.16,0,1); rgb=rgb*(1-(1-l)**3*np.array([.02,.08,.16]))   # warm, dark shadows
    al=np.where(obj>.5,a[...,3:],np.clip((a[...,3:]-.08)/.92*1.2,0,1)*.78); e=np.zeros_like(al); e[3:-3,3:-3]=1; al=np.where(obj>.02,al,al*e); rgb=np.where(obj>.02,rgb,np.array([.10,.05,.02])); return rgb,al
def down(rgb,al,s):
    q=np.concatenate([rgb*al,al],-1); h,w,_=q.shape; q=q.reshape(h//s,s,w//s,s,4).mean((1,3)); return q[...,:3]/np.maximum(q[...,3:],1e-4),q[...,3:]
def img(rgb,al): return Image.fromarray((np.clip(np.concatenate([rgb,al],-1),0,1)*255+.5).astype(np.uint8))
def game(rgb,al,s): # game size: crisp, light grain and a reduced 5-6-5-ish palette like late-90s pre-rendered sprites
    r,a=down(rgb,al,s); r=np.clip(r+(r-blur(r))*.55,0,1); g=np.random.default_rng(1).random(r.shape[:2]+(1,))-.5; r=np.round((r+g*.022)*40)/40; return img(r,a)
