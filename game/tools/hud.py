"""On-map markers: health bars, cargo pips, placement cells, repair wrench, and the unexplored-ground edges. All painted here."""
import math, struct, numpy as np
from PIL import Image, ImageDraw
import formats as F, cursors
K=4; INK=(22,14,16,255)
G=(112,214,96); Y=(244,200,70); R=(232,70,48); O=(255,146,40); C=(150,120,255); E=(58,44,42)
def cv(w,h): im=Image.new('RGBA',(w*2*K,h*2*K)); return im,ImageDraw.Draw(im),2*K
def out(im,w,h): return np.asarray(im.resize((w*2,h*2),Image.LANCZOS))
def lite(c,k): return tuple(int(v+(255-v)*k) for v in c)
def dark(c,k): return tuple(int(v*(1-k)) for v in c)
def unit(c):
    im,d,s=cv(12,12); d.rectangle((5*s,5*s,7*s-1,8*s-1),fill=c+(255,)); d.rectangle((5*s,5*s,7*s-1,6*s-1),fill=lite(c,.45)+(255,)); return out(im,12,12)
def slab(c):
    im,d,s=cv(12,12); p=lambda *q:[(x*s,y*s) for x,y in q]; d.polygon(p((8,2),(4,4),(4,8),(8,6)),fill=c+(255,)); d.polygon(p((8,2),(4,4),(4,5.2),(8,3.2)),fill=lite(c,.4)+(255,)); d.line(p((8,2),(8,6)),fill=INK,width=s//2); return out(im,12,12)
def box(c):
    im,d,s=cv(12,12); d.rectangle((4*s,4*s,8*s-1,8*s-1),fill=INK); d.rectangle((4.5*s,4.5*s,7.5*s,7.5*s),fill=c+(255,)); return out(im,12,12)
def chev(n):
    im,d,s=cv(12,12)
    for i in range(n): y=(3+i*2.6)*s; d.line([(2.5*s,y+2.5*s),(6*s,y),(9.5*s,y+2.5*s)],fill=INK,width=int(2.4*s),joint='curve'); d.line([(2.5*s,y+2.5*s),(6*s,y),(9.5*s,y+2.5*s)],fill=(255,214,96,255),width=int(1.3*s),joint='curve')
    return out(im,12,12)
def plus():
    im,d,s=cv(12,12)
    for g,c in((1,INK),(0,G+(255,))): d.rectangle(((5-g*.6)*s,(2.5-g*.6)*s,(7+g*.6)*s,(9.5+g*.6)*s),fill=c); d.rectangle(((2.5-g*.6)*s,(5-g*.6)*s,(9.5+g*.6)*s,(7+g*.6)*s),fill=c)
    return out(im,12,12)
def pips():
    f=[box(O)]*22; f[0]=slab(E); f[1]=slab(G); f[2]=slab(Y); f[4]=slab(R); f[13]=plus(); f[14]=chev(1); f[15]=chev(2); f[16]=unit(G); f[17]=unit(Y); f[18]=unit(R); f[19]=chev(3); f[20]=plus(); return f
def pips2():
    f=[box(G)]*16; f[0]=box(E); f[2]=box(O); f[3]=f[4]=box(R); f[5]=box(C); return f
def borders():
    v=[]
    for w in(36,18): im,d,s=cv(36,10); d.rectangle((0,4*s,w*s-1,9*s-1),fill=INK); d.rectangle((s*.5,4.5*s,w*s-1-s*.5,8.5*s-1),fill=(64,46,42,255)); v.append(out(im,36,10))
    return v
def place():
    def cell(c):
        im,d,s=cv(60,30); q=[(30*s,1*s),(58*s,15*s),(30*s,29*s),(2*s,15*s)]; d.polygon(q,fill=c+(110,)); d.line(q+[q[0]],fill=lite(c,.35)+(255,),width=int(1.4*s),joint='curve')
        return out(im,60,30)
    return [cell(G),cell(Y)]+[cell(R)]*22
def badges(k,n): return [np.asarray(Image.fromarray(np.asarray(cursors.badge(k,i/n))).resize((66,52),Image.LANCZOS)) for i in range(n)]
def edges(low):
    """Darkness bytes for one cell, by which of its eight neighbours are still unexplored (127 = clear, 254 = leave as is)."""
    B=[((-1,-1),0x40),((0,-1),0x80),((1,-1),1),((-1,0),0x20),((1,0),2),((-1,1),0x10),((0,1),8),((1,1),4)]
    T=bytes.fromhex(LUT); rows=[4*(i+1) for i in range(15)]+[4*(14-i) for i in range(14)]; out_=[]
    yy,xx=np.mgrid[0:30,0:60]; a=(xx+.5-30)/30; b=(yy+.5)/14.75; u=np.clip((a+b)/2,0,1); v=np.clip((b-a)/2,0,1)
    on=np.zeros((30,60),bool)
    for y,w in enumerate(rows): on[y,30-w//2:30+w//2]=True
    for f in range(48):
        ms=[m for m in range(256) if T[m]==f]; z=np.full((30,60),254,np.uint8)
        if f==15: z[on]=low
        elif ms:
            m=min(ms,key=lambda q:bin(q).count('1')); D=np.full((30,60),9.)
            for (dx,dy),bit in B:
                if m&bit: D=np.minimum(D,np.hypot(np.maximum(0,(1-u) if dx>0 else u) if dx else 0*u,np.maximum(0,(1-v) if dy>0 else v) if dy else 0*v))
            t=np.clip((D-.12)/.78,0,1); t=t*t*(3-2*t); q=low+(127-low)*t; z[on&(t<1)]=np.clip(q,low,126)[on&(t<1)]
        out_.append(z)
    return out_
LUT=''  # filled below
import os; LUT=open(os.path.join(os.path.dirname(os.path.abspath(__file__)),'shroud_edges.txt')).read()
SIZES=dict(pips='12,12',pips2='12,12',pipbrd='36,10',place='60,30',wrench='33,26',poweroff='33,26')
def depth():
    """Building depth shape: walls fall back from the front corner, so that vehicles beside a building are not cut by it."""
    W,H=640,560; x=np.abs(np.arange(W)-W//2+.5)/2; row=(65-np.minimum(x,64)).round().clip(1,65).astype(np.uint8); return np.repeat(row[None],H,0)
def depth_file():
    a=depth(); H,W=a.shape; ax,ay=0xC6,0x1BE   # the engine's anchor in this picture; our front corner column is W/2, 60 rows above the end
    return struct.pack('<HHHH',0,W,H,1)+struct.pack('<HHHHIIII',W//2-ax,H-60-ay,W,H,1,0,0,32)+a.tobytes()
def build(w,o):
    w('buildngz.sha',depth_file())
    for n,f in dict(pips=pips(),pips2=pips2(),pipbrd=borders(),place=place(),wrench=badges('repair',8),poweroff=badges('power',8)).items(): F.apng(f,os.path.join(o,n+'.png'))
    w('shroud.shp',F.shp(edges(2),60,30)); w('fog.shp',F.shp(edges(74),60,30))
