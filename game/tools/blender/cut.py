"""Buildings lifted from Andro's faction sheets and set on Andro's concrete slabs, at twice the game's size."""
import numpy as np, os
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter, label
SRC=os.environ.get('SHEETS',os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','..','art','sheets'))
CELL=dict(yard=(0,0),refinery=(1,0),works=(2,0),powerplant=(3,0),gunpost=(0,1),outpost=(1,1),rocketpost=(2,1),barracks=(3,1))
FOOT=dict(yard=(3,3),refinery=(4,3),works=(4,3),powerplant=(2,2),gunpost=(1,1),outpost=(2,2),rocketpost=(1,1),barracks=(3,2))
CAN=dict(yard=(200,190,30),refinery=(240,220,38),works=(240,220,36),powerplant=(140,130,24),gunpost=(76,100,26),outpost=(140,160,44),rocketpost=(76,100,26),barracks=(176,160,30))
FIT=dict(yard=.94,refinery=.88,works=.92,powerplant=.92,gunpost=1.02,outpost=.80,rocketpost=.92,barracks=.92)
FLIP=('refinery','works')   # mirrored, so that ramp and doors face the side where the engine docks and exits
def sheet(h): return Image.open(f'{SRC}/{h}.png').convert('RGBA')
def slab_tile(dark): x,y=(245,475) if dark else (245,98); k=2720/1400; return Image.open(f'{SRC}/slabs.png').convert('RGB').crop([int(v*k) for v in(x+1,y+1,x+107,y+107)])
def slab(w,h,W,H,up,dark):
    """w x h cells of the slab texture projected on the ground; returns RGBA on a W x H canvas."""
    t=np.asarray(slab_tile(dark)).astype(float); y,x=np.mgrid[0:H*2,0:W*2]; X=(x+.5)/2-W/2; Y=(y+.5)/2-H/2-up*2; u=(Y/30+X/60)/2+w/2; v=(Y/30-X/60)/2+h/2
    ins=(u>=0)&(u<w)&(v>=0)&(v<h); U=(u%1)*(t.shape[1]-1); V=(v%1)*(t.shape[0]-1); c=t[V.astype(int),U.astype(int)]
    e=np.minimum(np.minimum(u,w-u),np.minimum(v,h-v)); c[(e<.035)]=np.array([40,26,22]); low=(~ins)&(((u>=0)&(u<w)&(v>=h)&(v<h+.07))|((v>=0)&(v<h)&(u>=w)&(u<w+.07))|((u>=w)&(u<w+.07)&(v>=h)&(v<h+.07))); c[low]=c[low]*0+np.array([50,32,26]); a=(ins|low)*255.
    q=np.dstack([c,a]); q=q.reshape(H,2,W,2,4); al=q[...,3:]; s=(q[...,:3]*al).sum((1,3))/np.maximum(al.sum((1,3)),1); return Image.fromarray(np.dstack([s,al.mean((1,3))[...,0]]).clip(0,255).astype(np.uint8),'RGBA')
def lift(h,n):
    x,y=CELL[n]; a=np.asarray(sheet(h).crop((x*512,y*512,x*512+512,y*512+512))).copy(); a[a[...,3]<110]=0   # drops the soft halo and thin smoke
    lb,k=label(a[...,3]>0); 
    for i in range(1,k+1):
        m=lb==i
        if m.sum()<900: a[m]=0
    im=Image.fromarray(a,'RGBA'); return im.crop(im.getbbox())
def building(h,n):
    (w,d),(cw,ch,up)=FOOT[n],CAN[n]; W,H=cw*2,ch*2; S=slab(w,d,W,H,up,h=='karvoss'); a=lift(h,n); 
    if n in FLIP: a=a.transpose(Image.FLIP_LEFT_RIGHT)
    tw=(w+d)*60*FIT[n]; k=min(tw/a.width,(H-8)/a.height*1.0); a=a.resize((int(a.width*k),int(a.height*k)),Image.LANCZOS)
    bx=W/2+(w-d)*0; by=H/2+up*2+(w+d)*15-(1-FIT[n])*(w+d)*15-4*(w+d)/4; px=int(bx-a.width/2); py=int(by-a.height); sh=Image.new('RGBA',(W,H)); al=np.zeros((H,W)); 
    A=np.asarray(a)[...,3]; hh=min(H-max(py,0),a.height); foot=np.zeros((H,W)); foot[max(py,0):max(py,0)+hh,max(px,0):max(px,0)+a.width]=(A[:hh]>0); s=np.zeros((H,W))
    for i in range(1,26): s=np.maximum(s,np.roll(np.roll(foot,i,1),-i//3,0)*(np.mgrid[0:H,0:W][0]>H/2+up*2-(w+d)*9))   # contact shadow to the right
    s=gaussian_filter(s,1.2)*(np.asarray(S)[...,3]>0); S.alpha_composite(Image.fromarray(np.dstack([np.full((H,W),20),np.full((H,W),10),np.full((H,W),10),s*105]).astype(np.uint8),'RGBA')); S.alpha_composite(a,(max(px,0),max(py,0))); return S
