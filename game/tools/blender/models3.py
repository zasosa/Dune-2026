"""Sunrift models that were not in asset set 2. Original designs, same kit: curved shells, ribs, worn metal."""
from models2 import *
def flipxy(g):  # turn a building so its open side faces +X (the engine docks and exits on that side)
    from mathutils import Matrix
    g.e.matrix_world=Matrix(((0,-1,0,0),(1,0,0,0),(0,0,1,0),(0,0,0,1)))
    return g
def yard():
    g=G('yard'); pad(g,3,3,5)
    P=[(1.02,0),(1.0,.14),(.90,.30),(.72,.42),(.50,.50),(.48,.56),(0,.57)]; g.lathe((-.12,.14,.06),P,WALL,64)
    for i in range(16): a=2*pi*i/16; g.pipe([(-.12+q*1.012*math.cos(a),.14+q*1.012*math.sin(a),.06+z) for q,z in P[:5]],.02,IRON)
    g.lathe((-.12,.14,.06),[(1.0,.13),(1.03,.14),(.955,.24),(.93,.24)],TEAM,64); g.lathe((-.12,.14,.06),[(.49,.50),(.53,.50),(.53,.60),(.49,.60)],TEAM,48)
    g.lathe((-.12,.14,.61),[(.40,0),(.39,.10),(.30,.20),(.16,.26),(0,.28)],GLASS,40)
    for i in range(10): a=2*pi*i/10; g.pipe([(-.12+q*math.cos(a),.14+q*math.sin(a),.61+z) for q,z in((.405,0),(.395,.10),(.305,.205),(.165,.265))],.011,STEEL)
    for i in range(3):  # three curved lifting arms over the assembly dome
        a=.55+i*2*pi/3; c,s=math.cos(a),math.sin(a); cx,cy=-.12,.14; A=[(cx+c*r,cy+s*r,z) for r,z in((1.08,.08),(1.12,.50),(.98,.92),(.66,1.16),(.34,1.18))]; g.pipe(A,.045,ARM); g.pipe([(x,y,z+.075) for x,y,z in A[1:]],.018,HAZ)
        g.ball(A[0],.10,STEEL,(1,1,.8)); g.ball(A[2],.065,TEAM); x,y,z=A[-1]; g.tube((x,y,z),(x,y,z-.24),.006,BLK,6); g.lathe((x,y,z-.31),[(0,0),(.05,.02),(.05,.07),(0,.09)],HAZ,16)
    for x,y,r,h,m in((1.12,.95,.22,.46,STEEL),(1.16,.42,.18,.36,WALL),(-1.18,-1.12,.20,.34,STEEL)):
        g.lathe((x,y,.06),[(r,0),(r,h*.7),(r*.8,h*.9),(r*.3,h),(0,h*1.02)],m,32); g.lathe((x,y,.06),[(r*.99,h*.34),(r*1.05,h*.35),(r*1.05,h*.54),(r*.99,h*.55)],TEAM,32)
    g.prism(ngon(.46,20),.058,.085,IRON,1,.004,(.93,-.90,0)); g.prism(ngon(.36,20),.085,.095,CONC,1,.003,(.93,-.90,0))
    for i in range(12): a=2*pi*i/12; g.box((.93+.41*math.cos(a),-.90+.41*math.sin(a),.09),(.10,.035,.01),HAZ,bev=0,rot=(0,0,a+pi/2))
    g.pipe([(.30,-.78,.10),(-.30,-1.10,.10),(-.95,-1.12,.10)],.045,RUST,IRON); g.pipe([(.80,.42,.20),(1.02,.42,.24)],.05,COP,IRON); g.greeble(-.75,.30,-1.36,-1.20,.06,14,9,h=.10,sz=(.05,.15)); g.fan((-.12,-.70,.36),.09); return g
def barracks():
    g=G('barracks'); pad(g,2,2,6)
    for k,(y,l) in enumerate(((.46,.80),(-.10,.72))):  # two ribbed half-round halls
        T=[(-l,.02,.06,.03,0,2.1),(-l+.10,.24,.06,.33,0,2.1),(-l*.3,.265,.06,.38,0,2.1),(l*.45,.265,.06,.38,0,2.1),(l-.08,.235,.06,.33,0,2.1),(l,.18,.06,.27,0,2.1)]; loft(g,T,ARM if k else WALL,40,'x',x0=y); ribs(g,T,(-l*.7,-l*.35,0,l*.35,l*.72),IRON,.010,.02,'x',40,y); ribs(g,T,(-l*.16,l*.55),TEAM,.012,.13,'x',40,y)
        g.lathe((0,0,0),[(0,.0),(.10,0),(.12,.02),(.12,-.05)],STEEL,24); o=g.o[-1]; o.location=(l+.0,y,.17); o.rotation_euler=(0,pi/2,0); g.ball((l+.02,y,.32),.022,LAMP,seg=10)
        g.fan((-l*.52,y,.44),.075)
    P=[(.17,0),(.16,.12),(.115,.55),(.125,.62),(.19,.68),(.19,.80),(.13,.86),(.05,.90),(0,.90)]; g.lathe((.62,-.66,.06),P,WALL,32); g.lathe((.62,-.66,.06),[(.188,.70),(.196,.705),(.196,.775),(.188,.78)],GLASS,32); g.lathe((.62,-.66,.06),[(.135,.35),(.150,.355),(.140,.46),(.125,.465)],TEAM,32); g.tube((.62,-.66,.95),(.62,-.66,1.22),.006,IRON,6)
    for i in range(5): x=-.70+i*.22; g.lathe((x,-.72,.06),[(.075,0),(.08,.03),(.06,.09),(.03,.11),(0,.112)],CLOTH if i%2 else TEAM,16)
    g.pipe([(-.80,.18,.10),(.62,.18,.10)],.028,COP,IRON); g.rail([(-.80,-.88),(.36,-.88)],.06); return g
def outpost():
    g=G('outpost'); pad(g,2,2,7); P=[(.62,0),(.60,.10),(.44,.26),(.30,.46),(.26,.66),(.30,.72),(.30,.78),(0,.80)]; g.lathe((-.06,.08,.06),P,WALL,48)
    for i in range(12): a=2*pi*i/12; g.pipe([(-.06+q*1.015*math.cos(a),.08+q*1.015*math.sin(a),.06+z) for q,z in P[:6]],.012,IRON)
    g.lathe((-.06,.08,.06),[(.56,.12),(.585,.125),(.475,.24),(.45,.24)],TEAM,48); g.lathe((-.06,.08,.84),[(.10,0),(.09,.12),(.12,.16),(0,.17)],STEEL,24)
    D=[(0,0),(.16,.02),(.32,.075),(.46,.17),(.475,.17),(.33,.055),(.16,-.01),(0,-.03)]; g.lathe((0,0,0),D,STEEL,48); o=g.o[-1]; o.location=(-.02,.02,1.06); o.rotation_euler=(.62,.62,0)
    n=Vector((0,0,1)); n.rotate(o.rotation_euler); c0=Vector(o.location); f=c0+n*.36
    for a in(0,2.1,4.2): v=Vector((.42*math.cos(a),.42*math.sin(a),.14)); v.rotate(o.rotation_euler); g.tube(c0+v,f,.008,IRON,6)
    g.ball(f,.04,TEAM,seg=14); g.lathe((0,0,0),[(.455,.158),(.488,.165),(.488,.185),(.455,.18)],TEAM,48); g.o[-1].location=o.location; g.o[-1].rotation_euler=o.rotation_euler
    for x,y,r in((.62,-.55,.20),(-.68,-.62,.16)): g.ball((x,y,.10),r,GLASS if r>.18 else STEEL,(1,1,.9),28); g.lathe((x,y,.06),[(r*1.02,0),(r*1.12,.02),(r*1.02,.07)],TEAM,32)
    g.tube((.72,.66,.06),(.72,.66,.95),.016,STEEL,10,.5); [g.tube((.60,.66,z),(.84,.66,z),.006,IRON,6) for z in(.60,.72,.84)]; g.pipe([(.45,-.45,.12),(.25,-.30,.12)],.03,COP,IRON); return g
def _base(name):
    g=G(name); g.lathe((0,0,0),[(.47,0),(.47,.03),(.44,.05),(.36,.08),(.31,.18),(.29,.27),(.30,.31),(0,.31)],CONC,48)
    for i in range(6): a=pi/6+i*pi/3; c,s=math.cos(a),math.sin(a); g.pipe([(c*q,s*q,z) for q,z in((.44,.05),(.37,.10),(.32,.24))],.032,IRON); g.ball((c*.44,s*.44,.05),.042,STEEL,(1,1,.7),14)
    g.lathe((0,0,0),[(.300,.19),(.316,.195),(.312,.255),(.29,.26)],TEAM,48); return g
def _tubes(t,x0,z,y0,y1,nx,nz,r,step,tilt=.10):
    for i in range(nx):
        for k in range(nz):
            x=x0+(i-(nx-1)/2)*step; zz=z+(k-(nz-1)/2)*step; t.tube((x,y0,zz),(x,y1,zz+(y1-y0)*tilt),r,ARM,16); t.tube((x,y1-.035,zz+(y1-y0)*tilt-.004),(x,y1+.012,zz+(y1-y0)*tilt),r*1.14,STEEL,16); t.tube((x,y1+.008,zz+(y1-y0)*tilt),(x,y1+.016,zz+(y1-y0)*tilt),r*.78,BLK,14)
def rocketpost():
    g=_base('rocketpost'); t=G('rocketpost_head'); t.lathe((0,0,.30),[(.20,0),(.17,.05),(.13,.12),(.13,.16)],IRON,32); t.ball((0,0,.52),.15,TEAM,(.8,1,.9),32)
    for sx in(-1,1):
        D=[(-.26,.05,.55,.05,.05,2.5),(-.18,.10,.55,.11,.10,2.6),(.0,.115,.565,.12,.11,2.6),(.17,.10,.58,.105,.10,2.6)]; loft(t,D,TEAM,28,x0=sx*.22); ribs(t,D,(-.11,.07),IRON,.005,.014,n=28,x0=sx*.22); _tubes(t,sx*.22,.585,.12,.27,2,2,.036,.082)
    t.ball((0,.13,.56),.04,GLASS,(1,1,.8),14); t.tube((0,-.13,.6),(0,-.18,.92),.005,IRON,6); return g,t
def salvo():
    h=G('salvo_hull'); t=G('salvo_turret')
    for sx in(-1,1):
        track_unit(h,sx,sx*.235,.88,.16,.135,6,.052); F=[(-.45,.05,.15,.02,.03,2.6),(-.3,.075,.165,.040,.05,2.6),(.25,.075,.165,.036,.05,2.6),(.46,.045,.13,.015,.03,2.4)]; loft(h,F,ARM,x0=sx*.24); T=[(.02,.077,.166,.040,.02,2.6),(.12,.077,.166,.040,.02,2.6),(.21,.076,.166,.038,.02,2.6)]; loft(h,T,TEAM,x0=sx*.241); h.ball((sx*.15,.40,.17),.018,LAMP,seg=12)
    H=[(-.45,.14,.14,.03,.06,3),(-.34,.18,.15,.06,.08,3),(.05,.18,.15,.065,.08,2.8),(.18,.15,.16,.13,.08,2.5),(.34,.13,.15,.10,.07,2.4),(.47,.06,.11,.01,.03,2.3)]; loft(h,H,ARM); W=[(.24,.115,.20,.085,.02,2.3),(.33,.112,.19,.072,.02,2.3),(.39,.08,.17,.045,.02,2.2)]; loft(h,W,GLASS,24); h.cyl((0,-.10,.225),.15,.03,IRON,n=32)
    for sx in(-1,1): h.pipe([(sx*.10,-.38,.20),(sx*.12,-.47,.22),(sx*.12,-.50,.30)],.018,RUST)
    t.ball((0,-.10,.30),.095,STEEL,(1.1,1,.9),24)
    B=[(-.36,.12,.42,.06,.05,3),(-.30,.20,.42,.105,.09,3.2),(-.05,.205,.44,.105,.09,3.2),(.06,.20,.45,.10,.09,3.2)]; loft(t,B,TEAM,32); ribs(t,B,(-.22,-.02),IRON,.006,.016,n=32); _tubes(t,0,.445,.02,.15,4,2,.038,.090,.08); t.ball((.12,-.24,.535),.028,GLASS,seg=12); t.tube((-.14,-.28,.50),(-.16,-.33,.76),.004,IRON,6); return h,t
def mobileyard():
    g=G('mobileyard')
    for sx in(-1,1):
        track_unit(g,sx,sx*.33,1.26,.22,.17,8,.064); F=[(-.64,.06,.20,.03,.04,2.6),(-.45,.095,.225,.055,.06,2.6),(.4,.095,.225,.05,.06,2.6),(.66,.05,.17,.02,.04,2.4)]; loft(g,F,ARM,x0=sx*.335)
    B=[(-.68,.14,.24,.05,.08,2.8),(-.58,.27,.26,.17,.10,2.8),(-.2,.30,.27,.25,.12,2.6),(.18,.29,.27,.22,.12,2.6),(.30,.22,.26,.12,.1,2.5)]; loft(g,B,WALL,36); ribs(g,B,(-.48,-.30,-.12,.06,.2),IRON,.012,.022,n=36); ribs(g,B,(-.39,-.02),TEAM,.012,.11,n=36)
    g.lathe((0,-.20,.50),[(.17,0),(.165,.05),(.12,.10),(.05,.125),(0,.13)],GLASS,32); g.lathe((0,-.20,.49),[(.17,0),(.20,.005),(.20,.035),(.17,.04)],STEEL,32)
    C=[(.30,.05,.34,.05,.10,2.2),(.38,.17,.34,.14,.14,2.4),(.54,.17,.31,.12,.14,2.4),(.66,.10,.26,.05,.10,2.3)]; loft(g,C,TEAM,28); W=[(.47,.162,.35,.10,.02,2.3),(.58,.145,.33,.075,.03,2.3),(.64,.10,.30,.04,.03,2.2)]; loft(g,W,GLASS,28)
    for sx in(-1,1):  # folded lifting arms
        A=[(sx*.30,.10,.42),(sx*.36,-.18,.58),(sx*.34,-.48,.56),(sx*.26,-.64,.44)]; g.pipe(A,.034,ARM,IRON); g.pipe([(x,y,z+.055) for x,y,z in A],.014,HAZ); g.ball(A[1],.05,STEEL); g.pipe([(sx*.18,.26,.42),(sx*.20,.24,.66)],.022,RUST); g.ball((sx*.17,.67,.24),.024,LAMP,seg=12)
    g.tube((-.12,.36,.46),(-.14,.32,.84),.004,IRON,6); return g
def lancer(pose='stand'):
    g=trooper(pose)
    a,b=Vector((.052,-.115,.285)),Vector((.052,.175,.312)); d=b-a; g.tube(a,b,.0215,ARM,14); g.tube(a+d*.86,b,.029,STEEL,14,.9); g.tube(a-d*.02,a+d*.10,.028,IRON,14); g.tube(b,b+d*.02,.017,BLK,12); g.tube(a+d*.30,a+d*.46,.0245,TEAM,14); g.ball(a+d*.55+Vector((-.02,0,.02)),.013,GLASS,seg=10); return g
def spire(i):
    g=G('spire'); r=random.Random(40+i); ROCK=bpy.data.materials.get('spirerock') or mat('spirerock',(.44,.17,.075),var=.3,wear=.6)
    for k in range((3,4,2)[i]):
        a=r.uniform(0,6.28); q=0 if k==0 else r.uniform(.16,.27); h=(.95,.62,1.25)[i]*(1 if k==0 else r.uniform(.3,.6)); w=(.23,.28,.18)[i]*(1 if k==0 else r.uniform(.5,.8)); cx,cy=q*math.cos(a),q*math.sin(a); lx,ly=r.uniform(-.07,.07),r.uniform(-.07,.07); n=18;v=[];f=[];m=11; ph=[r.uniform(0,6.28) for _ in range(5)]
        for j in range(m):
            u=j/(m-1); R=w*((1-u)**.55*.9+.12)*(1+.10*math.sin(u*17+ph[0]))*(1 if u<1 else .3)
            for t in range(n): b=2*pi*t/n; e=1+.16*math.sin(3*b+ph[1])+.10*math.sin(5*b+ph[2]+u*2)+r.uniform(-.05,.05); v.append((cx+lx*u*2+R*e*math.cos(b),cy+ly*u*2+R*e*math.sin(b),h*u-.01))
        for j in range(m-1):
            for t in range(n): f.append((j*n+t,j*n+(t+1)%n,(j+1)*n+(t+1)%n,(j+1)*n+t))
        f.append(tuple(range((m-1)*n,m*n))); g.add(v,f,ROCK,0,smooth=1)
    for _ in range(9): a=r.uniform(0,6.28);q=r.uniform(.2,.42); g.ball((q*math.cos(a),q*math.sin(a),.01),r.uniform(.02,.06),ROCK,(1.2,1,.7),7)
    return g
def ember(v,d):  # crystals and grit; d = density 0..11
    g=G('ember'); r=random.Random(v*7+1); N=10+d*9
    for k in range(N):
        x,y=r.uniform(-.5,.5),r.uniform(-.5,.5); s=r.uniform(.012,.030)*(1+d*.05); g.ball((x,y,.002),s,ORE,(1.3,1.1,.55),7)
    for k in range(d//2+1):
        x,y=r.uniform(-.40,.40),r.uniform(-.40,.40); h=r.uniform(.05,.11)*(1+d*.06)
        for j in range(3): a=r.uniform(0,6.28); g.tube((x+.02*math.cos(a),y+.02*math.sin(a),0),(x+.05*math.cos(a),y+.05*math.sin(a),h*r.uniform(.5,1)),.016,ORE,6,.15)
    return g
