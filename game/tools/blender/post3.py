"""Paints and inks render3.py passes: flat colour x stepped light, dark outline, inner contour lines."""
import numpy as np, OpenEXR
from PIL import Image
from scipy.ndimage import maximum_filter, minimum_filter, gaussian_filter
TEAMS={'tiraun':(.13,.56,.60),'karvoss':(.47,.17,.16),'ixemar':(.36,.24,.46),'veydran':(.42,.74,.22)}
def srgb(x): x=np.clip(x,0,1); return np.where(x<.0031308,x*12.92,1.055*x**(1/2.4)-.055)
def load(p):
    out={}
    for part in OpenEXR.File(p,separate_channels=True).parts:
        for k,c in part.channels.items(): out['.'.join(k.split('.')[1:]) or k]=np.asarray(c.pixels,np.float32)
    return out
def paint(p,team=None,ss=2,ink=1.0):
    e=load(p); g=lambda n,ch: np.stack([e[f'{n}.{c}'] for c in ch],-1)
    mat=np.rint(e['Material Index.X'] if 'Material Index.X' in e else e['IndexMA.X']); ob=np.rint(e['Object Index.X'] if 'Object Index.X' in e else e['IndexOB.X']); z=e.get('Depth.Z',e.get('Depth.V')); n=g('Normal','XYZ'); key=[k[:-2] for k in e]
    dc=g('Diffuse Color' if 'Diffuse Color' in key else 'DiffCol','RGB'); dd=g('Diffuse Direct' if 'Diffuse Direct' in key else 'DiffDir','RGB').mean(-1); em=g('Emission' if 'Emission' in key else 'Emit','RGB'); ao=g('Ambient Occlusion' if 'Ambient Occlusion' in key else 'AO','RGB').mean(-1)
    obj=mat>.5; lum=gaussian_filter(np.nan_to_num(dd),.8); L=np.full(lum.shape,.50)
    for t,a in((.16,.24),(.52,.20),(.86,.16)): L+=a*np.clip((lum-t)/.07+.5,0,1)
    L*=.74+.26*np.clip(ao*1.5-.15,0,1); rgb=srgb(dc); tm=(mat==1)&obj; 
    if team: 
        base=srgb(np.full(3,.40)).mean(); rgb=np.where(tm[...,None],np.array(TEAMS[team])*(rgb.mean(-1,keepdims=True)/base),rgb)
    shade=np.stack([L,L*.975+.0,L*.94+.05],-1); rgb=rgb*shade*1.10; top=np.clip((n[...,2]-.55)/.4,0,1)*(lum>.7); rgb=rgb+(top*.055)[...,None]; glow=mat>=0; em_on=np.isin(mat,EMIT)&obj; rgb=np.where(em_on[...,None],srgb(dc)*.0+srgb(em if em.max()>0 else dc),rgb)
    # ink: silhouette, depth steps, creases, part borders
    d=np.where(obj,z,40.); step=maximum_filter(d,3)-minimum_filter(d,3); sil=maximum_filter(obj,5)&~obj; dep=(step>.055)&obj
    cr=np.zeros(obj.shape); 
    for ax in(0,1): cr=np.maximum(cr,1-(n*np.roll(n,1,ax)).sum(-1))
    crease=(cr>.30)&obj; idd=np.where(obj,ob,0); part=(maximum_filter(idd,3)!=minimum_filter(idd,3))&obj; near=gaussian_filter((dep|sil).astype(float),2)
    k=np.maximum(np.maximum(dep*.92,part*.62*ink),crease*.50*ink); k=np.clip(gaussian_filter(k.astype(float),.55)*1.25,0,.94)[...,None]; inkc=np.array([.055,.035,.04]); rgb=rgb*(1-k)+inkc*k
    halo=gaussian_filter(np.where(em_on[...,None],rgb,0),(5,5,0)); rgb=rgb+halo*.45*(~em_on)[...,None]
    a=obj.astype(float); s=np.clip(gaussian_filter(sil.astype(float),.6)*1.2,0,1)*(~obj); rgb=np.where(obj[...,None],rgb,inkc); a=np.maximum(a,s); shd=(~obj)&(np.nan_to_num(dd)<.35)
    def down(x): h,w=x.shape[:2]; return x.reshape(h//ss,ss,w//ss,ss,-1).mean((1,3))
    A=down(a); q=down(rgb*a[...,None])/np.maximum(A,1e-4); return np.clip(q,0,1),A[...,0],down(tm.astype(float))[...,0],down((em_on).astype(float))[...,0],down(shd.astype(float))[...,0]
EMIT=[]
def set_emit(ix): EMIT[:]=ix
def image(q,A,shd=None):
    if shd is not None: s=np.clip(shd,0,1)*.42*(1-A); al=A+s; q=q*(A/np.maximum(al,1e-4))[...,None]+np.array([.08,.03,.02])*(s/np.maximum(al,1e-4))[...,None]; A=al
    return Image.fromarray((np.concatenate([q,A[...,None]],-1)*255+.5).clip(0,255).astype(np.uint8),'RGBA')
