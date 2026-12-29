"""Original skirmish maps, laid out from a seed."""
import math, random, struct
import numpy as np
from scipy.ndimage import gaussian_filter
from formats import lzo,lcw
def inside(n,x,y,m=0): return n+m<x+y<=3*n-m and abs(x-y)<n-m
def picture(n,rock,used,terr,starts):
    """The small map picture of the setup pages: three bytes a pixel, the visible part of the map only."""
    W,H=(n-4)*4,(n-8)*2; o=np.zeros((H,W,3),np.uint8)
    for j in range(H):
        for i in range(W):
            u=(i+.5)/2+4-n; v=(j+.5)+8+n; x,y=int((u+v)/2+.5),int((v-u)/2+.5)
            if not inside(n,x,y): continue
            up=rock[y-1,x-1]; c=(196,98,56) if rock[y,x] else (150,74,44) if up else (222,176,112)
            o[j,i]=(238,112,30) if (x,y) in used else (112,54,38) if (x,y) in terr else c
    return W,H,o
def make(name,n,starts,seed,ember=1.0,author='Sunrift'):
    rng=random.Random(seed); S=2*n+2; r=np.random.default_rng(seed); h=gaussian_filter(r.normal(size=(S,S)),3.2); h/=h.std()
    st=[]
    for i in range(starts):
        a=2*math.pi*(i+.5)/starts if starts>2 else math.pi*i+.0
        u=round(.62*n*math.cos(a)); v=2*n+round(.62*n*math.sin(a)); st.append(((u+v)//2,(v-u)//2))
    yy,xx=np.mgrid[0:S,0:S]; f=h-1.05                      # scattered outcrops
    for x,y in st: d=np.hypot(xx-x,yy-y); f=np.maximum(f,(10.5+h*1.2-d)*.6); 
    c=np.hypot(xx-n,yy-n); f=np.where((c>5)&(c<n*.30)&(h>.15),np.maximum(f,.2),f)
    near=[]                                                 # every base gets its own field, kept clear of rock
    for x,y in st:
        dx,dy=n-x,n-y; a=math.atan2(dy,dx)+.55; near.append((x+16.5*math.cos(a),y+16.5*math.sin(a),5.4*ember))
    for x,y,q in near: d=np.hypot(xx-x,yy-y); f=np.where(d<q+1.2,-1,f)
    rock=f>0
    # drop one-cell rock specks
    k=sum(np.roll(rock,(i,j),(0,1)).astype(int) for i in(-1,0,1) for j in(-1,0,1)); rock=rock&(k>=5)
    cells=b''; edge=np.zeros((S,S),bool); full=np.zeros((S,S),bool)
    for y in range(1,S-1):
        for x in range(1,S-1):
            if not inside(n,x,y): continue
            m=(1 if rock[y,x] else 0)|(2 if rock[y,x+1] else 0)|(4 if rock[y+1,x+1] else 0)|(8 if rock[y+1,x] else 0)
            if m==0: t=(y%8)*8+x%8
            elif m==15: t=64+(y%8)*8+x%8; full[y,x]=1
            else: t=128+(m-1)*64+(y%8)*8+x%8; edge[y,x]=1
            cells+=struct.pack('<hHiBBB',x,y,t,0,0,0)
    ov=bytearray(b'\xff'*512*512); od=bytearray(512*512); fields=list(near)
    for x,y in st:                                          # a near field on the open side and a richer one further out
        dx,dy=n-x,n-y; L=math.hypot(dx,dy)
        for dist,rad,side in((24,6.5,-.5),):
            a=math.atan2(dy,dx)+side; fields.append((x+dist*math.cos(a),y+dist*math.sin(a),rad*ember))
    fields.append((n,n,5*ember)); used=set()
    for fx,fy,rad in fields:
        for y in range(int(fy-rad-2),int(fy+rad+3)):
            for x in range(int(fx-rad-2),int(fx+rad+3)):
                if not inside(n,x,y,3): continue
                d=math.hypot(x-fx,y-fy)+max(-1.5,min(1.5,h[y,x]))*1.1
                if d<rad and not full[y,x] and not edge[y,x]:
                    ov[y*512+x]=102+(x*y)%12; od[y*512+x]=max(2,min(11,round(11*(1-d/rad)+3))); used.add((x,y))
    terr={}
    for y in range(2,S-2):
        for x in range(2,S-2):
            if inside(n,x,y,2) and h[y,x]>1.5 and full[y,x] and min(math.hypot(x-a,y-b) for a,b in st)>13 and rng.random()<.35: terr[(x,y)]=f'SPIRE{rng.randint(1,3):02d}'
    t=f'[Basic]\nName={name}\nAuthor={author}\nNewINIFormat=4\nMultiplayerOnly=1\nOfficial=no\nGameMode=standard\nMinPlayer=2\nMaxPlayer={starts}\n\n'
    t+=f'[Map]\nTheater=DESERT\nSize=0,0,{n},{n}\nLocalSize=2,4,{n-4},{n-8}\n\n[Lighting]\nAmbient=1.0\nRed=1.0\nGreen=1.0\nBlue=1.0\nGround=0.0\nLevel=0.0\n\n'
    t+='[Waypoints]\n'+''.join(f'{i}={y*1000+x}\n' for i,(x,y) in enumerate(st))+'\n[Terrain]\n'+''.join(f'{y*1000+x}={v}\n' for (x,y),v in sorted(terr.items()))
    t+='\n[OverlayPack]\n'+lcw(bytes(ov))+'\n[OverlayDataPack]\n'+lcw(bytes(od))+'\n[IsoMapPack5]\n'+lzo(cells); W,H,p=picture(n,rock,used,terr,st); t+=f'\n[Preview]\nSize=0,0,{W},{H}\n\n[PreviewPack]\n'+lzo(p.tobytes())
    return t,dict(rock=rock,starts=st,ember=len(used),cells=len(cells)//11)
ALL=[('redbasin2.map','Red Basin',60,2,7),('twinsinks2.map','Twin Sinks',52,2,21),('fourwinds4.map','Four Winds',76,4,33)]
