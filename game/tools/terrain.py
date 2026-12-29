"""Procedural desert: seamless sand and rock, lit from the north-west, cut into isometric cells."""
import numpy as np, os
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates
P=8; RES=64; N=P*RES   # an 8x8 cell seamless patch
def noise(seed,f,oct=5,aniso=(1,1),gain=.5):
    r=np.random.default_rng(seed); o=np.zeros((N,N)); a=1
    for k in range(oct):
        s=N/(f*2**k)/2.6; n=gaussian_filter(r.normal(size=(N,N)),(s*aniso[0],s*aniso[1]),mode='wrap'); o+=a*n/n.std(); a*=gain
    return o/o.std()
def light(h,k): # h in cells; x runs down-right on screen, y down-left; sun from the left/up
    gy=(np.roll(h,-1,0)-np.roll(h,1,0))*RES/2; gx=(np.roll(h,-1,1)-np.roll(h,1,1))*RES/2
    return np.clip(1+k*(gx*.95+gy*.25),.45,1.6)
def lerp(a,b,t): t=np.clip(t,0,1)[...,None]; return a*(1-t)+b*t
C=lambda *v: np.array(v,float)
def bands(l,steps=(.72,.90,1.06),val=(.74,.90,1.0,1.10),soft=.03):
    """Painted light: a few flat tones with a slightly soft border, as if brushed on."""
    o=np.full(l.shape,val[0]); 
    for s,a,b in zip(steps,val,val[1:]): o+=(b-a)*np.clip((l-s)/soft+.5,0,1)
    return o
def sand():
    base=noise(1,2,3); w=noise(2,2,3)*.30; yy,xx=np.mgrid[0:N,0:N]/RES
    ph=(xx*.5+yy*.25+w*1.2)%1; dune=np.where(ph<.74,ph/.74,(1-ph)/.26); dune=gaussian_filter(dune**1.5,3,mode='wrap')*np.clip(.55+noise(6,2,3)*.45,0,1)
    l=light(base*.05+dune*.26,1.0); l=gaussian_filter(l,1.6,mode='wrap'); c=lerp(C(203,152,92),C(222,176,116),.5+base*.3)
    c=c*(bands(l,(.70,.86,1.10),(.80,.91,1.0,1.07),.09)*.75+l*.25)[...,None]; g=noise(4,70,2); c*=(1+np.where(np.abs(g)>1.9,np.sign(g)*.07,g*.010))[...,None]; return np.clip(c,0,255)
def plates(n,seed):
    from scipy.spatial import cKDTree
    r=np.random.default_rng(seed); p=r.random((n,2))*P; q=np.concatenate([p+np.array([i,j])*P for i in(-1,0,1) for j in(-1,0,1)]); yy,xx=np.mgrid[0:N,0:N]/RES
    wx,wy=noise(seed+1,4,4)*.10,noise(seed+2,4,4)*.10; d,i=cKDTree(q).query(np.stack([yy+wy,xx+wx],-1).reshape(-1,2),k=2); return (d[:,1]-d[:,0]).reshape(N,N),r.normal(size=n)[i[:,0]%n].reshape(N,N)
def rock():
    b=noise(11,2,5,gain=.55); e1,t1=plates(34,31); e2,t2=plates(150,41); vis=np.clip(.62+noise(17,2,3)*.7,0,1)
    ink=np.clip(1.25-e1/.030,0,1)*vis; fine=np.clip(1.2-e2/.016,0,1)*np.clip(noise(18,3,3)*.9-.15,0,1); lip=np.clip(1-np.abs(e1-.06)/.035,0,1)*vis
    h=b*.030+t1*.012-np.clip(1-e1/.10,0,1)*.035; l=gaussian_filter(light(gaussian_filter(h,1.2,mode='wrap'),1.1),.8,mode='wrap')
    c=lerp(C(176,88,50),C(206,116,70),.5+b*.22+t1*.10); c=c*(bands(l,(.76,.90,1.10),(.80,.91,1.0,1.10),.05))[...,None]; c=lerp(c,C(228,146,94),lip*.30)
    c=lerp(c,C(74,34,22),np.maximum(ink*.88,fine*.55)); g=noise(16,55,2); c*=(1+np.where(np.abs(g)>1.8,np.sign(g)*.09,g*.012))[...,None]
    r=np.random.default_rng(5); yy,xx=np.mgrid[0:N,0:N]/RES   # scattered inked pebbles
    for _ in range(46):
        px,py,q=r.random()*P,r.random()*P,r.uniform(.025,.075); dx=(xx-px+P/2)%P-P/2; dy=(yy-py+P/2)%P-P/2; an=np.arctan2(dy,dx); R=np.hypot(dx,dy)/(q*(1+.18*np.cos(3*an+px*9)+.10*np.cos(5*an+py*7)))
        sx=np.hypot(dx-q*.6,dy-q*.15)/q; c=lerp(c,C(110,52,32),(sx<1.05)*.6); c=lerp(c,C(66,30,20),(R<1.22)*.9); c=np.where((R<1)[...,None],np.where((dx*.9+dy*.3<q*.15)[...,None],C(222,138,90),C(168,84,50)),c)
    return np.clip(c,0,255)
def sample(tex,u,v): return np.stack([map_coordinates(tex[...,k],[v*RES,u*RES],order=1,mode='grid-wrap') for k in range(3)],-1)
SS=3
def cell_uv():
    W,H=120*SS,60*SS; y,x=np.mgrid[0:H,0:W]; X=(x+.5)/W*2-1; Y=(y+.5)/H*2; return (Y+X)/2,(Y-X)/2   # u right-down, v left-down
U,V=cell_uv(); INSIDE=(U>=-.02)&(U<=1.02)&(V>=-.02)&(V<=1.02)
def out(rgb,path):
    a=np.concatenate([rgb,np.where(INSIDE,255.,0)[...,None]],-1); h,w,_=a.shape
    q=a.reshape(h//SS,SS,w//SS,SS,4); al=q[...,3:]; s=(q[...,:3]*al).sum((1,3))/np.maximum(al.sum((1,3)),1); A=np.where(al.mean((1,3))>40,255,0)
    Image.fromarray(np.concatenate([s,A],-1).clip(0,255).astype(np.uint8),'RGBA').save(path,optimize=True); return s[A[...,0]>0].mean(0)
CLIFF=50/60   # height of the painted cliff, in cell heights on screen
def smooth(t): return t*t*t*(t*(6*t-15)+10)
def build(outdir):
    os.makedirs(outdir,exist_ok=True); s,r=sand(),rock(); en=noise(21,5,4); jag=noise(23,9,3); col={}
    for i in range(64):
        x,y=i%P,i//P; col['sand']=out(sample(s,U+x,V+y),f'{outdir}/sand{i+1:02d}.png'); col['rock']=out(sample(r,U+x,V+y),f'{outdir}/rock{i+1:02d}.png')
    look=lambda t,x,y,u,v: map_coordinates(t,[(v+y)*RES,(u+x)*RES],order=1,mode='grid-wrap')
    for m in range(1,15):   # corner bits: 1 = north, 2 = east, 4 = south, 8 = west; a set corner is rock
        n,e,so,w=[(m>>k)&1 for k in range(4)]; u=np.clip(U,0,1); v=np.clip(V,0,1); a,b=smooth(u),smooth(v)
        # Smootherstep makes value and slope agree with the neighbouring cell, so outline and cliff run on across borders.
        f=n*(1-a)*(1-b)+e*a*(1-b)+so*a*b+w*(1-a)*b; da=30*u*u*(1-u)**2; db=30*v*v*(1-v)**2; fu=da*((e-n)*(1-b)+(so-w)*b); fv=db*((w-n)*(1-a)+(so-e)*a)
        for i in range(64):
            x,y=i%P,i//P; q=f+look(en,x,y,U,V)*.045; g=np.sqrt(fu**2+fv**2)+.25; dist=(q-.30)/g       # cells inside the foot of the rock
            south=np.clip(-(fu+fv)/g/1.35,-1,1); hgt=np.maximum(.045,CLIFF*np.clip(south+.18,0,1)); jj=look(jag,x,y,U,V)
            top=dist-hgt*(1+.10*jj); face=(dist>0)&(top<=0); k=np.clip(dist/hgt,0,1)                       # k: 0 foot, 1 rim
            A=sample(s,U+x,V+y); B=sample(r,U+x,V+y); X=(U-V)
            sh=np.clip(1-(-dist)/.26,0,1)*(dist<=0)*np.clip(.35+south,0,1); A=lerp(A,C(120,70,44),(sh>.35)*.55+(sh>0)*.12)
            strata=np.floor((X+x-y)*4.2+jj*.35+k*.3); hsh=np.sin(strata*12.9898)*43758.5453; hsh-=np.floor(hsh); frac=(X+x-y)*4.2+jj*.35+k*.3-strata
            F=lerp(C(120,54,34),C(176,86,50),hsh); F=F*np.where(fu>fv,.80,1.0)[...,None]; F=lerp(F,C(92,40,27),(k<.34+.12*jj)*.55); F=lerp(F,C(66,30,20),np.clip(1-np.minimum(frac,1-frac)/.07,0,1)*.85); F=lerp(F,C(66,30,20),(np.abs(k-.5-.3*(hsh-.5))<.035)*.6)
            rim=(top>0)&(top<.075); B=np.where(rim[...,None],np.where((south>-.2)[...,None],lerp(B,C(238,160,106),np.full(B.shape[:2],.65)),B),B)
            c=np.where((dist<=0)[...,None],A,np.where(face[...,None],F,B)); line=np.minimum(np.abs(dist),np.abs(top)); c=lerp(c,C(54,24,17),np.clip(1.5-line/.018,0,1)*(np.abs(q-.5)<.499)*.92)
            out(c,f'{outdir}/edge{m:02d}_{i+1:02d}.png')
    return {k:tuple(int(q) for q in v) for k,v in col.items()}
def theater_ini():
    t='[General]\nClearTile=1\n\n'; sets=[('Sand','sand',64,'no','yes'),('Rock','rock',64,'yes','no')]+[(f'Edge {m}',f'edge{m:02d}_',64,'no','yes') for m in range(1,15)]
    for i,(n,f,c,mo,ti) in enumerate(sets): t+=f'[TileSet{i:04d}]\nSetName={n}\nFileName={f}\nPictureFileName={f}\nTilesInSet={c}\nMorphable={mo}\nAllowTiberium={ti}\nShadowCaster=no\n\n'
    return t,sets
