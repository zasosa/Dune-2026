"""Renders sprite passes. Usage: HOUSE=karvoss python render3.py OUT name[:frames] ...   Then post3.py paints and inks them."""
import sys,os,time; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from models4 import *

OUT=sys.argv[1]; os.makedirs(OUT,exist_ok=True); PX=120/math.sqrt(2); SS=2; BIG=1.28   # vehicles are drawn a little over scale so they read next to the buildings
S.render.engine='CYCLES'; S.cycles.device='CPU'; S.cycles.samples=int(os.environ.get('SP','10')); S.cycles.max_bounces=0; S.cycles.use_denoising=False; S.cycles.use_adaptive_sampling=False; S.cycles.pixel_filter_type='BOX'; S.render.film_transparent=True; S.render.use_persistent_data=True; S.view_settings.view_transform='Raw'
v=S.view_layers[0]; v.use_pass_z=v.use_pass_normal=v.use_pass_diffuse_color=v.use_pass_diffuse_direct=v.use_pass_emit=v.use_pass_object_index=v.use_pass_material_index=v.use_pass_ambient_occlusion=True
S.render.image_settings.media_type='MULTI_LAYER_IMAGE'; S.render.image_settings.file_format='OPEN_EXR_MULTILAYER'; S.render.image_settings.color_depth='32'
w=bpy.data.worlds.new('w'); S.world=w; w.use_nodes=True; w.node_tree.nodes['Background'].inputs[1].default_value=0; w.light_settings.distance=.35
l=bpy.data.lights.new('s','SUN'); l.energy=3.14159; l.angle=.01; lo=bpy.data.objects.new('s',l); S.collection.objects.link(lo); lo.rotation_euler=Vector((-1,-.42,1.15)).to_track_quat('Z','Y').to_euler()
c=bpy.data.cameras.new('c'); c.type='ORTHO'; co=bpy.data.objects.new('c',c); S.collection.objects.link(co); S.camera=co; co.rotation_euler=(pi/3,0,-pi/4); c.sensor_fit='HORIZONTAL'
fm=mat('floor',(.5,.5,.5),wear=0,grime=0); fm.pass_index=0; me=bpy.data.meshes.new('fl'); me.from_pydata([(-9,-9,0),(9,-9,0),(9,9,0),(-9,9,0)],[],[(0,1,2,3)]); fl=bpy.data.objects.new('fl',me); S.collection.objects.link(fl); me.materials.append(fm)
# name: builder, canvas in game pixels, pixels from centre up to the ground point, kind
CAT=dict(tank=(lambda:tank(),(120,100),10,'turret'),salvo=(lambda:salvo(),(120,110),14,'turret'),hauler=(lambda:hauler(),(140,120),10,'veh'),raidcar=(lambda:raidcar(),(100,90),8,'veh'),mobileyard=(lambda:mobileyard(),(140,124),14,'veh'),
 trooper=(trooper,(48,52),9,'inf'),lancer=(lancer,(48,52),9,'inf'),gunpost=(lambda:gunpost(),(110,100),14,'post'),rocketpost=(lambda:rocketpost(),(110,100),14,'post'),
 powerplant=(lambda:powerplant(),(160,150),32,'bld'),barracks=(lambda:barracks(),(160,150),30,'bld'),outpost=(lambda:outpost(),(160,150),32,'bld'),yard=(lambda:yard(),(230,200),34,'bld'),refinery=(lambda:bay(refinery()),(260,220),40,'bld'),works=(lambda:bay(works()),(260,220),36,'bld'),
 spire0=(lambda:spire(0),(80,90),22,'bld'),spire1=(lambda:spire(1),(80,90),22,'bld'),spire2=(lambda:spire(2),(80,100),30,'bld'))
def bay(g):   # long buildings are 4x3 and open towards +X, where the engine docks and exits
    from mathutils import Matrix
    g.e.matrix_world=Matrix(((0,1.33,0,0),(1.33,0,0,0),(0,0,1.18,0),(0,0,0,1))); return g
def shot(p): S.render.filepath=os.path.join(OUT,p+'.exr'); bpy.ops.render.render(write_still=True)
for a in sys.argv[2:]:
    n,_,k=a.partition(':'); mk,(W,H),up,kind=CAT[n]; t0=time.time()
    if kind=='inf' and not k:   # stand 0-7, walk 8-55, fire 56-71, fall 72-77
        S.render.resolution_x=W*2*SS; S.render.resolution_y=H*2*SS; c.ortho_scale=W*2/PX/(BIG if kind in("veh","turret") else 1); co.location=co.rotation_euler.to_matrix()@Vector((0,up*2/PX,20))
        for ps in ['stand']+list(range(6)):
            g=mk(ps)
            for q,o in enumerate(g.o): o.pass_index=q+1
            for f in range(8):
                r=-pi/4+f*pi/4; g.e.rotation_euler=(0,0,r); shot(f'{n}_{f if ps=="stand" else 8+f*6+ps:02d}')
                if ps=='stand':
                    for q in(0,1): g.e.location=Vector((math.sin(r),-math.cos(r),0))*(.02*(1-q)); shot(f'{n}_{56+f*2+q:02d}')
                    g.e.location=(0,0,0)
            if ps=='stand':
                for q in range(6): g.e.rotation_euler=(-1.5*min(1,q/4),0,-pi/4+2*pi*.35); g.e.location=(0,0,.03*min(1,q/4)); shot(f'{n}_{72+q}')
            g.show(False)
        print('DONE',n,round(time.time()-t0,1),flush=True); continue
    g=mk(); g=list(g) if isinstance(g,tuple) else [g]; idx=1
    for x in g:
        for o in x.o: o.pass_index=idx; idx+=1
    S.render.resolution_x=W*2*SS; S.render.resolution_y=H*2*SS; c.ortho_scale=W*2/PX/(BIG if kind in("veh","turret") else 1); co.location=co.rotation_euler.to_matrix()@Vector((0,up*2/PX,20))
    N={'bld':1,'inf':8}.get(kind,32); fr=[int(q) for q in k.split(',')] if k else range(N)
    for i in fr:
        # Frame 0 looks straight up the screen. Vehicles run clockwise; infantry and post turrets run the other way.
        ang=-pi/4-i*2*pi/N if kind in('veh','turret') else -pi/4+i*2*pi/N
        if kind=='turret':
            for x in g: x.e.rotation_euler=(0,0,ang)
            g[1].show(False); shot(f'{n}_b{i:02d}'); g[1].show(True); g[0].show(False); shot(f'{n}_t{i:02d}'); g[0].show(True)
        elif kind=='post': 
            g[1].e.rotation_euler=(0,0,ang); g[0].show(False); shot(f'{n}_t{i:02d}'); g[0].show(True)
            if i==fr[0]: g[1].show(False); shot(f'{n}'); g[1].show(True)
        elif kind=='bld': shot(n)
        else: g[0].e.rotation_euler=(0,0,ang); shot(f'{n}_{i:02d}')
    for x in g: x.show(False)
    print('DONE',n,round(time.time()-t0,1),flush=True)
