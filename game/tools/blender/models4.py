"""Vehicles rebuilt in 3D from Andro's four faction sheets, so that they can turn."""
from models3 import *
K,T_,I_,V_=[HOUSE==h for h in('karvoss','tiraun','ixemar','veydran')]
def running(g,L,w,x,h=.20,nw=6,tw=.17,r=.066):
    for sx in(-1,1):
        P=[(-L*.40,.012),(L*.34,.012),(L*.47,h*.50),(L*.485,h*.78),(L*.42,h),(-L*.44,h),(-L*.49,h*.72),(-L*.47,h*.42)]; g.tracks(sx*x,P,tw,pitch=.045); g.box((sx*x,-.01,h*.52),(tw*.7,L*.82,h*.72),BLK,bev=0)
        for i in range(nw):
            y=-L*.36+i*L*.68/(nw-1); g.lathe((0,0,0),[(.001,.022),(r*.30,.020),(r*.36,.004),(r*.78,.0),(r*.86,.016),(r,.014),(r,-.03)],COP if I_ else STEEL,16); o=g.o[-1]; o.location=(sx*(x+tw*.50),y,r+.02); o.rotation_euler=(0,sx*pi/2,0)
def hatch(g,x,y,z,r=.05): g.cyl((x,y,z+.010),r,.022,ARM,n=18,bev=.004); g.cyl((x,y,z+.026),r*.62,.014,STEEL,n=14); 
def ant(g,x,y,z,h=.26): g.cyl((x,y,z+.012),.013,.03,IRON,n=8,bev=0); g.tube((x,y,z),(x,y,z+h),.003,IRON,6)
def gun(t,x,y0,y1,z,r=.026,rise=.03,glow=False):
    D=(y1-y0); zz=lambda q:z+rise*q; t.tube((x,y0,zz(0)),(x,y0+D*.36,zz(.36)),r*1.5,ARM if not glow else HOT,14); t.tube((x,y0+D*.30,zz(.30)),(x,y1,zz(1)),r,STEEL,14); t.tube((x,y1-D*.15,zz(.85)),(x,y1,zz(1)),r*1.42,IRON,14); t.tube((x,y1-.004,zz(1)),(x,y1+.004,zz(1)),r*.72,BLK,12)
    if I_ or T_: t.tube((x,y0+D*.05,zz(.05)),(x,y0+D*.20,zz(.2)),r*1.75,COP,14)
def mg(t,x,y,z): t.box((x,y,z+.03),(.05,.07,.05),IRON,bev=.004); [t.tube((x+k*.012,y+.02,z+.045),(x+k*.012,y+.19,z+.05),.008,IRON,8) for k in(-1,1)]; t.cyl((x,y,z),.02,.04,STEEL,n=10)
def hull(g,L,W,z0,z1,x):
    """Long faceted hull: sloped glacis, flat deck, sponsons over the tracks with bolted plates in the house colour."""
    y0,y1=-L*.48,L*.50; g.side([(y0,z0+.03),(y0+.04,z1-.02),(y0+.10,z1),(L*.17,z1),(y1-.02,z0+.075),(y1,z0+.03),(y1-.08,z0-.04),(y0+.06,z0-.03)],0,W*.62,ARM,.010)
    for sx in(-1,1):
        X=sx*x; g.side([(y0-.01,z0+.055),(y0+.03,z1-.035),(L*.20,z1-.03),(y1-.01,z0+.055),(y1,z0+.02),(L*.40,z0-.015),(y0,z0-.015)],X,.195,ARM,.010)
        n=5; span=(L*.72)/n
        for i in range(n):  # skirt plates
            y=-L*.44+span*(i+.5); m=TEAM if i in((1,4) if K else (0,3) if I_ else (3,) if T_ else (0,1,2,3,4)) else ARM; h=.095 if not V_ else .055; g.box((X+sx*.103,y,z0+.028-(.0 if not V_ else .02)),(.020,span*.93,h),m,bev=.006)
        g.box((sx*x*.92,L*.415,z0+.088),(.055,.035,.030),IRON,rot=(-.35,0,0)); g.box((sx*x*.92,L*.425,z0+.091),(.042,.026,.022),LAMP,bev=0,rot=(-.35,0,0)); g.pipe([(sx*x*.55,L*.47,z0+.02),(sx*x*.55,L*.51,z0+.01),(sx*x*.55,L*.49,z0-.02)],.010,IRON)
        g.box((X,-L*.05,z1-.028),(.12,L*.13,.018),STEEL if not I_ else ARM); g.box((X,-L*.26,z1-.026),(.13,L*.15,.022),IRON if K else ARM)
    for k in range(5): g.box((-.10+k*.05,-L*.38,z1+.004),(.022,.12,.010),IRON,bev=0)
    g.prism([(-.10,L*.20),(.10,L*.20),(.14,L*.40),(-.14,L*.40)],0,.012,TEAM,1,.003,(0,0,z1-.034),(-.40,0,0)) if K or V_ else None
    g.box((-.11,L*.24,z1-.020),(.075,.055,.02),IRON,rot=(-.38,0,0)); g.box((.11,L*.24,z1-.020),(.075,.055,.02),IRON,rot=(-.38,0,0))
def turret(t,z,s=1,two=False):
    """Faceted turret: six-sided plan, sloped walls, cheeks in the house colour, two hatches."""
    P=[(-.17,-.22),(.17,-.22),(.22,-.05),(.15,.17),(-.15,.17),(-.22,-.05)]; P=[(x*s,y*s) for x,y in P]; t.cyl((0,-.02,z-.012),.17*s,.03,IRON,n=28); t.prism(P,z,z+.055,ARM,1.10,.008); t.prism([(x*1.10,y*1.10) for x,y in P],z+.055,z+.165*s,ARM if not V_ else ARM,.74,.010)
    H=z+.165*s
    for sx in(-1,1):
        t.prism([(sx*.205*s,-.10*s),(sx*.238*s,-.10*s),(sx*.238*s,.03*s),(sx*.205*s,.05*s)],z+.045,z+.12,TEAM,.92,.006)
        if not T_: t.box((sx*.12*s,.115*s,z+.115),(.10,.012,.07),TEAM if V_ or K else COP,rot=(.55,0,sx*-.28),bev=.004)
    t.box((0,-.25*s,z+.085),(.30*s,.09,.10),ARM,.9); hatch(t,-.075*s,-.04,H,.056*s); hatch(t,.075*s,-.07,H,.046*s); ant(t,.13*s,-.19,H-.02); ant(t,-.02,-.20,H-.02,.34)
    if K: [t.tube((sx*.0+.10*k,-.33,z+.10),(.10*k,-.25,z+.10),.036,HOT,14) for sx,k in((1,-1),(1,1))]; t.tube((-.16,-.315,z+.10),(.16,-.315,z+.10),.040,RUST,14); [t.tube((k*.16,-.315,z+.10),(k*.185,-.315,z+.10),.042,STEEL,14) for k in(-1,1)]
    t.box((0,.155*s,z+.085),(.13 if not two else .22,.09,.085),IRON,.9)
def tank():
    h=G('tank_hull'); t=G('tank_turret'); running(h,1.04,.5,.255); hull(h,1.04,.60,.165,.265,.258); turret(t,.275,1.0); gun(t,0,.17,.66,.352)
    if I_ or T_: mg(t,-.09,.03,.445)
    if T_:   # camouflage net thrown over the turret side
        v=[];f=[]
        for i in range(9):
            for j in range(9): a=i/8;b=j/8; v.append((.06+a*.30,-.26+b*.30,.462-a*a*.24+.012*math.sin(a*19+b*8)+.010*math.sin(b*17)))
        for i in range(8):
            for j in range(8): f.append((i*9+j,i*9+j+1,(i+1)*9+j+1,(i+1)*9+j))
        t.add(v,f,CLOTH,0)
    return h,t
def tyre(g,x,y,r,w,rim=None):
    s=1 if x>0 else -1; g.lathe((0,0,0),[(r*.5,-w/2),(r*.9,-w/2),(r,-w*.3),(r,w*.3),(r*.9,w/2),(r*.5,w/2)],TRK,26); o=g.o[-1]; o.location=(x,y,r); o.rotation_euler=(0,pi/2,0)
    for i in range(14):
        a=2*pi*i/14
        for k in(-1,1): g.box((x+k*w*.24,y+math.cos(a+k*.2)*r,r+math.sin(a+k*.2)*r),(w*.42,.022,.024),TRK,bev=0,rot=(a+k*.2,0,0))
    g.lathe((0,0,0),[(.001,.030),(r*.20,.026),(r*.26,.004),(r*.50,-.002),(r*.58,.014)],rim or (COP if not V_ else STEEL),18); o=g.o[-1]; o.location=(x+s*w*.44,y,r); o.rotation_euler=(0,s*pi/2,0)
def raidcar():
    """Open buggy: four big tyres, roll cage, pointed bonnet; Karvoss adds spikes, Veydran rocket tubes."""
    g=G('raidcar'); F,B=.30,-.27
    for y,r,x in((F,.105,.235),(B,.120,.245)):
        for sx in(-1,1): tyre(g,sx*x,y,r,.115); g.tube((sx*.10,y-.03,.14),(sx*x*.8,y,r),.012,STEEL,8); g.tube((sx*.11,y,.24),(sx*x*.72,y,r+.01),.018,COP if not V_ else TEAM,10)
    body=TEAM if K else ARM; g.side([(-.33,.13),(-.30,.24),(-.10,.22),(.08,.23),(.36,.17),(.42,.12),(.30,.09),(-.28,.09)],0,.25,body,.010); g.prism([(-.11,.06),(.11,.06),(.07,.40),(-.07,.40)],0,.020,TEAM if not K else IRON,1,.004,(0,0,.232),(-.19,0,0))
    for sx in(-1,1):
        g.side([(-.42,.17),(-.36,.26),(-.18,.27),(-.10,.20),(-.12,.17),(-.20,.23),(-.34,.22)],sx*.17,.10,TEAM,.008); g.box((sx*.135,-.02,.17),(.02,.26,.09),TEAM if I_ or T_ else ARM); C=[(sx*.115,.10,.23),(sx*.095,-.0,.40),(sx*.095,-.20,.41),(sx*.12,-.32,.25)]; g.pipe(C,.012,COP if I_ else IRON); g.pipe([(sx*.095,-.10,.405),(sx*.12,-.08,.22)],.010,COP if I_ else IRON); g.ball((sx*.085,.385,.175),.024,LAMP,seg=10); g.box((sx*.052,-.05,.20),(.075,.10,.12),CLOTH)
    for y in(0,-.20): g.tube((-.095,y,.405),(.095,y,.405),.012,COP if I_ else IRON,8)
    g.box((0,-.27,.27),(.17,.15,.09),IRON,.85)
    if K:
        for i in range(6): g.tube((-.17+i*.068,.43,.11),(-.18+i*.072,.52,.09),.017,STEEL,6,.1)
        g.box((0,.43,.12),(.40,.03,.05),STEEL); [g.tube((sx*.06*q,.20+.05*q,.24),(sx*.07*q,.19+.05*q,.31),.014,STEEL,6,.1) for sx in(-1,1) for q in(1,1.6)]; [g.pipe([(sx*.09,-.30,.29),(sx*.11,-.37,.34),(sx*.11,-.40,.44)],.019,RUST) for sx in(-1,1)]
    if I_ : g.pipe([(-.13,.40,.10),(-.13,.46,.14),(.13,.46,.14),(.13,.40,.10)],.013,COP)
    if T_ : g.prism([(-.12,-.22),(.12,-.22),(.12,.03),(-.12,.03)],.415,.430,TEAM,1.06,.003); g.pipe([(-.12,.40,.12),(0,.47,.15),(.12,.40,.12)],.012,STEEL)
    if V_ : [g.tube((sx*.09,-.32,.40),(sx*.09,-.10,.43),.030,TEAM,12) or g.tube((sx*.09,-.10,.43),(sx*.09,-.085,.432),.022,BLK,10) for sx in(-1,1)]; [g.prism([(sx*.10,.38),(sx*.17,.36),(sx*.17,.52)],.07,.085,STEEL,1,.002) for sx in(-1,1)]
    else: mg(g,0,-.12 if not T_ else .20,.43 if not T_ else .26)
    ant(g,.10,-.30,.30,.30); return g
def hauler():
    """Tracked harvester: blade or spiked drum in front, cab, open hopper behind."""
    g=G('hauler'); running(g,.98,.5,.27,.24,5,.20,.078); g.side([(-.50,.16),(-.50,.32),(.24,.32),(.40,.24),(.40,.14)],0,.44,ARM,.012); cy=.20
    for sx in(-1,1): g.box((sx*.27,-.06,.275),(.20,.80,.045),ARM); g.box((sx*.375,-.04,.17),(.02,.50,.07),TEAM if K or V_ else ARM); g.tube((sx*.17,.36,.26),(sx*.24,.62,.16),.026,STEEL if not V_ else TEAM,12)
    if K:   # spiked drum
        g.cyl((0,.70,.13),.085,.74,STEEL,'x',20); r=random.Random(2)
        for i in range(11):
            for k in range(5): a=k*2*pi/5+i*.45; x=-.34+i*.068; g.tube((x,.70+.08*math.cos(a),.13+.08*math.sin(a)),(x,.70+.135*math.cos(a),.13+.135*math.sin(a)),.020,STEEL,5,.1)
        for sx in(-1,1): g.side([(.54,.03),(.56,.30),(.70,.30),(.80,.18),(.80,.05)],sx*.395,.035,TEAM,.008)
        g.prism([(-.41,.54),(.41,.54),(.41,.68),(-.41,.68)],.27,.30,TEAM,1,.006)
    else:   # curved blade with teeth
        m=COP if I_ else STEEL; n=9; v=[];f=[]
        for i in range(n+1): a=pi*(.60+.75*i/n); y=.76+.17*math.cos(a); z=.19+.19*math.sin(a); v+=[(-.42,y,z),(.42,y,z)]
        for i in range(n): f.append((2*i,2*i+1,2*i+3,2*i+2))
        o=g.add(v,f,m,0,smooth=1); mo=o.modifiers.new('s','SOLIDIFY'); mo.thickness=.025
        for sx in(-1,1): g.side([(.60,.02),(.58,.20),(.70,.37),(.75,.34),(.78,.04)],sx*.42,.028,TEAM if V_ else m,.006)
        for i in range(7): g.box((-.36+i*.12,.78,.035),(.045,.10,.022),STEEL,.7)
    if T_:   # open driver's deck under a cloth canopy, boiler behind
        g.box((0,.28,.40),(.20,.24,.20),RUST,.92); [g.box((0,.405,.34+k*.035),(.15,.015,.018),BLK,bev=0) for k in range(5)]; g.box((0,-.28,.42),(.40,.40,.22),RUST,.9); g.lathe((0,0,0),[(0,0),(.075,.01),(.08,.03),(.08,.28),(.05,.31),(0,.32)],STEEL,20); o=g.o[-1]; o.location=(.23,-.14,.43); o.rotation_euler=(pi/2,0,0)
        P=[(-.24,.30),(.24,.30),(.24,-.16),(-.24,-.16)]; [g.tube((x,y,.32),(x*1.04,y*1.04,.76),.012,RUST,8) for x,y in P]; n=7; v=[(-.27+.54*i/(n-1),-.19+.52*j/(n-1),.77-.075*math.sin(pi*i/(n-1))*math.sin(pi*j/(n-1))) for i in range(n) for j in range(n)]; f=[(i*n+j,i*n+j+1,(i+1)*n+j+1,(i+1)*n+j) for i in range(n-1) for j in range(n-1)]; g.add(v,f,TEAM,0,smooth=1); g.ball((0,.04,.50),.055,CLOTH); g.ball((0,.04,.43),.075,TEAM,(1,.8,1)); g.rail([(-.22,.14),(-.22,-.10)],.33,.10); g.pipe([(-.12,-.36,.52),(-.12,-.36,.70),(-.12,-.42,.74)],.026,STEEL)
    else:
        g.prism([(-.16,.10),(.16,.10),(.16,.36),(-.16,.36)],.32,.60,TEAM if K else ARM,(.88,.80),.010,shift=(0,-.02)); W=[(-.12,0),(.12,0),(.11,.12),(-.11,.12)]; g.prism(W,0,.012,BLK if K else GLASS,1,.002,(0,.352,.43),(pi/2-.17,0,0)); [g.box((sx*.152,.22,.49),(.014,.16,.12),BLK if K else GLASS,.85,.002) for sx in(-1,1)]; [g.ball((sx*.09,.27,.615),.020,LAMP,seg=10) for sx in(-1,1)]; [g.box((sx*.12,.365,.36),(.05,.02,.035),LAMP,bev=0) for sx in(-1,1)]
        if I_:   # open tipper
            q=[(-.20,-.50),(.20,-.50),(.20,.06),(-.20,.06)]; g.prism(q,.34,.62,TEAM,1.28,.010); g.prism(q,.60,.628,COP,1.30,.004,) ; g.prism(q,.625,.634,ORE,1.18,0); [g.box((sx*.235,y,.49),(.018,.035,.30),COP,rot=(0,sx*.20,0)) for sx in(-1,1) for y in(-.44,-.22,.0)]; g.pipe([(-.19,.16,.34),(-.21,.16,.66),(-.21,.12,.70)],.022,IRON)
        if K: g.box((0,-.10,.44),(.38,.32,.24),ARM,.94); [g.box((sx*.192,-.10+k*.05,.45),(.012,.028,.12),HOT,bev=0) for sx in(-1,1) for k in(-1,0,1)]; [g.lathe((sx*.10,-.38,.32),[(.09,0),(.09,.22),(.07,.28),(0,.30)],COP,20) for sx in(-1,1)]; g.pipe([(.10,-.38,.60),(.10,-.38,.70),(.10,-.22,.70),(.10,-.20,.55)],.020,STEEL); g.pipe([(-.16,.06,.40),(-.16,.06,.74)],.024,RUST)
        if V_: g.prism([(-.17,-.50),(.17,-.50),(.23,-.30),(.23,.02),(.15,.12),(-.15,.12),(-.23,.02),(-.23,-.30)],.32,.58,ARM,.84,.014); [g.box((sx*.205,-.18,.46),(.03,.24,.12),LAMP,.92,.002,(0,-sx*.14,0)) for sx in(-1,1)]; g.box((0,-.20,.59),(.12,.34,.03),IRON); g.box((0,.22,.605),(.12,.12,.012),TEAM)
    return g
def salvo():
    """Launcher vehicle: low tracked hull (Veydran: truck), rack of tubes or big rockets on a turntable."""
    h=G('salvo_hull'); t=G('salvo_turret')
    if V_:
        for y in(.30,-.12,-.36): [tyre(h,sx*.235,y,.092,.10,STEEL) for sx in(-1,1)]
        h.box((0,-.03,.18),(.30,.98,.08),IRON); h.prism([(-.21,.16),(.21,.16),(.21,.50),(-.21,.50)],.16,.46,ARM,(.92,.88),.014,shift=(0,-.01)); h.box((0,.488,.37),(.34,.02,.11),GLASS,.95,.002,(.10,0,0)); [h.box((sx*.207,.34,.37),(.014,.14,.10),GLASS,.9,.002) for sx in(-1,1)]; [h.box((sx*.15,.512,.21),(.07,.02,.04),LAMP,bev=0) for sx in(-1,1)]; h.box((0,.52,.16),(.44,.05,.06),IRON); h.box((0,-.22,.25),(.42,.52,.06),ARM)
    else:
        running(h,.96,.5,.235); hull(h,.96,.56,.155,.235,.238); h.prism([(-.16,.10),(.16,.10),(.18,.34),(-.18,.34)],.20,.31,ARM,(.86,.62),.010,shift=(0,-.04)); h.box((-.09,.255,.30),(.09,.012,.05),GLASS if not K else BLK,rot=(-.75,0,0),bev=.002); hatch(h,.09,.12,.265,.045); ant(h,-.13,.08,.30)
    y0=-.16; t.cyl((0,y0,.27),.13,.05,IRON,n=24); t.box((0,y0,.36),(.14,.16,.16),STEEL,.8); tl=.20
    if K:
        for x in(-.13,.0,.13):
            for z in(.46,.565) if x else (.515,):
                yy=(y0-.32,y0+.30); q=lambda y:z+(y-y0)*tl; t.tube((x,yy[0],q(yy[0])),(x,yy[1]-.06,q(yy[1]-.06)),.042,STEEL,16); t.tube((x,yy[1]-.06,q(yy[1]-.06)),(x,yy[1]+.10,q(yy[1]+.10)),.042,LAMP,16,.05); [t.box((x+.05*math.cos(a),yy[0]+.05,q(yy[0]+.05)+.05*math.sin(a)),(.05 if abs(math.cos(a))>.5 else .008,.08,.008 if abs(math.cos(a))>.5 else .05),TEAM,bev=0) for a in(0,pi/2,pi,3*pi/2)]
        t.box((0,y0,.44),(.36,.34,.03),IRON,rot=(tl,0,0))
    else:
        for sx in(-1,1):
            c=(sx*.125,y0,.50); t.box(c,(.215,.52,.20),ARM if not T_ else STEEL,bev=.012,rot=(tl,0,0)); [t.box((c[0],y0+k,.50+k*tl),(.226,.045,.212),TEAM if V_ or (I_ and k<0) else COP,bev=.006,rot=(tl,0,0)) for k in(-.17,.12)]
            for i in(-1,1):
                for j in(-1,1) if not V_ else (-1.2,0,1.2): t.tube((c[0]+i*.048,y0+.24,.50+.24*tl+j*.045),(c[0]+i*.048,y0+.275,.50+.275*tl+j*.045),.032 if not V_ else .026,BLK,12); t.tube((c[0]+i*.048,y0+.26,.50+.26*tl+j*.045),(c[0]+i*.048,y0+.325,.50+.325*tl+j*.045),.027 if not V_ else .020,LAMP if V_ else TEAM if I_ else HAZ,10,.1)
    return h,t
def mobileyard():
    """Mobile yard: the harvester's running gear under a folded crane and yard module."""
    g=G('mobileyard'); running(g,1.16,.56,.31,.25,6,.22,.076); g.side([(-.58,.17),(-.58,.33),(.34,.33),(.52,.25),(.52,.14)],0,.52,ARM,.012)
    for sx in(-1,1): g.box((sx*.31,-.03,.285),(.22,.96,.045),ARM); [g.box((sx*.425,y,.20),(.02,.20,.09),TEAM if i%2 else ARM) for i,y in enumerate((-.42,-.20,.02,.24))]
    g.prism([(-.23,-.56),(.23,-.56),(.23,.10),(-.23,.10)],.33,.62,ARM,(.90,.92),.014); g.prism([(-.235,-.34),(.235,-.34),(.235,-.14),(-.235,-.14)],.33,.625,TEAM,(.90,1),.010); g.prism([(-.19,.16),(.19,.16),(.19,.46),(-.19,.46)],.33,.58,TEAM if K else ARM,(.86,.78),.012,shift=(0,-.03)); g.box((0,.437,.47),(.27,.014,.12),BLK if K else GLASS,.92,.002,(-.24,0,0)); [g.ball((sx*.15,.50,.29),.026,LAMP,seg=10) for sx in(-1,1)]
    if I_ or V_: g.lathe((0,-.24,.60),[(.15,0),(.15,.03),(.13,.10),(.07,.155),(0,.17)],ARM,28); g.lathe((0,-.24,.60),[(.15,.0),(.165,.005),(.165,.03),(.15,.035)],COP if I_ else LAMP,28)
    else: [g.box((sx*.19,y,.65),(.06,.07,.07),ARM if K else RUST) for sx in(-1,1) for y in(-.52,-.37,-.22,-.07)]
    g.cyl((-.14,.02,.66),.05,.10,IRON); A=[(-.14,.02,.72),(-.05,-.26,.88),(.10,-.56,.82)]; g.pipe(A,.026,HAZ if K or T_ else COP if I_ else STEEL,IRON); g.tube(A[-1],(.10,-.56,.70),.005,BLK,6); g.box((.10,-.56,.68),(.05,.05,.05),IRON)
    g.pipe([(.17,.12,.40),(.17,.12,.74)],.024,RUST); ant(g,-.15,-.50,.61,.26); return g
