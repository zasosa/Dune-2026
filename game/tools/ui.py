"""Interface art: menu, dialogs, per-house sidebars, cursors, pips and palettes. Everything is painted here."""
import math, os
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter
import formats as F, cursors, strings
HERE=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FONT=os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))),'art','fonts','DejaVuSans-Bold.ttf')
K=4                                                        # supersampling
INK=(30,16,16); GOLD=(226,164,82); EMBER=(255,140,40)
HOUSE={'T':((168,124,86),(52,190,180)),'K':((92,70,68),(226,62,40)),'I':((156,142,146),(170,92,220)),'V':((104,112,108),(110,220,90))}  # metal, accent
SHELL=((104,74,60),(255,140,40))
STRINGS=strings.table()
def mix(a,b,t): return tuple(int(x+(y-x)*t) for x,y in zip(a,b))
def noise(w,h,seed,s=1.0):
    r=np.random.default_rng(seed); n=np.zeros((h,w))
    for o,a in((2,.5),(7,.8),(28,1.0)): 
        g=Image.fromarray(r.normal(size=(h//o+2,w//o+2)).astype(np.float32)).resize((w,h),Image.BICUBIC); n+=np.asarray(g)*a
    return n/n.std()*s
def plate(w,h,c,seed=1,grad=.16,amt=5):
    """Worn painted metal, lighter at the top."""
    n=noise(w*K,h*K,seed,amt); y=np.linspace(1+grad,1-grad,h*K)[:,None]; a=np.clip(np.array(c)[None,None]*y[...,None]+n[...,None],0,255).astype(np.uint8)
    return Image.fromarray(a).convert('RGBA')
def bevel(d,b,c,t=1,down=False,ink=1):
    x0,y0,x1,y1=[v*K for v in b]; hi,lo=mix(c,(255,240,210),.45),mix(c,INK,.6); hi,lo=(lo,hi) if down else (hi,lo); t=int(t*K); i=int(ink*K)
    d.rectangle((x0,y0,x1-1,y1-1),outline=INK,width=i); x0+=i;y0+=i;x1-=i;y1-=i
    d.polygon([(x0,y0),(x1,y0),(x1-t,y0+t),(x0+t,y0+t),(x0+t,y1-t),(x0,y1)],fill=hi); d.polygon([(x1,y1),(x0,y1),(x0+t,y1-t),(x1-t,y1-t),(x1-t,y0+t),(x1,y0)],fill=lo)
def rivet(d,x,y,c,r=1.6): d.ellipse([(x-r)*K,(y-r)*K,(x+r)*K,(y+r)*K],fill=mix(c,(255,240,210),.35),outline=INK,width=K//2+1); 
def inset(im,b,c=(20,14,16),glow=None,seed=3):
    x0,y0,x1,y1=b; p=plate(x1-x0,y1-y0,c,seed,.1,2); im.paste(p,(x0*K,y0*K)); d=ImageDraw.Draw(im); d.rectangle((x0*K,y0*K,x1*K-1,y1*K-1),outline=INK,width=K)
    if glow: d.rectangle((x0*K+K,y0*K+K,x1*K-1-K,y1*K-1-K),outline=mix(glow,INK,.45),width=max(1,K//2))
def done(im,w,h): return im.resize((w,h),Image.LANCZOS)
def panel(w,h,c,seed=1,box=None):
    im=plate(w,h,c,seed); bevel(ImageDraw.Draw(im),box or (0,0,w,h),c); return im
def button(w,h,c,acc,state=0,seed=5):
    """state 0 idle, 1 lit, 2 pressed, 3 disabled"""
    b={0:c,1:mix(c,acc,.38),2:mix(c,INK,.35),3:mix(c,(90,84,84),.6)}[state]; im=plate(w,h,b,seed,.22,4); d=ImageDraw.Draw(im); bevel(d,(0,0,w,h),b,1.2,state==2)
    d.line((4*K,(h-3.2)*K,(w-4)*K,(h-3.2)*K),fill=mix(acc,INK,{0:.35,1:0,2:.2,3:.8}[state]),width=K); return im
# ---------------------------------------------------------------- pictures
def scene(w,h,seed=4,title=True):
    """Sunset over dunes and mesas, flat paint with ink outlines."""
    S=2; W,H=w*S,h*S; y=np.linspace(0,1,H)[:,None,None]; stops=[(0,(58,26,40)),(.3,(150,52,44)),(.52,(232,122,56)),(.66,(255,196,110)),(1,(255,214,140))]
    a=np.zeros((H,1,3)); 
    for (p,c),(q,e) in zip(stops,stops[1:]): m=((y>=p)&(y<=q))[:,0,0]; t=((y[m]-p)/(q-p)); a[m]=np.array(c)*(1-t)+np.array(e)*t
    im=Image.fromarray(np.repeat(a,W,1).astype(np.uint8)); d=ImageDraw.Draw(im,'RGBA'); cx,cy,r=W*.36,H*.50,H*.17
    for i in range(24):
        t=i*math.pi/12+.05; d.polygon([(cx,cy),(cx+W*1.2*math.cos(t-.035),cy+W*1.2*math.sin(t-.035)),(cx+W*1.2*math.cos(t+.035),cy+W*1.2*math.sin(t+.035))],fill=(255,210,130,22))
    for k,al in((1.5,30),(1.22,50)): d.ellipse((cx-r*k,cy-r*k,cx+r*k,cy+r*k),fill=(255,226,150,al))
    d.ellipse((cx-r,cy-r,cx+r,cy+r),fill=(255,240,190,255),outline=(120,46,30,255),width=S*2)
    rng=np.random.default_rng(seed)
    def mesa(x0,ww,top,base,c):
        n=int(9+ww/W*20); xs=np.linspace(0,1,n); up=[(x0+ww*(.06+.88*x),top+rng.uniform(-1,1)*H*.008-(H*.018 if .3<x<.7 else 0)) for x in xs]; pts=[(x0-ww*.06,base)]+up+[(x0+ww*1.06,base)]
        d.polygon(pts,fill=c+(255,)); 
        for j in range(1,n-1):
            x,yy=up[j]; e=x+(x-x0-ww/2)*.14; d.polygon([(x,yy),(x+ww/n*.5,yy+H*.004),(e+ww/n*.35,base),(e,base)],fill=mix(c,INK,.32)+(255,))
        for f in(.32,.6): d.line([(x0-ww*.03*f,top+(base-top)*f),(x0+ww*(1+.03*f),top+(base-top)*f)],fill=mix(c,(255,200,130),.35)+(170,),width=S*2)
        d.line(pts,fill=INK+(255,),width=S*2,joint='curve')
    def dune(level,amp,c,ph,ink=2):
        xs=np.arange(0,W+S*8,S*8); ys=level*H+amp*H*(np.sin(xs/W*5.1+ph)+.45*np.sin(xs/W*11.7+ph*2.3)); p=list(zip(xs,ys)); d.polygon(p+[(W,H),(0,H)],fill=c+(255,)); 
        lee=[(x,yy+amp*H*(.5+.5*math.sin(x/W*9+ph))*1.7) for x,yy in p]; d.polygon(p+lee[::-1],fill=mix(c,(255,226,170),.38)+(255,)); d.line(p,fill=INK+(255,),width=S*ink,joint='curve')
    mesa(W*.66,W*.30,H*.43,H*.70,(176,74,50)); mesa(W*-.06,W*.20,H*.50,H*.70,(168,68,48)); dune(.655,.012,(222,140,78),.6,1); mesa(W*.50,W*.13,H*.56,H*.72,(150,54,42)); dune(.72,.018,(206,120,68),2.1); dune(.81,.024,(184,98,58),4.0); 
    im=im.convert('RGBA')
    for f,x,y,s in(('kyard',.70,.735,.9),('kgun',.60,.80,.95),('kref',.86,.80,1.0)):      # the player's own buildings on the ridge
        p=os.path.join(HERE,'art','sprites',f+'.png')
        if os.path.exists(p):
            b=Image.open(p); b.seek(0); b=b.convert('RGBA'); q=min(H/1200,W/1750)*s*1.25; b=b.resize((int(b.width*q),int(b.height*q)),Image.LANCZOS); im.alpha_composite(b,(max(0,min(W-b.width,int(W*x-b.width/2))),max(0,min(H-b.height,int(H*y-b.height*.62)))))
    d=ImageDraw.Draw(im,'RGBA'); dune(.90,.02,(140,66,46),5.3); dune(.965,.014,(94,42,38),1.2)
    if title: logo(im,W*.05,H*.075,H*.135)
    g=noise(W//2,H//2,9,4); g=np.asarray(Image.fromarray(g.astype(np.float32)).resize((W,H))); a=np.clip(np.asarray(im.convert('RGB')).astype(float)+g[...,None],0,255).astype(np.uint8)
    return Image.fromarray(a).resize((w,h),Image.LANCZOS)
def logo(im,x,y,size):
    f=ImageFont.truetype(FONT,int(size)); sp=size*.10; d=ImageDraw.Draw(im); cur=x; m=Image.new('L',im.size); dm=ImageDraw.Draw(m)
    for ch in 'SUNRIFT': dm.text((cur,y),ch,font=f,fill=255); cur+=d.textlength(ch,font=f)+sp
    o=m.filter(ImageFilter.MaxFilter(int(size*.05)//2*2+3)); sh=Image.new('RGBA',im.size,INK+(255,)); im.paste(sh,(0,int(size*.04)),o); im.paste(sh,(0,0),o)
    H=im.height; t=np.clip((np.arange(H)-y-size*.15)/(size*.95),0,1)[:,None]; g=np.where(t<.5,np.array([[255,244,200]])*(1-t*2)+np.array([[255,186,84]])*t*2,np.array([[226,96,36]])*(2-t*2)+np.array([[255,150,60]])*(t*2-1))
    im.paste(Image.fromarray(np.repeat(g[:,None].astype(np.uint8),im.width,1)).convert('RGBA'),(0,0),m)
# ---------------------------------------------------------------- palettes
def quant(groups,reserve=()):
    """One palette for many pictures. groups {name:([RGBA images],dither)} -> palette, {name:[index arrays]}"""
    px=[]
    for ims,_ in groups.values():
        for im in ims: a=np.asarray(im.convert('RGBA')); p=a[a[...,3]>=128][:,:3]; px.append(p[np.linspace(0,len(p)-1,min(len(p),6000)).astype(int)] if len(p) else p)
    p=np.concatenate(px); n=255-len(reserve); q=Image.fromarray(p[None].astype(np.uint8)).quantize(n,Image.MEDIANCUT); c=np.array(q.getpalette()[:n*3]).reshape(-1,3); c=np.concatenate([c,np.zeros((n-len(c),3),int)]) if len(c)<n else c
    c=(c>>2)<<2; pi=Image.new('P',(1,1)); pi.putpalette(c.astype(np.uint8).tobytes()); out={}
    for k,(ims,di) in groups.items():
        out[k]=[]
        for im in ims:
            im=im.convert('RGBA'); i=np.asarray(im.convert('RGB').quantize(palette=pi,dither=Image.FLOYDSTEINBERG if di else Image.NONE)).astype(np.uint8); i=np.minimum(i,n-1)+1; out[k].append(np.where(np.asarray(im)[...,3]>=128,i,0).astype(np.uint8))
    return [(0,0,0)]+[tuple(int(v) for v in x) for x in c]+list(reserve),out
def pcx(im):
    """24-bit PCX; magenta marks holes."""
    im=im.convert('RGBA'); a=np.asarray(im).copy(); a[a[...,3]<128]=(255,0,255,255); a=a[...,:3]; h,w=a.shape[:2]; bpl=w+(w&1); o=bytearray(b'\x0a\x05\x01\x08'+bytes(124)); o[4:12]=np.array([0,0,w-1,h-1],'<u2').tobytes(); o[12:16]=np.array([72,72],'<u2').tobytes(); o[65]=3; o[66:68]=np.array([bpl],'<u2').tobytes(); o[68:70]=b'\x01\x00'
    for y in range(h):
        for c in range(3):
            r=bytes(a[y,:,c])+b'\0'*(bpl-w); i=0
            while i<bpl:
                j=i
                while j<bpl and r[j]==r[i] and j-i<63: j+=1
                if j-i>1 or r[i]>=0xC0: o.append(0xC0|(j-i))
                o.append(r[i]); i=j
    return bytes(o)
# ---------------------------------------------------------------- glyphs, drawn on a 24x24 field
def glyph(d,kind,ox,oy,s,c):
    P=lambda *p: [((ox+x*s)*K,(oy+y*s)*K) for x,y in p]; I=INK; w=max(1,int(K*s*.9)); pol=lambda *p: (d.polygon(P(*p),fill=c),d.line(P(*p,p[0]),fill=I,width=w,joint='curve'))
    if kind=='build': pol((3,21),(3,12),(8,12),(8,6),(16,3),(16,12),(21,12),(21,21)); d.rectangle(P((10,15),(14,21)),fill=I)
    if kind=='guard': pol((12,2),(21,6),(20,14),(12,22),(4,14),(3,6)); d.line(P((12,6),(12,18)),fill=I,width=w*2); d.line(P((7,11),(17,11)),fill=I,width=w*2)
    if kind=='foot': pol((8,3),(16,3),(17,9),(7,9)); pol((5,11),(19,11),(18,22),(6,22)); d.rectangle(P((9,5.5),(15,7)),fill=I)
    if kind=='tank': pol((2,14),(5,11),(20,11),(22,14),(20,20),(4,20)); pol((8,11),(9,6),(16,6),(17,11)); d.line(P((16,8),(23,6)),fill=I,width=w*3); d.line(P((5,16),(19,16)),fill=I,width=w)
    if kind=='wrench': pol((4,18),(13,9),(12,5),(16,2),(17,6),(20,7),(22,4),(22,9),(18,12),(15,11),(6,21)); 
    if kind=='sell': d.ellipse(P((3,3),(21,21)),fill=c,outline=I,width=w); d.line(P((15,8),(9,8),(9,12),(15,12),(15,16),(9,16)),fill=I,width=w*2); d.line(P((12,5),(12,19)),fill=I,width=w)
    if kind=='up': pol((12,4),(21,17),(3,17))
    if kind=='dn': pol((12,20),(21,7),(3,7))
    if kind=='menu': [d.rectangle(P((4,4+i*6),(20,7+i*6)),fill=c,outline=I,width=max(1,w//2)) for i in range(3)]
    if kind=='flag': pol((5,3),(20,7),(5,12)); d.line(P((5,3),(5,22)),fill=I,width=w*2)
# ---------------------------------------------------------------- the match sidebar, one per house
def sidebar(h):
    c,acc=HOUSE[h]; dk=mix(c,INK,.45); g={}; rd={}
    im=panel(168,16,c,2); inset(im,(26,2,142,14),glow=acc); g['credits']=[done(im,168,16)]
    im=panel(168,32,c,3); d=ImageDraw.Draw(im); [rivet(d,x,16,c) for x in(5,163)]; g['top']=[done(im,168,32)]
    for n,k in(('diplobtn','flag'),('optbtn','menu')):
        v=[]
        for st in(0,2): b=button(72,24,c,acc,st); glyph(ImageDraw.Draw(b),k,27,3,.75,mix(acc,(255,250,230),.35)); v.append(done(b,72,24))
        g[n]=v
    rad=[]                                                  # frame 0 closed, 32 open: two shutters over the scope
    for f in range(33):
        im=panel(168,110,c,4); inset(im,(14,0,158,110),(16,20,22) if f else (24,20,20),acc); t=f/32; hh=int(54*(1-t)); d=ImageDraw.Draw(im)
        if hh>1:
            for y0,y1 in((1,1+hh),(109-hh,109)): q=plate(140,54,dk,8,.12).crop((0,0,140*K,(y1-y0)*K)); im.paste(q,(16*K,y0*K)); d.rectangle((16*K,y0*K,156*K,y1*K),outline=INK,width=K)
            if f==0: d.ellipse((66*K,35*K,106*K,75*K),fill=mix(dk,INK,.3),outline=INK,width=K); d.ellipse((72*K,41*K,100*K,69*K),fill=mix(acc,INK,.35),outline=INK,width=K); d.line((76*K,65*K,96*K,45*K),fill=INK,width=3*K)
        [rivet(d,x,y,c) for x in(7,163) for y in(8,55,102)]; rad.append(done(im,168,110))
    g['radar']=rad
    im=panel(168,69,c,5); inset(im,(18,6,150,40),dk); inset(im,(22,38,146,68),mix(dk,INK,.4)); d=ImageDraw.Draw(im); [rivet(d,x,y,c) for x in(8,160) for y in(9,60)]; g['side1']=[done(im,168,69)]
    for n,k in(('repair','wrench'),('sell','sell')):
        v=[]
        for st in(0,1,3,1,2): b=button(64,30,c,acc,st); glyph(ImageDraw.Draw(b),k,20,3,.95,(236,210,160) if st!=3 else (120,112,108)); v.append(done(b,64,30))
        g[n]=v
    for i,k in enumerate(('build','guard','foot','tank')):
        v=[]
        for st in(0,1,3,1,1): b=button(28,27,mix(c,acc,.25) if st==1 else c,acc,st); glyph(ImageDraw.Draw(b),k,3.5,2.5,.86,(250,226,176) if st==1 else (206,176,136) if st==0 else (104,96,94)); v.append(done(b,28,27))
        g[f'tab0{i}']=v
    def row(empty,hh=50):
        im=plate(168,hh,c,6,0); d=ImageDraw.Draw(im); d.rectangle((0,0,K-1,hh*K),fill=INK); d.rectangle((167*K,0,168*K,hh*K),fill=INK)
        inset(im,(4,0,18,hh),(14,12,14)); 
        for x in(21,84): inset(im,(x,0,x+62,hh),mix(dk,INK,.55),None,7); (not empty) and None
        rivet(d,157,hh/2,c); return done(im,168,hh)
    g['side2']=[row(False)]; g['side2b']=[row(True)]
    im=panel(168,33,c,9); inset(im,(36,5,132,29),dk); d=ImageDraw.Draw(im); [rivet(d,x,16,c) for x in(10,158)]; g['side3']=[done(im,168,33)]
    im=plate(168,56,c,10,.05); bevel(ImageDraw.Draw(im),(0,0,168,56),c); inset(im,(30,14,138,42),dk,acc); g['addon']=[done(im,168,56)]
    for n,k in(('r-dn','dn'),('r-up','up')):
        v=[]
        for st in(0,2,3): b=button(44,20,c,acc,st); glyph(ImageDraw.Draw(b),k,14,2,.65,(240,214,166) if st!=3 else (112,104,102)); v.append(done(b,44,20))
        g[n]=v
    g['powerp']=[Image.new('RGBA',(12,3),x+(255,)) for x in((26,22,24),(96,214,84),(240,196,60),(226,60,40),(255,240,200))]
    for f in g['powerp']: ImageDraw.Draw(f).line((0,2,11,2),fill=(14,10,12,255))
    v=[]                                                    # the build clock: the covered part of the picture
    for f in range(55):
        im=Image.new('RGBA',(60,48)); 
        if f<54: ImageDraw.Draw(im).pieslice((-30,-36,90,84),-90+360*f/54,270,fill=(12,10,12,255))
        v.append(im)
    g['gclock2']=v; g['darken']=[Image.new('RGBA',(60,48),(12,10,12,255))]
    b=panel(48,32,c,11); g['bttnbkgd']=[done(b,48,32)]; g['lspacer']=[done(panel(12,32,c,12),12,32)]; g['lendcap']=[done(panel(20,32,c,13),20,32)]; g['rendcap']=[done(panel(20,32,c,14),20,32)]
    p,o=quant({k:(v,False) for k,v in g.items()}); f={k+'.shp':F.shp(v,v[0].shape[1],v[0].shape[0]) for k,v in o.items()}; f['radary.shp']=f['radar.shp']; P=F.pal(p); f['sidebar.pal']=P; f['radaryuri.pal']=P; return f
# ---------------------------------------------------------------- the front end
def dim(im,a): im=im.convert('RGBA'); im.alpha_composite(Image.new('RGBA',im.size,(26,14,18,a))); return im
def shell():
    c,acc=SHELL; dk=mix(c,INK,.45); g={}
    big=scene(1600,1200); cut=lambda w,h: big.resize((round(w),round(h)),Image.LANCZOS)
    g['mnscrnl']=([dim(scene(632,568,4,False),105)],True); g['mnscrns']=([dim(scene(472,448,4,False),105)],True)
    tp=[]
    for lit in(0,1):
        im=panel(168,199,c,21); inset(im,(24,5,144,28),(20,14,16),acc); inset(im,(14,38,154,186),(18,16,20),acc if lit else mix(acc,INK,.4)); d=ImageDraw.Draw(im); [rivet(d,x,y,c) for x in(8,160) for y in(9,33,191)]
        cx,cy=84*K,108*K                                    # a sun over dunes in the scope
        for r,q in((34,.75),(26,.55),(18,.1)): d.ellipse((cx-r*K,cy-r*K,cx+r*K,cy+r*K),fill=mix((255,190,90),INK,q))
        d.polygon([(16*K,150*K),(50*K,142*K),(90*K,154*K),(152*K,140*K),(152*K,184*K),(16*K,184*K)],fill=mix((170,80,46),INK,.25),outline=INK,width=K); tp.append(done(im,168,199))
    g['sdtp']=(tp,False); g['sdwrntmp']=([tp[0]]*6,False); g['sdwrnanm']=([Image.new('RGBA',(8,8),(20,14,16,255))]*2,False)
    def tile(): im=plate(168,42,c,22,.02); d=ImageDraw.Draw(im); d.rectangle((0,0,K,42*K),fill=INK); d.rectangle((167*K,0,168*K,42*K),fill=INK); inset(im,(9,1,162,41),mix(dk,INK,.3)); rivet(d,5,21,c); return done(im,168,42)
    g['sdbtnbkgd']=([tile()],False); im=panel(168,40,c,23); inset(im,(4,2,164,18),(20,14,16),mix(acc,INK,.4)); g['sdbtm']=([done(im,168,40)],False)
    for n,w in(('lwscrnl',632),('lwscrns',472)): im=panel(w,32,c,24); inset(im,(8,6,w-8,26),(22,16,18),mix(acc,INK,.3)); g[n]=([done(im,w,32)],False)
    base=tile().crop((12,0,168,42))
    def btn(st,x=0,wave=1.0):
        im=base.copy(); 
        if wave>0: b=done(button(146,36,c,acc,st),146,36); im.alpha_composite(b.crop((0,0,max(1,int(146*wave)),36)),(int(2+146*(1-wave)),3))
        return im
    fr=[btn(0,0,0),btn(0,0,0),btn(0),btn(1),btn(2)]+[btn(0,0,(i+1)/6) for i in range(6)]+[btn(0,0,(i+1)/6) for i in range(6)]; g['sdbtnanm']=(fr,False)
    mp=[]
    for s in(0,1,2,0,0,0,0): im=button(156,42,c,acc,0); inset(im,(4,4,152,38),(20,14,16),acc if s==1 else mix(acc,INK,.4)); mp.append(done(im,156,42))
    g['sdmpbtn']=(mp,False)
    im=Image.new('RGBA',(24*K,24*K)); d=ImageDraw.Draw(im); d.ellipse((2*K,2*K,22*K,22*K),fill=acc,outline=INK,width=2*K); d.ellipse((8*K,8*K,16*K,16*K),fill=(255,240,200),outline=INK,width=K); g['startbut']=([done(im,24,24)],False)
    for n in 'nasy': im=plate(500,360,mix(c,INK,.35),25,.1,4); bevel(ImageDraw.Draw(im),(0,0,500,360),c,2,False,2); g['pudlgbg'+n]=([done(im,500,360)],False)
    g['mnbttn']=([done(button(140,28,c,acc,s),140,28) for s in(0,1,2)],False)
    for n,(w,h) in dict(bkgdlg=(632,568),bkgdmd=(472,568),bkgdsm=(472,448)).items(): im=plate(w,h,mix(c,INK,.4),26,.1,4); bevel(ImageDraw.Draw(im),(0,0,w,h),c,2,False,2); g[n]=([done(im,w,h)],False); g[n+'y']=g[n]
    im=panel(154,14,c,27); inset(im,(2,2,152,12),(20,14,16)); g['progbar2']=([done(im,154,14)],False)
    p,o=quant(g); files={k+'.shp':F.shp(v,v[0].shape[1],v[0].shape[0]) for k,v in o.items()}; files['sdbtnanm.shp']=F.shp(o['sdbtnanm'],156,42)
    for n in 'shell shell2 sdbtnanm mainbttn dialog dialogn dialogy uibkgd uibkgdy mnscrnlcoopgamesetup mnscrnlcustomizebattle palette'.split(): files[n+'.pal']=F.pal(p)
    pg=scene(632,568,4,False).convert('RGBA'); pg.alpha_composite(Image.new('RGBA',pg.size,(26,14,18,190))); d=ImageDraw.Draw(pg); d.rectangle((5,5,626,562),outline=(120,78,52)); p2,o2=quant({'p':([pg],True)})   # the setup pages: the same view at night, so lists read well
    for n in('mnscrnlcoopgamesetup','mnscrnlcustomizebattle'): files[n+'.shp']=F.shp(o2['p'],632,568); files[n+'.pal']=F.pal(p2)
    # small parts of the setup page
    def piece(w,h,f): im=Image.new('RGBA',(w*K,h*K)); f(im,ImageDraw.Draw(im)); return done(im,w,h)
    for s,st in(('bue',0),('bde',2)):
        b=done(button(120,30,c,acc,st),120,30); files[s+'_li30.pcx']=pcx(b.crop((0,0,10,30))); files[s+'_mi30.pcx']=pcx(b.crop((20,0,60,30))); files[s+'_ri30.pcx']=pcx(b.crop((110,0,120,30)))
    def box(on):
        def f(im,d): im.paste(done(button(18,18,(40,30,32),acc,0),18*K,18*K),(0,0)); d.rectangle((0,0,18*K-1,18*K-1),outline=mix(c,(255,230,190),.4),width=K); on and d.line([(4*K,9*K),(8*K,13*K),(14*K,4*K)],fill=acc,width=3*K)
        return pcx(piece(18,18,f))
    files['cue_i.pcx']=box(0); files['cce_i.pcx']=files['cce_il.pcx']=files['cce_ir.pcx']=box(1)
    files['trakgrip.pcx']=pcx(done(button(12,20,mix(c,acc,.3),acc,1),12,20))
    t=done(button(60,20,(34,26,28),acc,2),60,20); files['trofl.pcx']=pcx(t.crop((0,0,6,20))); files['trofm.pcx']=pcx(t.crop((10,0,30,20))); files['trofr.pcx']=pcx(t.crop((54,0,60,20)))
    for n,k,st in(('dnarrowr','dn',0),('dnarrowp','dn',2),('gdnarrowr','dn',3),('gdnarrowp','dn',3),('uparrowr','up',0),('uparrowp','up',2)):
        b=button(18,20,c,acc,st); glyph(ImageDraw.Draw(b),k,3,4,.5,(240,214,166) if st!=3 else (120,110,108)); files[n+'.pcx']=pcx(done(b,18,20))
    b=done(button(18,40,mix(c,acc,.2),acc,0),18,40); files['sbgript.pcx']=pcx(b.crop((0,0,18,5))); files['sbgripm.pcx']=pcx(b.crop((0,12,18,20))); files['sbgripb.pcx']=pcx(b.crop((0,35,18,40)))
    return files,big
def flag(h):
    c,acc=HOUSE[h]; im=Image.new('RGBA',(40*K,24*K)); d=ImageDraw.Draw(im); d.rectangle((0,0,40*K,24*K),fill=mix(acc,INK,.25)); P=lambda *p:[(x*K,y*K) for x,y in p]; w=(246,232,206)
    if h=='T': d.pieslice((10*K,6*K,30*K,26*K),180,360,fill=w); [d.polygon(P((20+9*math.cos(a)-1,16+9*math.sin(a)),(20+15*math.cos(a),16+15*math.sin(a)),(20+9*math.cos(a)+1,16+9*math.sin(a)+1)),fill=w) for a in [math.pi*(1+i/6) for i in range(7)]]
    if h=='K': d.polygon(P((20,3),(27,12),(20,21),(13,12)),fill=w); d.polygon(P((20,8),(23,12),(20,16),(17,12)),fill=mix(acc,INK,.5)); d.rectangle(P((4,10),(12,14)),fill=w); d.rectangle(P((28,10),(36,14)),fill=w)
    if h=='I': d.ellipse(P((12,4),(28,20)),outline=w,width=2*K); d.ellipse(P((17,9),(23,15)),fill=w); d.line(P((20,1),(20,23)),fill=w,width=K)
    if h=='V': d.polygon(P((8,20),(16,5),(20,12),(24,5),(32,20),(24,16),(20,20),(16,16)),fill=w)
    d.rectangle((0,0,40*K-1,24*K-1),outline=INK,width=K); return done(im,40,24)
def loading(h,big):
    """The loading picture: the scene with the house banner."""
    im=big.resize((800,600)).convert('RGBA'); c,acc=HOUSE[h]; im.alpha_composite(Image.new('RGBA',(800,600),(30,14,18,70))); d=ImageDraw.Draw(im); b=flag(h).resize((160,96),Image.LANCZOS); im.alpha_composite(b,(600,60)); return im
def build(w,out):
    ramp=[(i,i,i) for i in range(256)]; ramp[1]=(190,140,84); ramp[2]=(125,90,64); ramp[3]=(150,110,70)
    for n in 'isodes unitdes desert anim palette temperat isotem unittem unitsno isosno snow cameo mousepal grfxtxt mainmenu glsmd observer yrii'.split(): w(n+'.pal',F.pal(ramp))
    files,big=shell()
    for n,b in files.items(): w(n,b)
    for i,h in enumerate('TKIV'):
        s=sidebar(h); w(f'sidec0{i+1}.mix',F.mix(s)); w(f'sidec0{i+1}md.mix',F.mix(s)); w(f'flag{h.lower()}.pcx',pcx(flag(h)))
        if i==0: w('darken.shp',s['darken.shp'])   # the palettes stay inside each house's archive, a loose one would win over all four
        p,o=quant({'l':([loading(h,big)],True)}); w(f'load{h.lower()}.shp',F.shp(o['l'],800,600)); w(f'load{h.lower()}.pal',F.pal(p)); q=('ustates U usai','korea K japi','france F frai','germany G geri')[i].split(); w(f'ls800{q[0]}.shp',F.shp(o['l'],800,600)); w(f'mpls{q[1].lower()}.pal',F.pal(p)); w(q[2]+'.pcx',pcx(flag(h)))
    bar=np.zeros((12,150),np.uint8); bar[1:-1,1:-1]=np.linspace(18,29,10).astype(np.uint8)[:,None]; bar[0]=bar[-1]=31; bar[:,0]=bar[:,-1]=31; w('progbarm.shp',F.shp([bar],150,12))
    F.apng(cursors.frames(),os.path.join(out,'mouse.png'))
    os.makedirs(os.path.join(out,'widescreen'),exist_ok=True); scene(1920,1200).save(os.path.join(out,'widescreen','MenuBackground.png')); scene(1920,1200).save(os.path.join(out,'widescreen','MenuBackground-MainMenu.png'))
if __name__=='__main__':
    scene(1280,800).save(os.sys.argv[2] if len(os.sys.argv)>2 else 'scene.png')
