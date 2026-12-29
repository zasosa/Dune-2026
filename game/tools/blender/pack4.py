"""Packs sheet buildings (cut.py) and rendered vehicles/infantry into engine pictures. pack4.py RAW OUT HOUSE [names]"""
import sys; HERE=__file__.rsplit('/',1)[0]; sys.path.insert(0,HERE); _a=sys.argv; sys.argv=[_a[0],_a[1]+'/'+_a[3],_a[2],_a[3],'__none__']
exec(open(HERE+'/pack3.py').read().split("for f in sorted(")[0]); import cut, colorsys; ONLY=_a[4:]
from matplotlib.colors import rgb_to_hsv
HUE=dict(karvoss=(.95,.028,.30),tiraun=(.46,.56,.35),ixemar=(.70,.86,.16),veydran=(.22,.38,.30))[HS]
def team(rgb):   # pixels painted in the house's accent colour take the player's colour
    h=rgb_to_hsv(rgb/255.); a,b,s=HUE; H=h[...,0]; k=((H>=a)|(H<=b)) if a>b else ((H>=a)&(H<=b)); lit=h[...,2]>.80; return k&(h[...,1]>s)&~(lit&(h[...,1]>.45))
def despeck(t):   # drops isolated pixels, keeps painted areas
    from scipy.ndimage import uniform_filter, binary_dilation
    return binary_dilation(uniform_filter(t.astype(float),5)>.55,iterations=1)&(uniform_filter(t.astype(float),3)>.3)
def built(n):
    a=np.asarray(cut.building(HS,n)).copy(); on=a[...,3]>=128; a[...,3]=np.where(on,255,0); t=team(a[...,:3].astype(float))&on; t=despeck(t)&on; sat=rgb_to_hsv(a[...,:3]/255.); glow=on&(sat[...,2]>.86)&(sat[...,1]>.55)&~t
    m=np.zeros_like(a); m[...,0]=t*255; m[...,1]=glow*255; m[...,3]=255; sh=np.zeros_like(a); return a,m,sh
def lift_dark(f):   # soldiers are tiny: open up the shadows inside the outline so they read on red rock
    from scipy.ndimage import binary_erosion
    p=f[0].copy(); inner=binary_erosion(p[...,3]>0); v=p[...,:3]/255.; g=v**.55; g=g*.8+np.array([.60,.47,.34])*.2*(1-v.max(-1,keepdims=True)); p[...,:3]=np.where(inner[...,None],(g*255).clip(0,255),p[...,:3]).astype(np.uint8); return (p,)+tuple(f[1:])
for n in cut.CELL:
    if ONLY and n not in ONLY: continue
    B=built(n); N=L+GAME[n]; save(N,[B,damaged(B),damaged(B)]); save(N+'MK',rise(B)); cameo(N,[np.asarray(cut.lift(HS,n))]); print(N,flush=True)
for f in('tank','salvo','hauler','raidcar','mobileyard','trooper','lancer'):
    if (ONLY and f not in ONLY) or not glob.glob(f'{RAW}/{f}_*.exr'): continue
    n=L+GAME[f]; T=f in('tank','salvo'); q=['_b','_t'] if T else ['_']; c=78 if f in('trooper','lancer') else 32; F_=[[frame(f'{f}{k}{i:02d}') for i in range(c)] for k in q]; F_=[[lift_dark(x) for x in l] for l in F_] if c==78 else F_; save(n,sum(F_,[])); cameo(n,[x[3 if c==78 else 20][0] for x in F_]); print(n,flush=True)
json.dump(INFO,open(f'{OUT}/sprites_{HS}{"_"+ONLY[0] if ONLY else ""}.json','w'))
