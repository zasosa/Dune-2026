from kit import *
def sgp(v,e): return math.copysign(abs(v)**e,v)
def loft(g,secs,m,n=28,axis='y',caps=True,x0=0,fine=3):
    """secs: (t, half_width, z_mid, up, down, squareness) along an axis; Catmull-Rom smoothed so shells read as sculpted, not boxed"""
    Q=[]
    for i in range(len(secs)-1):
        p0=secs[max(i-1,0)];p1=secs[i];p2=secs[i+1];p3=secs[min(i+2,len(secs)-1)]
        for k in range(fine):
            u=k/fine; Q.append(tuple(.5*(2*b+(c-a)*u+(2*a-5*b+4*c-d)*u*u+(3*b-a-3*c+d)*u**3) for a,b,c,d in zip(p0,p1,p2,p3)))
    Q.append(tuple(secs[-1])); v=[]; f=[]
    for t,w,z,up,dn,sq in Q:
        for i in range(n):
            a=2*pi*i/n; c,s=math.cos(a),math.sin(a); x=x0+max(w,.001)*sgp(c,2/sq); zz=z+(max(up,.001) if s>0 else max(dn,.001))*sgp(s,2/sq); v.append((x,t,zz) if axis=='y' else (t,x,zz))
    R=len(Q)
    for j in range(R-1):
        for i in range(n): f.append((j*n+i,j*n+(i+1)%n,(j+1)*n+(i+1)%n,(j+1)*n+i))
    if caps: f+= [tuple(range(n)),tuple(range((R-1)*n,R*n))]
    return g.add(v,f,m,0,smooth=1)
def ribs(g,secs,ts,m,grow=.012,w=.02,axis='y',n=28,x0=0):
    for t in ts:
        for a,b in zip(secs,secs[1:]):
            if a[0]<=t<=b[0]:
                u=(t-a[0])/(b[0]-a[0]); s=[p+(q-p)*u for p,q in zip(a,b)]
                r=[(t-w/2,s[1]+grow,s[2],s[3]+grow,s[4]+(grow if s[4]>.01 else 0),s[5]),(t+w/2,s[1]+grow,s[2],s[3]+grow,s[4]+(grow if s[4]>.01 else 0),s[5])]; loft(g,r,m,n,axis,True,x0,1); break
def rivets(g,pts,m=STEEL,r=.007):
    for p in pts: g.ball(p,r,m,(1,1,.7),8)
def wheel(g,x,y,r,w):
    s=1 if x>0 else -1; g.lathe((0,0,0),[(r*.55,-w/2),(r*.86,-w/2),(r,-w*.32),(r,w*.32),(r*.86,w/2),(r*.55,w/2)],TRK,30); o=g.o[-1]; o.location=(x,y,r); o.rotation_euler=(0,pi/2,0)
    for i in range(18):
        a=2*pi*i/18
        for k in(-1,1): g.box((x+k*w*.23,y+math.cos(a+k*.1)*r*1.0,r+math.sin(a+k*.1)*r*1.0),(w*.42,.018,.016),TRK,bev=0,rot=(a+k*.1,0,k*.35))
    g.lathe((0,0,0),[(.001,.030),(r*.22,.026),(r*.30,.004),(r*.52,-.004),(r*.60,.012)],STEEL,24); o=g.o[-1]; o.location=(x+s*w*.42,y,r); o.rotation_euler=(0,s*pi/2,0)
    for i in range(6): a=i*pi/3; g.ball((x+s*(w*.42+.006),y+math.cos(a)*r*.41,r+math.sin(a)*r*.41),.007,IRON,seg=8)
def track_unit(g,sx,x,L,h,w,nw,r):
    P=[(-L*.44,.012),(L*.36,.012),(L*.49,h*.52),(L*.47,h*.86),(L*.40,h),(-L*.40,h),(-L*.49,h*.82),(-L*.50,h*.5)]; g.tracks(x,P,w)
    for i in range(nw):
        y=-L*.37+i*L*.70/(nw-1); g.lathe((0,0,0),[(.001,.02),(r*.3,.018),(r*.4,.004),(r*.8,.0),(r*.9,.014),(r,.012),(r,-.05)],STEEL if i%2 else IRON,20); o=g.o[-1]; o.location=(x+sx*w*.44,y,r+.022); o.rotation_euler=(0,sx*pi/2,0)
    g.cyl((x+sx*w*.36,L*.43,h*.62),h*.27,.05,STEEL,'x',12); g.cyl((x+sx*w*.36,-L*.44,h*.60),h*.27,.05,STEEL,'x',12); g.box((x,0,h*.5),(w*.6,L*.80,h*.6),BLK,bev=0)
def tank():
    h=G('tank_hull'); t=G('tank_turret')
    for sx in(-1,1):
        track_unit(h,sx,sx*.265,.94,.185,.135,6,.058)
        F=[(-.49,.050,.165,.020,.03,2.6),(-.40,.082,.185,.040,.05,2.6),(-.1,.086,.195,.050,.06,2.6),(.2,.085,.193,.048,.06,2.6),(.40,.076,.178,.036,.05,2.5),(.51,.045,.135,.016,.03,2.4)]
        loft(h,F,ARM,x0=sx*.272); ribs(h,F,(-.27,-.04,.19),IRON,.004,.012,x0=sx*.272)
        T=[(-.255,.074,.197,.052,.02,2.5),(-.15,.083,.200,.053,.02,2.5),(-.055,.080,.200,.054,.02,2.5)]; loft(h,T,TEAM,x0=sx*.274)
        h.cyl((sx*.17,-.47,.215),.030,.11,RUST,'y',16); h.cyl((sx*.17,-.53,.215),.022,.012,BLK,'y',14,bev=0)
        h.ball((sx*.185,.405,.20),.021,LAMP,(1,.7,1),14); h.lathe((sx*.185,.40,.20),[(.024,-.02),(.027,.012)],IRON,14)
        h.pipe([(sx*.20,-.36,.262),(sx*.20,-.06,.268)],.012,COP,IRON)
    H=[(-.47,.15,.15,.03,.07,3),(-.40,.19,.17,.085,.10,3),(-.18,.205,.18,.105,.11,2.8),(.08,.205,.18,.098,.11,2.7),(.28,.185,.165,.065,.09,2.6),(.44,.13,.135,.028,.06,2.4),(.50,.07,.12,.008,.03,2.3)]
    loft(h,H,ARM); h.grille((0,-.33,.262),(.22),(.15),7); h.cyl((0,-.02,.285),.185,.03,IRON,n=36)
    h.lathe((.09,.23,.225),[(.036,0),(.034,.016),(.018,.026),(.001,.028)],STEEL,18)
    rivets(h,[(x*.03,.355-abs(x)*.006,.195) for x in range(-3,4)])
    B=[(-.29,.07,.375,.03,.03,2.4),(-.24,.135,.372,.060,.055,2.5),(-.10,.185,.368,.090,.062,2.3),(.05,.180,.365,.088,.060,2.2),(.15,.125,.362,.062,.05,2.2),(.22,.055,.360,.035,.035,2.1)]
    loft(t,B,TEAM); ribs(t,B,(-.17,),IRON,.003,.010)
    t.lathe((0,-.265,.372),[(.09,-.05),(.115,-.03),(.115,.03),(.09,.05),(.001,.052)],ARM,20); 
    t.ball((0,.19,.365),.062,IRON,(1,.9,.8)); t.tube((0,.2,.368),(0,.42,.374),.030,ARM,20,.86); t.tube((0,.40,.374),(0,.80,.382),.0185,STEEL,18,.85); t.cyl((0,.56,.378),.028,.09,IRON,'y',18); t.cyl((0,.80,.382),.026,.055,IRON,'y',16); t.cyl((0,.829,.383),.012,.006,BLK,'y',12,bev=0)
    t.lathe((-.065,-.06,.44),[(.058,0),(.060,.022),(.048,.034),(.02,.042),(.001,.043)],STEEL,24); t.lathe((.075,-.02,.436),[(.032,0),(.032,.034),(.022,.044),(.001,.046)],IRON,18); t.ball((.075,.008,.456),.014,GLASS,seg=12)
    t.tube((.068,-.03,.475),(.068,.13,.482),.008,IRON,8); t.box((.068,-.045,.475),(.026,.06,.026),IRON); t.tube((-.12,-.21,.42),(-.135,-.25,.70),.004,IRON,6)
    for sx in(-1,1):
        for k in range(3): t.tube((sx*(.150-.004*k),.07+k*.028-.02,.385),(sx*(.185-.004*k),.115+k*.028-.02,.402),.012,RUST,10)
    for k in range(3): t.ball((-.07+k*.07,-.305,.40),.030,CLOTH,(1.1,.8,.8),14)
    return h,t
def hauler():
    g=G('hauler')
    for sx in(-1,1): track_unit(g,sx,sx*.30,1.12,.20,.15,7,.060)
    BD=[(-.66,.12,.25,.04,.06,2.8),(-.60,.25,.27,.17,.11,2.8),(-.42,.315,.28,.265,.12,2.6),(-.15,.335,.28,.295,.12,2.5),(.10,.325,.28,.270,.12,2.5),(.27,.28,.27,.19,.11,2.5),(.37,.20,.26,.10,.09,2.4)]
    loft(g,BD,ARM,36); ribs(g,BD,(-.53,-.37,-.21,-.05,.11,.25),IRON,.012,.022,n=36)
    TB=[(-.352,.324,.28,.284,.10,2.6),(-.29,.331,.28,.290,.10,2.55),(-.228,.336,.28,.295,.10,2.5)]; loft(g,TB,TEAM,36)
    TB=[(-.032,.337,.28,.293,.10,2.5),(.03,.334,.28,.286,.10,2.5),(.092,.329,.28,.275,.10,2.5)]; loft(g,TB,TEAM,36)
    # open ore throat on the spine
    for y in(-.13,): 
        g.lathe((0,y,.555),[(.10,0),(.125,.045),(.115,.05),(.09,.02)],STEEL,28); g.ball((0,y,.575),.098,ORE,(1,1,.5)); r=random.Random(2)
        for _ in range(46): a=r.uniform(0,6.28);q=r.uniform(0,.085); g.ball((q*math.cos(a),y+q*math.sin(a),.622-q*q*3.6),r.uniform(.008,.017),ORE,seg=8)
    # cab: glazed blister, offset
    C=[(.16,.03,.40,.03,.05,2.2),(.21,.085,.41,.085,.09,2.3),(.31,.095,.405,.090,.10,2.3),(.39,.075,.385,.055,.09,2.3),(.43,.03,.36,.02,.05,2.2)]
    loft(g,C,TEAM,24,x0=-.15); GL=[(.325,.080,.415,.074,.028,2.3),(.385,.074,.405,.052,.035,2.3),(.425,.045,.385,.028,.03,2.2)]; loft(g,GL,GLASS,24,x0=-.15); ribs(g,GL,(.35,.39),IRON,.004,.008,x0=-.15,n=24)
    # engine + stacks
    E=[(.17,.05,.37,.05,.06,2.5),(.24,.10,.38,.075,.08,2.6),(.36,.09,.36,.06,.08,2.5),(.41,.05,.34,.02,.05,2.4)]; loft(g,E,STEEL,24,x0=.12); g.grille((.12,.29,.452),.12,.11,6)
    for x,y in((.225,.16),(.225,.24)): g.pipe([(x-.05,y,.40),(x,y,.42),(x,y,.66)],.020,RUST); g.lathe((x,y,.60),[(.024,0),(.030,.04),(.026,.09),(.018,.09),(.018,.05)],IRON,16)
    # intake maw: curved scoop with twin augers
    for sx in(-1,1):
        g.side([(.36,.18),(.52,.30),(.66,.27),(.76,.16),(.78,.05),(.70,.025),(.55,.06),(.42,.10)],sx*.40,.035,ARM,.012); g.tube((sx*.30,.28,.26),(sx*.385,.56,.22),.024,STEEL); g.ball((sx*.42,.62,.13),.045,STEEL,(.5,1,1)); g.ball((sx*.33,.545,.325),.018,LAMP,seg=12)
    n=14; v=[];f=[]
    for i in range(n+1):
        a=pi*(.98-.62*i/n); y=.60+.20*math.cos(a)*1.0; z=.13+.20*math.sin(a); v+=[(-.40,y,z),(.40,y,z)]
    for i in range(n): f.append((2*i,2*i+1,2*i+3,2*i+2))
    o=g.add(v,f,TEAM,0,smooth=1); mo=o.modifiers.new('s','SOLIDIFY'); mo.thickness=.022
    for i in range(9): x=-.36+i*.09; g.pipe([(x,.60+.215*math.cos(pi*q),.13+.215*math.sin(pi*q)) for q in(.95,.8,.65,.5,.38)],.008,IRON)
    for yy,zz,r0 in((.68,.095,.075),(.565,.11,.07)):
        g.cyl((0,yy,zz),.034,.76,IRON,'x',14)
        for i in range(84):
            k=i/84; a=k*2*pi*5; s=1 if k<.5 else -1; g.box((-.37+k*.74,yy+math.cos(a*s)*r0*.62,zz+math.sin(a*s)*r0*.62),(.012,.032,r0*.95),STEEL,bev=0,rot=(a*s-pi/2,0,s*.3))
    g.rail([(-.10,-.56),(.10,-.56)],.43,.06); g.ladder(-.02,-.655,.20,.42,0,-1); g.pipe([(.30,-.50,.33),(.335,-.2,.36),(.31,.12,.35),(.22,.22,.36)],.016,COP,IRON)
    g.tube((-.24,.18,.45),(-.25,.15,.80),.004,IRON,6); return g
def raidcar():
    g=G('raidcar')
    for y in(-.225,.235):
        for sx in(-1,1):
            wheel(g,sx*.205,y,.098,.095)
            n=12; v=[];f=[]
            for i in range(n+1):
                a=pi*(.04+.90*i/n); R=.128; v+=[(sx*.145,y+R*math.cos(a),.098+R*math.sin(a)),(sx*.262,y+R*1.02*math.cos(a),.092+R*math.sin(a))]
            for i in range(n): f.append((2*i,2*i+1,2*i+3,2*i+2))
            o=g.add(v,f,TEAM,0,smooth=1); mo=o.modifiers.new('s','SOLIDIFY'); mo.thickness=.012
            for k in(-1,1): g.tube((sx*.09,y+k*.05,.13),(sx*.185,y,.10),.010,STEEL,8)
            g.tube((sx*.11,y,.24),(sx*.17,y,.13),.014,COP,10)
    B=[(-.40,.05,.17,.03,.03,2.4),(-.34,.105,.175,.075,.055,2.6),(-.18,.140,.17,.105,.07,2.4),(.0,.145,.165,.090,.07,2.3),(.16,.115,.155,.055,.06,2.2),(.32,.075,.14,.032,.05,2.2),(.41,.03,.13,.012,.025,2.1)]
    loft(g,B,ARM); TS=[(.03,.060,.17,.088,0.0,2.3),(.16,.05,.16,.057,0.0,2.2),(.33,.03,.145,.034,0.0,2.2)]; loft(g,TS,TEAM); ribs(g,B,(-.10,.09),IRON,.003,.008)
    W=[(-.13,.05,.23,.055,.02,2.2),(-.07,.092,.228,.075,.03,2.2),(.02,.085,.215,.060,.03,2.2),(.09,.045,.20,.028,.02,2.2)]; loft(g,W,GLASS); ribs(g,W,(-.075,.0),STEEL,.004,.011)
    g.grille((0,-.27,.268),.13,.12,6); 
    for sx in(-1,1): g.pipe([(sx*.10,-.24,.23),(sx*.12,-.33,.235),(sx*.115,-.43,.245)],.015,RUST); g.ball((sx*.055,.35,.158),.016,LAMP,seg=12); g.ball((sx*.150,-.03,.165),.034,CLOTH,(.7,2.2,.8),14)
    g.cyl((0,-.15,.292),.045,.022,IRON); g.ball((0,-.14,.322),.030,STEEL,(1,1.4,.8),16)
    for sx in(-1,1): g.tube((sx*.013,-.12,.325),(sx*.013,.12,.328),.0075,IRON,10); g.tube((sx*.013,-.02,.326),(sx*.013,.06,.327),.0115,STEEL,10)
    g.ball((.05,-.16,.315),.030,TEAM,(.8,1,.9),14); g.tube((-.09,-.31,.24),(-.10,-.37,.56),.0035,IRON,6); return g
def trooper(pose='stand'):
    g=G('trooper'); s=1.0
    # legs in a braced stance, cloth folds from stacked lofts
    sw=.062*math.sin(2*pi*pose/6) if isinstance(pose,int) and pose<6 else None   # walk cycle: the legs swing against each other
    for sx,fy in((-1,.045),(1,-.05)) if sw is None else ((-1,sw),(1,-sw)):
        g.ball((sx*.032,fy+.012,.014),.022,BLK,(.85,1.6,.75),14); g.tube((sx*.031,fy,.02),(sx*.028,fy*.75+.012,.088),.018,CLOTH,12,1.1); g.ball((sx*.028,fy*.75+.012,.09),.0215,ARM,seg=12); g.tube((sx*.028,fy*.75+.012,.09),(sx*.018,0,.165),.022,CLOTH,12,1.15)
    loft(g,[(-.034,.02,.205,.05,.05,2.2),(-.018,.043,.205,.062,.052,2.3),(.010,.045,.207,.064,.052,2.3),(.032,.025,.207,.05,.04,2.2)],CLOTH,20)
    loft(g,[(-.020,.046,.222,.047,.030,2.4),(.012,.047,.224,.048,.032,2.4),(.038,.028,.222,.035,.024,2.3)],TEAM,20)
    for x in(-.024,.0,.024): g.ball((x,.036,.176),.012,ARM,(1,.7,1.1),10)
    loft(g,[(-.082,.018,.225,.035,.040,2.4),(-.060,.036,.225,.050,.050,2.6),(-.032,.034,.225,.045,.045,2.6)],ARM,18); g.tube((.02,-.075,.27),(.022,-.085,.40),.002,IRON,5); g.cyl((0,-.062,.283),.012,.062,CLOTH,'x',12)
    g.ball((0,.004,.292),.026,SKIN,seg=16); g.ball((0,-.002,.302),.0345,TEAM,(1,1.12,.88),20); g.lathe((0,-.002,.297),[(.034,.004),(.043,-.004),(.042,-.008),(.033,-.002)],ARM,20); g.ball((0,.026,.292),.0175,GLASS,(1.25,.6,.6),14); g.ball((0,.028,.278),.012,IRON,(1,1,.9),10)
    for sx in(-1,1): g.ball((sx*.050,.0,.252),.022,TEAM,(1,1,.85),14)
    g.tube((.052,.0,.245),(.062,.038,.205),.0145,CLOTH,10); g.tube((.062,.038,.205),(.026,.075,.222),.0125,CLOTH,10); g.tube((-.052,.0,.245),(-.052,.060,.215),.0145,CLOTH,10); g.tube((-.052,.060,.215),(.004,.125,.232),.0125,CLOTH,10)
    g.ball((.026,.077,.222),.0125,BLK,seg=10); g.ball((.004,.127,.232),.0125,BLK,seg=10)
    a,b=Vector((.040,.022,.228)),Vector((-.012,.215,.246)); d=b-a; g.tube(a,a+d*.24,.011,ARM,10,1.0); g.tube(a+d*.2,a+d*.62,.0125,IRON,10); g.tube(a+d*.6,b,.0058,STEEL,8); g.tube(a+d*.93,b,.008,IRON,8); g.tube(a+d*.3+Vector((0,0,.017)),a+d*.5+Vector((0,0,.018)),.006,IRON,8); q=a+d*.42; g.tube(q,q+Vector((0,.006,-.034)),.007,IRON,8)
    # wind-blown dust cape
    n=8;k=7;v=[];f=[]
    for j in range(k):
        for i in range(n):
            u=i/(n-1)-.5; w=j/(k-1); v.append((u*(.075+.075*w)+.012*w*math.sin(w*5),-.040-.055*w**1.4-.030*math.cos(u*pi)*(1-w*.4)-.010*math.sin(u*13+w*3)*w,.268-.165*w))
    for j in range(k-1):
        for i in range(n-1): f.append((j*n+i,j*n+i+1,(j+1)*n+i+1,(j+1)*n+i))
    o=g.add(v,f,CLOTH,0,smooth=1); mo=o.modifiers.new('s','SOLIDIFY'); mo.thickness=.005; sb=o.modifiers.new('u','SUBSURF'); sb.levels=sb.render_levels=2
    g.e.scale=(1.35,)*3; return g
def pad(g,w,h,seed=0):
    r=random.Random(seed); R=.16; pts=[]
    for cx,cy,a0 in((w/2-.03-R,h/2-.03-R,0),(-w/2+.03+R,h/2-.03-R,.5),(-w/2+.03+R,-h/2+.03+R,1),(w/2-.03-R,-h/2+.03+R,1.5)):
        for i in range(7): a=pi*(a0+i/12); pts.append((cx+R*math.cos(a),cy+R*math.sin(a)))
    g.prism(pts,0,.045,CONC,.985,.012); g.prism([(x*.94,y*.92) for x,y in pts],.045,.062,CONC,.99,.006)
    for _ in range(int(w*h*5)):  # rubble and sand drift at the edge
        k=r.randrange(len(pts)); x,y=pts[k]; x*=r.uniform(.99,1.02); y*=r.uniform(.99,1.02); g.ball((x,y,.008),r.uniform(.008,.022),WALL,(1.2,1,.7),7)
def flare(r0,r1,r2,h,n=14): # hyperboloid profile
    return [(r0+(r1-r0)*math.sin(min(1,u/.72)*pi/2) if u<.72 else r1+(r2-r1)*((u-.72)/.28)**1.5,h*u) for u in [i/n for i in range(n+1)]]
def tower(g,x,y,r0,r1,r2,h,m=WALL,nr=12,z=.06):
    P=flare(r0,r1,r2,h); g.lathe((x,y,z),P+[(r2*.93,h),(r1*.9,h*.75)],m,48); g.cyl((x,y,z+h*.80),r1*.93,.01,BLK,bev=0)
    for i in range(nr):
        a=2*pi*i/nr; g.pipe([(x+q*1.015*math.cos(a),y+q*1.015*math.sin(a),z+zz) for q,zz in P[::2]],.0085,IRON)
    return P
def band(g,x,y,z,P,u0,u1,m=TEAM,grow=.012):
    H=P[-1][1]; q=[(r+grow,zz) for r,zz in P if u0*H-1e-6<=zz<=u1*H+1e-6]; g.lathe((x,y,z),[(q[0][0]-grow*1.5,q[0][1])]+q+[(q[-1][0]-grow*1.5,q[-1][1])],m,48)
def gunpost():
    g=G('gunpost'); g.lathe((0,0,0),[(.47,0),(.47,.03),(.44,.05),(.39,.06),(.33,.10),(.275,.19),(.25,.29),(.262,.325),(.262,.345),(.0,.345)],CONC,48)
    for i in range(8):
        a=pi/8+i*pi/4; c,s=math.cos(a),math.sin(a); g.pipe([(c*q,s*q,z) for q,z in((.43,.05),(.355,.10),(.30,.19),(.272,.31))],.026,IRON); g.ball((c*.43,s*.43,.05),.040,STEEL,(1,1,.7),14)
    P=[(.42,.055),(.36,.09)]; g.lathe((0,0,.0),[(.275,.205),(.288,.21),(.274,.262),(.262,.264)],TEAM,48); g.lathe((0,0,0),[(.245,.34),(.265,.352),(.265,.372),(.24,.38),(0,.38)],IRON,40)
    g.box((-.335,-.0,.13),(.05,.13,.15),IRON,.85,.012,(0,.35,0)); 
    t=G('gunpost_head'); D=[(-.27,.08,.45,.05,.05,2.3),(-.20,.170,.45,.115,.075,2.4),(-.05,.215,.45,.155,.075,2.2),(.09,.190,.45,.130,.07,2.1),(.18,.12,.45,.08,.06,2.1),(.23,.04,.45,.03,.03,2.0)]
    loft(t,D,TEAM,36); ribs(t,D,(-.13,.04),IRON,.005,.014,n=36); 
    for sx in(-1,1):
        t.ball((sx*.075,.165,.46),.05,IRON,(.9,1.1,.9)); t.tube((sx*.075,.18,.462),(sx*.075,.40,.468),.030,ARM,18,.85); t.tube((sx*.075,.38,.468),(sx*.075,.66,.476),.017,STEEL,16,.9); t.cyl((sx*.075,.655,.476),.025,.06,IRON,'y',16); t.cyl((sx*.075,.688,.477),.011,.005,BLK,'y',10,bev=0)
        t.lathe((0,0,0),[(.001,-.055),(.075,-.05),(.085,-.02),(.085,.02),(.075,.05),(.001,.055)],ARM,24); o=t.o[-1]; o.location=(sx*.225,-.09,.46); o.rotation_euler=(0,pi/2,0); t.pipe([(sx*.225,-.02,.52),(sx*.19,.06,.56),(sx*.12,.14,.52)],.014,COP)
    t.lathe((-.05,-.07,.585),[(.05,0),(.052,.02),(.035,.036),(.001,.04)],STEEL,22); t.ball((.09,.03,.575),.028,GLASS,(1,1.2,.8),14); t.tube((.12,-.2,.5),(.135,-.24,.80),.004,IRON,6); return g,t
def powerplant():
    g=G('powerplant'); pad(g,2,2,1)
    P=tower(g,-.42,.40,.40,.235,.285,1.12,nr=14); band(g,-.42,.40,.06,P,.50,.66)
    P=tower(g,.40,.52,.31,.185,.225,.86,nr=12); band(g,.40,.52,.06,P,.50,.66)
    for x,y,r in((-.42,.40,.40),(.40,.52,.31)):
        g.lathe((x,y,.06),[(r*1.09,0),(r*1.09,.05),(r*1.0,.07)],IRON,40)
        for i in range(16): a=2*pi*i/16; g.box((x+r*1.02*math.cos(a),y+r*1.02*math.sin(a),.115),(.03,.05,.09),BLK,bev=0,rot=(0,0,a))
    # turbine: ribbed shell with a glowing throat
    T=[(-.70,.06,.10,.10,0,2.1),(-.62,.20,.07,.27,0,2.2),(-.40,.265,.06,.37,0,2.1),(-.05,.255,.06,.35,0,2.1),(.25,.215,.06,.29,0,2.1),(.52,.13,.06,.18,0,2.1),(.60,.05,.06,.07,0,2.1)]
    T=[(t+.10,w,z,u,d,s) for t,w,z,u,d,s in T]; loft(g,T,ARM,40,'x',x0=-.36); ribs(g,T,(-.42,-.26,-.10,.06,.22,.38),IRON,.012,.022,'x',40,-.36)
    TT=[(-.247,.268,.06,.378,0,2.1),(-.18,.270,.06,.376,0,2.1),(-.113,.267,.06,.372,0,2.1)]; loft(g,TT,TEAM,40,'x',x0=-.36)
    g.lathe((0,0,0),[(.0,.0),(.10,.0),(.115,.02),(.15,.05),(.165,.03),(.165,-.05)],STEEL,32); o=g.o[-1]; o.location=(-.535,-.36,.20); o.rotation_euler=(0,-pi/2,0)
    g.cyl((-.572,-.36,.20),.098,.012,HOT,'x',28,bev=0)
    for i in range(9): a=2*pi*i/9; g.box((-.582,-.36+math.cos(a)*.052,.20+math.sin(a)*.052),(.008,.022,.10),IRON,bev=0,rot=(a-pi/2,0,0))
    # steam mains
    g.pipe([(-.30,-.20,.36),(-.34,-.02,.44),(-.36,.10,.40)],.045,RUST,IRON); g.pipe([(.22,-.22,.30),(.34,.05,.36),(.38,.24,.28)],.040,RUST,IRON); g.pipe([(.62,-.36,.10),(.78,-.30,.10),(.80,.10,.10),(.66,.38,.12)],.028,COP,IRON)
    # transformer yard: finned pots with insulators
    for i,(x,y) in enumerate(((.30,-.76),(.55,-.76),(.80,-.70))):
        g.lathe((x,y,.06),[(.085,0),(.095,.02),(.090,.13),(.07,.17),(.0,.185)],TEAM if i==1 else STEEL,24)
        for k in range(10): a=2*pi*k/10; g.box((x+.095*math.cos(a),y+.095*math.sin(a),.13),(.03,.008,.10),IRON,bev=0,rot=(0,0,a))
        g.lathe((x,y,.24),[(.018,0)]+[(.026 if j%2 else .013,.012*j) for j in range(1,9)]+[(.0,.11)],COP,14)
    g.pipe([(.30,-.76,.345),(.42,-.77,.32),(.55,-.76,.345),(.68,-.74,.32),(.80,-.70,.345)],.005,BLK)
    g.lathe((-.76,-.76,.06),[(.12,0),(.125,.10),(.10,.17),(.05,.21),(0,.22)],WALL,30); g.box((-.875,-.76,.12),(.03,.07,.11),IRON,.8,.01); g.ball((-.885,-.76,.20),.014,LAMP,seg=10); g.pipe([(-.68,-.70,.12),(-.56,-.60,.12)],.02,COP)
    g.rail([(-.12,-.88),(.14,-.88)],.06); g.greeble(.62,.86,-.52,-.40,.06,7,3,h=.07); return g
def refinery():
    g=G('refinery'); pad(g,3,2,2)
    def column(x,y,r,h,bands,rings):
        P=[(r*1.18,0),(r*1.18,.04),(r,.07),(r,h*.62),(r*.86,h*.68),(r*.86,h*.92),(r*.62,h*.98),(r*.2,h*1.02),(0,h*1.025)]; g.lathe((x,y,.06),P,STEEL,36)
        for u in bands: g.lathe((x,y,.06+h*u),[(r*.98,0),(r*1.05,.004),(r*1.05,.075),(r*.98,.08)],TEAM,36)
        for u in rings:
            z=.06+h*u; g.lathe((x,y,z),[(r*.9,0),(r*1.42,0),(r*1.42,.014),(r*.9,.014)],IRON,30); n=14; ps=[(x+r*1.38*math.cos(2*pi*i/n),y+r*1.38*math.sin(2*pi*i/n)) for i in range(n+1)]
            for a,b in zip(ps,ps[1:]): g.tube((*a,z+.01),(*a,z+.075),.004,IRON,5); g.tube((*a,z+.075),(*b,z+.075),.004,IRON,5); g.tube((*a,z+.045),(*b,z+.045),.003,IRON,5)
        g.ladder(x-r*1.05,y,.08,.06+h*.9,-1,0,.045)
    column(.98,.52,.15,1.34,(.40,),(.30,.66)); column(.58,.62,.115,1.08,(.44,),(.60,)); column(.26,.66,.095,.86,(.5,),(.66,))
    # flare stack with bracing
    g.lathe((1.31,.74,.06),[(.05,0),(.034,.10),(.026,1.30),(.045,1.36),(.05,1.42),(.036,1.42),(.03,1.38)],RUST,20)
    for a in(0,2.1,4.2): g.tube((1.31+.12*math.cos(a),.74+.12*math.sin(a),.06),(1.31,.74,.80),.006,IRON,6)
    g.lathe((1.31,.74,1.46),[(.026,0),(.040,.05),(.030,.12),(.012,.19),(0,.24)],HOT,14)
    # ore dome: ribbed shell, back left
    P=[(.40,0),(.405,.16),(.385,.30),(.33,.43),(.23,.53),(.12,.585),(0,.60)]; g.lathe((-.96,.46,.06),P,WALL,48)
    for i in range(12): a=2*pi*i/12; g.pipe([(-.96+q*1.01*math.cos(a),.46+q*1.01*math.sin(a),.06+z) for q,z in P[:-1]],.013,IRON)
    g.lathe((-.96,.46,.06),[(.402,.17),(.418,.175),(.408,.265),(.392,.27)],TEAM,48); g.lathe((-.96,.46,.62),[(.14,0),(.15,.03),(.11,.08),(.11,.12),(.13,.13),(.10,.15),(0,.155)],STEEL,28)
    # conveyor gallery: curved tube
    C=[(-.78,.085,.62,.075,.06,2.4),(-.45,.085,.60,.075,.06,2.4),(-.10,.085,.52,.075,.06,2.4),(.12,.085,.44,.075,.06,2.4)]; loft(g,C,ARM,24,'x',x0=.44); ribs(g,C,(-.62,-.44,-.26,-.08),IRON,.007,.014,'x',24,.44)
    for x in(-.44,-.10): g.tube((x-.05,.40,.06),(x,.44,.54),.014,IRON,8); g.tube((x+.05,.50,.06),(x,.44,.54),.014,IRON,8)
    # furnace: round kiln with glowing ports
    K=[(.27,0),(.285,.10),(.275,.26),(.235,.37),(.15,.44),(.10,.47),(.10,.56),(.12,.58),(.08,.58)]; g.lathe((.22,.16,.06),K,RUST,44)
    for i in range(10): a=2*pi*i/10+.3; g.pipe([(.22+q*1.012*math.cos(a),.16+q*1.012*math.sin(a),.06+z) for q,z in K[:5]],.011,IRON)
    for a in(-2.95,-2.30,-1.66,-1.02): c,s=math.cos(a),math.sin(a); g.lathe((0,0,0),[(.040,-.01),(.050,.012),(.040,.02),(.034,.006)],IRON,18); o=g.o[-1]; o.location=(.22+.282*c,.16+.282*s,.21); o.rotation_euler=(0,pi/2,a); g.ball((.22+.270*c,.16+.270*s,.21),.036,HOT,(.5 if abs(c)>.7 else 1,.5 if abs(s)>.7 else 1,1),14)
    # pressure spheres on legs, front right
    for x,y,r in((.78,-.46,.215),(1.20,-.30,.175)):
        z=.06+r*1.28; g.ball((x,y,z),r,STEEL,seg=40); g.lathe((x,y,z),[(r*1.0,-.030),(r*1.035,-.026),(r*1.035,.026),(r*1.0,.030)],TEAM,40)
        for i in range(8): a=2*pi*(i+.5)/8; g.tube((x+r*1.02*math.cos(a),y+r*1.02*math.sin(a),.06),(x+r*.97*math.cos(a),y+r*.97*math.sin(a),z),.012,IRON,8)
        g.lathe((x,y,z+r*.97),[(.045,0),(.045,.03),(.02,.045),(.02,.07),(0,.072)],IRON,16)
    # piping
    g.pipe([(.78,-.46,.62),(.80,-.10,.62),(.60,.10,.52),(.40,.16,.48)],.024,COP,IRON); g.pipe([(1.20,-.30,.55),(1.22,.10,.55),(1.05,.38,.55)],.024,COP,IRON); g.pipe([(.98,.52,1.42),(.80,.60,1.46),(.62,.62,1.20)],.028,RUST,IRON); g.pipe([(.58,.62,1.18),(.42,.66,1.10),(.28,.66,.96)],.022,RUST,IRON); g.pipe([(.26,.55,.30),(.24,.36,.30)],.03,COP,IRON)
    for y in(-.12,-.06,.0): g.pipe([(.52,y,.10),(1.05,y,.10),(1.36,y-.10,.10),(1.36,y-.56,.10)],.017,RUST if y else COP,IRON)
    # unloading bay: sunken round-ended dock
    A=[(-1.32+.0,-.84),(-.30,-.84)]+[(-.30+.31*math.sin(pi*i/10),-.53-.31*math.cos(pi*i/10)) for i in range(1,10)]+[(-.30,-.22),(-1.32,-.22)]; g.prism(A,.055,.075,BLK,1,.004); g.prism([(x*.96-.03,y*.92-.04) for x,y in A],.07,.082,IRON,1,.003)
    for i in range(9): g.box((-1.24+i*.115,-.835,.084),(.055,.030,.006),HAZ,bev=0,rot=(0,0,.5)); g.box((-1.24+i*.115,-.225,.084),(.055,.030,.006),HAZ,bev=0,rot=(0,0,.5))
    for x in(-1.28,-.76,-.24):
        g.pipe([(x,-.86,.06),(x,-.88,.30),(x,-.78,.43),(x,-.53,.49),(x,-.28,.43),(x,-.18,.30),(x,-.20,.06)],.020,STEEL); g.ball((x,-.53,.485),.03,LAMP,(1,1,.6),12)
    v=[];f=[];n=10
    for i in range(n+1): a=pi*(.50+.40*i/n); v+=[(-1.30,-.53+.36*-math.cos(a)*1.0,.12+.385*math.sin(a)),(-.22,-.53+.36*-math.cos(a),.12+.385*math.sin(a))]
    for i in range(n): f.append((2*i,2*i+1,2*i+3,2*i+2))
    o=g.add(v,f,TEAM,0,smooth=1); mo=o.modifiers.new('s','SOLIDIFY'); mo.thickness=.012
    g.pipe([(-.96,.08,.34),(-.94,-.10,.40),(-.92,-.20,.34)],.055,RUST,IRON); g.greeble(-.40,.04,-.78,-.50,.06,0,5); g.lathe((.18,-.62,.06),[(.13,0),(.13,.20),(.11,.26),(.05,.30),(0,.305)],STEEL,30); g.lathe((.18,-.62,.06),[(.129,.08),(.138,.085),(.138,.135),(.129,.14)],TEAM,30); g.lathe((.42,-.76,.06),[(.085,0),(.085,.14),(.06,.19),(0,.205)],RUST,24); return g
def works():
    g=G('works'); pad(g,3,2,3)
    # great ribbed vault along x, arched mouth on the left end facing the camera
    n=26; X0,X1=-.62,1.28; R=.52; yc=.36
    arch=lambda q:[(yc-q*R*math.cos(pi*i/n)*1.0,.06+q*(.80)*max(0,math.sin(pi*i/n))**.72) for i in range(n+1)]
    def shell(x0,x1,q,m,th=.03):
        A=arch(q); v=[(x,y,z) for x in(x0,x1) for y,z in A]; k=n+1; f=[(i,i+1,k+i+1,k+i) for i in range(n)]; o=g.add(v,f,m,0,smooth=1); mo=o.modifiers.new('s','SOLIDIFY'); mo.thickness=th; return o
    N=6; w=(X1-X0)/N
    for i in range(N): x=X0+i*w; shell(x,x+w*.98,1.0+.022*(i%2),TEAM if i in(1,3) else ARM); g.pipe([(x,y,z) for y,z in arch(1.05)[::2]],.022,IRON)
    g.pipe([(X1,y,z) for y,z in arch(1.05)[::2]],.026,IRON); g.prism([(X1-.03,yc-R),(X1,yc-R),(X1,yc+R),(X1-.03,yc+R)],.06,.10,IRON)
    A=arch(.97); g.add([(X1-.02,y,z) for y,z in A],[tuple(range(len(A)))],WALL,0)
    # dark interior with half-raised segmented door
    A=arch(.95); g.add([(X0+.20,y,z) for y,z in A],[tuple(range(len(A)))],BLK,0); g.box((X0+.10,yc,.066),(.24,.92,.012),IRON,bev=0)
    for k in range(4): z=.52+k*.085; hw=R*.93*math.cos(math.asin(min(1,((z-.06)/.80)**(1/.72)))); g.box((X0+.05,yc,z),(.03,2*hw,.078),STEEL,bev=.008)
    for y in(yc-.20,yc+.20): g.ball((X0+.18,y,.42),.028,LAMP,seg=12)
    g.pipe([(X0-.02,y,z) for y,z in arch(1.02)[::1]],.026,STEEL); 
    # roof spine: vents and fans
    for i in range(3): x=X0+.48+i*.52; g.lathe((x,yc,.86),[(.15,-.06),(.14,.0),(.12,.03)],IRON,28); g.fan((x,yc,.885),.115)
    for i in range(2): x=X0+.74+i*.52; g.lathe((x,yc,.85),[(.05,0),(.05,.10),(.075,.13),(.06,.17),(0,.19)],RUST,20)
    # side workshops: two half-domes on the visible long side
    for x,r in((-.02,.27),(.58,.27),(1.10,.20)):
        P=[(r,0),(r*1.01,.10),(r*.95,.20),(r*.76,.30),(r*.45,.365),(0,.385)]; g.lathe((x,-.24,.06),P,WALL if r>.25 else STEEL,40)
        for i in range(10): a=2*pi*i/10+.15; g.pipe([(x+q*1.012*math.cos(a),-.24+q*1.012*math.sin(a),.06+z) for q,z in P[:-1]],.010,IRON)
        g.lathe((x,-.24,.06),[(r*1.0,.115),(r*1.035,.12),(r*1.0,.185),(r*.965,.19)],TEAM,40); g.lathe((x,-.24,.44),[(.06,-.02),(.06,.03),(.035,.05),(0,.055)],IRON,18)
        a=-1.95; c,s=math.cos(a),math.sin(a); g.box((x+c*r,-.24+s*r,.135),(.03,.11,.15),IRON,.9,.012,(0,0,a)); g.ball((x+c*r*1.05,-.24+s*r*1.05,.245),.015,LAMP,seg=10)
    # smokestacks
    for x,h in((.30,1.02),(.86,1.16)): g.lathe((x,.80,.06),[(.10,0),(.085,.12),(.065,h*.9),(.082,h*.93),(.082,h),(.06,h),(.055,h*.95)],RUST,26); g.lathe((x,.80,.06+h*.74),[(.069,0),(.078,.004),(.076,.09),(.066,.094)],TEAM,26)
    # forecourt with curved jib crane
    g.prism([(-1.34,-.10),(-.66,-.16),(-.66,.88),(-1.34,.82)],.058,.070,IRON,1,.004)
    for i in range(8): g.box((-1.27+i*.085,-.10,.074),(.045,.026,.006),HAZ,bev=0,rot=(0,0,.5)); g.box((-1.27+i*.085,.80,.074),(.045,.026,.006),HAZ,bev=0,rot=(0,0,.5))
    cx,cy=-.86,-.58; g.lathe((cx,cy,.06),[(.17,0),(.165,.05),(.10,.10),(.075,.24),(.085,.30),(.11,.33),(.11,.37),(0,.375)],STEEL,32); g.lathe((cx,cy,.06),[(.112,.325),(.122,.33),(.122,.365),(.112,.37)],TEAM,32)
    B=[(cx+.10,cy-.10,.46),(cx,cy,.60),(cx-.10,cy+.16,.78),(cx-.17,cy+.38,.86),(cx-.21,cy+.62,.84)]
    g.pipe(B,.020,HAZ); g.pipe([(x+.02,y+.02,z-.07*(1-i/5)) for i,(x,y,z) in enumerate(B)],.014,IRON)
    for (a,b) in zip(B,B[1:]): g.tube(a,(b[0]+.02,b[1]+.02,b[2]-.05),.007,IRON,6)
    g.ball((cx+.11,cy-.11,.45),.075,IRON,(1,1,.8)); g.ball((cx+.03,cy+.05,.50),.055,GLASS,(1,1,1),18); hx,hy,hz=B[-1]; g.tube((hx,hy,hz),(hx,hy,.42),.005,BLK,6); g.lathe((hx,hy,.34),[(0,0),(.045,.02),(.05,.06),(.02,.09),(0,.09)],HAZ,18)
    # stores
    for x,y,r,h,m in((-.32,-.72,.085,.20,RUST),(-.13,-.76,.085,.20,TEAM),(-.23,-.56,.085,.24,STEEL),(.22,-.74,.07,.13,COP),(.38,-.76,.07,.13,RUST)): g.lathe((x,y,.06),[(r,0),(r*1.04,h*.1),(r,h*.2),(r,h*.45),(r*1.04,h*.5),(r,h*.55),(r,h*.9),(r*.8,h),(0,h*1.01)],m,24)
    g.pipe([(.58,-.72,.13),(1.30,-.72,.13)],.05,ARM,IRON); g.pipe([(.60,-.61,.13),(1.28,-.61,.13)],.05,RUST,IRON); g.pipe([(.60,-.665,.215),(1.28,-.665,.215)],.05,STEEL,IRON); g.pipe([(1.10,-.24,.50),(1.20,.0,.56),(1.20,.10,.62)],.030,COP,IRON); return g
