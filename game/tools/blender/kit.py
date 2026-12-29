import bpy, math, random, bmesh
from mathutils import Matrix, Vector
for o in list(bpy.data.objects): bpy.data.objects.remove(o)
S=bpy.context.scene; MASK={}; pi=math.pi
import os
HOUSE=os.environ.get('HOUSE','karvoss')
def mat(name,col,var=.10,panel=0,team=False,emit=0,wear=.35,grime=.35,**_):
    """Flat painted colour with panel seams, chipped edges and grime. Light and ink are added afterwards in post3.py."""
    m=bpy.data.materials.new(name); m.use_nodes=True; m.pass_index=len(MASK)+1; t=m.node_tree; N=t.nodes; L=t.links.new; b=N['Principled BSDF']; b.inputs['Roughness'].default_value=1; b.inputs['Specular IOR Level'].default_value=0
    e=bpy.data.materials.new(name+'_mask'); e.use_nodes=True; q=e.node_tree; q.nodes.clear(); em=q.nodes.new('ShaderNodeEmission'); o=q.nodes.new('ShaderNodeOutputMaterial')
    em.inputs[0].default_value=(float(team),float(bool(emit)),0,1); q.links.new(em.outputs[0],o.inputs[0]); MASK[m]=e; b.inputs['Base Color'].default_value=(*col,1)
    if emit: return m
    def M(op,x,y=None,z=None):
        n=N.new('ShaderNodeMath'); n.operation=op
        for i,k in enumerate((x,y,z)):
            if k is None: continue
            if isinstance(k,(int,float)): n.inputs[i].default_value=k
            else: L(k,n.inputs[i])
        return n.outputs[0]
    def noise(vec,scale,det,lo,hi):
        n=N.new('ShaderNodeTexNoise'); n.inputs['Scale'].default_value=scale; n.inputs['Detail'].default_value=det; L(vec,n.inputs['Vector']); r=N.new('ShaderNodeMapRange'); r.inputs[1].default_value=lo; r.inputs[2].default_value=hi; L(n.outputs[0],r.inputs[0]); return r.outputs[0]
    def mix(f,x,y):
        n=N.new('ShaderNodeMix'); n.data_type='RGBA'; L(f,n.inputs[0]); L(x,n.inputs[6]); n.inputs[7].default_value=(*y,1); return n.outputs[2]
    tc=N.new('ShaderNodeTexCoord'); oi=N.new('ShaderNodeObjectInfo'); ge=N.new('ShaderNodeNewGeometry'); off=N.new('ShaderNodeVectorMath'); off.operation='SCALE'; off.inputs[0].default_value=(7.,13.,5.); L(oi.outputs['Random'],off.inputs['Scale'])
    ad=N.new('ShaderNodeVectorMath'); L(tc.outputs['Object'],ad.inputs[0]); L(off.outputs[0],ad.inputs[1]); P=ad.outputs[0]
    sc=N.new('ShaderNodeVectorMath'); sc.operation='SCALE'; sc.inputs[0].default_value=col; L(M('ADD',1-var/2,M('MULTIPLY',M('SNAP',noise(P,5,2,.35,.65),.34),var)),sc.inputs['Scale']); c=sc.outputs[0]
    dark=tuple(k*.42 for k in col); lite=tuple(min(1,k*1.55+.05) for k in col)
    if grime:
        c=mix(M('MULTIPLY',M('MULTIPLY',noise(P,8,4,.56,.60),noise(P,2.2,2,.45,.55)),grime),c,(.21,.085,.035))
    if wear:
        bv=N.new('ShaderNodeBevel'); bv.samples=4; bv.inputs[0].default_value=.013; d=N.new('ShaderNodeVectorMath'); d.operation='DOT_PRODUCT'; L(bv.outputs[0],d.inputs[0]); L(ge.outputs['True Normal'],d.inputs[1])
        c=mix(M('MULTIPLY',M('LESS_THAN',d.outputs['Value'],.965),M('MULTIPLY',noise(P,9,2,.36,.42),wear)),c,lite)
    if panel:
        sp=N.new('ShaderNodeSeparateXYZ'); L(tc.outputs['Object'],sp.inputs[0]); sn=N.new('ShaderNodeSeparateXYZ'); L(tc.outputs['Normal'],sn.inputs[0]); ln=None
        for ax in range(3):
            d=M('ABSOLUTE',M('SUBTRACT',M('FRACT',M('ADD',M('MULTIPLY',sp.outputs[ax],float(panel)),.31)),.5)); h=M('MULTIPLY',M('LESS_THAN',d,.0045*panel),M('LESS_THAN',M('ABSOLUTE',sn.outputs[ax]),.6)); ln=h if ln is None else M('MAXIMUM',ln,h)
        c=mix(M('MULTIPLY',ln,.8),c,dark)
    L(c,b.inputs['Base Color']); return m
# Each house has its own hull, trim and glow. TEAM is grey here and takes the player's colour in the engine.
PAL=dict(tiraun=dict(hull=(.52,.33,.18),wall=(.60,.40,.24),steel=(.33,.29,.24),iron=(.12,.10,.09),trim=(.46,.20,.07),conc=(.42,.36,.27),lamp=(1,.62,.20),hot=(1,.45,.10),glass=(.05,.26,.28)),
 karvoss=dict(hull=(.105,.105,.115),wall=(.085,.082,.09),steel=(.24,.24,.25),iron=(.055,.052,.055),trim=(.30,.16,.10),conc=(.165,.15,.145),lamp=(1,.36,.05),hot=(1,.22,.02),glass=(1,.33,.04)),
 ixemar=dict(hull=(.70,.63,.49),wall=(.62,.55,.42),steel=(.38,.39,.42),iron=(.11,.10,.12),trim=(.56,.32,.07),conc=(.40,.37,.31),lamp=(.62,.50,1),hot=(.50,.32,1),glass=(.10,.12,.30)),
 veydran=dict(hull=(.36,.37,.39),wall=(.30,.31,.33),steel=(.42,.43,.45),iron=(.10,.105,.115),trim=(.24,.25,.27),conc=(.36,.36,.31),lamp=(.36,1,.12),hot=(.25,.95,.08),glass=(.05,.07,.08)))[HOUSE]
TEAM=mat('team',(.40,.40,.40),panel=4,team=True); ARM=mat('arm',PAL['hull'],panel=5); STEEL=mat('steel',PAL['steel'],panel=4,grime=.2); IRON=mat('iron',PAL['iron'],wear=.55,grime=.2)
TRK=mat('trk',(.060,.052,.048),wear=.5); BLK=mat('blk',(.016,.014,.016),wear=0,grime=0); CONC=mat('conc',PAL['conc'],panel=2,wear=.5,grime=.15); WALL=mat('wall',PAL['wall'],panel=4)
RUST=mat('rusty',PAL['trim'],wear=.5); COP=mat('cop',PAL['trim'],wear=.6,grime=.15); HAZ=mat('haz',(.62,.36,.04),wear=.2)
GLASS=mat('glass',PAL['glass'],emit=1) if HOUSE=='karvoss' else mat('glass',PAL['glass'],wear=.6,grime=0); ORE=mat('ore',(.86,.22,.03),wear=.6,grime=0,var=.4)
CLOTH=mat('cloth',(.26,.19,.12),wear=0); SKIN=mat('skin',(.50,.28,.17),wear=0,grime=0)
LAMP=mat('lamp',PAL['lamp'],emit=1); HOT=mat('hot',PAL['hot'],emit=1)
class G:
    def __init__(s,name): s.e=bpy.data.objects.new(name,None); S.collection.objects.link(s.e); s.o=[]
    def _o(s,me,m,loc=(0,0,0),rot=(0,0,0),bev=0,seg=2):
        me.materials.append(m); o=bpy.data.objects.new('p',me); S.collection.objects.link(o); o.location=loc; o.rotation_euler=rot; o.parent=s.e
        if bev: b=o.modifiers.new('b','BEVEL'); b.width=bev; b.segments=seg; b.limit_method='ANGLE'
        s.o.append(o); return o
    def add(s,v,f,m,bev=.006,loc=(0,0,0),rot=(0,0,0),smooth=0):
        me=bpy.data.meshes.new('m'); me.from_pydata(v,[],f); bm=bmesh.new(); bm.from_mesh(me); bmesh.ops.recalc_face_normals(bm,faces=bm.faces); bm.to_mesh(me); bm.free()
        if smooth:
            for p in me.polygons: p.use_smooth=len(p.vertices)==4
        return s._o(me,m,loc,rot,bev)
    def prism(s,poly,z0,z1,m,top=1,bev=.006,loc=(0,0,0),rot=(0,0,0),smooth=0,shift=(0,0)):
        n=len(poly); cx=sum(p[0] for p in poly)/n; cy=sum(p[1] for p in poly)/n; t=top if isinstance(top,tuple) else(top,top)
        v=[(x,y,z0) for x,y in poly]+[(cx+(x-cx)*t[0]+shift[0],cy+(y-cy)*t[1]+shift[1],z1) for x,y in poly]
        return s.add(v,[tuple(range(n)),tuple(range(n,2*n))]+[(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)],m,bev,loc,rot,smooth)
    def box(s,c,d,m,top=1,bev=.005,rot=(0,0,0),shift=(0,0)):
        x,y,z=[k/2 for k in d]; return s.prism([(-x,-y),(x,-y),(x,y),(-x,y)],-z,z,m,top,bev,c,rot,0,shift)
    def cyl(s,c,r,h,m,axis='z',n=24,top=1,bev=.004,rot=None):
        R=rot or {'z':(0,0,0),'x':(0,pi/2,0),'y':(-pi/2,0,0)}[axis]; return s.prism([(r*math.cos(2*pi*i/n),r*math.sin(2*pi*i/n)) for i in range(n)],-h/2,h/2,m,top,bev,c,R,1)
    def side(s,poly,x,w,m,bev=.006):
        n=len(poly); v=[(x-w/2,y,z) for y,z in poly]+[(x+w/2,y,z) for y,z in poly]; return s.add(v,[tuple(range(n)),tuple(range(n,2*n))]+[(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)],m,bev)
    def front(s,poly,y,w,m,bev=.006): # poly in (x,z) extruded along y
        n=len(poly); v=[(x,y-w/2,z) for x,z in poly]+[(x,y+w/2,z) for x,z in poly]; return s.add(v,[tuple(range(n)),tuple(range(n,2*n))]+[(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)],m,bev)
    def tube(s,a,b,r,m,n=12,top=1):
        a,b=Vector(a),Vector(b); d=b-a; return s.cyl((a+b)/2,r,d.length,m,n=n,bev=0,top=top,rot=d.to_track_quat('Z','Y').to_euler())
    def pipe(s,pts,r,m,flange=None):
        for a,b in zip(pts,pts[1:]):
            s.tube(a,b,r,m)
            if flange:
                a_,b_=Vector(a),Vector(b); d=(b_-a_); q=d.normalized()
                for k in(.0+r*1.6,d.length-r*1.6): s.tube(a_+q*(k-.006),a_+q*(k+.006),r*1.4,flange)
        for p in pts[1:-1]: s.ball(p,r*1.04,m,seg=12)
    def ball(s,c,r,m,sq=(1,1,1),seg=28):
        bm=bmesh.new(); bmesh.ops.create_uvsphere(bm,u_segments=seg,v_segments=seg//2+2,radius=r); me=bpy.data.meshes.new('s'); bm.to_mesh(me); bm.free()
        for p in me.polygons: p.use_smooth=True
        o=s._o(me,m,c); o.scale=sq; return o
    def lathe(s,c,prof,m,n=36):
        k=len(prof); v=[(r*math.cos(2*pi*i/n),r*math.sin(2*pi*i/n),z) for i in range(n) for r,z in prof]
        f=[(i*k+j,((i+1)%n)*k+j,((i+1)%n)*k+j+1,i*k+j+1) for i in range(n) for j in range(k-1)]; me=bpy.data.meshes.new('l'); me.from_pydata(v,[],f); bm=bmesh.new(); bm.from_mesh(me); bmesh.ops.recalc_face_normals(bm,faces=bm.faces); bm.to_mesh(me); bm.free()
        for p in me.polygons: p.use_smooth=True
        return s._o(me,m,c)
    # detail helpers
    def greeble(s,x0,x1,y0,y1,z,n,seed,mats=None,h=.05,sz=(.03,.11)):
        r=random.Random(seed); mats=mats or [IRON,STEEL,ARM,RUST]
        for _ in range(n):
            a,b=r.uniform(*sz),r.uniform(*sz); x=r.uniform(x0+a/2,x1-a/2); y=r.uniform(y0+b/2,y1-b/2); hh=r.uniform(.25,1)*h
            if r.random()<.22: s.cyl((x,y,z+hh/2),min(a,b)/2,hh,r.choice(mats),n=14)
            else: s.box((x,y,z+hh/2),(a,b,hh),r.choice(mats),r.choice([1,.8]),.003)
    def grille(s,c,w,d,n,along='y',m=IRON):
        s.box(c,(w,d,.014),BLK,bev=0)
        for i in range(n):
            t=(i+.5)/n-.5; s.box((c[0]+(t*w if along=='x' else 0),c[1]+(t*d if along=='y' else 0),c[2]+.010),((w/n*.45 if along=='x' else w),(d/n*.45 if along=='y' else d),.014),m,bev=0,rot=(.5,0,0) if along=='y' else(0,.5,0))
    def fan(s,c,r,m=IRON,blades=7):
        s.lathe(c,[(r*.86,0),(r*.86,.05),(r,.055),(r*1.05,.03),(r*1.08,-.02)],m); s.cyl((c[0],c[1],c[2]-.0),r*.86,.01,BLK,bev=0)
        for i in range(blades): a=2*pi*i/blades; s.box((c[0]+math.cos(a)*r*.45,c[1]+math.sin(a)*r*.45,c[2]+.022),(r*.78,r*.22,.006),STEEL,bev=0,rot=(.45,0,a))
        s.cyl((c[0],c[1],c[2]+.03),r*.16,.03,STEEL,n=14)
    def ladder(s,x,y,z0,z1,nx=0,ny=-1,w=.05):
        tx,ty=-ny,nx
        for k in(-1,1): s.tube((x+tx*w/2*k,y+ty*w/2*k,z0),(x+tx*w/2*k,y+ty*w/2*k,z1),.005,IRON,6)
        for i in range(int((z1-z0)/.04)): z=z0+.02+i*.04; s.tube((x-tx*w/2,y-ty*w/2,z),(x+tx*w/2,y+ty*w/2,z),.004,IRON,6)
    def rail(s,pts,z,h=.07,m=IRON):
        for a,b in zip(pts,pts[1:]):
            L=math.dist(a,b); n=max(1,int(L/.09))
            for i in range(n+1): t=i/n; x,y=a[0]+(b[0]-a[0])*t,a[1]+(b[1]-a[1])*t; s.tube((x,y,z),(x,y,z+h),.0045,m,6)
            for k in(.5,1): s.tube((*a,z+h*k),(*b,z+h*k),.0045,m,6)
    def tracks(s,x,path,w,m=TRK,pitch=.034): # path: closed (y,z) loop
        P=[Vector(p) for p in path]; P.append(P[0]); acc=0
        for a,b in zip(P,P[1:]):
            d=b-a; L=d.length; ang=math.atan2(d.y,d.x); t=acc
            while t<L: p=a+d*(t/L); s.box((x,p.x,p.y),(w,pitch*.78,.022),m,bev=0,rot=(ang,0,0)); t+=pitch
            acc=t-L
    def show(s,v):
        for o in s.o: o.hide_render=not v
def ngon(r,n=8,a=.5,sy=1): return [(r*math.cos(2*pi*(i+a)/n),r*sy*math.sin(2*pi*(i+a)/n)) for i in range(n)]
