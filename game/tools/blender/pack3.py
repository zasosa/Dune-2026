"""Turns rendered passes into the engine's pictures: NAME.png (APNG), NAME.mask.png, cameos, build-ups and sprites.json."""
import sys,os,json,glob; sys.path[:0]=[os.path.dirname(os.path.abspath(__file__)),os.path.dirname(os.path.dirname(os.path.abspath(__file__)))]
import numpy as np, post3 as P, formats as F
from PIL import Image
RAW,OUT,HS=sys.argv[1],sys.argv[2],sys.argv[3]; ONLY=sys.argv[4:]; os.makedirs(OUT,exist_ok=True); L=HS[0].upper(); P.set_emit([12,16,17] if HS=='karvoss' else [16,17]); INFO={}
GAME=dict(tank='TANK',salvo='SALVO',hauler='HAUL',raidcar='RAID',mobileyard='MCV',trooper='TROOP',lancer='LANCE',gunpost='GUN',rocketpost='ROCK',powerplant='POWER',barracks='BARR',outpost='RADAR',yard='YARD',refinery='REF',works='WORKS')
def frame(n):
    q,A,T,E,S=P.paint(f'{RAW}/{n}.exr',HS); a=(A>=.5); u=lambda x: (np.clip(x,0,1)*255+.5).astype(np.uint8)
    pic=np.dstack([u(q),u(a)]); m=np.dstack([u(T>.45)*a,u(E>.45)*a,u(a*0),u(a*0+1)]); sh=np.zeros_like(pic); sh[...,3]=u((S>.5)|a); return pic,m,sh
def save(n,fr,shadow=True):
    pics=[f[0] for f in fr]+([f[2] for f in fr] if shadow else []); z=np.zeros_like(fr[0][1]); z[...,3]=255; ms=[f[1] for f in fr]+([z]*len(fr) if shadow else [])
    F.apng(pics,f'{OUT}/{n.lower()}.png'); F.apng(ms,f'{OUT}/{n.lower()}.mask.png'); h,w=pics[0].shape[:2]; INFO[n]=[w//2,h//2,len(pics)]
def cameo(n,parts):
    W=parts[0].copy(); W=Image.fromarray(W,'RGBA'); [W.alpha_composite(Image.fromarray(p,'RGBA')) for p in parts[1:]]; b=W.getbbox(); W=W.crop(b); k=min(108/W.width,84/W.height,2.2); W=W.resize((max(1,int(W.width*k)),max(1,int(W.height*k))),Image.LANCZOS)
    yy,xx=np.mgrid[0:96,0:120]/96.; g=np.clip(1-np.hypot(xx-.6,yy-.55),0,1); bg=np.array(dict(tiraun=(58,86,84),karvoss=(96,44,34),ixemar=(78,62,104),veydran=(58,82,54))[HS])*(.55+.8*g[...,None]); c=Image.fromarray(np.dstack([bg.clip(0,255),np.full((96,120),255)]).astype(np.uint8),'RGBA'); c.alpha_composite(W,((120-W.width)//2,(96-W.height)//2)); c.save(f'{OUT}/{n.lower()}icon.png')
def damaged(f,seed=3):
    r=np.random.default_rng(seed); p=f[0].copy(); h,w=p.shape[:2]; yy,xx=np.mgrid[0:h,0:w]; ys,xs=np.nonzero(p[...,3]); t=p[...,:3].astype(float)
    for _ in range(14):
        i=r.integers(len(ys)); q=r.uniform(6,20); d=np.hypot((xx-xs[i])*.8,(yy-ys[i])*1.2)+r.normal(size=(h,w))*1.4; k=np.clip((q-d)/4,0,1)[...,None]*.8; t=t*(1-k)+np.array([26,18,16])*k
    p[...,:3]=t.clip(0,255).astype(np.uint8); return p,f[1],f[2]
def rise(f,n=14):   # construction: the finished picture is uncovered from the ground up behind an inked edge
    h=f[0].shape[0]; ys=np.nonzero(f[0][...,3].max(1))[0]; lo,hi=ys.max(),ys.min(); o=[]
    for i in range(n):
        y=int(lo-(lo-hi)*((i+1)/n)); a=[x.copy() for x in f]; a[0][:y]=0; a[1][:y,:,:3]=0; a[2][:y]=0; e=a[0][y:y+3]; e[...,:3]=np.where(e[...,3:]>0,[255,196,90],e[...,:3]); o.append(tuple(a))
    return o
for f in sorted({os.path.basename(x)[:-4].split('_')[0] for x in glob.glob(RAW+'/*.exr')}):
    if ONLY and f not in ONLY: continue
    n=L+GAME[f]; has=lambda s: os.path.exists(f'{RAW}/{s}.exr')
    if f in('tank','salvo'): B=[frame(f'{f}_b{i:02d}') for i in range(32)]; T=[frame(f'{f}_t{i:02d}') for i in range(32)]; save(n,B+T); cameo(n,[B[12][0],T[12][0]])
    elif f in('hauler','raidcar','mobileyard'): B=[frame(f'{f}_{i:02d}') for i in range(32)]; save(n,B); cameo(n,[B[12][0]])
    elif f in('trooper','lancer'): B=[frame(f'{f}_{i:02d}') for i in range(78)]; save(n,B); cameo(n,[B[3][0]])
    elif f in('gunpost','rocketpost'): B=frame(f); T=[frame(f'{f}_t{i:02d}') for i in range(32)]; save(n,[B,damaged(B),damaged(B)]); save(n+'T',T,False); save(n+'MK',rise(B)); cameo(n,[B[0],T[20][0]])
    else: B=frame(f); save(n,[B,damaged(B),damaged(B)]); save(n+'MK',rise(B)); cameo(n,[B[0]])
    print(n,flush=True)
j=f'{OUT}/sprites_{HS}{"_"+ONLY[0] if ONLY else ""}.json'; json.dump(INFO,open(j,'w'))
